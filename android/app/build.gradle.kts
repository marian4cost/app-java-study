import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Store production credentials in android/key.properties (gitignored) or in
// ANDROID_KEYSTORE_PATH, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS and
// ANDROID_KEY_PASSWORD. Gradle properties with the matching RELEASE_* names
// are also accepted for CI.
val signingProperties = Properties().apply {
    val propertiesFile = rootProject.file("key.properties")
    if (propertiesFile.isFile) {
        propertiesFile.inputStream().use(::load)
    }
}

fun signingValue(property: String, gradleProperty: String, environment: String): String? =
    (signingProperties.getProperty(property)
        ?: providers.gradleProperty(gradleProperty).orNull
        ?: System.getenv(environment))?.takeIf { it.isNotBlank() }

val releaseStorePath = signingValue("storeFile", "RELEASE_STORE_FILE", "ANDROID_KEYSTORE_PATH")
val releaseStorePassword = signingValue("storePassword", "RELEASE_STORE_PASSWORD", "ANDROID_KEYSTORE_PASSWORD")
val releaseKeyAlias = signingValue("keyAlias", "RELEASE_KEY_ALIAS", "ANDROID_KEY_ALIAS")
val releaseKeyPassword = signingValue("keyPassword", "RELEASE_KEY_PASSWORD", "ANDROID_KEY_PASSWORD")
val hasAnyReleaseSigningInput = listOf(
    releaseStorePath,
    releaseStorePassword,
    releaseKeyAlias,
    releaseKeyPassword,
).any { it != null }
val releaseStoreFile = releaseStorePath?.let { rootProject.file(it) }
val hasExternalReleaseSigning = releaseStoreFile?.isFile == true &&
    releaseStorePassword != null && releaseKeyAlias != null && releaseKeyPassword != null
val allowDebugReleaseSigning = providers.gradleProperty("allowDebugReleaseSigning")
    .orNull?.toBoolean() ?: true

if (hasAnyReleaseSigningInput && !hasExternalReleaseSigning) {
    throw GradleException(
        "Release signing inputs are incomplete or the keystore file does not exist. " +
            "Set all four credentials and the keystore path.",
    )
}
if (!hasExternalReleaseSigning && !allowDebugReleaseSigning) {
    throw GradleException(
        "No production keystore configured. Supply release credentials or use " +
            "-PallowDebugReleaseSigning=true for an explicitly test-only release APK.",
    )
}

android {
    namespace = "com.marianacosta.java_gamificado"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.marianacosta.java_gamificado"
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
        if (hasExternalReleaseSigning) {
            create("externalRelease") {
                storeFile = releaseStoreFile
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // Debug-key signing is only for test APKs, so release APKs can be
            // installed over local debug builds. Disable it for publication.
            signingConfig = if (hasExternalReleaseSigning) {
                signingConfigs.getByName("externalRelease")
            } else {
                logger.lifecycle(
                    "No production keystore configured: signing release with the debug key " +
                        "for testing only.",
                )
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
