plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "pt.castroslabs.finance"
    // flutter_local_notifications needs 37.
    compileSdk = maxOf(37, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    buildFeatures {
        resValues = true
    }

    compileOptions {
        // java.time for the scheduled notifications.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "pt.castroslabs.finance"
        // Android 8.0+ (c4-containers.md).
        minSdk = maxOf(26, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // dev and prod install side by side (environments.md): different application IDs, names and icons.
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Finance DEV")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "castro\\'s finance")
        }
    }

    buildTypes {
        release {
            // The release keystore (key.properties) arrives with the first real build.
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("androidx.exifinterface:exifinterface:1.4.1")
    // Same version as google_mlkit_document_scanner: ReceiptChannel.kt asks whether it is installed.
    implementation("com.google.android.gms:play-services-mlkit-document-scanner:16.0.0")
}

flutter {
    source = "../.."
}
