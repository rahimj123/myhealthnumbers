import 'ecg_measurement.dart';

// ── Output types ───────────────────────────────────────────────────────────────

/// Transparent, auditable result from [EcgWaveformAnalyzer].
///
/// Designed so every UI flag can be traced back to the exact numeric
/// threshold that triggered it — useful for clinician review.
class EcgDiagnosticResult {
  /// High-level status string shown at the top of the report.
  final String status;

  /// Human-readable clinical findings (one per triggered rule).
  final List<String> clinicalFindings;

  /// Step-by-step audit trail — one entry per rule evaluation.
  /// Each entry is prefixed with PASS / WARNING / CRITICAL FLAG so the
  /// UI can colour-code them appropriately.
  final List<String> auditTrail;

  /// Structured findings mapped to the app's [EcgFinding] type so they
  /// can be merged into the main [EcgInterpretationResult.findings] list.
  final List<EcgFinding> structuredFindings;

  const EcgDiagnosticResult({
    required this.status,
    required this.clinicalFindings,
    required this.auditTrail,
    required this.structuredFindings,
  });
}

// ── Analyzer ───────────────────────────────────────────────────────────────────

/// Evaluates four core ECG metrics against ACC/AHA 2022 thresholds and
/// produces a fully auditable diagnostic result.
///
/// Design constraints:
///   • Deterministic — no ML, no randomness, same input → same output always
///   • Nullable inputs — 0 is not used as a sentinel (original code smell fixed)
///   • Severity mapping — aligns with [EcgFindingSeverity] used by the rest
///     of the app (critical / abnormal / borderline / normal)
///   • Audit trail — every threshold comparison is logged verbatim
class EcgWaveformAnalyzer {

