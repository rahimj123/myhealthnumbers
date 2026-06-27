# Install MyHealthNumbers on Android

## Prerequisites

- Install Flutter SDK and add `flutter` to PATH.
- Install Android SDK and configure `ANDROID_HOME` or `ANDROID_SDK_ROOT`.
- Connect an Android device or start an emulator.

## Run the app

```bash
flutter pub get
flutter run
```

## Build a release APK

```bash
flutter build apk --release
```

## Notes

- The app uses `sqflite_sqlcipher` for encrypted local storage.
- Ensure the emulator or device has Google Play services if needed for ML Kit.

## Version Requirements
| Tool | Minimum |
|---|---|
| Flutter | 3.22.0 |
| Dart | 3.4.0 |
| Android SDK | API 26 (Android 8.0) |
| JDK | 17 |

## Build commands
flutter clean && flutter pub get && flutter analyze && flutter test
flutter build apk --debug
flutter build apk --release --split-per-abi   # preferred for distribution

## Bundle ML Kit on-device (removes first-run download)
In android/app/src/main/AndroidManifest.xml inside <application>:
  <meta-data
      android:name="com.google.mlkit.vision.DEPENDENCIES"
      android:value="ocr" />

## Signing skeleton
Create android/key.properties with storePassword, keyPassword, keyAlias,
storeFile. Never commit key.properties or the .jks file.
