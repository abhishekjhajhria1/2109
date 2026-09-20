# ADR-0078: The iOS half, and the one surface nobody chooses to open

- **Status:** Accepted — the seven iOS channels are written and in the Xcode
  target; the Android widget is built and packaged; the iOS widget's sources
  exist and its **target has to be made on a Mac**. None of it has been
  compiled: there is no Mac here yet
- **Date:** 2026-09-20
- **Deciders:** the user — *"do write code for ios will compile it when i'll have
  the macbook"*, and *"add widgets for both ios and android"*
- **Builds on:** [ADR-0027](0027-perception-at-the-edge.md) (perception at the
  edge), [ADR-0074](0074-capture-has-a-place-and-a-claim.md) (the claim on the
  microphone), [ADR-0076](0076-capture-from-outside-the-app.md) (capture from
  outside the app), [ADR-0035] (escalation is of specificity, never of volume)

## Context

### Why there was no iOS code, when this is a Flutter app

Worth answering plainly, because it is the obvious question and the obvious
answer is wrong. **Flutter has built the iOS app all along.** `app/ios/` is a
real Xcode project, the Rust core links into it through `-force_load` in both
xcconfigs, and every one of the sixty-odd Dart files — every screen, the sky,
the atlas, the review queue, the whole design system — compiles and runs on iOS
unchanged. `run-on-ios.md` records it being run on 13 Sep 2026.

What Flutter does *not* give you is the part that is not Flutter. Seven things
in this app are platform capabilities reached through a `MethodChannel`, and a
`MethodChannel` is a telephone line with nobody on the other end until somebody
writes the other end:

| Channel | Android | iOS, before today |
|---|---|---|
| `constellation/voice` | `Speech.kt` | nothing |
| `constellation/ears` | `Ears.kt` | nothing |
| `constellation/shot` | `MainActivity.kt` | nothing |
| `constellation/secrets` | `Secrets.kt` | nothing |
| `constellation/rest` | `Rest.kt` | nothing |
| `constellation/opening` | `MainActivity.kt`, `Capturing.kt` | nothing |
| `constellation/glance` | — | — |

And the failure was invisible, which is the part worth recording. Every Dart
caller already catches `MissingPluginException` and draws the absence, exactly
as designed — so on iOS the app **launched, worked, and was quietly missing
five features**, with no error, no crash and nothing in a log. A reader would
have concluded the app simply had no voice.

### The surface nobody chooses to open

A widget is the smallest thing this product can be and the only one a person
sees **without deciding to**. Every other screen is opened. A home screen is
just there, forty times a day.

That inverts the usual reasoning about what to put on one. The industry answer
is a streak, a ring, a countdown, a percentage — precisely the things this
product has refused everywhere else (ADR-0035), and precisely the things that
get worse the more often they are seen.

## Decision

### 1. iOS gets the same seven channels, and one of them is genuinely better

Each Swift file is the twin of its Kotlin file, answers the same methods, sends
the same callbacks, and decides nothing. Three are worth writing down:

**`Ears.swift` downloads no model, and that is not a shortcut.** Android needs
one because its on-device recogniser is built for live dictation and has no
supported API for a finished audio file — so the Android side fetches a Whisper
model, checks it against a SHA-256 it knew before asking, and runs it locally.
iOS has `SFSpeechURLRecognitionRequest`, which takes a file, and
`requiresOnDeviceRecognition`, which makes *the audio never leaves the phone* a
promise rather than a preference. The same guarantee, with nothing downloaded.

The channel keeps Android's shape anyway — `model` answers present, `fetch`
succeeds at once — because the alternative is a platform check in `ears.dart`,
and **a surface that knows which platform it is on is a surface that will
eventually be wrong about one of them**. What the reader sees is a sheet that
never mentions a download.

**`Rest.swift` cannot answer whether it was allowed.** HealthKit refuses to say:
`authorizationStatus(for:)` answers only about writing, and for reads it always
returns `.notDetermined`, deliberately — telling an app "you may not read sleep"
is itself telling it the person has sleep data. So `granted` is answered the
only honest way left: ask for the nights and say yes if any came back. A reader
who granted it and has no sleep recorded reads as not granted, which produces
the same outcome — no findings — and is the cost of Apple's design rather than
of ours.

