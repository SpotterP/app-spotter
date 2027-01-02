// La app del reloj Wear OS (tarjeta app-spotter#191). Es una app aparte, que se instala en el reloj
// y habla con la del móvil por el canal de datos de Wear OS: el móvil publica el entreno en curso y
// el reloj le manda las series que apunta. No pide cuenta ni red: todo lo que sabe se lo dice el móvil.
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "com.example.ea_seminari9_flutter.wear"
    compileSdk = 37

    defaultConfig {
        applicationId = "com.example.ea_seminari9_flutter.wear"
        // Wear OS 3 (API 30) o más: el canal de datos y Compose for Wear lo piden
        minSdk = 30
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
    }

    buildFeatures {
        compose = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // Canal de datos con el móvil (lo mismo que usa la app del teléfono)
    implementation("com.google.android.gms:play-services-wearable:19.0.0")
    // Compose: las piezas de la interfaz. Sobre la pantalla redonda del reloj se usan botones
    // grandes y texto corto (la pantalla entera es un solo toque)
    implementation(platform("androidx.compose:compose-bom:2026.12.00"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.activity:activity-compose:1.13.1")
    implementation("androidx.core:core-ktx:1.19.1")
}
