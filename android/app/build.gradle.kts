plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.sosodori.langstudytool"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // 아래 resValue(앱 이름을 테스트 앱/배포본에 따라 다르게)를 쓰려면 켜야 한다.
    buildFeatures {
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.sosodori.langstudytool"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // 폰 앱 목록에 보이는 이름 (D-023). 테스트 앱은 아래 debug에서 바꾼다.
        resValue("string", "app_name", "LangStudyTool")
    }

    // 테스트 앱과 매일 쓰는 앱(배포본)을 폰에 **따로** 설치한다 (D-024).
    // 앱 주소(applicationId)가 다르면 안드로이드는 다른 앱으로 본다 — 테스트 앱을 깔고 지워도
    // 매일 쓰는 앱의 최근 목록·싱크·구간 기록은 그대로 남는다.
    // - debug(`flutter run`, 개발·테스트용): com.sosodori.langstudytool.test, 이름 "LangStudyTool 테스트"
    // - release(배포본, prod): com.sosodori.langstudytool, 이름 "LangStudyTool"
    buildTypes {
        debug {
            applicationIdSuffix = ".test"
            resValue("string", "app_name", "LangStudyTool 테스트")
        }
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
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
