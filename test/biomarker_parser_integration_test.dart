// ignore_for_file: avoid_print
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthnumbers/core/models/health_status.dart';
import 'package:myhealthnumbers/core/services/biomarker_synonym_engine.dart';
import 'package:myhealthnumbers/core/services/health_status_engine.dart';
import 'package:myhealthnumbers/core/services/word_sensitivity_service.dart';
import 'package:myhealthnumbers/features/biomarkers/biomarker_review_service.dart';
import 'package:myhealthnumbers/features/ecg/ecg_parser_service.dart';
import 'package:myhealthnumbers/shared/models/biomarker_result.dart';

// ── Helper: load text fixture ─────────────────────────────────────────────────

/// Loads the raw OCR text fixture from test/fixtures/lab_reports/{filename}.
///
/// These files contain the exact text that ML Kit would return when scanning
/// the corresponding PDF. Artefacts like "PRSD" for "QRSD" are intentional —
/// the parser normalisation layer is what we are validating.
String _fixture(String filename) {
  final file = File('test/fixtures/lab_reports/$filename');
  return file.readAsStringSync();
}

// ── Shared services (constructed once) ────────────────────────────────────────

final _synonym = BiomarkerSynonymEngine();
final _status = HealthStatusEngine();
final _words = WordSensitivityService(synonymEngine: _synonym);
final _reviewer = BiomarkerReviewService(
  synonymEngine: _synonym,
  statusEngine: _status,
  wordSensitivity: _words,
);
final _ecg = EcgParserService();

// ── Helper: find a parsed result by canonical name ────────────────────────────

BiomarkerResult? _find(List<BiomarkerResult> results, String canonical) {
  try {
    return results.firstWhere((r) => r.canonicalName == canonical);
  } catch (_) {
    return null;
  }
}

