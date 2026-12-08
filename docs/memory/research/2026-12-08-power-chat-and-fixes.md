# Power, a chat with history, and fixes for what doesn't work (researched 8 Dec 2026)

The owner asked, 8 Dec 2026: *"Fill the smaller gaps then complete planned
still missing the. What doesn't work do internet research and learn how to
make them work .... And the ask button in bottom navbar needs improvement it
may open an chat window with chat history with cool animations matching the
app theme and make sure everything works super cool and awesome.... And is
efficient we only drain the power when it's needed no extra processing"*.

Three passes ran that day: a map of the code, web research on the broken
items, and web research on power and chat UX. The plan built on them is
`docs/plans/2026-12-08-frugal-first-ask-as-a-chat.md`. Pages were read on
8 Dec 2026; "undated" means the page shows no date; "(inference)" marks
reasoning, not a source.

## 1. Where Saekhi spends power (from the code, 8 Dec)

**The background is lean.** There is no WorkManager, JobScheduler, wakelock,
location updates, sensor listener or ContentObserver. Alarms are set only for
reminders (`Nudges.kt`): at most 56 over seven days, a 10-minute window, and
exact only for a time the reader set, with the grant. The browser link listens
only while the app is in front (`core/link.dart`). The Scroll check is
inexact and does not wake the phone (`ScrollWatch.kt`). MovingLight is off by
default.

**The foreground pays:**
- **Refresh.** `_reread` makes about 55 core calls synchronously on the UI
  isolate (`view.dart:1391-1615`): 44.75 ms median on the build host. It runs
  after every write, after `sense()`, link calls, party sync and refits. There
  is no `Isolate` anywhere in `app/lib`.
- **Resume.** `sense()` runs twice on every resume (`view.dart:800`, then
  `_lendAgain` at 809). Each pass reads Health Connect, usage, the calendar
  (up to 300 rows) and the clipboard.
- **Refits.** They replay the whole log on the UI isolate on every lifecycle
  change that isn't a resume (`view.dart:843-907`).
- **Today's timer.** A `Timer.periodic(1 min)` rebuilds the whole of
  `YourDay` (`your_day.dart:170-176`). It is never paused: `TickerMode` does
  not stop a `Timer`.
- **Sleep API.** It is re-subscribed on every resume (`SleepSensing.kt`).
- **The FFI handle.** It is a raw `*mut Brain` with no lock
  (`crates/ffi/src/lib.rs:104, 282`). Moving work off the UI thread therefore
  means one isolate that owns the handle and serialises every call.

## 2. Flutter and Android power rules (web)

**Flutter**
- **Frames only happen when asked for.** The performance overlay "is only
  updated when your application paints, so if it's idle the graph stops
  moving" (docs.flutter.dev/perf/ui-performance, updated 2026-11-20). That is
  the idle test.
