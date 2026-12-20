plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.example.boom"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.boom"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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

// Genera una copia del APK con el nombre comercial PsicoBloom sin romper
// la deteccion interna de app-release.apk / app-debug.apk de Flutter CLI.
val directorioSalidaApp = layout.buildDirectory
tasks.configureEach {
    val nombreDestino = when (name) {
        "assembleRelease" -> "PsicoBloom.apk"
        "assembleDebug" -> "PsicoBloom-debug.apk"
        "assembleProfile" -> "PsicoBloom-profile.apk"
        else -> null
    }
    val carpetaVariante = when (name) {
        "assembleRelease" -> "release"
        "assembleDebug" -> "debug"
        "assembleProfile" -> "profile"
        else -> null
    }
    if (nombreDestino != null && carpetaVariante != null) {
        val archivoOrigen = directorioSalidaApp.file(
            "outputs/apk/$carpetaVariante/app-$carpetaVariante.apk"
        )
        val carpetaDestino = directorioSalidaApp.dir("outputs/flutter-apk")
        doLast {
            val origen = archivoOrigen.get().asFile
            if (origen.exists()) {
                val destinoDir = carpetaDestino.get().asFile
                destinoDir.mkdirs()
                origen.copyTo(destinoDir.resolve(nombreDestino), overwrite = true)
            }
        }
    }
}
