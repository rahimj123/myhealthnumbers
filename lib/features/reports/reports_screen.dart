import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../presentation/theme.dart';
import '../../core/models/health_status.dart';
import '../../shared/models/reading.dart';
import '../../providers/readings_provider.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readingsAsync = ref.watch(readingsStreamProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('My Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add report',
            onPressed: () => context.push('/add-report'),
          ),
        ],
      ),
      body: readingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kPrimary)),
        error: (e, _) => _ErrorState(message: e.toString()),
        data: (readings) {
          if (readings.isEmpty) return const _EmptyState();
          return _ReadingsList(readings: readings);
        },
      ),
    );
  }
}

// ── Empty state ────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.assignment_outlined,
              size: 72,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 20),
            const Text(
              'No reports yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: kNavy,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Scan a lab report to get started',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: () => context.push('/ocr'),
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Scan Now'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Error state ────────────────────────────────────────────────────────────────

class _ErrorState extends StatelessWidget {
  final String message;
  const _ErrorState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: kStatusRed, size: 48),
            const SizedBox(height: 12),
            Text(
              'Failed to load readings',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: kNavy),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Grouped list ───────────────────────────────────────────────────────────────

class _ReadingsList extends ConsumerStatefulWidget {
  final List<Reading> readings;
  const _ReadingsList({required this.readings});

  @override
  ConsumerState<_ReadingsList> createState() => _ReadingsListState();
}

class _ReadingsListState extends ConsumerState<_ReadingsList> {
  // Map of date-key → list of readings
  List<MapEntry<String, List<Reading>>> _grouped = [];

  @override
  void initState() {
    super.initState();
    _grouped = _groupByDate(widget.readings);
  }

  @override
  void didUpdateWidget(_ReadingsList old) {
    super.didUpdateWidget(old);
    _grouped = _groupByDate(widget.readings);
  }

  List<MapEntry<String, List<Reading>>> _groupByDate(List<Reading> readings) {
    final map = <String, List<Reading>>{};
    for (final r in readings) {
      final key = DateFormat('d MMMM yyyy').format(r.recordedAt);
      map.putIfAbsent(key, () => []).add(r);
    }
    return map.entries.toList();
  }

  Future<void> _handleDismiss(Reading reading, String dateKey) async {
    final repo = ref.read(readingsRepoProvider);

    // Optimistically remove from UI — the stream update will confirm
    await repo.deleteReading(reading.id);

    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${reading.label} removed'),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Undo',
          textColor: kTeal,
          onPressed: () async {
            await repo.addReading(reading);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: _grouped.length,
      itemBuilder: (context, groupIndex) {
        final group = _grouped[groupIndex];
        final dateLabel = group.key;
        final items = group.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                dateLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: kNavy,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: List.generate(items.length, (itemIndex) {
                  final reading = items[itemIndex];
                  return Column(
                    children: [
                      Dismissible(
                        key: ValueKey(reading.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: kStatusRed.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.delete_outline,
                            color: kStatusRed,
                          ),
                        ),
                        confirmDismiss: (_) async {
                          return await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Delete Reading'),
                                  content: Text(
                                    'Remove "${reading.label}" from your records?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(true),
                                      child: const Text(
                                        'Delete',
                                        style: TextStyle(color: kStatusRed),
                                      ),
                                    ),
                                  ],
                                ),
                              ) ??
                              false;
                        },
                        onDismissed: (_) =>
                            _handleDismiss(reading, dateLabel),
                        child: ListTile(
                          leading: _StatusCircle(status: reading.status),
                          title: Text(
                            reading.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: kNavy,
                            ),
                          ),
                          subtitle: Text(
                            '${reading.value} ${reading.unit}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          trailing: _StatusChip(status: reading.status),
                        ),
                      ),
                      if (itemIndex < items.length - 1)
                        Divider(
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                          color: Colors.grey.shade100,
                        ),
                    ],
                  );
                }),
              ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

// ── Small widgets ──────────────────────────────────────────────────────────────

class _StatusCircle extends StatelessWidget {
  final HealthStatus status;
  const _StatusCircle({required this.status});

  Color get _color {
    switch (status) {
      case HealthStatus.normal:
        return kStatusGreen;
      case HealthStatus.caution:
      case HealthStatus.needsReview:
        return kStatusAmber;
      case HealthStatus.high:
        return kStatusRed;
      case HealthStatus.low:
        return kStatusLow;
    }
  }

  IconData get _icon {
    switch (status) {
      case HealthStatus.normal:
        return Icons.check_circle_outline;
      case HealthStatus.caution:
        return Icons.info_outline;
      case HealthStatus.needsReview:
        return Icons.help_outline;
      case HealthStatus.high:
        return Icons.arrow_upward;
      case HealthStatus.low:
        return Icons.arrow_downward;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: _color.withOpacity(0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(_icon, color: _color, size: 18),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final HealthStatus status;
  const _StatusChip({required this.status});

  Color get _color {
    switch (status) {
      case HealthStatus.normal:
        return kStatusGreen;
      case HealthStatus.caution:
      case HealthStatus.needsReview:
        return kStatusAmber;
      case HealthStatus.high:
        return kStatusRed;
      case HealthStatus.low:
        return kStatusLow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.displayName,
        style: TextStyle(
          color: _color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