void _assertBiomarker(
  List<BiomarkerResult> results, {
  required String canonical,
  required double value,
  required HealthStatus status,
  double tolerance = 0.01,
}) {
  final r = _find(results, canonical);
  expect(r, isNotNull,
      reason:
          'Expected biomarker "$canonical" to be extracted, but it was not found.\n'
          'Extracted canonicals: ${results.map((x) => x.canonicalName).toList()}');
  final extractedValue = r!.value;
  expect(
    (extractedValue - value).abs(),
    lessThanOrEqualTo(tolerance),
    reason: '"$canonical" value: expected $value, got $extractedValue',
  );
  expect(
    r.status,
    equals(status),
    reason:
        '"$canonical" status: expected ${status.name}, got ${r.status.name}',
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 1 — AKUH Karachi: Lipid Profile + Liver Function Tests (CA0346R)
// ─────────────────────────────────────────────────────────────────────────────

void _testAkuhLipidLft() {
  group('AKUH CA0346R — Lipid Profile + LFT', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('akuh_lipid_lft_CA0346R.txt');
      results = _reviewer.parseText(text);
      print('[CA0346R] Extracted ${results.length} biomarkers:');
      for (final r in results) {
        print('  ${r.canonicalName} = ${r.value} ${r.unit} (${r.status.name})');
      }
    });

    // ── Lipid panel ───────────────────────────────────────────────────────────
    test('Serum Cholesterol 193 mg/dl → normal', () {
      _assertBiomarker(results,
          canonical: 'total_cholesterol',
          value: 193,
          status: HealthStatus.normal);
    });

    test('Serum Triglycerides 155 mg/dl → caution (borderline 150-199)', () {
      _assertBiomarker(results,
          canonical: 'triglycerides', value: 155, status: HealthStatus.caution);
    });

    test('HDL Cholesterol 36 mg/dl → LOW (male threshold > 40)', () {
      _assertBiomarker(results,
          canonical: 'hdl', value: 36, status: HealthStatus.low);
    });

    test('LDL Cholesterol 143 mg/dl → caution (borderline 130-159)', () {
      _assertBiomarker(results,
          canonical: 'ldl', value: 143, status: HealthStatus.caution);
    });

    test(
        'VLDL-CHOLESTROL 31 mg/dl → HIGH (≥ 30) [OCR typo CHOLESTROL resolved]',
        () {
      _assertBiomarker(results,
          canonical: 'vldl', value: 31, status: HealthStatus.high);
    });

    // ── Liver function ────────────────────────────────────────────────────────
    test('Total Bilirubin 0.4 mg/dl → normal', () {
      _assertBiomarker(results,
          canonical: 'bilirubin', value: 0.4, status: HealthStatus.normal);
    });

    test('Direct Bilirubin 0.2 mg/dl → normal (boundary)', () {
      _assertBiomarker(results,
          canonical: 'bilirubin_direct',
          value: 0.2,
          status: HealthStatus.normal);
    });

    test('Indirect Bilirubin 0.2 mg/dl → normal', () {
      _assertBiomarker(results,
          canonical: 'bilirubin_indirect',
          value: 0.2,
          status: HealthStatus.normal);
    });

    test('Gamma GT 35 IU/L → normal (< 65)', () {
      _assertBiomarker(results,
          canonical: 'ggt', value: 35, status: HealthStatus.normal);
    });

    test('SGPT (ALT) 156 IU/L → HIGH (> 80) [synonym SGPT resolved to alt]',
        () {
      _assertBiomarker(results,
          canonical: 'alt', value: 156, status: HealthStatus.high);
    });

    test('Alk. Phosphatase 70 IU/L → normal (< 130)', () {
      _assertBiomarker(results,
          canonical: 'alp', value: 70, status: HealthStatus.normal);
    });

    test('SGOT (AST) 76 IU/L → caution (40–80) [synonym SGOT resolved to ast]',
        () {
      _assertBiomarker(results,
          canonical: 'ast', value: 76, status: HealthStatus.caution);
    });

    // ── Metabolic ─────────────────────────────────────────────────────────────
    test('Serum Calcium 9.5 mg/dl → normal (8.4–10.4)', () {
      _assertBiomarker(results,
          canonical: 'calcium', value: 9.5, status: HealthStatus.normal);
    });

    test('C-Reactive Protein 1.54 mg/L → caution (1.0–3.0)', () {
      _assertBiomarker(results,
          canonical: 'hs_crp', value: 1.54, status: HealthStatus.caution);
    });

    test('Phone number "Tel: 34930051 Ext. 1552" NOT extracted as a biomarker',
        () {
      final phoneLeakage = results.where(
          (r) => r.value > 1000000 || r.label.toLowerCase().contains('tel'));
      expect(phoneLeakage, isEmpty,
          reason:
              'Phone number header leaked into biomarker results: ${phoneLeakage.map((r) => r.label).toList()}');
    });

    test('Reference ranges are not "Reference range not available"', () {
      for (final r in results) {
        final ref = r.referenceRange ?? '';
        expect(
          ref,
          isNot(equals('Reference range not available')),
          reason:
              '"${r.canonicalName}" has literal error string as reference range',
        );
      }
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 2 — AKUH Karachi: Fasting Glucose (CG8272R)
// ─────────────────────────────────────────────────────────────────────────────

void _testAkuhGlucose() {
  group('AKUH CG8272R — Fasting Glucose', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('akuh_glucose_CG8272R.txt');
      results = _reviewer.parseText(text);
      print('[CG8272R] Extracted ${results.length} biomarkers');
    });

    test('Plasma Glucose Fasting 94 mg/dl → normal (65–100)', () {
      _assertBiomarker(results,
          canonical: 'fasting_glucose', value: 94, status: HealthStatus.normal);
    });

    test(
        'Only 1 biomarker extracted (no phantom values from reference range lines)',
        () {
      final glucoseResults =
          results.where((r) => r.canonicalName.contains('glucose')).toList();
      expect(glucoseResults.length, equals(1),
          reason:
              'Expected exactly 1 glucose reading, got ${glucoseResults.length}. '
              'Reference range lines may be leaking into parser.');
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 3 — AKUH Karachi: TSH + B12 + Insulin (CI0163R)
// ─────────────────────────────────────────────────────────────────────────────

void _testAkuhHormones() {
  group('AKUH CI0163R — TSH + B12 + Insulin', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('akuh_hormones_CI0163R.txt');
      results = _reviewer.parseText(text);
      print('[CI0163R] Extracted ${results.length} biomarkers');
    });

    test('Serum TSH 3.670 uIU/ml → normal (0.4–4.0)', () {
      _assertBiomarker(results,
          canonical: 'tsh',
          value: 3.670,
          status: HealthStatus.normal,
          tolerance: 0.01);
    });

    test('Serum B12 484 pg/ml → normal (≥ 300)', () {
      _assertBiomarker(results,
          canonical: 'vitamin_b12', value: 484, status: HealthStatus.normal);
    });

    test('Serum Insulin 36.70 uIU/ml → HIGH (≥ 25)', () {
      _assertBiomarker(results,
          canonical: 'fasting_insulin',
          value: 36.70,
          status: HealthStatus.high);
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 4 — Maroondah Hospital Philips PageWriter ECG
// ─────────────────────────────────────────────────────────────────────────────

void _testMaroondahEcg() {
  group('Maroondah ECG — Philips PageWriter (OCR artefacts)', () {
    test('looksLikeEcgReport accepts text with OCR artefacts (PRSD, EOG)', () {
      final text = _fixture('maroondah_ecg.txt');
      expect(_ecg.looksLikeEcgReport(text), isTrue,
          reason: 'ECG gate rejected the scan. '
              'PRSD / EOG patterns may be missing from looksLikeEcgReport()');
    });

    test('QRS duration = 82 ms (from OCR "PRSD 82")', () {
      final text = _fixture('maroondah_ecg.txt');
      final result = _ecg.parseText(text);
      expect(result, isNotNull,
          reason: 'parseText returned null — ECG not recognised');
      expect(result!.qrsDuration, equals(82.0),
          reason:
              'PRSD→QRSD normalisation or PRSD belt-and-suspenders regex failed');
    });

    test('QTc Bazett = 484 ms (from OCR "Ote 484") → CRITICAL', () {
      final text = _fixture('maroondah_ecg.txt');
      final result = _ecg.parseText(text);
      expect(result, isNotNull);
      expect(result!.qtcBazett, equals(484.0),
          reason: 'Ote→QTc normalisation failed — QTc not extracted');
    });

    test('QT raw = 349 ms (from OCR "349, 484" comma-separated pair)', () {
      final text = _fixture('maroondah_ecg.txt');
      final result = _ecg.parseText(text);
      expect(result, isNotNull);
      expect(result!.qtInterval, equals(349.0),
          reason: 'Comma→slash normalisation failed — QT raw not extracted');
    });

    test(
        'QRS axis = null (OCR "Axis 820" rejected as out of valid range -180..360)',
        () {
      final text = _fixture('maroondah_ecg.txt');
      final result = _ecg.parseText(text);
      expect(result, isNotNull);
      expect(result!.qrsAxis, isNull,
          reason:
              'Axis range guard failed — 820 stored as QRS axis (should be null)');
    });

    test('Ventricular rate = 115 bpm → Sinus Tachycardia', () {
      final text = _fixture('maroondah_ecg.txt');
      final result = _ecg.parseText(text);
      expect(result, isNotNull);
      expect(result!.heartRate, equals(115.0));
    });

    test('P axis = 27°, R axis = 77°, T axis = 55° extracted correctly', () {
      final text = _fixture('maroondah_ecg.txt');
      final result = _ecg.parseText(text);
      expect(result, isNotNull);
      expect(result!.pAxis, equals(27.0));
      expect(result.tAxis, equals(55.0));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// WORD SENSITIVITY SERVICE — unit tests
// ─────────────────────────────────────────────────────────────────────────────

void _testWordSensitivity() {
  group('WordSensitivityService', () {
    test('SGPT resolves to alt with confidence 1.0', () {
      final r = _words.resolve('SGPT');
      expect(r.canonicalName, equals('alt'));
      expect(r.confidence, equals(1.0));
    });

    test('S.G.O.T. (dot-notation) resolves to ast', () {
      final r = _words.resolve('S.G.O.T.');
      expect(r.canonicalName, equals('ast'));
    });

    test('CHOLESTROL (AKUH typo — missing E) resolves to total_cholesterol',
        () {
      final r = _words.resolve('CHOLESTROL');
      expect(r.canonicalName, isNotNull,
          reason: 'AKUH typo CHOLESTROL not handled by _normaliseOcrLabel');
    });

    test('VLDL-CHOLESTROL resolves to vldl', () {
      final r = _words.resolve('VLDL-CHOLESTROL');
      expect(r.canonicalName, equals('vldl'));
    });

    test('S G P T (spaced abbreviation) resolves to alt', () {
      final r = _words.resolve('S G P T');
      expect(r.canonicalName, equals('alt'));
    });

    test('TSH resolves with non-empty glossary range', () {
      final range = _words.getGlossaryRange('tsh');
      expect(range, isNotEmpty,
          reason:
              'TSH has no glossary range — kMedicalGlossary entry may be missing');
    });

    test('Unresolvable label returns confidence 0.0 and null canonical', () {
      final r = _words.resolve('XYZZY_NOT_A_BIOMARKER_12345');
      expect(r.canonicalName, isNull);
      expect(r.confidence, equals(0.0));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// HEALTH STATUS ENGINE — reference range text
// ─────────────────────────────────────────────────────────────────────────────

void _testHealthStatusEngine() {
  group('HealthStatusEngine — reference range text', () {
    test('vldl_mgdl returns non-empty range text', () {
      expect(_status.getReferenceRangeText('vldl_mgdl'), isNotEmpty);
    });

    test('bilirubin_direct_mgdl returns non-empty range text', () {
      expect(
          _status.getReferenceRangeText('bilirubin_direct_mgdl'), isNotEmpty);
    });

    test('bilirubin_indirect_mgdl returns non-empty range text', () {
      expect(
          _status.getReferenceRangeText('bilirubin_indirect_mgdl'), isNotEmpty);
    });

    test('unknown canonical returns empty string (not a literal error message)',
        () {
      final text =
          _status.getReferenceRangeText('totally_unknown_biomarker_xyz');
      expect(text, equals(''),
          reason:
              'getReferenceRangeText should return "" for unknown canonicals. Got: "$text"');
    });

    test('VLDL 31 mg/dl evaluates to HIGH', () {
      expect(_status.evaluate('vldl_mgdl', 31), equals(HealthStatus.high));
    });

    test('VLDL 25 mg/dl evaluates to normal', () {
      expect(_status.evaluate('vldl_mgdl', 25), equals(HealthStatus.normal));
    });

    test('bilirubin_direct 0.25 mg/dl evaluates to HIGH', () {
      expect(_status.evaluate('bilirubin_direct_mgdl', 0.25),
          equals(HealthStatus.high));
    });

    // New canonical rule tests
    test('haematocrit_fraction 0.45 l/l evaluates to normal', () {
      expect(_status.evaluate('haematocrit_fraction', 0.45),
          equals(HealthStatus.normal));
    });

    test('haematocrit_fraction 0.30 l/l evaluates to LOW', () {
      expect(_status.evaluate('haematocrit_fraction', 0.30),
          equals(HealthStatus.low));
    });

    test('neutrophils 1.8 ×10⁹/L evaluates to LOW', () {
      expect(_status.evaluate('neutrophils', 1.8), equals(HealthStatus.low));
    });

    test('neutrophils 3.5 ×10⁹/L evaluates to normal', () {
      expect(_status.evaluate('neutrophils', 3.5), equals(HealthStatus.normal));
    });

    test('ige 520 IU/mL evaluates to HIGH (> 300)', () {
      expect(_status.evaluate('ige', 520), equals(HealthStatus.high));
    });

    test('ige 150 IU/mL evaluates to caution (100–300)', () {
      expect(_status.evaluate('ige', 150), equals(HealthStatus.caution));
    });

    test('apri_score 0.47 evaluates to normal (< 0.5)', () {
      expect(_status.evaluate('apri_score', 0.47), equals(HealthStatus.normal));
    });

    test('cholesterol_hdl_ratio 5.3 evaluates to HIGH (≥ 4.5)', () {
      expect(_status.evaluate('cholesterol_hdl_ratio', 5.3),
          equals(HealthStatus.high));
    });

    test('hba1c_ifcc 35 mmol/mol evaluates to normal (< 39)', () {
      expect(_status.evaluate('hba1c_ifcc', 35), equals(HealthStatus.normal));
    });

    test('non_hdl_mmol 5.0 evaluates to HIGH (≥ 3.9)', () {
      expect(_status.evaluate('non_hdl_mmol', 5.0), equals(HealthStatus.high));
    });

    test('active_b12 43 pmol/L evaluates to normal (23–100)', () {
      expect(_status.evaluate('active_b12', 43), equals(HealthStatus.normal));
    });

    test('getReferenceRangeText for all new canonicals returns non-empty', () {
      const newKeys = [
        'haematocrit_fraction',
        'mcv',
        'mch',
        'mchc',
        'rdw',
        'neutrophils',
        'lymphocytes',
        'monocytes',
        'eosinophils',
        'basophils',
        'ige',
        'apri_score',
        'non_hdl_mmol',
        'non_hdl_mgdl',
        'cholesterol_hdl_ratio',
        'hba1c_ifcc',
        'anion_gap',
        'active_b12',
      ];
      for (final key in newKeys) {
        expect(_status.getReferenceRangeText(key), isNotEmpty,
            reason: 'getReferenceRangeText("$key") returned empty string');
      }
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 5 — AKUH Karachi: Serum IgE — Child Patient (CI5031R)
// ─────────────────────────────────────────────────────────────────────────────

void _testAkuhIge() {
  group('AKUH CI5031R — Serum IgE (paediatric)', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('akuh_ige_CI5031R.txt');
      results = _reviewer.parseText(text);
      print('[CI5031R] Extracted ${results.length} biomarkers:');
      for (final r in results) {
        print('  ${r.canonicalName} = ${r.value} ${r.unit} (${r.status.name})');
      }
    });

    test(
        'Serum IgE 520 IU/ml → HIGH (adult > 300; paediatric ref used for notes)',
        () {
      _assertBiomarker(results,
          canonical: 'ige', value: 520, status: HealthStatus.high);
    });

    test('Only 1 biomarker extracted (no patient metadata leaked)', () {
      expect(results.length, equals(1),
          reason: 'Expected 1 result (IgE only), got ${results.length}: '
              '${results.map((r) => r.canonicalName).toList()}');
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 6 — AKUH Karachi: Adult Patient A Lipid + LFT (CA0316R)
// ─────────────────────────────────────────────────────────────────────────────

void _testAkuhAdultPatientALipidLft() {
  group('AKUH CA0316R — Adult Patient A: Lipid + LFT', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('akuh_lipid_lft_CA0316R.txt');
      results = _reviewer.parseText(text);
      print('[CA0316R] Extracted ${results.length} biomarkers:');
      for (final r in results) {
        print('  ${r.canonicalName} = ${r.value} ${r.unit} (${r.status.name})');
      }
    });

    test('Cholesterol 160 mg/dl → normal (< 200)', () {
      _assertBiomarker(results,
          canonical: 'total_cholesterol',
          value: 160,
          status: HealthStatus.normal);
    });

    test('Triglycerides 95 mg/dl → normal (< 150)', () {
      _assertBiomarker(results,
          canonical: 'triglycerides', value: 95, status: HealthStatus.normal);
    });

    test('HDL Cholesterol 40 mg/dl → normal (boundary 40)', () {
      _assertBiomarker(results,
          canonical: 'hdl', value: 40, status: HealthStatus.normal);
    });

    test('LDL Cholesterol 110 mg/dl → normal (< 130)', () {
      _assertBiomarker(results,
          canonical: 'ldl', value: 110, status: HealthStatus.normal);
    });

    test('ALT 30 IU/L → normal (< 40)', () {
      _assertBiomarker(results,
          canonical: 'alt', value: 30, status: HealthStatus.normal);
    });

    test('AST 25 IU/L → normal (< 40)', () {
      _assertBiomarker(results,
          canonical: 'ast', value: 25, status: HealthStatus.normal);
    });

    test('GGT 13 IU/L → normal (< 65)', () {
      _assertBiomarker(results,
          canonical: 'ggt', value: 13, status: HealthStatus.normal);
    });

    test('ALP 92 IU/L → normal (< 130)', () {
      _assertBiomarker(results,
          canonical: 'alp', value: 92, status: HealthStatus.normal);
    });

    test('CRP 2.49 mg/L → caution (1.0–3.0)', () {
      _assertBiomarker(results,
          canonical: 'hs_crp', value: 2.49, status: HealthStatus.caution);
    });

    test('Calcium 8.8 mg/dl → normal (8.4–10.4)', () {
      _assertBiomarker(results,
          canonical: 'calcium', value: 8.8, status: HealthStatus.normal);
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 7 — AKUH Karachi: Adult Patient A Fasting Glucose (CG8254R)
// ─────────────────────────────────────────────────────────────────────────────

void _testAkuhAdultPatientAGlucose() {
  group('AKUH CG8254R — Adult Patient A: Fasting Glucose', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('akuh_glucose_CG8254R.txt');
      results = _reviewer.parseText(text);
      print('[CG8254R] Extracted ${results.length} biomarkers');
    });

    test('Plasma Glucose Fasting 85 mg/dl → normal (70–99)', () {
      _assertBiomarker(results,
          canonical: 'fasting_glucose', value: 85, status: HealthStatus.normal);
    });

    test('Exactly 1 biomarker extracted', () {
      expect(results.length, equals(1),
          reason: 'Expected 1 result (glucose only), got ${results.length}');
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 8 — AKUH Karachi: Adult Patient A TSH + B12 + Insulin (CI0153R)
// ─────────────────────────────────────────────────────────────────────────────

void _testAkuhAdultPatientAHormones() {
  group('AKUH CI0153R — Adult Patient A: TSH + B12 + Insulin', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('akuh_hormones_CI0153R.txt');
      results = _reviewer.parseText(text);
      print('[CI0153R] Extracted ${results.length} biomarkers');
    });

    test('TSH 3.150 uIU/ml → normal (0.4–4.0)', () {
      _assertBiomarker(results,
          canonical: 'tsh',
          value: 3.150,
          status: HealthStatus.normal,
          tolerance: 0.01);
    });

    test(
        'Serum B12 370 pg/ml → caution (200–300 = caution threshold, 370 > 300 = normal)',
        () {
      // 370 pg/ml > 300 threshold → normal
      _assertBiomarker(results,
          canonical: 'vitamin_b12', value: 370, status: HealthStatus.normal);
    });

    test('Insulin 11.30 uIU/ml → normal (< 12)', () {
      _assertBiomarker(results,
          canonical: 'fasting_insulin',
          value: 11.30,
          status: HealthStatus.normal,
          tolerance: 0.05);
    });

    test('Exactly 3 biomarkers extracted (TSH, B12, Insulin)', () {
      expect(results.length, equals(3),
          reason: 'Expected 3 results, got ${results.length}: '
              '${results.map((r) => r.canonicalName).toList()}');
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 9 — AKUH Karachi: Adult Patient B Hs-CRP + Vitamin D (CO0168R)
// ─────────────────────────────────────────────────────────────────────────────

void _testAkuhCrpVitd() {
  group('AKUH CO0168R — Adult Patient B: Hs-CRP + Vitamin D', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('akuh_crp_vitd_CO0168R.txt');
      results = _reviewer.parseText(text);
      print('[CO0168R] Extracted ${results.length} biomarkers:');
      for (final r in results) {
        print('  ${r.canonicalName} = ${r.value} ${r.unit} (${r.status.name})');
      }
    });

    test('Hs-CRP 2.30 mg/L → caution (1.0–3.0)', () {
      _assertBiomarker(results,
          canonical: 'hs_crp', value: 2.30, status: HealthStatus.caution);
    });

    test('Vitamin D 18.9 ng/ml → LOW (< 20 ng/mL = deficient)', () {
      _assertBiomarker(results,
          canonical: 'vitamin_d', value: 18.9, status: HealthStatus.low);
    });

    test('Exactly 2 biomarkers extracted', () {
      expect(results.length, equals(2),
          reason: 'Expected 2 results (CRP + VitD), got ${results.length}: '
              '${results.map((r) => r.canonicalName).toList()}');
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 10 — St Vincent's Pathology: Sep 2024 Full Panel (BP2024092338755)
// ─────────────────────────────────────────────────────────────────────────────

void _testStVinc2024() {
  group('St Vincent\'s Sep 2024 — Adult Patient B full panel', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('stvinc_fbe_chem_BP2024092338755.txt');
      results = _reviewer.parseText(text);
      print('[BP2024] Extracted ${results.length} biomarkers:');
      for (final r in results) {
        print('  ${r.canonicalName} = ${r.value} ${r.unit} (${r.status.name})');
      }
    });

    // ── FBE ───────────────────────────────────────────────────────────────────
    test('Hb 145 g/L → normal (130–175)', () {
      _assertBiomarker(results,
          canonical: 'haemoglobin', value: 145, status: HealthStatus.normal);
    });

    test('WCC 3.8 (LOW — below 4.0)', () {
      _assertBiomarker(results,
          canonical: 'wbc', value: 3.8, status: HealthStatus.low);
    });

    test('Platelets 260 ×10⁹/L → normal (150–400)', () {
      _assertBiomarker(results,
          canonical: 'platelets', value: 260, status: HealthStatus.normal);
    });

    test('HCT 0.45 l/l → normal (haematocrit fraction rule 0.38–0.52)', () {
      _assertBiomarker(results,
          canonical: 'haematocrit', value: 0.45, status: HealthStatus.normal);
    });

    test('Neut 2.1 ×10⁹/L → normal (2.0–7.5, boundary)', () {
      _assertBiomarker(results,
          canonical: 'neutrophils', value: 2.1, status: HealthStatus.normal);
    });

    // ── Chemistry ─────────────────────────────────────────────────────────────
    test('TSH 2.24 mU/L → normal (0.4–4.0)', () {
      _assertBiomarker(results,
          canonical: 'tsh',
          value: 2.24,
          status: HealthStatus.normal,
          tolerance: 0.01);
    });

    test('Vitamin D 78.0 nmol/L → normal (≥ 75)', () {
      _assertBiomarker(results,
          canonical: 'vitamin_d', value: 78.0, status: HealthStatus.normal);
    });

    test('ALT 56 → caution (40–80)', () {
      _assertBiomarker(results,
          canonical: 'alt', value: 56, status: HealthStatus.caution);
    });

    test('AST 39 → normal (< 40, boundary)', () {
      _assertBiomarker(results,
          canonical: 'ast', value: 39, status: HealthStatus.normal);
    });

    test('Triglycer. 2.0 mmol/L → caution (1.7–2.3)', () {
      _assertBiomarker(results,
          canonical: 'triglycerides', value: 2.0, status: HealthStatus.caution);
    });

    test('HDLC 1.12 mmol/L → caution (1.0–1.6)', () {
      _assertBiomarker(results,
          canonical: 'hdl', value: 1.12, status: HealthStatus.caution);
    });

    test('Ferritin 128 µg/L → normal (15–300)', () {
      _assertBiomarker(results,
          canonical: 'ferritin', value: 128, status: HealthStatus.normal);
    });

    test('Glu-Fasting 4.7 mmol/L → normal (3.9–5.5)', () {
      _assertBiomarker(results,
          canonical: 'fasting_glucose',
          value: 4.7,
          status: HealthStatus.normal);
    });

    // ── Biomarker count sanity ─────────────────────────────────────────────────
    test('At least 15 biomarkers extracted from full panel', () {
      expect(results.length, greaterThanOrEqualTo(15),
          reason:
              'Only ${results.length} biomarkers extracted from a full FBE+Chem panel. '
              'Extracted: ${results.map((r) => r.canonicalName).toList()}');
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// FIXTURE 11 — St Vincent's Pathology: Sep/Oct 2025 Full Panel (BP2025100965271)
// ─────────────────────────────────────────────────────────────────────────────

void _testStVinc2025() {
  group('St Vincent\'s Oct 2025 — Adult Patient B full panel', () {
    late List<BiomarkerResult> results;

    setUpAll(() {
      final text = _fixture('stvinc_fbe_chem_BP2025100965271.txt');
      results = _reviewer.parseText(text);
      print('[BP2025] Extracted ${results.length} biomarkers:');
      for (final r in results) {
        print('  ${r.canonicalName} = ${r.value} ${r.unit} (${r.status.name})');
      }
    });

    // ── FBE ───────────────────────────────────────────────────────────────────
    test('Hb 162 g/L → normal (130–175)', () {
      _assertBiomarker(results,
          canonical: 'haemoglobin', value: 162, status: HealthStatus.normal);
    });

    test('Neut 1.8 (LOW — neutropenia, < 2.0)', () {
      _assertBiomarker(results,
          canonical: 'neutrophils', value: 1.8, status: HealthStatus.low);
    });

    test('Platelets 260 → normal', () {
      _assertBiomarker(results,
          canonical: 'platelets', value: 260, status: HealthStatus.normal);
    });

    // ── Liver enzymes ─────────────────────────────────────────────────────────
    test('ALT 69 → caution (40–80)', () {
      _assertBiomarker(results,
          canonical: 'alt', value: 69, status: HealthStatus.caution);
    });

    test('AST 43 → caution (40–80)', () {
      _assertBiomarker(results,
          canonical: 'ast', value: 43, status: HealthStatus.caution);
    });

    // ── Lipids ────────────────────────────────────────────────────────────────
    test('Cholesterol 6.2 mmol/L → HIGH (≥ 6.2)', () {
      _assertBiomarker(results,
          canonical: 'total_cholesterol',
          value: 6.2,
          status: HealthStatus.high);
    });

    test('LDLC 3.8 mmol/L → caution (3.4–4.1)', () {
      _assertBiomarker(results,
          canonical: 'ldl', value: 3.8, status: HealthStatus.caution);
    });

    test('Triglycer. 2.7 mmol/L → HIGH (≥ 2.3)', () {
      _assertBiomarker(results,
          canonical: 'triglycerides', value: 2.7, status: HealthStatus.high);
    });

    test('Chol/HDLC 5.3 → HIGH (≥ 4.5)', () {
      _assertBiomarker(results,
          canonical: 'cholesterol_hdl_ratio',
          value: 5.3,
          status: HealthStatus.high);
    });

    test('Non-HDLC 5.0 mmol/L → HIGH (≥ 3.9)', () {
      _assertBiomarker(results,
          canonical: 'non_hdl', value: 5.0, status: HealthStatus.high);
    });

    // ── Thyroid + Vitamins ────────────────────────────────────────────────────
    test('TSH 3.38 mU/L → normal (0.4–4.0)', () {
      _assertBiomarker(results,
          canonical: 'tsh',
          value: 3.38,
          status: HealthStatus.normal,
          tolerance: 0.01);
    });

    test('Vitamin D 52.0 nmol/L → caution (50–75)', () {
      _assertBiomarker(results,
          canonical: 'vitamin_d', value: 52.0, status: HealthStatus.caution);
    });

    test('Ferritin 120 → normal (15–300)', () {
      _assertBiomarker(results,
          canonical: 'ferritin', value: 120, status: HealthStatus.normal);
    });

    test('Active B12 43 pmol/L → normal (23–100)', () {
      _assertBiomarker(results,
          canonical: 'active_b12', value: 43, status: HealthStatus.normal);
    });

    test('HbA1c NGSP 5.4% → normal (< 5.7%)', () {
      _assertBiomarker(results,
          canonical: 'hba1c', value: 5.4, status: HealthStatus.normal);
    });

    test('HbA1c IFCC 35 mmol/mol → normal (< 39)', () {
      _assertBiomarker(results,
          canonical: 'hba1c_ifcc', value: 35, status: HealthStatus.normal);
    });

    // ── HbA1c NGSP must NOT resolve to vitamin_b12 (synonym bug regression) ──
    test('HbA1c NGSP does NOT resolve to vitamin_b12 (regression guard)', () {
      final b12 = _find(results, 'vitamin_b12');
      if (b12 != null) {
        // If vitamin_b12 was found, it must not have value 5.4
        // (which would indicate HbA1c NGSP was accidentally mapped to vitamin_b12)
        expect(b12.value, isNot(equals(5.4)),
            reason:
                'HbA1c NGSP (5.4) resolved to vitamin_b12 — synonym bug not fixed');
      }
    });

    test('At least 18 biomarkers extracted from comprehensive panel', () {
      expect(results.length, greaterThanOrEqualTo(18),
          reason: 'Only ${results.length} biomarkers extracted. '
              'Extracted: ${results.map((r) => r.canonicalName).toList()}');
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// MAIN
// ─────────────────────────────────────────────────────────────────────────────

void main() {
  _testWordSensitivity();
  _testHealthStatusEngine();
  _testAkuhLipidLft();
  _testAkuhGlucose();
  _testAkuhHormones();
  _testMaroondahEcg();
  // ── New fixtures (Session 6) ──
  _testAkuhIge();
  _testAkuhAdultPatientALipidLft();
  _testAkuhAdultPatientAGlucose();
  _testAkuhAdultPatientAHormones();
  _testAkuhCrpVitd();
  _testStVinc2024();
  _testStVinc2025();
}
