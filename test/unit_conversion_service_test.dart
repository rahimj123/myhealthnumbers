import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthnumbers/core/services/unit_conversion_service.dart';

void main() {
  final service = UnitConversionService();

  test('glucose conversion mg/dL to mmol/L', () {
    expect(service.convertGlucoseToMmolL(180.0), closeTo(10.0, 0.001));
  });

  test('vitamin D conversion ng/mL to nmol/L', () {
    expect(service.convertVitaminDToNmolL(30.0), closeTo(74.88, 0.01));
  });

  test('weight conversion kg to lbs', () {
    expect(service.convertKgToLbs(10.0), closeTo(22.046, 0.001));
  });
}
