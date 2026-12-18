import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val appBuildCode = "D202_Drama"
val appDisplayName = "Love Drama: Short Reels"
val appVersionName = "0.0.4"
val appVersionCode = 4
val formattedDate: String = SimpleDateFormat("ddMMyyyy", Locale.US).format(Date())

fun releaseArtifactName(
    versionName: String?,
    versionCode: Int?,
    extension: String,
    abi: String? = null,
): String {
    val vName = versionName ?: appVersionName
    val vCode = versionCode ?: appVersionCode
    val abiSuffix = if (abi.isNullOrEmpty()) "" else "_$abi"
    return "${appBuildCode}_${vName}_${vCode}_${formattedDate}${abiSuffix}.$extension"
}

android {
    namespace = "com.shortdrama.shortreel.lovereels"
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.shortdrama.shortreel.lovereels"
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = appVersionCode
        versionName = appVersionName
        manifestPlaceholders["appName"] = appDisplayName
    }

    androidResources {
        // Keep only Android string resources for the app's 13 supported locales
        localeFilters += listOf(
            "en", "vi", "ko", "ja", "th", "es", "pt", "fr", "de", "ar", "hi", "id", "in", "it",
        )
    }

    packaging {
        resources {
            excludes += setOf(
                "DebugProbesKt.bin",
                "kotlin-tooling-metadata.json",
                "META-INF/DEPENDENCIES",
                "META-INF/LICENSE",
                "META-INF/LICENSE.txt",
                "META-INF/LICENSE.md",
                "META-INF/NOTICE",
                "META-INF/NOTICE.txt",
                "META-INF/NOTICE.md",
                "META-INF/AL2.0",
                "META-INF/LGPL2.1",
                "META-INF/*.version",
            )
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            optimization {
                keepRules {
                    // Unity Ads ships blanket `-keep public class com.google.protobuf.** { *; }`
                    // and `gatewayprotocol.v1.** { *; }` (~16.8k methods). Replace with exact
                    // Unity Ads + Protobuf-Lite field-only rules in proguard-rules.pro.
                    ignoreFrom("com.unity3d.ads:unity-ads")
                }
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    applicationVariants.all {
        val variant = this
        if (variant.buildType.name == "release") {
            variant.outputs.all {
                val output = this as? com.android.build.gradle.api.ApkVariantOutput
                output?.outputFileName =
                    releaseArtifactName(variant.versionName, variant.versionCode, "apk")
            }
        }
    }
}

androidComponents {
    onVariants { variant ->
        if (variant.buildType == "release") {
            variant.outputs.forEach { output ->
                val abi = output.filters
                    .find {
                        it.filterType ==
                            com.android.build.api.variant.FilterConfiguration.FilterType.ABI
                    }
                    ?.identifier
                val vName = output.versionName.orNull ?: appVersionName
                val vCode = output.versionCode.orNull ?: appVersionCode
                (output as? com.android.build.api.variant.impl.VariantOutputImpl)
                    ?.outputFileName
                    ?.set(releaseArtifactName(vName, vCode, "apk", abi))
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

dependencies {
    implementation("androidx.appcompat:appcompat:1.7.1")
    implementation("androidx.constraintlayout:constraintlayout:2.2.1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

tasks.matching {
    (it.name.startsWith("bundle") && it.name.endsWith("Release")) ||
        it.name == "signReleaseBundle"
}.configureEach {
    doLast {
        val bundleDir = layout.buildDirectory.dir("outputs/bundle/release").get().asFile
        val targetName = releaseArtifactName(appVersionName, appVersionCode, "aab")
        bundleDir
            .listFiles { f -> f.extension == "aab" && f.name.startsWith("app-") && f.name != targetName }
            ?.forEach { aab ->
            val targetFile = File(aab.parentFile, targetName)
            aab.copyTo(targetFile, overwrite = true)
            println("AAB successfully copied to: ${targetFile.name}")
        }
    }
}
