import 'package:myhealthnumbers/core/services/biomarker_synonym_engine.dart';
import 'package:myhealthnumbers/core/services/health_status_engine.dart';
import 'package:myhealthnumbers/core/services/word_sensitivity_service.dart';
import 'package:myhealthnumbers/shared/models/biomarker_result.dart';
import 'package:myhealthnumbers/core/models/health_status.dart';

/// Parses OCR text from Australian RCPA-format pathology reports into
/// structured [BiomarkerResult] objects, preserving clinical panel context.
class BiomarkerReviewService {
  final BiomarkerSynonymEngine _synonymEngine;
  final HealthStatusEngine _statusEngine;
  final WordSensitivityService _wordSensitivity;

  BiomarkerReviewService({
    BiomarkerSynonymEngine? synonymEngine,
    HealthStatusEngine? statusEngine,
    WordSensitivityService? wordSensitivity,
  })  : _synonymEngine = synonymEngine ?? BiomarkerSynonymEngine(),
        _statusEngine = statusEngine ?? HealthStatusEngine(),
        _wordSensitivity = wordSensitivity ?? WordSensitivityService();

  // ── Panel header detection ─────────────────────────────────────────────────
  // Maps regex patterns → canonical panel name (RCPA + AU lab variants)
  static final _panelHeaders = <RegExp, String>{
    RegExp(r'^(full\s*blood\s*(count|examination)|fbc|fbe|haematology)$',
        caseSensitive: false): 'Full Blood Count',
    RegExp(r'^(liver\s*function(\s*tests?)?|lft|hepatic\s*function)$',
        caseSensitive: false): 'Liver Function',
    RegExp(
        r'^(renal\s*function|kidney\s*function|uec|euc|u\s*[+&]\s*e|urea[\s,]*electrolytes?(\s*[&+]\s*creatinine)?|lfts?\s*&\s*uec)$',
        caseSensitive: false): 'Kidney Function',
    RegExp(
        r'^(lipid\s*(studies|panel|profile|screen)|fasting\s*lipids?|lipids?)$',
        caseSensitive: false): 'Lipid Panel',
    RegExp(r'^(thyroid\s*(function(\s*tests?)?)?|tft|t\.f\.t\.?|thyroid)$',
        caseSensitive: false): 'Thyroid',
    RegExp(
        r'^(iron\s*(studies|panel|profile)?|haematinics?|iron\s*&\s*folate)$',
        caseSensitive: false): 'Iron Studies',
    RegExp(
        r'^(bone\s*(chemistry|studies|profile)|calcium\s*studies|metabolic\s*bone)$',
        caseSensitive: false): 'Bone Chemistry',
    RegExp(
        r'^(glycaemi[ac]|diabetes\s*(screen)?|glucose\s*(studies|panel)?|hba1c\s*(studies)?)$',
        caseSensitive: false): 'Metabolic / Diabetes',
    RegExp(r'^(vitamin\s*(studies|panel|profile|screen|levels?)|vitamins?)$',
        caseSensitive: false): 'Vitamins',
    RegExp(r'^(electrolytes?(\s*panel)?)$', caseSensitive: false):
        'Electrolytes',
    RegExp(r'^(inflammat(ion|ory)(\s*markers?)?|immunology|acute\s*phase)$',
        caseSensitive: false): 'Inflammation',
    RegExp(
        r'^(hormone[s]?\s*(profile|panel|studies)?|reproductive\s*hormones?|androgen\s*studies?|sex\s*hormones?)$',
        caseSensitive: false): 'Hormones',
    RegExp(r'^(cardiac\s*markers?|cardiac\s*enzymes?|troponin\s*studies?)$',
        caseSensitive: false): 'Cardiac',
    RegExp(r'^(coagulation|coag(\s*studies)?|thrombosis\s*(screen)?)$',
        caseSensitive: false): 'Coagulation',

    // ── Pakistani panel headers ─────────────────────────────────────────────
    // CBP / Complete Blood Picture — unique to Pakistan (equivalent to FBC)
    RegExp(
        r'^(cbp|c\.b\.p\.?|complete\s*blood\s*(picture|profile)|cbc|c\.b\.c\.?)$',
        caseSensitive: false): 'Full Blood Count',
    // KFTs / RFTs — Kidney/Renal Function Tests (Pakistan standard)
    RegExp(
        r'^(kft[s]?|k\.f\.t\.?|kidney\s*function\s*tests?|rft[s]?|r\.f\.t\.?|renal\s*function\s*tests?)$',
        caseSensitive: false): 'Kidney Function',
    // LFTs — Liver Function Tests (Pakistani British-style abbreviation)
    RegExp(r'^(lft[s]?|l\.f\.t\.?|liver\s*function\s*tests?|liver\s*profile)$',
        caseSensitive: false): 'Liver Function',
    // Lipid Profile — used in place of "Lipid Panel" in PK labs
    RegExp(
        r'^(lipid\s*profile|s[\.\s]*cholesterol\s*panel|fasting\s*lipid\s*profile)$',
        caseSensitive: false): 'Lipid Panel',
    // Blood Chemistry — used in PIMS and government hospitals
    RegExp(r'^(blood\s*chemistry|biochemistry(\s*panel)?|serum\s*chemistry)$',
        caseSensitive: false): 'Metabolic / Diabetes',

    // ── US pathology panel headers ──────────────────────────────────────────
    // Comprehensive Metabolic Panel (Quest/LabCorp/Mayo)
    RegExp(
        r'^(comprehensive\s*metabolic\s*panel|cmp|comp\s*metabolic(\s*panel)?)$',
        caseSensitive: false): 'Metabolic / Diabetes',
    // Basic Metabolic Panel
    RegExp(r'^(basic\s*metabolic\s*panel|bmp)$', caseSensitive: false):
        'Metabolic / Diabetes',
    // Complete Blood Count (US) — same as FBC in AU/PK
    RegExp(
        r'^(complete\s*blood\s*(count|cell\s*count|panel)|cbc(\s*with\s*diff(erential)?)?|cbc\s*w\/?\s*diff)$',
        caseSensitive: false): 'Full Blood Count',
    // Hepatic Function Panel (US term for LFT)
    RegExp(r'^(hepatic\s*function\s*(panel)?|liver\s*function\s*(panel)?)$',
        caseSensitive: false): 'Liver Function',
    // Renal Function Panel / Basic Metabolic (US)
    RegExp(r'^(renal\s*function\s*(panel)?|kidney\s*function\s*(panel)?)$',
        caseSensitive: false): 'Kidney Function',
    // Lipid Panel / Lipid Profile (US — same terms used)
    RegExp(
        r'^(lipid\s*(panel|profile|screen|battery)|cholesterol\s*panel|cardiovascular\s*risk\s*panel)$',
        caseSensitive: false): 'Lipid Panel',
    // Thyroid Panel (US)
    RegExp(
        r'^(thyroid\s*panel|thyroid\s*function\s*panel|thyroid\s*stimulating\s*hormone\s*panel)$',
        caseSensitive: false): 'Thyroid',
    // Vitamin / Micronutrient Panel (US)
    RegExp(
        r'^(micronutrient\s*(panel)?|nutritional\s*(panel|status)|vitamin\s*&\s*mineral\s*(panel)?)$',
        caseSensitive: false): 'Vitamins',
    // Coagulation Panel (US: PT/INR/APTT)
    RegExp(
        r'^(coagulation\s*(panel|profile|studies)?|hemostasis(\s*panel)?|clotting\s*(panel|studies)?)$',
        caseSensitive: false): 'Coagulation',
    // Cardiac Panel (US)
    RegExp(
        r'^(cardiac\s*(panel|risk\s*panel|biomarker\s*panel)|heart\s*health\s*panel)$',
        caseSensitive: false): 'Cardiac',
  };

