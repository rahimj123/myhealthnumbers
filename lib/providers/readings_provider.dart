import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myhealthnumbers/core/database/database_service.dart';
import 'package:myhealthnumbers/core/security/local_security_service.dart';
import 'package:myhealthnumbers/core/services/calculated_metrics_service.dart';
import 'package:myhealthnumbers/data/repositories/readings_repository.dart';
import 'package:myhealthnumbers/shared/models/reading.dart';

// ── Security / DB / Repo ──────────────────────────────────────────────────────

final localSecurityServiceProvider = Provider<LocalSecurityService>((ref) {
  return LocalSecurityService();
});

final databaseServiceProvider = Provider<DatabaseService>((ref) {
  final service = DatabaseService();
  ref.onDispose(() => service.close());
  return service;
});

final readingsRepoProvider = Provider<ReadingsRepository>((ref) {
  final repo = ReadingsRepository(
    databaseService: ref.watch(databaseServiceProvider),
    securityService: ref.watch(localSecurityServiceProvider),
  );
  ref.onDispose(() => repo.dispose());
  return repo;
});

// ── Stream of all readings ────────────────────────────────────────────────────

final readingsStreamProvider = StreamProvider.autoDispose<List<Reading>>((ref) {
  final repo = ref.watch(readingsRepoProvider);
  return repo.watchAll();
});

// ── Calculated metrics service ────────────────────────────────────────────────

/// Provides a singleton [CalculatedMetricsService] that performs local,
/// deterministic HOMA-IR, TG/HDL ratio, and BMI calculations.
final calculatedMetricsProvider = Provider<CalculatedMetricsService>((ref) {
  return CalculatedMetricsService();
});

// ── Helper: filter readings by canonical name ─────────────────────────────────
//
// NOTE: Because [readingsStreamProvider] is async (StreamProvider), a
// synchronous Provider.family cannot depend on it directly without the stream
// having already emitted a value.
//
// Use the helper function [readingsByCanonical] below when you have a
// synchronous [List<Reading>] in hand (e.g. inside a `.when(data: ...)` block),
// or watch [readingsByCanonicalProvider] in a ConsumerWidget that can handle
// the AsyncValue lifecycle.

/// Filters [readings] to those whose [Reading.canonicalName] matches
/// [canonicalName] (case-insensitive), sorted newest-first.
///
/// Example:
/// ```dart
/// final glucoseReadings = readingsByCanonical(
///   readings,
///   'fasting_glucose',
/// );
/// ```
List<Reading> readingsByCanonical(
  List<Reading> readings,
  String canonicalName,
) {
  final lower = canonicalName.toLowerCase();
  final filtered =
      readings.where((r) => r.canonicalName.toLowerCase() == lower).toList();
  filtered.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
  return filtered;
}

/// AsyncValue-aware provider family. Watches [readingsStreamProvider] and
/// returns the filtered list for the given [canonicalName]. The provider emits
/// an empty list while loading or on error, so callers do not need to handle
/// AsyncValue themselves for simple UI cases.
///
/// Example:
/// ```dart
/// final glucoseReadings = ref.watch(
///   readingsByCanonicalProvider('fasting_glucose'),
/// );
/// ```
final readingsByCanonicalProvider =
    Provider.family<List<Reading>, String>((ref, canonicalName) {
  final asyncReadings = ref.watch(readingsStreamProvider);
  return asyncReadings.maybeWhen(
    data: (list) => readingsByCanonical(list, canonicalName),
    orElse: () => const [],
  );
});
