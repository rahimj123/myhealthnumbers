import 'ecg_measurement.dart';
import 'ecg_report_service.dart';

/// Deterministic, rule-based ECG interpretation engine.
///
/// Applies ACC/AHA/ESC guidelines to produce an [EcgInterpretationResult].
/// No LLM dependency — all logic is encoded as Dart conditionals.
class EcgInterpretationEngine {
  final EcgReportService _reportService;

  EcgInterpretationEngine({EcgReportService? reportService})
      : _reportService = reportService ?? EcgReportService();

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  EcgInterpretationResult interpret(EcgMeasurements measurements) {
    final findings = <EcgFinding>[];
    var emergent = false;

    // Apply all rule sets
    _applyRateRules(measurements, findings);
    _applyRhythmRules(measurements, findings);
    _applyPrRules(measurements, findings);
    _applyQrsRules(measurements, findings);
    _applyQtcRules(measurements, findings);
    _applyAxisRules(measurements, findings);
    final stemiDetected = _applyStChangeRules(measurements, findings);
    if (stemiDetected) emergent = true;
    _applyStPatternRules(measurements, findings);

    // Flip emergent flag for specific critical rhythm/pattern findings
    for (final f in findings) {
      if (f.severity == EcgFindingSeverity.critical) {
        final desc = f.description.toLowerCase();
        if (desc.contains('ventricular fibrillation') ||
            desc.contains('complete') ||
            desc.contains('stemi') ||
            desc.contains('de winter') ||
            desc.contains('ventricular tachycardia') ||
            desc.contains('s1q3t3') ||
            desc.contains('brugada')) {
          emergent = true;
        }
      }
    }

    // Compute overall severity
    final overallSeverity =
        _computeOverallSeverity(findings, measurements);

    // Build overall impression
    final impression = _buildImpression(
      findings: findings,
      overallSeverity: overallSeverity,
      emergent: emergent,
      measurements: measurements,
    );

    // Build partial result (structuredReport placeholder) to pass to report service
    final partial = EcgInterpretationResult(
      measurements: measurements,
      findings: List.unmodifiable(findings),
      overallImpression: impression,
      overallSeverity: overallSeverity,
      structuredReport: '',
      requiresEmergentAction: emergent,
    );

    // Generate the full structured report text
    final report = _reportService.generateReport(partial);

    return EcgInterpretationResult(
      measurements: measurements,
      findings: List.unmodifiable(findings),
      overallImpression: impression,
      overallSeverity: overallSeverity,
      structuredReport: report,
      requiresEmergentAction: emergent,
    );
  }

  // ---------------------------------------------------------------------------
  // Rule: Rate
  // ---------------------------------------------------------------------------

  void _applyRateRules(EcgMeasurements m, List<EcgFinding> findings) {
    final rate = m.ventricularRate;
    if (rate == null) return;

    if (rate > 250) {
      findings.add(EcgFinding(
        category: 'Rate',
        description:
            'Extreme tachycardia (rate: ${rate.toStringAsFixed(0)} bpm) — '
            'possible ventricular fibrillation or flutter',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'Emergent evaluation. Prepare for defibrillation if pulseless.',
      ));
    } else if (rate > 150) {
      findings.add(EcgFinding(
        category: 'Rate',
        description:
            'Rapid tachycardia (rate: ${rate.toStringAsFixed(0)} bpm) — '
            'evaluate for SVT, atrial flutter, or VT',
        severity: EcgFindingSeverity.abnormal,
      ));
    } else if (rate > 100) {
      findings.add(EcgFinding(
        category: 'Rate',
        description:
            'Tachycardia (rate: ${rate.toStringAsFixed(0)} bpm) — '
            'evaluate for sinus tachycardia vs SVT',
        severity: EcgFindingSeverity.borderline,
      ));
    } else if (rate < 50) {
      findings.add(EcgFinding(
        category: 'Rate',
        description:
            'Sinus bradycardia (rate: ${rate.toStringAsFixed(0)} bpm)',
        severity: EcgFindingSeverity.abnormal,
        clinicalAction:
            'Evaluate for symptomatic bradycardia. '
            'Consider medication review (beta-blockers, calcium channel blockers, digoxin).',
      ));
    } else if (rate < 60) {
      findings.add(EcgFinding(
        category: 'Rate',
        description:
            'Sinus bradycardia (rate: ${rate.toStringAsFixed(0)} bpm)',
        severity: EcgFindingSeverity.borderline,
      ));
    }
    // 60–100 bpm = normal, no finding added
  }

