plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.loombits.homedeck"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.loombits.homedeck"
        // 25 covers Fire OS 7 (Android 9) and Shield (Android 11) with margin (design/technical/stack.md).
        minSdk = maxOf(flutter.minSdkVersion, 25)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    testOptions {
        // Pure-logic tests only; any accidental Android call returns a default instead of throwing.
        unitTests.isReturnDefaultValues = true
    }

    // Release key details come only from environment variables set by tools/build.ps1
    // (design/technical/security.md#release-signing); nothing secret is stored in this file.
    val releaseKeystore = System.getenv("HOMEDECK_KEYSTORE_FILE")?.takeIf { it.isNotBlank() }

    signingConfigs {
        if (releaseKeystore != null) {
            create("release") {
                storeFile = file(releaseKeystore)
                storePassword = System.getenv("HOMEDECK_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("HOMEDECK_KEY_ALIAS")
                keyPassword = System.getenv("HOMEDECK_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Without the build.ps1 variables (plain `flutter build apk --release`) the debug key is used.
            signingConfig = signingConfigs.getByName(if (releaseKeystore != null) "release" else "debug")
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

dependencies {
    // JVM unit tests for the pure logic (DriftPlanner, ScreensaverSwitcher).
    testImplementation("junit:junit:4.13.2")
}
