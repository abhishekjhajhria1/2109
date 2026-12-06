# ADR-0159: Frost over moving light, four tabs, and a core that serves the new screens

- **Status:** Accepted - 10 Nov 2026; **superseded in part by [ADR-0191](0191-one-look-at-launch-ask-as-a-key-tokens-in-the-core.md)** (6 Dec 2026: §2's four tabs now - Ask is a key; the faces and Frost screen by screen as each converts). Built 9-10 Nov 2026, **not yet on a
  device**: walked through the real app with the real core
  (`test/walk_test.dart`, `test/walk_exam_test.dart`), the camera redrawn
  whole, a release APK built. Supersedes in part ADR-0158 (the hour's light
  as Today's top, the landscape as the path's picture, the Ask box on Today)
  and ADR-0156 (three tabs).
- **Date:** 2026-11-10
- **Deciders:** the owner, with Claude. Their words, 9 Nov 2026: *"Well I
  definitely didn't liked the current Design let's decide theme and design
  first and let's include all the features that I have discussed"*; on the
  look: *"We'd like to keep it minimal but yet cool we may have moving obrs
  or spheres soft glowing in different colours in background below a frost
  glass surface on which we show sthing"*; on the bar: *"Ask , today, path ,
  you"*; and after the screens were drawn: *"Cool let's start building it and
  let's not forget any other features that we have or we intended to add pls
  add features from goated and other apps that we discussed and make rust
  core equally intelligent so these features can be served"*.
- **Builds on:** ADR-0103 (the day's plan), ADR-0111 (dates found in a
  note), ADR-0150 (Ask in the bar), ADR-0153 (practice), ADR-0157 (the
  go-ahead list), ADR-0158 (Today as a timeline)

## Context

The owner did not like the look ADR-0156 to 0158 arrived at, and asked for
the design to be decided before any more code, with every feature given a
place. Every screen was drawn first on a canvas (the link is in the memory
graph, `dec-frost-light`), with a feature map and a *Findable by design*
board, and approved. This ADR records what was then built.

Two apps the owner points to shaped the features. **Goated** (practice
tracking) places practice in the day, counts a lesson watched as practice,
keeps a clock running with the app closed, and shows each session's words
as a journal. **Raven** pairs one sourced schedule with work ready for a
go-ahead, which ADR-0157 already built.

## Decision

### 1. The look: moving light under frost

- The app's ground is **the moving light** (`design/light.dart`): five soft
  orbs of colour drifting on a 64-second turn behind one translucent fill,
  with everything on panes of frost above it.
- **It is cheap by construction.** Each orb is a radial gradient that is
  already soft, so the frost is one painted fill - never a `BackdropFilter`
  sampling the orbs each frame. One painter in one `RepaintBoundary`, ticked
  by an `AnimationController` on the display's own vsync. No timer.
- **It stops** when a room or a sheet covers it, when the reader turns
  *Moving light* off (Settings › Look), and under Reduce Motion. A room
  (review, day one, settings, the Atlas, Curious) stands on its own still
  arrangement of the same orbs.
- *Moving light* is a **pref, not an op**: it is how the app looks, like the
  theme, not a fact about the reader.
- `Frost` panes and `Panel`s are translucent with a rim; under high contrast
  they are solid. Sheets stay solid.
- **Type:** Newsreader for headlines, Geist for everything else, IBM Plex
  Mono for figures - variable fonts shipped with their OFL licences.

### 2. Four tabs: Ask, Today, Path, You

- Ask is the first tab and a destination, not a room; **the app opens on
  Today** whatever the bar's order. Grow is renamed Path.
- **Three doors to every feature**: a home on a tab, the moment it matters
  (Today or a notification), and Ask by name. Nothing is reachable only by
  typing.
- *Your things* is the first section of You, not a fifth tab: four counts
  that open the Desk, and the dates found in what was kept.

### 3. What the core now answers

Every rule, count, sentence and choice of time below is Rust (rule 3); each
is a wire DTO, an FFI export in `brain.h`, a reader in `answers.dart`, and a
test on each side. **No op and no schema changed** - every answer is derived
from ops the log already had.

| Answer | Where | What it says |
|---|---|---|
| The week ahead | `ahead.rs`, `Session::week_ahead`, `brain_week_ahead` | Seven days planned by the same planner as Today; each day's blocks by kind, what is due, a line for the day, and one sentence for the week - *"A full Monday, then the Chemistry quiz on Friday."* |
| The day's arc | `day.rs` (`Plan.wake`, `Plan.bed`) | The reader's own waking and bed times, so Today draws the day with now on it |
| Your things | `things.rs`, `Session::things`, `brain_things` | Counts by what a reader calls a thing, the dates still ahead found in notes and in every kept page the phone read, and what came in most recently |
| Practice placed in the day | `ready.rs` (`fit`, `said_time`) | The Coach's offer names the free time that fits, inside waking hours, and the task it writes is placed there |
| A skill's journal | `practice.rs` (`journal`) | Each session's words and the lessons counted, newest first |
| A lesson counts as practice | `Practised { lesson }`, a field the log already had | A kept video or page counted toward a skill, from the kept item |

Attendance as a number to act on was already in the core (`safe_misses`,
`to_recover`).

### 4. The running clock

While a practice session runs, an ongoing, silent notification shows the
elapsed time (`PracticeTimer.kt`, channel `constellation/practice`), so a
session is timed with the app closed. It reads nothing and records nothing;
the session is still written only when the reader stops it.

## Consequences

- The landscape (`PathPicture`) and the hour's wash are gone from Today and
  Path. Path opens on a plain horizon pane: held, ready to learn, ahead.
- The camera's 224 frames are redrawn. The light is held still for tests
  (`lightMayMove`), because a drift that never ends never lets
  `pumpAndSettle` settle; `light_test.dart` turns it on to prove it starts
  and stops when it should.
- Goals are drawn on Path as *Coming*; they are M37 and not in this build.

## Not done, said plainly

- **Not on a device.** The frame cost of the light on a cheap phone is
  argued above, not measured. Measuring it is the first thing to do on one.
- The canvas said the light also stops in **battery saver**. It does not
  yet: Flutter has no battery-saver signal without a channel.
- The running-clock notification has **no Stop action** yet - it opens the
  app, where the session is stopped. It was compiled into the release APK
  and not seen on a phone.
- From Goated, still ahead: photos and videos in the journal (a new op),
  screen time beside practice, skills on the Atlas.
