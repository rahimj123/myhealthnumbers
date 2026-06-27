import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../presentation/theme.dart';
import 'ecg_measurement.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ECG Interval Gauge
// Shows a horizontal bar with colored zones (normal / borderline / abnormal)
// and an indicator for the measured value.
// ─────────────────────────────────────────────────────────────────────────────

class EcgIntervalGauge extends StatelessWidget {
  final String label;
  final double value;
  final String unit;
  final double minDisplay;
  final double maxDisplay;
  final EcgValueStatus? status;
  final List<GaugeZone> zones;
  final String? normalRange;

  const EcgIntervalGauge({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.minDisplay,
    required this.maxDisplay,
    this.status,
    required this.zones,
    this.normalRange,
  });

  // ── Factories for each common parameter ─────────────────────────────────────

  factory EcgIntervalGauge.heartRate(double bpm, EcgValueStatus? status) =>
      EcgIntervalGauge(
        label: 'Heart Rate',
        value: bpm,
        unit: 'bpm',
        minDisplay: 30,
        maxDisplay: 200,
        status: status,
        normalRange: '60 – 100 bpm',
        zones: const [
          GaugeZone(
              start: 30, end: 50, color: Color(0xFFB71C1C), label: 'Brady'),
          GaugeZone(start: 50, end: 60, color: Color(0xFFF57F17), label: ''),
          GaugeZone(
              start: 60, end: 100, color: Color(0xFF2E7D32), label: 'Normal'),
          GaugeZone(start: 100, end: 150, color: Color(0xFFF57F17), label: ''),
          GaugeZone(
              start: 150, end: 200, color: Color(0xFFB71C1C), label: 'Tachy'),
        ],
      );

  factory EcgIntervalGauge.prInterval(double ms, EcgValueStatus? status) =>
      EcgIntervalGauge(
        label: 'PR Interval',
        value: ms,
        unit: 'ms',
        minDisplay: 80,
        maxDisplay: 320,
        status: status,
        normalRange: '120 – 200 ms',
        zones: const [
          GaugeZone(
              start: 80, end: 120, color: Color(0xFFF57F17), label: 'Short'),
          GaugeZone(
              start: 120, end: 200, color: Color(0xFF2E7D32), label: 'Normal'),
          GaugeZone(
              start: 200, end: 280, color: Color(0xFFF57F17), label: '1° AVB'),
          GaugeZone(
              start: 280, end: 320, color: Color(0xFFB71C1C), label: 'Long'),
        ],
      );

  factory EcgIntervalGauge.qrsDuration(double ms, EcgValueStatus? status) =>
      EcgIntervalGauge(
        label: 'QRS Duration',
        value: ms,
        unit: 'ms',
        minDisplay: 60,
        maxDisplay: 220,
        status: status,
        normalRange: '< 120 ms',
        zones: const [
          GaugeZone(
              start: 60, end: 120, color: Color(0xFF2E7D32), label: 'Normal'),
          GaugeZone(
              start: 120, end: 160, color: Color(0xFFF57F17), label: 'IBBB'),
          GaugeZone(
              start: 160, end: 200, color: Color(0xFFE65100), label: 'BBB'),
          GaugeZone(
              start: 200, end: 220, color: Color(0xFFB71C1C), label: 'Wide'),
        ],
      );

