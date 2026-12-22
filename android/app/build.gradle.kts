plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// Release signing identity.
//
// The keystore and its password are never stored in this repository. They reach the build
// through environment variables: GitHub Actions materialises the keystore from repository
// secrets before the build (.github/workflows/build.yml), and a local release build can
// export the same variables itself.
//
//   REDA_KEYSTORE_FILE      absolute path to the .jks/.keystore file
//   REDA_KEYSTORE_PASSWORD  keystore (and key) password
//   REDA_KEY_ALIAS          key alias inside the keystore
//   REDA_KEY_PASSWORD       optional; defaults to REDA_KEYSTORE_PASSWORD
//
// Without them the release build falls back to the debug key, which is only useful for a
// local `flutter run --release`. In CI the fallback is refused outright, so a release APK
// can never be published with an unstable certificate.
val releaseKeystore: java.io.File? = System.getenv("REDA_KEYSTORE_FILE")
    ?.takeIf { it.isNotBlank() }
    ?.let { file(it) }
    ?.takeIf { it.isFile }
val releaseStorePassword: String? = System.getenv("REDA_KEYSTORE_PASSWORD")
val releaseKeyAlias: String? = System.getenv("REDA_KEY_ALIAS")
val releaseKeyPassword: String? = System.getenv("REDA_KEY_PASSWORD") ?: releaseStorePassword

val hasReleaseSigning: Boolean = releaseKeystore != null &&
    !releaseStorePassword.isNullOrBlank() &&
    !releaseKeyAlias.isNullOrBlank()

if (!hasReleaseSigning && System.getenv("CI") == "true") {
    throw GradleException(
        "Release signing is not configured: REDA_KEYSTORE_FILE, REDA_KEYSTORE_PASSWORD and " +
            "REDA_KEY_ALIAS must be set for a CI release build. Refusing to produce a " +
            "debug-signed release APK."
    )
}

android {
    namespace = "com.mredazz.reda"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    lint {
        // firebase_core's lintVitalAnalyzeRelease crashes on this AGP/Kotlin pair
        // (NoSuchMethodError inside the JavaDoc parser), and that crash failed the
        // release build. The Dart side is still checked by `flutter analyze` and the
        // test suite, so the release lint vital check is switched off here.
        checkReleaseBuilds = false
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.mredazz.reda"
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
        if (hasReleaseSigning) {
            create("release") {
                storeFile = releaseKeystore
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // Stable release identity when the secrets are present; the debug key is a local
            // convenience only, and CI fails before reaching here if the secrets are missing.
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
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
