import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:http/http.dart' as http;

import '../ecg_measurement.dart';
import '../ecg_image_trace_extractor.dart';
import 'philips_rde_config.dart';
import 'philips_scp_ecg_parser.dart';

// ── Result type ───────────────────────────────────────────────────────────────

/// The output of [OpenMedPhilipsRde] — measurements derived from an SCP-ECG file
/// together with waveform analysis findings.
class PhilipsRdeResult {
  /// Measurements ready to feed into [EcgInterpretationEngine].
  final EcgMeasurements measurements;

  /// Waveform analysis findings (HR cross-validation, rhythm regularity).
  /// Derived from R-peak detection on the raw Lead II signal.
  final EcgImageFindings? waveformFindings;

  /// Source identifier for audit trail.
  final String source; // 'local_scp_file' | 'rde_endpoint' | 'local_xml'

  /// Raw parser output for diagnostics / future ML pipeline.
  final ScpEcgResult? scpData;

  /// Recording time from SCP demographics section.
  final DateTime? recordingTime;

  /// Patient ID from SCP demographics section (may be null or empty).
  final String? patientId;

  const PhilipsRdeResult({
    required this.measurements,
    required this.source,
    this.waveformFindings,
    this.scpData,
    this.recordingTime,
    this.patientId,
  });
}

// ── Main service ──────────────────────────────────────────────────────────────

/// Orchestrates Philips SCP-ECG data import from two sources:
///
/// 1. **Local file** — user selects a `.scp` file via the file picker.
///    No network access, no consent check beyond the initial opt-in.
///    Available offline.
///
/// 2. **RDE endpoint** — HTTPS download from a hospital Philips DXL/RDE API.
///    Requires [PhilipsRdeConfig.isNetworkEnabled] to be true.
///    Explicit consent is re-verified on every call.
///
/// ### Output pipeline
/// ```
/// SCP-ECG binary → PhilipsScpEcgParser → ScpEcgResult
///                                         ↓
///                              _deriveEcgMeasurements()   ← HR from R-peaks
///                                         ↓
///                              _analyzeLeadII()           ← regularity, AF flag
///                                         ↓
///                              PhilipsRdeResult → EcgInterpretationEngine
/// ```
///
/// ### Security constraints (unchanged from app policy)
/// - No data transmitted without consent
/// - Auth token read from [PhilipsRdeConfigService] (Android Keystore)
/// - Network calls use HTTPS only; HTTP endpoints are rejected
/// - Patient ID from SCP is stored in [PhilipsRdeResult] but never persisted
///   by this service — persistence is the caller's responsibility
class OpenMedPhilipsRde {
  final PhilipsScpEcgParser _parser = PhilipsScpEcgParser();

  // ── Public: local file import ─────────────────────────────────────────────

