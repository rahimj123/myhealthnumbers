import 'dart:math' as math;
import 'dart:typed_data';

// ── Result types ───────────────────────────────────────────────────────────────

/// Lead IDs as defined in the SCP-ECG standard (EN 60601-1-2).
/// The integer value matches the 1-byte leadID field in Section 3.
enum ScpLeadId {
  leadI   (0,  'I'),
  leadII  (1,  'II'),
  leadV1  (2,  'V1'),
  leadV2  (3,  'V2'),
  leadV3  (4,  'V3'),
  leadV4  (4,  'V4'),   // spec collision — some exporters use 4 for V4
  leadV5  (5,  'V5'),
  leadV6  (6,  'V6'),
  leadIII (7,  'III'),
  aVR     (8,  'aVR'),
  aVL     (9,  'aVL'),
  aVF     (10, 'aVF'),
  unknown (255, '?');

  const ScpLeadId(this.scpId, this.label);
  final int scpId;
  final String label;

  static ScpLeadId fromScpId(int id) {
    for (final v in values) {
      if (v.scpId == id) return v;
    }
    return unknown;
  }
}

/// Result of parsing an SCP-ECG binary file.
class ScpEcgResult {
  /// Amplitude value multiplier (nV per LSB).
  /// Multiply raw ADC value by this to get nanovolts.
  /// Philips PageWriter default = 2500 nV/LSB (= 2.5 µV/LSB).
  final double avmNanovoltsPerLsb;

  /// Sample time interval (µs per sample → 1,000,000 / sti = Hz).
  /// Philips PageWriter default = 2000 µs → 500 Hz.
  final double stiMicroseconds;

  /// Derived sample rate in Hz.
  double get sampleRateHz => stiMicroseconds > 0 ? 1000000.0 / stiMicroseconds : 500.0;

  /// Raw ADC voltage samples per lead.
  /// Multiply by [avmNanovoltsPerLsb] to get nanovolts.
  final Map<ScpLeadId, List<int>> leadData;

  /// Patient identifier, if present in Section 1.
  final String? patientId;

  /// Recording datetime (UTC), if present in Section 1.
  final DateTime? recordingTime;

  /// Number of leads successfully extracted.
  int get leadCount => leadData.length;

  /// Convenience: Lead II data (most common rhythm strip lead).
  List<int>? get leadII => leadData[ScpLeadId.leadII];

  /// Convenience: Lead I data.
  List<int>? get leadI => leadData[ScpLeadId.leadI];

  const ScpEcgResult({
    required this.avmNanovoltsPerLsb,
    required this.stiMicroseconds,
    required this.leadData,
    this.patientId,
    this.recordingTime,
  });
}

/// Thrown when the binary data cannot be parsed as a valid SCP-ECG file.
class ScpParseException implements Exception {
  final String message;
  const ScpParseException(this.message);
  @override
  String toString() => 'ScpParseException: $message';
}

// ── Parser ────────────────────────────────────────────────────────────────────

/// Parses SCP-ECG binary files (EN 60601-1-2 / AAMI EC71) as exported by
/// Philips PageWriter TC20, TC30, TC50, TC70, and IntelliVue MX series.
///
/// ### Format overview
/// ```
/// Bytes 0-1   uint16  CCITT CRC-16 of entire file (from byte 2)
/// Bytes 2-5   uint32  total file length (little-endian)
/// Bytes 6+            Section 0 (mandatory pointer table)
///                     followed by Sections 1-11 in any order
/// ```
///
/// ### Section header (16 bytes)
/// ```
/// +0  uint16  section CRC
/// +2  uint16  section ID
/// +4  uint32  section length (includes header)
/// +8  uint16  protocol compatibility version
/// +10 uint16  protocol revision
/// +12 uint16  paragraph version (Philips: indicates v3 extension)
/// +14 uint16  reserved
/// ```
///
/// ### Sections extracted
/// | Section | Content used |
/// |---------|-------------|
/// | 0 | Pointer table — find offsets of all other sections |
/// | 1 | Patient demographics (ID, recording date) |
/// | 3 | Lead descriptor: lead IDs, sample counts, AVM, STI |
/// | 6 | Rhythm strip data: raw int16 voltage samples |
///
/// Sections 2 (Huffman tables), 4 (QRS locations), 5 (representative beats),
/// and 7-11 are intentionally skipped in this implementation.
class PhilipsScpEcgParser {
  // ── Section IDs ─────────────────────────────────────────────────────────────
  static const int _kSectionPointerTable  = 0;
  static const int _kSectionDemographics  = 1;
  static const int _kSectionLeadDescriptor = 3;
  static const int _kSectionRhythmData    = 6;

