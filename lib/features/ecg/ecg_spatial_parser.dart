import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'ecg_measurement.dart';

// ── Public token type (matches the user-designed contract) ────────────────────

/// A single cleaned metric extracted from the ECG master-table via spatial OCR.
class EcgMetricToken {
  final String metricName;   // canonical key: 'HR' | 'PR' | 'QRS' | 'QTc' | 'AXIS'
  final int numericalValue;  // integer value (ms or bpm)
  final String unit;         // 'bpm' or 'ms'

  const EcgMetricToken({
    required this.metricName,
    required this.numericalValue,
    required this.unit,
  });

  @override
  String toString() => 'EcgMetricToken($metricName=$numericalValue $unit)';
}

// ── Spatial parser ─────────────────────────────────────────────────────────────

/// Parses ECG measurement values from ML Kit [TextBlock] objects using
/// bounding-box spatial filtering.
///
/// Design goals (fixes over the user's original version):
///   • Proper ML Kit types — [TextBlock] / [TextLine], not [dynamic]
///   • Per-line isolation — each TextLine is parsed independently so labels
///     and values on adjacent columns can't bleed into each other
///   • Auto tableBottomY — gap-detection heuristic, no magic pixel constant
///   • Nullable-safe — [TextBlock.boundingBox] is Rect? in ML Kit
///   • BPM alias fixed — number precedes "BPM", so we search left-of-unit
///   • Range validation — impossible values (PR=0, QRS=9999) are rejected
///   • QTc combined line — "QT/QTc 368/421" parsed correctly
class EcgSpatialParser {
  // ── Configuration ──────────────────────────────────────────────────────────

  /// Fraction of estimated image height used as fallback table boundary
  /// when gap detection cannot find a clear visual break.
  static const double _kDefaultTableFraction = 0.42;

  /// Minimum gap (as fraction of image height) required to trust gap detection.
  static const double _kMinGapFraction = 0.06;

  // ── Label alias maps ────────────────────────────────────────────────────────
  // Each key maps to its list of aliases (most specific first to avoid
  // false positives).  'BPM' removed from HR — see bug note below.

  static const Map<String, List<String>> _aliases = {
    'HR':  ['Ventricular rate', 'Vent rate', 'Vent. rate', 'Heart rate',
            'Heart Rate', 'HR', 'Rate'],
    'PR':  ['PR interval', 'P-R interval', 'P.R. interval', 'P-R', 'P.R.', 'PR'],
    'QRS': ['QRS duration', 'QRS dur', 'QRSD', 'Q.R.S.', 'QRS', 'PRSD'],
    'QTc': ['QTc (Bazett)', 'QTcB', 'QTcF', 'Q.T.C.', 'QTc', 'QT/QTc', 'Ote'],
    'AXIS':['QRS axis', 'QRS Axis', 'Axis', 'P-R-T axes'],
  };

  // ── Numeric patterns ────────────────────────────────────────────────────────

  /// Matches a 2-4 digit integer (covers HR 40–400, PR 50–800,
  /// QRS 40–400, QTc 200–800).  Preceded by optional separator chars.
  static final _valueAfterLabel = RegExp(r'[:\s=]+(-?[\d]{1,4}(?:\.\d+)?)');

  /// Matches the first fraction "NNN/MMM" — for QT/QTc combined lines
  /// (group 1 = QT raw, group 2 = QTc).
  static final _qtQtcCombined = RegExp(r'(\d{3})\s*/\s*(\d{3})');

  // ── Valid ranges for sanity checks ─────────────────────────────────────────
  static const Map<String, _Range> _ranges = {
    'HR':   _Range(20,  400),
    'PR':   _Range(50,  800),
    'QRS':  _Range(40,  400),
    'QTc':  _Range(200, 800),
    'AXIS': _Range(-180, 360),
  };

  // ── Public API ──────────────────────────────────────────────────────────────

