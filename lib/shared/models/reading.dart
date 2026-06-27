import 'package:myhealthnumbers/core/models/health_status.dart';

class Reading {
  final String id;
  final String label;
  final String canonicalName;
  final double value;
  final String unit;
  final DateTime recordedAt;
  final HealthStatus status;

  /// The ID of the report this reading was extracted from.
  /// Null when the reading was entered manually.
  /// Links back to the `reports` table — use this for longitudinal tracking
  /// ("which report produced this LDL reading?").
  final String? reportId;

  /// Human-readable source label, e.g. "AKUH Karachi", "Maroondah Hospital".
  /// Displayed in the Trends screen tooltip and the reading detail view.
  final String? labName;

  Reading({
    required this.id,
    required this.label,
    required this.canonicalName,
    required this.value,
    required this.unit,
    required this.recordedAt,
    required this.status,
    this.reportId,
    this.labName,
  });

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'label': label,
      'canonical_name': canonicalName,
      'value': value,
      'unit': unit,
      'recorded_at': recordedAt.toIso8601String(),
      'status': status.name,
      'report_id': reportId,
      'lab_name': labName,
    };
  }

  factory Reading.fromMap(Map<String, Object?> map) {
    return Reading(
      id: map['id'] as String,
      label: map['label'] as String,
      canonicalName: map['canonical_name'] as String,
      value: (map['value'] as num).toDouble(),
      unit: map['unit'] as String,
      recordedAt: DateTime.parse(map['recorded_at'] as String),
      status: HealthStatus.values.firstWhere(
        (item) => item.name == map['status'],
        orElse: () => HealthStatus.needsReview,
      ),
      reportId: map['report_id'] as String?,
      labName: map['lab_name'] as String?,
    );
  }

  /// Returns a copy of this Reading with updated fields.
  Reading copyWith({
    String? reportId,
    String? labName,
    HealthStatus? status,
  }) {
    return Reading(
      id: id,
      label: label,
      canonicalName: canonicalName,
      value: value,
      unit: unit,
      recordedAt: recordedAt,
      status: status ?? this.status,
      reportId: reportId ?? this.reportId,
      labName: labName ?? this.labName,
    );
  }
}
