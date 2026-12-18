import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val widgetE2E = providers.environmentVariable("PLATO_WIDGET_E2E").orNull == "true"

// FIX 1: Chuyển cú pháp Groovy sang Kotlin để đọc key.properties
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    // FIX 2: Cập nhật namespace theo domain mới
    namespace = "vn.zenithas.plato"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true 
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // FIX 3: Cập nhật applicationId
        applicationId = "vn.zenithas.plato"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // FIX 4: Viết lại SigningConfigs theo chuẩn Kotlin DSL
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            val storeFilePath = keystoreProperties.getProperty("storeFile")
            if (storeFilePath != null) {
                storeFile = file(storeFilePath)
            }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    // FIX 5: Viết lại BuildTypes theo chuẩn Kotlin DSL
    buildTypes {
        getByName("debug") {
            manifestPlaceholders["widgetQaBackupEnabled"] = widgetE2E
            if (widgetE2E) applicationIdSuffix = ".widgetdev"
        }
        getByName("release") {
            if (widgetE2E) applicationIdSuffix = ".widgetrelease"
            signingConfig = signingConfigs.getByName(if (widgetE2E) "debug" else "release")
            // Kích hoạt R8/ProGuard ở native level bằng toán tử gán (=)
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

}

flutter {
    source = "../.."
}

dependencies {
    // Same artifact/version already used by workmanager_android 0.9.0+2; expose its native API to receivers.
    implementation("androidx.work:work-runtime:2.10.2")
    implementation("androidx.concurrent:concurrent-futures:1.1.0")
    // Media3 already resolves this version at runtime; expose ListenableFuture to the widget worker.
    implementation("com.google.guava:guava:33.3.1-android")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
