# Lab Report QA Testing Guide
## My Health Numbers — PaysysLabs

This guide explains how to add a new lab report type for quality testing, run the parser against it, and save the results as longitudinal data points.

---

## Overview of the QA pipeline

```
Real PDF / photo
      ↓
  [On-device] Google ML Kit OCR → raw text
      ↓
  _normalizeOcrText()  +  WordSensitivityService  ← correct OCR artefacts
      ↓
  BiomarkerReviewService.parseText()
      ↓
  List of { canonicalName, value, unit, status, referenceRange }
      ↓
  ReadingsRepository.createFromParsed()  ← saved to SQLCipher DB with report_id
      ↓
  Trends screen  ← biomarker plotted over time
```

---

## Step 1 — Submit a new lab report in the app

1. Open My Health Numbers on your Android device
2. Go to **Upload Report** (camera icon on home screen)
3. Choose **PDF** or **Camera** — select your report
4. The app runs OCR and shows the extracted biomarkers for review
5. Confirm the values — they are saved to the local encrypted database

The app now automatically stores `report_id` and `lab_name` alongside each reading, so every data point is traceable back to the source document.

---

## Step 2 — Enable OCR Debug Mode (for QA)

To capture the raw OCR text for a new fixture:

1. Go to **Settings → Developer Options**
2. Toggle **Show OCR debug text**
3. Upload the report again
4. A "Copy raw OCR" button appears below the extracted results
5. Tap it — the raw OCR text is copied to clipboard

---

## Step 3 — Create a fixture file

1. Open `test/fixtures/lab_reports/` in VS Code
2. Copy `TEMPLATE_new_report.txt` and rename it:
   ```
   {lab}_{panel}_{report_id}.txt
   ```
   Examples:
   - `questdiagnostics_cbc_QD20240601.txt`
   - `pathologyaustralia_lipids_PA2024.txt`
   - `akuh_thyroid_CX8800R.txt`

3. Paste the raw OCR text (exactly as copied from the app — do NOT fix typos)

---

## Step 4 — Add golden assertions in the integration test

Open `test/biomarker_parser_integration_test.dart` and add a new group:

```dart
void _testMyNewReport() {
  group('Quest Diagnostics — CBC (QD20240601)', () {
    late List<Map<String, dynamic>> results;

    setUpAll(() {
      final text = _fixture('questdiagnostics_cbc_QD20240601.txt');
      results = _reviewer.parseText(text);
    });

    test('WBC 6.5 K/uL → normal', () {
      _assertBiomarker(results,
          canonical: 'wbc', value: 6.5, status: HealthStatus.normal);
    });

    test('Hemoglobin 14.2 g/dL → normal', () {
      _assertBiomarker(results,
          canonical: 'hemoglobin', value: 14.2, status: HealthStatus.normal);
    });

    // ... add one test per biomarker
  });
}
```

Then add `_testMyNewReport();` to `main()` at the bottom of the file.

---

## Step 5 — Run the tests

```bash
# From the project root in VS Code terminal:
flutter test test/biomarker_parser_integration_test.dart --reporter expanded

# Run all tests:
flutter test --reporter expanded
```

A passing test looks like:
```
✓ AKUH CA0346R — Lipid Profile + LFT SGPT (ALT) 156 IU/L → HIGH
✓ AKUH CA0346R — Lipid Profile + LFT VLDL-CHOLESTROL 31 mg/dl → HIGH
```

A failing test shows:
```
✗ AKUH CA0346R — "alt" status: expected high, got normal
```

---

## Step 6 — Longitudinal tracking (3-month progress)

Once readings are saved from multiple reports over time, they automatically appear in the **Trends** screen:

1. Tap the **Trends** tab (chart icon)
2. Select a biomarker (e.g. LDL, HbA1c, ALT)
3. The chart shows all readings with their dates plotted on the x-axis
4. Reference range band shown in green
5. Data points are colour-coded: green = normal, amber = caution, red = high/low

**For 3-month progress review:**
- Upload a new report each month (or after each blood test)
- The Trends screen will show a 3-month window by default
- Tap any data point to see which lab report it came from (lab_name + report date)

---

## Supported lab report formats

| Lab | Country | Panels tested |
|-----|---------|---------------|
| AKUH Karachi | Pakistan | Lipid, LFT, Glucose, Thyroid, Vitamin B12, Insulin |
| Maroondah Hospital | Australia | Philips PageWriter ECG |
| Quest Diagnostics | USA | (template ready — add fixture) |
| LabCorp | USA | (template ready — add fixture) |
| Pathology Australia | Australia | (template ready — add fixture) |
| Mayo Clinic Laboratories | USA | (template ready — add fixture) |

To add a new lab format:
1. Collect a real sample report (anonymise patient details)
2. Follow Steps 1-5 above
3. Update the table above
4. Submit a PR with the fixture + test assertions

---

## Common parser issues and fixes

| Symptom | Likely cause | Fix |
|---------|-------------|-----|
| Biomarker not extracted | OCR label not in synonym engine | Add alias to `BiomarkerSynonymEngine` |
| Wrong value (e.g. 34930051) | Phone number leaked | Add pattern to `_isNoiseLine` in `BiomarkerReviewService` |
| "Reference range not available" shown | Status engine default changed to `""` | Check `getReferenceRangeText` returns `""` not error string |
| OCR artefact not corrected | Label not in `_normaliseOcrLabel` | Add to `_splitFixes` map or `_normalizeOcrText` in ECG parser |
| ECG not recognised | `looksLikeEcgReport` too strict | Add artefact pattern to ECG gate |
| Value outside expected range | Unit mismatch (mg/dl vs mmol/L) | Add unit conversion in `UnitConversionService` |

---

## Key files

| File | Purpose |
|------|---------|
| `test/fixtures/lab_reports/` | Golden OCR text fixtures |
| `test/biomarker_parser_integration_test.dart` | Golden-value integration tests |
| `lib/features/biomarkers/biomarker_review_service.dart` | Lab report text parser |
| `lib/features/ecg/ecg_parser_service.dart` | ECG text parser |
| `lib/core/services/word_sensitivity_service.dart` | OCR label correction + fuzzy matching |
| `lib/core/services/biomarker_synonym_engine.dart` | Canonical name resolution |
| `lib/core/services/health_status_engine.dart` | Reference range rules |
| `lib/data/repositories/readings_repository.dart` | Saves readings to DB (with report_id) |
| `lib/features/trends/trends_screen.dart` | Longitudinal chart view |

---

*My Health Numbers — PaysysLabs — Session 5 — June 2026*
