import 'dart:math';

enum UnitCategory { glucose, cholesterol, vitaminD, testosterone, weight, waist, bloodPressure }

class UnitConversionService {
  double convertGlucoseToMmolL(double mgPerDl) => mgPerDl / 18.0;

  double convertGlucoseToMgDl(double mmolPerL) => mmolPerL * 18.0;

  double convertCholesterolToMmolL(double mgPerDl) => mgPerDl / 38.67;

  double convertCholesterolToMgDl(double mmolPerL) => mmolPerL * 38.67;

  double convertVitaminDToNmolL(double ngPerMl) => ngPerMl * 2.496;

  double convertVitaminDToNgMl(double nmolPerL) => nmolPerL / 2.496;

  double convertTestosteroneToNmolL(double ngPerDl) => ngPerDl * 0.0347;

  double convertTestosteroneToNgDl(double nmolPerL) => nmolPerL / 0.0347;

  double convertKgToLbs(double kg) => kg * 2.2046226218;

  double convertLbsToKg(double lbs) => lbs / 2.2046226218;

  double convertCmToInches(double cm) => cm / 2.54;

  double convertInchesToCm(double inches) => inches * 2.54;

  double normalizeBloodPressure(double mmHg) => mmHg;

  double roundTo(double value, int places) {
    final mod = pow(10.0, places);
    return ((value * mod).round().toDouble() / mod);
  }
}