  // ---------------------------------------------------------------------------
  // Rule: Rhythm
  // ---------------------------------------------------------------------------

  void _applyRhythmRules(EcgMeasurements m, List<EcgFinding> findings) {
    final rhythm = m.rhythmText?.toLowerCase();
    if (rhythm == null) return;

    if ((rhythm.contains('atrial') && rhythm.contains('fibrillation')) ||
        rhythm == 'af' ||
        rhythm.contains(' af ')) {
      findings.add(EcgFinding(
        category: 'Rhythm',
        description:
            'Atrial fibrillation detected — thromboembolic risk assessment required',
        severity: EcgFindingSeverity.abnormal,
        clinicalAction:
            'Rate control therapy. CHA₂DS₂-VASc scoring for anticoagulation decision.',
      ));
    } else if (rhythm.contains('flutter')) {
      findings.add(EcgFinding(
        category: 'Rhythm',
        description:
            'Atrial flutter — evaluate for underlying structural heart disease',
        severity: EcgFindingSeverity.abnormal,
      ));
    } else if (rhythm.contains('ventricular tachycardia') ||
        rhythm == 'vt' ||
        rhythm.contains(' vt ')) {
      findings.add(EcgFinding(
        category: 'Rhythm',
        description: 'Ventricular tachycardia — emergent evaluation required',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'Emergent cardiology notification. Prepare for defibrillation.',
      ));
    } else if (rhythm.contains('ventricular fibrillation') ||
        rhythm == 'vf' ||
        rhythm.contains(' vf ')) {
      findings.add(EcgFinding(
        category: 'Rhythm',
        description: 'Ventricular fibrillation — cardiac arrest',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'Immediate defibrillation. Activate cardiac arrest protocol.',
      ));
    } else if (rhythm.contains('complete heart block') ||
        rhythm.contains('third degree') ||
        rhythm.contains('3rd degree') ||
        rhythm.contains('chb')) {
      findings.add(EcgFinding(
        category: 'Rhythm',
        description:
            'Complete (third-degree) AV block — emergent pacing indication',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'Emergent transcutaneous pacing. Cardiology consult immediately.',
      ));
    } else if (rhythm.contains('second degree type ii') ||
        rhythm.contains('mobitz ii') ||
        rhythm.contains('mobitz 2')) {
      findings.add(EcgFinding(
        category: 'Rhythm',
        description:
            'Second-degree AV block, Mobitz Type II — '
            'high risk of progression to complete heart block',
        severity: EcgFindingSeverity.critical,
        clinicalAction: 'Emergent pacing consultation required.',
      ));
    } else if (rhythm.contains('wpw') ||
        rhythm.contains('wolff-parkinson-white') ||
        rhythm.contains('delta wave') ||
        rhythm.contains('pre-excitation')) {
      findings.add(EcgFinding(
        category: 'Rhythm',
        description:
            'WPW/Pre-excitation pattern — '
            'avoid AV nodal blockers if tachyarrhythmia present',
        severity: EcgFindingSeverity.abnormal,
      ));
    } else if (rhythm.contains('paced') || rhythm.contains('pacemaker')) {
      findings.add(EcgFinding(
        category: 'Rhythm',
        description:
            'Paced rhythm — evaluate only non-paced beats for native conduction',
        severity: EcgFindingSeverity.borderline,
      ));
    }
  }

  // ---------------------------------------------------------------------------
  // Rule: PR Interval
  // ---------------------------------------------------------------------------

