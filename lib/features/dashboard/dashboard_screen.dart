import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/health_status.dart';
import '../../core/services/calculated_metrics_service.dart';
import '../../presentation/theme.dart';
import '../../providers/readings_provider.dart';
import '../../shared/models/reading.dart';

// ── Helpers ───────────────────────────────────────────────────────────────────

Color _statusColor(HealthStatus s) {
  switch (s) {
    case HealthStatus.normal:
      return kStatusGreen;
    case HealthStatus.caution:
      return kStatusAmber;
    case HealthStatus.high:
      return kStatusRed;
    case HealthStatus.low:
      return kStatusLow;
    case HealthStatus.needsReview:
      return kStatusAmber;
  }
}

Color _statusBg(HealthStatus s) => _statusColor(s).withOpacity(0.12);

Widget _statusChip(HealthStatus s) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: _statusBg(s),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      s.displayName,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: _statusColor(s),
      ),
    ),
  );
}

// ── DashboardScreen ───────────────────────────────────────────────────────────

class DashboardScreen extends ConsumerWidget {
  /// Optional callback to switch the HomeScreen shell to the Scan tab.
  /// When null the widget falls back to context.push('/ocr').
  final VoidCallback? onScanTap;

  const DashboardScreen({super.key, this.onScanTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readingsAsync = ref.watch(readingsStreamProvider);
    final metricsService = ref.watch(calculatedMetricsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('My Health Numbers'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/reminders'),
            tooltip: 'Reminders',
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
            tooltip: 'Settings',
          ),
        ],
      ),
      body: readingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Error loading readings: $e',
                style: const TextStyle(color: kStatusRed)),
          ),
        ),
        data: (readings) {
          if (readings.isEmpty) {
            return _EmptyState(onScanTap: onScanTap);
          }
          return _DashboardContent(
            readings: readings,
            metricsService: metricsService,
            onScanTap: onScanTap,
          );
        },
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback? onScanTap;
  const _EmptyState({this.onScanTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: kPrimary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.monitor_heart_outlined,
                  size: 52, color: kPrimary),
            ),
            const SizedBox(height: 24),
            const Text(
              'No health data yet',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w700, color: kNavy),
            ),
            const SizedBox(height: 8),
            Text(
              'Scan your first lab report or add readings manually to get started.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              icon: const Icon(Icons.document_scanner_outlined, size: 18),
              label: const Text('Scan your first lab report'),
              onPressed: onScanTap ?? () => GoRouter.of(context).push('/ocr'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add manually'),
              onPressed: () => context.push('/biomarker-review'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Main content ──────────────────────────────────────────────────────────────

class _DashboardContent extends StatelessWidget {
  final List<Reading> readings;
  final CalculatedMetricsService metricsService;
  final VoidCallback? onScanTap;

  const _DashboardContent({
    required this.readings,
    required this.metricsService,
    this.onScanTap,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final thisMonth = readings
        .where((r) =>
            r.recordedAt.year == now.year && r.recordedAt.month == now.month)
        .length;
    final needReview = readings
        .where((r) =>
            r.status == HealthStatus.needsReview ||
            r.status == HealthStatus.caution ||
            r.status == HealthStatus.high)
        .length;
    final recent = readings.take(5).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Greeting header
          _GreetingCard(),
          const SizedBox(height: 16),

          // 2. Quick actions
          _QuickActions(onScanTap: onScanTap),
          const SizedBox(height: 16),

          // 3. Summary stats
          _SummaryStats(
            totalReadings: readings.length,
            thisMonth: thisMonth,
            needReview: needReview,
          ),
          const SizedBox(height: 20),

          // 4. Calculated metrics
          _CalculatedMetricsSection(
              readings: readings, metricsService: metricsService),
          const SizedBox(height: 20),

          // 5. Recent readings
          _RecentReadingsSection(readings: recent),
        ],
      ),
    );
  }
}

// ── Greeting card ─────────────────────────────────────────────────────────────

String _formatDate(DateTime dt) {
  const weekdays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];
  final weekday = weekdays[dt.weekday - 1];
  final month = months[dt.month - 1];
  return '$weekday, ${dt.day} $month ${dt.year}';
}

