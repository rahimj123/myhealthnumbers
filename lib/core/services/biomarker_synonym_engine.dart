class BiomarkerSynonymEngine {
  final Map<String, List<String>> _synonyms = {
    'fasting_glucose': [
      'Glucose', 'Fasting Glucose', 'Blood Glucose', 'Serum Glucose',
      'Plasma Glucose', 'FBG', 'FBS', 'BSL', 'Blood Sugar', 'GLU',
      'Random Glucose', 'Fasting Blood Sugar',
      // Pakistani variants — BS Fasting dominant across all PK labs
      'BS Fasting', 'BS (F)', 'BS(F)', 'Blood Sugar Fasting',
      'Blood Sugar (F)', 'Glucose (Fasting)', 'Blood Sugar F',
      'FBG (Fasting Blood Glucose)',
      // AKUH Karachi format: "PLASMA GLUCOSE FASTING"
      'Plasma Glucose Fasting', 'Plasma Glucose (Fasting)',
      // US Quest/LabCorp: sometimes "Glucose, Serum" or "Glucose, Plasma"
      'Glucose, Serum', 'Glucose, Plasma', 'Glucose, Fasting',
      // Australian St Vincent's Pathology formats
      'Glu-Fasting', 'GluF', 'Glucose(F)', 'Glucose-F', 'Glucose-Fasting',
    ],
    'hba1c': [
      'HbA1c',
      'A1C',
      'Glycated Haemoglobin',
      'Glycosylated Haemoglobin',
      'Glycated Hemoglobin',
      'Glycosylated Hemoglobin',
      'Haemoglobin A1c',
      'Hemoglobin A1c',
      'HgbA1c',
      'GHb',
      'Glycohaemoglobin',
      'Glycohemoglobin',
    ],
    'fasting_insulin': [
      'Insulin',
      'Fasting Insulin',
      'Serum Insulin',
      'Insulin Fasting',
    ],
    'total_cholesterol': [
      'Total Cholesterol', 'Cholesterol', 'Serum Cholesterol',
      'Cholesterol Total',
      // Pakistani: S. Cholesterol standard in older Chughtai formats
      'S. Cholesterol', 'S.Cholesterol', 'Chol.',
      'Cholesterol (Total)', 'Total Cholesterol (TC)',
      // AKUH Karachi dot notation: "SERUM.CHOLESTEROL"
      'Serum.Cholesterol', 'SERUM.CHOLESTEROL',
      // US: Quest/LabCorp: "Cholesterol, Total"
      'Cholesterol, Total',
    ],
    'ldl': [
      'LDL', 'LDL Cholesterol', 'LDL-C', 'LDL-Chol',
      'Low Density Lipoprotein', 'Low-Density Lipoprotein',
      'LDL Chol', 'LDL Calculated',
      // Australian St Vincent's: LDLC abbreviation
      'LDLC', 'SERUM LDL CHOLESTEROL',
    ],
    'hdl': [
      'HDL', 'HDL Cholesterol', 'HDL-C', 'HDL-Chol',
      'High Density Lipoprotein', 'High-Density Lipoprotein', 'HDL Chol',
      // Australian St Vincent's Pathology abbreviation
      'HDLC', 'HDL-Cholesterol', 'SERUM HDL-CHOLESTEROL',
    ],
    'triglycerides': [
      'Triglycerides', 'TG', 'Trigs', 'Triglyceride', 'TRIG',
      'Serum Triglycerides', 'Fasting Triglycerides',
      // Pakistani: S. Triglycerides in manual reports
      'S. Triglycerides', 'S.Triglycerides', 'Trig.',
      'Triglycerides (TG)',
      // US: "Triglycerides" (same) but sometimes "Triglyceride, Serum"
      'Triglyceride, Serum', 'Triglycerides, Serum',
      // Australian St Vincent's: abbreviated with trailing period
      'Triglycer.', 'Triglycer', 'SERUM.TRIGLYCERIDES',
    ],
    'vldl': [
      'VLDL', 'VLDL Cholesterol', 'VLDL-C', 'Very Low Density Lipoprotein',
      // AKUH uses "VLDL-CHOLESTROL" (typo — missing 'E')
      'VLDL-CHOLESTROL', 'VLDL-Cholestrol', 'VLDL Cholestrol',
      'VLDL-CHOLESTEROL', 'VLDL Cholesterol',
    ],
    'non_hdl': [
      'Non-HDL', 'Non HDL', 'Non-HDL Cholesterol', 'NonHDL Cholesterol',
      // Australian St Vincent's: Non-HDLC
      'Non-HDLC', 'NonHDLC',
    ],
    // Australian St Vincent's: Cholesterol/HDL ratio
    'cholesterol_hdl_ratio': [
      'Chol/HDLC',
      'Cholesterol/HDL',
      'Chol/HDL',
      'Chol:HDL',
      'Cholesterol:HDL',
      'Total Cholesterol/HDL',
      'TC/HDL',
    ],
    'apob': [
      'ApoB',
      'Apolipoprotein B',
      'Apo B',
      'Apolipoprotein-B',
    ],
    'lp_a': [
      'Lp(a)',
      'Lipoprotein(a)',
      'Lipoprotein a',
      'Lipoprotein-a',
    ],
    'hs_crp': [
      'hsCRP', 'hs-CRP', 'CRP', 'C-Reactive Protein', 'C Reactive Protein',
      'High Sensitivity CRP', 'High-sensitivity CRP', 'HSCRP',
      // AKUH Karachi: "SERUM HIGH SENSITIVE CRP"
      'High Sensitive CRP', 'Serum High Sensitive CRP',
      'SERUM HIGH SENSITIVE CRP', 'High-Sensitive CRP',
      // Australian St Vincent's CRP (non-hs specific, same panel)
      'C-REACTIVE PROTEIN',
    ],
    'esr': [
      'ESR',
      'Erythrocyte Sedimentation Rate',
      'Sedimentation Rate',
      'Sed Rate',
    ],
    'vitamin_d': [
      'Vitamin D', '25-OH Vitamin D', '25-Hydroxyvitamin D',
      '25 Hydroxy Vitamin D', 'Vit D', 'VitD', '25(OH)D3', 'Calcidiol',
      '25-OHD', 'Vitamin D3', 'Cholecalciferol',
      // Australian St Vincent's: "25(OH)VitD"
      '25(OH)VitD', '25(OH) Vitamin D', 'SERUM 25-HYDROXY VITAMIN D',
    ],
    'vitamin_b12': [
      'Vitamin B12', 'B12', 'Cobalamin', 'Cyanocobalamin', 'Vit B12',
      'Vitamin B-12', 'Serum B12',
      // Australian St Vincent's: standalone "B12" test label
      'B12F', 'SERUM B12',
    ],
    'active_b12': [
      'Active B12',
      'Active Vitamin B12',
      'Holotranscobalamin',
      'HoloTC',
      'HoloTranscobalamin',
    ],
    'folate': [
      'Folate', 'Folic Acid', 'Serum Folate', 'RBC Folate', 'Vitamin B9',
      // Australian St Vincent's: "Ser Fol" = Serum Folate
      'Ser Fol', 'Serum Fol',
    ],
    'ferritin': [
      'Ferritin',
      'Serum Ferritin',
    ],
    'iron': [
      'Iron',
      'Serum Iron',
      'Iron Stores',
    ],
    'transferrin_saturation': [
      'Transferrin Saturation',
      'TSAT',
      'Iron Saturation',
      'Transferrin Sat',
    ],
    'tibc': [
      'TIBC',
      'Total Iron Binding Capacity',
      'UIBC',
      'Iron Binding Capacity',
    ],
    'uric_acid': [
      'Uric Acid', 'Urate', 'Serum Urate', 'Serum Uric Acid',
      // Pakistani: S. Uric Acid very common; S.U.A. abbreviation used
      'S. Uric Acid', 'S.Uric Acid', 'S.U.A.', 'Uric Acid (S)',
      'Serum Uric Acid (UA)',
      // US: "Uric Acid, Serum"
      'Uric Acid, Serum',
    ],
    'creatinine': [
      'Creatinine', 'Serum Creatinine', 'Creat', 'CREA',
      // Pakistani: S. prefix (Serum) universal across all PK labs
      'S. Creatinine', 'S.Creatinine', 'Creatinine (S)',
      'Creatinine (Serum)', 'Serum Creat', 'Creat.',
      // US: "Creatinine, Serum" (Quest/LabCorp comma format)
      'Creatinine, Serum',
    ],
    'egfr': [
      'eGFR',
      'GFR',
      'Estimated GFR',
      'eGFR CKD-EPI',
      'Estimated Glomerular Filtration Rate',
      'Glomerular Filtration Rate',
    ],
    'urea': [
      'Urea', 'BUN', 'Blood Urea Nitrogen', 'Urea Nitrogen', 'Serum Urea',
      'Blood Urea',
      // Pakistani: "Blood Urea" much more common than BUN; S. prefix common
      'S. Urea', 'S.Urea', 'Blood Urea (BUN)', 'Urea (Blood)',
      'BUN (Blood Urea Nitrogen)',
      // US Quest/LabCorp: "BUN (Blood Urea Nitrogen)" or "Urea Nitrogen, Blood"
      'Urea Nitrogen, Blood', 'BUN/Creatinine Ratio',
    ],
    'sodium': [
      'Sodium',
      'Serum Sodium',
      "Na Conc'n",
      'Na',
    ],
    'potassium': [
      'Potassium',
      'Serum Potassium',
    ],
    'chloride': [
      'Chloride',
      'Serum Chloride',
    ],
    'bicarbonate': [
      'Bicarbonate', 'HCO3', 'Total CO2', 'Bicarb',
      // Australian St Vincent's: TCO2
      'TCO2', 'tCO2', 'T-CO2',
    ],
    'anion_gap': [
      'Anion Gap',
      'AG',
      'Serum Anion Gap',
    ],
    'calcium': [
      'Calcium',
      'Serum Calcium',
      'Total Calcium',
      'Corrected Calcium',
    ],
    'phosphate': [
      'Phosphate',
      'Phosphorus',
      'PO4',
      'Serum Phosphate',
      'Inorganic Phosphate',
      'Phos',
    ],
    'magnesium': [
      'Magnesium',
      'Serum Magnesium',
      'Mag',
    ],
    'albumin': [
      'Albumin',
      'Serum Albumin',
    ],
    'total_protein': [
      'Total Protein', 'Protein', 'Serum Protein',
      // Australian St Vincent's: "Protein Tot"
      'Protein Tot', 'Prot Tot',
    ],
    'alt': [
      'ALT', 'Alanine Aminotransferase', 'SGPT', 'Alanine Transaminase',
      'GPT',
      // Pakistani: SGPT dominant; SGPT/ALT in transitional reports
      'SGPT/ALT', 'SGPT (ALT)', 'ALT/SGPT', 'S.G.P.T.',
      'Alanine Amino Transferase', 'ALT (SGPT)',
      // US Quest/LabCorp: "ALT (SGPT)" or "Alanine Aminotransferase (ALT)"
      'Alanine Aminotransferase (ALT)', 'ALT, Serum',
    ],
    'ast': [
      'AST', 'Aspartate Aminotransferase', 'SGOT', 'Aspartate Transaminase',
      'GOT',
      // Pakistani: SGOT dominant in older/smaller labs; SGOT/AST in transitional
      'SGOT/AST', 'SGOT (AST)', 'AST/SGOT', 'S.G.O.T.',
      'Aspartate Amino Transferase', 'AST (SGOT)',
      // US: "Aspartate Aminotransferase (AST)"
      'Aspartate Aminotransferase (AST)', 'AST, Serum',
    ],
    'ggt': [
      'GGT', 'Gamma-GT', 'Gamma GT', 'Gamma Glutamyl Transferase',
      'Gamma-Glutamyl Transferase', 'GGTP',
      // AKUH Karachi: "SERUM GAMMA GT"
      'Serum Gamma GT', 'S. Gamma GT', 'Gamma-GTP',
    ],
    'alp': [
      'ALP', 'Alkaline Phosphatase', 'ALKP', 'Alk Phos', 'Alkaline Phos',
      // AKUH Karachi: "SERUM ALK.PHOSPHATASE" — dot notation
      'Alk. Phosphatase', 'Alk.Phosphatase', 'ALK.Phosphatase',
      'Serum Alk. Phosphatase', 'Serum Alk.Phosphatase',
      'Serum Alkaline Phosphatase', 'S. Alk. Phosphatase',
      'S.Alk.Phosphatase', 'S. ALK.Phosphatase',
    ],
    'bilirubin': [
      'Bilirubin', 'Total Bilirubin', 'Serum Bilirubin', 'T Bili',
      'Bili Total',
      // Pakistani: S. Bilirubin (T) standard format across PK labs
      'S. Bilirubin (T)', 'S. Bilirubin T', 'S.Bilirubin (T)',
      'S. Bilirubin Total', 'Bilirubin (Total)', 'T. Bilirubin',
      'Total Bilirubin (T)', 'Serum Bilirubin (T)',
      // US: "Bilirubin, Total" (Quest/LabCorp)
      'Bilirubin, Total', 'Bilirubin Total, Serum',
    ],
    // ── Direct and Indirect Bilirubin ────────────────────────────────────────
    // Separate canonicals from total bilirubin — AKUH reports these individually.
    'bilirubin_direct': [
      'Direct Bilirubin', 'Bilirubin Direct', 'Serum Direct Bilirubin',
      'Conjugated Bilirubin', 'Direct Bili',
      // AKUH Karachi: "SERUM DIRECT BILIRUBIN"
      'SERUM DIRECT BILIRUBIN', 'Serum Direct Bili',
      // Pakistani: S. Bilirubin (D)
      'S. Bilirubin (D)', 'S. Bilirubin D', 'S.Bilirubin (D)',
      'S. Direct Bilirubin', 'Bilirubin (Direct)',
      // US: "Bilirubin, Direct"
      'Bilirubin, Direct', 'Direct Bilirubin, Serum',
    ],
    'bilirubin_indirect': [
      'Indirect Bilirubin', 'Bilirubin Indirect', 'Unconjugated Bilirubin',
      'Indirect Bili',
      // AKUH Karachi: "S.INDIRECT BILIRUBIN" (with dot, no space after S.)
      'S.Indirect Bilirubin', 'S. Indirect Bilirubin',
      'Serum Indirect Bilirubin', 'S.INDIRECT BILIRUBIN',
      // Pakistani: S. Bilirubin (I)
      'S. Bilirubin (I)', 'S. Bilirubin I', 'S.Bilirubin (I)',
      'Bilirubin (Indirect)',
      // US: "Bilirubin, Indirect"
      'Bilirubin, Indirect', 'Indirect Bilirubin, Serum',
    ],

    'tsh': [
      'TSH', 'Thyroid Stimulating Hormone', 'Thyrotropin',
      'Thyroid-Stimulating Hormone',
      // AKUH Karachi format: "SERUM TSH"
      'Serum TSH', 'S. TSH',
    ],
    'free_t4': [
      'Free T4',
      'FT4',
      'Free Thyroxine',
      'T4 Free',
      'Thyroxine Free',
    ],
    'free_t3': [
      'Free T3',
      'FT3',
      'Free Triiodothyronine',
      'T3 Free',
      'Triiodothyronine Free',
    ],
    'testosterone': [
      'Testosterone',
      'Total Testosterone',
      'Testosterone Total',
      'Serum Testosterone',
    ],
    'free_testosterone': [
      'Free Testosterone',
      'Testosterone Free',
      'Bioavailable Testosterone',
    ],
    'shbg': [
      'SHBG',
      'Sex Hormone Binding Globulin',
      'Sex-Hormone Binding Globulin',
    ],
    'cortisol': [
      'Cortisol',
      'Serum Cortisol',
      'AM Cortisol',
      'Morning Cortisol',
    ],
    'igf1': [
      'IGF-1',
      'IGF1',
      'Insulin-like Growth Factor 1',
      'Somatomedin C',
      'IGF-I',
    ],
    'psa': [
      'PSA',
      'Prostate Specific Antigen',
      'Total PSA',
    ],
    'haemoglobin': [
      'Haemoglobin', 'Hemoglobin', 'HGB', 'Hgb', 'Hb',
      // Pakistani: both British and American spellings used
      'Haemoglobin (Hb)', 'Hb (Haemoglobin)',
      // US: "Hemoglobin" (American spelling) — Quest/LabCorp/Mayo
      'Hemoglobin, Blood', 'HGB (Hemoglobin)',
    ],
    'haematocrit': [
      'Haematocrit', 'Hematocrit', 'HCT', 'PCV', 'Packed Cell Volume',
      // Pakistani: PCV strongly preferred in British-convention labs
      'P.C.V.', 'Haematocrit (HCT)', 'HCT%',
      // US: "Hematocrit" (American), "HCT"
      'Hematocrit, Blood', 'HCT (Hematocrit)',
    ],
    'wbc': [
      'WBC', 'White Blood Cells', 'White Cell Count', 'Leukocytes',
      'White Blood Cell Count', 'WCC',
      // Pakistani: TLC extremely common across all Pakistani labs
      'TLC', 'Total Leucocyte Count', 'Total WBC Count', 'W.B.C.',
      'Total Leukocyte Count', 'Leucocytes',
      // US Quest/LabCorp: "WBC Count" or "Leukocytes"
      'WBC Count', 'White Blood Cell (WBC)',
    ],
    'rbc': [
      'RBC', 'Red Blood Cells', 'Red Cell Count', 'Erythrocytes',
      'Red Blood Cell Count',
      // Pakistani
      'R.B.C.', 'Total RBC', 'Red Cell Count (RBC)',
      // US
      'RBC Count', 'Red Blood Cell (RBC)',
      // Australian St Vincent's: RCC = Red Cell Count
      'RCC',
    ],
    'platelets': [
      'Platelets', 'PLT', 'Platelet Count', 'Thrombocytes',
      // Pakistani: PC abbreviation used in some labs
      'PC', 'Platelet Count (PC)', 'P.L.T.', 'Plt Count',
      // US: "Platelet Count" (same) — "PLT Count"
      'PLT Count',
      // Australian St Vincent's: "Plat"
      'Plat',
    ],
    // ── CBC differential (Australian + US + Pakistani format variants) ─────────
    'mcv': [
      'MCV',
      'Mean Corpuscular Volume',
      'Mean Cell Volume',
      'Mean Corpuscular Vol',
      'MCVol',
    ],
    'mch': [
      'MCH',
      'Mean Corpuscular Haemoglobin',
      'Mean Cell Haemoglobin',
      'Mean Corpuscular Hemoglobin',
      'Mean Cell Hemoglobin',
    ],
    'mchc': [
      'MCHC',
      'Mean Corpuscular Haemoglobin Concentration',
      'Mean Cell Haemoglobin Concentration',
      'Mean Corpuscular Hemoglobin Concentration',
    ],
    'rdw': [
      'RDW',
      'Red Cell Distribution Width',
      'Red Blood Cell Distribution Width',
      'RDW-CV',
      'RDW-SD',
    ],
    'neutrophils': [
      'Neutrophils', 'Neutrophil Count', 'Neutrophil',
      // Australian St Vincent's: "Neut"
      'Neut', 'Segs', 'Segmented Neutrophils', 'Poly',
      // Pakistani: "PMN" or "Polymorphs"
      'PMN', 'Polymorphs', 'Neutro',
    ],
    'lymphocytes': [
      'Lymphocytes', 'Lymphocyte Count', 'Lymphocyte',
      // Australian St Vincent's: "Lymph"
      'Lymph', 'Lymphs', 'Serum Lymphocytes',
    ],
    'monocytes': [
      'Monocytes', 'Monocyte Count', 'Monocyte',
      // Australian St Vincent's: "Mono"
      'Mono', 'Monos',
    ],
    'eosinophils': [
      'Eosinophils', 'Eosinophil Count', 'Eosinophil',
      // Australian St Vincent's: "Eos"
      'Eos', 'Eosin',
    ],
    'basophils': [
      'Basophils', 'Basophil Count', 'Basophil',
      // Australian St Vincent's: "Baso"
      'Baso', 'Basos',
    ],

    // ── Immunology ────────────────────────────────────────────────────────────
    'ige': [
      'IgE',
      'Serum IgE',
      'SERUM IgE',
      'Immunoglobulin E',
      'Total IgE',
      'Total Serum IgE',
    ],

    // ── Calculated scores ─────────────────────────────────────────────────────
    'apri_score': [
      'APRI',
      'APRI Score',
      'AST to Platelet Ratio Index',
      'AST:Platelet Ratio',
    ],

    // ── HbA1c IFCC (mmol/mol) — separate from % form ─────────────────────────
    'hba1c_ifcc': [
      'HbA1c IFCC',
      'HbA1c (mmol/mol)',
      'IFCC HbA1c',
      'Glycated Haemoglobin IFCC',
      'HbA1c-IFCC',
    ],

    'homa_ir': [
      'HOMA-IR',
      'HOMA IR',
      'Homeostatic Model Assessment',
      'Insulin Resistance Index',
    ],
    'tg_hdl_ratio': [
      'TG/HDL',
      'TG:HDL',
      'Triglyceride HDL Ratio',
    ],
  };

  /// Strips parenthetical suffixes like (F), (S), (P), (mmol/L) from a label.
  String _stripParenthetical(String text) {
    return text.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
  }

  /// Resolves a raw lab label to a canonical biomarker name.
  ///
  /// Resolution order:
  /// 1. Exact match (case-insensitive) against all synonyms.
  /// 2. Exact match after stripping parenthetical text.
  /// 3. Contains-based match (sanitized label contains a synonym of 3+ chars).
  String? resolveCanonicalName(String text) {
    final sanitized = text.trim().toLowerCase();

    if (sanitized.contains('vldl')) return 'vldl';

    // Pass 1: exact match
    for (final entry in _synonyms.entries) {
      for (final synonym in entry.value) {
        if (synonym.toLowerCase() == sanitized) {
          return entry.key;
        }
      }
    }

    // Pass 2: exact match after stripping parentheticals
    final stripped = _stripParenthetical(sanitized);
    if (stripped != sanitized) {
      for (final entry in _synonyms.entries) {
        for (final synonym in entry.value) {
          if (synonym.toLowerCase() == stripped) {
            return entry.key;
          }
        }
      }
    }

    // Pass 3: contains-based match (only synonyms with 3+ characters)
    for (final entry in _synonyms.entries) {
      for (final synonym in entry.value) {
        if (synonym.length >= 3 && sanitized.contains(synonym.toLowerCase())) {
          return entry.key;
        }
      }
    }

    return null;
  }

  /// Returns all canonical biomarker names known to the engine.
  List<String> getAllCanonicalNames() => List.unmodifiable(_synonyms.keys);

  /// Returns the list of synonyms for a given canonical name.
  List<String> listSynonyms(String canonicalName) =>
      List.unmodifiable(_synonyms[canonicalName] ?? []);
}
