# Run the app on an Android emulator
**When:** you changed something in `app/` and need to see it working, or you are
about to call a surface done. **The three harnesses do not catch a dead tap** -
`ShellScope` was broken for every destination while `flutter analyze`,
`flutter test` and all 100 golden shots were green. Run it before you claim it
works.

**Time:** about five minutes the first time, one minute after.

**You need:** the Android SDK at `%LOCALAPPDATA%\Android\Sdk`, a JDK
(`JAVA_HOME` is already set to `C:\Users\jhajh\Java\jdk-21`), and an x86_64
system image. As of 3 Sep 2026 `android-35` and `android-36.1`
`google_apis_playstore/x86_64` are both installed, so **nothing needs
downloading**.

## Steps

1. **Make the AVD, once.** It is called `constellation` and it persists.

   ```
   %LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\bin\avdmanager.bat create avd \
     -n constellation -k "system-images;android-35;google_apis_playstore;x86_64" \
     -d pixel_7
   ```

   Answer `no` to the custom-hardware prompt. It prints two
   `Could not load devices from ... devices.xml` errors and **succeeds anyway** -
   it falls back to the built-in device list, which is where `pixel_7` comes
   from. Check with `avdmanager.bat list avd`.

2. **Boot it.** This process stays running; leave it alone.

   ```
   %LOCALAPPDATA%\Android\Sdk\emulator\emulator.exe -avd constellation \
     -no-snapshot-save -gpu auto -no-boot-anim
   ```

3. **Wait for boot to finish**, rather than for the window to appear. `adb` sees
   the device several seconds before Android is ready, and `flutter run` against
   a half-booted emulator fails in a way that looks like a build error:

   ```
   adb shell getprop sys.boot_completed     # "1" when it is ready
   ```

4. **Run.** The core is already compiled - `app/android/app/src/main/jniLibs/`
   holds `libbrain.so` for **two** ABIs since ADR-0075 (`arm64-v8a` and
   `x86_64`; the emulator uses the second).

   **Check it is the core you think it is first:**

   ```
   node tools/core-freshness.cjs
   ```

   Nothing rebuilds a `.so` for you, and on 20 Sep 2026 the committed one was
   seven days behind `crates/` and missing twenty exports `brain.dart` looks up
   by name - so the app could not start, while every other check was green.
   If it says STALE, do step 1 of `build-for-mobile.md` before anything else.

   ```
   cd app
   flutter run -d emulator-5554 --debug
   ```

   First Gradle build is about 30 seconds; after that about 8.

## Verify

The app opens on **What are you preparing for?** with the exams the content
bundle knows. Pick one, and Today should say how many cards are due with a
census under it. Open *Review*, reveal an answer, grade it - then check the log
actually grew:

```
adb shell run-as com.constellation.constellation cat files/ops.jsonl
```

One review writes **two** ops: a `card_created` for a card that existed only in
the content bundle, then the `card_reviewed`. That is expected - see
`known-traps.md`. Close the session and Today's census should have moved.

**Driving it without touching the mouse** - useful when checking a fix:

```
adb shell input tap <x> <y>              # coordinates are in device pixels
adb exec-out screencap -p > shot.png     # then look at the PNG
```

Look at the **pixels**, not just the screenshot. The review progress line drew
nothing at all for a day, at every value, and it is invisible in a screenshot
because a bar at zero progress and a bar that cannot draw look identical.

## If it goes wrong

- **`No ShellScope in scope` on a tap.** A destination is being built with a
  context above the shell. See `known-traps.md`; the fix is a `Builder`.
- **`Error connecting to the service protocol` after the APK installs.** The
  previous `flutter run` did not release its port. The app is installed and
  running - only the debugger failed to attach. Relaunch it with
  `adb shell am start -n com.constellation.constellation/.MainActivity`, or kill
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
