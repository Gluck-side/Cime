import com.google.gms.googleservices.GoogleServicesPlugin.MissingGoogleServicesStrategy

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

googleServices {
    // Keep local builds usable in checkouts where the owner has not supplied
    // the project-specific config file.
    missingGoogleServicesStrategy = MissingGoogleServicesStrategy.WARN
}

val releaseKeystorePath = System.getenv("ANDROID_KEYSTORE_PATH")
val releaseKeyAlias = System.getenv("ANDROID_KEY_ALIAS")
val releaseKeystorePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
val releaseKeyPassword = System.getenv("ANDROID_KEY_PASSWORD")
val releaseSigningValues = listOf(
    releaseKeystorePath,
    releaseKeyAlias,
    releaseKeystorePassword,
    releaseKeyPassword,
)
val configuredReleaseSigningValues = releaseSigningValues.count { !it.isNullOrBlank() }
val hasReleaseSigning = configuredReleaseSigningValues == releaseSigningValues.size

if (configuredReleaseSigningValues != 0 && !hasReleaseSigning) {
    throw GradleException(
        "Android release signing is incomplete. Set all four ANDROID_KEYSTORE_PATH, " +
            "ANDROID_KEY_ALIAS, ANDROID_KEYSTORE_PASSWORD and ANDROID_KEY_PASSWORD values, " +
            "or leave all four unset for an unsigned local validation build."
    )
}

if (hasReleaseSigning && !file(releaseKeystorePath!!).isFile) {
    throw GradleException("ANDROID_KEYSTORE_PATH does not point to an existing keystore file.")
}

android {
    namespace = "com.gluckone.gluck_one_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.gluckone.gluck_one_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Flutter 3.47's supported Android platform floor is API 24.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (hasReleaseSigning) {
        signingConfigs {
            create("release") {
                storeFile = file(releaseKeystorePath!!)
                keyAlias = releaseKeyAlias!!
                storePassword = releaseKeystorePassword!!
                keyPassword = releaseKeyPassword!!
            }
        }
    }

    buildTypes {
        release {
            // Never ship a release build signed with the publicly known debug key.
            // Supply all four ANDROID_* signing variables in the protected build environment.
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                signingConfig = null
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
