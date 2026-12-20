import java.security.KeyStore
import java.security.MessageDigest
import java.security.cert.X509Certificate
import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

fun setting(name: String): String =
    System.getenv(name)?.takeIf { it.isNotBlank() } ?: error("Variable requise : $name")

val mode = System.getenv("MISSION_ANDROID_MODE") ?: "demo"
require(mode in setOf("demo", "recette", "production", "offline")) { "Mode Android invalide" }
val production = mode == "production"
val standalone = mode == "offline"
val connectedTest = mode == "recette"
val defines = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").filter { it.isNotBlank() }
    .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }

require(standalone == ("MISSION_OFFLINE=true" in defines)) { "Mode hors ligne incohérent." }
if (standalone) {
    require("MISSION_WORKSHOP_SYNC=true" in defines)
    require(defines.none { it.startsWith("MISSION_API=") || it == "MISSION_PASS_DEMO=true" || it == "MISSION_PILOT=true" })
}

if (production) {
    val api = setting("MISSION_API")
    require(defines.filter { it.startsWith("MISSION_API=") } == listOf("MISSION_API=$api") &&
            defines.filter { it.startsWith("MISSION_LIVE=") } == listOf("MISSION_LIVE=true")) {
        "Utiliser android/production.py pour compiler la version connectée."
    }
    // Contrôle aussi les invocations directes de Gradle.
    providers.exec {
        commandLine("python3", rootProject.file("production.py"), "check")
    }.result.get().assertNormalExitValue()
} else {
    if (connectedTest) {
        val endpoint = "https://monexamen.vercel.app/api/lessons"
        require(defines.filter { it.startsWith("MISSION_API=") } == listOf("MISSION_API=$endpoint") &&
                defines.filter { it.startsWith("MISSION_LIVE=") } == listOf("MISSION_LIVE=true") &&
                defines.none { it == "MISSION_PASS_DEMO=true" || it == "MISSION_PILOT=true" }) {
            "La recette connectée exige MISSION_LIVE=true et MISSION_API=$endpoint sans simulation."
        }
    } else {
        require(defines.none { it == "MISSION_LIVE=true" }) {
            "MISSION_LIVE=true interdit dans le mode de démonstration."
        }
    }
    require(listOf("MISSION_KEYSTORE", "MISSION_KEY_ALIAS", "MISSION_STORE_PASSWORD",
                   "MISSION_KEY_PASSWORD", "MISSION_CERT_SHA256").none { System.getenv(it) != null }) {
        "Configuration de production détectée pendant une compilation de test."
    }
}

androidComponents {
    beforeVariants { variant ->
        if ((production || connectedTest || standalone) && variant.buildType != "release") variant.enable = false
    }
}

android {
    namespace = "ci.missionbepcbac.mission_reader"
    compileSdk = flutter.compileSdkVersion
    buildToolsVersion = "36.0.0"
    ndkVersion = "27.3.13750724"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }


    if (standalone) packaging.jniLibs.useLegacyPackaging = true

    defaultConfig {
        applicationId = if (standalone) "ci.missionbepcbac.ateliers" else "ci.missionbepcbac.mission_reader"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (production) create("distribution") {
            val source = file(setting("MISSION_KEYSTORE")).canonicalFile
            val alias = setting("MISSION_KEY_ALIAS")
            val password = setting("MISSION_STORE_PASSWORD")
            val keys = KeyStore.getInstance(source, password.toCharArray())
            require(keys.isKeyEntry(alias)) { "Clé de distribution absente" }
            val cert = keys.getCertificate(alias) as X509Certificate
            cert.checkValidity()
            val fingerprint = MessageDigest.getInstance("SHA-256")
                .digest(cert.encoded).joinToString("") { "%02x".format(it) }
            require(!cert.subjectX500Principal.name.contains("Android Debug", ignoreCase = true) &&
                    !alias.equals("androiddebugkey", ignoreCase = true) &&
                    fingerprint.equals(setting("MISSION_CERT_SHA256").replace(":", ""), ignoreCase = true)) {
                "Certificat de distribution inattendu ou de test"
            }
            storeFile = source
            storePassword = password
            keyAlias = alias
            keyPassword = setting("MISSION_KEY_PASSWORD")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (production) "distribution" else "debug")
            if (standalone) {
                sourceSets.getByName("release").manifest.srcFile("src/offline/AndroidManifest.xml")
            }
            if (production || connectedTest || standalone) {
                sourceSets.getByName("release").res.srcDir("src/production/res")
            }
        }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}
