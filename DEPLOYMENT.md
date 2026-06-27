# My Health Numbers — Deployment Guide

---

## Prerequisites

Install these tools on your development machine before running anything:

| Tool | Version | Download |
|---|---|---|
| Flutter SDK | 3.22.0+ stable | https://flutter.dev/docs/get-started/install |
| Android Studio | 2023.1+ | https://developer.android.com/studio |
| JDK | 17 | bundled with Android Studio |
| Git | any | https://git-scm.com |
| ADB | bundled with Android Studio | — |

Ensure `flutter`, `adb`, and `git` are all on your `PATH`.  
Run `flutter doctor -v` and resolve any issues before proceeding.

---

## Step 0 — Add the App Logo

Before the first build, save the **My Health Numbers logo** PNG file:

```
assets/images/logo.png
```

This image is used by the animated splash screen. The file must be exactly at that path. Create the folder if it doesn't exist:

```bash
mkdir -p assets/images
# Then copy your logo PNG into assets/images/logo.png
```

---

## Step 1 — First-time Setup

```bash
cd /path/to/Myhealthnumbers
flutter pub get
flutter analyze
flutter test
```

All tests should pass and analyze should return no issues before proceeding.

---

## Step 2 — Connect Your Android Device

1. On your Android phone, go to **Settings → About Phone** → tap **Build Number** 7 times to enable Developer Options.
2. Go to **Settings → Developer Options** → enable **USB Debugging**.
3. Connect the phone to your computer with a USB cable.
4. Run:

```bash
adb devices
```

You should see your device listed as `device` (not `unauthorized`). If it shows `unauthorized`, check your phone for a USB debugging authorization prompt and tap **Allow**.

---

## Step 3 — Build and Install Debug APK

```bash
chmod +x deploy.sh
./deploy.sh
```

This will:
- Run `flutter pub get`
- Run `flutter analyze`
- Run `flutter test`
- Build a debug APK
- Install it on the connected device
- Launch the app automatically

The splash screen with the My Health Numbers logo and fade-out animation will run on first launch.

---

## Step 4 — Build Release APK

```bash
./deploy.sh release
```

This builds three APKs split by CPU architecture:
- `app-arm64-v8a-release.apk` — modern Android phones (recommended)
- `app-armeabi-v7a-release.apk` — older 32-bit devices
- `app-x86_64-release.apk` — emulators

The script installs the `arm64-v8a` release APK on the connected device.

For Play Store submission, use `flutter build appbundle --release` instead to produce an `.aab` file.

---

## Step 5 — Push to GitHub

### First push (new repository)

1. Create a new repository on [github.com](https://github.com/new) — name it `my-health-numbers` or similar. Do not initialize with README.

2. From the project root:

```bash
git init
git add .
git commit -m "feat: initial My Health Numbers Android app with ML Kit OCR and animated splash"
git branch -M main
git remote add origin https://github.com/YOUR_USERNAME/my-health-numbers.git
git push -u origin main
```

### Subsequent pushes

```bash
git add .
git commit -m "your message"
git push
```

---

## Step 6 — GitHub Actions CI (automatic builds)

The file `.github/workflows/build_android.yml` is already in the repo.

After pushing to GitHub:
- Every push to `main` or `develop` will automatically run: analyze → test → build debug APK → build release APKs.
- APKs are uploaded as downloadable artifacts on the **Actions** tab.
- You can also trigger a build manually from **Actions → Build Android APK → Run workflow**.

To view build artifacts: GitHub → your repo → **Actions** → click the latest run → scroll to **Artifacts**.

---

## Signing for Production (Play Store)

The current release build uses debug signing keys (fine for sideloading, not for Play Store).

To sign for production:

```bash
# 1. Generate a keystore (do this once and keep it safe)
keytool -genkey -v \
  -keystore ~/myhealthnumbers-release.jks \
  -alias myhealthnumbers \
  -keyalg RSA -keysize 2048 -validity 10000

# 2. Create android/key.properties
cat > android/key.properties << EOF
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=myhealthnumbers
storeFile=/Users/YOUR_USERNAME/myhealthnumbers-release.jks
EOF

# 3. Reference key.properties in android/app/build.gradle.kts
# (see INSTALL_ANDROID.md for the Gradle snippet)
```

**Never commit `key.properties` or the `.jks` file to Git.**  
Both are already in `.gitignore`.

---

## Common Issues

**`flutter pub get` fails with SQLCipher error**  
Ensure Android NDK is installed. In Android Studio: SDK Manager → SDK Tools → NDK (Side by side) → install.

**Device shows as `unauthorized` in `adb devices`**  
Check your phone screen for a USB debugging permission prompt. Tap **Allow**.

**App crashes on launch with `MissingPluginException`**  
Run `flutter clean && flutter pub get && flutter run` — a clean build resolves most plugin registration issues.

**Splash screen shows broken image**  
Verify `assets/images/logo.png` exists and `pubspec.yaml` includes `assets: - assets/images/`.

**`flutter analyze` reports unused imports after edits**  
Run `dart fix --apply` to auto-resolve most lint issues.

---

## Useful Commands

```bash
# Run on device with hot-reload
flutter run

# Run tests with coverage
flutter test --coverage

# Build debug APK only (no install)
./deploy.sh build-only

# Clean and reinstall dependencies
./deploy.sh clean

# View real-time device logs
adb logcat -s flutter

# Capture device screenshot
adb exec-out screencap -p > screenshot.png
```
