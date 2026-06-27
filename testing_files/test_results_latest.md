# Latest Test Results

## Date

2026-06-26 AEST

## Commands Run

- `flutter analyze`
- `flutter clean`
- `flutter pub get`
- `flutter test`
- `flutter build apk --debug`
- `adb devices`
- `adb install -r build/app/outputs/flutter-apk/app-debug.apk`
- `adb shell am start -n com.example.myhealthnumbers/.MainActivity`
- Latest build-only rerun:
  - `flutter clean`
  - `flutter pub get`
  - `flutter build apk --debug`

## Results

- `flutter analyze`: completed with 65 info-level issues, mostly deprecations/const hints; no analyzer errors blocking build/install.
- `flutter clean`: passed.
- `flutter pub get`: passed.
- `flutter test`: passed, 24 tests passed.
- `flutter build apk --debug`: passed after Android dependency fixes.
- APK built at: `build/app/outputs/flutter-apk/app-debug.apk`
- `adb devices`: connected device `cd3944ec device`.
- `adb install -r build/app/outputs/flutter-apk/app-debug.apk`: passed, `Success`.
- `adb shell am start -n com.example.myhealthnumbers/.MainActivity`: launch intent accepted.
- Latest build-only rerun: passed.

## Fixes Made During Verification

- Updated the widget smoke test to advance through the splash delay/animation without leaving pending timers.
- Set Android app `compileSdk` to 36 for current AndroidX/plugin metadata requirements.
- Vendored `file_picker 8.3.7` into `third_party/file_picker` and patched its Android `compileSdk` to 36, preserving the app's existing `FilePicker.platform` API while satisfying Android metadata checks.
- Restored the project to `android.builtInKotlin=false` because `flutter_local_notifications`, `pdfx`, and `share_plus` still use the older Kotlin Gradle plugin path under this build setup.
- Removed a stale checked-in `GeneratedPluginRegistrant.java`; Flutter regenerated the current registrant during build.
- Added ECG value status helpers in `lib/features/ecg/ecg_measurement.dart`.
- Fixed nullable ECG parser handling in `lib/features/ecg/ecg_screen.dart`.
- Replaced the missing `finding.action` reference with the existing `finding.clinicalAction` field.

## Install Command

```bash
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

Then launch with:

```bash
adb shell am start -n com.example.myhealthnumbers/.MainActivity
```

## Comments

- Phone installation completed successfully on device `cd3944ec`.
- The APK is ready for mobile phone testing at `build/app/outputs/flutter-apk/app-debug.apk`.
- Kotlin Gradle Plugin messages remain future-compatibility warnings from the current Flutter/Android plugin mix; they did not block this debug APK build.