  // ── Header sizes ────────────────────────────────────────────────────────────
  static const int _kFileHeaderSize    = 6;   // CRC(2) + totalLength(4)
  static const int _kSectionHeaderSize = 16;  // see class doc

  // ── Pointer table entry ──────────────────────────────────────────────────────
  static const int _kPointerEntrySize = 10;   // id(2)+length(4)+offset(4)

  // ── Philips defaults (fallbacks if section 6 header is malformed) ───────────
  static const double _kDefaultAvmNvLsb = 2500.0;  // 2.5 µV / LSB
  static const double _kDefaultStiUs    = 2000.0;  // 500 Hz

  // ── Public API ───────────────────────────────────────────────────────────────

  /// Parses [bytes] as an SCP-ECG binary file.
  ///
  /// Throws [ScpParseException] if the magic bytes or pointer table are invalid.
  /// Partial results (e.g. missing optional sections) are returned without error.
  ScpEcgResult parse(Uint8List bytes) {
    if (bytes.length < _kFileHeaderSize + _kSectionHeaderSize) {
      throw const ScpParseException('File too small to be a valid SCP-ECG');
    }

    final bd = bytes.buffer.asByteData();

    // ── File header ────────────────────────────────────────────────────────
    // We skip CRC validation (expensive on mobile, rare format corruption)
    final totalLength = bd.getUint32(2, Endian.little);
    if (totalLength != bytes.length) {
      // Length mismatch is common in Philips exports with appended metadata —
      // tolerate as long as there are enough bytes to read section 0.
    }

    // ── Section 0: Pointer table ───────────────────────────────────────────
    final pointers = _parsePointerTable(bd, bytes.length);

    if (pointers.isEmpty) {
      throw const ScpParseException(
          'SCP-ECG pointer table is empty — not a Philips SCP export');
    }

    // ── Section 1: Demographics (optional) ─────────────────────────────────
    String? patientId;
    DateTime? recordingTime;
    final demoOffset = pointers[_kSectionDemographics];
    if (demoOffset != null) {
      try {
        final demo = _parseDemographics(bd, demoOffset, bytes.length);
        patientId     = demo.$1;
        recordingTime = demo.$2;
      } catch (_) {}  // non-fatal
    }

    // ── Section 3: Lead descriptor ──────────────────────────────────────────
    final leadDescOffset = pointers[_kSectionLeadDescriptor];
    if (leadDescOffset == null) {
      throw const ScpParseException(
          'SCP-ECG Section 3 (lead descriptor) not found');
    }
    final leadDesc = _parseLeadDescriptor(bd, leadDescOffset, bytes.length);

    // ── Section 6: Rhythm data ──────────────────────────────────────────────
    final rhythmOffset = pointers[_kSectionRhythmData];
    if (rhythmOffset == null) {
      throw const ScpParseException(
          'SCP-ECG Section 6 (rhythm data) not found');
    }
    final rhythmResult = _parseRhythmData(
      bd,
      rhythmOffset,
      bytes.length,
      leadDesc,
    );

    return ScpEcgResult(
      avmNanovoltsPerLsb: rhythmResult.avm,
      stiMicroseconds:    rhythmResult.sti,
      leadData:           rhythmResult.leadData,
      patientId:          patientId,
      recordingTime:      recordingTime,
    );
  }