  factory EcgIntervalGauge.qtcInterval(double ms, EcgValueStatus? status) =>
      EcgIntervalGauge(
        label: 'QTc (Bazett)',
        value: ms,
        unit: 'ms',
        minDisplay: 280,
        maxDisplay: 560,
        status: status,
        normalRange: '350 – 440 ms',
        zones: const [
          GaugeZone(
              start: 280, end: 350, color: Color(0xFFF57F17), label: 'Short'),
          GaugeZone(
              start: 350, end: 440, color: Color(0xFF2E7D32), label: 'Normal'),
          GaugeZone(
              start: 440,
              end: 480,
              color: Color(0xFFF57F17),
              label: 'Borderline'),
          GaugeZone(
              start: 480, end: 500, color: Color(0xFFE65100), label: '↑ Risk'),
          GaugeZone(
              start: 500,
              end: 560,
              color: Color(0xFFB71C1C),
              label: 'TdP Risk'),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final valueColor = _statusColor(status);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: kNavy,
                ),
              ),
              Row(
                children: [
                  Text(
                    '${value.toStringAsFixed(0)} $unit',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: valueColor,
                    ),
                  ),
                  if (normalRange != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      '($normalRange)',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade500),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 28,
            child: CustomPaint(
              painter: _GaugePainter(
                value: value,
                minDisplay: minDisplay,
                maxDisplay: maxDisplay,
                zones: zones,
                indicatorColor: valueColor,
              ),
              size: const Size(double.infinity, 28),
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(EcgValueStatus? s) {
    switch (s) {
      case EcgValueStatus.critical:
        return kStatusRed;
      case EcgValueStatus.abnormal:
        return const Color(0xFFE65100);
      case EcgValueStatus.borderline:
        return kStatusAmber;
      default:
        return kStatusGreen;
    }
  }
}

class GaugeZone {
  final double start;
  final double end;
  final Color color;
  final String label;

  const GaugeZone({
    required this.start,
    required this.end,
    required this.color,
    required this.label,
  });
}

class _GaugePainter extends CustomPainter {
  final double value;
  final double minDisplay;
  final double maxDisplay;
  final List<GaugeZone> zones;
  final Color indicatorColor;

  const _GaugePainter({
    required this.value,
    required this.minDisplay,
    required this.maxDisplay,
    required this.zones,
    required this.indicatorColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const barHeight = 10.0;
    final barTop = (size.height - barHeight) / 2;
    final totalRange = maxDisplay - minDisplay;
    final radius = Radius.circular(barHeight / 2);

    // Draw zones
    for (final zone in zones) {
      final x1 = _toX(zone.start, size.width, totalRange);
      final x2 = _toX(zone.end, size.width, totalRange);
      final paint = Paint()
        ..color = zone.color.withOpacity(0.25)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(x1, barTop, x2, barTop + barHeight,
            topLeft: x1 == 0 ? radius : Radius.zero,
            bottomLeft: x1 == 0 ? radius : Radius.zero,
            topRight: x2 == size.width ? radius : Radius.zero,
            bottomRight: x2 == size.width ? radius : Radius.zero),
        paint,
      );
      // Zone borders
      final borderPaint = Paint()
        ..color = zone.color.withOpacity(0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5;
      canvas.drawLine(
        Offset(x1, barTop),
        Offset(x1, barTop + barHeight),
        borderPaint,
      );
    }

    // Draw indicator needle
    final indicatorX =
        _toX(value.clamp(minDisplay, maxDisplay), size.width, totalRange);
    final indicatorPaint = Paint()
      ..color = indicatorColor
      ..style = PaintingStyle.fill;

    // Triangle pointer above bar
    final path = Path();
    path.moveTo(indicatorX, barTop - 4);
    path.lineTo(indicatorX - 5, barTop - 11);
    path.lineTo(indicatorX + 5, barTop - 11);
    path.close();
    canvas.drawPath(path, indicatorPaint);

    // Vertical line through bar
    canvas.drawLine(
      Offset(indicatorX, barTop - 1),
      Offset(indicatorX, barTop + barHeight + 1),
      Paint()
        ..color = indicatorColor
        ..strokeWidth = 2,
    );
  }

  double _toX(double val, double width, double totalRange) {
    return ((val - minDisplay) / totalRange) * width;
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.value != value;
}

// ─────────────────────────────────────────────────────────────────────────────
// ECG Axis Compass
// Circular dial showing normal, LAD, RAD, and extreme axis zones.
// Indicator needle points to the measured QRS axis.
// ─────────────────────────────────────────────────────────────────────────────

class EcgAxisCompass extends StatelessWidget {
  final double? axisValue;
  final EcgValueStatus? status;

  const EcgAxisCompass({super.key, this.axisValue, this.status});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'QRS Axis',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: kNavy,
              ),
            ),
            if (axisValue != null)
              Text(
                '${axisValue!.toStringAsFixed(0)}°',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _axisColor(axisValue!),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: SizedBox(
            width: 140,
            height: 140,
            child: CustomPaint(
              painter: _AxisCompassPainter(axisValue: axisValue),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Legend(color: kStatusGreen, label: 'Normal (−30° to +90°)'),
            const SizedBox(width: 12),
            _Legend(color: kStatusAmber, label: 'LAD / RAD'),
            const SizedBox(width: 12),
            _Legend(color: kStatusRed, label: 'Extreme'),
          ],
        ),
      ],
    );
  }

