import '../models/health_status.dart';

class HealthRule {
  final double? lowerBound;
  final double? upperBound;
  final HealthStatus status;

  const HealthRule({this.lowerBound, this.upperBound, required this.status});

  bool matches(double value) {
    final lowerOk = lowerBound == null || value >= lowerBound!;
    final upperOk = upperBound == null || value < upperBound!;
    return lowerOk && upperOk;
  }
}

class HealthStatusEngine {
  // Rules keyed by "canonicalName" or "canonicalName_mmol", "canonicalName_mgdl", etc.
  final Map<String, List<HealthRule>> _rules = {};

  HealthStatusEngine() {
    _registerRules();
  }

  void addRule(String biomarker, HealthRule rule) {
    _rules.putIfAbsent(biomarker, () => []).add(rule);
  }

  void _addRules(String key, List<HealthRule> rules) {
    _rules[key] = rules;
  }

  /// Evaluate a biomarker value and return its health status.
  HealthStatus evaluate(String canonicalName, double value,
      {String unit = ''}) {
    final u = unit.toLowerCase();
    final key = _resolveKey(_normaliseCanonicalName(canonicalName), value, u);
    final rules = _rules[key];
    if (rules == null) return HealthStatus.needsReview;
    for (final rule in rules) {
      if (rule.matches(value)) return rule.status;
    }
    return HealthStatus.needsReview;
  }

