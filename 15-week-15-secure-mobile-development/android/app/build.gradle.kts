import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ---------------------------------------------------------------------------
// Week 14: Firebase hanya aktif bila google-services.json ada.
// File ini diunduh dari Firebase Console (atau dibuat `flutterfire configure`)
// dan TIDAK di-commit. Tanpa file ini aplikasi, test, dan CI tetap berjalan;
// telemetry otomatis memakai NoopTelemetry (lihat lib/core/telemetry).
// ---------------------------------------------------------------------------
val hasFirebaseConfig = file("google-services.json").exists()
if (hasFirebaseConfig) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
} else {
    logger.warn("google-services.json tidak ditemukan: build tanpa Firebase (telemetry nonaktif).")
}

// ---------------------------------------------------------------------------
// Week 14: signing release.
// Sumber kunci (urutan prioritas):
//   1. android/key.properties (lokal, di-.gitignore)
//   2. variabel lingkungan ANDROID_KEYSTORE_PATH / _PASSWORD / ANDROID_KEY_ALIAS /
//      ANDROID_KEY_PASSWORD (CI rilis, diisi dari GitHub Secrets)
// Tanpa keduanya, release jatuh ke debug key (hanya untuk uji lokal), kecuali
// REQUIRE_RELEASE_SIGNING=true: build gagal agar AAB debug tidak terunggah.
// ---------------------------------------------------------------------------
val keyProps = Properties()
val keyPropsFile = rootProject.file("key.properties")
if (keyPropsFile.exists()) {
    keyPropsFile.inputStream().use { keyProps.load(it) }
}

fun signingValue(propKey: String, envKey: String): String? =
    keyProps.getProperty(propKey) ?: System.getenv(envKey)

val releaseStoreFile = signingValue("storeFile", "ANDROID_KEYSTORE_PATH")
val hasReleaseKey = releaseStoreFile != null && file(releaseStoreFile).exists()
val requireReleaseSigning = System.getenv("REQUIRE_RELEASE_SIGNING") == "true"
val allowDebugSigning = System.getenv("ALLOW_DEBUG_SIGNING") == "true"

android {
    namespace = "com.example.week5_offline_notes"
    // Week 14: Flutter 3.50 + AGP 9 -> ikuti nilai template Flutter
    // (compileSdk >= 36 dibutuhkan flutter_secure_storage 10).
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Week 14: prefiks com.example.* ditolak Play Console.
        // Nilai ini harus sama dengan package yang didaftarkan di Firebase.
        applicationId = "id.hafis.catatanbeta"
        // flutter_secure_storage 10 butuh minSdk >= 23. Default Flutter 3.50
        // (flutter.minSdkVersion) sudah di atas itu; diubah otomatis oleh tool.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = signingValue("storePassword", "ANDROID_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "ANDROID_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "ANDROID_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = when {
                hasReleaseKey -> signingConfigs.getByName("release")
                requireReleaseSigning -> throw GradleException(
                    "REQUIRE_RELEASE_SIGNING=true tetapi upload keystore tidak ditemukan.",
                )
                // Week 15 (SEC-003): fallback ke debug key harus DISENGAJA.
                allowDebugSigning -> {
                    logger.warn("ALLOW_DEBUG_SIGNING=true: release ditandatangani DEBUG key (jangan diunggah).")
                    signingConfigs.getByName("debug")
                }
                else -> throw GradleException(
                    "Upload keystore tidak ditemukan. Isi android/key.properties, atau set " +
                        "ALLOW_DEBUG_SIGNING=true untuk build uji lokal (jangan diunggah).",
                )
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
