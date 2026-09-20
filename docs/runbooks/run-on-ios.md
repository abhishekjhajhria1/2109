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

# In the same breath. `node tools/core-freshness.cjs` runs in the sweep and in
# CI and will call these stale otherwise - which is what it is for: an archive
# older than your last `crates/` change is a wrong number on a screen, and the
# schema guard only catches it when the schema number itself moved.
node tools/core-freshness.cjs --record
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

Both themes, without touching anything - and worth doing, because the design
system draws both and only one of them is ever in front of you:

```bash
xcrun simctl ui <udid> appearance dark    # then `light` to put it back
```

### Tapping a Simulator is the part that has no obvious answer

`simctl` screenshots but **cannot tap**. On Android `adb shell input tap` makes
checking a fix a one-liner (`run-on-android.md`); there is no `simctl`
equivalent, and on 21 Sep 2026 all three of the routes you would reach for were
blocked on a stock machine:

| Route | Why it failed |
|---|---|
| Xcode's device-interaction tools (tap + UI hierarchy) | needs an **iOS 27+** simulator runtime; a stock Xcode 27 ships 26.5, and the runtime is a multi-GB download |
| `osascript` clicking the Simulator window | `osascript is not allowed assistive access` - needs Automation/Accessibility granted by hand in System Settings |
| `xcrun simctl openurl` to deep-link past a screen | **the app registers no URL scheme.** `Info.plist` has `UIApplicationShortcutItems` (Say it / Record the room / Write it) but no `CFBundleURLTypes`, so there is no address to dial |

So: either grant assistive access, or install an iOS 27 runtime, or reach the
state through the op log rather than through taps — which is
[`see-a-state-that-takes-days.md`](see-a-state-that-takes-days.md), and is
usually the right answer anyway.

## 4. The native half (new, 20 Sep 2026 — never compiled)

Seven `MethodChannel`s had a Kotlin end and no Swift end until now, so the app
ran on iOS **quietly missing five features**: no voice, no room recording, no
screenshot reading, no keychain, no sleep, no quick actions. Nothing failed —
every Dart caller catches `MissingPluginException` and draws the absence.

All seven are written and already in the Runner target (`project.pbxproj` was
edited, not just the folder). Nothing has been compiled, so treat the first
build as a debugging session:

| File | Channel | Frameworks it needs |
|---|---|---|
| `Voice.swift` | `constellation/voice` | Speech, AVFoundation |
| `Ears.swift` | `constellation/ears` | Speech, AVFoundation |
| `Shot.swift` | `constellation/shot` | Vision, UIKit |
| `Secrets.swift` | `constellation/secrets` | Security |
| `Rest.swift` | `constellation/rest` | HealthKit |
| `Opening.swift` | `constellation/opening` | UIKit |
| `Glance.swift` | `constellation/glance` | WidgetKit |
| `Channels.swift` | — | assembles all of the above |

Xcode links these automatically from the `import` lines; no manual framework
step. **HealthKit is the exception**: it needs the capability enabled on the
target, which is what `Runner/Runner.entitlements` declares — set your team
first or signing will refuse it.

### The trap that will cost you an hour

**A scene-based app never calls `AppDelegate`'s open-url or quick-action
methods.** `Info.plist` carries a `UIApplicationSceneManifest`, so
`application(_:open:options:)` and `application(_:performActionFor:)` are
simply not invoked — an implementation there compiles and never runs. Both
live in `SceneDelegate.swift`, and the launch case (`connectionOptions`) is a
third place that is easy to forget.

## 5. The widget (sources written; the target is yours to make)

`app/ios/Glance/` holds the widget's source, `Info.plist` and entitlements.
**It is not a target yet**, because a widget extension is its own bundle with
its own signing identity and hand-editing one into `project.pbxproj` is a good
way to get a project that opens and will not archive.

Four steps, about two minutes:

1. **File → New → Target → Widget Extension.** Name it `Glance`. Uncheck
   "Include Live Activity" and "Include Configuration App Intent". Say yes to
   activating the scheme.
2. **Delete the files Xcode generated** in the new group and drag in
   `GlanceWidget.swift`, replacing them. Point the target's Info.plist setting
   at `Glance/Info.plist` and its `CODE_SIGN_ENTITLEMENTS` at
   `Glance/Glance.entitlements`.
3. **Signing & Capabilities → + Capability → App Groups**, on **both** targets,
   and tick `group.com.constellation.constellation` on each. Xcode will offer
   to create it on your account.
4. Set the widget target's **Minimum Deployment** to **iOS 17.0** - *not*
   Runner's, which is 15.0 and will not compile this file. An extension may
   have a higher floor than its host, and this one has to:
   `import AppIntents` and the accessory families are iOS 16, and
   `Button(intent:)` inside a widget and `.containerBackground(for: .widget)`
   are iOS 17. None of them is behind an `@available`, deliberately - guarding
   them would mean a second drawing of the same widget for phones this product
   does not target. `CaptureControl` is the one thing that *is* guarded,
   because iOS 18 is genuinely newer than the floor.

> **The App Group is the only thing that fails silently.** The string appears
> in exactly three places — `Runner.entitlements`, `Glance/Glance.entitlements`
> and `GlanceStore.group` in `Runner/Glance.swift`. If it is missing or
> mistyped in any one of them, `UserDefaults(suiteName:)` returns `nil`, every
> write goes nowhere, and the widget shows its empty state for ever with no
> error anywhere. Check it first when the widget looks dead.

The Control Center control (`CaptureControl`) needs iOS 18. There is no API for
an app to ask for a control to be added — the reader adds it from Control
Centre's own edit screen — which is why `Opening.tileOfferable` answers `false`
and the app draws no offer.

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