  /// Extracts [EcgMetricToken]s from the measurement table at the top of an
  /// ECG printout, respecting spatial Y boundaries.
  ///
  /// [blocks] — [RecognizedText.blocks] from ML Kit.
  /// [imageHeight] — pixel height of the source image.  Pass null to auto-estimate.
  List<EcgMetricToken> parseMasterTable(
    List<TextBlock> blocks, {
    double? imageHeight,
  }) {
    if (blocks.isEmpty) return const [];

    final height = imageHeight ?? _estimateImageHeight(blocks);
    final tableBottomY = _detectTableBottomY(blocks, height);

    // Collect all TextLines whose bounding box is inside the table zone
    final tableLines = <TextLine>[];
    for (final block in blocks) {
      for (final line in block.lines) {
        final box = line.boundingBox;
        if (box.top < tableBottomY) tableLines.add(line);
      }
    }

    if (tableLines.isEmpty) return const [];

    // Sort lines top-to-bottom so iteration order mirrors the printed layout
    tableLines.sort((a, b) {
      final aY = a.boundingBox.top;
      final bY = b.boundingBox.top;
      return aY.compareTo(bY);
    });

    final extracted = <String, EcgMetricToken>{}; // key → token (dedup)

    for (final line in tableLines) {
      final lineText = line.text.trim();
      if (lineText.isEmpty) continue;

      _tryExtractFromLine(lineText, extracted);
    }

    return extracted.values.toList();
  }

  /// Convenience: parse blocks and return an [EcgMeasurements] object that
  /// can be merged with text-based results from [EcgParserService].
  EcgMeasurements? toMeasurements(
    List<TextBlock> blocks, {
    double? imageHeight,
  }) {
    final tokens = parseMasterTable(blocks, imageHeight: imageHeight);
    if (tokens.isEmpty) return null;

    double? hr, pr, qrs, qtc, axis;
    for (final t in tokens) {
      switch (t.metricName) {
        case 'HR':   hr   = t.numericalValue.toDouble(); break;
        case 'PR':   pr   = t.numericalValue.toDouble(); break;
        case 'QRS':  qrs  = t.numericalValue.toDouble(); break;
        case 'QTc':  qtc  = t.numericalValue.toDouble(); break;
        case 'AXIS': axis = t.numericalValue.toDouble(); break;
      }
    }

    if (hr == null && pr == null && qrs == null && qtc == null) return null;

    return EcgMeasurements(
      ventricularRate: hr,
      prInterval:      pr,
      qrsDuration:     qrs,
      qtcBazett:       qtc,
      qrsAxis:         axis,
    );
  }

  // ── Private: table boundary detection ─────────────────────────────────────

  /// Finds the Y coordinate separating the measurement table (top) from
  /// the waveform / interpretation zone (bottom).
  ///
  /// Strategy: sort all block bottom-Y values and find the largest vertical
  /// gap.  If that gap is at least [_kMinGapFraction] of the image height,
  /// use it as the boundary.  Otherwise fall back to [_kDefaultTableFraction].
  static double _detectTableBottomY(List<TextBlock> blocks, double imageHeight) {
    final yBottoms = blocks
        .map((b) => b.boundingBox.bottom)
        .toList()
      ..sort();

    if (yBottoms.length < 3) return imageHeight * _kDefaultTableFraction;

    double maxGap = 0;
    double gapAfterY = imageHeight * _kDefaultTableFraction;

    for (int i = 1; i < yBottoms.length; i++) {
      final gap = yBottoms[i] - yBottoms[i - 1];
      if (gap > maxGap) {
        maxGap = gap;
        gapAfterY = yBottoms[i - 1];
      }
    }

    if (maxGap >= imageHeight * _kMinGapFraction) return gapAfterY;
    return imageHeight * _kDefaultTableFraction;
  }

  static double _estimateImageHeight(List<TextBlock> blocks) {
    double maxY = 0;
    for (final b in blocks) {
      final bottom = b.boundingBox.bottom;
      if (bottom > maxY) maxY = bottom;
    }
    return maxY > 0 ? maxY : 1000;
  }

