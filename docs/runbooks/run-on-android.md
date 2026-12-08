# Run the app on an Android emulator
**When:** you changed something in `app/` and need to see it working, or you are
about to call a surface done. **The three harnesses do not catch a dead tap** -
`ShellScope` was broken for every destination while `flutter analyze`,
`flutter test` and all 100 golden shots were green. Run it before you claim it
works.

**Time:** about ten minutes on a machine that has never done it, one minute
after. The first Gradle build is the long pole: **205 seconds** measured on an
M-series Mac on 21 Sep 2026, about 8 seconds every build after.

## The host decides the ABI, and getting it wrong is the whole afternoon

`app/android/app/src/main/jniLibs/` holds `libbrain.so` for **two** ABIs since
ADR-0075 - `arm64-v8a` and `x86_64`, 64-bit only. Which one the emulator uses is
decided by the *host CPU*, not by a preference:

| Host | Image ABI | Why |
|---|---|---|
| Apple Silicon Mac | `arm64-v8a` | the guest runs native; an `x86_64` image has to be emulated instruction by instruction |
| Intel Mac / Windows / Linux x86 | `x86_64` | same argument, other direction |

Both ABIs are committed, so either host works — but an `x86_64` AVD on Apple
Silicon is slow enough to look broken, and older emulator builds refuse to boot
one at all. **This file said `x86_64` unconditionally until 21 Sep 2026**,
because it was written on the Windows machine; that is the mistake this table
exists to stop.

---

## macOS, Apple Silicon

**You need:** the Android SDK at `~/Library/Android/sdk` (Android Studio puts it
there), a JDK 21, Flutter, and `node` for the freshness check
(`brew install node`). No Rust toolchain is needed to *run* the app - the `.so`
files are committed.

### 1. Point your shell at the SDK, once

A fresh macOS install leaves `ANDROID_HOME` unset and `adb`/`emulator` off the
`PATH`. Flutter finds the SDK on its own, so `flutter run` works without this
and every `adb` line in this repo's runbooks does not. Add to `~/.zshrc`:

```bash
export ANDROID_HOME="$HOME/Library/Android/sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
```

### 2. Install the pieces

```bash
sdkmanager --sdk_root="$ANDROID_HOME" \
  "cmdline-tools;latest" \
  "platform-tools" \
  "emulator" \
  "system-images;android-37.0;google_apis_playstore;arm64-v8a"
```

`android-37.0` is the newest image that is **not** a beta and **not** a
`ps16k` variant. Android 37.1 and 37.2 ship only `google_apis_ps16k` and
`google_apis_playstore_ps16k` on arm64 - 16 KB memory pages - which is a
deliberate thing to test against, not a default to pick by accident.
`minSdk` is 33 (`app/android/app/build.gradle.kts`), so anything from 33 up
runs.

> **The Homebrew `sdkmanager` trap.** If you installed
> `android-commandlinetools` from Homebrew, the `sdkmanager` and `avdmanager` on
> your `PATH` live in `/opt/homebrew/share/android-commandlinetools/` and
> resolve the SDK **relative to their own location** - so they manage a second,
> nearly empty SDK and cannot see anything in `~/Library/Android/sdk`. The
> symptom is `avdmanager` refusing an image you just watched download:
>
> ```
> Error: Package path is not valid. Valid system image paths are:
> null
> ```
>
> `--sdk_root` fixes `sdkmanager` but **`avdmanager create` has no such flag**.
> That is why `cmdline-tools;latest` is in the list above: install it into the
> real SDK and call the binaries by full path (step 3), or put
> `$ANDROID_HOME/cmdline-tools/latest/bin` *ahead* of Homebrew on your `PATH` as
> step 1 does.

You do not need to install CMake. The first Gradle build notices and fetches it
(`Install CMake 3.22.1` in the log), which is normal and not a misconfiguration.

### 3. Make the AVD, once. It is called `constellation` and it persists.

```bash
echo no | "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" create avd \
  -n constellation \
  -k "system-images;android-37.0;google_apis_playstore;arm64-v8a" \
  -d pixel_7
```

`no` answers the custom-hardware prompt. It prints `Auto-selecting single ABI
arm64-v8a` and succeeds. Unlike on Windows there are **no**
`Could not load devices from ... devices.xml` errors - if you see those you are
reading the Windows section's symptom on the wrong host. Check with
`avdmanager list avd`; the target reads
`Google Play (Google Inc.) / Android 17.0 ("CinnamonBun")`.

### 4. Boot it

