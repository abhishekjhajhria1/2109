# The frost build: the approved screens, every feature in its place, a core that serves them

Started 9 Nov 2026, after the owner approved the drawn screens
(`dec-frost-light`, the design canvas at
https://claude.ai/artifact/7j9J4a7gd3W7MhsepMPN9H). Their words: *"Cool let's
start building it and let's not forget any other features that we have or we
intended to add pls add features from goated and other apps that we discussed
and make rust core equally intelligent so these features can be served"*.

**Read this before continuing the build in a new session.** Tick a box in the
same commit that does the work. ADR-0159 records the decisions.

## The rules this build keeps

- **Three doors to every feature** (the canvas's *Findable by design* board):
  a home on one of the four tabs, the moment it matters (Today, a
  notification), and Ask by name. Nothing reachable only by typing.
- **Every feature says what it did** in one line, and an empty place offers
  the one action that fills it.
- **The core decides; the screen draws.** Any rule, count, sentence or choice
  of time is Rust (AGENTS.md rule 3). A new answer is a wire DTO, an FFI
  export in `brain.h`, a Dart reader in `answers.dart`, and a test on each side.
- **Motion that holds up on a cheap phone**: the orbs are soft gradients moved
  by transforms on the display's own frame clock, the frost is painted over
  them (never a BackdropFilter sampling them each frame), and they stop for
  Reduce Motion, for the Moving light switch, and whenever a room or sheet
  covers them.

## Phase 1 - the look and the four tabs

- [x] Newsreader (headlines) and Geist (everything else) shipped as variable
      TTFs with their OFL licences; IBM Plex Mono kept for figures; `type.dart`,
      `pubspec.yaml`, `test/fonts.dart`.
- [x] Palettes: a base, five orb colours, the frost, a pane, a stronger pane
      and a rim, for light, Night and Dusk (`tokens.dart`).
- [x] `MovingLight` (`design/light.dart`): orbs + frost, one ticker, paused
      when covered, still under Reduce Motion or with the switch off.
- [x] The shell's ground is the moving light; rooms (Ask's old room, review,
      day one, settings, the Atlas) stand on their own still copy.
- [x] `Frost` panes and rows translucent over the light; sheets stay solid.
- [x] The bar: Ask, Today, Path, You (`Dest.ask`, `Dest.path`); Ask is a tab
      (`AskScreen` as a destination); Grow is Path. The app opens on Today.
- [x] Today loses the Ask box (with the Today rewrite in phase 3).
- [x] Settings › Look: Auto / Light / Night, and **Moving light** (a pref,
      like the theme - a look, not a fact about the reader, so not an op).

## Phase 2 - the core serves the new screens

- [x] **The week ahead** (`Session::week_ahead`, `brain_week_ahead`): seven
      days planned by the same planner as Today - each day's blocks by kind
      for a strip, what is due that day, and one sentence for the week ("A
      full Monday, then the quiz on Friday"). Today's Week toggle draws it.
- [x] **The day's arc**: the reader's own waking and bed times on the day
      DTO (from `rest::hours`), so Today draws the day from 7:00 to 11:30 with
      now on it and the day's blocks as points.
- [x] **Your things** (`Session::things`, `brain_things`): counts by kind
      (notes, screenshots and pictures, links and pages, PDFs and recordings,
      what is new) and **facts found across what was kept** - dates, fees,
      deadlines from kept screenshots and PDFs, each with its action (the rest
      of M33).
- [x] **Practice placed in the day** (Goated): the Coach's offer names the
      free time that fits - "25 minutes fit at 7:30, after the gym" - found by
      the core in the day's gaps inside waking hours, and the task it writes
      is placed there.
- [x] **A lesson counts as practice** (Goated): a video or Reel shared in or
      kept can be counted toward a skill - `Practised { lesson }`, a field the
      log already has - from the kept item and from the share review.
- [x] **Attendance said as a number to act on**: "go to the next 3 to be
      safe" from the core (check M51's answer first; add what is missing).
      (Already in the core: `safe_misses` and `to_recover` per course.)
- [x] **The running clock in a notification** (Goated): while a session
      runs, an ongoing notification shows the time and Stop, so practice is
      timed with the app closed.
- [x] **Each session's words as the skill's journal** (Goated): what was
      worked on and what is next, shown as a journal on the skill, with the
      lessons counted beside them.

## Phase 3 - every screen as drawn

- [x] Today: date, Day/Week, the core's sentence, the arc, the Now card, the
      review row, Ready for your go-ahead, Later today as a dotted timeline.
- [x] The week (Today › Week).
- [x] Ask as a tab: the last job, Try chips, the box above the bar (a
      pane of frost, so what scrolls behind it dims rather than stops).
- [x] Path: from where you are to where you're going, held / learning /
      ahead, review, slipping back, skills with heat squares, courses with
      attendance, the gym, Explore, Goals marked Coming.
- [x] You: Your things first (four counts that open the Desk, the dates
      found), the Desk, your week, studying with you, voice, extension,
      backup, settings.
- [x] Your things: kept on You itself - the counts and found dates above
      the Desk, whose search, notes and saved things were already there.
- [x] A skill: the clock, the next level and pace, 26 weeks of heat,
      achievements, sessions, lessons counted.
- [x] Review, day one and settings in the look (each a room on its own
      still light; checked in the camera's frames).

## Phase 4 - finished means checked

- [x] Rust: tests for every new answer; clippy, fmt; both `libbrain.so`
      rebuilt and stamped.
- [x] Flutter: analyze, tests, the two real-core walks extended to the new
      tabs, the camera redrawn.
- [x] ADR-0159, glossary, feature ledger, memory graph, this plan ticked.
- [x] Release APK for the owner (rebuilt 10 Nov with ADR-0160 and ADR-0161).

## Coming after this build (decided, not in it)

From Goated: photos and videos in the practice journal (a new op and a
schema step), screen time beside practice (needs a week of screen minutes
kept), skills on the Atlas. From
the plan: goals with a weekly check-in (M37), areas beyond exams and a daily
idea (M41), reminders by place (M39), saying what can wait (M36), a spending
log (M42), sign-in and connectors (M43), a letter from Saekhi and the voice
choice (M44). From Raven: jobs done inside Gmail and Drive (waits on
`q-gmail-route` and a model). Speech in Hindi and Hinglish (parked by the
owner).