  void _applyPrRules(EcgMeasurements m, List<EcgFinding> findings) {
    final pr = m.prInterval;
    if (pr == null) return;

    if (pr < 120) {
      final isWideQrs = m.qrsDuration != null && m.qrsDuration! >= 120;
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'Short PR interval (${pr.toStringAsFixed(0)} ms) — '
            'possible pre-excitation (WPW), evaluate for delta waves',
        severity: isWideQrs
            ? EcgFindingSeverity.abnormal
            : EcgFindingSeverity.borderline,
        clinicalAction: isWideQrs
            ? 'Evaluate for WPW syndrome. Electrophysiology referral if symptomatic.'
            : null,
      ));
    } else if (pr > 280) {
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'Marked PR prolongation (${pr.toStringAsFixed(0)} ms) — '
            'evaluate for higher-degree AV block',
        severity: EcgFindingSeverity.abnormal,
      ));
    } else if (pr > 200) {
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'First-degree AV block (PR: ${pr.toStringAsFixed(0)} ms)',
        severity: EcgFindingSeverity.borderline,
      ));
    }
    // 120–200 ms = normal

    // Variable PR hint from rhythm text
    final rhythm = m.rhythmText?.toLowerCase() ?? '';
    if (rhythm.contains('variable pr') ||
        rhythm.contains('wenckebach') ||
        rhythm.contains('mobitz i') ||
        rhythm.contains('second degree type i')) {
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'Variable PR interval — '
            'possible Mobitz I (Wenckebach) second-degree AV block',
        severity: EcgFindingSeverity.abnormal,
      ));
    }
  }

  // ---------------------------------------------------------------------------
  // Rule: QRS Duration
  // ---------------------------------------------------------------------------

  void _applyQrsRules(EcgMeasurements m, List<EcgFinding> findings) {
    final qrs = m.qrsDuration;
    if (qrs == null) return;

    if (qrs >= 200) {
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'Very wide QRS (${qrs.toStringAsFixed(0)} ms) — '
            'consider ventricular origin, sodium channel toxicity, or severe hyperkalemia',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'Rule out sodium channel blocker toxicity (TCA, flecainide). '
            'Check potassium. Consider sodium bicarbonate if TCA overdose suspected.',
      ));
    } else if (qrs >= 150) {
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'Complete bundle branch block (QRS: ${qrs.toStringAsFixed(0)} ms) — LBBB or RBBB pattern',
        severity: EcgFindingSeverity.abnormal,
        clinicalAction:
            'Evaluate LBBB vs RBBB morphology. '
            'If new LBBB with chest pain, apply Sgarbossa criteria and consider STEMI equivalent.',
      ));
    } else if (qrs >= 120) {
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'Incomplete bundle branch block (QRS: ${qrs.toStringAsFixed(0)} ms)',
        severity: EcgFindingSeverity.borderline,
      ));
    }
    // < 120 ms = normal

    // LBBB specific
    if (m.lbbbPresent == true && qrs >= 120) {
      findings.add(EcgFinding(
        category: 'Conduction',
        description:
            'Left Bundle Branch Block (LBBB) — '
            'ST analysis unreliable; apply Sgarbossa criteria if ACS suspected',
        severity: EcgFindingSeverity.abnormal,
        clinicalAction:
            'Apply Sgarbossa criteria: concordant ST elevation ≥1mm (5 pts) + '
            'concordant STD ≥1mm V1-V3 (3 pts) + discordant STE ≥5mm (2 pts). '
            'Score ≥3 = STEMI equivalent.',
      ));
    }

    // RBBB specific
    if (m.rbbbPresent == true && qrs >= 120) {
      findings.add(EcgFinding(
        category: 'Conduction',
        description:
            'Right Bundle Branch Block (RBBB) — '
            'consider PE if new in acute dyspnea/pleuritic chest pain',
        severity: EcgFindingSeverity.abnormal,
      ));
    }
  }

  // ---------------------------------------------------------------------------
  // Rule: QTc
  // ---------------------------------------------------------------------------

  void _applyQtcRules(EcgMeasurements m, List<EcgFinding> findings) {
    // Prefer Bazett, fall back to Fridericia
    final qtc = m.qtcBazett ?? m.qtcFridericia;
    if (qtc == null) return;

    final label = m.qtcBazett != null ? 'QTc Bazett' : 'QTc Fridericia';

    if (qtc >= 500) {
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'Critical QTc prolongation ($label: ${qtc.toStringAsFixed(0)} ms) — '
            'HIGH RISK for Torsades de Pointes',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'EMERGENCY: Discontinue all QT-prolonging agents. '
            'Replete Mg2+ (target ≥2.0 mEq/L) and K+ (target ≥4.0 mEq/L). '
            'Continuous cardiac telemetry monitoring required.',
      ));
    } else if (qtc >= 440) {
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'Borderline QTc prolongation ($label: ${qtc.toStringAsFixed(0)} ms) — '
            'review QT-prolonging medications',
        severity: EcgFindingSeverity.borderline,
      ));
    } else if (qtc < 350) {
      findings.add(EcgFinding(
        category: 'Intervals',
        description:
            'Short QT interval ($label: ${qtc.toStringAsFixed(0)} ms) — '
            'possible Short QT Syndrome, evaluate for familial channelopathy',
        severity: EcgFindingSeverity.abnormal,
      ));
    }
    // 350–439 ms = normal
  }

  // ---------------------------------------------------------------------------
  // Rule: QRS Axis
  // ---------------------------------------------------------------------------

  void _applyAxisRules(EcgMeasurements m, List<EcgFinding> findings) {
    final axis = m.qrsAxis;
    if (axis == null) return;

    if (axis < -90 || axis > 180) {
      findings.add(EcgFinding(
        category: 'Axis',
        description:
            'Extreme axis deviation (${axis.toStringAsFixed(0)}°) — '
            'consider ventricular rhythm, lead misplacement, or severe hyperkalemia',
        severity: EcgFindingSeverity.abnormal,
      ));
    } else if (axis < -30) {
      findings.add(EcgFinding(
        category: 'Axis',
        description:
            'Left axis deviation (QRS axis: ${axis.toStringAsFixed(0)}°) — '
            'consider LAFB, LVH, or inferior MI',
        severity: EcgFindingSeverity.borderline,
      ));
    } else if (axis > 90) {
      findings.add(EcgFinding(
        category: 'Axis',
        description:
            'Right axis deviation (QRS axis: ${axis.toStringAsFixed(0)}°) — '
            'consider RVH, PE, LPFB, or lateral MI',
        severity: EcgFindingSeverity.borderline,
      ));
    }
    // -30 to +90 = normal
  }

  // ---------------------------------------------------------------------------
  // Rule: ST Changes (returns true if any STEMI criterion met)
  // ---------------------------------------------------------------------------

  bool _applyStChangeRules(EcgMeasurements m, List<EcgFinding> findings) {
    if (m.stChanges.isEmpty) return false;

    final st = m.stChanges;
    var stemiFound = false;

    // Helper: get ST value for a lead (case-insensitive lookup)
    double? ste(String lead) {
      for (final entry in st.entries) {
        if (entry.key.toUpperCase() == lead.toUpperCase()) return entry.value;
      }
      return null;
    }

    const stemiAction =
        'EMERGENT CATH LAB ACTIVATION. Aspirin 300mg + P2Y12 inhibitor loading. '
        'IV access + cardiac monitoring. Target door-to-balloon time <90 minutes.';

    // Anterior STEMI (V1–V4): ≥2 contiguous leads, STE ≥2 mm
    final anteriorLeads = ['V1', 'V2', 'V3', 'V4'];
    final anteriorElevated =
        anteriorLeads.where((l) => (ste(l) ?? 0) >= 2.0).toList();
    if (_hasContiguous(anteriorElevated, anteriorLeads)) {
      stemiFound = true;
      findings.add(EcgFinding(
        category: 'ST Segment',
        description:
            'ANTERIOR STEMI — ST elevation in ${anteriorElevated.join(', ')}',
        severity: EcgFindingSeverity.critical,
        clinicalAction: stemiAction,
      ));
    }

    // Lateral STEMI (I, aVL, V5, V6): ≥2 contiguous leads, STE ≥1 mm
    final lateralLeads = ['I', 'aVL', 'V5', 'V6'];
    final lateralElevated =
        lateralLeads.where((l) => (ste(l) ?? 0) >= 1.0).toList();
    if (_hasContiguous(lateralElevated, lateralLeads)) {
      stemiFound = true;
      findings.add(EcgFinding(
        category: 'ST Segment',
        description:
            'LATERAL STEMI — ST elevation in ${lateralElevated.join(', ')}',
        severity: EcgFindingSeverity.critical,
        clinicalAction: stemiAction,
      ));
    }

    // Inferior STEMI (II, III, aVF): ≥2 contiguous leads, STE ≥1 mm
    final inferiorLeads = ['II', 'III', 'aVF'];
    final inferiorElevated =
        inferiorLeads.where((l) => (ste(l) ?? 0) >= 1.0).toList();
    if (_hasContiguous(inferiorElevated, inferiorLeads)) {
      stemiFound = true;
      findings.add(EcgFinding(
        category: 'ST Segment',
        description:
            'INFERIOR STEMI — ST elevation in ${inferiorElevated.join(', ')}',
        severity: EcgFindingSeverity.critical,
        clinicalAction: stemiAction,
      ));
      // Right ventricular involvement warning
      findings.add(EcgFinding(
        category: 'ST Segment',
        description:
            'Obtain right-sided leads V4R to evaluate for right ventricular involvement. '
            'RV infarction contraindicates nitroglycerin.',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'If RV infarction confirmed: use IV fluids for hemodynamic support. '
            'Avoid nitrates, diuretics, morphine.',
      ));
    }

    // Posterior MI (V7, V8, V9): ≥2 leads, STE ≥0.5 mm
    final posteriorLeads = ['V7', 'V8', 'V9'];
    final posteriorElevated =
        posteriorLeads.where((l) => (ste(l) ?? 0) >= 0.5).toList();
    if (posteriorElevated.length >= 2) {
      stemiFound = true;
      findings.add(EcgFinding(
        category: 'ST Segment',
        description:
            'POSTERIOR MI — ST elevation in posterior leads ${posteriorElevated.join(', ')}',
        severity: EcgFindingSeverity.critical,
        clinicalAction: stemiAction,
      ));
    }

    // Widespread STD + aVR elevation → left main / 3-vessel disease
    final depressedLeadCount = st.entries.where((e) => e.value < -1.0).length;
    final avrElevation = ste('aVR') ?? 0.0;
    if (depressedLeadCount >= 6 && avrElevation > 0) {
      stemiFound = true;
      findings.add(EcgFinding(
        category: 'ST Segment',
        description:
            'ST depression in multiple leads ($depressedLeadCount leads) with ST elevation in aVR — '
            'possible left main or severe 3-vessel disease',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'Urgent cardiology consultation. Consider emergent coronary angiography.',
      ));
    }

    return stemiFound;
  }

  /// Returns true if at least 2 elements of [subset] are consecutive within [ordered].
  bool _hasContiguous(List<String> subset, List<String> ordered) {
    if (subset.length < 2) return false;
    final indices = subset
        .map((l) =>
            ordered.indexWhere((o) => o.toUpperCase() == l.toUpperCase()))
        .where((i) => i >= 0)
        .toList()
      ..sort();
    for (int i = 0; i < indices.length - 1; i++) {
      if (indices[i + 1] - indices[i] == 1) return true;
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Rule: ST Patterns from machine interpretation / rhythm text
  // ---------------------------------------------------------------------------

  void _applyStPatternRules(EcgMeasurements m, List<EcgFinding> findings) {
    final interp = (m.machineInterpretation ?? '').toLowerCase();
    final rhythm = (m.rhythmText ?? '').toLowerCase();
    final combined = '$interp $rhythm';

    if (combined.contains('brugada') || combined.contains('coved st')) {
      findings.add(EcgFinding(
        category: 'ST Pattern',
        description:
            'Brugada Type 1 pattern identified — high risk of sudden cardiac death',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'Urgent cardiology referral. Avoid Brugada-triggering drugs '
            '(sodium channel blockers, tricyclics). Consider ICD evaluation.',
      ));
    }

    if (combined.contains('de winter') || combined.contains('dewinter')) {
      findings.add(EcgFinding(
        category: 'ST Pattern',
        description:
            'de Winter T-wave pattern — LAD occlusion equivalent (STEMI equivalent)',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'EMERGENT CATH LAB ACTIVATION. Treat as anterior STEMI.',
      ));
    }

    if (combined.contains('wellens')) {
      findings.add(EcgFinding(
        category: 'ST Pattern',
        description:
            'Wellens syndrome pattern — critical LAD stenosis. '
            'This is a pre-infarction pattern.',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'Urgent cardiology consultation. Avoid stress testing. '
            'Proceed to coronary angiography.',
      ));
    }

    if (combined.contains('s1q3t3') || combined.contains('s1 q3 t3')) {
      findings.add(EcgFinding(
        category: 'ST Pattern',
        description:
            'S1Q3T3 pattern — consider massive pulmonary embolism',
        severity: EcgFindingSeverity.critical,
        clinicalAction:
            'Obtain CTA pulmonary angiography. Anticoagulation if clinical suspicion high.',
      ));
    }

    if (combined.contains('hyperkalemia') || combined.contains('peaked t')) {
      findings.add(EcgFinding(
        category: 'ST Pattern',
        description: 'Possible hyperkalemia pattern — peaked T waves noted',
        severity: EcgFindingSeverity.abnormal,
        clinicalAction:
            'Obtain stat potassium level. If severe hyperkalemia: '
            'IV calcium gluconate, sodium bicarbonate, insulin+dextrose.',
      ));
    }

    if (combined.contains('pericarditis') ||
        combined.contains('pericardial')) {
      findings.add(EcgFinding(
        category: 'ST Pattern',
        description:
            'Pericarditis pattern — diffuse ST elevation with PR depression',
        severity: EcgFindingSeverity.abnormal,
        clinicalAction: 'NSAIDs + colchicine. Rule out myocarditis with troponin.',
      ));
    }

    if (combined.contains('digitalis') ||
        combined.contains('digoxin') ||
        combined.contains('salvador dali')) {
      findings.add(EcgFinding(
        category: 'ST Pattern',
        description: 'Digitalis effect pattern — scooped ST changes',
        severity: EcgFindingSeverity.abnormal,
        clinicalAction: 'Check digoxin level. Monitor for digoxin toxicity.',
      ));
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  EcgFindingSeverity _computeOverallSeverity(
    List<EcgFinding> findings,
    EcgMeasurements m,
  ) {
    if (!m.hasMeaningfulData) return EcgFindingSeverity.normal;
    if (findings.isEmpty) return EcgFindingSeverity.normal;
    return findings
        .map((f) => f.severity)
        .reduce((a, b) => a.index > b.index ? a : b);
  }

  String _buildImpression({
    required List<EcgFinding> findings,
    required EcgFindingSeverity overallSeverity,
    required bool emergent,
    required EcgMeasurements measurements,
  }) {
    if (!measurements.hasMeaningfulData) {
      return 'Insufficient ECG data to interpret.';
    }

    if (overallSeverity == EcgFindingSeverity.critical && emergent) {
      final mostCritical = findings
          .where((f) => f.severity == EcgFindingSeverity.critical)
          .first;
      return 'CRITICAL — Emergent cardiac intervention required. '
          '${mostCritical.description}';
    }

    switch (overallSeverity) {
      case EcgFindingSeverity.critical:
        return 'CRITICAL — Immediate cardiology evaluation required.';
      case EcgFindingSeverity.abnormal:
        return 'ABNORMAL ECG — Multiple significant findings require clinical correlation.';
      case EcgFindingSeverity.borderline:
        return 'BORDERLINE ECG — Findings require monitoring and follow-up.';
      case EcgFindingSeverity.normal:
        return 'Normal ECG — No significant acute findings identified.';
    }
  }
}
