import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma de release (#210). Android solo actualiza una app instalada si el APK nuevo lleva el mismo
// certificado, así que todos los releases se firman con el mismo keystore. Cada dato sale de una
// variable de entorno (CI) o, si no está, de android/key.properties (local, ignorado por git).
// Una ruta relativa al keystore se resuelve desde android/.
val ficheroFirma = rootProject.file("key.properties")
val propiedadesFirma = Properties().apply {
    if (ficheroFirma.isFile) ficheroFirma.inputStream().use { load(it) }
}

fun datoFirma(variable: String, propiedad: String): String? =
    System.getenv(variable)?.takeIf { it.isNotBlank() }
        ?: propiedadesFirma.getProperty(propiedad)?.takeIf { it.isNotBlank() }

val rutaKeystore = datoFirma("SPOTTER_KEYSTORE_PATH", "storeFile")
val claveKeystore = datoFirma("SPOTTER_KEYSTORE_PASSWORD", "storePassword")
val aliasClave = datoFirma("SPOTTER_KEY_ALIAS", "keyAlias")
val claveAlias = datoFirma("SPOTTER_KEY_PASSWORD", "keyPassword")
val keystore = rutaKeystore?.let { rootProject.file(it) }

val faltaParaFirmar = listOfNotNull(
    "SPOTTER_KEYSTORE_PATH (storeFile)".takeIf { rutaKeystore == null },
    "el keystore en $keystore".takeIf { keystore != null && !keystore.isFile },
    "SPOTTER_KEYSTORE_PASSWORD (storePassword)".takeIf { claveKeystore == null },
    "SPOTTER_KEY_ALIAS (keyAlias)".takeIf { aliasClave == null },
    "SPOTTER_KEY_PASSWORD (keyPassword)".takeIf { claveAlias == null },
)
val hayFirma = faltaParaFirmar.isEmpty()
val enCI = !System.getenv("CI").isNullOrBlank()

// En CI, o con la firma a medias, un release no puede salir: se corta aquí en vez de acabar firmado
// con otra clave. Sin ningún dato y fuera de CI se sigue firmando con la de debug.
val firmaAMedias = listOf(rutaKeystore, claveKeystore, aliasClave, claveAlias).any { it != null }
val pideRelease = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true) || it.substringAfterLast(':') in setOf("assemble", "bundle", "build")
}
if (pideRelease && !hayFirma && (enCI || firmaAMedias)) {
    throw GradleException(
        "No se puede firmar el release. Falta: ${faltaParaFirmar.joinToString()}. " +
            "Se define con variables de entorno o en android/key.properties.",
    )
}

android {
    namespace = "com.example.ea_seminari9_flutter"
    // flutter_local_notifications 23.0.4 y androidx.core 1.19.0 exigen API 37
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Hace falta para los avisos programados del recordatorio (flutter_local_notifications)
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.ea_seminari9_flutter"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Health Connect necesita Android 8 (API 26) o más
        minSdk = maxOf(flutter.minSdkVersion, 26)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hayFirma) {
            create("release") {
                storeFile = keystore
                storePassword = claveKeystore
                keyAlias = aliasClave
                keyPassword = claveAlias
            }
        }
    }

    buildTypes {
        release {
            // Sin firma de release: en local la de debug (para `flutter run --release`); en CI ninguna.
            signingConfig = when {
                hayFirma -> signingConfigs.getByName("release")
                enCI -> null
                else -> signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Canal de datos con el reloj Wear OS: publica el entreno en curso y apunta lo que llega del reloj
    implementation("com.google.android.gms:play-services-wearable:19.0.0")
}

flutter {
    source = "../.."
}
