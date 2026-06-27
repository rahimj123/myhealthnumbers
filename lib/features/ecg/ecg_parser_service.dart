import 'ecg_measurement.dart';

/// Service that parses raw OCR text from ECG machine printouts (GE, Philips,
/// Schiller, Mortara) into [EcgMeasurements].
class EcgParserService {
  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Parses raw OCR text from an ECG machine printout into [EcgMeasurements].
  /// Returns null if the text does not appear to be an ECG report.
  EcgMeasurements? parseText(String rawText) {
    if (!looksLikeEcgReport(rawText)) return null;

    // Normalise common OCR misreads BEFORE all pattern matching.
    final text = _normalizeOcrText(rawText);

    final ventricularRate = _parseVentricularRate(text);
    final atrialRate = _parseAtrialRate(text);
    final prInterval = _parsePrInterval(text);
    final qrsDuration = _parseQrsDuration(text);
    final qt = _parseQtInterval(text);
    final qtcBazett = _parseQtcBazett(text);
    final qtcFridericia = _parseQtcFridericia(text);
    final rrInterval = _parseRrInterval(text);
    final axes = _parseAxes(text);
    final rhythmText = _parseRhythmText(text);
    final machineInterp = _parseMachineInterpretation(text);
    final stChanges = _parseStChanges(text);
    final lbbb = _detectLbbb(text);
    final rbbb = _detectRbbb(text);

    return EcgMeasurements(
      ventricularRate: ventricularRate,
      atrialRate: atrialRate,
      prInterval: prInterval,
      qrsDuration: qrsDuration,
      qtInterval: qt,
      qtcBazett: qtcBazett,
      qtcFridericia: qtcFridericia,
      rrInterval: rrInterval,
      pAxis: axes[0],
      qrsAxis: axes[1],
      tAxis: axes[2],
      rhythmText: rhythmText,
      machineInterpretation: machineInterp,
      stChanges: stChanges,
      lbbbPresent: lbbb,
      rbbbPresent: rbbb,
    );
  }

