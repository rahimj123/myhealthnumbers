import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthnumbers/core/services/calculated_metrics_service.dart';

void main() {
  final service = CalculatedMetricsService();

  test('calculates HOMA-IR deterministically', () {
    expect(
      service.calculateHomaIr(
        fastingInsulinMicroUnitsPerMl: 9.0,
        fastingGlucoseMgPerDl: 90.0,
      ),
      closeTo(2.0, 0.001),
    );
  });

  test('calculates HOMA-IR with mmol/L glucose', () {
    expect(
      service.calculateHomaIrMmolL(
        fastingGlucoseMmolL: 5.0,
        fastingInsulinMicroUnitsPerMl: 9.0,
      ),
      closeTo(2.0, 0.01),
    );
  });

  test('HOMA-IR returns null when glucose is null', () {
    expect(
      service.calculateHomaIr(
        fastingInsulinMicroUnitsPerMl: 9.0,
        fastingGlucoseMgPerDl: null,
      ),
      isNull,
    );
  });

  test('HOMA-IR returns null when insulin is null', () {
    expect(
      service.calculateHomaIr(
        fastingInsulinMicroUnitsPerMl: null,
        fastingGlucoseMgPerDl: 90.0,
      ),
      isNull,
    );
  });

  test('calculates TG/HDL ratio deterministically', () {
    expect(
      service.calculateTgHdlRatio(
        triglyceridesMgPerDl: 120.0,
        hdlMgPerDl: 40.0,
      ),
      closeTo(3.0, 0.001),
    );
  });

  test('TG/HDL returns null when triglycerides is null', () {
    expect(
      service.calculateTgHdlRatio(
        triglyceridesMgPerDl: null,
        hdlMgPerDl: 40.0,
      ),
      isNull,
    );
  });

  test('TG/HDL returns null when HDL is null', () {
    expect(
      service.calculateTgHdlRatio(
        triglyceridesMgPerDl: 120.0,
        hdlMgPerDl: null,
      ),
      isNull,
    );
  });

  test('calculates BMI deterministically', () {
    expect(
      service.calculateBmi(weightKg: 80.0, heightCm: 180.0),
      closeTo(24.69, 0.01),
    );
  });

  test('BMI returns null when weight is null', () {
    expect(service.calculateBmi(weightKg: null, heightCm: 180.0), isNull);
  });

  test('BMI returns null when height is null', () {
    expect(service.calculateBmi(weightKg: 80.0, heightCm: null), isNull);
  });

  test('BMI returns null when height is zero', () {
    expect(service.calculateBmi(weightKg: 80.0, heightCm: 0), isNull);
  });
}
