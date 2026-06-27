# Deploy My Health Numbers to Android Phone
## Android Deployment Notes

Open the **`Myhealthnumbers/`** folder, connect your Android phone via USB, and
run the commands below from a terminal.

---

## PRE-FLIGHT — Read this first

**What's already done:**
- `pubspec.yaml` — all dependencies declared (fl_chart, http, sqflite_sqlcipher, etc.)
- `android/app/build.gradle.kts` — minSdk 23, R8 minification, packaging rules, optional release signing
- `android/key.properties.example` — template for local release signing
- All Dart source files present under `lib/`

**What you need to do — in order:**
1. Add local release signing files only if you need a release APK (Step 2) — for debug run you can skip to Step 3
2. Run `flutter pub get` (Step 3)
3. Generate code with `build_runner` (Step 4)
4. Fix any compile errors (Step 5)
5. Run on phone (Step 6)

---

## STEP 1 — Enable USB debugging on your phone

On your Android phone:
1. Go to **Settings → About Phone**
2. Tap **Build Number** 7 times until you see "Developer mode enabled"
3. Go back to **Settings → Developer Options**
4. Turn on **USB Debugging**
5. Connect phone to Mac via USB cable
6. Tap **Allow** on the "Allow USB debugging?" dialog on the phone

Verify the phone is detected:
```bash
flutter devices
```
You should see your phone listed. Copy its device ID (e.g. `R58M12345` or `emulator-5554`).

---

## STEP 2 — Set keystore passwords (for release build only)

> **For a quick debug run, skip this step entirely** — go straight to Step 3.
> Debug builds use Flutter's auto-generated debug keystore, no setup needed.

The shared source folder intentionally does not include `android/key.properties`
or a production keystore. To build a release APK, copy
`android/key.properties.example` to `android/key.properties` and replace the
placeholder values:

```properties
storePassword=CHOOSE_A_STRONG_PASSWORD
keyPassword=CHOOSE_A_STRONG_PASSWORD
keyAlias=myhealthnumbers
storeFile=../keystore/myhealthnumbers.jks
```

Then initialize the keystore with the passwords you chose:
```bash
keytool -genkeypair \
  -v \
  -keystore android/keystore/myhealthnumbers.jks \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias myhealthnumbers \
  -storepass YOUR_STORE_PASSWORD \
  -keypass YOUR_KEY_PASSWORD \
  -dname "CN=PaysysLabs, OU=MyHealthNumbers, O=PaysysLabs, L=Melbourne, S=VIC, C=AU"
```

> **NEVER share or commit `android/key.properties` or `android/keystore/*.jks`.**
> They are already in `.gitignore`.

---

## STEP 3 — Install all Flutter packages

Run from the `Myhealthnumbers/` directory:

```bash
flutter pub get
```

Expected output ends with: `Got dependencies!`

If you see a version conflict, run:
```bash
flutter pub upgrade --major-versions
flutter pub get
```

---

## STEP 4 — Generate code (freezed + injectable + json_serializable)

```bash
dart run build_runner build --delete-conflicting-outputs
```

If it fails with conflicts:
```bash
dart run build_runner clean
dart run build_runner build --delete-conflicting-outputs
```

Expected: `[INFO] Succeeded after Xs with N outputs`

---

## STEP 5 — Fix any compile errors

Run a static analysis first:
```bash
flutter analyze
```

### Common errors and exact fixes:

**Error: `health_status.dart` import not found in `openmed_api_service.dart`**
```
Check: lib/core/services/openmed_api_service.dart line 4
The import path is: import '../models/health_status.dart';
Verify the file exists at lib/core/models/health_status.dart
If not, search for health_status.dart across lib/ and update the import path.
```

**Error: `BiomarkerResult` constructor — missing named parameter**
```
Check: lib/core/services/openmed_api_service.dart _parseBiomarker method
If BiomarkerResult doesn't have an `interpretation` or `panel` field,
remove those lines from the BiomarkerResult(...) constructor call.
```

**Error: `ecg_cardio_widgets.dart` — undefined class**
```
The file exists at lib/features/ecg/ecg_cardio_widgets.dart
Check ecg_screen.dart has: import 'ecg_cardio_widgets.dart';
If ecg_screen.dart references EcgSummaryStrip/EcgIntervalGauge/EcgAxisCompass
but these aren't in ecg_cardio_widgets.dart, add stub classes:
  class EcgSummaryStrip extends StatelessWidget { ... }
  class EcgIntervalGauge extends StatelessWidget { ... }
  class EcgAxisCompass extends StatelessWidget { ... }
```

**Error: `fl_chart` API mismatch in `trends_screen.dart`**
```
fl_chart v0.69.x API uses:
  LineChartData, LineChartBarData, FlSpot, BetweenBarsData
If any symbol is missing, check the fl_chart changelog:
  https://pub.dev/packages/fl_chart/changelog
and update the call sites in lib/features/trends/trends_screen.dart
```

