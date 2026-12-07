import java.io.FileInputStream
import java.util.Properties

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val localProperties = Properties()
val localPropertiesFile = rootProject.file("local.properties")
if (localPropertiesFile.exists()) {
    localProperties.load(FileInputStream(localPropertiesFile))
}
val admobAppId = localProperties.getProperty("ADMOB_APP_ID") ?: "ca-app-pub-3940256099942544~3347511713"

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "jp.satokiyo.darthack"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            val storeFileProp = keystoreProperties.getProperty("storeFile")
            if (storeFileProp != null) {
                storeFile = file(storeFileProp)
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "jp.satokiyo.darthack"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        val verFile = file("../../assets/ver")
        val assetVersion = if (verFile.exists()) {
            verFile.readText().trim().toIntOrNull() ?: 0
        } else {
            0
        }
        versionCode = (flutter.versionCode ?: 1) + assetVersion
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] = admobAppId
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists() && keystoreProperties.getProperty("storeFile") != null) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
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
    implementation("com.google.android.play:age-signals:0.0.6")
}

val copyDefaultsNh = tasks.register("copyDefaultsNh") {
    val srcFile = file("../../config/defaults.nh")
    val destFile = file("../../assets/nethackdir/common/defaults.nh")
    inputs.file(srcFile)
    outputs.file(destFile)

    doLast {
        copy {
            from(srcFile)
            into(destFile.parentFile)
        }
    }
}

val copySysconf = tasks.register("copySysconf") {
    val srcFile = file("../../config/sysconf")
    val destFile = file("../../assets/nethackdir/common/sysconf")
    inputs.file(srcFile)
    outputs.file(destFile)

    doLast {
        copy {
            from(srcFile)
            into(destFile.parentFile)
        }
    }
}

tasks.named("preBuild") {
    dependsOn(copyDefaultsNh)
    dependsOn(copySysconf)
}

tasks.configureEach {
    if (name.startsWith("compileFlutterBuild")) {
        dependsOn(copyDefaultsNh)
        dependsOn(copySysconf)
    }
    // Windows 上で NDK リンカ (ld.lld) が soFolder 内に生成する一時ファイル (.tmp*) と
    // Gradle 9 の出力 MD5 スナップショットが競合するエラーを防ぐ。
    // ネイティブの差分ビルド自体は CMake / Ninja 側で管理される。
    if (name.startsWith("buildCMake")) {
        doNotTrackState("CMake/Ninja が差分ビルドを管理するため、Windows での .tmp ファイル競合回避として Gradle 状態追跡を無効化")
    }
}




