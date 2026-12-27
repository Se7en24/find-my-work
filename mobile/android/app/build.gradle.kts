import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing (D34 #9). The key lives OUTSIDE git: android/key.properties (ignored by git) points at the
// keystore file. See docs/RELEASE_SIGNING.md. No key is ever created or stored by the build.
val keyProps = Properties()
val keyPropsFile = rootProject.file("key.properties")
if (keyPropsFile.exists()) keyPropsFile.inputStream().use { keyProps.load(it) }
val releaseKeyReady = listOf("storeFile", "storePassword", "keyAlias", "keyPassword").all { !keyProps.getProperty(it).isNullOrBlank() }

// scripts/release/build_release.ps1 sets fmwRequireReleaseKey=true (flutter build -P). With it a missing key stops the build. A plain
// `flutter build apk --release` (local testing) may still fall back to the debug key, and says so loudly.
val requireReleaseKey = (project.findProperty("fmwRequireReleaseKey") as String?) == "true"

android {
    namespace = "com.findmywork.find_my_work"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.findmywork.find_my_work"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseKeyReady) {
            create("release") {
                storeFile = rootProject.file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            if (releaseKeyReady) {
                signingConfig = signingConfigs.getByName("release")
            } else if (requireReleaseKey) {
                throw GradleException(
                    "Release signing key missing: create android/key.properties (see docs/RELEASE_SIGNING.md). " +
                        "A release build for real users is never signed with the debug key.",
                )
            } else {
                logger.warn("WARNING: no android/key.properties, so this release APK is signed with the DEBUG key. Local testing only; never hand it to anyone.")
                signingConfig = signingConfigs.getByName("debug")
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
