import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The upload key, when this machine has one (docs/runbooks/ship-it.md, stage
// 2). `key.properties` and the keystore are git-ignored and never committed: a
// keystore in a repository is a keystore anybody who clones it can publish
// with. Without them a release build is signed with the debug key, as it
// always was, so `flutter run --release` still works on any machine.
val upload = Properties().apply {
    val held = rootProject.file("key.properties")
    if (held.isFile) held.inputStream().use { load(it) }
}
val canSign = listOf("storeFile", "storePassword", "keyAlias", "keyPassword").all {
    !upload.getProperty(it).isNullOrBlank()
}

android {
    namespace = "com.constellation.constellation"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // **The app's permanent name on Play** (ADR-0119, 12 Nov 2026): the
        // reverse of saekhi.com, which the owner holds. Once one build is
        // uploaded this can never change. `namespace` above stays
        // `com.constellation.constellation`: that is only where the Kotlin
        // lives, nobody outside sees it, and moving twenty-five files would
        // change nothing a reader or Play can tell.
        applicationId = "com.saekhi.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // **33, not Flutter's default 24** (ADR-0075, and ADR-0073 before it).
        //
        // Android 13, which is what a phone launched in 2023 shipped with —
        // the audience this product is built for. It was 26 for Health
        // Connect, which will not run below Android 8.0 at all.
        //
        // **Not 34**, which is the tempting one: from Android 14 Health
        // Connect is part of the platform rather than a separate app, and the
        // `absent` and `needs-update` branches in `Rest.kt` could go. But a
        // phone launched early in 2023 shipped with 13, and dropping it to
        // delete two branches would be trading readers for tidiness.
        minSdk = 33
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // **Sixty-four bit only** (ADR-0075).
        //
        // Three reasons, and the second one was a crash:
        //
        // 1. Every phone launched since 2019 is arm64, and this app is built
        //    for phones launched from 2023.
        // 2. **The Whisper artifact ships `arm64-v8a` and nothing else.** A
        //    32-bit device could install the app, reach `Whisper.loadModel`,
        //    and get an `UnsatisfiedLinkError` — which is an `Error`, not an
        //    `Exception`, so the handler beside it did not catch it.
        // 3. It is 931 KB of `libbrain.so` that nobody we ship to can run.
        //
        // `x86_64` stays for the emulator, which is where this is developed.
    }

    // **Excluded at packaging, and deliberately not with `ndk.abiFilters`.**
    //
    // Both were tried. `abiFilters` is the obvious knob and it is the wrong
    // one here, twice over:
    //
    // - It did not remove the ABI. The Flutter Gradle plugin packages the
    //   engine's own `libflutter.so` for every platform it was asked to build,
    //   and a plain `flutter build apk` asks for all three. The measured result
    //   was an APK still carrying 38 MB of `armeabi-v7a` engine and ML Kit —
    //   and **no `libbrain.so`**, because that one is ours and the filter did
    //   apply to it. Strictly worse than shipping 32-bit properly: the app
    //   would have installed on such a phone and died reaching for the core.
    // - It breaks the build that actually ships. `flutter build apk
    //   --split-per-abi` sets `splits.abi`, and AGP refuses the two together:
    //   *"Conflicting configuration ... in ndk abiFilters cannot be present
    //   when splits abi filters are set"*.
    //
    // A packaging exclusion has neither problem. A device with no other ABI is
    // then refused the install by the platform, which is the correct outcome —
    // rather than installing and crashing.
    packaging {
        jniLibs {
            excludes += "**/armeabi-v7a/**"
        }
    }

    // A `splits { abi { reset(); include(...) } }` block was tried here too and
    // does **not** hold: the Flutter plugin configures `splits.abi` itself and
    // wins, so `--split-per-abi` still emits a 32-bit APK. It has no native
    // code in it thanks to the exclusion above, which makes it 4 MB of
    // guaranteed crash — see `docs/runbooks/android-build.md` before handing
    // anybody an APK by hand. The bundle, which is what Play takes, is clean.

    signingConfigs {
        if (canSign) {
            create("upload") {
                storeFile = rootProject.file(upload.getProperty("storeFile"))
                storePassword = upload.getProperty("storePassword")
                keyAlias = upload.getProperty("keyAlias")
                keyPassword = upload.getProperty("keyPassword")
            }
        }
    }

    // **The test APK leaves the notification listener out** (7 Dec 2026).
    // Play Protect in India refuses a sideloaded app whose manifest declares
    // notification access, before the app can ask for anything; see
    // `src/sideload/AndroidManifest.xml`. `tools/build-apk.cjs
    // --no-message-watch` sets this; every other build, CI's included, is
    // the whole app. Not a flavor, so `flutter build apk` needs no `--flavor`.
    // `--no-assistant` leaves out the phone's-assistant services too, so a
    // refusal that survives the first can be tested one suspect at a time
    // (the 8 Dec plan, Phase 0); its manifest repeats the first's removals.
    if (System.getenv("SAEKHI_NO_ASSISTANT") == "1") {
        sourceSets.getByName("release").manifest.srcFile("src/sideload-no-assistant/AndroidManifest.xml")
    } else if (System.getenv("SAEKHI_NO_MESSAGE_WATCH") == "1") {
        sourceSets.getByName("release").manifest.srcFile("src/sideload/AndroidManifest.xml")
    }

    buildTypes {
        release {
            // The upload key when there is one; the debug key otherwise, which
            // installs and runs and can never be updated into a Play build.
            signingConfig = signingConfigs.getByName(if (canSign) "upload" else "debug")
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
    // **On-device text recognition, bundled rather than downloaded.**
    //
    // Bundled costs a few MB in the APK and buys two things worth more than
    // that: it works with no network, and a screenshot never leaves the phone
    // to become text. A screenshot is whatever happened to be on somebody's
    // screen, which makes it the most sensitive thing this app touches.
    //
    // This is the *edge* half of ADR-0027 — perception here, meaning in the
    // core. It produces lines and boxes and decides nothing about them.
    implementation("com.google.mlkit:text-recognition:16.0.1")

    // **Scan a page** (ADR-0126 §7, the owner's yes on 25 Oct 2026): Google
    // Play services' document scanner, free, with no camera permission in this
    // app - the scanner is Google's own screen. It hands back one PDF, which
    // takes the PDF review (ADR-0127). Absent on a phone without Play
    // services, where the row says so and the picker and the folder still work.
    implementation("com.google.android.gms:play-services-mlkit-document-scanner:16.0.0")

    // **Whisper, on the device** (ADR-0072). The model is not in here: it is
    // tens of megabytes, most readers never ask for it, and it is fetched once
    // and verified by hash. This is the engine that reads it.
    //
    // Kept behind `Ears`, which is our own channel, so replacing this with a
    // whisper.cpp build of our own is one file rather than a rewrite — worth
    // saying out loud, because this artifact is somebody else's and its free
    // tier is arm64 only.
    implementation("dev.ffmpegkit-maintained:whisper-android:1.0.0")

    // Required by it: both of its calls are suspending.
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")

    // **The phone's health store, read and never copied** (ADR-0073). One
    // permission, sleep only, and what comes back is handed to the core as an
    // argument rather than written anywhere.
    implementation("androidx.health.connect:connect-client:1.1.0")

    // **Sleep sensed by the phone, for a reader with no watch** (ADR-0181):
    // Google's Sleep API, in Play services' location library. Absent on a
    // phone without Play services, where the switch says the phone cannot.
    implementation("com.google.android.gms:play-services-location:21.3.0")

    // **The phone's own small model, run here** (ADR-0180): Google's LiteRT-LM
    // runtime, about 23 MB of native code per ABI. The model itself is not in
    // the app - it is about 290 MB, chosen in Settings and fetched on Wi-Fi.
    // Kept behind `Understanding`, our own channel, which hands back text and
    // decides nothing.
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.19.1")
}
