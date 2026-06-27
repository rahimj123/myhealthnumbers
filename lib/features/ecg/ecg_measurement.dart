/// Severity level of an ECG finding.
enum EcgFindingSeverity { normal, borderline, abnormal, critical }

/// Status level for individual ECG measurements shown in the UI.
enum EcgValueStatus { normal, borderline, abnormal, critical }

/// A single flagged finding from ECG interpretation.
class EcgFinding {
  final String category; // e.g. "Rate", "Rhythm", "Intervals", "ST Segment"
  final String
      description; // e.g. "QTc prolonged at 520 ms — high risk for Torsades de Pointes"
  final EcgFindingSeverity severity;
  final String?
      clinicalAction; // e.g. "Discontinue QT-prolonging agents. Replete Mg2+ and K+."

  const EcgFinding({
    required this.category,
    required this.description,
    required this.severity,
    this.clinicalAction,
  });
}

/// Raw measurements extracted from an ECG machine printout via OCR.
class EcgMeasurements {
  // Rate
  final double? ventricularRate; // bpm
  final double? atrialRate; // bpm (if different from ventricular)

  // Intervals (all in ms)
  final double? prInterval;
  final double? qrsDuration;
  final double? qtInterval;
  final double? qtcBazett;
  final double? qtcFridericia;
  final double? rrInterval;

  // Axis (degrees)
  final double? pAxis;
  final double? qrsAxis;
  final double? tAxis;

  // Rhythm description (free text from machine)
  final String? rhythmText;

  // Computer-generated interpretation (free text from machine)
  final String? machineInterpretation;

  // ST changes per lead (lead name → mm elevation/depression, positive=elevation)
  final Map<String, double> stChanges;

  // BBB flags
  final bool? rbbbPresent;
  final bool? lbbbPresent;

  // QRS morphology notes (free text)
  final String? morphologyNotes;

  const EcgMeasurements({
    this.ventricularRate,
    this.atrialRate,
    this.prInterval,
    this.qrsDuration,
    this.qtInterval,
    this.qtcBazett,
    this.qtcFridericia,
    this.rrInterval,
    this.pAxis,
    this.qrsAxis,
    this.tAxis,
    this.rhythmText,
    this.machineInterpretation,
    this.stChanges = const {},
    this.rbbbPresent,
    this.lbbbPresent,
    this.morphologyNotes,
  });

  /// True if at least the rate or one interval was successfully parsed
  bool get hasMeaningfulData =>
      ventricularRate != null ||
      prInterval != null ||
      qrsDuration != null ||
      qtcBazett != null ||
      qrsAxis != null ||
      rhythmText != null;

  double? get qtcInterval => qtcBazett ?? qtcFridericia;

  double? get heartRate => ventricularRate;

  String? get rhythm => rhythmText;

  EcgValueStatus? get ventricularRateStatus {
    final rate = ventricularRate;
    if (rate == null) return null;
    if (rate > 250) return EcgValueStatus.critical;
    if (rate > 150 || rate < 50) return EcgValueStatus.abnormal;
    if (rate > 100 || rate < 60) return EcgValueStatus.borderline;
    return EcgValueStatus.normal;
  }

  EcgValueStatus? get prIntervalStatus {
    final pr = prInterval;
    if (pr == null) return null;
    if (pr > 280) return EcgValueStatus.abnormal;
    if (pr < 120 || pr > 200) return EcgValueStatus.borderline;
    return EcgValueStatus.normal;
  }

  EcgValueStatus? get qrsDurationStatus {
    final qrs = qrsDuration;
    if (qrs == null) return null;
    if (qrs >= 160) return EcgValueStatus.abnormal;
    if (qrs >= 120) return EcgValueStatus.borderline;
    return EcgValueStatus.normal;
  }

  EcgValueStatus? get qtcStatus {
    final qtc = qtcInterval;
    if (qtc == null) return null;
    if (qtc >= 500 || qtc < 300) return EcgValueStatus.critical;
    if (qtc >= 480) return EcgValueStatus.abnormal;
    if (qtc >= 450 || qtc < 350) return EcgValueStatus.borderline;
    return EcgValueStatus.normal;
  }

  EcgValueStatus? get axisStatus {
    final axis = qrsAxis;
    if (axis == null) return null;
    if (axis < -90 || axis > 180) return EcgValueStatus.abnormal;
    if (axis < -30 || axis > 90) return EcgValueStatus.borderline;
    return EcgValueStatus.normal;
  }

  EcgValueStatus? get rhythmStatus {
    final rhythm = rhythmText?.toLowerCase();
    if (rhythm == null || rhythm.isEmpty) return null;
    if (rhythm.contains('ventricular fibrillation') ||
        rhythm.contains('ventricular tachycardia') ||
        rhythm.contains('complete heart block') ||
        rhythm.contains('third degree') ||
        rhythm.contains('3rd degree')) {
      return EcgValueStatus.critical;
    }
    if (rhythm.contains('atrial fibrillation') ||
        rhythm.contains('flutter') ||
        rhythm.contains('mobitz') ||
        rhythm.contains('wpw')) {
      return EcgValueStatus.abnormal;
    }
    if (rhythm.contains('paced') || rhythm.contains('bradycardia')) {
      return EcgValueStatus.borderline;
    }
    return EcgValueStatus.normal;
  }
}

/// Full result of an ECG interpretation pass.
class EcgInterpretationResult {
  final EcgMeasurements measurements;
  final List<EcgFinding> findings;
  final String overallImpression; // One-line clinical summary
  final EcgFindingSeverity overallSeverity;
  final String structuredReport; // Full plain-text formatted report
  final bool requiresEmergentAction; // True if STEMI, VF, CHB etc.

  const EcgInterpretationResult({
    required this.measurements,
    required this.findings,
    required this.overallImpression,
    required this.overallSeverity,
    required this.structuredReport,
    required this.requiresEmergentAction,
  });
}