  /// Returns the canonical panel name if [line] is a section header, else null.
  ///
  /// Strips common decorators before matching:
  ///   • Wrapping brackets:  "[LIPID PROFILE]" → "LIPID PROFILE"
  ///   • Trailing parentheticals: "LIVER PROFILE (LFT)" → "LIVER PROFILE"
  ///   • Trailing punctuation: "LIVER FUNCTION:" → "LIVER FUNCTION"
  String? _detectPanelHeader(String line) {
    var trimmed = line
        .trim()
        .replaceAll(RegExp(r'^[\[({]'), '') // strip leading bracket
        .replaceAll(RegExp(r'[\])}]+$'), '') // strip trailing bracket
        .replaceAll(RegExp(r'\s*\([^)]*\)\s*$'),
            '') // strip trailing parenthetical "(LFT)"
        .replaceAll(RegExp(r'[\:\-\*\=\.]+$'), '') // strip trailing punctuation
        .trim();
    for (final entry in _panelHeaders.entries) {
      if (entry.key.hasMatch(trimmed)) return entry.value;
    }
    return null;
  }

  // ── Main entry point ───────────────────────────────────────────────────────

  List<BiomarkerResult> parseText(String rawText) {
    // 1. Normalize whitespace
    final normalized = rawText
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .trim();

    final lines = normalized
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final results = <BiomarkerResult>[];
    String? pendingLabel;
    String? currentPanel; // tracks the current RCPA section header

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      // ── Step 1: Check for panel section header FIRST (before noise filter) ──
      final detectedPanel = _detectPanelHeader(line);
      if (detectedPanel != null) {
        currentPanel = detectedPanel;
        pendingLabel = null;
        continue;
      }

      // ── Step 2: Skip noise lines ─────────────────────────────────────────
      if (_isNoiseLine(line)) {
        pendingLabel = null;
        continue;
      }

      // ── Step 3: Try parsing strategies ───────────────────────────────────
      BiomarkerResult? result;

      // Strategy E: known synonym prefix + value. This handles labels that
      // contain digits/hyphens, such as "SERUM 25-HYDROXY VITAMIN D".
      result = _tryKnownLabelLine(line, currentPanel);
      if (result != null) {
        results.add(result);
        continue;
      }

      // Strategy D: pending label + this line has a value
      if (pendingLabel != null) {
        result = _tryTwoLine(pendingLabel, line, currentPanel);
        pendingLabel = null;
        if (result != null) {
          results.add(result);
          continue;
        }
      }

      // Strategy C: tab / multi-space tabular row
      result = _tryTabularLine(line, currentPanel);
      if (result != null) {
        results.add(result);
        continue;
      }

      // Strategy A+B: single-line parse
      result = _trySingleLine(line, currentPanel);
      if (result != null) {
        results.add(result);
        continue;
      }

      // If line looks like a biomarker label with no value, hold for two-line
      if (_looksLikeBiomarkerLabel(line)) {
        pendingLabel = line;
      }
    }

