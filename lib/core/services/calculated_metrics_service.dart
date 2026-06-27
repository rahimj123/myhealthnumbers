class CalculatedMetricsService {
  double? calculateHomaIr({
    required double? fastingInsulinMicroUnitsPerMl,
    required double? fastingGlucoseMgPerDl,
  }) {
    if (fastingInsulinMicroUnitsPerMl == null || fastingGlucoseMgPerDl == null) return null;
    return fastingInsulinMicroUnitsPerMl * fastingGlucoseMgPerDl / 405.0;
  }

  double? calculateHomaIrMmolL({
    required double? fastingInsulinMicroUnitsPerMl,
    required double? fastingGlucoseMmolL,
  }) {
    if (fastingInsulinMicroUnitsPerMl == null || fastingGlucoseMmolL == null) return null;
    return (fastingGlucoseMmolL * fastingInsulinMicroUnitsPerMl) / 22.5;
  }

  double? calculateTgHdlRatio({
    required double? triglyceridesMgPerDl,
    required double? hdlMgPerDl,
  }) {
    if (triglyceridesMgPerDl == null || hdlMgPerDl == null || hdlMgPerDl == 0) return null;
    return triglyceridesMgPerDl / hdlMgPerDl;
  }

  double? calculateBmi({
    required double? weightKg,
    required double? heightCm,
  }) {
    if (weightKg == null || heightCm == null || heightCm == 0) return null;
    final heightMeters = heightCm / 100.0;
    return weightKg / (heightMeters * heightMeters);
  }
}