  // ── Private: per-line extraction ───────────────────────────────────────────

  void _tryExtractFromLine(
    String lineText,
    Map<String, EcgMetricToken> out,
  ) {
    // ── Special case: QT/QTc combined fraction line ─────────────────────────
    // e.g. "QT/QTc 368/421 ms"  or  "Q.T./Q.T.C. 368/421"
    if (RegExp(r'QT', caseSensitive: false).hasMatch(lineText)) {
      final m = _qtQtcCombined.firstMatch(lineText);
      if (m != null) {
        final qtcVal = int.tryParse(m.group(2) ?? '');
        if (qtcVal != null && _inRange('QTc', qtcVal) && !out.containsKey('QTc')) {
          out['QTc'] = EcgMetricToken(
              metricName: 'QTc', numericalValue: qtcVal, unit: 'ms');
        }
        return; // handled this line
      }
    }

    // ── P-R-T axes combined line ────────────────────────────────────────────
    // e.g. "P-R-T axes  42  78  25"  →  second number is QRS axis
    if (RegExp(r'P[-/]R[-/]T', caseSensitive: false).hasMatch(lineText)) {
      final nums = RegExp(r'-?[\d]+').allMatches(lineText).toList();
      if (nums.length >= 2) {
        final axisVal = int.tryParse(nums[1].group(0)!);
        if (axisVal != null && _inRange('AXIS', axisVal) && !out.containsKey('AXIS')) {
          out['AXIS'] = EcgMetricToken(
              metricName: 'AXIS', numericalValue: axisVal, unit: '°');
        }
      }
      return;
    }

    // ── Standard label → value matching ────────────────────────────────────
    for (final entry in _aliases.entries) {
      final metricKey = entry.key;
      if (out.containsKey(metricKey)) continue; // already found this metric

      for (final alias in entry.value) {
        final idx = lineText.toLowerCase().indexOf(alias.toLowerCase());
        if (idx == -1) continue;

        // ── HR special case: value may precede "BPM" ──────────────────────
        // Bug fix: original code looked AHEAD of 'BPM' alias but the number
        // is BEFORE "BPM" on lines like "78 BPM" or "Heart Rate  78  BPM".
        // Solution: extract ALL numbers from the line and pick the first one
        // that falls in the valid HR range.
        if (metricKey == 'HR') {
          final allNums = RegExp(r'[\d]+').allMatches(lineText);
          for (final nm in allNums) {
            final v = int.tryParse(nm.group(0) ?? '');
            if (v != null && _inRange('HR', v)) {
              out['HR'] = EcgMetricToken(
                  metricName: 'HR', numericalValue: v, unit: 'bpm');
              break;
            }
          }
          break; // alias matched — stop alias loop
        }

        // ── Standard: look AHEAD in a 50-char window after the label ───────
        // Doubled from original's 30 to handle long labels + colons + spaces.
        final lookAheadStart = idx + alias.length;
        final lookAheadEnd = (lookAheadStart + 50).clamp(0, lineText.length);
        final lookAhead = lineText.substring(lookAheadStart, lookAheadEnd);

        final m = _valueAfterLabel.firstMatch(lookAhead);
        if (m == null) break;

        final v = int.tryParse(
          (m.group(1) ?? '').replaceAll(RegExp(r'[^\d\-]'), ''),
        );
        if (v == null || !_inRange(metricKey, v)) break;

        out[metricKey] = EcgMetricToken(
          metricName:    metricKey,
          numericalValue: v,
          unit:          metricKey == 'HR' ? 'bpm' : 'ms',
        );
        break; // stop checking aliases for this metric
      }
    }
  }

  static bool _inRange(String key, int value) {
    final r = _ranges[key];
    if (r == null) return true;
    return value >= r.min && value <= r.max;
  }
}

class _Range {
  final int min;
  final int max;
  const _Range(this.min, this.max);
}
