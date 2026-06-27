import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

// ── Public result type ────────────────────────────────────────────────────────

/// Findings derived from pixel-level analysis of the ECG waveform image.
///
/// These supplement (never replace) the text-parsed measurements.
/// They give us ground-truth waveform data that the printed header may
/// mis-state (e.g. averaged vs. beat-by-beat HR) and morphological details
/// the machine interpretation text omits.
class EcgImageFindings {
  /// HR estimated from R-peak counting in the best rhythm strip band.
  /// Null if analysis could not be completed.
  final double? estimatedHrBpm;

  /// Number of R-peaks detected in the analysed band.
  final int? rPeakCount;

  /// Duration (seconds) of the analysed rhythm strip band.
  final double? analyzedDurationSec;

  /// True  → image-measured HR agrees with printed HR (within ±15 %).
  /// False → discrepancy; may indicate arrhythmia, poor scan, or label error.
  /// Null  → no printed HR available for comparison.
  final bool? hrConfirmed;

  /// 0.0–1.0 confidence in the R-peak detection.
  /// Based on regularity of RR intervals (std-dev / mean ratio).
  final double? rhythmRegularityScore;

  /// Human-readable note about quality or discrepancy.
  final String? analysisNote;

  const EcgImageFindings({
    this.estimatedHrBpm,
    this.rPeakCount,
    this.analyzedDurationSec,
    this.hrConfirmed,
    this.rhythmRegularityScore,
    this.analysisNote,
  });

  bool get hasData => estimatedHrBpm != null;
}

// ── Extractor ─────────────────────────────────────────────────────────────────

/// Extracts ECG waveform features from the IMAGE itself (not from OCR text).
///
/// ### Algorithmic lineage
/// The approach is derived from how PhysioNet Challenge 2020 and EcgLib
/// process raw ADC signal — specifically:
///
/// 1. **R-peak detection** (Pan-Tompkins–inspired):
///    PhysioNet stores R-peaks as sample indices (rpeak_array / rpeak_times).
///    For an image, the "samples" are x-pixel columns; the "voltage" is the
///    y-coordinate of the darkest (trace) pixel in that column.
///
/// 2. **Baseline wander removal** (from EcgLib's ButterworthFilter):
///    EcgLib applies a 0.5 Hz high-pass filter to remove slow drift.
///    We replicate this with a wide moving-average subtraction — equivalent
///    to a high-pass FIR filter on the pixel signal.
///
/// 3. **Paper-speed calibration**:
///    Standard ECG paper runs at 25 mm/s.  At typical print resolutions
///    (200–300 DPI), that is ≈ 200–295 pixels/second.  We estimate pixels/mm
///    from the image width (assuming A4 landscape = 297 mm wide), then convert
///    peak-to-peak pixel distance → RR interval in ms → HR in bpm.
///
/// 4. **Adaptive strip finding**:
///    Rather than hardcoding the rhythm strip location (which varies by
///    machine: Philips, GE, Cardioline), we scan the lower half of the image
///    in 50-pixel horizontal bands and select the band whose peak pattern
///    yields the most physiologically plausible and regular HR estimate.
///
/// ### What this enables vs. text-only parsing
/// | Capability                   | Text parser | Image analyzer |
/// |------------------------------|-------------|----------------|
/// | HR (from printed header)     | ✅          | ✅ (cross-val) |
/// | HR regularity (arrhythmia)   | ❌          | ✅             |
/// | Beat-to-beat RR variability  | ❌          | ✅             |
/// | Verify scan quality          | ❌          | ✅             |
class EcgImageTraceExtractor {
  // ── Constants ────────────────────────────────────────────────────────────

  /// Standard ECG paper speed — 25 mm per second.
  static const double _kPaperSpeedMmPerSec = 25.0;

  /// A4 landscape width in mm — used to estimate pixels/mm.
  static const double _kA4LandscapeWidthMm = 297.0;

  /// Max width to which the image is scaled before analysis.
  /// Keeps memory and processing time manageable on mobile.
  static const int _kTargetWidth = 700;

  /// Luminance threshold below which a pixel is considered "trace" (black ink).
  /// Pink ECG grid paper → lum ≈ 180–220.  Black trace → lum ≈ 10–60.
  static const double _kTraceLumThreshold = 100.0;

  /// Number of horizontal bands to scan in the lower half of the image.
  static const int _kBandCount = 8;

  // ── Public API ───────────────────────────────────────────────────────────