  /// Quick check: does this OCR text look like it came from an ECG report?
  ///
  /// Covers:
  ///   • GE MAC, Philips PageWriter, Mortara ELI series (standard English labels)
  ///   • Schiller AT-series (compact: "QRSD 82ms", "QTc 421ms")
  ///   • Cardioline / BTL (used widely in Pakistan/India — "Q.R.S.", "P.R.")
  ///   • Any machine printing "ECG", "EKG", "ELECTROCARDIOGRAPH/GRAM"
  bool looksLikeEcgReport(String text) {
    // Normalise dots in abbreviations for matching:  "Q.R.S." → "QRS"
    final normalised = text.replaceAll(RegExp(r'(?<=\b[A-Z])\.(?=[A-Z])'), '');

    final patterns = [
      // ── Standard English terms ──────────────────────────────────────────────
      RegExp(r'qtc', caseSensitive: false),
      RegExp(r'\bqrs\b', caseSensitive: false),
      RegExp(r'ventricular\s+rate', caseSensitive: false),
      RegExp(r'pr\s*interval', caseSensitive: false),
      RegExp(r'sinus\s+rhythm', caseSensitive: false),
      RegExp(r'atrial\s+fibrillation', caseSensitive: false),
      RegExp(r'bundle\s+branch\s+block', caseSensitive: false),
      RegExp(r'\becg\b', caseSensitive: false),
      RegExp(r'\bekg\b', caseSensitive: false),
      RegExp(r'electrocardiogr',
          caseSensitive: false), // gram + graph + graphic
      RegExp(r'\d+\s*(?:bpm|/min)', caseSensitive: false),
      RegExp(r'heart\s+rate', caseSensitive: false),
      // ── Schiller / Cardioline / BTL abbreviations ───────────────────────────
      RegExp(r'\bqrsd\b', caseSensitive: false), // QRS Duration
      RegExp(r'\bqtcb?\b', caseSensitive: false), // QTcB / QTc
      RegExp(r'\bqtcf\b', caseSensitive: false), // QTcF (Fridericia)
      RegExp(r'\bq\.r\.s\b', caseSensitive: false), // Q.R.S with periods
      RegExp(r'\bq\.t\.c\b', caseSensitive: false), // Q.T.C with periods
      RegExp(r'\bp\.r\b', caseSensitive: false), // P.R interval
      RegExp(r'\bp-r\b', caseSensitive: false), // P-R interval
      RegExp(r'\bp-r-t\s+ax', caseSensitive: false), // P-R-T axes line
      // ── Lead labels (suggest this is an ECG not a blood test) ─────────────
      RegExp(r'\b(?:aVR|aVL|aVF)\b'), // augmented leads
      RegExp(r'\bV[1-6]\b'), // precordial leads
      // ── Common machine printout phrases ───────────────────────────────────
      RegExp(r'normal\s+sinus', caseSensitive: false),
      RegExp(r'left\s+(?:axis|ventricular)', caseSensitive: false),
      RegExp(r'right\s+(?:axis|ventricular)', caseSensitive: false),
      RegExp(r'st\s+(?:elevation|depression)', caseSensitive: false),
      RegExp(r'prolonged\s+qt', caseSensitive: false),
      // ── Philips PageWriter / Australian hospital formats ───────────────────
      RegExp(r'12[\s\-]?lead', caseSensitive: false), // "12 Lead ECG Report"
      RegExp(r'non[\s\-]?paced', caseSensitive: false), // "Non-Paced"
      RegExp(r'unconfirmed\s+diagnosis',
          caseSensitive: false), // Philips footer
      RegExp(r'speed\s*:\s*\d+\s*mm',
          caseSensitive: false), // "Speed: 25 mm/sec"
      RegExp(r'limb\s*:\s*\d+\s*mm', caseSensitive: false), // "Limb: 10 mm/mV"
      RegExp(r'\bRRSD?\b', caseSensitive: false), // RR interval label
      RegExp(r'P-?AXIS', caseSensitive: false), // Philips axis block
      // ── Philips machine interpretation phrases ─────────────────────────────
      RegExp(r'sinus\s+(?:tachy|brady)',
          caseSensitive: false), // "Sinus Tachycardia"
      RegExp(r'nonspecific\s+t[\s\-]?wave',
          caseSensitive: false), // Philips interp
      RegExp(r'qrs[\s\-]?axis', caseSensitive: false), // "QRS axis"
      RegExp(r'\bQTcB\b', caseSensitive: false), // Philips QTcB label
      // ── Broad numeric measurement lines ───────────────────────────────────
      RegExp(r'\b\d{2,3}\s+ms\b',
          caseSensitive: false), // "140 ms" (any interval)
      // ── Known OCR substitution errors (real Philips scan evidence) ─────────
      RegExp(r'\bPRSD\b', caseSensitive: false), // OCR error for QRSD
      RegExp(r'\bEOG\b', caseSensitive: false), // OCR error for ECG
    ];

    return patterns.any((p) => p.hasMatch(normalised));
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  /// Corrects common OCR misreads produced when scanning ECG printouts.
  ///
  /// Confirmed errors from real Philips PageWriter scans (Maroondah Hospital):
  ///
  /// | OCR output | Correct text | Root cause |
  /// |------------|-------------|-----------|
  /// | PRSD       | QRSD        | Q/P confusion — shared vertical stroke at low DPI |
  /// | Ote        | QTc         | Q/O confusion + font garbling of "Tc" |
  /// | EOG        | ECG         | C/O confusion in narrow sans-serif fonts |
  /// | 349,484    | 349/484     | Slash rendered as comma by scanner |
  /// | Standa rd  | Standard    | Word-wrap artifact at page edge |
  ///
  /// Applied BEFORE all regex patterns so downstream parsers see clean text.
  String _normalizeOcrText(String text) {
    var t = text;

    // ── Label substitutions ────────────────────────────────────────────────
    t = t.replaceAll(RegExp(r'\bPRSD\b', caseSensitive: false), 'QRSD');
    t = t.replaceAll(RegExp(r'\bOte\b', caseSensitive: false), 'QTc');
    t = t.replaceAll(RegExp(r'\bEOG\b', caseSensitive: false), 'ECG');
    t = t.replaceAll(RegExp(r'Standa\s+rd', caseSensitive: false), 'Standard');

    // ── Slash → comma substitution for QT/QTcB pair ───────────────────────
    // Converts "349,484" → "349/484" only when both numbers are in the
    // QT physiological range AND the second (Bazett-corrected) > first (raw QT).
    // This prevents "240,62" (PR,QRS) from being misidentified.
    t = t.replaceAllMapped(
      RegExp(r'(?<!\d)([2-4]\d{2})\s*,\s*([3-5]\d{2})(?!\d)'),
      (m) {
        final n1 = int.tryParse(m.group(1)!) ?? 0;
        final n2 = int.tryParse(m.group(2)!) ?? 0;
        // Only substitute if looks like a valid QT/QTcB pair
        if (n1 >= 250 && n1 <= 500 && n2 >= 350 && n2 <= 600 && n2 > n1) {
          return '${m.group(1)}/${m.group(2)}';
        }
        return m.group(0)!;
      },
    );

    return t;
  }

  static double? _tryParse(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.replaceAll(RegExp(r'[^\d.\-]'), '').trim();
    return double.tryParse(cleaned);
  }

  static double? _firstMatch(String text, List<RegExp> patterns,
      {int group = 1}) {
    for (final p in patterns) {
      final m = p.firstMatch(text);
      if (m != null) {
        final val = _tryParse(m.group(group));
        if (val != null) return val;
      }
    }
    return null;
  }

  // ---- Rate -----------------------------------------------------------------

  double? _parseVentricularRate(String text) {
    final patterns = [
      RegExp(r'Ventricular\s+rate\s*[:\s]\s*([\d]+)\s*(?:BPM|bpm|/min)?',
          caseSensitive: false),
      RegExp(r'Vent\.?\s+rate\s*[:\s]\s*([\d]+)', caseSensitive: false),
      RegExp(r'Heart\s+rate\s*[:\s]\s*([\d]+)', caseSensitive: false),
      RegExp(r'\bHR\s*[:\s]\s*([\d]+)\s*(?:BPM|bpm|/min)?',
          caseSensitive: false),
      // "Rate: 75 BPM" or "Rate: 75/min" — line-start or after newline
      RegExp(r'(?:^|\n)\s*Rate\s*[:\s]\s*([\d]+)\s*(?:BPM|bpm|/min)',
          caseSensitive: false),
      RegExp(r'\bPulse\s*[:\s]\s*([\d]+)', caseSensitive: false),
      // Schiller / BTL: "75 bpm" on a line tagged with "Vent.Rate" nearby
      RegExp(r'Vent\.Rate\s*[:\s]\s*([\d]+)', caseSensitive: false),
    ];
    final val = _firstMatch(text, patterns);
    if (val != null && (val < 1 || val > 400)) return null;
    return val;
  }

  double? _parseAtrialRate(String text) {
    final patterns = [
      RegExp(r'Atrial\s+rate\s*[:\s]\s*([\d]+)\s*(?:BPM|bpm|/min)?',
          caseSensitive: false),
      RegExp(r'Atr\.?\s+rate\s*[:\s]\s*([\d]+)', caseSensitive: false),
    ];
    final val = _firstMatch(text, patterns);
    if (val != null && (val < 1 || val > 400)) return null;
    return val;
  }

  // ---- Intervals ------------------------------------------------------------

  double? _parsePrInterval(String text) {
    final patterns = [
      RegExp(r'PR\s*interval\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?',
          caseSensitive: false),
      RegExp(r'\bPR\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?', caseSensitive: false),
      // P-R / P.R. variants (Cardioline / Pakistani/Indian machines)
      RegExp(r'P[\-\.]R\.?\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?',
          caseSensitive: false),
      RegExp(r'P[\-\.]R\.?\s+interval\s*[:\s]\s*([\d]+)', caseSensitive: false),
    ];
    final val = _firstMatch(text, patterns);
    if (val != null && (val < 50 || val > 800)) return null;
    return val;
  }

  double? _parseQrsDuration(String text) {
    final patterns = [
      RegExp(r'QRS\s*duration\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?',
          caseSensitive: false),
      RegExp(r'\bQRS\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?', caseSensitive: false),
      RegExp(r'QRS\s*dur(?:ation)?\s*[:\s]\s*([\d]+)', caseSensitive: false),
      // Schiller: "QRSD 82 ms"
      RegExp(r'\bQRSD\s*[:\s]?\s*([\d]+)\s*(?:ms|msec)?', caseSensitive: false),
      // Q.R.S. with periods (Cardioline)
      RegExp(r'Q\.R\.S\.?\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?',
          caseSensitive: false),
      // OCR error backup: "PRSD" (not yet normalized — belt-and-suspenders)
      RegExp(r'\bPRSD\s*[:\s]?\s*([\d]+)\s*(?:ms|msec)?', caseSensitive: false),
    ];
    final val = _firstMatch(text, patterns);
    if (val != null && (val < 40 || val > 400)) return null;
    return val;
  }

  double? _parseQtInterval(String text) {
    // ── Philips PageWriter: "QT/QTcB  349/484 ms" ─────────────────────────────
    // Must be checked FIRST to avoid the standalone QTcB pattern capturing 349.
    final philipsQtQtcb = RegExp(
      r'QT\s*/\s*QTcB?\s+([\d]{3,4})\s*/\s*([\d]{3,4})',
      caseSensitive: false,
    ).firstMatch(text);
    if (philipsQtQtcb != null) {
      return _tryParse(philipsQtQtcb.group(1)); // group(1) = QT raw
    }

    // ── Generic combined "QT/QTc 349/484" (GE / Cardioline) ──────────────────
    final combined = RegExp(
      r'Q[T\.]T?[/\s]Q\.?T\.?[Cc]\.?\s*[:\s]?\s*([\d]+)\s*/\s*([\d]+)',
      caseSensitive: false,
    ).firstMatch(text);
    if (combined != null) {
      return _tryParse(combined.group(1));
    }
    final patterns = [
      RegExp(r'\bQT\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?', caseSensitive: false),
      RegExp(r'Q\.T\.?\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?', caseSensitive: false),
    ];
    final val = _firstMatch(text, patterns);
    if (val != null) return val;

    // ── Numeric pair fallback — returns n1 (the raw QT value) ─────────────────
    final pairMatch = RegExp(
      r'(?<!\d)([2-4]\d{2})\s*/\s*([3-5]\d{2})(?!\d)',
    ).firstMatch(text);
    if (pairMatch != null) {
      final n1 = int.tryParse(pairMatch.group(1)!) ?? 0;
      final n2 = int.tryParse(pairMatch.group(2)!) ?? 0;
      if (n1 >= 250 && n1 <= 500 && n2 >= 350 && n2 <= 600 && n2 > n1) {
        return n1.toDouble();
      }
    }
    return null;
  }

  double? _parseQtcBazett(String text) {
    // ── Philips PageWriter: "QT/QTcB  349/484 ms" ─────────────────────────────
    // The standalone QTcB pattern below would wrongly capture 349 (the QT value)
    // from "QT/QTcB 349/484" because QTcB appears before the slash.
    // Handle this format explicitly FIRST so group(2) = the Bazett value (484).
    final philipsQtQtcb = RegExp(
      r'QT\s*/\s*QTcB?\s+([\d]{3,4})\s*/\s*([\d]{3,4})',
      caseSensitive: false,
    ).firstMatch(text);
    if (philipsQtQtcb != null) {
      final val = _tryParse(philipsQtQtcb.group(2)); // group(2) = QTcB
      if (val != null && val <= 800) return val;
    }

    // ── Generic combined "QT/QTc 349/484" (GE / Cardioline) ──────────────────
    final combined = RegExp(
      r'Q[T\.]T?[/\s]Q\.?T\.?[Cc]\.?\s*[:\s]?\s*([\d]+)\s*/\s*([\d]+)',
      caseSensitive: false,
    ).firstMatch(text);
    if (combined != null) {
      final val = _tryParse(combined.group(2));
      if (val != null && val <= 800) return val;
    }

    final patterns = [
      RegExp(r'QTcB\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?', caseSensitive: false),
      RegExp(r'QTc\s*\(Bazett\)\s*[:\s]\s*([\d]+)', caseSensitive: false),
      RegExp(r'QTc\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?', caseSensitive: false),
      // "Q.T.C.: 421 ms" — Cardioline / BTL format
      RegExp(r'Q\.T\.C\.?\s*[:\s]\s*([\d]+)\s*(?:ms|msec)?',
          caseSensitive: false),
      // Schiller standalone: "QTc 421"
      RegExp(r'\bQTc\b\s*([\d]+)', caseSensitive: false),
    ];
    final val = _firstMatch(text, patterns);
    if (val != null && val > 800) return null;
    if (val != null) return val;

    // ── Numeric pair fallback (no label prefix — OCR separates labels) ─────────
    // Matches "349/484" or "349 / 484" anywhere in the text where the numbers
    // look like a plausible QT/QTcB pair: n1∈[250,500] ms, n2∈[350,600] ms, n2>n1.
    // Returns n2 (the Bazett value).
    final pairMatch = RegExp(
      r'(?<!\d)([2-4]\d{2})\s*/\s*([3-5]\d{2})(?!\d)',
    ).firstMatch(text);
    if (pairMatch != null) {
      final n1 = int.tryParse(pairMatch.group(1)!) ?? 0;
      final n2 = int.tryParse(pairMatch.group(2)!) ?? 0;
      if (n1 >= 250 && n1 <= 500 && n2 >= 350 && n2 <= 600 && n2 > n1) {
        return n2.toDouble();
      }
    }
    return null;
  }

  double? _parseQtcFridericia(String text) {
    final patterns = [
      RegExp(r'QTcF\s*[:\s]\s*([\d]+)', caseSensitive: false),
      RegExp(r'Fridericia\s*[:\s]\s*([\d]+)', caseSensitive: false),
      RegExp(r'QTc\s*\(Fridericia\)\s*[:\s]\s*([\d]+)', caseSensitive: false),
    ];
    final val = _firstMatch(text, patterns);
    if (val != null && val > 800) return null;
    return val;
  }

  double? _parseRrInterval(String text) {
    final patterns = [
      RegExp(r'R-R\s*[:\s]\s*([\d]+)', caseSensitive: false),
      RegExp(r'RR\s*interval\s*[:\s]\s*([\d]+)', caseSensitive: false),
      RegExp(r'\bRR\s*[:\s]\s*([\d]+)', caseSensitive: false),
      // Philips PageWriter: "RR  520" — label on its own line, space-separated
      RegExp(r'(?:^|\n)\s*RR\s+([\d]{3,4})\b', caseSensitive: false),
    ];
    return _firstMatch(text, patterns);
  }

  // ---- Axes -----------------------------------------------------------------

  /// Returns [pAxis, qrsAxis, tAxis] — any element may be null.
  List<double?> _parseAxes(String text) {
    // ── Try combined P-R-T axes line (GE MAC, Cardioline) ──────────────────
    // Formats: "P-R-T axes: 42  78  25"  /  "P/R/T  42 78 25"
    final combined = RegExp(
      r'P[-/]R[-/]T\s*axes?\s*[:\s]?\s*(-?[\d]+)\s+(-?[\d]+)\s+(-?[\d]+)',
      caseSensitive: false,
    ).firstMatch(text);
    if (combined != null) {
      return [
        _tryParse(combined.group(1)),
        _tryParse(combined.group(2)),
        _tryParse(combined.group(3)),
      ];
    }

    // ── Philips PageWriter: "P-AXIS-- 27  77  55" ──────────────────────────
    // The Philips format labels the block "P-AXIS" followed by dashes, then
    // lists P-axis / QRS-axis / T-axis values on the same or adjacent lines.
    final philipsBlock = RegExp(
      r'P-?AXIS[-–]+\s*(-?[\d]+)(?:\s+(-?[\d]+))?(?:\s+(-?[\d]+))?',
      caseSensitive: false,
    ).firstMatch(text);
    if (philipsBlock != null) {
      return [
        _tryParse(philipsBlock.group(1)), // P axis
        _tryParse(philipsBlock.group(2)), // QRS axis
        _tryParse(philipsBlock.group(3)), // T axis
      ];
    }

    final pAxis = _firstMatch(text, [
      RegExp(r'\bP\s*,\s*axis\s*[:\s]\s*(-?[\d]+)', caseSensitive: false),
      RegExp(r'\bP\s+axis\s*[:\s]\s*(-?[\d]+)', caseSensitive: false),
      RegExp(r'P-axis\s*[:\s]\s*(-?[\d]+)', caseSensitive: false),
    ]);

    double? qrsAxisRaw = _firstMatch(text, [
      RegExp(r'QRS\s+axis\s*[:\s]\s*(-?[\d]+)', caseSensitive: false),
      RegExp(r'\bAxis\s*[:\s]\s*(-?[\d]+)\s*(?:degrees?|°)?',
          caseSensitive: false),
    ]);
    // Guard: valid QRS axis is −180° to +360°.
    // Values outside this range are almost certainly RR intervals (ms) or
    // other adjacent numbers misidentified by a broad "Axis NNN" OCR pattern.
    if (qrsAxisRaw != null && (qrsAxisRaw < -180 || qrsAxisRaw > 360)) {
      qrsAxisRaw = null;
    }

    final tAxis = _firstMatch(text, [
      RegExp(r'\bT\s*,\s*axis\s*[:\s]\s*(-?[\d]+)', caseSensitive: false),
      RegExp(r'\bT\s+axis\s*[:\s]\s*(-?[\d]+)', caseSensitive: false),
      RegExp(r'T-axis\s*[:\s]\s*(-?[\d]+)', caseSensitive: false),
    ]);

    return [pAxis, qrsAxisRaw, tAxis];
  }

  // ---- Rhythm ---------------------------------------------------------------

  String? _parseRhythmText(String text) {
    // Try explicit Rhythm: label first
    final explicit = RegExp(
      r'Rhythm\s*[:\s]\s*(.+)',
      caseSensitive: false,
    ).firstMatch(text);
    if (explicit != null) {
      return explicit.group(1)?.trim();
    }

    // Detect known rhythm phrases anywhere in the text (ordered most→least specific)
    final rhythmPhrases = [
      'sinus tachycardia',
      'sinus bradycardia',
      'sinus rhythm',
      'atrial fibrillation',
      'atrial flutter',
      'junctional rhythm',
      'ventricular tachycardia',
      'ventricular fibrillation',
      'complete heart block',
      'third degree av block',
      'second degree type ii',
      'second degree av block',
      'mobitz ii',
      'mobitz i',
      'wenckebach',
      'first degree av block',
      'paced rhythm',
      'pacemaker rhythm',
      'wpw',
      'wolff-parkinson-white',
    ];

    final lower = text.toLowerCase();
    for (final phrase in rhythmPhrases) {
      if (lower.contains(phrase)) {
        return phrase[0].toUpperCase() + phrase.substring(1);
      }
    }

    return null;
  }

  // ---- Machine interpretation -----------------------------------------------

  String? _parseMachineInterpretation(String text) {
    final pattern = RegExp(
      r'(?:Interpretation|Conclusion|Automated\s+interpretation)\s*[:\s]\s*([\s\S]+?)(?:\n\s*\n|\n[A-Z][A-Z\s]+:|\Z)',
      caseSensitive: false,
    );
    final m = pattern.firstMatch(text);
    return m?.group(1)?.trim();
  }

  // ---- ST changes -----------------------------------------------------------

  Map<String, double> _parseStChanges(String text) {
    final result = <String, double>{};
    final pattern = RegExp(
      r'ST\s*(?:elevation|depression|elev|depr)?\s*(?:in\s*)?([VI][aVF\d\-R]+)\s*[:\s]?\s*(-?[\d]+(?:\.[0-9]+)?)\s*(?:mm|mV)?',
      caseSensitive: false,
    );
    for (final m in pattern.allMatches(text)) {
      final lead = m.group(1)?.toUpperCase().trim();
      final value = _tryParse(m.group(2));
      if (lead != null && value != null) {
        result[lead] = value;
      }
    }
    return result;
  }

  // ---- BBB detection --------------------------------------------------------

  bool _detectLbbb(String text) {
    return RegExp(r'left\s+bundle\s+branch\s+block|LBBB', caseSensitive: false)
        .hasMatch(text);
  }

  bool _detectRbbb(String text) {
    return RegExp(r'right\s+bundle\s+branch\s+block|RBBB', caseSensitive: false)
        .hasMatch(text);
  }
}
