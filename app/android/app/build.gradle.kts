import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: read from the git-ignored android/key.properties (see
// docs/release.md). When it is absent the release build falls back to the debug
// key so `flutter build` still works, but that output cannot go to Play.
val keyPropertiesFile = rootProject.file("key.properties")
val keyProperties = Properties()
val hasReleaseKey = keyPropertiesFile.exists()
if (hasReleaseKey) {
    keyPropertiesFile.inputStream().use { keyProperties.load(it) }
}

android {
    namespace = "dev.priyanshnama.fairtrail"
    compileSdk = maxOf(flutter.compileSdkVersion, 37) // flutter_local_notifications needs 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "dev.priyanshnama.fairtrail"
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

    // Two flavours of the same app (see docs/environments.md):
    //   dev  -> package dev.priyanshnama.fairtrail.dev, named "Fairtrail Dev",
    //           talks to the dev backend. Installs next to the real app.
    //   prod -> package dev.priyanshnama.fairtrail, named "Fairtrail", talks to
    //           the prod backend. This is the one that goes to Google Play.
    // The app reads its flavour (FLUTTER_APP_FLAVOR) to pick the backend, so the
    // package and the backend can never disagree.
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            manifestPlaceholders["appName"] = "Fairtrail Dev"
        }
        create("prod") {
            dimension = "env"
            manifestPlaceholders["appName"] = "Fairtrail"
        }
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = rootProject.file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseKey) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "WARNING: android/key.properties not found. The release build is " +
                        "signed with the DEBUG key and cannot be uploaded to Google Play. " +
                        "See docs/release.md.",
                )
                signingConfig = signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}

// Push notifications and crash reporting: apply the Google services and
// Crashlytics plugins only when the owner has added google-services.json
// (gitignored). Without it the app still builds; push and crash reporting are
// simply unavailable. With it, a release build uploads the R8 mapping file to
// Crashlytics (needs network) so Java/Kotlin stack traces are readable.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}
