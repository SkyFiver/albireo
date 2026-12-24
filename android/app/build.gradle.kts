import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Mirror public Flutter Firebase options into Android resources so the SDK
// can start from a background delivery before a Flutter engine exists.
val dartOptions = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").filter { it.isNotBlank() }.mapNotNull { encoded ->
        val item = String(Base64.getDecoder().decode(encoded), Charsets.UTF_8)
        if ("=" in item) item.substringBefore("=") to item.substringAfter("=") else null
    }.toMap()
val firebaseFields = mapOf(
    "FIREBASE_APP_ID" to "google_app_id", "FIREBASE_PROJECT_ID" to "project_id",
    "FIREBASE_SENDER_ID" to "gcm_defaultSenderId", "FIREBASE_API_KEY" to "google_api_key"
)

android {
    buildFeatures { resValues = true }
    namespace = "com.albireodive.albireo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        if (firebaseFields.keys.all { !dartOptions[it].isNullOrBlank() }) {
            firebaseFields.forEach { (key, resource) ->
                resValue("string", resource, dartOptions.getValue(key))
            }
        }
        applicationId = "com.albireodive.albireo"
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

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

flutter {
    source = "../.."
}
