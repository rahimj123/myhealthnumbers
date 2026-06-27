# Lab Report Test Fixtures

This folder contains **golden OCR text fixtures** — anonymized text shaped like
Google ML Kit Text Recognition v2 output from scanned lab reports.

They are used by `test/biomarker_parser_integration_test.dart` to validate that the parser extracts the correct biomarker values without needing to run OCR (which requires a real device).

## File naming convention

```
{lab}_{panel}_{report_id}.txt
```

Examples:
- `akuh_lipid_lft_CA0346R.txt`   — AKUH Karachi lipid + liver function
- `akuh_glucose_CG8272R.txt`     — AKUH Karachi fasting glucose
- `akuh_hormones_CI0163R.txt`    — AKUH Karachi TSH + B12 + insulin
- `maroondah_ecg.txt`            — Maroondah Hospital Philips PageWriter ECG
- `questdiagnostics_cbc.txt`     — (template) US Quest Diagnostics CBC
- `pathologyaustralia_lipids.txt`— (template) Australian pathology lipid panel

## How to add a new report type

See `testing_files/LAB_REPORT_TESTING_GUIDE.md` for the full step-by-step workflow.

**Short version:**
1. Scan or upload the PDF into the app on a real device
2. Enable **OCR Debug Mode** in Settings → Developer Options
3. Copy the raw OCR text from the debug output
4. Remove patient identifiers, then paste it into a new `.txt` file here
   (preserve OCR artefacts in biomarker/result rows — do NOT fix typos)
5. Add golden assertions in `test/biomarker_parser_integration_test.dart`
6. Run `flutter test test/biomarker_parser_integration_test.dart`

## Important rules

- **Preserve OCR artefacts** — do NOT correct "PRSD" to "QRSD", "Ote" to "QTc", etc.
  The parser's normalisation layer is what we are testing.
- Each fixture file should contain **only the OCR text** — no JSON, no formatting.
- Do not commit raw PDFs or real patient identifiers.
- Use the file encoding that ML Kit produces: UTF-8.

## Current fixture coverage

| File | Lab | Panel | Report date | Biomarkers |
|------|-----|-------|-------------|------------|
| akuh_lipid_lft_CA0346R.txt | AKUH Karachi | Lipid + LFT | 30 Dec 2023 | 14 |
| akuh_glucose_CG8272R.txt | AKUH Karachi | Fasting glucose | 30 Dec 2023 | 1 |
| akuh_hormones_CI0163R.txt | AKUH Karachi | TSH + B12 + Insulin | 30 Dec 2023 | 3 |
| maroondah_ecg.txt | Maroondah Hospital | Philips PageWriter ECG | 2024 | ECG measurements |