  /// Analyzes the ECG image at [imagePath] to extract waveform features.
  ///
  /// Returns null if the image cannot be loaded or analysed.
  /// Returns [EcgImageFindings] with partial data if analysis partially failed.
  ///
  /// [printedHrBpm] — HR from text parsing for cross-validation (optional).
  Future<EcgImageFindings?> analyze(
    String imagePath, {
    double? printedHrBpm,
  }) async {
    try {
      // ── Step 1: Load and scale image to pixel matrix ───────────────────
      final loaded = await _loadScaledPixels(imagePath);
      if (loaded == null) return null;
      final (pixelData, width, height) = loaded;

      // ── Step 2: Estimate pixels per mm and per second ─────────────────
      // Assumes image is A4 landscape page (297 mm wide).
      // This is a good assumption for scanned / PDF-rendered ECG reports.
      final pixelsPerMm = width / _kA4LandscapeWidthMm;
      final pixelsPerSec = pixelsPerMm * _kPaperSpeedMmPerSec;

      // ── Step 3: Scan the lower half of the image in horizontal bands ──
      // The rhythm strip (full-width Lead II) is typically in the lower
      // 20–30 % of a standard 12-lead ECG printout.
      // We scan the lower 50 % to be robust across machine formats.
      final lowerStart = (height * 0.50).round();
      final lowerEnd = (height * 0.96).round();
      final bandHeight = math.max(20, (lowerEnd - lowerStart) ~/ _kBandCount);

      EcgImageFindings? bestFindings;
      double bestScore = -1;

      for (int b = 0; b < _kBandCount; b++) {
        final bandTop = lowerStart + b * bandHeight;
        final bandBottom = math.min(bandTop + bandHeight, lowerEnd);
        if (bandBottom - bandTop < 15) continue;

        final profile = _extractDarknessProfile(
          pixelData,
          width,
          height,
          bandTop,
          bandBottom,
        );
        if (profile.isEmpty) continue;

        final findings = _analyzeProfile(
          profile,
          pixelsPerSec,
          printedHrBpm,
        );
        if (findings == null) continue;

        // Score: prefer findings with more peaks, higher regularity, plausible HR
        final score = _bandScore(findings);
        if (score > bestScore) {
          bestScore = score;
          bestFindings = findings;
        }
      }

      return bestFindings ??
          const EcgImageFindings(
            analysisNote:
                'No ECG trace detected in image — scan may need better contrast',
          );
    } catch (e) {
      return EcgImageFindings(
        analysisNote: 'Image analysis error: $e',
      );
    }
  }

  // ── Private: image loading ────────────────────────────────────────────────

  Future<(ByteData, int, int)?> _loadScaledPixels(String imagePath) async {
    final bytes = await File(imagePath).readAsBytes();
    final codec = await ui.instantiateImageCodec(
      Uint8List.fromList(bytes),
      targetWidth: _kTargetWidth,
    );
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final w = img.width;
    final h = img.height;
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    if (bd == null) return null;
    return (bd, w, h);
  }

  // ── Private: per-band darkness profile ───────────────────────────────────

  /// For each x-column, finds the y-coordinate of the darkest pixel in [bandTop..bandBottom].
  /// Pixels lighter than [_kTraceLumThreshold] are ignored (grid / background).
  /// Returns an inverted signal: higher value = higher "voltage" (trace higher on paper).
  List<double> _extractDarknessProfile(
    ByteData pixelData,
    int width,
    int height,
    int bandTop,
    int bandBottom,
  ) {
    final profile = List<double>.filled(width, 0.0);
    final midY = (bandTop + bandBottom) / 2;

    for (int x = 0; x < width; x++) {
      double minLum =
          _kTraceLumThreshold; // only accept pixels darker than threshold
      double darkestY = midY; // fallback to midpoint

      for (int y = bandTop; y < bandBottom; y++) {
        final offset = (y * width + x) * 4;
        if (offset + 2 >= pixelData.lengthInBytes) continue;
        final r = pixelData.getUint8(offset);
        final g = pixelData.getUint8(offset + 1);
        final b = pixelData.getUint8(offset + 2);
        // ITU-R BT.709 luminance — de-emphasises red (ECG grid is pink/red)
        final lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        if (lum < minLum) {
          minLum = lum;
          darkestY = y.toDouble();
        }
      }

      // Invert: lower darkestY (higher on image) = higher ECG voltage = larger value
      profile[x] = (bandBottom - darkestY);
    }

    return profile;
  }

  // ── Private: signal analysis ──────────────────────────────────────────────

