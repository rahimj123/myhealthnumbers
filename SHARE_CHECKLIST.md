# Share Checklist

Last checked: 2026-06-26

## Verification

- `flutter analyze` passes with no issues.
- `flutter test` passes: 131 tests.
- `flutter test test/biomarker_parser_integration_test.dart` passes: 107 report parsing tests.
- `flutter build apk --debug` succeeds.

## Before Sharing

- Do not include generated folders such as `.dart_tool/`, `build/`, `node_modules/`,
  `playwright-report/`, or `test-results/`.
- Do not include machine-local files such as `android/local.properties`.
- Do not include production signing files such as `android/key.properties`,
  `*.jks`, or `*.keystore`.
- Test fixtures are anonymized OCR text only. Do not add raw patient PDFs or real
  patient identifiers.

## Release Signing

For a production release, copy `android/key.properties.example` to
`android/key.properties`, place the production keystore at
`android/keystore/myhealthnumbers.jks`, and fill in the real passwords locally.
Never share those signing files.

After receiving the folder, run:

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```
