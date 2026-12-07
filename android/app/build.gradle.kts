plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val isNightly = flutter.versionName.startsWith("0.0.0-dev.")

android {
    namespace = "com.fireflyneko.hatucampushub"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.fireflyneko.hatucampushub"
        if (isNightly) applicationIdSuffix = ".nightly"
        manifestPlaceholders["hatuAppLabel"] = if (isNightly) "湖应通每夜版" else "湖应通"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = if (isNightly) "${flutter.versionName}（每夜版）" else flutter.versionName
    }

    val isSplitPerAbi = project.findProperty("split-per-abi")?.toString() == "true"

    buildTypes {
        configureEach {
            if (!isSplitPerAbi && name != "release") {
                ndk.abiFilters.addAll(listOf("armeabi-v7a", "arm64-v8a", "x86_64"))
            }
        }

        release {
            if (!isSplitPerAbi) {
                ndk.abiFilters.add("arm64-v8a")
            }
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
    implementation("androidx.core:core:1.17.0")
}

flutter {
    source = "../.."
}
