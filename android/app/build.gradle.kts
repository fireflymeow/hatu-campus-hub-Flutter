import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val isNightly = flutter.versionName.startsWith("0.0.0-dev.")

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseSigning = if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { input ->
        keystoreProperties.load(input)
    }
    val missingKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword").filter { key ->
        keystoreProperties.getProperty(key).isNullOrBlank()
    }
    if (missingKeys.isNotEmpty()) {
        throw org.gradle.api.GradleException(
            "android/key.properties 存在但缺少必填字段: ${missingKeys.joinToString(", ")}",
        )
    }
    val resolvedStoreFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
    if (!resolvedStoreFile.exists()) {
        throw org.gradle.api.GradleException(
            "android/key.properties 指定的密钥库文件不存在: ${keystoreProperties.getProperty("storeFile")}",
        )
    }
    true
} else {
    false
}

android {
    namespace = "com.fireflyneko.hatucampushub"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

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
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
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
    implementation("androidx.core:core:1.17.0")
}

flutter {
    source = "../.."
}
