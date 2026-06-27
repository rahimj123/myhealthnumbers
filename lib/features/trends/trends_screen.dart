import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../core/models/health_status.dart';
import '../../providers/readings_provider.dart';
import '../../presentation/theme.dart';
import '../../shared/models/reading.dart';

// ── Reference ranges for common biomarkers ────────────────────────────────────
class _RefRange {
  final double low;
  final double high;
  final String label;
  const _RefRange(this.low, this.high, this.label);
}

const Map<String, _RefRange> _kRefRanges = {
  'glucose':           _RefRange(3.9,   5.5,   'Normal (3.9–5.5 mmol/L)'),
  'hba1c':             _RefRange(4.0,   5.7,   'Normal (<5.7 %)'),
  'total_cholesterol': _RefRange(0.0,   5.2,   'Normal (<5.2 mmol/L)'),
  'ldl':               _RefRange(0.0,   3.4,   'Optimal (<3.4 mmol/L)'),
  'hdl':               _RefRange(1.0,   3.0,   'Normal (>1.0 mmol/L)'),
  'triglycerides':     _RefRange(0.0,   1.7,   'Normal (<1.7 mmol/L)'),
  'systolic_bp':       _RefRange(90.0,  120.0, 'Normal (90–120 mmHg)'),
  'diastolic_bp':      _RefRange(60.0,  80.0,  'Normal (60–80 mmHg)'),
  'heart_rate':        _RefRange(60.0,  100.0, 'Normal (60–100 bpm)'),
  'bmi':               _RefRange(18.5,  24.9,  'Normal (18.5–24.9)'),
  'creatinine':        _RefRange(62.0,  115.0, 'Normal (62–115 µmol/L)'),
  'tsh':               _RefRange(0.4,   4.0,   'Normal (0.4–4.0 mIU/L)'),
  'vitamin_d':         _RefRange(50.0,  125.0, 'Normal (50–125 nmol/L)'),
  'ferritin':          _RefRange(12.0,  300.0, 'Normal (12–300 µg/L)'),
  'hemoglobin':        _RefRange(120.0, 170.0, 'Normal (120–170 g/L)'),
};

// ── Helpers ───────────────────────────────────────────────────────────────────