  Color _axisColor(double axis) {
    if (axis < -90 || axis > 180) return kStatusRed;
    if (axis < -30 || axis > 90) return kStatusAmber;
    return kStatusGreen;
  }
}

class _AxisCompassPainter extends CustomPainter {
  final double? axisValue;

  const _AxisCompassPainter({this.axisValue});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;

    // Draw the circular zones (sweeping arcs)
    // Normal: -30° to +90° (120° arc)
    // LAD: -30° to -90° (60° arc)
    // LAD extreme: -90° to -180°/180° (90° arc)
    // RAD: +90° to +180° (90° arc)
    void drawArc(double startDeg, double sweepDeg, Color color) {
      final paint = Paint()
        ..color = color.withOpacity(0.22)
        ..style = PaintingStyle.fill;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(
          Rect.fromCircle(center: center, radius: radius),
          _degToRad(startDeg - 90),
          _degToRad(sweepDeg),
          false,
        )
        ..close();
      canvas.drawPath(path, paint);
    }

    // Normal zone: -30 → +90 (sweep 120°)
    drawArc(-30, 120, kStatusGreen);
    // LAD: -30 → -90 (sweep -60°)
    drawArc(-90, 60, kStatusAmber);
    // RAD: +90 → +180 (sweep 90°)
    drawArc(90, 90, kStatusAmber);
    // Extreme: -90 → -180 (sweep -90°)
    drawArc(-180, 90, kStatusRed);

    // Outer ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.grey.shade300
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Tick marks and labels at key angles
    final labelAngles = {
      0: '0°',
      90: '+90°',
      -90: '−90°',
      180: '±180°',
      -30: '−30°',
    };
    for (final entry in labelAngles.entries) {
      final rad = _degToRad(entry.key.toDouble() - 90);
      final tickStart = Offset(
        center.dx + (radius - 4) * math.cos(rad),
        center.dy + (radius - 4) * math.sin(rad),
      );
      final tickEnd = Offset(
        center.dx + (radius + 4) * math.cos(rad),
        center.dy + (radius + 4) * math.sin(rad),
      );
      canvas.drawLine(
        tickStart,
        tickEnd,
        Paint()
          ..color = Colors.grey.shade500
          ..strokeWidth = 1,
      );
    }

    // Cross-hairs
    final crossPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 0.5;
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      crossPaint,
    );

    // Needle (if value present)
    if (axisValue != null) {
      final needleRad = _degToRad(axisValue! - 90);
      final needleColor = _axisColor(axisValue!);
      final needlePaint = Paint()
        ..color = needleColor
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        center,
        Offset(
          center.dx + (radius - 10) * math.cos(needleRad),
          center.dy + (radius - 10) * math.sin(needleRad),
        ),
        needlePaint,
      );
      // Hub dot
      canvas.drawCircle(
        center,
        4,
        Paint()..color = needleColor,
      );
    }
  }

  Color _axisColor(double axis) {
    if (axis < -90 || axis > 180) return kStatusRed;
    if (axis < -30 || axis > 90) return kStatusAmber;
    return kStatusGreen;
  }

  double _degToRad(double deg) => deg * math.pi / 180;

  @override
  bool shouldRepaint(_AxisCompassPainter old) => old.axisValue != axisValue;
}

// ─────────────────────────────────────────────────────────────────────────────
// ECG 12-Lead ST Grid
// Displays all 12 leads in a 4×3 grid with color-coded ST elevation/depression.
// ─────────────────────────────────────────────────────────────────────────────