  /// Returns a human-readable reference range string for the given biomarker.
  String getReferenceRangeText(String canonicalName, {String unit = ''}) {
    final u = unit.toLowerCase();
    final key = _resolveKey(_normaliseCanonicalName(canonicalName), null, u);
    switch (key) {
      // fasting_glucose
      case 'fasting_glucose_mmol':
        return 'Normal: 3.9–5.5 mmol/L | Caution: 5.6–6.9 | High: ≥7.0';
      case 'fasting_glucose_mgdl':
        return 'Normal: 70–99 mg/dL | Caution: 100–125 | High: ≥126';
      // hba1c
      case 'hba1c':
        return 'Normal: <5.7% | Caution: 5.7–6.4% | High: ≥6.5%';
      // fasting_insulin
      case 'fasting_insulin':
        return 'Normal: <12 mIU/L | Caution: 12–25 | High: ≥25';
      // total_cholesterol
      case 'total_cholesterol_mmol':
        return 'Normal: <5.2 mmol/L | Caution: 5.2–6.2 | High: ≥6.2';
      case 'total_cholesterol_mgdl':
        return 'Normal: <200 mg/dL | Caution: 200–239 | High: ≥240';
      // ldl
      case 'ldl_mmol':
        return 'Normal: <3.4 mmol/L | Caution: 3.4–4.1 | High: ≥4.1';
      case 'ldl_mgdl':
        return 'Normal: <130 mg/dL | Caution: 130–159 | High: ≥160';
      // hdl
      case 'hdl_mmol':
        return 'Low: <1.0 mmol/L | Caution: 1.0–1.5 | Normal: ≥1.6';
      case 'hdl_mgdl':
        return 'Low: <40 mg/dL | Normal: 40–59 | High: ≥60';
      // triglycerides
      case 'triglycerides_mmol':
        return 'Normal: <1.7 mmol/L | Caution: 1.7–2.3 | High: ≥2.3';
      case 'triglycerides_mgdl':
        return 'Normal: <150 mg/dL | Caution: 150–199 | High: ≥200';
      // hs_crp
      case 'hs_crp':
        return 'Normal: <1.0 mg/L | Caution: 1.0–3.0 | High: ≥3.0';
      // vitamin_d
      case 'vitamin_d_nmol':
        return 'Low: <50 nmol/L | Caution: 50–75 | Normal: ≥75';
      case 'vitamin_d_ngml':
        return 'Low: <20 ng/mL | Caution: 20–30 | Normal: ≥30';
      // vitamin_b12
      case 'vitamin_b12_pmol':
        return 'Low: <148 pmol/L | Caution: 148–221 | Normal: ≥221';
      case 'vitamin_b12_pgml':
        return 'Low: <200 pg/mL | Caution: 200–300 | Normal: ≥300';
      // folate
      case 'folate_nmol':
        return 'Low: <7 nmol/L | Normal: ≥7';
      case 'folate_ngml':
        return 'Low: <3 ng/mL | Normal: ≥3';
      // ferritin
      case 'ferritin':
        return 'Low: <15 µg/L | Normal: 15–300 | High: ≥300';
      // uric_acid
      case 'uric_acid_mmol':
        return 'Low: <0.15 mmol/L | Normal: 0.15–0.42 | High: ≥0.42';
      case 'uric_acid_mgdl':
        return 'Low: <2.5 mg/dL | Normal: 2.5–7.0 | High: ≥7.0';
      // creatinine
      case 'creatinine_umol':
        return 'Normal: <110 µmol/L | Caution: 110–130 | High: ≥130';
      case 'creatinine_mgdl':
        return 'Normal: <1.24 mg/dL | Caution: 1.24–1.47 | High: ≥1.47';
      // egfr
      case 'egfr':
        return 'Normal: ≥90 mL/min/1.73m² | Caution: 60–89 | Low: <60';
      // urea
      case 'urea_mmol':
        return 'Low: <2.5 mmol/L | Normal: 2.5–7.5 | High: >7.5';
      case 'urea_mgdl':
        return 'Low: <7 mg/dL | Normal: 7–21 | High: >21';
      // alt
      case 'alt':
        return 'Normal: <40 U/L | Caution: 40–80 | High: ≥80';
      // ast
      case 'ast':
        return 'Normal: <40 U/L | Caution: 40–80 | High: ≥80';
      // ggt
      case 'ggt':
        return 'Normal: <65 U/L | Caution: 65–100 | High: ≥100';
      // alp
      case 'alp':
        return 'Normal: <130 U/L | Caution: 130–200 | High: ≥200';
      // vldl (NCEP ATP III)
      case 'vldl_mgdl':
        return 'Normal: <30 mg/dL | High: ≥30';
      // bilirubin (total)
      case 'bilirubin_umol':
        return 'Normal: <21 µmol/L | Caution: 21–34 | High: ≥34';
      case 'bilirubin_mgdl':
        return 'Normal: <1.2 mg/dL | Caution: 1.2–2.0 | High: ≥2.0';
      // bilirubin direct
      case 'bilirubin_direct_umol':
        return 'Normal: <7 µmol/L | High: ≥7';
      case 'bilirubin_direct_mgdl':
        return 'Normal: <0.2 mg/dL | High: ≥0.2';
      // bilirubin indirect
      case 'bilirubin_indirect_umol':
        return 'Normal: <14 µmol/L | High: ≥14';
      case 'bilirubin_indirect_mgdl':
        return 'Normal: <0.8 mg/dL | High: ≥0.8';
      // albumin
      case 'albumin_gl':
        return 'Low: <35 g/L | Normal: 35–52 | High: ≥52';
      case 'albumin_gdl':
        return 'Low: <3.5 g/dL | Normal: 3.5–5.2 | High: ≥5.2';
      // total_protein
      case 'total_protein_gl':
        return 'Low: <60 g/L | Normal: 60–80 | High: ≥80';
      case 'total_protein_gdl':
        return 'Low: <6.0 g/dL | Normal: 6.0–8.0 | High: ≥8.0';
      // electrolytes
      case 'sodium':
        return 'Low: <136 mmol/L | Normal: 136–145 | High: >145';
      case 'potassium':
        return 'Low: <3.5 mmol/L | Normal: 3.5–5.1 | High: >5.1';
      case 'chloride':
        return 'Low: <98 mmol/L | Normal: 98–107 | High: >107';
      case 'bicarbonate':
        return 'Low: <22 mmol/L | Normal: 22–29 | High: >29';
      // calcium
      case 'calcium_mmol':
        return 'Low: <2.1 mmol/L | Normal: 2.1–2.6 | High: >2.6';
      case 'calcium_mgdl':
        return 'Low: <8.4 mg/dL | Normal: 8.4–10.4 | High: >10.4';
      // magnesium
      case 'magnesium_mmol':
        return 'Low: <0.7 mmol/L | Normal: 0.7–1.0 | High: >1.0';
      case 'magnesium_mgdl':
        return 'Low: <1.7 mg/dL | Normal: 1.7–2.4 | High: >2.4';
      // phosphate
      case 'phosphate_mmol':
        return 'Low: <0.8 mmol/L | Normal: 0.8–1.5 | High: >1.5';
      case 'phosphate_mgdl':
        return 'Low: <2.5 mg/dL | Normal: 2.5–4.5 | High: >4.5';
      // thyroid
      case 'tsh':
        return 'Low: <0.4 mU/L | Normal: 0.4–4.0 | High: >4.0';
      case 'free_t4_pmol':
        return 'Low: <12 pmol/L | Normal: 12–22 | High: >22';
      case 'free_t4_ngdl':
        return 'Low: <0.9 ng/dL | Normal: 0.9–1.7 | High: >1.7';
      case 'free_t3':
        return 'Low: <4.0 pmol/L | Normal: 4.0–6.8 | High: >6.8';
      // hormones
      case 'testosterone_nmol':
        return 'Low: <8.0 nmol/L | Normal: 8.0–30.0 | High: >30.0';
      case 'testosterone_ngdl':
        return 'Low: <230 ng/dL | Normal: 230–900 | High: >900';
      case 'shbg':
        return 'Low: <10 nmol/L | Normal: 10–57 | High: >57';
      case 'cortisol_nmol':
        return 'Low: <100 nmol/L | Normal: 100–620 | High: >620';
      case 'cortisol_ugdl':
        return 'Low: <3.6 µg/dL | Normal: 3.6–22.4 | High: >22.4';
      // CBC
      case 'haemoglobin_gl':
        return 'Low: <130 g/L | Normal: 130–175 | High: >175';
      case 'haemoglobin_gdl':
        return 'Low: <13.0 g/dL | Normal: 13.0–17.5 | High: >17.5';
      case 'haematocrit':
        return 'Low: <38% | Normal: 38–52% | High: >52%';
      case 'haematocrit_fraction':
        return 'Low: <0.38 l/l | Normal: 0.38–0.52 | High: >0.52';
      case 'wbc':
        return 'Low: <4.0 ×10⁹/L | Normal: 4.0–11.0 | High: >11.0';
      case 'rbc':
        return 'Low: <4.0 ×10¹²/L | Normal: 4.0–5.5 | High: >5.5';
      case 'platelets':
        return 'Low: <150 ×10⁹/L | Normal: 150–400 | High: >400';
      // CBC indices
      case 'mcv':
        return 'Low: <80 fl | Normal: 80–98 | High: >98';
      case 'mch':
        return 'Low: <27.0 pg | Normal: 27.0–32.0 | High: >32.0';
      case 'mchc':
        return 'Low: <310 g/L | Normal: 310–350 | High: >350';
      case 'rdw':
        return 'Low: <12.2% | Normal: 12.2–14.6% | High: >14.6%';
      // CBC differential
      case 'neutrophils':
        return 'Low: <2.0 ×10⁹/L | Normal: 2.0–7.5 | High: >7.5';
      case 'lymphocytes':
        return 'Low: <1.0 ×10⁹/L | Normal: 1.0–4.0 | High: >4.0';
      case 'monocytes':
        return 'Low: <0.2 ×10⁹/L | Normal: 0.2–0.8 | High: >0.8';
      case 'eosinophils':
        return 'Normal: <0.4 ×10⁹/L | High: ≥0.4';
      case 'basophils':
        return 'Normal: <0.2 ×10⁹/L | High: ≥0.2';
      // esr
      case 'esr':
        return 'Normal: <20 mm/hr | Caution: 20–50 | High: ≥50';
      // IgE (adult)
      case 'ige':
        return 'Normal: <100 IU/mL | Caution: 100–300 | High: ≥300';
      // APRI score
      case 'apri_score':
        return 'Normal: <0.5 | Caution: 0.5–1.0 | High: ≥1.0';
      // Non-HDL cholesterol
      case 'non_hdl_mmol':
        return 'Normal: <3.9 mmol/L | High: ≥3.9';
      case 'non_hdl_mgdl':
        return 'Normal: <150 mg/dL | High: ≥150';
      // Cholesterol/HDL ratio
      case 'cholesterol_hdl_ratio':
        return 'Normal: <4.5 | High: ≥4.5';
      // HbA1c IFCC (mmol/mol)
      case 'hba1c_ifcc':
        return 'Normal: <39 mmol/mol | Caution: 39–47 | High: ≥48';
      // Anion gap
      case 'anion_gap':
        return 'Low: <5 mmol/L | Normal: 5–15 | High: >15';
      // Active B12 (holotranscobalamin)
      case 'active_b12':
        return 'Low: <23 pmol/L | Normal: 23–100 | High: >100';
      // psa
      case 'psa':
        return 'Normal: <4.0 µg/L | Caution: 4.0–10.0 | High: ≥10.0';
      // calculated
      case 'homa_ir':
        return 'Normal: <1.0 | Caution: 1.0–2.5 | High: ≥2.5';
      case 'tg_hdl_ratio':
        return 'Normal: <1.5 | Caution: 1.5–3.0 | High: ≥3.0';
      case 'igf1':
        return 'Low: <15 nmol/L | Normal: 15–45 | High: >45';
      default:
        return ''; // caller shows 'Not available' or uses glossary fallback
    }
  }