String _displayName(String canonicalName) {
  return canonicalName
      .split('_')
      .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

Color _statusColor(HealthStatus status) {
  switch (status) {
    case HealthStatus.normal:      return kStatusGreen;
    case HealthStatus.caution:     return kStatusAmber;
    case HealthStatus.high:        return kStatusRed;
    case HealthStatus.low:         return kStatusLow;
    case HealthStatus.needsReview: return kStatusAmber;
  }
}

// (Range band is handled inline in _TrendsChart via fl_chart BetweenBarsData)

// ── Stat card ─────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Screen ────────────────────────────────────────────────────────────────────

class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key});

  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  String? _selectedCanonical;

  @override
  Widget build(BuildContext context) {
    final readingsAsync = ref.watch(readingsStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Trends')),
      body: readingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Unable to load trends: $e')),
        data: (allReadings) {
          if (allReadings.isEmpty) {
            return _EmptyState(
              message: 'No readings yet',
              detail: 'Add your first health reading to see trends and charts.',
              icon: Icons.show_chart,
            );
          }

          // Unique canonical names preserving first-seen order
          final seenNames = <String>{};
          final canonicalNames = <String>[];
          for (final r in allReadings) {
            if (seenNames.add(r.canonicalName)) {
              canonicalNames.add(r.canonicalName);
            }
          }

          // Default or reset selection
          final String effectiveSelected;
          if (_selectedCanonical != null &&
              canonicalNames.contains(_selectedCanonical)) {
            effectiveSelected = _selectedCanonical!;
          } else {
            effectiveSelected = canonicalNames.first;
            // Schedule state update outside build
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _selectedCanonical = effectiveSelected);
            });
          }

          // Filter + sort oldest → newest for chart
          final filtered = allReadings
              .where((r) => r.canonicalName == effectiveSelected)
              .toList()
            ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));

          final refRange = _kRefRanges[effectiveSelected];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Biomarker selector chips
              _BiomarkerSelector(
                canonicalNames: canonicalNames,
                selected: effectiveSelected,
                onSelected: (name) => setState(() => _selectedCanonical = name),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Chart
                      if (filtered.length >= 2)
                        _TrendsChart(
                          readings: filtered,
                          refRange: refRange,
                          selectedName: effectiveSelected,
                        )
                      else if (filtered.length == 1)
                        _SingleReadingNote(reading: filtered.first)
                      else
                        _EmptyState(
                          message: 'No data for ${_displayName(effectiveSelected)}',
                          detail: 'Add more readings to see a chart.',
                          icon: Icons.bar_chart,
                        ),

                      const SizedBox(height: 16),

                      // Stats
                      if (filtered.isNotEmpty) _StatsRow(readings: filtered),

                      const SizedBox(height: 16),

                      // Reference range info
                      if (refRange != null) _ReferenceRangeBanner(refRange: refRange),
                      if (refRange != null) const SizedBox(height: 20),

                      // History list
                      if (filtered.isNotEmpty) ...[
                        Text(
                          'History',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        _HistoryList(readings: filtered.reversed.toList()),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Biomarker selector ────────────────────────────────────────────────────────

class _BiomarkerSelector extends StatelessWidget {
  final List<String> canonicalNames;
  final String selected;
  final ValueChanged<String> onSelected;

  const _BiomarkerSelector({
    required this.canonicalNames,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: canonicalNames.map((name) {
            final isSelected = name == selected;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(_displayName(name)),
                selected: isSelected,
                onSelected: (_) => onSelected(name),
                selectedColor: kPrimary.withOpacity(0.15),
                checkmarkColor: kPrimary,
                labelStyle: TextStyle(
                  color: isSelected ? kPrimary : Colors.grey.shade700,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  fontSize: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: isSelected ? kPrimary : Colors.grey.shade300,
                  ),
                ),
                backgroundColor: Colors.grey.shade50,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

// ── Chart (fl_chart — MIT, pure Dart, no native layer) ───────────────────────

class _TrendsChart extends StatefulWidget {
  final List<Reading> readings;
  final _RefRange? refRange;
  final String selectedName;

  const _TrendsChart({
    required this.readings,
    required this.refRange,
    required this.selectedName,
  });

  @override
  State<_TrendsChart> createState() => _TrendsChartState();
}

class _TrendsChartState extends State<_TrendsChart> {
  @override
  Widget build(BuildContext context) {
    final readings = widget.readings;
    final refRange = widget.refRange;
    final unit = readings.last.unit;

    // Convert DateTime → epoch-days for fl_chart x-axis (avoids double overflow)
    final firstEpoch = readings.first.recordedAt.millisecondsSinceEpoch.toDouble();
    double toX(DateTime dt) =>
        (dt.millisecondsSinceEpoch.toDouble() - firstEpoch) / 86400000.0;

    final allValues = readings.map((r) => r.value).toList();
    final minVal = allValues.reduce(math.min);
    final maxVal = allValues.reduce(math.max);

    // Y-axis padding
    double yMin = minVal - (maxVal - minVal) * 0.2;
    double yMax = maxVal + (maxVal - minVal) * 0.2;
    if (refRange != null) {
      yMin = math.min(yMin, refRange.low - (refRange.high - refRange.low) * 0.3);
      yMax = math.max(yMax, refRange.high + (refRange.high - refRange.low) * 0.3);
    }
    if (yMin == yMax) { yMin -= 1; yMax += 1; }

    // Main line spots
    final mainSpots = readings
        .asMap()
        .entries
        .map((e) => FlSpot(toX(e.value.recordedAt), e.value.value))
        .toList();

    // Reference band — upper and lower lines (invisible, used for BetweenBarsData)
    final List<LineChartBarData> bars = [];

    if (refRange != null) {
      final highSpots = readings
          .map((r) => FlSpot(toX(r.recordedAt), refRange.high))
          .toList();
      final lowSpots = readings
          .map((r) => FlSpot(toX(r.recordedAt), refRange.low))
          .toList();

      // High boundary (index 0)
      bars.add(LineChartBarData(
        spots: highSpots,
        isCurved: false,
        color: Colors.transparent,
        barWidth: 0,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(show: false),
      ));
      // Low boundary (index 1)
      bars.add(LineChartBarData(
        spots: lowSpots,
        isCurved: false,
        color: kTeal.withOpacity(0.4),
        barWidth: 1,
        dotData: const FlDotData(show: false),
        dashArray: [4, 4],
        belowBarData: BarAreaData(show: false),
      ));
    }

    // Main line (last index)
    bars.add(LineChartBarData(
      spots: mainSpots,
      isCurved: true,
      curveSmoothness: 0.3,
      color: kPrimary,
      barWidth: 2.5,
      isStrokeCapRound: true,
      dotData: FlDotData(
        show: true,
        getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
          radius: 4,
          color: Colors.white,
          strokeWidth: 2,
          strokeColor: kPrimary,
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [kPrimary.withOpacity(0.12), kPrimary.withOpacity(0.0)],
        ),
      ),
    ));

    // Between-bars shading for reference range
    final List<BetweenBarsData> betweenBars = refRange != null
        ? [
            BetweenBarsData(
              fromIndex: 0,
              toIndex: 1,
              color: kTeal.withOpacity(0.1),
            )
          ]
        : [];

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 8),
              child: Text(
                '${_displayName(widget.selectedName)}${unit.isNotEmpty ? ' ($unit)' : ''}',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: kNavy,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            SizedBox(
              height: 220,
              child: LineChart(
                LineChartData(
                  minY: yMin,
                  maxY: yMax,
                  lineBarsData: bars,
                  betweenBarsData: betweenBars,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: const Color(0xFFEEEEEE),
                      strokeWidth: 0.8,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: readings.length > 1
                            ? (toX(readings.last.recordedAt) -
                                    toX(readings.first.recordedAt)) /
                                (readings.length > 5 ? 4 : readings.length - 1)
                            : 1,
                        getTitlesWidget: (value, meta) {
                          final ms = (value * 86400000 + firstEpoch).round();
                          final dt = DateTime.fromMillisecondsSinceEpoch(ms);
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              DateFormat('MMM d').format(dt),
                              style: const TextStyle(
                                  fontSize: 9, color: Color(0xFF9E9E9E)),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 42,
                        getTitlesWidget: (value, meta) {
                          if (value == meta.max || value == meta.min) {
                            return const SizedBox.shrink();
                          }
                          final formatted = value == value.roundToDouble()
                              ? value.toInt().toString()
                              : value.toStringAsFixed(1);
                          return Text(
                            formatted,
                            style: const TextStyle(
                                fontSize: 9, color: Color(0xFF9E9E9E)),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    handleBuiltInTouches: true,
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => kNavy,
                      getTooltipItems: (spots) => spots.map((s) {
                        // Only show tooltip for the main line (last bar)
                        if (s.barIndex != bars.length - 1) {
                          return LineTooltipItem('', const TextStyle());
                        }
                        final ms =
                            (s.x * 86400000 + firstEpoch).round();
                        final dt = DateTime.fromMillisecondsSinceEpoch(ms);
                        final dateStr = DateFormat('MMM d').format(dt);
                        final valStr = s.y == s.y.roundToDouble()
                            ? s.y.toStringAsFixed(0)
                            : s.y.toStringAsFixed(1);
                        return LineTooltipItem(
                          '$dateStr\n$valStr $unit',
                          const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ),
            if (refRange != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Container(
                    width: 18,
                    height: 2,
                    color: kTeal.withOpacity(0.4),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Normal range: ${refRange.label}',
                    style: const TextStyle(fontSize: 10, color: kTeal),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Stats row ─────────────────────────────────────────────────────────────────

class _StatsRow extends StatelessWidget {
  final List<Reading> readings;
  const _StatsRow({required this.readings});

  @override
  Widget build(BuildContext context) {
    final values = readings.map((r) => r.value).toList();
    final latest = values.last;
    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final avg = values.reduce((a, b) => a + b) / values.length;
    final unit = readings.last.unit;

    String fmt(double v) =>
        (v == v.roundToDouble()) ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

    return Row(
      children: [
        _StatCard(label: 'Latest',  value: '${fmt(latest)} $unit',  color: kPrimary),
        _StatCard(label: 'Min',     value: '${fmt(minVal)} $unit',  color: kStatusLow),
        _StatCard(label: 'Max',     value: '${fmt(maxVal)} $unit',  color: kStatusRed),
        _StatCard(label: 'Average', value: '${fmt(avg)} $unit',     color: kTeal),
      ],
    );
  }
}

// ── Reference range banner ────────────────────────────────────────────────────

class _ReferenceRangeBanner extends StatelessWidget {
  final _RefRange refRange;
  const _ReferenceRangeBanner({required this.refRange});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: kTeal.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kTeal.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 16, color: kTeal),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Reference range: ${refRange.label}',
              style: const TextStyle(fontSize: 12, color: kTeal),
            ),
          ),
        ],
      ),
    );
  }
}

// ── History list ──────────────────────────────────────────────────────────────

class _HistoryList extends StatelessWidget {
  final List<Reading> readings;
  const _HistoryList({required this.readings});

  @override
  Widget build(BuildContext context) {
    if (readings.isEmpty) return const SizedBox.shrink();
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: readings.length,
      separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade200),
      itemBuilder: (context, index) {
        final r = readings[index];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          title: Text(
            '${r.value} ${r.unit}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: kNavy),
          ),
          subtitle: Text(
            DateFormat('MMM d, y  h:mm a').format(r.recordedAt),
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          trailing: _StatusChip(status: r.status),
        );
      },
    );
  }
}

class _StatusChip extends StatelessWidget {
  final HealthStatus status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        status.displayName,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

// ── Single reading note ───────────────────────────────────────────────────────

class _SingleReadingNote extends StatelessWidget {
  final Reading reading;
  const _SingleReadingNote({required this.reading});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const Icon(Icons.info_outline, color: kPrimary, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Only one reading available',
                    style: TextStyle(fontWeight: FontWeight.w600, color: kNavy),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Add at least two readings to display a trend chart. '
                    'Current: ${reading.value} ${reading.unit}',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final String message;
  final String detail;
  final IconData icon;

  const _EmptyState({
    required this.message,
    required this.detail,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              message,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }
}
