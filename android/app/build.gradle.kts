import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
val hasReleaseSigning = listOf(
    "keyAlias",
    "keyPassword",
    "storeFile",
    "storePassword",
).all { keystoreProperties.containsKey(it) }

android {
    namespace = "com.paysyslabs.myhealthnumbers"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required for java.time APIs on API < 26 (older Android devices)
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.paysyslabs.myhealthnumbers"

        // API 23 = Android 6.0 (Marshmallow, 2015).
        // Covers all "6 years old" devices (2018–2020 era = API 26–29).
        // API 23 is the minimum for:
        //   • Android Keystore (flutter_secure_storage)
        //   • Fingerprint API (local_auth)
        //   • Runtime permissions (permission_handler)
        minSdk = flutter.minSdkVersion

        // Always target the current SDK; the system backports behaviour for older devices.
        targetSdk = 35

        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Required when total method count across all DEX files > 64K.
        // Needed on API 20 and below; harmless on API 21+.
        multiDexEnabled = true
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it as String) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        debug {
            // Debug: no minification for fast iteration
            isMinifyEnabled = false
            isShrinkResources = false
        }

        release {
            // ── R8 full-mode shrinking & obfuscation ────────────────────────
            // Reduces final APK by ~35–50 % on a Flutter app.
            // R8 is the default in AGP 7+; this explicitly enables full-mode.
            isMinifyEnabled = true
            isShrinkResources = true

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )

            // See android/key.properties.example. A real android/key.properties
            // signs release APKs; source shares intentionally omit the key.
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }

    // Packaging options — strip duplicate native libs to reduce APK size
    packaging {
        resources {
            excludes += setOf(
                "META-INF/DEPENDENCIES",
                "META-INF/LICENSE",
                "META-INF/LICENSE.txt",
                "META-INF/license.txt",
                "META-INF/NOTICE",
                "META-INF/NOTICE.txt",
                "META-INF/notice.txt",
                "META-INF/*.kotlin_module",
                "**/*.version",
            )
        }
        jniLibs {
            // Do NOT extract native libs to APK filesystem at install time.
            // Reduces install size by ~10 MB; requires API 23+ (already our minSdk).
            useLegacyPackaging = false
        }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // java.time backport for API 23–25 (Android 6.0–7.1)
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")

    // MultiDex support library (no-op on API 21+, just in case)
    implementation("androidx.multidex:multidex:2.0.1")
}
