import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Assinatura de release: android/key.properties (local, fora do git) ou gerado pelo CI a partir de secrets.
// Sem ela, o release é assinado com a chave de debug (instala, mas não atualiza versões do CI).
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val hasReleaseKey = keyProps.getProperty("storeFile") != null

android {
    namespace = "io.github.nexafiles.nexa_files"
    compileSdk = 37 // permission_handler 13 exige API 37+
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.nexafiles.nexa_files"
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

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    // --target-platform só vale para o código do app; sem isto as libs dos plugins (vídeo, PDF) de todos os
    // processadores entram junto no APK.
    (findProperty("target-platform") as String?)?.split(",")?.let { wanted ->
        mapOf("android-arm" to "armeabi-v7a", "android-arm64" to "arm64-v8a", "android-x64" to "x86_64")
            .filterKeys { it !in wanted }
            .values.forEach { packaging.jniLibs.excludes += "lib/$it/**" }
    }

    // 28 MB que só a foto com IA usa: baixados quando a pessoa pedir (lib/core/photo_ai.dart).
    packaging.jniLibs.excludes += "lib/*/libonnxruntime.so"

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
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
    // Temas AppCompat exigidos pelo local_auth (BiometricPrompt).
    implementation("androidx.appcompat:appcompat:1.8.0")
    // MediaSessionCompat e MediaStyle: controles na tela de bloqueio, notificação e botões do fone.
    implementation("androidx.media:media:1.8.0")
    // Câmera do scanner de documentos (ScanCamera.kt).
    val camerax = "1.6.2"
    implementation("androidx.camera:camera-camera2:$camerax")
    implementation("androidx.camera:camera-lifecycle:$camerax")
    implementation("androidx.camera:camera-view:$camerax")
}