    // ── Step 4: Deduplicate by canonical name ────────────────────────────────
    // Preference order when a canonical name appears more than once:
    //   1. Has a panel context (came after a recognised section header)
    //   2. Has a real unit (not empty, not bare "-")
    //   3. Earlier occurrence (default)
    // This prevents a reference-range row that appears before the actual
    // result row from permanently displacing the correct value.
    final seen = <String, BiomarkerResult>{};
    for (final r in results) {
      final existing = seen[r.canonicalName];
      if (existing == null) {
        seen[r.canonicalName] = r;
      } else {
        // Prefer whichever has panel context
        final rHasPanel = r.panel != null;
        final eHasPanel = existing.panel != null;
        if (rHasPanel && !eHasPanel) {
          seen[r.canonicalName] = r;
          continue;
        }
        if (eHasPanel && !rHasPanel) continue;
        // Both or neither have panel — prefer the one with a real unit
        final rHasUnit = r.unit.isNotEmpty && r.unit != '-' && r.unit != '–';
        final eHasUnit = existing.unit.isNotEmpty &&
            existing.unit != '-' &&
            existing.unit != '–';
        if (rHasUnit && !eHasUnit) {
          seen[r.canonicalName] = r;
        }
        // Otherwise keep existing (first-seen)
      }
    }
    final List<BiomarkerResult> deduped = seen.values.toList();

