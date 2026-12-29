plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "id.inasafe.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "id.inasafe.app"
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    buildTypes {
        release {
            // Penandatanganan rilis memakai debug key sementara agar `flutter run --release` langsung berjalan.
            // Sebelum publikasi Play Store, ganti dengan keystore produksi (lihat docs/RILIS_ANDROID.md).
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

// Kotlin 2.2+: `kotlinOptions {}` sudah dihapus, ganti ke `compilerOptions`.
kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// androidx.core 1.19.0 mewajibkan AGP 9.1+ dan compileSdk 37, sedangkan proyek ini memakai
// AGP 8.11.1 / compileSdk 36. Kunci ke 1.17.0 (kompatibel dengan AGP 8.9.1+ dan compileSdk 36).
// Hapus blok ini setelah AGP, Gradle, Kotlin dan compileSdk dinaikkan.
configurations.configureEach {
    resolutionStrategy {
        force("androidx.core:core:1.17.0")
        force("androidx.core:core-ktx:1.17.0")
    }
}