# Build the core and the app for a phone

**When:** you changed anything in `crates/`, or you are about to hand somebody an
APK. Two separate jobs live here and the first is the one people forget:
**nothing rebuilds `libbrain.so` for you.** `flutter run` will happily build the
app against a core from last week, and the failure looks like a wrong number on
a screen rather than like a stale build.

**Time:** a minute for the core, two for the app.

**You need:** the Android NDK (28.2.13676358 as of 4 Sep 2026), the three Rust
Android targets, and `JAVA_HOME` pointing at a JDK 17+. The linkers are already
wired up in [`.cargo/config.toml`](../../.cargo/config.toml); that file holds
**absolute, machine-specific paths**, so regenerate it rather than copying it to
a new machine (step 1 says how).

## 1. The core, for the three Android ABIs

```bash
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android

cargo build -p brain-ffi --release --target aarch64-linux-android
cargo build -p brain-ffi --release --target armv7-linux-androideabi
cargo build -p brain-ffi --release --target x86_64-linux-android
```

Then copy each artefact to the ABI directory Gradle packages from. The names
differ on both sides and nothing checks that you matched them up, so this table
is the whole trap:

| Rust target | Goes to |
|---|---|
| `aarch64-linux-android` | `app/android/app/src/main/jniLibs/arm64-v8a/libbrain.so` |
| `armv7-linux-androideabi` | `app/android/app/src/main/jniLibs/armeabi-v7a/libbrain.so` |
| `x86_64-linux-android` | `app/android/app/src/main/jniLibs/x86_64/libbrain.so` |

```bash
cp target/aarch64-linux-android/release/libbrain.so   app/android/app/src/main/jniLibs/arm64-v8a/
cp target/armv7-linux-androideabi/release/libbrain.so app/android/app/src/main/jniLibs/armeabi-v7a/
cp target/x86_64-linux-android/release/libbrain.so    app/android/app/src/main/jniLibs/x86_64/
```

**If a linker is missing**, `.cargo/config.toml` is pointing at an NDK version
you do not have. List what is installed with `ls $LOCALAPPDATA/Android/Sdk/ndk`
and rewrite the three paths. The number in each linker name (`…android24-clang`)
is the **minimum API level** the `.so` will run on and must not go above the
app's `minSdk`.

## 2. The app, for a person

**Always `--split-per-abi` for anything anybody downloads.** A plain
`flutter build apk` produces one APK carrying the native libraries for all three
architectures, of which any given phone uses one. Measured on 4 Sep 2026:

| Build | Size | For |
|---|---|---|
| `flutter build apk --release` | **75.7 MB** | Nobody. Two thirds of it is libraries the device cannot run |
| `--split-per-abi` → `app-arm64-v8a-release.apk` | **28.9 MB** | Every phone sold since about 2016 |
| `--split-per-abi` → `app-armeabi-v7a-release.apk` | **21.6 MB** | 32-bit ARM, old and cheap devices |
| `--split-per-abi` → `app-x86_64-release.apk` | **31.1 MB** | Emulators only |
| `flutter build appbundle --release` | **59.3 MB** upload | Play Store, which splits it per device itself |

```bash
cd app
flutter build apk --split-per-abi --release   # three APKs in build/app/outputs/flutter-apk/
flutter build appbundle --release             # one .aab for the Play Store
```

Send somebody `app-arm64-v8a-release.apk` unless you know their phone is 32-bit.
If it will not install, the ARM one is the fallback; nothing but an emulator
wants x86_64.

## Verify

```bash
unzip -l build/app/outputs/flutter-apk/app-arm64-v8a-release.apk | grep '\.so$'
```

Exactly five libraries, all under `lib/arm64-v8a/`, and `libbrain.so` among
them. If you see two ABI directories the split did not happen; if `libbrain.so`
is older than your last `cargo build`, step 1 did not.

On the device, the surest check that the core is the one you just built is the
schema guard: `app/lib/core/brain.dart` holds `expectedSchema` and the core
holds `SCHEMA_VERSION`, and the app says so on launch when they disagree.

## Where the size actually goes

Uncompressed bytes in the arm64 APK, which is what makes the number what it is:

| | Bytes | |
|---|---|---|
| `libflutter.so` | 11.6 MB | The engine. Not negotiable |
| `libmlkit_google_ocr_pipeline.so` | 11.1 MB | On-device text recognition |
| `libapp.so` | 3.1 MB | Our Dart, compiled |
| `libbrain.so` | 1.3 MB | The core |
| assets, dex, resources | ~4.8 MB | Fonts, content bundles, the Kotlin side |

Two reductions were considered and **not** taken:

- **Unbundling ML Kit** (`text-recognition` instead of the bundled variant)
  would save 11 MB by downloading the model through Play Services on first use.
  Refused: it would mean a screenshot cannot be read with no network, and the
  first share would fail on the worst possible connection. The privacy claim —
  a screenshot never leaves the phone to become text — stays true either way,
  but the offline one does not. See ADR-0027.
- **R8 minification and resource shrinking** would save well under a megabyte,
  because `classes.dex` is only 1.4 MB of a 30 MB APK. It would also need
  keep-rules for ML Kit's reflection. Not worth the failure mode.

## iOS

**First built 13 Sep 2026** (macOS 26.6 / Xcode 26.6 / Flutter 3.47.4) — the
full recipe is in [`run-on-ios.md`](run-on-ios.md). The core links as two
static archives (`aarch64-apple-ios-sim`, `aarch64-apple-ios`) force-loaded via
the two Flutter xcconfigs; the one non-obvious trap is that the workspace's
`lto = true` must be overridden with `CARGO_PROFILE_RELEASE_LTO=false` or the
`.a` ships LLVM bitcode the Xcode linker cannot read. Runs on the Simulator with
no signing; a physical device still needs a signing identity, which needs the
owner personally (see the known risks in `DECISIONS.md`).

## If it goes wrong

- **`error: linker … not found`.** The NDK path in `.cargo/config.toml` is
  stale. See step 1.
- **The app builds and every number is wrong, or it refuses to launch citing a
  schema mismatch.** The `.so` files are from before your core change. Step 1
  is not optional and nothing does it for you.
- **`flutter build apk --split-per-abi` produces one file, not three.** You are
  on an older Flutter than the one this was written against, or the flag went to
  the wrong side of a `--`. The three files land in
  `build/app/outputs/flutter-apk/`, named by ABI; the fat `app-release.apk` from
  a previous build sits beside them and is easy to grab by mistake.
- **`INSTALL_FAILED_NO_MATCHING_ABIS`.** The APK is for a different
  architecture than the device or emulator. That is the split working as
  intended; take a different one.
