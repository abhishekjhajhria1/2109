---
name: mobile-engineering
description: The engineering under Constellation's phone app — offline-first by construction, content that arrives from the server without ever blocking a screen, per-path content delivery, the native core as a build artefact that goes stale, startup and frame budgets measured in profile mode, release builds (R8, split ABIs, symbols, signing, version codes), the Play platform floor as of 2026 (target SDK 36, 16 KB pages, edge-to-edge, predictive back), notification and background-work limits, secrets, and a test pyramid that ends on a real device. Use when touching networking, caching, the content fetch, startup, performance, app size, the Android or iOS project files, the FFI library, release or signing, background work, notifications, or when asked whether the app is production-ready, fast, or store-compliant. Pair with `flutter-craft` for Dart idiom and `ship-check` for the verification sweep.
---

# Mobile engineering, in this app

`flutter-craft` is how to write the Dart. This is **what has to be true under
it** for the app to survive real phones, real networks and a real store. Most of
these failures are invisible in a debug build on a fast emulator and certain on
a three-year-old Android in a train.

## Offline is not a mode, it is the architecture

The core is a pure function of an op log that lives on the phone. So:

- **Every screen draws from local state.** The network is never on the path to
  a first frame, a tap or a review. If a feature needs the network to *draw*,
  it is designed wrong — redesign it to draw from what is held and improve
  when something arrives.
- **Writes are ops, flushed before the call returns** (`brain_open`). There is
  no "saving…" state and no queue to lose.
- **Anything fetched is a cache, never storage.** It can be deleted at any
  moment and the app falls back to what it shipped with (`ContentCache.clear`).

## Content from the server

`app/lib/core/updates.dart` is the whole client, and its three rules are
load-bearing — keep them when you extend it:

1. **Nothing identifying is sent** to fetch public content. No reader id, no
   log, no telemetry in the query string.
2. **What arrives is applied on the next launch**, never mid-session. A
   syllabus that reshuffles under a reader part-way through a review is worse
   than a stale one.
3. **Every failure keeps what is held.** No network, a 500, a truncated body,
   JSON that does not parse — all the same outcome.

Versioning is by **content hash** (`bundle_index.version` is the sha256 of the
exact bytes), so holding a version means holding those bytes. Never introduce a
hand-incremented version: it is eventually wrong, and wrong means clients
caching a syllabus that changed underneath them.

**The core refuses a bundle it cannot build a graph from, and the cache is then
cleared.** That is what stops one bad row bricking every install. Any new
content path must keep that escape hatch.

**Fetching per path.** When content is fetched for the paths a reader follows
rather than for everything, the rule is: **fetch by bundle, choose by path**.
The bundle is the unit the core validates (a cycle across two bundles is
detectable only when both are loaded), so a path's content is "the bundles its
concepts live in", resolved from an index, never a partial bundle stitched
together on the phone.

## The native core is a build artefact, and it goes stale

`libbrain.so` (Android, `jniLibs/<abi>/`), `brain.dll` (Windows desktop and
tests) and the static library on iOS are **compiled copies of `crates/`**. None
of them rebuilds when the Rust changes.

- After any change under `crates/`, rebuild the Android libraries before
  running on a device (`docs/runbooks/build-for-mobile.md`). An app talking to
  last week's core schedules with last week's rules, and nothing crashes.
- `Brain.open` checks `brain_schema_version` against `expectedSchema` and
  refuses a mismatch. That catches a schema drift. **It does not catch a
  behaviour change inside the same schema**, which is most changes.
- **The camera photographs fixtures, not a live core.** `app/test/fixtures/*.json`
  are core output captured at one moment. A core fix that changes what a
  projection answers leaves every golden showing the old answer until the
  fixtures are regenerated. This has happened: `Next · Fractions · Mastered`
  stayed in the goldens for days after ADR-0043 fixed it in the core. Compare
  fixture dates against the last change under `crates/core/src/` before trusting
  a golden about anything the core decides.

## Budgets, measured, not felt

Measure in **profile mode on a real mid-range device**. Debug mode is
JIT-compiled and tells you nothing about speed; an emulator on a desktop CPU
lies in the flattering direction.

| What | Budget | How to see it |
|---|---|---|
| Cold start to first frame | under ~1.5s on a mid-range phone | `flutter run --profile --trace-startup` |
| A frame | 16.6ms at 60Hz, **8.3ms at 120Hz** | DevTools performance overlay, profile mode |
| A tap to a visible response | under 100ms | touch-down highlight (`apple-feel`) |
| Core call on the UI thread | a few ms | anything that replays or fits goes off-thread or in steps (I-24) |
| Content bundle in memory | a few MB | `_tooBig` guard in `updates.dart` |

