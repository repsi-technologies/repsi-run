plugins {
    id("com.android.application")
    // The Flutter plugin must come after the Android one.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.repsi.repsi_run"
    // permission_handler needs 37 or higher; Flutter 3.50 still defaults to 36.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.repsi.repsi_run"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Signed with this computer's debug key, which is enough to install
            // the app on your own phone.
            signingConfig = signingConfigs.getByName("debug")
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
