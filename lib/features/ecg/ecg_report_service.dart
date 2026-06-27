import 'ecg_measurement.dart';

/// Generates the structured plain-text ECG report used in clinical printouts.
class EcgReportService {
  static const String _border =
      '╔═══════════════════════════════════════════════════╗';
  static const String _borderBottom =
      '╚═══════════════════════════════════════════════════╝';
  static const String _title =
      '║          MY HEALTH NUMBERS — ECG REPORT           ║';
  static const String _footerLine =
      '═══════════════════════════════════════════════════════════════';

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Generates a full structured ECG report string.
  String generateReport(EcgInterpretationResult result) {
    final buf = StringBuffer();
    final m = result.measurements;

    // Header
    buf.writeln(_border);
    buf.writeln(_title);
    buf.writeln(_borderBottom);
    buf.writeln();

    // Overall impression
    buf.writeln('OVERALL IMPRESSION');
    buf.writeln('══════════════════');
    buf.writeln(result.overallImpression);
    if (result.requiresEmergentAction) {
      buf.writeln(
          '⚠ EMERGENT ACTION REQUIRED — notify cardiologist immediately');
    }
    buf.writeln();

    // Measured parameters
    buf.writeln('MEASURED PARAMETERS');
    buf.writeln('═══════════════════');
    buf.writeln(_formatRate('Ventricular Rate', m.ventricularRate));
    if (m.atrialRate != null) {
      buf.writeln(_formatRate('Atrial Rate     ', m.atrialRate));
    }
    buf.writeln(_formatPr(m.prInterval));
    buf.writeln(_formatQrs(m.qrsDuration));
    buf.writeln(_formatMs('QT Interval     ', m.qtInterval, unit: ' ms'));
    buf.writeln(_formatQtc('QTc (Bazett)    ', m.qtcBazett));
    if (m.qtcFridericia != null) {
      buf.writeln(_formatQtc('QTc (Fridericia)', m.qtcFridericia));
    }
    buf.writeln(_formatAxis('QRS Axis        ', m.qrsAxis));
    if (m.pAxis != null) {
      buf.writeln(_formatMs('P Axis          ', m.pAxis, unit: '°'));
    }
    if (m.tAxis != null) {
      buf.writeln(_formatMs('T Axis          ', m.tAxis, unit: '°'));
    }
    buf.writeln();

    // Rhythm
    buf.writeln('RHYTHM');
    buf.writeln('══════');
    buf.writeln(m.rhythmText ?? 'Not specified');
    if (m.lbbbPresent == true) {
      buf.writeln('Left Bundle Branch Block (LBBB) present');
    }
    if (m.rbbbPresent == true) {
      buf.writeln('Right Bundle Branch Block (RBBB) present');
    }
    buf.writeln();

    // Computer interpretation
    buf.writeln('COMPUTER INTERPRETATION');
    buf.writeln('═══════════════════════');
    buf.writeln(m.machineInterpretation ?? 'Not available');
    buf.writeln();

    // Clinical findings
    buf.writeln('CLINICAL FINDINGS');
    buf.writeln('═════════════════');

    // Sort findings: critical → abnormal → borderline → normal
    final sorted = List<EcgFinding>.from(result.findings)
      ..sort((a, b) => b.severity.index.compareTo(a.severity.index));

    if (sorted.isEmpty) {
      buf.writeln('[NORMAL ✅] No significant findings identified.');
    } else {
      for (final finding in sorted) {
        final label = _severityLabel(finding.severity);
        buf.writeln('$label ${finding.description}');
        if (finding.clinicalAction != null) {
          buf.writeln('             Action: ${finding.clinicalAction}');
        }
        buf.writeln();
      }
    }

    // Disclaimer
    buf.writeln('CLINICAL CORRELATION');
    buf.writeln('════════════════════');
    buf.writeln('⚕  This ECG analysis is for informational purposes only.');
    buf.writeln(
        '   Automated ECG interpretation requires physician over-read.');
    buf.writeln(
        '   Computer-generated interpretations must be verified clinically.');
    buf.writeln();
    buf.writeln(
        '   ACC/AHA Guidelines: A normal ECG does not exclude ACS.');
    buf.writeln(
        '   ECG sensitivity for acute MI on a single tracing: 45–60%.');
    buf.writeln(
        '   Serial ECGs every 15–30 min are recommended when symptoms persist.');
    buf.writeln(_footerLine);

    return buf.toString();
  }

  // ---------------------------------------------------------------------------
  // Private formatters
  // ---------------------------------------------------------------------------

  String _val(double? v, {String unit = ''}) =>
      v != null ? '${v.toStringAsFixed(0)}$unit' : '—';

  String _formatRate(String label, double? rate) {
    final value = _val(rate, unit: ' bpm');
    String status = '—';
    if (rate != null) {
      if (rate < 60) {
        status = 'BRADYCARDIA';
      } else if (rate <= 100) {
        status = 'NORMAL';
      } else {
        status = 'TACHYCARDIA';
      }
    }
    return '${label.padRight(18)}: ${value.padRight(20)} [$status]';
  }

  String _formatPr(double? pr) {
    final value = _val(pr, unit: ' ms');
    String status = '—';
    if (pr != null) {
      if (pr < 120) {
        status = 'SHORT <120ms';
      } else if (pr <= 200) {
        status = 'NORMAL';
      } else {
        status = 'PROLONGED >200ms';
      }
    }
    return '${'PR Interval'.padRight(18)}: ${value.padRight(20)} [$status]';
  }

  String _formatQrs(double? qrs) {
    final value = _val(qrs, unit: ' ms');
    String status = '—';
    if (qrs != null) {
      status = qrs < 120 ? 'NORMAL' : 'WIDE ≥120ms';
    }
    return '${'QRS Duration'.padRight(18)}: ${value.padRight(20)} [$status]';
  }

  String _formatMs(String label, double? val, {String unit = ' ms'}) {
    return '${label.padRight(18)}: ${_val(val, unit: unit).padRight(20)}';
  }

  String _formatQtc(String label, double? qtc) {
    final value = _val(qtc, unit: ' ms');
    String status = '—';
    if (qtc != null) {
      if (qtc < 350) {
        status = 'SHORT';
      } else if (qtc < 440) {
        status = 'NORMAL';
      } else if (qtc < 500) {
        status = 'BORDERLINE';
      } else {
        status = 'CRITICAL ≥500ms';
      }
    }
    return '${label.padRight(18)}: ${value.padRight(20)} [$status]';
  }

  String _formatAxis(String label, double? axis) {
    final value = _val(axis, unit: '°');
    String status = '—';
    if (axis != null) {
      if (axis >= -30 && axis <= 90) {
        status = 'NORMAL';
      } else if (axis > -90 && axis < -30) {
        status = 'LAD';
      } else if (axis > 90 && axis <= 180) {
        status = 'RAD';
      } else {
        status = 'EXTREME';
      }
    }
    return '${label.padRight(18)}: ${value.padRight(20)} [$status]';
  }

  String _severityLabel(EcgFindingSeverity severity) {
    switch (severity) {
      case EcgFindingSeverity.critical:
        return '[CRITICAL ⚠]';
      case EcgFindingSeverity.abnormal:
        return '[ABNORMAL 🔴]';
      case EcgFindingSeverity.borderline:
        return '[BORDERLINE ⚠]';
      case EcgFindingSeverity.normal:
        return '[NORMAL ✅]';
    }
  }
}