**`Opening.swift` answers `tileOfferable: false`, permanently.** Android can
*ask* to have its Quick Settings tile added (`requestAddTileService`). iOS has
Control Center controls and **no API by which an app can ask for one**; the
reader adds it from Control Center's own edit screen or not at all. So the row
that would offer it is never drawn, and the test that pins this — *a phone that
cannot hold a tile is offered none* — covers iOS unchanged.

### 2. Every opening lands in `SceneDelegate`, not `AppDelegate`

This is the iOS trap most likely to cost an afternoon. In a scene-based app —
which this is, because `Info.plist` carries a `UIApplicationSceneManifest` —
`application(_:open:options:)` and `application(_:performActionFor:)` are
**never called**. An implementation put in `AppDelegate` looks right, compiles,
and silently never runs.

`Channels.swift` exists because of this: the channels are built when the engine
starts (`AppDelegate`) and the things that arrive through them arrive somewhere
else (`SceneDelegate`). Two owners, one set of handlers.

### 3. The widget shows the sentence and the size of the work, and nothing else

The payload is five fields and the specification is the list of what is absent:

| Not sent | Because |
|---|---|
| Any streak or run of days | The whole product refuses these |
| A countdown to an exam | A number that only ever gets worse |
| A percentage, a score, a rank | A claim about a person, on a lock screen |
| Anything about anybody else | There is nobody else on this surface |
| The name of what is due | A lock screen is read over shoulders |

What is sent — `headline`, `due`, `minutes`, `waiting` — is what is already on
the app's own first screen, said in the same words. A widget that spoke
differently from the app would be a second vocabulary for one product. And both
numbers go **down** as the work is done, which is the opposite of what a home
screen usually counts.

`glance_test.dart` names every permitted key, so a sixth has to be argued for in
that file before it can exist.

### 4. It draws a copy, and a copy older than a day is not repeated

The widget never asks the core. Replaying an op log is not a thing to do in a
widget's runtime, and on iOS the core is linked into the *app* binary and is not
in the extension's process at all.

So the app pushes: every reread of the core hands over what is true. Past 24
hours the widget stops repeating it and shows its name — **yesterday's numbers
are not stale, they are wrong**, and nobody re-checks a widget.

### 5. Pushing is rate-limited in Dart, because WidgetKit's budget is silent

`reloadAllTimelines` is a request. WidgetKit gives an app a daily budget and
quietly stops honouring them past it. A core reread happens on every review,
every capture and every triage, so an app that asked each time would spend the
budget in an afternoon and then show a stale widget until midnight, with nothing
failing anywhere.

`Glance.show` compares the payload — **without the timestamp**, which changes
every call by construction — and sends nothing when the day has not changed.

### 6. Android's widget is pushed too, with `updatePeriodMillis="0"`

Not an oversight. A period would wake the launcher on its own schedule to redraw
a copy that only changes when the app changes it, and Android will not honour a
period under thirty minutes anyway — so it buys a wake-up cycle for nothing.

## Consequences

- **Nothing iOS has been compiled.** There is no Mac in this repository's
  history since the channels were written. Expect the first build to be a
  debugging session: `run-on-ios.md` now carries the four steps for the widget
  target and the App Group, which is the one thing that fails silently.
- The App Group string appears in exactly three places and must be identical in
  all three. A mismatch makes `UserDefaults(suiteName:)` nil, every write go
  nowhere, and the widget show its empty state forever — with nothing failing.
- 8 new Dart tests, all three mutations caught.
- The Android widget is packaged and **has never been placed on a home screen**.

## Revisit when

- The first iOS build happens. Several of the decisions above are reasoned from
  documentation rather than from a device, and the Ears file in particular makes
  a claim — on-device transcription of a finished file — that deserves being
  checked against a real recording of a real room before it is believed.
- Someone wants a second widget. The rule to hold is the one in §3: a new field
  has to be argued for in `glance_test.dart` before it exists.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
