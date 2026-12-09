import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
android {
    namespace = "com.kaldhone.bhaktidhara"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it as String) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.kaldhone.bhaktidhara"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion        // Spec Phase 1: min SDK for youtube_player_iframe
        targetSdk = 36     // Play Store requires API 36+
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val requestedPlatforms = (project.findProperty("target-platform") as String?)
        ?.split(",")
        ?.map { it.trim() }
        ?.filter { it.isNotEmpty() }
        ?: emptyList()
    val releaseAbis = if (requestedPlatforms.isNotEmpty()) {
        requestedPlatforms.mapNotNull {
            when (it) {
                "android-arm" -> "armeabi-v7a"
                "android-arm64" -> "arm64-v8a"
                "android-x64" -> "x86_64"
                "android-x86" -> "x86"
                else -> null
            }
        }.ifEmpty { listOf("armeabi-v7a", "arm64-v8a") }
    } else {
        // Phone ABIs only (drops x86/x86_64 from release while preserving 32-bit + 64-bit ARM).
        listOf("armeabi-v7a", "arm64-v8a")
    }
    val excludedReleaseAbis = listOf("armeabi-v7a", "arm64-v8a", "x86", "x86_64", "riscv64")
        .filterNot { releaseAbis.contains(it) }

    val isSplitPerAbi = project.findProperty("split-per-abi")?.toString() == "true"

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            if (!isSplitPerAbi) {
                ndk {
                    abiFilters.clear()
                    abiFilters += releaseAbis
                }
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    packaging {
        jniLibs {
            // Ensure disallowed ABIs from prebuilt plugin AARs never leak into release packages.
            excludes += excludedReleaseAbis.map { "**/$it/**" }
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
