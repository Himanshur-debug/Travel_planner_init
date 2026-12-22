import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

val allowDebugReleaseSigning =
    (project.findProperty("allowDebugReleaseSigning")?.toString()?.toBoolean() == true) ||
        (System.getenv("ALLOW_DEBUG_RELEASE_SIGNING")?.toBoolean() == true)

val isReleaseTaskRequested = gradle.startParameter.taskNames.any {
    it.contains("Release", ignoreCase = true)
}

android {
    namespace = "com.travelgo.travel_go"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.travelgo.travel_go"
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                val alias = requireNotNull(keystoreProperties.getProperty("keyAlias")) {
                    "Missing keyAlias in android/key.properties"
                }
                val kPass = requireNotNull(keystoreProperties.getProperty("keyPassword")) {
                    "Missing keyPassword in android/key.properties"
                }
                val sFile = requireNotNull(keystoreProperties.getProperty("storeFile")) {
                    "Missing storeFile in android/key.properties"
                }
                val sPass = requireNotNull(keystoreProperties.getProperty("storePassword")) {
                    "Missing storePassword in android/key.properties"
                }
                keyAlias = alias
                keyPassword = kPass
                storeFile = rootProject.file(sFile)
                storePassword = sPass
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            signingConfig = when {
                hasReleaseKeystore -> signingConfigs.getByName("release")
                allowDebugReleaseSigning -> signingConfigs.getByName("debug")
                isReleaseTaskRequested -> throw GradleException(
                    "Release signing requires android/key.properties. For CI smoke builds, set ALLOW_DEBUG_RELEASE_SIGNING=true.",
                )
                else -> null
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
