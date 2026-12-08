import java.io.File
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// --- Firma de release (#515) -------------------------------------------------
// El keystore y sus contraseñas viven fuera del repositorio. `key.properties`
// se busca en VETCAT_KEY_PROPERTIES o, por defecto, un nivel arriba del
// proyecto `android` (frontend/apps/vetcat_app/key.properties). Sin firma, el
// release falla: nunca se firma con la clave de debug.
val archivoDeFirma: File =
    System.getenv("VETCAT_KEY_PROPERTIES")?.let { rootProject.file(it) }
        ?: rootProject.file("../key.properties")

val propiedadesDeFirma = Properties().apply {
    if (archivoDeFirma.isFile) {
        archivoDeFirma.inputStream().use { load(it) }
    }
}

val keystoreDeFirma: File? =
    propiedadesDeFirma.getProperty("storeFile")?.trim()?.takeIf { it.isNotEmpty() }?.let { ruta ->
        val archivo = File(ruta)
        if (archivo.isAbsolute) archivo else File(archivoDeFirma.parentFile, ruta)
    }

// Qué falta para poder firmar, o null si key.properties está completo.
val faltaFirma: String? = when {
    !archivoDeFirma.isFile -> "no existe $archivoDeFirma"
    keystoreDeFirma == null -> "falta storeFile en $archivoDeFirma"
    !keystoreDeFirma.isFile -> "el keystore $keystoreDeFirma no existe"
    listOf("storePassword", "keyAlias", "keyPassword").any {
        propiedadesDeFirma.getProperty(it).isNullOrBlank()
    } -> "faltan storePassword, keyAlias o keyPassword en $archivoDeFirma"
    else -> null
}

android {
    namespace = "com.vetcat.vetcat_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.vetcat.vetcat_app"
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
        // Esquema del redirect de Keycloak (vetcat://callback) para flutter_appauth.
        manifestPlaceholders["appAuthRedirectScheme"] = "vetcat"
    }

    signingConfigs {
        if (faltaFirma == null) {
            create("release") {
                storeFile = keystoreDeFirma
                storePassword = propiedadesDeFirma.getProperty("storePassword")
                keyAlias = propiedadesDeFirma.getProperty("keyAlias")
                keyPassword = propiedadesDeFirma.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Sin keystore no hay firma: la tarea de release falla más abajo.
            if (faltaFirma == null) {
                signingConfig = signingConfigs.getByName("release")
            }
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

// Falla antes de empaquetar si se pidió un release sin firma. Debug no pasa
// por aquí y sigue funcionando sin keystore.
gradle.taskGraph.whenReady {
    val tareaDeRelease = allTasks.firstOrNull {
        it.name == "bundleRelease" || it.name == "assembleRelease" ||
            it.name == "packageRelease" || it.name == "packageReleaseBundle"
    }
    if (tareaDeRelease != null && faltaFirma != null) {
        throw GradleException(
            "No se puede compilar en release sin firma: $faltaFirma.\n" +
                "Crea key.properties con storeFile, storePassword, keyAlias y keyPassword, " +
                "o define VETCAT_KEY_PROPERTIES con su ruta. " +
                "Ver docs/Despliegue_y_operacion.md §6. El release no se firma con la clave de debug."
        )
    }
}
