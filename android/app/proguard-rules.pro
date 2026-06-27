# ─────────────────────────────────────────────────────────────────────────────
# My Health Numbers — ProGuard / R8 rules
# Applied only to release builds (isMinifyEnabled = true).
# R8 reads these on top of proguard-android-optimize.txt.
# ─────────────────────────────────────────────────────────────────────────────

# ── Flutter engine ────────────────────────────────────────────────────────────
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.**

# ── Dart / Flutter plugin registry ───────────────────────────────────────────
-keep class **.GeneratedPluginRegistrant { *; }

# ── Kotlin standard library ───────────────────────────────────────────────────
-dontwarn kotlin.**
-keep class kotlin.Metadata { *; }

# ── Google ML Kit (on-device OCR) ─────────────────────────────────────────────
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_recognition_latin.** { *; }
-dontwarn com.google.mlkit.**

# ── SQLCipher (encrypted database) ────────────────────────────────────────────
-keep class net.sqlcipher.** { *; }
-keep class net.sqlcipher.database.** { *; }
-dontwarn net.sqlcipher.**

# ── AndroidX Biometric (local_auth) ───────────────────────────────────────────
-keep class androidx.biometric.** { *; }
-dontwarn androidx.biometric.**

# ── AndroidX Security (flutter_secure_storage) ────────────────────────────────
-keep class androidx.security.crypto.** { *; }
-dontwarn androidx.security.crypto.**

# ── Notification service ──────────────────────────────────────────────────────
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# ── File picker / image picker ────────────────────────────────────────────────
-dontwarn com.mr.flutter.plugin.filepicker.**
-dontwarn io.flutter.plugins.imagepicker.**

# ── pdfx (PDF rendering) ──────────────────────────────────────────────────────
-keep class com.pdfium.** { *; }
-dontwarn com.pdfium.**

# ── OkHttp (used by http package on Android) ──────────────────────────────────
-dontwarn okhttp3.**
-dontwarn okio.**
-keep class okhttp3.** { *; }

# ── JSON serialisation (freezed / json_annotation) ────────────────────────────
-keepattributes Signature
-keepattributes *Annotation*
-keep class **$$serializer { *; }

# ── Preserve line numbers in crash stack traces ───────────────────────────────
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# ── Remove logging in release ─────────────────────────────────────────────────
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}