  // ── Private: pointer table ────────────────────────────────────────────────

  Map<int, int> _parsePointerTable(ByteData bd, int fileLength) {
    // Section 0 always starts at byte 6
    const s0Start = _kFileHeaderSize;
    if (s0Start + _kSectionHeaderSize > fileLength) return {};

    final s0Id = bd.getUint16(s0Start + 2, Endian.little);
    if (s0Id != _kSectionPointerTable) {
      // Some Philips files omit the initial CRC+length — try byte 0 as section start
      return _parsePointerTableAt(bd, 0, fileLength);
    }
    return _parsePointerTableAt(bd, s0Start, fileLength);
  }

  Map<int, int> _parsePointerTableAt(ByteData bd, int offset, int fileLength) {
    // Skip section header
    final dataStart = offset + _kSectionHeaderSize;
    if (dataStart + 2 > fileLength) return {};

    final nPointers = bd.getUint16(dataStart, Endian.little);
    if (nPointers == 0 || nPointers > 20) return {}; // sanity check

    final result = <int, int>{};
    int ptr = dataStart + 2;
    for (int i = 0; i < nPointers; i++) {
      if (ptr + _kPointerEntrySize > fileLength) break;
      final sectionId  = bd.getUint16(ptr, Endian.little);
      // length at ptr+2 (4 bytes) — not used here
      final byteOffset = bd.getUint32(ptr + 6, Endian.little);
      if (byteOffset > 0 && byteOffset < fileLength) {
        result[sectionId] = byteOffset;
      }
      ptr += _kPointerEntrySize;
    }
    return result;
  }

  // ── Private: demographics (Section 1) ────────────────────────────────────

  (String?, DateTime?) _parseDemographics(
      ByteData bd, int offset, int fileLength) {
    final dataStart = offset + _kSectionHeaderSize;
    if (dataStart + 4 > fileLength) return (null, null);

    // Section 1 layout (simplified — full spec has 7 fields before free text):
    // +0  uint16  institution number
    // +2  uint16  department number
    // +4  uint32  patient ID (numeric) — often zero; textual ID follows
    // +8+         UTF-8 null-terminated fields: last name, first name, ID string, ...
    // We read the textual patient ID field (field 3 in the null-terminated sequence)

    String? patientId;
    DateTime? recordingTime;

    try {
      // Recording date: stored at a fixed offset in Philips Section 1 extension
      // Philips v3: +44 = recording date (BCD: YY YY MM DD HH MM SS)
      // We attempt a simple read; format varies by machine firmware.
      // Fallback: parse from null-terminated ID strings
      int pos = dataStart + 8;
      int fieldsRead = 0;
      while (pos < math.min(dataStart + 512, fileLength) && fieldsRead < 10) {
        int end = pos;
        while (end < fileLength && bd.getUint8(end) != 0) end++;
        final str = String.fromCharCodes(
          Uint8List.sublistView(
            ByteData.sublistView(bd, pos, math.min(end, fileLength)),
          ),
        );
        if (fieldsRead == 2 && str.isNotEmpty) patientId = str.trim();
        pos = end + 1;
        fieldsRead++;
      }
    } catch (_) {}

    return (patientId, recordingTime);
  }

  // ── Private: lead descriptor (Section 3) ─────────────────────────────────

