import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthnumbers/core/services/biomarker_synonym_engine.dart';

void main() {
  final engine = BiomarkerSynonymEngine();

  test('resolve canonical name for HbA1c synonym', () {
    expect(engine.resolveCanonicalName('Glycated Hemoglobin'), 'hba1c');
  });

  test('resolve canonical name for fasting glucose synonym', () {
    expect(engine.resolveCanonicalName('Blood Glucose'), 'fasting_glucose');
  });
}
