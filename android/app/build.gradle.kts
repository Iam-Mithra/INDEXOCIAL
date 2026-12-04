import java.io.FileInputStream
import java.util.Properties

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.iammithra.indexocial"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.iammithra.indexocial"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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

tasks.configureEach {
    if (name.contains("validateCompileSdkVersion", ignoreCase = true) ||
        name.contains("validateNdkVersion", ignoreCase = true)) {
        enabled = false
    }
}

tasks.whenTaskAdded {
    if (name == "bundleRelease") {
        doLast {
            val outputDir = file("${layout.buildDirectory.get()}/outputs/bundle/release")
            val defaultAab = file("${outputDir}/app-release.aab")
            val customAab = file("${outputDir}/com.iammithra.indexocial.aab")
            val projectRootAab = rootProject.file("../com.iammithra.indexocial.aab")
            if (defaultAab.exists()) {
                defaultAab.copyTo(customAab, overwrite = true)
                defaultAab.copyTo(projectRootAab, overwrite = true)
            }
        }
    }
}
