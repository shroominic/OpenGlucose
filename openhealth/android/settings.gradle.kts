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
    id("com.android.application") version "9.5.3" apply false
    id("org.jetbrains.kotlin.android") version "2.4.21" apply false
}

include(":app")
// Flutter runs unqualified assemble*/bundle* tasks. Keep those phone-only.
// Include the companion for IDE sync, discovery and explicit :wear: tasks.
val requested = gradle.startParameter.taskNames
if (requested.none { it.startsWith("assemble") || it.startsWith("bundle") } ||
    requested.any { it.removePrefix(":").startsWith("wear:") }
) {
    include(":wear")
}
