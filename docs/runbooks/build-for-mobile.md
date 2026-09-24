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

## 1. The core, for the two Android ABIs

> **Two ABIs now, not three (ADR-0075).** `armeabi-v7a` was dropped on
> 18 Sep 2026: this app is built for phones launched from 2023, every one of
> which is 64-bit, and the Whisper artifact it depends on ships `arm64-v8a`
> alone — so a 32-bit device could install and then die inside
> `Whisper.loadModel`. `jniLibs/armeabi-v7a/` is gone and a packaging exclusion
> keeps it gone.

```bash
rustup target add aarch64-linux-android x86_64-linux-android

cargo build -p brain-ffi --profile mobile --target aarch64-linux-android
cargo build -p brain-ffi --profile mobile --target x86_64-linux-android
```

> **`--profile mobile`, never `--release`** (ADR-0084). `mobile` is `release`
> with `panic = "unwind"`, so the `catch_unwind` around every export actually
> catches a panic and poisons the handle instead of taking the app down. A
> library built with `--release` loads, passes every test and aborts on the
> first panic; `core-freshness.cjs` reads the profile out of the stamp and
> calls it stale. Measured 23 Sep 2026: unwinding costs arm64 1.73 MB → 2.05 MB.


Then copy each artefact to the ABI directory Gradle packages from. The names
differ on both sides and nothing checks that you matched them up, so this table
is the whole trap:

| Rust target | Goes to |
|---|---|
| `aarch64-linux-android` | `app/android/app/src/main/jniLibs/arm64-v8a/libbrain.so` |
| `x86_64-linux-android` | `app/android/app/src/main/jniLibs/x86_64/libbrain.so` |

```bash
cp target/aarch64-linux-android/mobile/libbrain.so   app/android/app/src/main/jniLibs/arm64-v8a/
cp target/x86_64-linux-android/mobile/libbrain.so    app/android/app/src/main/jniLibs/x86_64/

# In the same breath, or the next sweep says these are stale - which is the
# point. See "The check that would have caught it" below.
node tools/core-freshness.cjs --record --profile mobile
```

### The check that would have caught it

On 20 Sep 2026 the two `.so` files in `jniLibs/` were **seven days behind
`crates/`**, missing twenty exports `app/lib/core/brain.dart` looks up by name.
The Android app could not start. Every other check in the repo was green, and
had been for a week, because not one of them looks at a `.so`.

`node tools/core-freshness.cjs` compares a content fingerprint of `crates/`
against a `.built-from` stamp beside each compiled core, and it runs in the
sweep and in CI. Step 1 is still not automatic - but forgetting it is now
loud rather than silent.

**If a linker is missing**, `.cargo/config.toml` is pointing at an NDK version
you do not have. List what is installed with `ls $LOCALAPPDATA/Android/Sdk/ndk`
and rewrite the three paths. The number in each linker name (`…android24-clang`)
is the **minimum API level** the `.so` will run on and must not go above the
app's `minSdk`.

## 2. The app, for a person

Measured on 18 Sep 2026, after the 64-bit-only change:

| Build | Size | For |
|---|---|---|
| `flutter build appbundle --release` | **46.3 MB** upload | **The Play Store.** Verified to carry `arm64-v8a` and `x86_64` and no 32-bit code at all |
| `flutter build apk --release --target-platform android-arm64` | **49.6 MB** | Handing somebody an APK directly |
| `--split-per-abi` → `app-arm64-v8a-release.apk` | **34.2 MB** | The smallest thing to sideload |
| `--split-per-abi` → `app-armeabi-v7a-release.apk` | **4.1 MB** | ☠️ **Nobody. Never send this.** See below |
| `--split-per-abi` → `app-x86_64-release.apk` | **33.8 MB** | Emulators only |

```bash
cd app
flutter build appbundle --release                            # what Play takes
flutter build apk --release --target-platform android-arm64  # what a person takes
```

### The 4 MB APK that is guaranteed to crash

`--split-per-abi` **still emits `app-armeabi-v7a-release.apk`**, and since
ADR-0075 that file has no native libraries in it whatsoever — not `libbrain.so`,
not even `libflutter.so`. It will install on a 32-bit device and die on the
first frame.

It cannot be switched off from `build.gradle.kts`: the Flutter plugin configures
`splits.abi` itself and overrides both `ndk.abiFilters` (which additionally
*breaks* `--split-per-abi` with a conflicting-configuration error) and a
hand-written `splits { abi { reset(); include(...) } }` block. Both were tried
and measured on 18 Sep 2026.

So: **use `--target-platform android-arm64` when you want an APK**, and if you
do run `--split-per-abi`, delete the `armeabi-v7a` artifact before the folder
gets shared. The size difference is 34 MB against 50 MB, which is the price of
not having to remember.

The Play path has none of this hazard — the bundle simply contains no 32-bit
slice, so Play tells a 32-bit device the app is incompatible.

## Verify

```bash
unzip -l build/app/outputs/flutter-apk/app-arm64-v8a-release.apk | grep '\.so$'
```

All of them under `lib/arm64-v8a/`, and `libbrain.so` among them. **If you see
`armeabi-v7a` anywhere, stop** — the packaging exclusion in `build.gradle.kts`
has been lost and the build is one a 32-bit phone can install and crash on. If
`libbrain.so` is older than your last `cargo build`, step 1 did not happen.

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
| assets, dex, resources | ~4.2 MB | Fonts, the seed bundle, the Kotlin side |

> **Seven bundles left this APK on 21 Sep 2026** (ADR-0082). It carries
> `gmat-quant.json` alone — measured: one `assets/flutter_assets/content/`
> entry of 89,739 bytes, where there were eight totalling ~700 KB. The rest
> arrive from the content site per path.
>
> **That is not why it was done.** ~610 KB off a ~34 MB APK is noise; the
> reason is that a syllabus baked into an APK cannot be corrected without a
> store review. The whole arm64 APK measured **47.7 MB** on 21 Sep against
> 49.6 MB on 18 Sep, and only part of that gap is this change.
>
> Build with
> `--dart-define=BRAIN_CONTENT_URL=https://<user>.github.io/<repo>/content`,
> or with nothing and the app makes no network request at all.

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
