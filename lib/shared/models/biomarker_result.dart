import 'package:myhealthnumbers/core/models/health_status.dart';

class BiomarkerResult {
  final String label;
  final String canonicalName;
  final double value;
  final String unit;
  final HealthStatus status;
  final String? referenceRange;
  final String? flag;
  final String? interpretation;
  /// The clinical panel detected from the report header context (e.g. "Full Blood Count").
  /// Null if no panel header was detected before this marker.
  final String? panel;

  const BiomarkerResult({
    required this.label,
    required this.canonicalName,
    required this.value,
    required this.unit,
    required this.status,
    this.referenceRange,
    this.flag,
    this.interpretation,
    this.panel,
  });
}
