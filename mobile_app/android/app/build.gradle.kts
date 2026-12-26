import java.util.Properties
import java.nio.file.Files
import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingNames = listOf(
    "ANDROID_KEYSTORE_BASE64", "ANDROID_KEYSTORE_PASSWORD",
    "ANDROID_KEY_ALIAS", "ANDROID_KEY_PASSWORD"
)
val credentials = signingNames.associateWith { System.getenv(it)?.takeIf(String::isNotBlank) }
val publishing = System.getenv("GITHUB_REF").orEmpty().startsWith("refs/tags/v", ignoreCase = true) ||
    System.getenv("PUBLISH_RELEASE") == "true" ||
    (System.getenv("GITHUB_EVENT_NAME") == "workflow_dispatch" && System.getenv("GITHUB_REF") == "refs/heads/main")
val testBuild = !publishing && (System.getenv("GITHUB_EVENT_NAME") == "pull_request" ||
    (System.getenv("CI") != "true" && System.getenv("GITHUB_ACTIONS") != "true"))
val useEnvironment = credentials.values.any { it != null }
if (publishing || useEnvironment) {
    val missing = credentials.filterValues { it == null }.keys
    check(missing.isEmpty()) { "Missing Android signing credentials: $missing" }
    check(!credentials["ANDROID_KEY_ALIAS"].equals("androiddebugkey", ignoreCase = true)) {
        "Android debug key cannot be used for release signing"
    }
}

// Local key.properties remains optional and can never satisfy a publishing build.
val localKeys = Properties()
val localFile = rootProject.file("key.properties")
if (testBuild && !useEnvironment && localFile.isFile) {
    localFile.inputStream().use { localKeys.load(it) }
}

android {
    namespace = "com.taha.yoloncnn"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            if (useEnvironment) {
                val encoded = credentials.getValue("ANDROID_KEYSTORE_BASE64")!!
                val bytes = Base64.getDecoder().decode(encoded.filterNot { it.isWhitespace() })
                check(bytes.isNotEmpty()) { "Android keystore is empty" }
                val temporary = Files.createTempFile("yolo-signing-", ".keystore").toFile()
                temporary.deleteOnExit()
                temporary.writeBytes(bytes)
                storeFile = temporary
                storePassword = credentials["ANDROID_KEYSTORE_PASSWORD"]
                keyAlias = credentials["ANDROID_KEY_ALIAS"]
                keyPassword = credentials["ANDROID_KEY_PASSWORD"]
            } else if (localKeys.isNotEmpty()) {
                storeFile = file(localKeys.getProperty("storeFile"))
                storePassword = localKeys.getProperty("storePassword")
                keyAlias = localKeys.getProperty("keyAlias")
                keyPassword = localKeys.getProperty("keyPassword")
            }
        }
    }

    defaultConfig {
        applicationId = "com.taha.yoloncnn"
        minSdk = 24
        targetSdk = 34
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        ndk {
            abiFilters.clear()
            abiFilters.add("arm64-v8a")
        }
    }

    // Only Flutter-generated assets belong in this APK, even with stale local weights.
    sourceSets.getByName("main").assets.setSrcDirs(emptyList<String>())

    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
            excludes += "lib/armeabi-v7a/**"
            excludes += "lib/x86/**"
            excludes += "lib/x86_64/**"
        }
    }

    buildTypes {
        release {
            isDebuggable = false
            signingConfig = when {
                useEnvironment || localKeys.isNotEmpty() -> signingConfigs.getByName("release")
                testBuild -> signingConfigs.getByName("debug")
                else -> null // Non-publishing CI builds stay unsigned.
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}