  // ── Key resolution ───────────────────────────────────────────────────────────

  /// Returns the rule-set key for a given canonical name, value and unit.
  /// [value] may be null when called from getReferenceRangeText.
  String _resolveKey(String canonicalName, double? value, String u) {
    switch (canonicalName) {
      // --- fasting_glucose ---
      case 'fasting_glucose':
        if (u.contains('mmol')) return 'fasting_glucose_mmol';
        if (u.contains('mg')) return 'fasting_glucose_mgdl';
        // heuristic: values >20 are almost certainly mg/dL
        if (value != null && value > 20) return 'fasting_glucose_mgdl';
        return 'fasting_glucose_mmol';

      // --- hba1c (always %) ---
      case 'hba1c':
        return 'hba1c';

      // --- fasting_insulin ---
      case 'fasting_insulin':
        return 'fasting_insulin';

      // --- total_cholesterol ---
      case 'total_cholesterol':
        if (u.contains('mmol')) return 'total_cholesterol_mmol';
        if (u.contains('mg')) return 'total_cholesterol_mgdl';
        if (value != null && value > 30) return 'total_cholesterol_mgdl';
        return 'total_cholesterol_mmol';

      // --- ldl ---
      case 'ldl':
        if (u.contains('mmol')) return 'ldl_mmol';
        if (u.contains('mg')) return 'ldl_mgdl';
        if (value != null && value > 30) return 'ldl_mgdl';
        return 'ldl_mmol';

      // --- hdl ---
      case 'hdl':
        if (u.contains('mmol')) return 'hdl_mmol';
        if (u.contains('mg')) return 'hdl_mgdl';
        if (value != null && value > 10) return 'hdl_mgdl';
        return 'hdl_mmol';

      // --- triglycerides ---
      case 'triglycerides':
        if (u.contains('mmol')) return 'triglycerides_mmol';
        if (u.contains('mg')) return 'triglycerides_mgdl';
        if (value != null && value > 20) return 'triglycerides_mgdl';
        return 'triglycerides_mmol';

      // --- hs_crp (mg/L) ---
      case 'hs_crp':
        return 'hs_crp';

      // --- vitamin_d ---
      case 'vitamin_d':
        if (u.contains('nmol')) return 'vitamin_d_nmol';
        if (u.contains('ng')) return 'vitamin_d_ngml';
        if (value != null && value > 40) return 'vitamin_d_nmol';
        return 'vitamin_d_ngml';

      // --- vitamin_b12 ---
      case 'vitamin_b12':
        if (u.contains('pmol')) return 'vitamin_b12_pmol';
        if (u.contains('pg')) return 'vitamin_b12_pgml';
        if (value != null && value > 400) return 'vitamin_b12_pgml';
        return 'vitamin_b12_pmol';

      // --- folate ---
      case 'folate':
        if (u.contains('nmol')) return 'folate_nmol';
        if (u.contains('ng')) return 'folate_ngml';
        if (value != null && value > 20) return 'folate_nmol';
        return 'folate_ngml';

      // --- ferritin (µg/L and ng/mL same scale) ---
      case 'ferritin':
        return 'ferritin';

      // --- uric_acid ---
      case 'uric_acid':
        if (u.contains('mmol')) return 'uric_acid_mmol';
        if (u.contains('mg')) return 'uric_acid_mgdl';
        if (value != null && value > 2) return 'uric_acid_mgdl';
        return 'uric_acid_mmol';

      // --- creatinine ---
      case 'creatinine':
        if (u.contains('µmol') || u.contains('umol')) return 'creatinine_umol';
        if (u.contains('mg')) return 'creatinine_mgdl';
        if (value != null && value > 20) return 'creatinine_umol';
        return 'creatinine_mgdl';

      // --- egfr ---
      case 'egfr':
        return 'egfr';

      // --- urea ---
      case 'urea':
        if (u.contains('mmol')) return 'urea_mmol';
        if (u.contains('mg')) return 'urea_mgdl';
        if (value != null && value > 25) return 'urea_mgdl';
        return 'urea_mmol';

      // --- liver enzymes ---
      case 'alt':
        return 'alt';
      case 'ast':
        return 'ast';
      case 'ggt':
        return 'ggt';
      case 'alp':
        return 'alp';

      // --- vldl (NCEP mg/dL) ---
      case 'vldl':
        return 'vldl_mgdl'; // AKUH and all PK labs report in mg/dL

      // --- bilirubin ---
      case 'bilirubin':
        if (u.contains('µmol') || u.contains('umol')) return 'bilirubin_umol';
        if (u.contains('mg')) return 'bilirubin_mgdl';
        if (value != null && value > 5) return 'bilirubin_umol';
        return 'bilirubin_mgdl';

      case 'bilirubin_direct':
        if (u.contains('µmol') || u.contains('umol'))
          return 'bilirubin_direct_umol';
        if (u.contains('mg')) return 'bilirubin_direct_mgdl';
        if (value != null && value > 2) return 'bilirubin_direct_umol';
        return 'bilirubin_direct_mgdl';

      case 'bilirubin_indirect':
        if (u.contains('µmol') || u.contains('umol'))
          return 'bilirubin_indirect_umol';
        if (u.contains('mg')) return 'bilirubin_indirect_mgdl';
        if (value != null && value > 2) return 'bilirubin_indirect_umol';
        return 'bilirubin_indirect_mgdl';

      // --- albumin ---
      case 'albumin':
        if (u.contains('g/l')) return 'albumin_gl';
        if (u.contains('g/dl')) return 'albumin_gdl';
        if (value != null && value > 10) return 'albumin_gl';
        return 'albumin_gdl';

      // --- total_protein ---
      case 'total_protein':
        if (u.contains('g/l')) return 'total_protein_gl';
        if (u.contains('g/dl')) return 'total_protein_gdl';
        if (value != null && value > 15) return 'total_protein_gl';
        return 'total_protein_gdl';

      // --- electrolytes ---
      case 'sodium':
        return 'sodium';
      case 'potassium':
        return 'potassium';
      case 'chloride':
        return 'chloride';
      case 'bicarbonate':
        return 'bicarbonate';

      // --- calcium ---
      case 'calcium':
        if (u.contains('mmol')) return 'calcium_mmol';
        if (u.contains('mg')) return 'calcium_mgdl';
        if (value != null && value > 4) return 'calcium_mgdl';
        return 'calcium_mmol';

      // --- magnesium ---
      case 'magnesium':
        if (u.contains('mmol')) return 'magnesium_mmol';
        if (u.contains('mg')) return 'magnesium_mgdl';
        if (value != null && value > 2) return 'magnesium_mgdl';
        return 'magnesium_mmol';

      // --- phosphate ---
      case 'phosphate':
        if (u.contains('mmol')) return 'phosphate_mmol';
        if (u.contains('mg')) return 'phosphate_mgdl';
        if (value != null && value > 3) return 'phosphate_mgdl';
        return 'phosphate_mmol';

      // --- thyroid ---
      case 'tsh':
        return 'tsh';
      case 'free_t4':
        if (u.contains('pmol')) return 'free_t4_pmol';
        if (u.contains('ng')) return 'free_t4_ngdl';
        if (value != null && value > 5) return 'free_t4_pmol';
        return 'free_t4_ngdl';
      case 'free_t3':
        return 'free_t3';

      // --- hormones ---
      case 'testosterone':
        if (u.contains('nmol')) return 'testosterone_nmol';
        if (u.contains('ng')) return 'testosterone_ngdl';
        if (value != null && value > 50) return 'testosterone_ngdl';
        return 'testosterone_nmol';
      case 'shbg':
        return 'shbg';
      case 'cortisol':
        if (u.contains('nmol')) return 'cortisol_nmol';
        if (u.contains('µg') || u.contains('ug')) return 'cortisol_ugdl';
        if (value != null && value > 30) return 'cortisol_nmol';
        return 'cortisol_ugdl';
      case 'igf1':
        return 'igf1';

      // --- CBC ---
      case 'haemoglobin':
        if (u.contains('g/l')) return 'haemoglobin_gl';
        if (u.contains('g/dl')) return 'haemoglobin_gdl';
        if (value != null && value > 30) return 'haemoglobin_gl';
        return 'haemoglobin_gdl';
      case 'wbc':
        return 'wbc';
      case 'rbc':
        return 'rbc';
      case 'platelets':
        return 'platelets';

      // --- haematocrit (fraction l/l vs percentage) ---
      case 'haematocrit':
        if (u.contains('l/l') || u.contains('fraction'))
          return 'haematocrit_fraction';
        return 'haematocrit';

      // --- CBC differentials (all in ×10⁹/L) ---
      case 'mcv':
        return 'mcv';
      case 'mch':
        return 'mch';
      case 'mchc':
        if (u.contains('g/l') || u.contains('g/dl') || u.isEmpty) return 'mchc';
        return 'mchc';
      case 'rdw':
        return 'rdw';
      case 'neutrophils':
        return 'neutrophils';
      case 'lymphocytes':
        return 'lymphocytes';
      case 'monocytes':
        return 'monocytes';
      case 'eosinophils':
        return 'eosinophils';
      case 'basophils':
        return 'basophils';

      // --- esr ---
      case 'esr':
        return 'esr';

      // --- psa ---
      case 'psa':
        return 'psa';

      // --- calculated ---
      case 'homa_ir':
        return 'homa_ir';
      case 'tg_hdl_ratio':
        return 'tg_hdl_ratio';

      // --- IgE ---
      case 'ige':
        return 'ige';

      // --- APRI score ---
      case 'apri_score':
        return 'apri_score';

      // --- Non-HDL cholesterol ---
      case 'non_hdl':
        if (u.contains('mmol')) return 'non_hdl_mmol';
        if (u.contains('mg')) return 'non_hdl_mgdl';
        if (value != null && value > 10) return 'non_hdl_mgdl';
        return 'non_hdl_mmol';

      // --- Cholesterol/HDL ratio ---
      case 'cholesterol_hdl_ratio':
        return 'cholesterol_hdl_ratio';

      // --- HbA1c IFCC (mmol/mol) ---
      case 'hba1c_ifcc':
        return 'hba1c_ifcc';

      // --- anion gap ---
      case 'anion_gap':
        return 'anion_gap';

      // --- active B12 ---
      case 'active_b12':
        return 'active_b12';

      default:
        return canonicalName;
    }
  }

