# Android Testing Checklist

## Playwright Readiness Coverage

- [x] App launch has Android entry point
- [x] Home route is wired
- [x] Dashboard route is wired
- [x] Dashboard loading state exists
- [x] Dashboard empty/recent readings state exists
- [x] Dashboard chart uses Syncfusion
- [x] Add Report route is wired
- [x] Camera flow is represented
- [x] Upload flow is represented
- [x] Manual entry flow is represented
- [x] OCR review route is wired
- [x] OCR review parses biomarkers
- [x] Editing extracted values is called out
- [x] Needs Review flags are supported
- [x] Saving confirmed readings is implemented
- [x] Readings persist to encrypted SQLite
- [x] HOMA-IR calculation is deterministic Dart
- [x] TG/HDL calculation is deterministic Dart
- [x] BMI calculation is deterministic Dart
- [x] Trends route is wired
- [x] Trends empty state exists
- [x] Reminders route is wired
- [x] Reminders empty state exists
- [x] Backup route is wired
- [x] Backup export flow exists
- [x] Backup import flow exists
- [x] Privacy/settings route is wired
- [x] Local-only privacy behavior is documented
- [x] Google ML Kit remains default on-device OCR
- [x] MinerU is not an Android runtime
- [x] InternVL is not an Android runtime
- [x] OCR error fallback is handled
- [x] Settings persistence is implemented
- [x] Biometric unlock is integrated
- [x] Android manifest exists for deployment
- [x] Debug APK build configuration exists

## Flutter Deployment Gate

- [x] Flutter SDK installed at `/Users/rahimjindani/development/flutter`
- [x] Flutter SDK added to `~/.zshrc` PATH
- [x] `flutter clean`
- [x] `flutter pub get`
- [x] `flutter analyze`
- [x] `flutter test`
- [x] `flutter build apk --debug`
- [ ] Phone installation with `adb install -r build/app/outputs/flutter-apk/app-debug.apk` — blocked until `adb devices` shows an authorized phone

## Comments

- Playwright is used here for source/readiness coverage because this is a native Flutter Android app, not a browser DOM app.
- Android APK confidence comes from Flutter analyze, Flutter tests, and `flutter build apk --debug`.
- OCR upload currently uses `image_picker` gallery selection for Android build compatibility.