    // ── Step 5: Backfill panel from canonical category for markers with no
    //    detected header (e.g. scanned photos where header OCR failed) ─────────
    return deduped.map((r) {
      if (r.panel != null) return r;
      final inferredPanel = _inferPanelFromCanonical(r.canonicalName);
      if (inferredPanel == null) return r;
      return BiomarkerResult(
        label: r.label,
        canonicalName: r.canonicalName,
        value: r.value,
        unit: r.unit,
        status: r.status,
        referenceRange: r.referenceRange,
        flag: r.flag,
        interpretation: r.interpretation,
        panel: inferredPanel,
      );
    }).toList();
  }

  // ── Canonical-name → panel fallback ───────────────────────────────────────
  // Used when no panel header was detected in the OCR text.
  static const _canonicalPanelMap = <String, String>{
    // Full Blood Count
    'haemoglobin': 'Full Blood Count',
    'haematocrit': 'Full Blood Count',
    'rbc': 'Full Blood Count',
    'wbc': 'Full Blood Count',
    'platelets': 'Full Blood Count',
    'mcv': 'Full Blood Count',
    'mch': 'Full Blood Count',
    'mchc': 'Full Blood Count',
    'rdw': 'Full Blood Count',
    'neutrophils': 'Full Blood Count',
    'lymphocytes': 'Full Blood Count',
    'monocytes': 'Full Blood Count',
    'eosinophils': 'Full Blood Count',
    'basophils': 'Full Blood Count',
    'mpv': 'Full Blood Count',
    'esr': 'Full Blood Count',
    // Liver Function
    'alt': 'Liver Function',
    'ast': 'Liver Function',
    'ggt': 'Liver Function',
    'alp': 'Liver Function',
    'bilirubin': 'Liver Function',
    'bilirubin_direct': 'Liver Function',
    'bilirubin_indirect': 'Liver Function',
    'albumin': 'Liver Function',
    'total_protein': 'Liver Function',
    'globulin': 'Liver Function',
    // Kidney Function
    'creatinine': 'Kidney Function',
    'egfr': 'Kidney Function',
    'urea': 'Kidney Function',
    'uric_acid': 'Kidney Function',
    'cystatin_c': 'Kidney Function',
    // Electrolytes (reported within kidney panel in AU)
    'sodium': 'Kidney Function',
    'potassium': 'Kidney Function',
    'chloride': 'Kidney Function',
    'bicarbonate': 'Kidney Function',
    'magnesium': 'Electrolytes',
    'calcium': 'Electrolytes',
    'phosphate': 'Electrolytes',
    // Lipids
    'total_cholesterol': 'Lipid Panel',
    'ldl': 'Lipid Panel',
    'hdl': 'Lipid Panel',
    'triglycerides': 'Lipid Panel',
    'vldl': 'Lipid Panel',
    'non_hdl': 'Lipid Panel',
    'apob': 'Lipid Panel',
    'lp_a': 'Lipid Panel',
    'tg_hdl_ratio': 'Lipid Panel',
    // Thyroid
    'tsh': 'Thyroid',
    'free_t4': 'Thyroid',
    'free_t3': 'Thyroid',
    'anti_tpo': 'Thyroid',
    'anti_thyroglobulin': 'Thyroid',
    // Metabolic / Diabetes
    'fasting_glucose': 'Metabolic / Diabetes',
    'hba1c': 'Metabolic / Diabetes',
    'fasting_insulin': 'Metabolic / Diabetes',
    'homa_ir': 'Metabolic / Diabetes',
    // Iron Studies
    'ferritin': 'Iron Studies',
    'iron': 'Iron Studies',
    'tibc': 'Iron Studies',
    'transferrin_saturation': 'Iron Studies',
    'folate': 'Iron Studies',
    'vitamin_b12': 'Iron Studies',
    // Vitamins
    'vitamin_d': 'Vitamins',
    'zinc': 'Vitamins',
    // Hormones
    'testosterone': 'Hormones',
    'free_testosterone': 'Hormones',
    'shbg': 'Hormones',
    'cortisol': 'Hormones',
    'igf1': 'Hormones',
    'psa': 'Hormones',
    'estradiol': 'Hormones',
    'progesterone': 'Hormones',
    'lh': 'Hormones',
    'fsh': 'Hormones',
    'prolactin': 'Hormones',
    'amh': 'Hormones',
    'dhea_s': 'Hormones',
    // Inflammation
    'hs_crp': 'Inflammation',
    'crp': 'Inflammation',
    'fibrinogen': 'Inflammation',
  };

  String? _inferPanelFromCanonical(String canonicalName) =>
      _canonicalPanelMap[canonicalName];

  // ── Noise detection ────────────────────────────────────────────────────────

  static const _noiseKeywords = [
    // ── Australian RCPA report metadata ──────────────────────────────────────
    'patient name', 'dob:', 'date of birth', 'collected:', 'date collected',
    'requesting', 'medicare', 'provider no', 'clinical notes',
    'accession', 'result reported', 'copy to', 'page of',
    'method:', 'instrument', 'lab no', 'req no', 'ref no',
    'printed by', 'authorised by', 'validated by', 'reported by',
    'telephone:', 'fax:', 'address:', 'normal range\t', 'reference\t',
    'all rights', 'confidential', 'sonic healthcare', 'pathology', 'www.',
    'this report', 'results phoned', 'specimen received',
    // ── Reference range header rows (AU + PK + US) ────────────────────────
    'reference range', 'normal range', 'normal limits', 'reference interval',
    'biological reference', 'reportable range', 'therapeutic range',
    'reference values', 'expected values', 'interval reference',
    // ── Pakistani lab report metadata ─────────────────────────────────────
    'age:', 'sex:', 'gender:', 'sample type:', 'specimen type:', 'specimen:',
    'reg no:', 'report no:', 'barcode:', 'sample id:', 'sample no:',
    'reported on:', 'received on:', 'collected on:', 'reported at:',
    'collected by:', 'referred by:', 'dr.', 'cnic:', 'nic:',
    'mr no:', 'uhid:', 'visit no:', 'ward:', 'bed no:',
    // ── US lab report metadata ─────────────────────────────────────────────
    'specimen id:', 'collection date:', 'report date:', 'ordering provider:',
    'npi:', 'test code:', 'lab director:', 'client:', 'account:',
    'in range', 'out of range', 'critical range', 'panic range',
    // ── Column headers (prevent header row from being parsed as a result) ──
    'test name', 'test result', 'units', 'result units',
    'investigation', 'analyte', 'component',
    // ── AKUH / large Pakistani lab-specific noise blocks ──────────────────
    // Reference range recommendation sections (NCEP, ADA, etc.)
    'recommended range', 'recommended ranges',
    'ncep', 'atpiii',
    // Threshold narrative lines in lipid / glucose sections
    'less than or equal', 'more than or equal', 'greater than or equal',
    'optimal level', 'above optimal',
    'borderline high', 'very high level', 'high level',
    'without known', 'with known', 'coronary artery',
    // Glucose interpretation section
    'normal fasting', 'impaired fasting', 'provisional diagnosis',
    // Citation and notes footers
    'reference:', 'tietz', 'note:', 'please note',
    // AKUH electronic signature / legal disclaimer lines
    'computer generated report', 'electronic report', 'legal purposes',
    'does not require any signature',
    // Contact / phone header lines — AKUH: "Tel: 34930051 Ext. 1552"
    'tel:', 'tel.:', 'ext.', 'fax no', 'phone no', 'mobile no',
    'contact no', 'helpline',
    // AKUH header / pagination metadata
    'request slip', 'medical record #', 'account #',
    'specimen id :', 'page 1', 'page 2', 'page 3', 'contd. on',
    // TSH age-stratified reference table labels
    'age range', 'cord blood', 'premature,', 'birth-4 days',
    // Gender-specific reference range lines ("Male : <55", "Female : <38")
    'male :', 'female :', 'male:<', 'female:<',
    // Interpretation section headers (B12, glucose)
    'interpretation:',
    // AKUH report header fields
    'requesting physician', 'location :', 'location:',
    'clinical information', 'previous results',
  ];

  // Matches a pure reference-range line: "13.5 - 17.5" / "< 200" / "> 0.5"
  // These must NOT be parsed as a result value.
  static final _refRangeOnlyLine = RegExp(
    r'^[<>≤≥]?\s*\d+[.,]?\d*\s*([-–]\s*\d+[.,]?\d*)?\s*[A-Za-z/%µμ]*$',
  );

  // Matches AKUH-style triple-dash reference ranges: "0.7---27.0", "1.0---39.0"
  // These appear in TSH age-stratified tables and lipid guideline tables.
  // A standalone line matching this is always a reference range, never a result.
  static final _tripleDashRangePattern = RegExp(
    r'\d+[.,]?\d*\s*-{2,}\s*\d+[.,]?\d*',
  );

  bool _isNoiseLine(String line) {
    final lower = line.toLowerCase();
    if (_hasKnownBiomarkerResultPrefix(line)) return false;
    if (_noiseKeywords.any((k) => lower.contains(k))) return true;
    // No digits at all → only valid if it's a known biomarker label
    if (!line.contains(RegExp(r'\d'))) {
      return !_looksLikeBiomarkerLabel(line);
    }
    // Looks like date metadata. Avoid applying this to all rows: decimal
    // reference ranges such as "8.6-10.2" can otherwise be mistaken for dates.
    if (RegExp(r'\b(?:dob|date|collected|reported|received|acquisition)\b',
                caseSensitive: false)
            .hasMatch(line) &&
        line.contains(RegExp(r'\b\d{1,2}[/\-\.]\d{1,2}[/\-\.]\d{2,4}\b'))) {
      return true;
    }
    // Looks like a phone number (only digits, spaces, brackets, dashes)
    if (RegExp(r'^[\d\s\-\+\(\)]{7,20}$').hasMatch(line)) return true;
    // Looks like a contact/phone header: "Tel: 34930051 Ext. 1552"
    if (RegExp(r'\btel[.:]', caseSensitive: false).hasMatch(line)) return true;
    // Line contains an 8+ digit block — almost certainly a phone or barcode
    if (RegExp(r'\b\d{8,}\b').hasMatch(line)) return true;
    if (line.length < 3) return true;
    // Pure reference-range line with no label — e.g. "13.5 - 17.5 g/dL"
    if (_refRangeOnlyLine.hasMatch(line.trim())) return true;
    // AKUH triple-dash reference range — e.g. "0.7---27.0", "Premature,28-36 weeks 0.7---27.0"
    if (_tripleDashRangePattern.hasMatch(line)) return true;
    return false;
  }

  bool _hasKnownBiomarkerResultPrefix(String line) {
    final lowerLine = line.toLowerCase();
    for (final canonical in _synonymEngine.getAllCanonicalNames()) {
      final labels = [
        canonical.replaceAll('_', ' '),
        ..._synonymEngine.listSynonyms(canonical),
      ]..sort((a, b) => b.length.compareTo(a.length));
      for (final label in labels) {
        final lowerLabel = label.toLowerCase();
        if (!lowerLine.startsWith(lowerLabel)) continue;
        final rest = line.substring(label.length).trim();
        if (rest.startsWith(RegExp(r'[<>≤≥]?\s*\d'))) return true;
      }
    }
    return false;
  }

  bool _looksLikeBiomarkerLabel(String line) {
    if (line.contains(RegExp(r'\d'))) return false;
    if (line.length < 2 || line.length > 60) return false;
    // Try direct synonym match, then word-sensitivity normalised form
    if (_synonymEngine.resolveCanonicalName(line) != null) return true;
    final correction = _wordSensitivity.resolve(line);
    return correction.canonicalName != null;
  }

  // ── Strategy A/B: single line ──────────────────────────────────────────────
  // Pattern: label [colon/space] [><≤≥]? value [flag] [unit] [ref in brackets/parens]
  // The optional [><≤≥] prefix handles values like "eGFR >90" and "CRP <5".
  static final _singleLineRegex = RegExp(
    r'^(.+?)\s*:?\s+([<>≤≥]?\s*[\d]+(?:[.,][\d]+)?)([HhLlAa\*\^]{1,2})?\s*([A-Za-z/%µμ\^0-9\./\*\-]+)?(?:\s+(.+?))?$',
    caseSensitive: false,
  );

  // Extracts the comparison operator prefix from a raw value string ("<", ">", etc.)
  // and returns the numeric part and the prefix separately.
  static (double?, String?) _parseValueWithPrefix(String raw) {
    final stripped = raw.replaceAll(RegExp(r'^[<>≤≥]\s*'), '');
    final numeric = double.tryParse(stripped.replaceAll(',', '.'));
    if (numeric == null) return (null, null);
    final prefix =
        raw.trim().startsWith(RegExp(r'[<>≤≥]')) ? raw.trim()[0] : null;
    return (numeric, prefix);
  }

  // Detects "value – value" range pattern embedded in a line.
  // e.g. "13.5 - 17.5" or "3.50-5.50"
  static final _inlineRangePattern = RegExp(
    r'\d+[.,]?\d*\s*[-–]\s*\d+[.,]?\d*',
  );

  BiomarkerResult? _trySingleLine(String line, String? panel) {
    final m = _singleLineRegex.firstMatch(line);
    if (m == null) return null;

    final rawLabel = m.group(1)?.trim() ?? '';
    final rawValueStr = (m.group(2) ?? '').trim();
    final inlineFlag = m.group(3)?.trim();
    var unit = m.group(4)?.trim() ?? '';
    final trailingText = m.group(5)?.trim() ?? '';
    final refBracket = _extractReferenceRange(trailingText);

    // Strip trailing periods from unit — AKUH prints "mg/dl." with dot after unit
    unit = unit.replaceAll(RegExp(r'\.+$'), '');

    if (rawLabel.isEmpty || double.tryParse(rawLabel) != null) return null;
    // Parse value, handling optional >/< prefix (e.g. eGFR >90, CRP <5)
    final (value, valuePrefix) = _parseValueWithPrefix(rawValueStr);
    if (value == null) return null;
    if (RegExp(r'[a-zA-Z]').allMatches(rawLabel).length < 2) return null;
    // Rebuild rawValue for reference range bug guards (strips prefix)
    final rawValue =
        rawValueStr.replaceAll(RegExp(r'^[<>≤≥]\s*'), '').replaceAll(',', '.');

    // ── Bug guard: unit is a bare dash or starts with dash(es)+digits ───────
    // This means the line is "Label refMin – refMax [unit]" (reference range
    // row with no actual result), and we extracted refMin as the value.
    // Examples:  "Haemoglobin 13.5 - 17.5 g/dL"  →  unit="-", reject.
    //            "Glucose 3.50-5.50"               →  unit="-5.50", reject.
    //            "TSH age group 0.7---27.0"         →  unit="---27.0", reject.
    if (unit == '-' || unit == '–') return null;
    if (unit.startsWith('-') &&
        unit.length > 1 &&
        RegExp(r'^-+[\d.,]+').hasMatch(unit)) {
      return null;
    }

    // ── Bug guard: inline range in the unparsed tail of the line ───────────
    // e.g. "Sodium 138 mmol/L 136 - 145" — the "136 - 145" at the end is
    // the reference range. That's fine (we drop it). But if BOTH numbers in
    // the range come BEFORE the unit, the label must be picking up the wrong
    // number. Detect: raw line still contains a number–dash–number sequence
    // whose first number matches our extracted value — i.e. we grabbed the
    // lower bound of a range, not an actual result.
    final afterLabel = line.substring(rawLabel.length).trim();
    if (_inlineRangePattern.hasMatch(afterLabel)) {
      // The remaining text contains "X - Y". Our extracted value is X (the
      // range minimum). Reject — this is a reference-range-only line.
      final rangeMatch = _inlineRangePattern.firstMatch(afterLabel)!;
      final rangeStart = rangeMatch
          .group(0)!
          .split(RegExp(r'[-–]'))[0]
          .trim()
          .replaceAll(',', '.');
      if (rangeStart == rawValue && unit.startsWith('-')) return null;
    }

    // ── Word sensitivity: normalise OCR label + resolve canonical ─────────────
    final correction = _wordSensitivity.resolve(rawLabel);
    final canonical = correction.canonicalName;
    if (canonical == null) return null;
    final displayLabel = correction.wasAutoCorrected
        ? correction.correctedLabel // show the corrected form in the UI
        : rawLabel;

    final status = _statusEngine.evaluate(canonical, value, unit: unit);

    // Reference range priority: (1) OCR-extracted bracket, (2) status engine,
    // (3) medical glossary fallback when status engine returns empty.
    String refRange;
    if (refBracket.isNotEmpty) {
      refRange = refBracket;
    } else {
      refRange = _statusEngine.getReferenceRangeText(canonical, unit: unit);
      if (refRange.isEmpty) {
        refRange = correction.glossaryRange.isNotEmpty
            ? correction.glossaryRange
            : _wordSensitivity.getGlossaryRange(canonical);
      }
    }

    // Combine OCR flag (H/L) and value prefix (>/< for threshold values like eGFR >90)
    final combinedFlag = [
      if (valuePrefix != null) valuePrefix,
      if (inlineFlag != null && inlineFlag.isNotEmpty) inlineFlag.toUpperCase(),
    ].join();

    return BiomarkerResult(
      label: displayLabel,
      canonicalName: canonical,
      value: value,
      unit: unit,
      status: status,
      referenceRange: refRange.isNotEmpty ? refRange : null,
      flag: combinedFlag.isNotEmpty ? combinedFlag : null,
      interpretation: _interpret(status),
      panel: panel,
    );
  }

  // ── Strategy C: tabular row ────────────────────────────────────────────────
  BiomarkerResult? _tryTabularLine(String line, String? panel) {
    final cols = line
        .split(RegExp(r'\t|  +'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (cols.length < 2) return null;

    final rawLabel = cols[0];
    if (rawLabel.isEmpty || double.tryParse(rawLabel) != null) return null;

    final valueMatch =
        RegExp(r'^([<>≤≥]?\s*[\d]+(?:[.,][\d]+)?)([HhLlAa\*]{1,2})?$')
            .firstMatch(cols[1]);
    if (valueMatch == null) return null;

    final rawValueStr = (valueMatch.group(1) ?? '').trim();
    final flag = valueMatch.group(2)?.trim();
    final (value, valuePrefix) = _parseValueWithPrefix(rawValueStr);
    if (value == null) return null;

    var unit = cols.length > 2 ? cols[2] : '';
    String? refRange;
    // A reference range column looks like "1.5–3.5" or "<200" or ">0.5".
    // A unit column looks like "mmol/L" or "x10^9/L" or "g/L".
    // We distinguish them by checking for the leading-digit-then-dash or
    // leading-comparison-operator patterns that characterise reference ranges.
    final refRangeLike = RegExp(r'^\d+[.,]?\d*\s*[-–]\s*\d+|^[<>≤≥]\s*\d+');
    if (refRangeLike.hasMatch(unit)) {
      refRange = _extractReferenceRange(unit);
      unit = cols.length > 3 ? cols[3] : '';
    }
    if (cols.length > 3 && refRange == null) {
      refRange = _extractReferenceRange(cols.skip(3).join(' '));
    }

    final correction = _wordSensitivity.resolve(rawLabel);
    final canonical = correction.canonicalName;
    if (canonical == null) return null;
    final status = _statusEngine.evaluate(canonical, value, unit: unit);

    // Glossary fallback if no OCR ref was found
    if (refRange == null) {
      final engineRange =
          _statusEngine.getReferenceRangeText(canonical, unit: unit);
      if (engineRange.isNotEmpty) {
        refRange = engineRange;
      } else {
        final glRange = correction.glossaryRange.isNotEmpty
            ? correction.glossaryRange
            : _wordSensitivity.getGlossaryRange(canonical);
        if (glRange.isNotEmpty) refRange = glRange;
      }
    }

    final combinedFlag = [
      if (valuePrefix != null) valuePrefix,
      if (flag != null && flag.isNotEmpty) flag.toUpperCase(),
    ].join();

    return BiomarkerResult(
      label: correction.wasAutoCorrected ? correction.correctedLabel : rawLabel,
      canonicalName: canonical,
      value: value,
      unit: unit,
      status: status,
      referenceRange: refRange,
      flag: combinedFlag.isNotEmpty ? combinedFlag : null,
      interpretation: _interpret(status),
      panel: panel,
    );
  }

  static String _extractReferenceRange(String text) {
    var ref = text.trim();
    if (ref.isEmpty) return '';
    if (ref.startsWith('(') && ref.endsWith(')')) {
      ref = ref.substring(1, ref.length - 1).trim();
    }
    return ref;
  }

  BiomarkerResult? _tryKnownLabelLine(String line, String? panel) {
    final candidates = <(String, String)>[];
    for (final canonical in _synonymEngine.getAllCanonicalNames()) {
      candidates.add((canonical, canonical.replaceAll('_', ' ')));
      for (final synonym in _synonymEngine.listSynonyms(canonical)) {
        candidates.add((canonical, synonym));
      }
    }
    candidates.sort((a, b) => b.$2.length.compareTo(a.$2.length));

    final lowerLine = line.toLowerCase();
    for (final (canonical, label) in candidates) {
      final lowerLabel = label.toLowerCase();
      if (!lowerLine.startsWith(lowerLabel)) continue;
      final rest = line.substring(label.length).trim();
      if (rest.isEmpty || !rest.startsWith(RegExp(r'[<>≤≥]?\s*\d'))) {
        continue;
      }

      final m = RegExp(
        r'^([<>≤≥]?\s*[\d]+(?:[.,][\d]+)?)([HhLlAa\*\^]{1,2})?\s*([A-Za-z/%µμ\^0-9\./\*\-]+)?(?:\s+(.+?))?$',
        caseSensitive: false,
      ).firstMatch(rest);
      if (m == null) continue;

      final (value, valuePrefix) = _parseValueWithPrefix(m.group(1)!.trim());
      if (value == null) continue;
      final flag = m.group(2)?.trim();
      final unit = (m.group(3)?.trim() ?? '').replaceAll(RegExp(r'\.+$'), '');
      final refRange = _extractReferenceRange(m.group(4)?.trim() ?? '');
      final status = _statusEngine.evaluate(canonical, value, unit: unit);
      final combinedFlag = [
        if (valuePrefix != null) valuePrefix,
        if (flag != null && flag.isNotEmpty) flag.toUpperCase(),
      ].join();

      return BiomarkerResult(
        label: label,
        canonicalName: canonical,
        value: value,
        unit: unit,
        status: status,
        referenceRange: refRange.isNotEmpty
            ? refRange
            : _statusEngine.getReferenceRangeText(canonical, unit: unit),
        flag: combinedFlag.isNotEmpty ? combinedFlag : null,
        interpretation: _interpret(status),
        panel: panel,
      );
    }
    return null;
  }

  // ── Strategy D: two-line ──────────────────────────────────────────────────
  BiomarkerResult? _tryTwoLine(String label, String valueLine, String? panel) {
    final trimmedValueLine = valueLine.trim();

    // ── Bug guard: valueLine is a reference range, not a result ─────────────
    // e.g. label="Haemoglobin", valueLine="13.5 - 17.5 g/dL"
    // The two-line strategy would extract "13.5" as the value and "-" as the
    // unit — completely wrong. Detect and reject.
    if (_inlineRangePattern.hasMatch(trimmedValueLine)) {
      // If the FIRST thing on the line is the start of a range (digit-dash-digit),
      // this is a reference range row, not a result line.
      final rangeMatch = _inlineRangePattern.firstMatch(trimmedValueLine)!;
      if (rangeMatch.start == 0 ||
          trimmedValueLine.substring(0, rangeMatch.start).trim().isEmpty) {
        return null;
      }
    }

    final m = RegExp(
            r'^([\d]+(?:[.,][\d]+)?)\s*([HhLlAa\*]{1,2})?\s*([A-Za-z/%µμ\^0-9\./\-]{1,20})?')
        .firstMatch(trimmedValueLine);
    if (m == null) return null;

    final rawValue = (m.group(1) ?? '').replaceAll(',', '.');
    final flag = m.group(2)?.trim();
    // Strip trailing periods — AKUH units like "mg/dl." need cleaning
    var unit = (m.group(3)?.trim() ?? '').replaceAll(RegExp(r'\.+$'), '');
    final value = double.tryParse(rawValue);
    if (value == null) return null;

    // ── Bug guard: unit is a bare dash or multi-dash+digits (range separator) ──
    if (unit == '-' || unit == '–') return null;
    if (unit.startsWith('-') &&
        unit.length > 1 &&
        RegExp(r'^-+[\d.,]+').hasMatch(unit)) {
      return null;
    }

    final correction = _wordSensitivity.resolve(label);
    final canonical = correction.canonicalName;
    if (canonical == null) return null;
    final status = _statusEngine.evaluate(canonical, value, unit: unit);

    // Glossary fallback for two-line strategy (no bracket range available)
    String? refRange;
    final engineRange =
        _statusEngine.getReferenceRangeText(canonical, unit: unit);
    if (engineRange.isNotEmpty) {
      refRange = engineRange;
    } else {
      final glRange = correction.glossaryRange.isNotEmpty
          ? correction.glossaryRange
          : _wordSensitivity.getGlossaryRange(canonical);
      if (glRange.isNotEmpty) refRange = glRange;
    }

    return BiomarkerResult(
      label: correction.wasAutoCorrected ? correction.correctedLabel : label,
      canonicalName: canonical,
      value: value,
      unit: unit,
      status: status,
      referenceRange: refRange,
      flag: (flag != null && flag.isNotEmpty) ? flag.toUpperCase() : null,
      interpretation: _interpret(status),
      panel: panel,
    );
  }

  // ── Interpretation text ────────────────────────────────────────────────────
  String _interpret(HealthStatus status) {
    switch (status) {
      case HealthStatus.normal:
        return 'Within normal range';
      case HealthStatus.caution:
        return 'Borderline — monitor closely';
      case HealthStatus.high:
        return 'Above normal — consult your doctor';
      case HealthStatus.low:
        return 'Below normal — consult your doctor';
      case HealthStatus.needsReview:
        return 'Could not auto-classify — verify manually';
    }
  }
}
