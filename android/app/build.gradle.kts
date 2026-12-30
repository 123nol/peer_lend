import java.util.Properties
import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val productionApplicationId = providers.gradleProperty("peerLendProductionApplicationId")
    .orElse("com.peerlend.app").get()
require(productionApplicationId != "com.example.peer_lend") {
    "Production and development application IDs must be distinct."
}
val keyPropertiesFile = rootProject.file("key.properties")
val keyProperties = Properties().apply {
    if (keyPropertiesFile.isFile) keyPropertiesFile.inputStream().use(::load)
}
val signingFields = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val hasProductionSigning = signingFields.all { !keyProperties.getProperty(it).isNullOrBlank() } &&
    rootProject.file(keyProperties.getProperty("storeFile", "")).isFile &&
    !keyProperties.getProperty("keyAlias", "").equals("androiddebugkey", ignoreCase = true)

android {
    namespace = "com.example.peer_lend"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.peer_lend"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasProductionSigning) {
            create("production") {
                storeFile = rootProject.file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    flavorDimensions += "environment"
    productFlavors {
        create("development") {
            dimension = "environment"
            applicationId = "com.example.peer_lend"
            manifestPlaceholders["appLabel"] = "PeerLend (Dev)"
            signingConfig = signingConfigs.getByName("debug")
        }
        create("production") {
            dimension = "environment"
            applicationId = productionApplicationId
            manifestPlaceholders["appLabel"] = "PeerLend"
            if (hasProductionSigning) signingConfig = signingConfigs.getByName("production")
        }
    }
    // The release build type must not override the flavour's signing config.
    buildTypes {
        release {
            signingConfig = null
        }
    }
}

// Do not silently fall back to a debug-signed or unsigned production release.
val requireProductionConfiguration = tasks.register("requireProductionConfiguration") {
    doLast {
        check(hasProductionSigning) {
            "Production signing requires android/key.properties and the release keystore."
        }
        val defines = providers.gradleProperty("dart-defines").orNull.orEmpty()
            .split(",").filter { it.isNotEmpty() }.map {
                String(Base64.getDecoder().decode(it), Charsets.UTF_8)
            }.associate { it.substringBefore("=") to it.substringAfter("=", "") }
        check(defines["PEERLEND_FIREBASE_PROJECT_ID"] == "peerlend-project" &&
            !defines["PEERLEND_FIREBASE_API_KEY"].isNullOrBlank() &&
            !defines["PEERLEND_FIREBASE_APP_ID"].isNullOrBlank() &&
            !defines["PEERLEND_FIREBASE_SENDER_ID"].isNullOrBlank()) {
            "Build production with tool/build_production_android.sh and the registered Android client JSON."
        }
    }
}
tasks.matching {
    it.name in setOf("assembleProductionRelease", "bundleProductionRelease",
        "packageProductionRelease", "packageProductionReleaseBundle", "validateSigningProductionRelease")
}.configureEach {
    dependsOn(requireProductionConfiguration)
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