  EcgImageFindings? _analyzeProfile(
    List<double> profile,
    double pixelsPerSec,
    double? printedHrBpm,
  ) {
    if (profile.length < 50) return null;

    // ── Baseline wander removal ──────────────────────────────────────────
    // Wide moving average (~0.6 s) captures slow baseline drift.
    // Subtracting it = high-pass filter ≥ ~1.7 Hz — removes wander,
    // keeps QRS complexes (dominant frequency 5–40 Hz).
    final wideWindow = (pixelsPerSec * 0.6).round().clamp(10, 200);
    final baseline = _movingAverage(profile, wideWindow);
    final detrended = List.generate(
      profile.length,
      (i) => profile[i] - baseline[i],
    );

    // ── High-frequency smoothing ─────────────────────────────────────────
    // Narrow moving average (~0.04 s) smooths pixel noise — equivalent to
    // EcgLib's 40 Hz low-pass (removes muscle artifact, preserves QRS shape).
    final narrowWindow = (pixelsPerSec * 0.04).round().clamp(2, 20);
    final smoothed = _movingAverage(detrended, narrowWindow);

    // ── R-peak detection ─────────────────────────────────────────────────
    // Minimum spacing: 0.35 s between beats (≈ 170 bpm max detection limit).
    // Threshold: 55th percentile of positive values — avoids T-wave false peaks.
    final minSpacing = (pixelsPerSec * 0.35).round().clamp(8, 300);
    final peaks = _detectPeaks(smoothed, minSpacing, percentileThreshold: 0.55);

    if (peaks.length < 2) return null;

    // ── RR interval → HR ─────────────────────────────────────────────────
    final rrIntervals = <double>[];
    for (int i = 1; i < peaks.length; i++) {
      final rrPx = (peaks[i] - peaks[i - 1]).toDouble();
      final rrSec = rrPx / pixelsPerSec;
      if (rrSec >= 0.25 && rrSec <= 3.0) rrIntervals.add(rrSec); // 20–240 bpm
    }
    if (rrIntervals.length < 2) return null;

    rrIntervals.sort();
    final medianRr = rrIntervals[rrIntervals.length ~/ 2];
    final estimatedHr = 60.0 / medianRr;

    // Sanity check — physiologically plausible range
    if (estimatedHr < 20 || estimatedHr > 240) return null;

    // ── Rhythm regularity score ───────────────────────────────────────────
    // Coefficient of variation (lower = more regular).
    // 0 = perfectly regular; >0.3 = irregular (possible AF).
    // We invert so 1.0 = perfectly regular.
    final mean = rrIntervals.reduce((a, b) => a + b) / rrIntervals.length;
    final variance = rrIntervals
            .map((r) => (r - mean) * (r - mean))
            .reduce((a, b) => a + b) /
        rrIntervals.length;
    final stdDev = math.sqrt(variance);
    final cv = stdDev / mean; // coefficient of variation
    final regularityScore = (1.0 - (cv * 3).clamp(0.0, 1.0)).clamp(0.0, 1.0);

    // ── Cross-validate with printed HR ───────────────────────────────────
    bool? hrConfirmed;
    String? note;
    if (printedHrBpm != null) {
      final diff = (estimatedHr - printedHrBpm).abs();
      hrConfirmed = diff <= printedHrBpm * 0.15;
      if (!hrConfirmed) {
        note = 'Image-measured HR (~${estimatedHr.round()} bpm) '
            'differs from printed ${printedHrBpm.round()} bpm — '
            '${cv > 0.15 ? "irregular rhythm detected" : "check scan quality"}';
      }
    }

    // Add regularity note if CV is high (possible AF)
    if (cv > 0.20 && regularityScore < 0.4) {
      note = '${note != null ? '$note  |  ' : ''}'
          'Irregular RR intervals detected (CV=${(cv * 100).round()}%) — '
          'consider atrial fibrillation';
    }

    final analyzedDuration = profile.length / pixelsPerSec;

    return EcgImageFindings(
      estimatedHrBpm: estimatedHr,
      rPeakCount: peaks.length,
      analyzedDurationSec: analyzedDuration,
      hrConfirmed: hrConfirmed,
      rhythmRegularityScore: regularityScore,
      analysisNote: note,
    );
  }

  // ── Private: score for band selection ────────────────────────────────────

  double _bandScore(EcgImageFindings f) {
    if (f.estimatedHrBpm == null) return -1;
    final hr = f.estimatedHrBpm!;
    final peakCount = f.rPeakCount ?? 0;
    final regularity = f.rhythmRegularityScore ?? 0.5;
    final hrPlausible = (hr >= 30 && hr <= 200) ? 1.0 : 0.0;
    return peakCount * regularity * hrPlausible;
  }

  // ── Private: signal processing primitives ────────────────────────────────

  List<double> _movingAverage(List<double> signal, int window) {
    if (window <= 1) return List.from(signal);
    final half = window ~/ 2;
    final result = List<double>.filled(signal.length, 0.0);
    for (int i = 0; i < signal.length; i++) {
      final start = math.max(0, i - half);
      final end = math.min(signal.length, i + half + 1);
      double sum = 0.0;
      for (int j = start; j < end; j++) sum += signal[j];
      result[i] = sum / (end - start);
    }
    return result;
  }

  List<int> _detectPeaks(
    List<double> signal,
    int minSpacing, {
    required double percentileThreshold,
  }) {
    if (signal.length < 3) return const [];

    // Threshold: percentileThreshold of all positive values
    final positive = signal.where((v) => v > 0).toList()..sort();
    if (positive.isEmpty) return const [];
    final threshIdx = (positive.length * percentileThreshold)
        .round()
        .clamp(0, positive.length - 1);
    final threshold = positive[threshIdx];

    final peaks = <int>[];
    int lastPeakX = -minSpacing;

    for (int i = 1; i < signal.length - 1; i++) {
      if (signal[i] <= threshold) continue;
      // Local maximum check
      if (signal[i] <= signal[i - 1] || signal[i] < signal[i + 1]) continue;

      if (i - lastPeakX < minSpacing) {
        // Within exclusion zone — keep the taller peak
        if (peaks.isNotEmpty && signal[i] > signal[peaks.last]) {
          peaks.removeLast();
        } else {
          continue;
        }
      }
      peaks.add(i);
      lastPeakX = i;
    }

    return peaks;
  }
}