class EcgStLeadGrid extends StatelessWidget {
  final Map<String, double> stChanges;

  const EcgStLeadGrid({super.key, required this.stChanges});

  static const _leadOrder = [
    ['I', 'aVR', 'V1', 'V4'],
    ['II', 'aVL', 'V2', 'V5'],
    ['III', 'aVF', 'V3', 'V6'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ST SEGMENTS — 12 LEADS',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: kNavy,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        for (final row in _leadOrder) ...[
          Row(
            children: row.map((lead) {
              final val = _getStValue(lead);
              return Expanded(child: _buildLeadCell(lead, val));
            }).toList(),
          ),
          const SizedBox(height: 4),
        ],
        const SizedBox(height: 8),
        _buildLegend(),
      ],
    );
  }

  double? _getStValue(String lead) {
    for (final entry in stChanges.entries) {
      if (entry.key.toUpperCase() == lead.toUpperCase()) return entry.value;
    }
    return null;
  }

  Widget _buildLeadCell(String lead, double? stValue) {
    Color bgColor;
    Color textColor;
    String valueText;

    if (stValue == null) {
      bgColor = Colors.grey.shade100;
      textColor = Colors.grey.shade400;
      valueText = '—';
    } else if (stValue >= 2.0) {
      bgColor = kStatusRed.withOpacity(0.15);
      textColor = kStatusRed;
      valueText = '+${stValue.toStringAsFixed(1)}';
    } else if (stValue >= 1.0) {
      bgColor = const Color(0xFFFFF3E0);
      textColor = const Color(0xFFE65100);
      valueText = '+${stValue.toStringAsFixed(1)}';
    } else if (stValue >= 0.5) {
      bgColor = kStatusAmber.withOpacity(0.1);
      textColor = kStatusAmber;
      valueText = '+${stValue.toStringAsFixed(1)}';
    } else if (stValue <= -1.0) {
      bgColor = const Color(0xFFF3E5F5);
      textColor = const Color(0xFF6A1B9A);
      valueText = stValue.toStringAsFixed(1);
    } else if (stValue <= -0.5) {
      bgColor = const Color(0xFFF3E5F5).withOpacity(0.5);
      textColor = const Color(0xFF7B1FA2);
      valueText = stValue.toStringAsFixed(1);
    } else {
      bgColor = kStatusGreen.withOpacity(0.08);
      textColor = kStatusGreen;
      valueText = stValue.toStringAsFixed(1);
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: textColor.withOpacity(0.2), width: 1),
      ),
      child: Column(
        children: [
          Text(
            lead,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            valueText,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        _Legend(color: kStatusGreen, label: 'Normal (≈0 mm)'),
        _Legend(color: kStatusAmber, label: 'Elevation ≥0.5'),
        _Legend(color: kStatusRed, label: 'Elevation ≥1.0'),
        _Legend(color: const Color(0xFF6A1B9A), label: 'Depression'),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ECG Summary Strip — compact numerical summary for cardiologist view
// ─────────────────────────────────────────────────────────────────────────────

class EcgSummaryStrip extends StatelessWidget {
  final EcgMeasurements measurements;

  const EcgSummaryStrip({super.key, required this.measurements});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: kNavy,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          if (measurements.ventricularRate != null)
            _StripValue(
              label: 'HR',
              value: measurements.ventricularRate!.toStringAsFixed(0),
              unit: 'bpm',
              status: measurements.ventricularRateStatus,
            ),
          if (measurements.prInterval != null)
            _StripValue(
              label: 'PR',
              value: measurements.prInterval!.toStringAsFixed(0),
              unit: 'ms',
              status: measurements.prIntervalStatus,
            ),
          if (measurements.qrsDuration != null)
            _StripValue(
              label: 'QRS',
              value: measurements.qrsDuration!.toStringAsFixed(0),
              unit: 'ms',
              status: measurements.qrsDurationStatus,
            ),
          if (measurements.qtcInterval != null)
            _StripValue(
              label: 'QTc',
              value: measurements.qtcInterval!.toStringAsFixed(0),
              unit: 'ms',
              status: measurements.qtcStatus,
            ),
          if (measurements.qrsAxis != null)
            _StripValue(
              label: 'Axis',
              value: '${measurements.qrsAxis!.toStringAsFixed(0)}°',
              unit: '',
              status: measurements.axisStatus,
            ),
        ],
      ),
    );
  }
}