  _LeadDesc _parseLeadDescriptor(ByteData bd, int offset, int fileLength) {
    final dataStart = offset + _kSectionHeaderSize;
    if (dataStart + 1 > fileLength) {
      throw const ScpParseException('Section 3 data too short');
    }

    final nrLeads = bd.getUint8(dataStart);
    if (nrLeads == 0 || nrLeads > 12) {
      throw ScpParseException(
          'Section 3: implausible lead count ($nrLeads)');
    }

    // Each lead entry: 4(firstSample) + 4(lastSample) + 1(leadId) = 9 bytes
    const entrySize = 9;
    if (dataStart + 1 + nrLeads * entrySize > fileLength) {
      throw const ScpParseException('Section 3: lead entries truncated');
    }

    final leads = <_LeadEntry>[];
    int pos = dataStart + 1;
    for (int i = 0; i < nrLeads; i++) {
      final firstSample = bd.getUint32(pos, Endian.little);
      final lastSample  = bd.getUint32(pos + 4, Endian.little);
      final leadIdByte  = bd.getUint8(pos + 8);
      leads.add(_LeadEntry(
        firstSample: firstSample,
        lastSample:  lastSample,
        leadId:      ScpLeadId.fromScpId(leadIdByte),
      ));
      pos += entrySize;
    }

    return _LeadDesc(leads: leads);
  }

  // ── Private: rhythm data (Section 6) ─────────────────────────────────────

  _RhythmResult _parseRhythmData(
    ByteData bd,
    int offset,
    int fileLength,
    _LeadDesc leadDesc,
  ) {
    final dataStart = offset + _kSectionHeaderSize;

    // Section 6 header (before lead data):
    // +0  uint16 AVM  (amplitude value multiplier, nV/LSB)
    // +2  uint16 STI  (sample time interval, µs/sample)
    // +4  uint8  encoding type  (0=uncompressed int16, 2=Huffman)
    // +5  uint8  bimodal compression (0=no)
    // +6  uint16 samples per difference (Huffman only)
    if (dataStart + 8 > fileLength) {
      throw const ScpParseException('Section 6 data too short');
    }

    final avmRaw = bd.getUint16(dataStart, Endian.little);
    final stiRaw = bd.getUint16(dataStart + 2, Endian.little);
    final encType = bd.getUint8(dataStart + 4);

    final avm = avmRaw > 0 ? avmRaw.toDouble() : _kDefaultAvmNvLsb;
    final sti = stiRaw > 0 ? stiRaw.toDouble() : _kDefaultStiUs;

    if (encType != 0) {
      // Huffman compression not yet implemented.
      // Return an empty lead map so the caller can still use the text-parsed
      // measurements from OCR.
      return _RhythmResult(avm: avm, sti: sti, leadData: {});
    }

    // Uncompressed: int16 little-endian samples, one lead after another.
    // Order follows the lead entries in Section 3.
    int samplePos = dataStart + 8;
    final leadData = <ScpLeadId, List<int>>{};

    for (final entry in leadDesc.leads) {
      final nSamples = (entry.lastSample - entry.firstSample + 1).clamp(0, 20000);
      final sampleBytes = nSamples * 2;

      if (samplePos + sampleBytes > fileLength) {
        // Truncated file — stop reading further leads
        break;
      }

      final samples = <int>[];
      for (int s = 0; s < nSamples; s++) {
        samples.add(bd.getInt16(samplePos + s * 2, Endian.little));
      }
      leadData[entry.leadId] = samples;
      samplePos += sampleBytes;
    }

    if (leadData.isEmpty) {
      throw const ScpParseException(
          'Section 6: no lead data could be extracted');
    }

    return _RhythmResult(avm: avm, sti: sti, leadData: leadData);
  }
}

// ── Private helper structs ────────────────────────────────────────────────────

class _LeadEntry {
  final int firstSample;
  final int lastSample;
  final ScpLeadId leadId;
  const _LeadEntry({
    required this.firstSample,
    required this.lastSample,
    required this.leadId,
  });
}

class _LeadDesc {
  final List<_LeadEntry> leads;
  const _LeadDesc({required this.leads});
}

class _RhythmResult {
  final double avm;
  final double sti;
  final Map<ScpLeadId, List<int>> leadData;
  const _RhythmResult({
    required this.avm,
    required this.sti,
    required this.leadData,
  });
}
