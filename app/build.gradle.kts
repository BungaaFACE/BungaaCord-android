plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

val fcmEnabled = file("google-services.json").exists()
if (fcmEnabled) {
    apply(plugin = "com.google.gms.google-services")
}

// Перед релизом поменяйте только эту версию, формат 0.0.1.
// versionCode считается автоматически: 0.0.1 -> 1, 0.1.0 -> 100, 1.0.0 -> 10000.
val appVersionName = "0.0.3"

fun versionCodeFromName(versionName: String): Int {
    val parts = versionName.split('.')
    require(parts.size == 3) { "versionName должен быть вида 0.0.1, сейчас: $versionName" }
    val major = parts[0].toInt()
    val minor = parts[1].toInt()
    val patch = parts[2].toInt()
    require(minor in 0..99 && patch in 0..99) {
        "minor и patch в versionName должны быть от 0 до 99, сейчас: $versionName"
    }
    return major * 10_000 + minor * 100 + patch
}

android {
    namespace = "com.bungaacord.android"
    compileSdk = 34

    defaultConfig {
        applicationId = "com.bungaacord.android"
        minSdk = 26
        targetSdk = 34
        versionName = appVersionName
        versionCode = versionCodeFromName(appVersionName)

        val backendUrl = (findProperty("bungaacord.backendUrl") as String?)
            ?.trim()
            ?.trimEnd('/')
            ?.takeIf { it.isNotEmpty() }
            ?: "https://bungaacord-backend.bungaa-server.ru"
        val escapedBackendUrl = backendUrl.replace("\\", "\\\\").replace("\"", "\\\"")
        buildConfigField("String", "DEFAULT_BACKEND_URL", "\"$escapedBackendUrl\"")
        buildConfigField("boolean", "FCM_ENABLED", fcmEnabled.toString())
    }

    signingConfigs {
        create("release") {
            val debugKeystore = file("${System.getProperty("user.home")}/.android/debug.keystore")
            storeFile = debugKeystore
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            signingConfig = signingConfigs.getByName("release")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    composeOptions {
        kotlinCompilerExtensionVersion = "1.5.14"
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2024.06.00")
    implementation(composeBom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.9.1")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.4")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.4")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.4")
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.fragment:fragment-ktx:1.8.2")
    implementation("androidx.datastore:datastore-preferences:1.1.7")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
    implementation("io.coil-kt:coil-compose:2.6.0")
    implementation("io.getstream:stream-webrtc-android:1.3.8")
    implementation(platform("com.google.firebase:firebase-bom:33.7.0"))
    implementation("com.google.firebase:firebase-messaging")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-play-services:1.8.1")
    debugImplementation("androidx.compose.ui:ui-tooling")
}