  String _normaliseCanonicalName(String name) {
    final normalised = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    switch (normalised) {
      case 'a1c':
      case 'hba1c':
      case 'hb_a1c':
      case 'hemoglobin_a1c':
      case 'haemoglobin_a1c':
      case 'glycated_hemoglobin':
      case 'glycated_haemoglobin':
        return 'hba1c';
      case 'homa_ir':
      case 'homeostatic_model_assessment':
      case 'insulin_resistance_index':
        return 'homa_ir';
      case 'tg_hdl':
      case 'tg_hdl_ratio':
      case 'triglyceride_hdl_ratio':
        return 'tg_hdl_ratio';
      default:
        return normalised;
    }
  }

  // ── Rule registration ────────────────────────────────────────────────────────

  void _registerRules() {
    // fasting_glucose mmol/L
    _addRules('fasting_glucose_mmol', [
      HealthRule(upperBound: 3.9, status: HealthStatus.low),
      HealthRule(lowerBound: 3.9, upperBound: 5.6, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 5.6, upperBound: 7.0, status: HealthStatus.caution),
      HealthRule(lowerBound: 7.0, status: HealthStatus.high),
    ]);
    // fasting_glucose mg/dL
    _addRules('fasting_glucose_mgdl', [
      HealthRule(upperBound: 70, status: HealthStatus.low),
      HealthRule(lowerBound: 70, upperBound: 100, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 100, upperBound: 126, status: HealthStatus.caution),
      HealthRule(lowerBound: 126, status: HealthStatus.high),
    ]);

    // hba1c (%)
    _addRules('hba1c', [
      HealthRule(upperBound: 5.7, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 5.7, upperBound: 6.5, status: HealthStatus.caution),
      HealthRule(lowerBound: 6.5, status: HealthStatus.high),
    ]);

    // fasting_insulin (mIU/L)
    _addRules('fasting_insulin', [
      HealthRule(upperBound: 12, status: HealthStatus.normal),
      HealthRule(lowerBound: 12, upperBound: 25, status: HealthStatus.caution),
      HealthRule(lowerBound: 25, status: HealthStatus.high),
    ]);

    // total_cholesterol mmol/L
    _addRules('total_cholesterol_mmol', [
      HealthRule(upperBound: 5.2, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 5.2, upperBound: 6.2, status: HealthStatus.caution),
      HealthRule(lowerBound: 6.2, status: HealthStatus.high),
    ]);
    // total_cholesterol mg/dL
    _addRules('total_cholesterol_mgdl', [
      HealthRule(upperBound: 200, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 200, upperBound: 240, status: HealthStatus.caution),
      HealthRule(lowerBound: 240, status: HealthStatus.high),
    ]);

    // ldl mmol/L
    _addRules('ldl_mmol', [
      HealthRule(upperBound: 3.4, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 3.4, upperBound: 4.1, status: HealthStatus.caution),
      HealthRule(lowerBound: 4.1, status: HealthStatus.high),
    ]);
    // ldl mg/dL
    _addRules('ldl_mgdl', [
      HealthRule(upperBound: 130, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 130, upperBound: 160, status: HealthStatus.caution),
      HealthRule(lowerBound: 160, status: HealthStatus.high),
    ]);

    // hdl mmol/L
    _addRules('hdl_mmol', [
      HealthRule(upperBound: 1.0, status: HealthStatus.low),
      HealthRule(
          lowerBound: 1.0, upperBound: 1.6, status: HealthStatus.caution),
      HealthRule(lowerBound: 1.6, status: HealthStatus.normal),
    ]);
    // hdl mg/dL
    _addRules('hdl_mgdl', [
      HealthRule(upperBound: 40, status: HealthStatus.low),
      HealthRule(lowerBound: 40, upperBound: 60, status: HealthStatus.normal),
      HealthRule(lowerBound: 60, status: HealthStatus.high),
    ]);

    // triglycerides mmol/L
    _addRules('triglycerides_mmol', [
      HealthRule(upperBound: 1.7, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 1.7, upperBound: 2.3, status: HealthStatus.caution),
      HealthRule(lowerBound: 2.3, status: HealthStatus.high),
    ]);
    // triglycerides mg/dL
    _addRules('triglycerides_mgdl', [
      HealthRule(upperBound: 150, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 150, upperBound: 200, status: HealthStatus.caution),
      HealthRule(lowerBound: 200, status: HealthStatus.high),
    ]);

    // hs_crp (mg/L)
    _addRules('hs_crp', [
      HealthRule(upperBound: 1.0, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 1.0, upperBound: 3.0, status: HealthStatus.caution),
      HealthRule(lowerBound: 3.0, status: HealthStatus.high),
    ]);

    // vitamin_d nmol/L
    _addRules('vitamin_d_nmol', [
      HealthRule(upperBound: 50, status: HealthStatus.low),
      HealthRule(lowerBound: 50, upperBound: 75, status: HealthStatus.caution),
      HealthRule(lowerBound: 75, status: HealthStatus.normal),
    ]);
    // vitamin_d ng/mL
    _addRules('vitamin_d_ngml', [
      HealthRule(upperBound: 20, status: HealthStatus.low),
      HealthRule(lowerBound: 20, upperBound: 30, status: HealthStatus.caution),
      HealthRule(lowerBound: 30, status: HealthStatus.normal),
    ]);

    // vitamin_b12 pmol/L
    _addRules('vitamin_b12_pmol', [
      HealthRule(upperBound: 148, status: HealthStatus.low),
      HealthRule(
          lowerBound: 148, upperBound: 221, status: HealthStatus.caution),
      HealthRule(lowerBound: 221, status: HealthStatus.normal),
    ]);
    // vitamin_b12 pg/mL
    _addRules('vitamin_b12_pgml', [
      HealthRule(upperBound: 200, status: HealthStatus.low),
      HealthRule(
          lowerBound: 200, upperBound: 300, status: HealthStatus.caution),
      HealthRule(lowerBound: 300, status: HealthStatus.normal),
    ]);

    // folate nmol/L
    _addRules('folate_nmol', [
      HealthRule(upperBound: 7, status: HealthStatus.low),
      HealthRule(lowerBound: 7, status: HealthStatus.normal),
    ]);
    // folate ng/mL
    _addRules('folate_ngml', [
      HealthRule(upperBound: 3, status: HealthStatus.low),
      HealthRule(lowerBound: 3, status: HealthStatus.normal),
    ]);

    // ferritin (µg/L / ng/mL — same scale)
    _addRules('ferritin', [
      HealthRule(upperBound: 15, status: HealthStatus.low),
      HealthRule(lowerBound: 15, upperBound: 300, status: HealthStatus.normal),
      HealthRule(lowerBound: 300, status: HealthStatus.high),
    ]);

    // uric_acid mmol/L
    _addRules('uric_acid_mmol', [
      HealthRule(upperBound: 0.15, status: HealthStatus.low),
      HealthRule(
          lowerBound: 0.15, upperBound: 0.42, status: HealthStatus.normal),
      HealthRule(lowerBound: 0.42, status: HealthStatus.high),
    ]);
    // uric_acid mg/dL
    _addRules('uric_acid_mgdl', [
      HealthRule(upperBound: 2.5, status: HealthStatus.low),
      HealthRule(lowerBound: 2.5, upperBound: 7.0, status: HealthStatus.normal),
      HealthRule(lowerBound: 7.0, status: HealthStatus.high),
    ]);

    // creatinine µmol/L
    _addRules('creatinine_umol', [
      HealthRule(upperBound: 110, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 110, upperBound: 130, status: HealthStatus.caution),
      HealthRule(lowerBound: 130, status: HealthStatus.high),
    ]);
    // creatinine mg/dL
    _addRules('creatinine_mgdl', [
      HealthRule(upperBound: 1.24, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 1.24, upperBound: 1.47, status: HealthStatus.caution),
      HealthRule(lowerBound: 1.47, status: HealthStatus.high),
    ]);

    // egfr (mL/min/1.73m²) — low eGFR = LOW kidney function
    _addRules('egfr', [
      HealthRule(upperBound: 60, status: HealthStatus.low),
      HealthRule(lowerBound: 60, upperBound: 90, status: HealthStatus.caution),
      HealthRule(lowerBound: 90, status: HealthStatus.normal),
    ]);

    // urea mmol/L
    _addRules('urea_mmol', [
      HealthRule(upperBound: 2.5, status: HealthStatus.low),
      HealthRule(lowerBound: 2.5, upperBound: 7.5, status: HealthStatus.normal),
      HealthRule(lowerBound: 7.5, status: HealthStatus.high),
    ]);
    // urea mg/dL
    _addRules('urea_mgdl', [
      HealthRule(upperBound: 7, status: HealthStatus.low),
      HealthRule(lowerBound: 7, upperBound: 21, status: HealthStatus.normal),
      HealthRule(lowerBound: 21, status: HealthStatus.high),
    ]);

    // alt (U/L)
    _addRules('alt', [
      HealthRule(upperBound: 40, status: HealthStatus.normal),
      HealthRule(lowerBound: 40, upperBound: 80, status: HealthStatus.caution),
      HealthRule(lowerBound: 80, status: HealthStatus.high),
    ]);

    // ast (U/L)
    _addRules('ast', [
      HealthRule(upperBound: 40, status: HealthStatus.normal),
      HealthRule(lowerBound: 40, upperBound: 80, status: HealthStatus.caution),
      HealthRule(lowerBound: 80, status: HealthStatus.high),
    ]);

    // ggt (U/L)
    _addRules('ggt', [
      HealthRule(upperBound: 65, status: HealthStatus.normal),
      HealthRule(lowerBound: 65, upperBound: 100, status: HealthStatus.caution),
      HealthRule(lowerBound: 100, status: HealthStatus.high),
    ]);

    // alp (U/L)
    _addRules('alp', [
      HealthRule(upperBound: 130, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 130, upperBound: 200, status: HealthStatus.caution),
      HealthRule(lowerBound: 200, status: HealthStatus.high),
    ]);

    // bilirubin µmol/L
    _addRules('bilirubin_umol', [
      HealthRule(upperBound: 21, status: HealthStatus.normal),
      HealthRule(lowerBound: 21, upperBound: 34, status: HealthStatus.caution),
      HealthRule(lowerBound: 34, status: HealthStatus.high),
    ]);
    // bilirubin mg/dL
    _addRules('bilirubin_mgdl', [
      HealthRule(upperBound: 1.2, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 1.2, upperBound: 2.0, status: HealthStatus.caution),
      HealthRule(lowerBound: 2.0, status: HealthStatus.high),
    ]);

    // bilirubin direct µmol/L
    _addRules('bilirubin_direct_umol', [
      HealthRule(upperBound: 7, status: HealthStatus.normal),
      HealthRule(lowerBound: 7, status: HealthStatus.high),
    ]);
    // bilirubin direct mg/dL (AKUH ref 0–0.2)
    _addRules('bilirubin_direct_mgdl', [
      HealthRule(upperBound: 0.21, status: HealthStatus.normal),
      HealthRule(lowerBound: 0.21, status: HealthStatus.high),
    ]);

    // bilirubin indirect µmol/L
    _addRules('bilirubin_indirect_umol', [
      HealthRule(upperBound: 14, status: HealthStatus.normal),
      HealthRule(lowerBound: 14, status: HealthStatus.high),
    ]);
    // bilirubin indirect mg/dL (AKUH ref 0.1–0.8)
    _addRules('bilirubin_indirect_mgdl', [
      HealthRule(upperBound: 0.8, status: HealthStatus.normal),
      HealthRule(lowerBound: 0.8, status: HealthStatus.high),
    ]);

    // vldl mg/dL (NCEP ATP III normal < 30)
    _addRules('vldl_mgdl', [
      HealthRule(upperBound: 30, status: HealthStatus.normal),
      HealthRule(lowerBound: 30, status: HealthStatus.high),
    ]);

    // albumin g/L
    _addRules('albumin_gl', [
      HealthRule(upperBound: 35, status: HealthStatus.low),
      HealthRule(lowerBound: 35, upperBound: 52, status: HealthStatus.normal),
      HealthRule(lowerBound: 52, status: HealthStatus.high),
    ]);
    // albumin g/dL
    _addRules('albumin_gdl', [
      HealthRule(upperBound: 3.5, status: HealthStatus.low),
      HealthRule(lowerBound: 3.5, upperBound: 5.2, status: HealthStatus.normal),
      HealthRule(lowerBound: 5.2, status: HealthStatus.high),
    ]);

    // total_protein g/L
    _addRules('total_protein_gl', [
      HealthRule(upperBound: 60, status: HealthStatus.low),
      HealthRule(lowerBound: 60, upperBound: 80, status: HealthStatus.normal),
      HealthRule(lowerBound: 80, status: HealthStatus.high),
    ]);
    // total_protein g/dL
    _addRules('total_protein_gdl', [
      HealthRule(upperBound: 6.0, status: HealthStatus.low),
      HealthRule(lowerBound: 6.0, upperBound: 8.0, status: HealthStatus.normal),
      HealthRule(lowerBound: 8.0, status: HealthStatus.high),
    ]);

    // sodium (mmol/L)
    _addRules('sodium', [
      HealthRule(upperBound: 136, status: HealthStatus.low),
      HealthRule(lowerBound: 136, upperBound: 145, status: HealthStatus.normal),
      HealthRule(lowerBound: 145, status: HealthStatus.high),
    ]);

    // potassium (mmol/L)
    _addRules('potassium', [
      HealthRule(upperBound: 3.5, status: HealthStatus.low),
      HealthRule(lowerBound: 3.5, upperBound: 5.1, status: HealthStatus.normal),
      HealthRule(lowerBound: 5.1, status: HealthStatus.high),
    ]);

    // chloride (mmol/L)
    _addRules('chloride', [
      HealthRule(upperBound: 98, status: HealthStatus.low),
      HealthRule(lowerBound: 98, upperBound: 107, status: HealthStatus.normal),
      HealthRule(lowerBound: 107, status: HealthStatus.high),
    ]);

    // bicarbonate (mmol/L)
    _addRules('bicarbonate', [
      HealthRule(upperBound: 22, status: HealthStatus.low),
      HealthRule(lowerBound: 22, upperBound: 29, status: HealthStatus.normal),
      HealthRule(lowerBound: 29, status: HealthStatus.high),
    ]);

    // calcium mmol/L
    _addRules('calcium_mmol', [
      HealthRule(upperBound: 2.1, status: HealthStatus.low),
      HealthRule(lowerBound: 2.1, upperBound: 2.6, status: HealthStatus.normal),
      HealthRule(lowerBound: 2.6, status: HealthStatus.high),
    ]);
    // calcium mg/dL
    _addRules('calcium_mgdl', [
      HealthRule(upperBound: 8.4, status: HealthStatus.low),
      HealthRule(
          lowerBound: 8.4, upperBound: 10.4, status: HealthStatus.normal),
      HealthRule(lowerBound: 10.4, status: HealthStatus.high),
    ]);

    // magnesium mmol/L
    _addRules('magnesium_mmol', [
      HealthRule(upperBound: 0.7, status: HealthStatus.low),
      HealthRule(lowerBound: 0.7, upperBound: 1.0, status: HealthStatus.normal),
      HealthRule(lowerBound: 1.0, status: HealthStatus.high),
    ]);
    // magnesium mg/dL
    _addRules('magnesium_mgdl', [
      HealthRule(upperBound: 1.7, status: HealthStatus.low),
      HealthRule(lowerBound: 1.7, upperBound: 2.4, status: HealthStatus.normal),
      HealthRule(lowerBound: 2.4, status: HealthStatus.high),
    ]);

    // phosphate mmol/L
    _addRules('phosphate_mmol', [
      HealthRule(upperBound: 0.8, status: HealthStatus.low),
      HealthRule(lowerBound: 0.8, upperBound: 1.5, status: HealthStatus.normal),
      HealthRule(lowerBound: 1.5, status: HealthStatus.high),
    ]);
    // phosphate mg/dL
    _addRules('phosphate_mgdl', [
      HealthRule(upperBound: 2.5, status: HealthStatus.low),
      HealthRule(lowerBound: 2.5, upperBound: 4.5, status: HealthStatus.normal),
      HealthRule(lowerBound: 4.5, status: HealthStatus.high),
    ]);

    // tsh (mU/L)
    _addRules('tsh', [
      HealthRule(upperBound: 0.4, status: HealthStatus.low),
      HealthRule(lowerBound: 0.4, upperBound: 4.0, status: HealthStatus.normal),
      HealthRule(lowerBound: 4.0, status: HealthStatus.high),
    ]);

    // free_t4 pmol/L
    _addRules('free_t4_pmol', [
      HealthRule(upperBound: 12, status: HealthStatus.low),
      HealthRule(lowerBound: 12, upperBound: 22, status: HealthStatus.normal),
      HealthRule(lowerBound: 22, status: HealthStatus.high),
    ]);
    // free_t4 ng/dL
    _addRules('free_t4_ngdl', [
      HealthRule(upperBound: 0.9, status: HealthStatus.low),
      HealthRule(lowerBound: 0.9, upperBound: 1.7, status: HealthStatus.normal),
      HealthRule(lowerBound: 1.7, status: HealthStatus.high),
    ]);

    // free_t3 (pmol/L)
    _addRules('free_t3', [
      HealthRule(upperBound: 4.0, status: HealthStatus.low),
      HealthRule(lowerBound: 4.0, upperBound: 6.8, status: HealthStatus.normal),
      HealthRule(lowerBound: 6.8, status: HealthStatus.high),
    ]);

    // testosterone nmol/L
    _addRules('testosterone_nmol', [
      HealthRule(upperBound: 8.0, status: HealthStatus.low),
      HealthRule(
          lowerBound: 8.0, upperBound: 30.0, status: HealthStatus.normal),
      HealthRule(lowerBound: 30.0, status: HealthStatus.high),
    ]);
    // testosterone ng/dL
    _addRules('testosterone_ngdl', [
      HealthRule(upperBound: 230, status: HealthStatus.low),
      HealthRule(lowerBound: 230, upperBound: 900, status: HealthStatus.normal),
      HealthRule(lowerBound: 900, status: HealthStatus.high),
    ]);

    // shbg (nmol/L)
    _addRules('shbg', [
      HealthRule(upperBound: 10, status: HealthStatus.low),
      HealthRule(lowerBound: 10, upperBound: 57, status: HealthStatus.normal),
      HealthRule(lowerBound: 57, status: HealthStatus.high),
    ]);

    // cortisol nmol/L
    _addRules('cortisol_nmol', [
      HealthRule(upperBound: 100, status: HealthStatus.low),
      HealthRule(lowerBound: 100, upperBound: 620, status: HealthStatus.normal),
      HealthRule(lowerBound: 620, status: HealthStatus.high),
    ]);
    // cortisol µg/dL
    _addRules('cortisol_ugdl', [
      HealthRule(upperBound: 3.6, status: HealthStatus.low),
      HealthRule(
          lowerBound: 3.6, upperBound: 22.4, status: HealthStatus.normal),
      HealthRule(lowerBound: 22.4, status: HealthStatus.high),
    ]);

    // igf1 (nmol/L)
    _addRules('igf1', [
      HealthRule(upperBound: 15, status: HealthStatus.low),
      HealthRule(lowerBound: 15, upperBound: 45, status: HealthStatus.normal),
      HealthRule(lowerBound: 45, status: HealthStatus.high),
    ]);

    // haemoglobin g/L
    _addRules('haemoglobin_gl', [
      HealthRule(upperBound: 130, status: HealthStatus.low),
      HealthRule(lowerBound: 130, upperBound: 175, status: HealthStatus.normal),
      HealthRule(lowerBound: 175, status: HealthStatus.high),
    ]);
    // haemoglobin g/dL
    _addRules('haemoglobin_gdl', [
      HealthRule(upperBound: 13.0, status: HealthStatus.low),
      HealthRule(
          lowerBound: 13.0, upperBound: 17.5, status: HealthStatus.normal),
      HealthRule(lowerBound: 17.5, status: HealthStatus.high),
    ]);

    // haematocrit (%)
    _addRules('haematocrit', [
      HealthRule(upperBound: 38, status: HealthStatus.low),
      HealthRule(lowerBound: 38, upperBound: 52, status: HealthStatus.normal),
      HealthRule(lowerBound: 52, status: HealthStatus.high),
    ]);

    // wbc (×10⁹/L)
    _addRules('wbc', [
      HealthRule(upperBound: 4.0, status: HealthStatus.low),
      HealthRule(
          lowerBound: 4.0, upperBound: 11.0, status: HealthStatus.normal),
      HealthRule(lowerBound: 11.0, status: HealthStatus.high),
    ]);

    // rbc (×10¹²/L)
    _addRules('rbc', [
      HealthRule(upperBound: 4.0, status: HealthStatus.low),
      HealthRule(lowerBound: 4.0, upperBound: 5.5, status: HealthStatus.normal),
      HealthRule(lowerBound: 5.5, status: HealthStatus.high),
    ]);

    // platelets (×10⁹/L)
    _addRules('platelets', [
      HealthRule(upperBound: 150, status: HealthStatus.low),
      HealthRule(lowerBound: 150, upperBound: 400, status: HealthStatus.normal),
      HealthRule(lowerBound: 400, status: HealthStatus.high),
    ]);

    // esr (mm/hr)
    _addRules('esr', [
      HealthRule(upperBound: 20, status: HealthStatus.normal),
      HealthRule(lowerBound: 20, upperBound: 50, status: HealthStatus.caution),
      HealthRule(lowerBound: 50, status: HealthStatus.high),
    ]);

    // psa (µg/L)
    _addRules('psa', [
      HealthRule(upperBound: 4.0, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 4.0, upperBound: 10.0, status: HealthStatus.caution),
      HealthRule(lowerBound: 10.0, status: HealthStatus.high),
    ]);

    // homa_ir
    _addRules('homa_ir', [
      HealthRule(upperBound: 1.0, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 1.0, upperBound: 2.5, status: HealthStatus.caution),
      HealthRule(lowerBound: 2.5, status: HealthStatus.high),
    ]);

    // tg_hdl_ratio
    _addRules('tg_hdl_ratio', [
      HealthRule(upperBound: 1.5, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 1.5, upperBound: 3.0, status: HealthStatus.caution),
      HealthRule(lowerBound: 3.0, status: HealthStatus.high),
    ]);

    // haematocrit fraction (l/l — Australian St Vincent's format)
    _addRules('haematocrit_fraction', [
      HealthRule(upperBound: 0.38, status: HealthStatus.low),
      HealthRule(
          lowerBound: 0.38, upperBound: 0.52, status: HealthStatus.normal),
      HealthRule(lowerBound: 0.52, status: HealthStatus.high),
    ]);

    // mcv (fl)
    _addRules('mcv', [
      HealthRule(upperBound: 80, status: HealthStatus.low),
      HealthRule(lowerBound: 80, upperBound: 98, status: HealthStatus.normal),
      HealthRule(lowerBound: 98, status: HealthStatus.high),
    ]);

    // mch (pg)
    _addRules('mch', [
      HealthRule(upperBound: 27.0, status: HealthStatus.low),
      HealthRule(
          lowerBound: 27.0, upperBound: 32.0, status: HealthStatus.normal),
      HealthRule(lowerBound: 32.0, status: HealthStatus.high),
    ]);

    // mchc (g/L)
    _addRules('mchc', [
      HealthRule(upperBound: 310, status: HealthStatus.low),
      HealthRule(lowerBound: 310, upperBound: 350, status: HealthStatus.normal),
      HealthRule(lowerBound: 350, status: HealthStatus.high),
    ]);

    // rdw (%)
    _addRules('rdw', [
      HealthRule(upperBound: 12.2, status: HealthStatus.low),
      HealthRule(
          lowerBound: 12.2, upperBound: 14.6, status: HealthStatus.normal),
      HealthRule(lowerBound: 14.6, status: HealthStatus.high),
    ]);

    // neutrophils (×10⁹/L)
    _addRules('neutrophils', [
      HealthRule(upperBound: 2.0, status: HealthStatus.low),
      HealthRule(lowerBound: 2.0, upperBound: 7.5, status: HealthStatus.normal),
      HealthRule(lowerBound: 7.5, status: HealthStatus.high),
    ]);

    // lymphocytes (×10⁹/L)
    _addRules('lymphocytes', [
      HealthRule(upperBound: 1.0, status: HealthStatus.low),
      HealthRule(lowerBound: 1.0, upperBound: 4.0, status: HealthStatus.normal),
      HealthRule(lowerBound: 4.0, status: HealthStatus.high),
    ]);

    // monocytes (×10⁹/L)
    _addRules('monocytes', [
      HealthRule(upperBound: 0.2, status: HealthStatus.low),
      HealthRule(lowerBound: 0.2, upperBound: 0.8, status: HealthStatus.normal),
      HealthRule(lowerBound: 0.8, status: HealthStatus.high),
    ]);

    // eosinophils (×10⁹/L)
    _addRules('eosinophils', [
      HealthRule(upperBound: 0.4, status: HealthStatus.normal),
      HealthRule(lowerBound: 0.4, status: HealthStatus.high),
    ]);

    // basophils (×10⁹/L)
    _addRules('basophils', [
      HealthRule(upperBound: 0.2, status: HealthStatus.normal),
      HealthRule(lowerBound: 0.2, status: HealthStatus.high),
    ]);

    // IgE (IU/mL) — adult reference; paediatric thresholds vary by age
    _addRules('ige', [
      HealthRule(upperBound: 100, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 100, upperBound: 300, status: HealthStatus.caution),
      HealthRule(lowerBound: 300, status: HealthStatus.high),
    ]);

    // APRI score (AST:Platelet ratio)
    _addRules('apri_score', [
      HealthRule(upperBound: 0.5, status: HealthStatus.normal),
      HealthRule(
          lowerBound: 0.5, upperBound: 1.0, status: HealthStatus.caution),
      HealthRule(lowerBound: 1.0, status: HealthStatus.high),
    ]);

    // non_hdl mmol/L
    _addRules('non_hdl_mmol', [
      HealthRule(upperBound: 3.9, status: HealthStatus.normal),
      HealthRule(lowerBound: 3.9, status: HealthStatus.high),
    ]);

    // non_hdl mg/dL
    _addRules('non_hdl_mgdl', [
      HealthRule(upperBound: 150, status: HealthStatus.normal),
      HealthRule(lowerBound: 150, status: HealthStatus.high),
    ]);

    // cholesterol/HDL ratio (dimensionless)
    _addRules('cholesterol_hdl_ratio', [
      HealthRule(upperBound: 4.5, status: HealthStatus.normal),
      HealthRule(lowerBound: 4.5, status: HealthStatus.high),
    ]);

    // HbA1c IFCC (mmol/mol)
    _addRules('hba1c_ifcc', [
      HealthRule(upperBound: 39, status: HealthStatus.normal),
      HealthRule(lowerBound: 39, upperBound: 48, status: HealthStatus.caution),
      HealthRule(lowerBound: 48, status: HealthStatus.high),
    ]);

    // anion gap (mmol/L)
    _addRules('anion_gap', [
      HealthRule(upperBound: 5, status: HealthStatus.low),
      HealthRule(lowerBound: 5, upperBound: 15, status: HealthStatus.normal),
      HealthRule(lowerBound: 15, status: HealthStatus.high),
    ]);

    // active B12 / holotranscobalamin (pmol/L)
    _addRules('active_b12', [
      HealthRule(upperBound: 23, status: HealthStatus.low),
      HealthRule(lowerBound: 23, upperBound: 100, status: HealthStatus.normal),
      HealthRule(lowerBound: 100, status: HealthStatus.high),
    ]);
  }
}
