plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

val phone = project(":app").extensions.getByType<com.android.build.api.dsl.ApplicationExtension>()

android {
    namespace = "com.openglucose.wear"
    compileSdk = phone.compileSdk
    sourceSets["main"].java.srcDir("src/shared/kotlin")

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The Data Layer requires the same package and signing key on both devices.
        applicationId = phone.defaultConfig.applicationId
        // Separate Play version codes for the same package on the Wear OS track.
        val phoneCode = requireNotNull(phone.defaultConfig.versionCode)
        require(phoneCode in 1..999_999_999)
        versionCode = 1_000_000_000 + phoneCode
        versionName = phone.defaultConfig.versionName
        minSdk = 30
        targetSdk = phone.defaultConfig.targetSdk
    }

    signingConfigs {
        create("release") {
            initWith(phone.signingConfigs.getByName("release"))
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = phone.buildTypes.getByName("debug").applicationIdSuffix
            versionNameSuffix = "-debug"
        }
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

gradle.taskGraph.whenReady {
    if (allTasks.any { it.project == project && it.name.contains("release", ignoreCase = true) }) {
        val config = android.signingConfigs.getByName("release")
        if (config.storeFile == null || config.storePassword.isNullOrBlank() ||
            config.keyAlias.isNullOrBlank() || config.keyPassword.isNullOrBlank()
        ) {
            throw GradleException("Release signing is not configured. Wear OS requires the phone release key.")
        }
    }
}

dependencies {
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
    implementation("androidx.wear.watchface:watchface-complications-data-source:1.3.0")
    testImplementation("junit:junit:4.13.2")
}
