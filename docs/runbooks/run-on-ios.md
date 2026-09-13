# Build and run the app on iOS

**When:** you want the app on an iOS Simulator or an iPhone, or you changed
anything under `crates/` and need the iOS core rebuilt. This is the iOS
counterpart to [`build-for-mobile.md`](build-for-mobile.md), which covers
Android and until now said iOS had never been built. It has now — first done
13 Sep 2026 on macOS 26.6 / Xcode 26.6 / Flutter 3.47.4.

**Time:** a minute for the core, a few for the first app build (CocoaPods +
native compile); seconds after that.

**You need:** macOS with Xcode and its command-line tools, Flutter, CocoaPods
(`brew install cocoapods`), and a Rust toolchain with the two iOS targets:

```bash
rustup target add aarch64-apple-ios-sim   # Simulator on Apple Silicon
rustup target add aarch64-apple-ios       # a physical iPhone (arm64)
```

## 1. The core, as two static archives

iOS links the core **statically into the app binary** — there is no `.so` to
load at runtime the way Android does, and `Brain._load()` in
`app/lib/core/brain.dart` reflects this: it calls `DynamicLibrary.process()` on
iOS, expecting the symbols to already be in the process.

```bash
# From the repo root. LTO MUST be off — see the trap below.
CARGO_PROFILE_RELEASE_LTO=false cargo build -p brain-ffi --release --target aarch64-apple-ios-sim
CARGO_PROFILE_RELEASE_LTO=false cargo build -p brain-ffi --release --target aarch64-apple-ios

cp target/aarch64-apple-ios-sim/release/libbrain.a app/ios/rust/sim/libbrain.a
cp target/aarch64-apple-ios/release/libbrain.a     app/ios/rust/device/libbrain.a
```

> **The LTO trap — the one thing that will cost you an afternoon.** The
> workspace `[profile.release]` sets `lto = true`. With fat LTO, `rustc` emits
> **LLVM bitcode** into the `.a`, not native objects, deferring codegen to the
> final link. Xcode's linker uses Apple's LLVM, which cannot read the bitcode
> produced by Rust's newer LLVM, and the app link fails (or `nm -g` on the
> archive shows zero `_brain_*` symbols — only mangled Rust names it can't
> parse). Building with `CARGO_PROFILE_RELEASE_LTO=false` makes `rustc` emit
> real Mach-O objects, and the archive then exports the C ABI cleanly:
>
> ```bash
> nm -g app/ios/rust/device/libbrain.a | grep -c ' T _brain_'   # expect ~78
> ```

These archives are git-ignored (`app/ios/.gitignore`): they are ~24 MB
reproducible build artefacts, not sources. Rebuild them here rather than
committing them.

## 2. Wiring — already in the repo

Two lines in each of `app/ios/Flutter/Debug.xcconfig` and `Release.xcconfig`
link the right slice per SDK:

```
OTHER_LDFLAGS[sdk=iphonesimulator*] = $(inherited) -force_load $(SRCROOT)/rust/sim/libbrain.a
OTHER_LDFLAGS[sdk=iphoneos*]        = $(inherited) -force_load $(SRCROOT)/rust/device/libbrain.a
```

`-force_load` is not optional. Nothing in Swift or Objective-C references these
symbols — the Dart side finds them at runtime via `DynamicLibrary.process()` —
so without it the linker dead-strips the whole archive and the app launches to
the `_Failed` screen ("The core did not open") or a missing-symbol crash.

## 3. The app

```bash
cd app
flutter pub get
flutter run -d <simulator-udid>      # e.g. from `xcrun simctl list devices`
```

The first run generates the `Podfile`, runs `pod install` for `path_provider`,
compiles the native side and links the archive. `Brain.open` checks
`brain_schema_version()` against `expectedSchema` in `brain.dart`; a mismatch
means the `.a` is older than your last `crates/` change — redo step 1.

To watch a headless run and screenshot it:

```bash
xcrun simctl boot <udid>; open -a Simulator
flutter run -d <udid> > /tmp/run.log 2>&1 &   # stream, don't buffer through tail
xcrun simctl io <udid> screenshot /tmp/shot.png
```

## Device (physical iPhone)

The device slice builds and links, but running on hardware also needs a
**signing identity** — a decision that needs the owner personally (see the iOS
note in `build-for-mobile.md` and the risks in `DECISIONS.md`). Set your team in
Xcode (Runner target → Signing & Capabilities) or via
`DEVELOPMENT_TEAM` before `flutter run -d <device>`.

## If it goes wrong

- **`_Failed` screen, or `Invalid argument(s): Failed to lookup symbol
  'brain_schema_version'`.** The archive was not force-loaded, or is missing.
  Check both xcconfig lines and that `app/ios/rust/{sim,device}/libbrain.a`
  exist for the SDK you are building.
- **Link error: `could not find object file symbol` / bitcode complaints, or
  `nm -g` shows no `_brain_*`.** You built with LTO on. Redo step 1 with
  `CARGO_PROFILE_RELEASE_LTO=false`.
- **Every number on a screen is wrong, or a schema-mismatch message on launch.**
  The `.a` predates your `crates/` change. Step 1 is not automatic.
- **`flutter run` seems to hang and nothing streams.** Don't pipe it through
  `tail` — `tail` only flushes at EOF. Redirect to a file and read that.
- **Two `flutter run` instances on one simulator deadlock the device
  connection.** Kill stragglers: `pkill -f 'flutter_tools.snapshot run'`.