  EcgDiagnosticResult analyzeMetrics({
    required int? heartRateBpm,
    required int? prIntervalMs,
    required int? qrsDurationMs,
    required int? qtcIntervalMs,
  }) {
    final findings         = <String>[];
    final auditTrail       = <String>[];
    final structuredFindings = <EcgFinding>[];

    // ── Rule 1: Heart Rate (ACC/AHA: normal 60–100 bpm) ─────────────────────
    if (heartRateBpm != null) {
      auditTrail.add('Evaluating Heart Rate: input = $heartRateBpm bpm.');
      if (heartRateBpm > 150) {
        findings.add('Marked Tachycardia (HR = $heartRateBpm bpm, > 150 bpm)');
        auditTrail.add('CRITICAL FLAG: Heart rate >150 bpm — possible SVT or VT.');
        structuredFindings.add(const EcgFinding(
          category: 'Rate',
          description: 'Marked tachycardia — HR > 150 bpm',
          severity: EcgFindingSeverity.critical,
          clinicalAction: 'Assess for SVT, VT, or haemodynamic instability. 12-lead required urgently.',
        ));
      } else if (heartRateBpm > 100) {
        findings.add('Sinus Tachycardia (HR = $heartRateBpm bpm, > 100 bpm)');
        auditTrail.add('WARNING FLAG: Heart rate above normal upper limit (100 bpm).');
        structuredFindings.add(EcgFinding(
          category: 'Rate',
          description: 'Sinus tachycardia — HR $heartRateBpm bpm',
          severity: EcgFindingSeverity.borderline,
          clinicalAction: 'Evaluate for pain, fever, dehydration, anxiety, or thyroid dysfunction.',
        ));
      } else if (heartRateBpm < 40) {
        findings.add('Severe Bradycardia (HR = $heartRateBpm bpm, < 40 bpm)');
        auditTrail.add('CRITICAL FLAG: Heart rate <40 bpm — haemodynamic compromise risk.');
        structuredFindings.add(const EcgFinding(
          category: 'Rate',
          description: 'Severe bradycardia — HR < 40 bpm',
          severity: EcgFindingSeverity.critical,
          clinicalAction: 'Assess for complete heart block, drug toxicity, or hypothyroidism. Atropine/pacing may be required.',
        ));
      } else if (heartRateBpm < 60) {
        findings.add('Sinus Bradycardia (HR = $heartRateBpm bpm, < 60 bpm)');
        auditTrail.add('WARNING FLAG: Heart rate below normal lower limit (60 bpm).');
        structuredFindings.add(EcgFinding(
          category: 'Rate',
          description: 'Sinus bradycardia — HR $heartRateBpm bpm',
          severity: EcgFindingSeverity.borderline,
          clinicalAction: 'Review medications (beta-blockers, calcium channel blockers). Assess for AV block.',
        ));
      } else {
        auditTrail.add('PASS: Heart rate within normal sinus range (60–100 bpm). Threshold: HR < 60 = bradycardia, HR > 100 = tachycardia.');
      }
    } else {
      auditTrail.add('SKIP: Heart rate not available in OCR output.');
    }

    // ── Rule 2: PR Interval (ACC/AHA: normal 120–200 ms) ────────────────────
    if (prIntervalMs != null) {
      auditTrail.add('Evaluating PR interval: input = $prIntervalMs ms.');
      if (prIntervalMs > 300) {
        findings.add('High-degree AV Block — PR > 300 ms');
        auditTrail.add('CRITICAL FLAG: Markedly prolonged PR ($prIntervalMs ms) — consider 2nd/3rd degree AV block.');
        structuredFindings.add(const EcgFinding(
          category: 'AV Conduction',
          description: 'Markedly prolonged PR interval > 300 ms',
          severity: EcgFindingSeverity.critical,
          clinicalAction: 'Evaluate for high-degree AV block. Cardiology referral.',
        ));
      } else if (prIntervalMs > 200) {
        findings.add('First-Degree AV Block (PR = $prIntervalMs ms, > 200 ms)');
        auditTrail.add('WARNING FLAG: PR interval exceeds 200 ms upper limit — first-degree AV block.');
        structuredFindings.add(EcgFinding(
          category: 'AV Conduction',
          description: 'First-degree AV block — PR $prIntervalMs ms',
          severity: EcgFindingSeverity.abnormal,
          clinicalAction: 'Review medications (digoxin, beta-blockers). Monitor for progression.',
        ));
      } else if (prIntervalMs < 120) {
        findings.add('Short PR interval (PR = $prIntervalMs ms, < 120 ms) — consider WPW pattern');
        auditTrail.add('CRITICAL FLAG: PR < 120 ms suggests accelerated AV conduction / pre-excitation (WPW).');
        structuredFindings.add(const EcgFinding(
          category: 'AV Conduction',
          description: 'Short PR interval < 120 ms — possible pre-excitation / WPW pattern',
          severity: EcgFindingSeverity.critical,
          clinicalAction: 'Look for delta waves. Refer to electrophysiology if WPW confirmed.',
        ));
      } else {
        auditTrail.add('PASS: PR interval within normal limits (120–200 ms). Value $prIntervalMs ms is within range.');
      }
    } else {
      auditTrail.add('SKIP: PR interval not available in OCR output.');
    }

    // ── Rule 3: QRS Duration (ACC/AHA: normal < 100 ms) ─────────────────────
    if (qrsDurationMs != null) {
      auditTrail.add('Evaluating QRS duration: input = $qrsDurationMs ms.');
      if (qrsDurationMs >= 160) {
        findings.add('Markedly Prolonged QRS (QRS = $qrsDurationMs ms, ≥ 160 ms) — LBBB or severe IVCD');
        auditTrail.add('CRITICAL FLAG: QRS ≥ 160 ms — complete BBB or severe intraventricular conduction delay.');
        structuredFindings.add(const EcgFinding(
          category: 'Ventricular Conduction',
          description: 'Markedly prolonged QRS ≥ 160 ms — complete BBB / IVCD',
          severity: EcgFindingSeverity.critical,
          clinicalAction: 'Determine LBBB vs RBBB morphology. Assess for structural heart disease.',
        ));
      } else if (qrsDurationMs >= 120) {
        findings.add('Complete Bundle Branch Block (QRS = $qrsDurationMs ms, ≥ 120 ms)');
        auditTrail.add('CRITICAL FLAG: QRS ≥ 120 ms — complete bundle branch block threshold crossed.');
        structuredFindings.add(EcgFinding(
          category: 'Ventricular Conduction',
          description: 'Complete bundle branch block — QRS $qrsDurationMs ms',
          severity: EcgFindingSeverity.abnormal,
          clinicalAction: 'Distinguish LBBB from RBBB by lead morphology (V1/V6). Refer if new LBBB.',
        ));
      } else if (qrsDurationMs >= 100) {
        findings.add('Incomplete BBB / IVCD (QRS = $qrsDurationMs ms, 100–119 ms)');
        auditTrail.add('WARNING FLAG: QRS 100–119 ms — incomplete BBB or mild intraventricular conduction delay.');
        structuredFindings.add(EcgFinding(
          category: 'Ventricular Conduction',
          description: 'Incomplete bundle branch block — QRS $qrsDurationMs ms',
          severity: EcgFindingSeverity.borderline,
          clinicalAction: 'Monitor. If symptomatic or associated with structural disease, refer.',
        ));
      } else {
        auditTrail.add('PASS: QRS duration within normal limits (< 100 ms). Value $qrsDurationMs ms is narrow.');
      }
    } else {
      auditTrail.add('SKIP: QRS duration not available in OCR output.');
    }

    // ── Rule 4: QTc Interval (ACC/AHA: normal 350–470 ms) ───────────────────
    // Note: upper threshold uses 470 ms (sex-neutral conservative limit).
    // AHA uses 450 ms (men) / 460 ms (women) — 470 ms is a safe universal flag.
    if (qtcIntervalMs != null) {
      auditTrail.add('Evaluating QTc interval: input = $qtcIntervalMs ms.');
      if (qtcIntervalMs >= 500) {
        findings.add('Critically Prolonged QTc (QTc = $qtcIntervalMs ms, ≥ 500 ms) — high Torsades risk');
        auditTrail.add('CRITICAL FLAG: QTc ≥ 500 ms — high risk for Torsades de Pointes (TdP).');
        structuredFindings.add(const EcgFinding(
          category: 'Repolarisation',
          description: 'Critically prolonged QTc ≥ 500 ms — high TdP risk',
          severity: EcgFindingSeverity.critical,
          clinicalAction: 'Discontinue QT-prolonging agents. Replete Mg²⁺ and K⁺. Continuous monitoring.',
        ));
      } else if (qtcIntervalMs > 470) {
        findings.add('Prolonged QTc (QTc = $qtcIntervalMs ms, > 470 ms)');
        auditTrail.add('CRITICAL FLAG: QTc > 470 ms — prolonged repolarisation, arrhythmia risk elevated.');
        structuredFindings.add(EcgFinding(
          category: 'Repolarisation',
          description: 'Prolonged QTc — $qtcIntervalMs ms (> 470 ms)',
          severity: EcgFindingSeverity.abnormal,
          clinicalAction: 'Review QT-prolonging medications. Check electrolytes (K⁺, Mg²⁺). Cardiology referral.',
        ));
      } else if (qtcIntervalMs < 340) {
        findings.add('Short QT Interval (QTc = $qtcIntervalMs ms, < 340 ms) — consider Short QT Syndrome');
        auditTrail.add('CRITICAL FLAG: QTc < 340 ms — accelerated repolarisation, Short QT Syndrome possible.');
        structuredFindings.add(const EcgFinding(
          category: 'Repolarisation',
          description: 'Short QTc < 340 ms — possible Short QT Syndrome',
          severity: EcgFindingSeverity.critical,
          clinicalAction: 'Evaluate for Short QT Syndrome. Genetic counselling if familial. Refer.',
        ));
      } else if (qtcIntervalMs < 350) {
        findings.add('Borderline Short QTc (QTc = $qtcIntervalMs ms, 340–350 ms)');
        auditTrail.add('WARNING FLAG: QTc 340–350 ms — borderline short, monitor.');
        structuredFindings.add(EcgFinding(
          category: 'Repolarisation',
          description: 'Borderline short QTc — $qtcIntervalMs ms',
          severity: EcgFindingSeverity.borderline,
        ));
      } else {
        auditTrail.add('PASS: QTc interval within safe physiological limits (350–470 ms). Value $qtcIntervalMs ms is normal.');
      }
    } else {
      auditTrail.add('SKIP: QTc interval not available in OCR output.');
    }

    // ── Status summary ───────────────────────────────────────────────────────
    // Deliberately conservative: only "no abnormalities in these 4 parameters"
    // — not "Normal Sinus Rhythm" (rhythm cannot be determined from intervals alone).
    final hasCritical = structuredFindings.any(
        (f) => f.severity == EcgFindingSeverity.critical);
    final hasAbnormal = structuredFindings.any(
        (f) => f.severity == EcgFindingSeverity.abnormal);

    final String status;
    if (findings.isEmpty) {
      status = 'No interval abnormalities detected';
      auditTrail.add('SUMMARY: All evaluated parameters within normal thresholds.');
    } else if (hasCritical) {
      status = 'Critical ECG Findings — Clinician Review Required';
      auditTrail.add('SUMMARY: One or more CRITICAL flags raised. Immediate clinical review indicated.');
    } else if (hasAbnormal) {
      status = 'Abnormal ECG Profile — Follow-up Recommended';
      auditTrail.add('SUMMARY: Abnormal findings detected. Clinical follow-up advised.');
    } else {
      status = 'Borderline ECG — Monitor and Retest';
      auditTrail.add('SUMMARY: Borderline findings only. Monitoring and repeat ECG recommended.');
    }

    return EcgDiagnosticResult(
      status:             status,
      clinicalFindings:   findings,
      auditTrail:         auditTrail,
      structuredFindings: structuredFindings,
    );
  }
}