**Error: Kotlin / AGP version mismatch**
```
android/settings.gradle.kts — check the Kotlin plugin version matches
android/build.gradle.kts   — AGP version
The expected combo is: AGP 9.0.1 + Kotlin 2.0.21 + Gradle 9.1.0
If Flutter's bundled versions differ, let Flutter manage them:
  remove explicit version pins and use flutter.kotlinVersion / flutter.agpVersion
```

**Error: `multiDexEnabled` — duplicate in defaultConfig**
```
android/app/build.gradle.kts defaultConfig already has multiDexEnabled = true
and the dependencies block has: implementation("androidx.multidex:multidex:2.0.1")
These two must coexist. Do not remove either.
```

---

## STEP 6 — Run debug build on connected phone

```bash
# Confirm phone is visible
flutter devices

# Run on the connected phone (debug mode — fastest iteration)
flutter run --debug
```

If you have multiple devices:
```bash
flutter run -d DEVICE_ID --debug
```

**What to expect:**
- First build takes 3–5 minutes (Gradle downloads, Dart compilation)
- Subsequent hot-reload: ~1 second
- App installs and opens automatically on the phone
- Press `r` in the terminal for hot reload, `R` for hot restart, `q` to quit

---

## STEP 7 — Build release APK for side-loading (no Play Store)

```bash
# Build split APKs — one per CPU architecture
flutter build apk --release --split-per-abi

# Output:
# build/app/outputs/flutter-apk/app-arm64-v8a-release.apk   (~30 MB) — 2016+ devices
# build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk (~25 MB) — older 32-bit

# Install directly via ADB (phone must have USB debugging on)
adb install build/app/outputs/flutter-apk/app-arm64-v8a-release.apk

# For 6-year-old 32-bit phones:
adb install build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk
```

---

## STEP 8 — Verify the app on device

Walk through these screens and confirm they load without crash:

| Screen | How to reach | What to check |
|--------|-------------|---------------|
| Dashboard | App opens | Biomarker tiles load |
| Scan Report | Tap camera FAB | Camera permission dialog appears |
| ECG | Bottom nav | Three-mode toggle (Visual/Report/Findings) works |
| Trends | Bottom nav | Chart renders, no Syncfusion error |
| Settings → OpenMed AI | Settings | Consent screen loads, API key field visible |
| Glossary | Menu | Terms load without crash |

---

## STEP 9 — Share APK to phone wirelessly (alternative to USB)

```bash
# Build first (Step 7), then find your Mac's local IP
ipconfig getifaddr en0

# On the phone: open Chrome → navigate to http://YOUR_MAC_IP:8080
# From terminal:
cd build/app/outputs/flutter-apk/
python3 -m http.server 8080

# Tap the APK link on phone → tap Install
# (Phone must have "Install unknown apps" enabled for Chrome)
```

---

## QUICK TROUBLESHOOTING

| Symptom | Fix |
|---------|-----|
| `flutter: command not found` | Add Flutter to PATH: `export PATH="$PATH:$HOME/flutter/bin"` |
| `No devices found` | Check USB cable, re-enable USB debugging, try different USB port |
| `Gradle build failed — license not accepted` | Run: `flutter doctor --android-licenses` and accept all |
| `minSdkVersion X < Y` error | `android/app/build.gradle.kts` — change `minSdk = flutter.minSdkVersion` to `minSdk = 23` |
| `Duplicate class` error | Run: `flutter clean && flutter pub get && flutter build apk` |
| `key.properties not found` crash | Only happens for release; use debug build (`flutter run --debug`) |
| App crashes on launch | Run `flutter run --debug` and watch the terminal for the Dart exception |
| Hot reload not working | Press `R` (capital) for full hot restart |

---

## FILE REFERENCE

| File | Purpose |
|------|---------|
| `pubspec.yaml` | All dependencies |
| `android/app/build.gradle.kts` | Android build config (minSdk 23, R8, ABI splits) |
| `android/key.properties` | Signing passwords (**git-ignored — fill in real values**) |
| `android/keystore/myhealthnumbers.jks` | Keystore file (**git-ignored**) |
| `android/app/proguard-rules.pro` | R8/ProGuard keep rules |
| `lib/main.dart` | App entry point |
| `lib/presentation/router.dart` | All routes incl. `/api-consent` |
| `lib/features/ecg/ecg_cardio_widgets.dart` | Cardiologist gauges, compass, ST grid |
| `lib/core/services/openmed_api_service.dart` | OpenMed PK opt-in API client |
| `lib/features/settings/api_consent_screen.dart` | API consent UI |
| `lib/features/trends/trends_screen.dart` | fl_chart trend graphs |

---

*My Health Numbers — PaysysLabs — June 2026*