```bash
emulator -avd constellation -no-snapshot-save -gpu auto -no-boot-anim &
```

Backgrounding it is fine; it stays running and you can ignore it.

### 5. Wait for boot to *finish*, not for the window to appear

`adb` sees the device several seconds before Android is ready, and
`flutter run` against a half-booted emulator fails in a way that looks like a
build error. Under a minute on this image:

```bash
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 2; done
adb shell getprop ro.product.cpu.abi     # expect arm64-v8a
```

### 6. Check the core is the core you think it is

```bash
node tools/core-freshness.cjs
```

Nothing rebuilds a `.so` for you, and on 20 Sep 2026 the committed one was seven
days behind `crates/` and missing twenty exports `brain.dart` looks up by name -
so the app could not start, while every other check was green. Expect
`5 compiled core(s), all built from these sources.` If it says STALE, do step 1
of `build-for-mobile.md` before anything else.

### 7. Run

```bash
cd app
flutter run -d emulator-5554 --debug
```

---

## Windows

**You need:** the Android SDK at `%LOCALAPPDATA%\Android\Sdk`, a JDK
(`JAVA_HOME` is already set to `C:\Users\jhajh\Java\jdk-21`), and an **x86_64**
system image. As of 3 Sep 2026 `android-35` and `android-36.1`
`google_apis_playstore/x86_64` are both installed, so nothing needs downloading.

```
%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\bin\avdmanager.bat create avd ^
  -n constellation -k "system-images;android-35;google_apis_playstore;x86_64" ^
  -d pixel_7

%LOCALAPPDATA%\Android\Sdk\emulator\emulator.exe -avd constellation ^
  -no-snapshot-save -gpu auto -no-boot-anim
```

**If it dies with `WHPX: Failed to setup partition, hr=80070005`** (access
denied) it is the machine, not the AVD: measured 29 Sep 2026 on this Windows 11
host, from a sandboxed shell, an unsandboxed one and a process started through
WMI alike, while `emulator-check accel` still said WHPX was "installed and
usable". Nothing in this repository fixes it. Reboot, and if it persists turn
*Windows Hypervisor Platform* off and on in *Turn Windows features on or off*
(admin). The `aehd` driver is installed but cannot run while Hyper-V is on.

Answer `no` to the custom-hardware prompt. It prints two
`Could not load devices from ... devices.xml` errors and **succeeds anyway** -
it falls back to the built-in device list, which is where `pixel_7` comes from.
Steps 5 to 7 above are the same, with `adb` from the SDK's `platform-tools`.

---

## Verify

The app opens on **What are you following?** with a search field over the
roadmaps the host's catalogue lists - **72** since 28 Sep 2026 (51 before the
UPSC, MBBS, engineering and careers bundles), grouped `EXAMS`, then `UPSC`,
`MEDICINE (MBBS)`, `ENGINEERING`, `CAREERS AND ROLES`, then
`LANGUAGES AND PLATFORMS`. An APK built without `BRAIN_CONTENT_URL` shows only
the seed's three. It does **not** say "What are you preparing for?" -
that was the wording before the roadmap surfaces landed, and this file claimed
it until 21 Sep 2026.

Tapping a row writes its `exam_chosen` op **immediately** - the row is the
choice, not the button. The row then reads `FOLLOWING`, the others switch from a
concept count to `40 SHARED`, and a `Start with 1 path` bar appears at the
bottom. Tap that and you get the consent sheet, **Let it learn from how you
study?**, whose two controls are `Allow` and `Not now` about 120 device pixels
apart - close enough that a scripted tap lands on the wrong one, which is worth
care because `Allow` writes an `observing_allowed` op and the log is
append-only. `Not now` is the honest default for a throwaway check.

Then Today: the constellation, `41 UNLIT`, a lead line
(*"Integers next: 38 concepts stand on it."*), a `NEXT` list, and
`Begin review · 10 CARDS · 5 MIN` over the Today/Path/Atlas/You bar.

Open *Review*, reveal an answer, grade it - then check the log actually grew:

```bash
adb shell run-as com.saekhi.app cat files/ops.jsonl
```

One review writes **two** ops: a `card_created` for a card that existed only in
the content bundle, then the `card_reviewed`. That is expected - see
`known-traps.md`. Close the session and Today's census should have moved.

**Driving it without touching the mouse** - useful when checking a fix:

```bash
adb shell input tap <x> <y>              # coordinates are in device pixels
adb exec-out screencap -p > shot.png     # then look at the PNG
```

