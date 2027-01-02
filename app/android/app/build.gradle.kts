import java.net.URI
import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase Crashlytics runs only when android/app/google-services.json exists.
// That file is NOT in git. Without it the app builds and runs, just without crash reports.
val hasGoogleServices = file("google-services.json").exists()
if (hasGoogleServices) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}

// Release signing comes from android/key.properties (NOT in git). See docs/release-signing.md.
val keyProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

// Values passed with --dart-define. Flutter hands them over as base64, with commas between.
val dartDefines = (findProperty("dart-defines") as String?).orEmpty()
    .split(",").filter { it.isNotEmpty() }
    .associate {
        val define = String(Base64.getDecoder().decode(it))
        define.substringBefore("=") to define.substringAfter("=")
    }

// The website is where the API is, without "/api/v1": its links open the app.
val website: URI? = dartDefines["API_BASE_URL"]?.let { runCatching { URI(it) }.getOrNull() }

// A release build without these still builds and opens, but nobody can sign in, or students pay
// and never see Premium. Stop here instead. Debug builds are not checked.
fun wrongReleaseSettings(): List<String> = buildList {
    if (!dartDefines["API_BASE_URL"].orEmpty().startsWith("https://")) {
        add("API_BASE_URL must start with https://")
    }
    if (dartDefines["GOOGLE_SERVER_CLIENT_ID"].orEmpty().isBlank()) {
        add("GOOGLE_SERVER_CLIENT_ID is missing")
    }
    val key = runCatching { Base64.getDecoder().decode(dartDefines["PREMIUM_PUBLIC_KEY"].orEmpty()) }
    if (key.getOrNull()?.size != 32) {
        add("PREMIUM_PUBLIC_KEY is missing or not whole")
    }
}

gradle.taskGraph.whenReady {
    val release = allTasks.any { it.project == project && it.name in setOf("assembleRelease", "bundleRelease") }
    val wrong = if (release) wrongReleaseSettings() else emptyList()
    if (wrong.isNotEmpty()) {
        throw GradleException("Release build stopped: ${wrong.joinToString("; ")}. See docs/play-launch.md.")
    }
}

android {
    namespace = "com.kulmis.dugsisare"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.kulmis.dugsisare"
        minSdk = 28 // Android 9
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["linkHost"] = website?.host ?: "localhost"
        manifestPlaceholders["linkPath"] = website?.path.orEmpty().substringBefore("/api")
    }

    signingConfigs {
        if (keyProperties.containsKey("storeFile")) {
            create("release") {
                storeFile = file(keyProperties["storeFile"] as String)
                storePassword = keyProperties["storePassword"] as String
                keyAlias = keyProperties["keyAlias"] as String
                keyPassword = keyProperties["keyPassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Without key.properties, release builds use the debug key (for local testing only).
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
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
    // What Google Play kept of an invite link before the install.
    implementation("com.android.installreferrer:installreferrer:2.2")
}
