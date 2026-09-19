# ADR-0075: Built for phones launched from 2023 — 64-bit only, Android 13, and a notice that can actually be seen

- **Status:** Accepted — built and measured on Android. The iOS half of the
  audience decision is **not** built
- **Date:** 2026-09-18
- **Deciders:** the user — *"consider that most of our users have android and
  iphones launched in or after 2023"*
- **Builds on:** [ADR-0073](0073-health-data-is-an-argument-and-never-an-op.md)
  (which raised minSdk to 26),
  [ADR-0074](0074-capture-has-a-place-and-a-claim.md) (the foreground service
  whose notice this makes visible)

## Context

The floor had been set twice by accident — Flutter's default of 24, then 26
because Health Connect demanded it — and never by a decision about who this is
for. The user named the audience: **phones launched in or after 2023.**

Auditing against that floor turned up one latent crash, one invisible
permission, and four dead compatibility branches. It also turned up two
non-problems worth recording as non-problems, because both look alarming and
cost nothing.

## Decision

### 1. `minSdk` 26 → 33

Android 13, which is what a phone launched in 2023 shipped with.

**Not 34**, which was tempting: from Android 14 Health Connect is part of the
platform rather than a separate app, and `Rest.kt`'s `absent` and `needs-update`
branches could go. But a phone launched early in 2023 shipped with 13, and
dropping those readers to delete two branches would be trading people for
tidiness.

The honest accounting is that 33 buys **very little on its own** — four dead
branches, listed below. It is the right floor because it describes the audience,
not because it unlocks capability.

### 2. Sixty-four bit only, and the crash that was hiding there

`jniLibs/armeabi-v7a/` is deleted and the ABI is excluded at packaging.

The reason is not size. **The Whisper artifact ships `arm64-v8a` and nothing
else**, so a 32-bit phone could install the app, reach `Whisper.loadModel`, and
take an `UnsatisfiedLinkError` — which is an `Error`, not an `Exception`, and
the handler beside it caught `Exception`. An uncaught crash, on a device class
we do not build for, on a code path that had never been run.

That handler now catches `Throwable` and rethrows `CancellationException`,
because the next missing native library will fail exactly the same way.

**The mechanism matters and the obvious one is wrong.** `ndk.abiFilters` was
tried first and failed twice over:

- It did not remove the ABI. The Flutter plugin packages the engine for every
  platform it was asked to build, so the APK still carried 38 MB of
  `armeabi-v7a` engine and ML Kit — and **no `libbrain.so`**, because that one
  is ours and the filter did apply to it. Strictly worse than shipping 32-bit
  properly: the app would have installed and died reaching for the core.
- It breaks the shipping build. `--split-per-abi` sets `splits.abi`, and AGP
  refuses both: *"Conflicting configuration … in ndk abiFilters cannot be
  present when splits abi filters are set."*

A `packaging.jniLibs.excludes` rule has neither problem, and was measured to
work: the app bundle contains `arm64-v8a` and `x86_64` and no 32-bit code, so
Play refuses the install on a 32-bit device rather than serving a crash.

**One hazard survives and could not be closed from the build file.**
`--split-per-abi` still emits a 4 MB `app-armeabi-v7a-release.apk` with no
native libraries at all. A hand-written `splits { abi { reset(); include(…) } }`
does not hold — the Flutter plugin configures `splits.abi` itself and wins. It
is written up in `docs/runbooks/build-for-mobile.md` with a skull next to it,
and the recommendation is `--target-platform android-arm64` instead.

### 3. The recording notice is asked for, because it is not guaranteed

ADR-0074 claimed the platform would not let the recording service run without a
visible notice. **That was wrong.** From Android 13 a foreground service runs
perfectly well without `POST_NOTIFICATIONS` — its notice is simply not posted —
and minSdk 33 makes that every reader rather than an edge case.

So the recorder asks for the notification permission **alongside the microphone,
at the first tap on *Start recording***, never at launch, in one run of dialogs.
A refusal is a worse recording rather than no recording, and the sheet says so
in words, naming the platform's own microphone indicator as the thing still
worth looking for.

This app posts nothing else, ever. There are no reminders and no re-engagement,
which is what makes asking for this permission defensible at all.

### 4. Four dead branches, deleted rather than left to rot

| Where | Was | Now |
|---|---|---|
| `Speech.kt` | `createOnDeviceSpeechRecognizer` above API 31, else the networked one | Always on-device — a **guarantee** the audio never leaves the phone, not the request `EXTRA_PREFER_OFFLINE` makes |
| `Speech.kt` | Syllabus biasing only above API 33 | Always. *Thevenin* comes back as itself for everybody rather than for the lucky |
| `Secrets.kt` | A `plain:` fallback below API 23 | Gone, read path included — it was already unreachable at minSdk 26, so no phone can hold such a value |
| `Listening.kt` | `FOREGROUND_SERVICE_TYPE_MICROPHONE` above API 29 | Always |

The `plain:` *read* was deleted too, deliberately. A read path for unencrypted
secrets is the kind of thing that gets used again by accident.

### 5. Two non-problems, recorded so nobody re-investigates

- **16 KB page sizes are already fine.** Verified by reading the ELF program
  headers: `libbrain.so` (arm64), `libwhisper.so` and `libc++_shared.so` all
  have `p_align = 0x4000` on every `PT_LOAD` segment. Only the 32-bit slice was
  4 KB, and it is gone.
- **The Play target API is current.** Flutter 3.44.6 resolves `compileSdk` and
  `targetSdk` to 36 and the NDK to 28.2, so nothing is owed there.

## Consequences

- A 32-bit phone can no longer install the app. That is the point.
- One crash path removed, and a second class of the same crash made survivable.
- A reader who refuses notifications is told what that costs them, instead of
  recording into a void with nothing on screen.
- `POST_NOTIFICATIONS` is now in the manifest. It is the kind of permission that
  invites suspicion, so the manifest comment says in full what it is for and
  that nothing else is ever posted.
- The `--split-per-abi` hazard is a documented footgun rather than a fixed one,
  which is unsatisfying and honest.
- **None of this has run on a real device.** It compiles, it is linted, the
  APK and the bundle were built and their contents inspected byte by byte. The
  microphone, the notification and Health Connect are all still unexercised.

## Revisit when

- Flutter offers a supported way to declare supported ABIs in project config.
  Then the `--split-per-abi` footgun closes and the packaging exclusion can go.
- The iOS surface is picked up. The core already links there — `-force_load` in
  both xcconfigs, which is also what makes the old `keep.c` dead-stripping
  problem moot — but **none of the four platform channels exist in Swift**, and
  `Info.plist` has no microphone, speech or health usage descriptions. The
  audience decision argues for a deployment target of iOS 26 and for
  `SpeechAnalyzer` replacing both `SFSpeechRecognizer` and the Whisper download
  outright. All of it waits on an Apple account.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