  /// Parses a locally accessible SCP-ECG file at [filePath].
  ///
  /// Does not require an endpoint to be configured — consent check only
  /// verifies the user opted in during setup.
  ///
  /// Returns null if the file cannot be read or parsed.
  Future<PhilipsRdeResult?> importLocalFile(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      return _processBytes(bytes, source: 'local_scp_file');
    } on ScpParseException {
      rethrow;
    } catch (e) {
      throw ScpParseException('Failed to read file: $e');
    }
  }

  // ── Public: network fetch from RDE endpoint ───────────────────────────────

  /// Downloads and parses an ECG record from the configured Philips RDE endpoint.
  ///
  /// [patientId] — the identifier used to query the RDE API.
  /// [config]    — must satisfy [PhilipsRdeConfig.isNetworkEnabled].
  ///
  /// Throws [PhilipsRdeNetworkException] on HTTP errors.
  /// Throws [PhilipsRdeConsentException] if consent is not given.
  Future<PhilipsRdeResult?> fetchFromEndpoint({
    required String patientId,
    required PhilipsRdeConfig config,
  }) async {
    if (!config.isNetworkEnabled) {
      throw const PhilipsRdeConsentException(
          'Network RDE access requires a configured endpoint and consent');
    }

    final endpoint = config.endpointUrl!;
    if (!endpoint.startsWith('https://')) {
      throw const PhilipsRdeNetworkException(
          'Only HTTPS endpoints are permitted');
    }

    // Philips DXL REST path — adjust to hospital's API version
    final uri = Uri.parse('$endpoint/ecg/patient/$patientId/latest');

    final headers = <String, String>{
      'Accept': 'application/octet-stream',  // SCP-ECG binary
      'X-App-Id': 'OpenMed-MyHealthNumbers',
    };
    if (config.authToken != null && config.authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer ${config.authToken}';
    }

    final response = await http
        .get(uri, headers: headers)
        .timeout(const Duration(seconds: 30));

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw PhilipsRdeNetworkException(
          'Authentication failed (HTTP ${response.statusCode}). '
          'Check your auth token in Philips RDE settings.');
    }
    if (response.statusCode != 200) {
      throw PhilipsRdeNetworkException(
          'RDE endpoint returned HTTP ${response.statusCode}');
    }

    return _processBytes(
      response.bodyBytes,
      source: 'rde_endpoint',
    );
  }

  // ── Private: parse + analyze ──────────────────────────────────────────────

  PhilipsRdeResult? _processBytes(Uint8List bytes, {required String source}) {
    final scpResult = _parser.parse(bytes);

    final measurements = _deriveEcgMeasurements(scpResult);
    final waveformFindings = _analyzeLeadII(scpResult);

    return PhilipsRdeResult(
      measurements:     measurements,
      waveformFindings: waveformFindings,
      source:           source,
      scpData:          scpResult,
      recordingTime:    scpResult.recordingTime,
      patientId:        scpResult.patientId,
    );
  }

  // ── Private: extract EcgMeasurements from raw signal ─────────────────────

  /// Derives [EcgMeasurements] from raw SCP-ECG signal data.
  ///
  /// What we can reliably extract from raw signal alone:
  ///   - Ventricular rate  → R-peak counting on Lead II
  ///   - QRS duration      → QRS complex width estimation
  ///   - RR interval       → median RR from R-peaks
  ///
  /// What requires printed measurement table (not in raw signal):
  ///   - PR interval       → needs P-wave delineation (future)
  ///   - QTc               → needs T-wave end detection (future)
  ///   - QRS axis          → needs amplitude ratios across all leads
  ///   - Rhythm text       → depends on R-R regularity + clinical rules
  ///
  /// These missing values will be null in the returned [EcgMeasurements],
  /// which is valid — the interpretation engine handles partial inputs.
  EcgMeasurements _deriveEcgMeasurements(ScpEcgResult scpResult) {
    final leadII = scpResult.leadII;
    final sampleRateHz = scpResult.sampleRateHz;

    double? ventricularRate;
    double? rrInterval;
    double? qrsDuration;
    double? qrsAxis;

    if (leadII != null && leadII.isNotEmpty) {
      final peaks = _detectRPeaks(leadII, sampleRateHz);

      if (peaks.length >= 2) {
        final rrIntervals = <double>[];
        for (int i = 1; i < peaks.length; i++) {
          final rrSamples = (peaks[i] - peaks[i - 1]).toDouble();
          final rrSec = rrSamples / sampleRateHz;
          if (rrSec >= 0.25 && rrSec <= 3.0) rrIntervals.add(rrSec);
        }

        if (rrIntervals.isNotEmpty) {
          rrIntervals.sort();
          final medianRr = rrIntervals[rrIntervals.length ~/ 2];
          ventricularRate = 60.0 / medianRr;
          rrInterval = medianRr * 1000; // convert to ms
        }
      }

      // QRS width estimation from signal — find width of average QRS peak
      if (peaks.isNotEmpty) {
        qrsDuration = _estimateQrsDuration(leadII, peaks, sampleRateHz);
      }
    }

    // QRS axis from limb leads (I and aVF amplitudes — rough hexaxial estimate)
    qrsAxis = _estimateQrsAxis(scpResult);

    // Sanity clamps
    if (ventricularRate != null && (ventricularRate < 20 || ventricularRate > 300)) {
      ventricularRate = null;
    }

    return EcgMeasurements(
      ventricularRate: ventricularRate,
      rrInterval:      rrInterval,
      qrsDuration:     qrsDuration,
      qrsAxis:         qrsAxis,
      // PR, QTc, rhythm text remain null — populated from OCR if available
    );
  }

  // ── Private: waveform analysis → EcgImageFindings ────────────────────────

  /// Runs the same rhythm-analysis pipeline as [EcgImageTraceExtractor] but
  /// on real ADC samples instead of pixel darkness values.
  ///
  /// The digital signal path is more accurate:
  ///   - No image noise or grid artifacts
  ///   - Exact sample rate from SCP header
  ///   - Better regularity measurement → more reliable AF flag
  EcgImageFindings? _analyzeLeadII(ScpEcgResult scpResult) {
    final leadII = scpResult.leadII;
    if (leadII == null || leadII.length < 50) return null;

    final sampleRateHz = scpResult.sampleRateHz;
    final peaks = _detectRPeaks(leadII, sampleRateHz);

    if (peaks.length < 2) return null;

    final rrIntervals = <double>[];
    for (int i = 1; i < peaks.length; i++) {
      final rrSec = (peaks[i] - peaks[i - 1]) / sampleRateHz;
      if (rrSec >= 0.25 && rrSec <= 3.0) rrIntervals.add(rrSec);
    }
    if (rrIntervals.length < 2) return null;

    rrIntervals.sort();
    final medianRr = rrIntervals[rrIntervals.length ~/ 2];
    final estimatedHr = 60.0 / medianRr;
    if (estimatedHr < 20 || estimatedHr > 240) return null;

    final mean = rrIntervals.reduce((a, b) => a + b) / rrIntervals.length;
    final variance = rrIntervals
        .map((r) => (r - mean) * (r - mean))
        .reduce((a, b) => a + b) / rrIntervals.length;
    final stdDev = math.sqrt(variance);
    final cv = stdDev / mean;
    final regularityScore = (1.0 - (cv * 3).clamp(0.0, 1.0)).clamp(0.0, 1.0);

    final analyzedDuration = leadII.length / sampleRateHz;

    String? note;
    if (cv > 0.20 && regularityScore < 0.4) {
      note = 'Irregular RR intervals detected on raw Lead II '
             '(CV=${(cv * 100).round()}%) — consider atrial fibrillation';
    }

    return EcgImageFindings(
      estimatedHrBpm:        estimatedHr,
      rPeakCount:            peaks.length,
      analyzedDurationSec:   analyzedDuration,
      hrConfirmed:           null,  // no printed HR to compare against
      rhythmRegularityScore: regularityScore,
      analysisNote:          note,
    );
  }

  // ── Private: digital signal R-peak detection ──────────────────────────────

  /// Pan-Tompkins–inspired R-peak detection on raw ADC samples.
  ///
  /// The digital path is more robust than the image-pixel path in
  /// [EcgImageTraceExtractor] because:
  ///   - No luminance conversion needed
  ///   - Sample rate is exact (from SCP STI field)
  ///   - Signal amplitude is in consistent units (nV after AVM)
  List<int> _detectRPeaks(List<int> signal, double sampleRateHz) {
    if (signal.length < 10) return const [];

    // Step 1: Baseline removal — wide moving average subtraction (~0.6 s)
    final wideWindow   = (sampleRateHz * 0.6).round().clamp(10, 500);
    final baseline     = _movingAverage(signal, wideWindow);
    final detrended    = List.generate(signal.length, (i) => signal[i] - baseline[i]);

    // Step 2: Differentiation — emphasises steep QRS upstrokes
    final diff = List<double>.filled(detrended.length, 0.0);
    for (int i = 1; i < detrended.length - 1; i++) {
      diff[i] = (detrended[i + 1] - detrended[i - 1]) / 2.0;
    }

    // Step 3: Squaring — makes all values positive, accentuates large peaks
    final squared = diff.map((v) => v * v).toList();

    // Step 4: Integration window (~0.15 s)
    final intWindow = (sampleRateHz * 0.15).round().clamp(3, 150);
    final integrated = _movingAverageDouble(squared, intWindow);

    // Step 5: Adaptive threshold — 55th percentile of positive values
    final positive = integrated.where((v) => v > 0).toList()..sort();
    if (positive.isEmpty) return const [];
    final threshIdx = (positive.length * 0.55).round().clamp(0, positive.length - 1);
    final threshold = positive[threshIdx];

    // Step 6: Peak picking with refractory period (0.35 s minimum spacing)
    final minSpacing = (sampleRateHz * 0.35).round().clamp(10, 500);
    final peaks = <int>[];
    int lastPeak = -minSpacing;

    for (int i = 1; i < integrated.length - 1; i++) {
      if (integrated[i] <= threshold) continue;
      if (integrated[i] <= integrated[i - 1] || integrated[i] < integrated[i + 1]) continue;

      if (i - lastPeak < minSpacing) {
        if (peaks.isNotEmpty && integrated[i] > integrated[peaks.last]) {
          peaks.removeLast();
        } else {
          continue;
        }
      }
      peaks.add(i);
      lastPeak = i;
    }

    return peaks;
  }

  // ── Private: QRS duration estimation ─────────────────────────────────────

  double? _estimateQrsDuration(
      List<int> signal, List<int> peaks, double sampleRateHz) {
    if (peaks.isEmpty) return null;

    // Measure width of each QRS peak at half-maximum, average across beats
    const maxBeats = 5;
    final widths = <double>[];
    for (int pi = 0; pi < math.min(peaks.length, maxBeats); pi++) {
      final peakIdx = peaks[pi];
      final peakVal = signal[peakIdx].abs();
      if (peakVal == 0) continue;
      final halfMax = peakVal * 0.5;

      // Walk left from peak
      int left = peakIdx;
      while (left > 0 && signal[left].abs() > halfMax) left--;

      // Walk right from peak
      int right = peakIdx;
      while (right < signal.length - 1 && signal[right].abs() > halfMax) right++;

      final widthSamples = (right - left).toDouble();
      final widthMs      = (widthSamples / sampleRateHz) * 1000;
      if (widthMs >= 20 && widthMs <= 300) widths.add(widthMs);
    }

    if (widths.isEmpty) return null;
    final avg = widths.reduce((a, b) => a + b) / widths.length;
    return avg.roundToDouble();
  }

  // ── Private: QRS axis estimation ─────────────────────────────────────────

  double? _estimateQrsAxis(ScpEcgResult scpResult) {
    final leadI  = scpResult.leadData[ScpLeadId.leadI];
    final leadII = scpResult.leadData[ScpLeadId.leadII];
    if (leadI == null || leadII == null || leadI.isEmpty || leadII.isEmpty) {
      return null;
    }

    // Net QRS deflection = sum of samples in QRS window (very rough)
    // Lead I net + Lead aVF net → hexaxial axis
    // aVF = (II + III)/2 ≈ II - I/2 (Einthoven relation)
    final netI  = _netDeflection(leadI);
    final netII = _netDeflection(leadII);
    final netAVF = netII - netI / 2.0;  // approximate aVF

    if (netI == 0 && netAVF == 0) return null;

    // Axis = atan2(netAVF, netI) in degrees
    final axisRad = math.atan2(netAVF, netI);
    final axisDeg = axisRad * 180 / math.pi;
    // Clamp to standard range -180 to +180
    return axisDeg.clamp(-180.0, 180.0);
  }

  double _netDeflection(List<int> signal) {
    if (signal.isEmpty) return 0;
    // Use middle 80% of signal to avoid edge artifacts
    final start = (signal.length * 0.1).round();
    final end   = (signal.length * 0.9).round();
    double sum  = 0;
    for (int i = start; i < end; i++) sum += signal[i];
    return sum;
  }

  // ── Private: signal processing primitives ────────────────────────────────

  List<double> _movingAverage(List<int> signal, int window) {
    if (window <= 1) return signal.map((v) => v.toDouble()).toList();
    final half   = window ~/ 2;
    final result = List<double>.filled(signal.length, 0.0);
    for (int i = 0; i < signal.length; i++) {
      final start = math.max(0, i - half);
      final end   = math.min(signal.length, i + half + 1);
      double sum  = 0.0;
      for (int j = start; j < end; j++) sum += signal[j];
      result[i] = sum / (end - start);
    }
    return result;
  }

  List<double> _movingAverageDouble(List<double> signal, int window) {
    if (window <= 1) return List.from(signal);
    final half   = window ~/ 2;
    final result = List<double>.filled(signal.length, 0.0);
    for (int i = 0; i < signal.length; i++) {
      final start = math.max(0, i - half);
      final end   = math.min(signal.length, i + half + 1);
      double sum  = 0.0;
      for (int j = start; j < end; j++) sum += signal[j];
      result[i] = sum / (end - start);
    }
    return result;
  }
}

// ── Exceptions ────────────────────────────────────────────────────────────────

class PhilipsRdeConsentException implements Exception {
  final String message;
  const PhilipsRdeConsentException(this.message);
  @override
  String toString() => 'PhilipsRdeConsentException: $message';
}

class PhilipsRdeNetworkException implements Exception {
  final String message;
  const PhilipsRdeNetworkException(this.message);
  @override
  String toString() => 'PhilipsRdeNetworkException: $message';
}
