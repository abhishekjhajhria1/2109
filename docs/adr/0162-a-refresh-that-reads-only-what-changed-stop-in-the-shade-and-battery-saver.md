# ADR-0162: A refresh that reads only what changed, Stop in the shade, and battery saver

- **Status:** Accepted - 10 Nov 2026. Built the same day; tested with the
  real core on a host; a release APK built. **Not yet on a device.**
  Finishes three things earlier records left open: ADR-0160 §"Not done"
  (the refresh), and ADR-0159 §"Not done" (no *Stop* on the running clock,
  the light not stopping in battery saver).
- **Date:** 2026-11-10
- **Deciders:** the owner, with Claude. Their words, 10 Nov 2026: *"put
  enough thoughts so app works flawlessly and extremely smooth...let's use
  the best methods to do what we wanna do"*; then *"Continue and make
  everything work that we wanted to do and also update the guide and add
  tips about hosting training and making it all the things that saekhi
  horizon must do and build everything smartly... Ask me questions when
  needed"*.
- **Builds on:** ADR-0123 (a tap outside the app is recorded on the next
  open), ADR-0147 (Horizon's relay), ADR-0153 (practice), ADR-0159 (the
  running clock), ADR-0160 (the core measured), ADR-0161 (four backgrounds)

## Context

After every write the app asks the core for every answer again - about
forty of them - on the thread that draws (ADR-0160 calls this a *refresh*).
ADR-0160 cut the core's share six-fold and left two things undone: the 20 ms
target on a year of use, and the refresh still being on the drawing thread.

Measured again today on the same year's log (16,920 ops), before changing
anything: **72.7 ms** a refresh on this machine (it ran slower today than
the 57 ms ADR-0160 recorded; the numbers below compare like with like). The
meter says where it goes:

- **The core: about 40 ms**, spread over more than twenty answers. None
  is a hot spot any more - the largest is the week ahead at 6.7 ms, then
  the notes list at 4.2, Ward at 3.5, the note shelf at 2.9, and the rest
  between 0.2 and 2 ms each.
- **Reading the answers in Dart: about 30 ms.** Nearly as much as the core
  took to give them - turning JSON into thousands of objects, for answers
  that had mostly not changed.

## Decision

### 1. An answer that came back the same is not read again

`ReadOnce` (`app/lib/core/read_once.dart`) holds, per call, the last
answer's text and what it read as. A refresh hands each answer's JSON to
it; when the text is exactly what it was, the objects from last time are
handed back and nothing is parsed.

- **It cannot go stale**: the key is the whole text of the answer, never a
  guess at which write touches which answer. A different answer is a
  different text and is read afresh. This is ADR-0160's memo, one layer up.
- Ticking a task leaves the notes, the library, the map, the roadmap and
  most other answers word for word the same, so a refresh after a typical
  write parses a handful of answers instead of forty.
- **Measured: 72.7 ms to 50.0 ms** on the year's log, same machine, same
  hour. The Dart share went from about 30 ms to about 10.
- What it costs: each answer's last text stays in memory beside its
  objects - a few megabytes on a heavy year.
- The objects are now shared between one snapshot and the next, so they
  must never be changed in place. Nothing in `lib/` does; every in-place
  sort outside the parsers is on a fresh list.

### 2. *Stop* on the running practice clock

The notification ADR-0159 added has a **Stop** button
(`PracticeTimer.kt`, `PracticeStop`). It follows ADR-0123 exactly: the tap
writes one line to the inbox - the skill, when the session began, when it
was stopped - and the notification goes. Nothing is recorded there (rule
3). On the next open `core/inbox.dart` hands it to the core, which writes
`Practised` for the minutes **from the start to the tap, not to the moment
the app was opened**.

- Ended in the app first (kept or cancelled there), the tap writes
  nothing: `PracticeClock.endedHere`.
- A skill dropped since has nothing to keep a session against, and the tap
  is let go - the rule a task done elsewhere already follows.
- A later session of the same skill keeps running; only the session the
  tap names is ended.
- No op and no schema changed: `Practised` already existed.

### 3. Battery saver holds the moving light still

`Power.saving` (`shell/power.dart`, channel `constellation/power`) is the
phone's battery saver, **asked at launch and each time the app returns to
the front, never watched**. While it is on, the moving light does not
drift (`design/light.dart`). Nothing is recorded; no other background and
nothing else in the app changes.

### 4. Horizon's relay says so when its store refuses

Found while checking the hosting figures for the guide: Cloudflare's free
plan allows 1,000 KV writes a day and one a second to the same key, and the
relay writes two counters per answer. Past either limit the store throws,
and the Worker crashed with it. Now a store that will not answer is a 529
with *"Saekhi Horizon cannot take more right now. Try again in a little
while."*, and the model is not asked: **an answer that cannot be counted is
not given**, because the counters are what hold the bill. A report that
could not be kept is not called kept.

## Options considered for the refresh, and why not

| Option | Why not, today |
|---|---|
| **Run the refresh on a second isolate**, off the drawing thread | The right end state, and the only one that takes the pause away entirely. But every write in the app assumes the screen's answers are current the moment `act` returns - the app has 79 places that write this way - and the 513 tests pin that. Changing it turns a pause into screens that are briefly wrong, which is worse, and cannot be judged without a phone. It also needs a lock around the core's handle in the FFI |
| **Read each answer only when a screen asks for it** | A snapshot whose halves were read at different moments can disagree with itself, and a poisoned handle (ADR-0084) would surface inside a widget's build instead of where it is handled |
| **Track which write changes which answer**, and skip the rest in the core | A hand-kept list that is wrong silently: a stale screen, with nothing to say so |
| **More memos in the core** | No hot spot is left to aim at. The largest single answer is under a tenth of the refresh |

## Consequences

- A refresh on a heavy year is **50 ms** on this machine, from 347 ms two
  days ago. On two months of use it was already inside the 20 ms target.
- `cost_test.dart` still holds the ceiling; `read_once_test.dart` holds
  that an unchanged answer is the same object and a changed one is not.
- `practice_stop_test.dart` holds the five cases of §2 against the real
  core (skipped without a host build of it).

## Not done, said plainly

- **The refresh is still on the drawing thread**, and still above 20 ms on
  a year of use. A cheap phone may take three to five times these numbers.
- **None of this has been on a device.** *Stop* was compiled into the
  release APK and has not been tapped on a phone.
- A session stopped from the shade shows in the skill's hours **when
  Saekhi is next opened**, not before; it carries no line about what was
  worked on (the app's own *Stop* asks for one).
- The relay's whole-day counter is one KV key. Past a few thousand answers
  a day it should move off KV; nothing is near that.

## Revisit when

- *Speed on this phone* on a real phone with a real log shows a worst
  refresh above about 100 ms: then the second isolate is worth its risk,
  and is the next step.
- Horizon passes about 150 answers a day (Workers Paid), or a few thousand
  (the counter off KV).