A screenshot is 1080x2400 on this AVD, so if you are reading it scaled, multiply
before you tap. Look at the **pixels**, not just the screenshot: the review
progress line drew nothing at all for a day, at every value, and it is invisible
in a screenshot because a bar at zero progress and a bar that cannot draw look
identical.

For screens that no sequence of taps can reach, see
[`see-a-state-that-takes-days.md`](see-a-state-that-takes-days.md).

### Notes, found dates and the screen tile (ADR-0110 to 0112)

Written on 17-18 Oct 2026 without an emulator, so **this is the first run any
of it will get**:

1. **A note with a date.** Write a note: `Talk tomorrow 6 pm at Hall B`. Today
   gains a *Notes* band after *Waiting*. Open the note: *A date in this note*
   names it. Open that, tap *Add to calendar* - the phone's calendar app should
   open on a new event, filled in, an hour long, at Hall B - and *Remind me*
   should put a task on the day's list.
2. **The tile.** You → *Keep the screen* asks Android to add the tile. Open
   any other app showing a date, swipe down, tap the tile: Android's own
   prompt appears. *Start* should open Saekhi on the review of what was on
   screen, with no trace of the prompt in what was read; *Keep* writes the
   note, which opens on its dates.
3. **The assistant (ADR-0114).** You → *Make Saekhi your assistant* opens
   Android's setting; choose Saekhi. Open any app, hold the power button:
   Saekhi should open on the review of that screen's words, in reading order.
   Then open another app's voice input (a search box's microphone) and check
   it still hears you - `Hearing` passes speech through.
4. **Nothing left behind.** After the review:

   ```bash
   adb shell run-as com.saekhi.app ls cache/kept
   ```

   is empty. A file there means a frame outlived its reading (ADR-0112 §6).

### Handing an APK to a phone in India (7 Dec 2026)

Play Protect in India refuses to install an APK from a browser, a chat app
or a file manager when its manifest declares notification access, and the
whole app does (busy replies, ADR-0182). It refused the 7 Dec test APK too,
which still declared SEND_SMS, so since 8 Dec the test APK leaves that out
as well (texts Saekhi sends itself; a text you ask for opens written in
your own app). Build the test APK instead:

```bash
node tools/build-apk.cjs --no-message-watch
```

It lands as `app/build/app/outputs/flutter-apk/app-arm64-v8a-release-sideload.apk`:
everything but busy replies and texts Saekhi sends itself, checked with
`aapt2` to carry no listener and no SMS or accessibility permission.
Play Protect still warns about an app from an unknown developer; on the
warning, *More details* then *Install anyway*. If a phone still refuses,
Play Store › your picture › Play Protect › the gear › turn off *Scan apps
with Play Protect*, install, and turn it back on. The whole app reaches a
phone through Play internal testing (`docs/runbooks/ship-it.md`), or
`adb install` from a computer, which is not one of the sources Google's
announcement names (not tried here).

**If the test APK is still refused** (8 Dec 2026), the next suspect is
Saekhi as the phone's assistant - the voice interaction service behind a
long press of the power button (ADR-0114). Google does not name it, so it
is a guess; this build leaves it out alone, so the refusal that goes away
says which it was:

```bash
node tools/build-apk.cjs --no-assistant
```

It lands beside the first as `app-arm64-v8a-release-sideload-no-assistant.apk`,
checked with `aapt2` to carry no assistant as well. Settings then leaves
out *Make Saekhi your assistant*; voice typing elsewhere is untouched. Both
test APKs are signed with the environment's debug key (its keystore is
dated 12 Nov 2026, so very likely the same key every time), so each
installs over the last; a Play build cannot install over either
(`q-upload-key`).

**By USB, with no Play Protect in the way.** On the phone: Settings ›
About phone › tap *Build number* seven times; then Settings › System ›
Developer options › turn on *USB debugging*. On the computer, install
Google's *SDK Platform-Tools* (one zip, for Windows, macOS or Linux), plug
the phone in, allow the computer on the phone's prompt, and from the
folder the zip made:

```bash
adb devices
```

```bash
adb install -r app-arm64-v8a-release.apk
```

`adb devices` must list the phone as `device`, not `unauthorized` (then
answer the prompt on the phone). `-r` installs over the copy already
there and keeps its data. This route takes the **whole** APK, busy
replies included. Reported working; **not yet tried on the owner's
phone**.