- **What keeps it drawing.** Any running `Ticker`, a `repeat()` controller,
  an indeterminate spinner, and animations inside `Offstage` ("Animations
  continue to run in offstage children", api.flutter.dev Offstage).
- **The cursor.** It blinks with a 500 ms `Timer`, so a focused field costs
  about 2 frames a second. `cursorOpacityAnimates` makes it a continuous
  animation (Flutter `editable_text.dart`; issue #131357).
- **Since Flutter 3.29, Dart UI runs on Android's main thread**
  (docs.flutter.dev/release/breaking-changes/macos-windows-merged-threads,
  2026-05-05). A long synchronous FFI call blocks drawing and the platform
  thread together (inference).
- **Isolates.** Use `Isolate.run` for one-off work and a long-lived isolate
  for repeated work (docs.flutter.dev/perf/isolates, 2026-11-23).
- **Budget.** Under 8 ms a frame at 120 Hz. Avoid `Opacity` in animations,
  clips during animation, and `saveLayer`. `BackdropFilter` blur is expensive
  (docs.flutter.dev/perf/best-practices, 2026-11-23).

**Android**
- **App Standby buckets** (developer.android.com/topic/performance/power/power-details):
  active, working set (10 alarms an hour), frequent (2 an hour), rare (1 an
  hour, no network), restricted. An app with a home-screen widget is exempt
  from restricted.
- **Doze.** While-idle alarms fire at most once per 9 minutes per app.
- **Exact alarms.** `SCHEDULE_EXACT_ALARM` is denied by default on Android 14+
  for new installs; `USE_EXACT_ALARM` is for alarm-clock and calendar apps
  only. Inexact alarms fire within an hour; the minimum `setWindow` is
  10 minutes.
- **Widgets.** `updatePeriodMillis` is at least 30 minutes; 0 means updates
  come from the app on demand.
- **Health Connect.** Background reads need `READ_HEALTH_DATA_IN_BACKGROUND`.
  Rate limits are unpublished, so prefer the changes API.
- **The Sleep API** is designed to be low power (Android Developers blog,
  25 Feb 2021).
- **Play vitals.** Non-exempt partial wake locks totalling 2 h in 24 h, in
  more than 5% of sessions over 28 days, bring a store-listing warning since
  1 Mar 2026 (android-developers.googleblog.com/2026/03/battery-technical-quality-enforcement.html).
- **Measuring.**
  - Power Profiler rails need a Pixel 6 or later (developer.android.com/studio/profile/power-profiler).
  - Perfetto `android.power` at `battery_poll_ms: 250`; USB charging distorts
    the reading.
  - Battery Historian is unmaintained.
  - `dumpsys batterystats --reset` still works.
- **SpeechRecognizer** is "not intended to be used for continuous
  recognition"; call `destroy()` afterwards.
- **NNAPI** is deprecated in Android 15; the LiteRT `CompiledModel` GPU path
  replaces it (Google Developers blog, 28 Oct 2026).

## 3. A chat with history (web)

- **ChatGPT.** History in a sidebar, newest first. Search covers titles and
  message text. Delete can't be undone; archive hides (help.openai.com
  20001723, 10056348).
- **Claude.** Long-press to rename or delete. Deleted chats leave history at
  once and the back end within 30 days (support.claude.com 8230524).
- **Gemini.** A "Recent" panel with pin, rename and delete (support.google.com/gemini/answer/13666746).
- **No company documents its message animations**, streaming render or
  keyboard handling.
- **Flutter AI Toolkit** (docs.flutter.dev/ai/ai-toolkit/user-experience,
  2026-09-29): the mic shows only when the field is empty; + attachments sit
  left of the field; long-press copies a message.
- **Motion.**
  - Apple, WWDC18 *Designing Fluid Interfaces*: interruptible, velocity
    handed to the spring, 100% damping for a tap, 80% for a fling.
  - Apple, WWDC23 springs: bounce 0 by default, 0.15 brisk.
  - Material container transform: 300 ms open, 250 ms close.
  - `OpenContainer` and `Hero` need a Navigator, so Saekhi's shell builds the
    transform by hand in its Stack.
  - `AnimatedList` inserts over 300 ms.
- **Accessibility.**
  - Android 16 deprecates `announceForAccessibility`. Use
    `Semantics(liveRegion: true)` on the completed reply only, never on
    streaming text.
  - Targets at least 48 dp.
- **Storage.** Page with keyset queries, not OFFSET (sqlite.org/rowvalue).
  With an append-only log, real deletion needs tombstones and compaction, or
  per-item keys (inference).

## 4. Play Protect's India block (web)

- **The official list has four triggers** for an app from an
  internet-sideloading source (browser, chat app, file manager): `RECEIVE_SMS`,
  `READ_SMS`, a notification listener and an accessibility service
  (developers.google.com/android/play-protect/warning-dev-guidance, undated;
  blog.google India post, 3 Oct 2024). `SEND_SMS`, `PACKAGE_USAGE_STATS` and
  the voice-interaction/assist role are not on it.
- **Three open-source apps removed `SEND_SMS` to clear the block:**
  chemrob-dj #6 (28 Sep 2026), Asha #17 (23 Oct), apna #3 (18 Nov). None
  confirms the result on a phone.
- **The list is checked against the merged manifest.** A plugin can add a
  trigger, so check the built APK with aapt2.
- **Routes the block does not reach:**
  - Play internal testing and internal app sharing: installed by the Play
    Store.
  - `adb install`: not documented, but reported working.
- **Internal testing.** Up to 100 testers, no prerequisites, "might not be
  subject to standard Play policy or security reviews"
  (support.google.com/googleplay/android-developer/answer/9845334).
- **Personal account.** US$25. Accounts made after 13 Nov 2023 need 12
  testers for 14 days before production (answer/14151465, still there on
  8 Dec 2026).
- **Developer verification.**
  - Enforced since 30 Sep 2026 in Brazil, Indonesia, Singapore and Thailand.
  - Global from January 2027, then all countries over months
    (developer.android.com/blog/posts/android-developer-verification-2027,
    19 Nov 2026).
  - Unregistered apps still install by adb or by an "advanced flow" with a
    one-day wait.
  - Play Console accounts are registered automatically.

## 5. Hindi and Hinglish speech on the phone (web)

| Option | Size | Hindi WER | Licence |
|---|---|---|---|
| AI4Bharat IndicConformer, Hindi model | 120M params (int8 about 120 MB, estimate) | 13.2 on Vaani for the 600M multilingual model | MIT, gated |
| sherpa-onnx (engine) | n/a | n/a | Apache-2.0 |
| whisper-hindi-small (vasista22) | about 466 MiB fp16 | 9.0 FLEURS, 14.1 Common Voice (self-reported) | Apache-2.0 |
| Vosk small-hi | 42 MB | 20.9 to 24.7 | Apache-2.0 |
| ML Kit GenAI speech | 0 in app | none published | alpha; basic mode lists hi-IN beta |
| Android on-device SpeechRecognizer | 0 in app | none published | system; switches language per chunk, not per word |
| Sarvam Saaras (cloud) | n/a | none for v4 | ruled out: audio leaves the phone |

- **sherpa-onnx** runs on Android and has a Flutter package (`sherpa_onnx`
  2.0.3) and a C API.
- **No phone-sized model publishes a Hinglish score.**
- **Recommended:** sherpa-onnx with the Hindi IndicConformer (int8). Test
  first, on a mid-range phone with real Hinglish clips, whether it loads and
  runs in real time.

## 6. A home for the 290 MB model file (web)

- **Cloudflare R2.** Free tier is 10 GB-month, egress free. `r2.dev` is
  rate-limited, so production needs a custom domain
  (developers.cloudflare.com/r2/pricing, /r2/buckets/public-buckets).
- **GitHub Releases.** Under 2 GiB a file, no bandwidth limit; a public repo
  for downloads without a token.
- **Gemma terms** (gemma.ai/resources/terms, 1 Apr 2026) apply wherever the
  file sits: pass the restrictions on, mark the file as modified, ship a
  NOTICE.
- **Play for On-device AI** (beta): packs up to 1.5 GB; a sideloaded install
  is asked to update from Play.
- **Gemini Nano.** The Prompt API is beta (`genai-prompt:1.0.0-beta5`),
  foreground only, with per-app quotas. Unlocked bootloaders are not
  supported.

## 7. The `saekhi` Cloudflare check (web)

- **Worker Previews** (since 22 Sep 2026): non-production branches run
  `wrangler preview`. That needs Wrangler 4.135.0+ and a `previews` block;
  previews don't inherit bindings
  (developers.cloudflare.com/changelog/post/2026-09-22-worker-previews/;
  /workers/ci-cd/builds/build-branches/, 8 Nov 2026).
- **cloudflare/developer-platform#75.** A hidden per-branch `wrangler preview`
  trigger fails with "missing a `previews` block". The workaround is to turn
  previews off.
- **None of the five `wrangler.jsonc` files here has a `previews` block.**
- **The fix:** untick *Enable Preview Builds* in the Worker's build settings,
  or add a `previews` block with a staging D1. Confirm in the build log first.