- Jank has two threads. **UI-thread** jank is Dart doing too much in `build`;
  **raster-thread** jank is painting too much (blur, huge `saveLayer`, a
  `CustomPainter` that repaints every frame). The overlay tells you which.
- Impeller precompiles shaders, so first-run shader jank is mostly gone — a
  dropped frame on first open is now usually real work, not compilation.
- The launch path does one thing: open the log, load content, draw. Every
  network call starts after the first frame (`addPostFrameCallback`).

## Release builds

- **Split per ABI** for sideloading (`flutter build apk --split-per-abi`) and an
  **App Bundle** for Play (`flutter build appbundle`), which splits for you.
  A universal APK carries three copies of the core.
- **Obfuscate with symbols kept**: `--obfuscate --split-debug-info=<dir>`.
  Keep the symbol directory per release; a stack trace from an obfuscated build
  without it is unreadable.
- **`versionCode` only ever goes up.** Play refuses a lower one, and a device
  refuses to install over a higher one.
- The upload key and keystore never enter the repo. Play App Signing holds the
  real signing key.
- **The release manifest is a different file from the debug one.** A
  permission that exists only in `src/debug/AndroidManifest.xml` is a feature
  that works on the emulator and silently fails in release — it happened with
  `INTERNET`.

## The platform floor, as of September 2026

Verified against Google's pages in September 2026; check again before a release.

- **Target SDK 36 (Android 16)** for new apps and updates from 31 August 2026
  (extension possible to 1 November 2026). Flutter 3.44's default
  `targetSdkVersion` is already 36.
- **16 KB memory pages.** Apps with native code targeting Android 15+ must ship
  libraries with 16 KB-aligned LOAD segments. NDK r28+ does this by default and
  `.cargo/config.toml` links through NDK 28.2 — verified: every LOAD segment of
  `libbrain.so` is aligned `0x4000`. Check a new native dependency with
  `llvm-readelf -lW lib.so | grep LOAD`.
- **Edge-to-edge is enforced** on Android 16 for apps targeting 36; the opt-out
  is gone. Read the safe-area and system-bar insets everywhere; never hardcode a
  status bar or gesture bar height.
- **Predictive back is on by default** when targeting 36, and `onBackPressed`
  is no longer called. The shell uses `PopScope` and the manifest sets
  `enableOnBackInvokedCallback` — a new sheet or mode must participate in the
  same `PopScope`, not invent its own back handling.
- **Notifications need a runtime permission** from Android 13
  (`POST_NOTIFICATIONS`). Ask in context (`mobile-ux`), never at launch.
- **Exact alarms are restricted.** A daily reminder does not need to be exact;
  use inexact scheduling and let the OS batch it. Background work on Android
  is WorkManager-shaped and may be deferred for hours under Doze — never build
  anything whose correctness depends on a background job running on time.

## Secrets and trust

- **The Supabase publishable key is public by design**; row level security is
  the protection. The `service_role` key bypasses RLS and must never be in a
  build, a commit, a log or a message.
- A view in Postgres 15+ is security definer by default; every view here sets
  `security_invoker = true` (see `db/`).
- Anything a server enforces (a roadmap ceiling, a tier, an AI allowance) is
  **checked by the server**. The client's check is a courtesy to grey out a
  row before it is tapped.
- Tokens, when accounts arrive, go in the Keystore / Keychain, never in
  `settings.json` or the log.

## Tests, from cheapest to truest

1. **Rust tests** — the logic, deterministically (`ship-check`).
2. **Widget tests** (`flutter test`) — assertions on structure, including the
   typeface rule on Today.
3. **The camera** (`flutter test test/shots/shots.dart`) — pixels, two widths,
   both themes, three type sizes. Only as fresh as its fixtures.
4. **A real device** — the only layer that catches a dead tap, a missing
   release permission, back navigation, TalkBack, a stale `libbrain.so`, and
   real frame times. `docs/runbooks/run-on-android.md`.

Nothing is done until it has passed the layer that could actually see it fail.

## Still missing, and worth knowing

- **No crash reporting** (DECISIONS OPEN). The first real user is the first
  monitoring. Any choice here must respect that nothing identifying leaves the
  phone without consent.
- **No CI.** The sweep runs because a person remembers to run it.

## Where the rest lives

- `flutter-craft` — Dart idiom, the shell, painting, text scaling.
- `ship-check` — the full verification sweep.
- `docs/runbooks/build-for-mobile.md`, `run-on-android.md`,
  `content-database.md`, `ship-it.md`.
- `mobile-ux` — what the reader experiences on top of all this.
