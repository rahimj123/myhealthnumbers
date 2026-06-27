enum HealthStatus {
  normal,
  caution,
  high,
  low,
  needsReview,
}

extension HealthStatusX on HealthStatus {
  String get displayName {
    switch (this) {
      case HealthStatus.normal:
        return 'Normal';
      case HealthStatus.caution:
        return 'Caution';
      case HealthStatus.high:
        return 'High';
      case HealthStatus.low:
        return 'Low';
      case HealthStatus.needsReview:
        return 'Needs Review';
    }
  }
}