class _StripValue extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final EcgValueStatus? status;

  const _StripValue({
    required this.label,
    required this.value,
    required this.unit,
    this.status,
  });

  @override
  Widget build(BuildContext context) {
    final color = _color(status);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.white.withOpacity(0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        if (unit.isNotEmpty)
          Text(
            unit,
            style: TextStyle(
              fontSize: 9,
              color: Colors.white.withOpacity(0.5),
            ),
          ),
      ],
    );
  }

  Color _color(EcgValueStatus? s) {
    switch (s) {
      case EcgValueStatus.critical:
        return kStatusRed;
      case EcgValueStatus.abnormal:
        return const Color(0xFFFF8A65);
      case EcgValueStatus.borderline:
        return kStatusAmber;
      default:
        return const Color(0xFF81C784);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ECG Cardiologist Report Card
// Full structured tabular report in the style used by cardiologists.
// ─────────────────────────────────────────────────────────────────────────────

class EcgCardiologistReportCard extends StatelessWidget {
  final EcgMeasurements measurements;
  final String overallImpression;

  const EcgCardiologistReportCard({
    super.key,
    required this.measurements,
    required this.overallImpression,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader('CARDIOLOGIST REPORT FORMAT'),
            const SizedBox(height: 12),
            _buildTable(context),
            const Divider(height: 20),
            const Text(
              'INTERPRETATION',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: kNavy,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7FA),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                overallImpression,
                style: const TextStyle(
                  fontSize: 13,
                  color: kNavy,
                  height: 1.4,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTable(BuildContext context) {
    final m = measurements;
    final rows = <_TableRow>[];

    // Rate
    if (m.ventricularRate != null) {
      rows.add(_TableRow(
        param: 'Ventricular Rate',
        value: '${m.ventricularRate!.toStringAsFixed(0)} bpm',
        normal: '60 – 100 bpm',
        status: m.ventricularRateStatus,
      ));
    }
    if (m.atrialRate != null && m.atrialRate != m.ventricularRate) {
      rows.add(_TableRow(
        param: 'Atrial Rate',
        value: '${m.atrialRate!.toStringAsFixed(0)} bpm',
        normal: '60 – 100 bpm',
        status: m.ventricularRateStatus,
      ));
    }

    // Rhythm
    if (m.rhythmText != null) {
      rows.add(_TableRow(
        param: 'Rhythm',
        value: m.rhythmText!,
        normal: 'Normal Sinus Rhythm',
        status: m.rhythmStatus,
      ));
    }

    // PR
    if (m.prInterval != null) {
      rows.add(_TableRow(
        param: 'PR Interval',
        value: '${m.prInterval!.toStringAsFixed(0)} ms',
        normal: '120 – 200 ms',
        status: m.prIntervalStatus,
      ));
    }

    // QRS
    if (m.qrsDuration != null) {
      rows.add(_TableRow(
        param: 'QRS Duration',
        value: '${m.qrsDuration!.toStringAsFixed(0)} ms',
        normal: '< 120 ms',
        status: m.qrsDurationStatus,
      ));
    }

    // QT / QTc
    if (m.qtInterval != null) {
      rows.add(_TableRow(
        param: 'QT Interval',
        value: '${m.qtInterval!.toStringAsFixed(0)} ms',
        normal: '350 – 450 ms',
        status: null,
      ));
    }
    if (m.qtcBazett != null) {
      rows.add(_TableRow(
        param: 'QTc (Bazett)',
        value: '${m.qtcBazett!.toStringAsFixed(0)} ms',
        normal: '350 – 440 ms',
        status: m.qtcStatus,
      ));
    }
    if (m.qtcFridericia != null) {
      rows.add(_TableRow(
        param: 'QTc (Fridericia)',
        value: '${m.qtcFridericia!.toStringAsFixed(0)} ms',
        normal: '350 – 430 ms',
        status: m.qtcStatus,
      ));
    }
    if (m.rrInterval != null) {
      rows.add(_TableRow(
        param: 'RR Interval',
        value: '${m.rrInterval!.toStringAsFixed(0)} ms',
        normal: '600 – 1000 ms',
        status: null,
      ));
    }

    // Axis
    if (m.pAxis != null) {
      rows.add(_TableRow(
        param: 'P-wave Axis',
        value: '${m.pAxis!.toStringAsFixed(0)}°',
        normal: '0° to +75°',
        status: null,
      ));
    }
    if (m.qrsAxis != null) {
      rows.add(_TableRow(
        param: 'QRS Axis',
        value: '${m.qrsAxis!.toStringAsFixed(0)}°',
        normal: '−30° to +90°',
        status: m.axisStatus,
      ));
    }
    if (m.tAxis != null) {
      rows.add(_TableRow(
        param: 'T-wave Axis',
        value: '${m.tAxis!.toStringAsFixed(0)}°',
        normal: '0° to +90°',
        status: null,
      ));
    }

    // Conduction
    if (m.rbbbPresent == true) {
      rows.add(const _TableRow(
        param: 'RBBB',
        value: 'Present',
        normal: 'Absent',
        status: EcgValueStatus.abnormal,
      ));
    }
    if (m.lbbbPresent == true) {
      rows.add(const _TableRow(
        param: 'LBBB',
        value: 'Present',
        normal: 'Absent',
        status: EcgValueStatus.abnormal,
      ));
    }

    if (rows.isEmpty) return const SizedBox.shrink();

    return Table(
      columnWidths: const {
        0: FlexColumnWidth(2),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(2),
        3: FlexColumnWidth(1),
      },
      children: [
        // Header
        TableRow(
          decoration: BoxDecoration(color: kNavy.withOpacity(0.06)),
          children: ['Parameter', 'Measured', 'Normal Range', 'Status']
              .map((h) => Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    child: Text(
                      h,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: kNavy,
                      ),
                    ),
                  ))
              .toList(),
        ),
        ...rows.map((row) => TableRow(
              children: [
                _cell(row.param, bold: true),
                _cell(row.value, color: _statusColor(row.status)),
                _cell(row.normal),
                _statusCell(row.status),
              ],
            )),
      ],
    );
  }

  Widget _cell(String text, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
          color: color ?? Colors.grey.shade800,
        ),
      ),
    );
  }

  Widget _statusCell(EcgValueStatus? status) {
    if (status == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        child: Text('—', style: TextStyle(fontSize: 12, color: Colors.grey)),
      );
    }
    String label;
    Color bg;
    switch (status) {
      case EcgValueStatus.critical:
        label = '●';
        bg = kStatusRed;
        break;
      case EcgValueStatus.abnormal:
        label = '●';
        bg = const Color(0xFFE65100);
        break;
      case EcgValueStatus.borderline:
        label = '●';
        bg = kStatusAmber;
        break;
      default:
        label = '●';
        bg = kStatusGreen;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: Text(label, style: TextStyle(color: bg, fontSize: 14)),
    );
  }

  Color _statusColor(EcgValueStatus? s) {
    switch (s) {
      case EcgValueStatus.critical:
        return kStatusRed;
      case EcgValueStatus.abnormal:
        return const Color(0xFFE65100);
      case EcgValueStatus.borderline:
        return kStatusAmber;
      default:
        return Colors.grey.shade800;
    }
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: kNavy,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _TableRow {
  final String param;
  final String value;
  final String normal;
  final EcgValueStatus? status;

  const _TableRow({
    required this.param,
    required this.value,
    required this.normal,
    required this.status,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared helpers
// ─────────────────────────────────────────────────────────────────────────────

class _Legend extends StatelessWidget {
  final Color color;
  final String label;

  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, color: color.withOpacity(0.7)),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
      ],
    );
  }
}
