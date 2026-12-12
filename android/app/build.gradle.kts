plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val releaseSigningKeys = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
val requestedTaskNames = gradle.startParameter.taskNames
val isReleaseTaskRequested = requestedTaskNames.any { taskName ->
    taskName.contains("release", ignoreCase = true) ||
        taskName.contains("bundle", ignoreCase = true) ||
        taskName.contains("publish", ignoreCase = true)
}
val missingReleaseSigningKeys = releaseSigningKeys.filter {
    keystoreProperties.getProperty(it).isNullOrBlank()
}
val releaseStorePath = keystoreProperties.getProperty("storeFile")
val releaseStoreFile = if (releaseStorePath.isNullOrBlank()) {
    null
} else {
    rootProject.file(releaseStorePath)
}
val hasValidReleaseSigning =
    keystorePropertiesFile.exists() &&
        missingReleaseSigningKeys.isEmpty() &&
        releaseStoreFile?.exists() == true

// The "Build test APK" workflow sets RJ_TEST_KEYSTORE to the fixed test key in
// .github/ci/debug.keystore, whose SHA-1 is registered in Firebase. When it is
// set, debug and profile builds are signed with that key explicitly instead of
// whatever default debug key the machine has. Local builds are unchanged.
val testKeystorePath = System.getenv("RJ_TEST_KEYSTORE")
val testKeystoreFile = if (testKeystorePath.isNullOrBlank()) null else file(testKeystorePath)
if (testKeystoreFile != null && !testKeystoreFile.exists()) {
    throw GradleException("RJ_TEST_KEYSTORE points to a missing file: $testKeystorePath")
}

// Optional, e.g. ".test": gives debug and profile builds their own app id, so
// a test APK installs next to the Play app instead of replacing it. Google
// sign-in (admin panel) doesn't work in such a build, because Firebase only
// knows com.rannarjogot.app. Release builds never use it.
val testAppIdSuffix = System.getenv("RJ_TEST_APP_ID_SUFFIX")

android {
    namespace = "com.rannarjogot.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.rannarjogot.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // firebase_auth needs Android 7.0 (API 24) or newer.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (testKeystoreFile != null) {
            create("ciTest") {
                storeFile = testKeystoreFile
                storePassword = "android"
                keyAlias = "androiddebugkey"
                keyPassword = "android"
            }
        }
        if (hasValidReleaseSigning) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = releaseStoreFile
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        // "profile" is added by the Flutter Gradle plugin, so match it lazily.
        configureEach {
            if (testKeystoreFile != null && (name == "debug" || name == "profile")) {
                signingConfig = signingConfigs.getByName("ciTest")
            }
            if (!testAppIdSuffix.isNullOrBlank() && (name == "debug" || name == "profile")) {
                applicationIdSuffix = testAppIdSuffix
            }
        }
        release {
            val releaseSigningConfig = signingConfigs.findByName("release")
            if (releaseSigningConfig != null) {
                signingConfig = releaseSigningConfig
            } else if (isReleaseTaskRequested) {
                val signingError = when {
                    !keystorePropertiesFile.exists() ->
                        "Missing key.properties at ${keystorePropertiesFile.path}."
                    missingReleaseSigningKeys.isNotEmpty() ->
                        "Missing required keys in key.properties: ${missingReleaseSigningKeys.joinToString(", ")}."
                    releaseStoreFile == null ->
                        "Missing storeFile entry in key.properties."
                    !releaseStoreFile.exists() ->
                        "Keystore file not found at ${releaseStoreFile.path}."
                    else ->
                        "Unknown signing configuration issue."
                }

                throw GradleException(
                    "Release signing is required for bundleRelease/appbundle builds. $signingError " +
                        "Create key.properties and point it to a real release keystore."
                )
            }
        }
    }
}

kotlin {
    compilerOptions {
        // Kotlin 2.3 no longer accepts android.kotlinOptions.jvmTarget.
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}
