pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    // ⚠️ 9.1.1 是第一个支持 compileSdk 37 的版本（9.1.0 只测到 36）。
    //    flutter_local_notifications 23.2.0 与 androidx.core 1.19.0 的 AAR 元数据
    //    要求 compileSdk ≥ 37，所以这里必须跟着升。AGP 9.1.1 要求 Gradle ≥ 9.3.1，
    //    wrapper 正好是 9.3.1。
    id("com.android.application") version "9.1.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
}

include(":app")
