import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthnumbers/core/services/health_status_engine.dart';
import 'package:myhealthnumbers/core/models/health_status.dart';

void main() {
  final engine = HealthStatusEngine();

  test('HbA1c normal range', () {
    expect(engine.evaluate('HbA1c', 5.2), HealthStatus.normal);
  });

  test('HOMA-IR caution range', () {
    expect(engine.evaluate('HOMA-IR', 2.0), HealthStatus.caution);
  });
}
