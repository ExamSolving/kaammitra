import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Written by scripts/create_upload_key.sh and never saved in Git.
val uploadKey = Properties()
rootProject.file("key.properties").let { file ->
    if (file.exists()) {
        file.inputStream().use { uploadKey.load(it) }
    }
}

// The key for Google Maps, limited to this app in the Google Cloud console.
// Without this file everything works except the map inside the app.
val maps = Properties()
rootProject.file("maps.properties").let { file ->
    if (file.exists()) {
        file.inputStream().use { maps.load(it) }
    }
}

android {
    namespace = "com.appvora.kaammitra"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Registered in Firebase. Permanent once published on Google Play.
        applicationId = "com.appvora.kaammitra"
        minSdk = flutter.minSdkVersion
        // Google Play accepts new apps only from this level on.
        targetSdk = maxOf(flutter.targetSdkVersion, 36)
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["MAPS_API_KEY"] = maps.getProperty("MAPS_API_KEY", "").trim()
    }

    signingConfigs {
        if (uploadKey.containsKey("storeFile")) {
            create("upload") {
                storeFile = file(uploadKey.getProperty("storeFile"))
                storePassword = uploadKey.getProperty("storePassword")
                keyAlias = uploadKey.getProperty("keyAlias")
                keyPassword = uploadKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Without the upload key, `flutter run --release` still works on
            // one's own phone. scripts/build_release.sh refuses to go on.
            signingConfig = signingConfigs.findByName("upload")
                ?: signingConfigs.getByName("debug")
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
