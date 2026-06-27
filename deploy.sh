#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# My Health Numbers — Local Deploy Script
# Usage:
#   ./deploy.sh              → build debug APK + install on connected device
#   ./deploy.sh release      → build release APK + install on connected device
#   ./deploy.sh build-only   → build debug APK, don't install
#   ./deploy.sh clean        → flutter clean + pub get
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

MODE="${1:-debug}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║       My Health Numbers — Deploy Script      ║"
echo "╚══════════════════════════════════════════════╝"
echo ""

# ── Prerequisites check ───────────────────────────────────────────────────────
check_command() {
  if ! command -v "$1" &>/dev/null; then
    echo "❌  $1 not found. Please install it and ensure it is in PATH."
    exit 1
  fi
}

check_command flutter
check_command adb

echo "✅  Flutter: $(flutter --version 2>&1 | head -1)"
echo "✅  ADB:     $(adb version 2>&1 | head -1)"
echo ""

# ── Clean mode ────────────────────────────────────────────────────────────────
if [ "$MODE" = "clean" ]; then
  echo "🧹  Cleaning..."
  cd "$PROJECT_DIR"
  flutter clean
  flutter pub get
  echo "✅  Clean complete."
  exit 0
fi

# ── Ensure asset folder exists ────────────────────────────────────────────────
LOGO_PATH="$PROJECT_DIR/assets/images/logo.png"
if [ ! -f "$LOGO_PATH" ]; then
  echo "⚠️   Logo not found at assets/images/logo.png"
  echo "    Save your My Health Numbers logo PNG there before building."
  echo "    The splash screen will show a placeholder until the logo is added."
fi

# ── Pub get ───────────────────────────────────────────────────────────────────
cd "$PROJECT_DIR"
echo "📦  Installing dependencies..."
flutter pub get
echo ""

# ── Analyze + Test ────────────────────────────────────────────────────────────
echo "🔍  Running static analysis..."
flutter analyze
echo ""

echo "🧪  Running unit tests..."
flutter test
echo ""

# ── Build ─────────────────────────────────────────────────────────────────────
if [ "$MODE" = "release" ]; then
  echo "🏗️   Building RELEASE APK (split-per-ABI)..."
  flutter build apk --release --split-per-abi
  APK_DIR="build/app/outputs/flutter-apk"
  APK_FILE="$APK_DIR/app-arm64-v8a-release.apk"
  echo ""
  echo "📦  Release APKs:"
  ls -lh "$APK_DIR"/*.apk
else
  echo "🏗️   Building DEBUG APK..."
  flutter build apk --debug
  APK_FILE="build/app/outputs/flutter-apk/app-debug.apk"
  echo ""
  echo "📦  Debug APK: $APK_FILE ($(du -sh "$APK_FILE" | cut -f1))"
fi

echo ""

# ── build-only stops here ─────────────────────────────────────────────────────
if [ "$MODE" = "build-only" ]; then
  echo "✅  Build complete. Skipping device install."
  exit 0
fi

# ── Device check ──────────────────────────────────────────────────────────────
DEVICE_COUNT=$(adb devices | grep -c "device$" || true)
if [ "$DEVICE_COUNT" -eq 0 ]; then
  echo "⚠️   No Android device detected via ADB."
  echo "    Connect your phone, enable USB debugging, and run again."
  echo ""
  echo "    APK is at: $APK_FILE"
  exit 1
fi

echo "📱  Device(s) detected:"
adb devices
echo ""

# ── Install ───────────────────────────────────────────────────────────────────
echo "⬆️   Installing ${MODE} APK on device..."
adb install -r "$APK_FILE"
echo ""
echo "🚀  Launching app..."
adb shell am start -n com.example.myhealthnumbers/.MainActivity 2>/dev/null || true

echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║  ✅  Deploy complete!                        ║"
echo "╚══════════════════════════════════════════════╝"
echo ""
