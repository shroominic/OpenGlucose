plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeystoreFile = providers.environmentVariable("ANDROID_KEYSTORE_PATH")
val releaseKeystorePassword = providers.environmentVariable("ANDROID_KEYSTORE_PASSWORD")
val releaseKeyAlias = providers.environmentVariable("ANDROID_KEY_ALIAS")
val releaseKeyPassword = providers.environmentVariable("ANDROID_KEY_PASSWORD")
// Only the direct GitHub APK opts in. Store builds must never request installs.
val githubApk = providers.gradleProperty("githubApk").orNull == "true"
val releaseSigningConfigured = listOf(
    releaseKeystoreFile,
    releaseKeystorePassword,
    releaseKeyAlias,
    releaseKeyPassword,
).all { it.isPresent && it.get().isNotBlank() }

gradle.taskGraph.whenReady {
    if (githubApk && allTasks.any { it.project == project && it.name.startsWith("bundle") && it.name.endsWith("Release") }) {
        throw GradleException("Build app bundles without githubApk.")
    }
    val requestsReleaseArtifact = allTasks.any { task ->
        task.project == project && task.name.contains("release", ignoreCase = true)
    }
    if (requestsReleaseArtifact && !releaseSigningConfigured) {
        throw GradleException(
            "Release signing is not configured. Set ANDROID_KEYSTORE_PATH, " +
                "ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS, and " +
                "ANDROID_KEY_PASSWORD. OpenGlucose never falls back to debug signing."
        )
    }
}

android {
    namespace = "com.aidex.aidex_flutter"
    // Health Connect alpha06 requires API 37. Keep target and minimum unchanged.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    // Compile the same small, platform-independent message contract on both ends.
    sourceSets["main"].java.srcDir("../wear/src/shared/kotlin")
    if (githubApk) {
        sourceSets["main"].java.srcDir("src/github/kotlin")
        sourceSets["test"].java.srcDir("src/testGithub/kotlin")
        sourceSets["release"].manifest.srcFile("src/github/AndroidManifest.xml")
        sourceSets["debug"].manifest.srcFile("src/github/AndroidManifest.xml")
    } else {
        sourceSets["main"].java.srcDir("src/standard/kotlin")
    }

    // Manual language changes must work offline even when Play installs
    // the bundle on a device with a different system language.
    bundle {
        language {
            enableSplit = false
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            if (releaseSigningConfigured) {
                storeFile = file(releaseKeystoreFile.get())
                storePassword = releaseKeystorePassword.get()
                keyAlias = releaseKeyAlias.get()
                keyPassword = releaseKeyPassword.get()
            }
        }
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.openglucose.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Health Connect (via the `health` plugin) requires Android SDK 26+.
        minSdk = maxOf(flutter.minSdkVersion, 26)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        debug {
            // Keep USB development builds separate from a tester's signed
            // OpenGlucose install so `flutter run` never replaces user data.
            applicationIdSuffix = ".debug" + if (githubApk) ".github" else ""
            versionNameSuffix = "-debug"
            if (githubApk) manifestPlaceholders["githubAppLabel"] = "OpenGlucose Update Debug"
        }
        release {
            if (githubApk) manifestPlaceholders["githubAppLabel"] = "OpenGlucose"
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    constraints {
        implementation("com.google.guava:guava:33.7.2-android") {
            because("Keep the transitive Android runtime above GHSA-xxph-c9ww-hj94")
        }
    }
    // Local QR capture. No Google Play services or downloadable model required.
    implementation("androidx.camera:camera-camera2:1.4.2")
    implementation("androidx.camera:camera-lifecycle:1.4.2")
    implementation("androidx.camera:camera-view:1.4.2")
    implementation("com.google.zxing:core:3.5.4")
    // Direct queries keep provider identifiers, record metadata and plugin
    // diagnostic logs off the chart.
    implementation("androidx.health.connect:connect-client:1.2.0-alpha06")
    implementation("androidx.fragment:fragment:1.8.9")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.11.0")
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
    testImplementation("junit:junit:4.13.2")
}