**From 2027 every sideload asks more** (Google's developer verification,
announced 19 Nov 2026; enforced since 30 Sep 2026 in Brazil, Indonesia,
Singapore and Thailand, everywhere over 2027): an app from an unregistered
developer still installs by `adb`, or by an advanced flow with a one-day
wait. A Play Console account is registered automatically, which makes Play
internal testing the lasting route (`q-play-account`). See
`docs/memory/research/2026-12-08-power-chat-and-fixes.md` §4.

### Before the first Play upload (plan M04 and M07)

Each of these has passed every test in the repository and **none has run on
a phone**. Do them on the release build (`node tools/build-apk.cjs`), not a
debug one - R8 and the signing key are what differ.

1. **It is signed with your key.** `apksigner verify --print-certs
   app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` names your
   upload key, not `Android Debug`.
2. **It installs as `com.saekhi.app`** (ADR-0119) and launches. Long-press the
   icon: the three shortcuts open Say it, Record and Write.
3. **The tile from the lock screen.** Lock the phone, swipe down, tap *Keep
   the screen* (and *Capture*): the phone asks to unlock **first**, then
   Android's own prompt. Nothing may start over the keyguard.
4. **A shared link (ADR-0115).** Share a real article to Saekhi. Search a word
   from its body, not its title: the link is found. *Open the page* opens it.
5. **A reminder with a time (ADR-0116, ADR-0122).** Ask *remind me at 6 to
   call home*: a task appears, and at 6 the phone rings with it, the minute it
   was set for (or within ten minutes if *Alarms & reminders* is off).
6. **Backup and restore (ADR-0113).** `adb shell bmgr backupnow com.saekhi.app`,
   uninstall, reinstall, `adb shell bmgr restore com.saekhi.app`: the notes
   are back and the AI key is not.
7. **Health Connect (ADR-0174).** Settings → *Sleep*, *Steps* and *Workouts
   from your watch*: each asks Android only when turned on. With a watch
   that writes to Health Connect, a gym session of 30 minutes ticks the day
   in *Your week*; a walk does not.
8. **The assistant vs Circle to Search.** With Saekhi as the assistant, a long
   press of the power button opens Saekhi's review; on a phone with Circle to
   Search, a long press of the navigation handle still opens Google's.

## If it goes wrong

- **`Error: Package path is not valid ... null` from `avdmanager`.** You are
  running Homebrew's copy against Homebrew's empty SDK. See the trap in step 2.
- **The emulator is unusably slow, or will not boot.** Check the AVD's ABI
  against your host CPU in the table at the top. `adb shell getprop
  ro.product.cpu.abi` says what you actually got.
- **`No ShellScope in scope` on a tap.** A destination is being built with a
  context above the shell. See `known-traps.md`; the fix is a `Builder`.
- **`Error connecting to the service protocol` after the APK installs.** The
  previous `flutter run` did not release its port. The app is installed and
  running - only the debugger failed to attach. Relaunch it with
  `adb shell am start -n com.saekhi.app/com.constellation.constellation.MainActivity`, or kill
  the stale Dart VM and run again.
- **A dialog saying some system app "keeps stopping".** That is the emulator's
  own service (Bluetooth, usually), not this app. Dismiss it;
  `adb shell pm disable-user --user 0 com.android.bluetooth` stops it recurring.
- **The screen is grey.** Almost always a `num` cast on something from the core,
  or an unbounded height in a `Column`. See `known-traps.md`.
- **A schedule looks wrong after changing the core.** The `.so` files are built
  separately and nothing rebuilds them for you. `app/lib/core/brain.dart` holds
  `expectedSchema`, and the core holds `SCHEMA_VERSION`; if they disagree the
  app says so on launch rather than drawing a wrong number.
- **The microphone works and the transcript never arrives.** A bare emulator
  image has no *on-device* speech model, and from Android 12 the recogniser is
  `createOnDeviceSpeechRecognizer` deliberately (ADR-0051) — so it fails with
  `ERROR_LANGUAGE_UNAVAILABLE` and the app says "this phone has no offline
  speech model for your language". That is the honest answer rather than a bug:
  the permission was granted, the mic opened, and there was nothing to
  recognise with. **Voice has to be checked on a real phone**, or on an image
  with Google's speech services and a downloaded language.
- **The "Say it" row is missing.** `SpeechRecognizer.isRecognitionAvailable`
  answers false when the app cannot *see* a recogniser — Android 11 package
  visibility. The `<queries>` entry for `android.speech.RecognitionService` in
  the manifest is what fixes it, and its absence looks exactly like a phone
  with no recogniser.