String _formatReadingDate(DateTime dt) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final month = months[dt.month - 1];
  final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final minute = dt.minute.toString().padLeft(2, '0');
  final ampm = dt.hour < 12 ? 'AM' : 'PM';
  return '${dt.day} $month, $hour:$minute $ampm';
}

class _GreetingCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateStr = _formatDate(now);
    final hour = now.hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kNavy, kPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: kPrimary.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Your Health Numbers',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  dateStr,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.monitor_heart,
                color: Colors.white, size: 28),
          ),
        ],
      ),
    );
  }
}

// ── Quick actions ─────────────────────────────────────────────────────────────

class _QuickActions extends StatelessWidget {
  final VoidCallback? onScanTap;
  const _QuickActions({this.onScanTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ActionCard(
            icon: Icons.document_scanner_outlined,
            color: kPrimary,
            label: 'Scan Report',
            subtitle: 'Upload a lab document',
            onTap: onScanTap ?? () => context.push('/ocr'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ActionCard(
            icon: Icons.edit_note_outlined,
            color: kTeal,
            label: 'Add Manual',
            subtitle: 'Enter values directly',
            onTap: () => context.push('/biomarker-review'),
          ),
        ),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: kNavy,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade500,
                    ),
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

// ── Summary stats ─────────────────────────────────────────────────────────────

class _SummaryStats extends StatelessWidget {
  final int totalReadings;
  final int thisMonth;
  final int needReview;

  const _SummaryStats({
    required this.totalReadings,
    required this.thisMonth,
    required this.needReview,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            value: '$totalReadings',
            label: 'Readings',
            color: kPrimary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            value: '$thisMonth',
            label: 'This Month',
            color: kTeal,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            value: '$needReview',
            label: 'Need Review',
            color: needReview > 0 ? kStatusAmber : kStatusGreen,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatCard({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: color,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Calculated metrics ────────────────────────────────────────────────────────

class _CalculatedMetricsSection extends StatelessWidget {
  final List<Reading> readings;
  final CalculatedMetricsService metricsService;

  const _CalculatedMetricsSection({
    required this.readings,
    required this.metricsService,
  });

  Reading? _latest(String canonicalName) {
    final matches = readings
        .where((r) => r.canonicalName.toLowerCase() == canonicalName.toLowerCase())
        .toList();
    if (matches.isEmpty) return null;
    matches.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return matches.first;
  }

  @override
  Widget build(BuildContext context) {
    final insulin = _latest('fasting_insulin');
    final glucose = _latest('fasting_glucose');
    final tg = _latest('triglycerides');
    final hdl = _latest('hdl_cholesterol');
    final weight = _latest('weight');
    final height = _latest('height');

    final homaIr = metricsService.calculateHomaIr(
      fastingInsulinMicroUnitsPerMl: insulin?.value,
      fastingGlucoseMgPerDl: glucose?.value,
    );

    final tgHdl = metricsService.calculateTgHdlRatio(
      triglyceridesMgPerDl: tg?.value,
      hdlMgPerDl: hdl?.value,
    );

    final bmi = metricsService.calculateBmi(
      weightKg: weight?.value,
      heightCm: height?.value,
    );

    final cards = <Widget>[];

    if (homaIr != null) {
      HealthStatus s;
      if (homaIr < 1.5) {
        s = HealthStatus.normal;
      } else if (homaIr < 2.5) {
        s = HealthStatus.caution;
      } else {
        s = HealthStatus.high;
      }
      cards.add(_MetricCard(
        label: 'HOMA-IR',
        value: homaIr.toStringAsFixed(2),
        description: 'Insulin resistance index',
        status: s,
        icon: Icons.bloodtype_outlined,
      ));
    }

    if (tgHdl != null) {
      HealthStatus s;
      if (tgHdl < 2.0) {
        s = HealthStatus.normal;
      } else if (tgHdl < 4.0) {
        s = HealthStatus.caution;
      } else {
        s = HealthStatus.high;
      }
      cards.add(_MetricCard(
        label: 'TG / HDL Ratio',
        value: tgHdl.toStringAsFixed(2),
        description: 'Cardiovascular risk marker',
        status: s,
        icon: Icons.favorite_outline,
      ));
    }

    if (bmi != null) {
      HealthStatus s;
      if (bmi < 18.5) {
        s = HealthStatus.low;
      } else if (bmi < 25.0) {
        s = HealthStatus.normal;
      } else if (bmi < 30.0) {
        s = HealthStatus.caution;
      } else {
        s = HealthStatus.high;
      }
      cards.add(_MetricCard(
        label: 'BMI',
        value: bmi.toStringAsFixed(1),
        description: 'Body Mass Index',
        status: s,
        icon: Icons.monitor_weight_outlined,
      ));
    }

    // If no calculated metrics have data, show a prompt card for BMI
    if (cards.isEmpty) {
      cards.add(_MetricEntryPrompt(
        onAddTap: () => context.push('/biomarker-review'),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              const Icon(Icons.calculate_outlined, size: 18, color: kNavy),
              const SizedBox(width: 6),
              const Text(
                'Calculated Metrics',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: kNavy,
                ),
              ),
            ],
          ),
        ),
        ...cards,
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String description;
  final HealthStatus status;
  final IconData icon;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.description,
    required this.status,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _statusBg(status),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _statusColor(status), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: kNavy,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _statusColor(status),
                ),
              ),
              const SizedBox(height: 2),
              _statusChip(status),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricEntryPrompt extends StatelessWidget {
  final VoidCallback onAddTap;
  const _MetricEntryPrompt({required this.onAddTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kTeal.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: kTeal.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.calculate_outlined, color: kTeal, size: 22),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'HOMA-IR · TG/HDL · BMI',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: kNavy,
                  ),
                ),
                Text(
                  'Add weight, height, glucose & insulin to see your calculated metrics',
                  style: TextStyle(fontSize: 11, color: Color(0xFF718096)),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onAddTap,
            child: const Text('Add', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

// ── Recent readings ───────────────────────────────────────────────────────────

class _RecentReadingsSection extends StatelessWidget {
  final List<Reading> readings;
  const _RecentReadingsSection({required this.readings});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: const [
                Icon(Icons.history, size: 18, color: kNavy),
                SizedBox(width: 6),
                Text(
                  'Recent Readings',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: kNavy,
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () => context.push('/reports'),
              child: const Text('View all', style: TextStyle(fontSize: 13)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              for (int i = 0; i < readings.length; i++) ...[
                _ReadingTile(reading: readings[i]),
                if (i < readings.length - 1)
                  const Divider(height: 1, indent: 60),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadingTile extends StatelessWidget {
  final Reading reading;
  const _ReadingTile({required this.reading});

  @override
  Widget build(BuildContext context) {
    final dateStr = _formatReadingDate(reading.recordedAt);
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _statusBg(reading.status),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.science_outlined,
            color: _statusColor(reading.status), size: 20),
      ),
      title: Text(
        reading.label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: kNavy,
        ),
      ),
      subtitle: Text(
        dateStr,
        style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${reading.value} ${reading.unit}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: kNavy,
            ),
          ),
          const SizedBox(height: 2),
          _statusChip(reading.status),
        ],
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    );
  }
}

// ── Chart point (kept for potential reuse) ────────────────────────────────────

class ReadingChartPoint {
  final DateTime recordedAt;
  final double value;
  const ReadingChartPoint(this.recordedAt, this.value);
}
