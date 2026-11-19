# ADR-0074: Capture has a place, a claim on the microphone, and a floor under the health store

- **Status:** Accepted — built: the foot, the sheet, the regrouping, the
  foreground service and the pre-gate. The service has **never run on a real
  phone**. **The capture key in Today's foot superseded by
  [ADR-0177](0177-today-says-what-to-do-next-and-names-the-ways-in.md)**
  (13 Nov 2026): four labelled *Add* buttons in the page; the sheet stays.
- **Date:** 2026-09-18
- **Deciders:** the user — *"design how these features should look, where the
  placement for these features should be, how they can be optimised for better
  work"*, and *"most people these days have latest androids so don't build it
  for older phones"*
- **Builds on:** [ADR-0054](0054-the-instrument-pass.md) (one filled object per
  screen), [ADR-0070](0070-your-own-key-and-the-core-never-holds-it.md),
  [ADR-0072](0072-the-recogniser-is-replaceable-and-the-syllabus-biases-it.md),
  [ADR-0073](0073-health-data-is-an-argument-and-never-an-op.md)

## Context

Three features landed in quick succession — the reader's own key, the room
recorder, and sleep — and each was wired in where it was easiest to wire in
rather than where it belonged. The result was a product whose positioning and
whose layout disagreed:

- **Capture was four taps and a scroll deep.** *Say it instead* and *Record the
  room* were the third and fourth rows of a ledger on You, below a sky portrait,
  a census, a held count and a share row. This is an app that calls itself a
  second brain, on the one device where speaking is faster than typing.
- **The assistant and sleep were filed under `Your browser`.** Not by argument;
  by being appended to the last heading that existed when they were written. A
  reader looking for either would never have looked there.
- **The recorder stopped when the screen did.** `AudioRecord` in a plain
  activity: from Android 9 the microphone returns **silence** once the app is no
  longer what is on screen — not an error, not a stop, a correctly-sized WAV of
  nothing — and from 14 the access is cut. Putting the phone down for a lecture
  is the main way that feature gets used.
- **Every reader woke Health Connect on every cold start**, including the ones
  whose logs could not possibly produce a finding, to be told `null`.

## Decision

### 1. Capture is a fixed corner, and never the loud thing

Today's foot holds **at most one fill and always one door**. The ink capsule is
the reader's own queue and draws only when there is one; the capture key sits at
the trailing edge, a ring in a squircle, at the **same size in the same place on
every kind of day**.

Two rules are doing the work, and they pull against each other on purpose:

- **Constant position beats prominence.** Capture is the one thing somebody does
  while thinking about something else, one-handed, mid-sentence. A control that
  moved or resized with the state of the queue would have to be hunted for at
  the exact moment a thought is being lost.
- **It may never become the fill.** A capture control that grew louder on a day
  with nothing due would be the app inventing work, which is precisely what
  Today's empty-queue sentence exists to refuse (ADR-0054). The app is never the
  one asking for a capture.

Tapping it opens **one sheet offering three ways in** — say it, record the room,
write it — rather than three keys at the foot. The reader arrives with a
thought, not with a decision about which of three tools they want, and asking
for that decision before the thought is safe is the wrong order.

### 2. Things are grouped by what they are

- **Sleep joins `Your rhythm`**, beside the record of kept days. Both are the
  same kind of statement: a fact about the reader's own life that the app then
  has to be honest about. They read as a pair.
- **The assistant gets `Your own AI`**, directly under `How it learns`. That
  section is everything the core works out from the log alone; this one is the
  honest admission of where that stops.
- **`Your browser` holds the browser.**

The assistant's section also **names its two doors**, because it is deliberately
not a chat box — it is offered on a concept and on a saved thing that has come
back as a task — and a feature with no front door needs its doors named, or a
reader sets up a key and never finds what they paid for.

### 3. Recording claims the microphone properly

A foreground service of type `microphone` (`Listening`) is started before the
first sample and stopped when the words exist or the take is thrown away. It
**records nothing itself** — `Ears` still owns the `AudioRecord` — so the
working case could not be broken by the change; what the service owns is the
claim and the notice.

It stays up through transcription, saying so in words: reading a long take is
minutes of CPU on a file that exists nowhere else, and a process killed half way
through loses it entirely.

The notice is not decoration. A recording nobody can see is what app stores
remove apps for, and the platform will not run this service without one.

### 4. A surface may refuse to ask a question whose answer cannot matter

`Rest.couldSayAnything(opCount)` — the health store is not woken until the log
holds `ENOUGH * 2` ops. A finding needs twenty reviews after short nights and
twenty after full ones, and a log cannot hold more reviews than it holds ops.

**This is a floor, not a copy of the gate.** The core still decides. A test in
`crates/core/src/rest.rs` pins the number the surface mirrors, so lowering
`ENOUGH` fails loudly rather than silently leaving readers unasked.

### 5. Android 8.0 stays the floor

The user settled it: *don't build it for older phones*. `minSdk = 26` is kept —
raised for Health Connect in ADR-0073 — and **not raised further**. Health
Connect and the microphone service both work there, so a higher floor would
exclude people for nothing. Newer-only APIs are branched on where they exist
(`FOREGROUND_SERVICE_TYPE_MICROPHONE`, Android 10).

## Consequences

- Saying a sentence out loud is **one tap from launch** instead of four taps and
  a scroll.
- Today now draws a foot on every day, so every list on it reserves that room.
- Two new permissions, `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_MICROPHONE`,
  both narrow and both explainable in one sentence at review.
- A reader recording a lecture gets a notification they cannot dismiss while it
  runs. That is the correct trade and it is also the law.
- A new reader's phone never opens Health Connect. The cost is one constant that
  has to stay in step with the core, and a test that makes that loud.
- **None of the Android half has run on real hardware.** No microphone and no
  health store here; everything below the channel is compiled, linted, and
  argued for, and nothing more.

## Revisit when

- Capture is wanted from the other three destinations, not only Today. The
  honest answer then is the shell, not four copies of the key.
- Transcription grows a progress signal. The recorder currently says *Reading
  it…* for as long as it takes, which is acceptable for a sentence and thin for
  a fifty-minute lecture.
- A second surface needs the spending the `AiCallMade` op already records.
  Nothing reads it back today.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
