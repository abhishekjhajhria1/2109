# ADR-0160: The core measured on the phone, and every text read once

- **Status:** Accepted - 10 Nov 2026. Built the same day. Measured on a
  development machine against a generated year of ops; **not yet measured
  on a phone** - the app now carries the screen that does it.
- **Date:** 2026-11-10
- **Deciders:** the owner, with Claude. Their words, 10 Nov 2026: *"make
  core enough strong so it can can handle and process and compute things on
  mobile as much as it can without affecting users mobile experience and
  saekhi horizon serves what it have to do"*; and later the same day: *"put
  enough thoughts so app works flawlessly and extremely smooth"*.
- **Builds on:** ADR-0005 (no clock in the core), ADR-0019 (the boundary
  holds no logic), ADR-0063 and ADR-0064 (earlier cost work), ADR-0067
  (fold order), ADR-0147 and ADR-0149 (Saekhi Horizon), ADR-0159

## Context

Everything Saekhi works out, it works out on the phone, in the Rust core.
After every write the app re-reads every answer (about forty calls) on the
thread that draws the screen. Nothing had ever measured what that costs
once a reader has months of notes, kept pages and reviews behind them.
AGENTS.md says not to optimise before there is a measurement, so the first
thing built was the measurement.

## Decision

### 1. A meter in the boundary

Every answer crosses the FFI through one function, `answering`. It now
times each call (`crates/ffi/src/meter.rs`): how many times it ran, the
total, and the slowest run. `brain_costs` returns the table and
`brain_costs_reset` clears it; `open` is the replay.

The clock is in the boundary crate, **not the core**. Timings sit beside
the session on the handle, are never written to the log, and no answer is
computed from them, so ADR-0005 holds.

### 2. A year to measure against, and a test that does

- `cargo run -p brain-ffi --release --example year -- <path> 300` writes
  the log of a heavy student year through the phone's own write path:
  16,920 ops - four courses on a timetable, a skill, the gym, 400 cards
  reviewed 40 a day, a note most days, two things kept a day, a list.
- `app/test/cost_test.dart` opens the real app on that log, makes writes,
  and prints the meter plus what a whole refresh cost end to end.
- `example cost` prints the replay and one write of each kind.

### 3. What it found, and what was changed

One refresh on the year's log, on the development machine:

| | Before | After |
|---|---|---|
| A refresh (median of 5) | **347 ms** | **57 ms** |
| The same on two months of ops | - | 18 ms |
| Opening (the replay) | 115 ms | 115 ms |
| One write | 0.2 - 0.6 ms | the same |

Four causes, each the same mistake: **reading text again that had not
changed.**

- **Dates in kept pages** (`things`, 181 ms): every kept page was parsed
  for dates on every refresh. Now read once per page (`things::dates_in`).
- **Dates in notes** (`coming_up`, `found_dates`, the day, the calendar,
  the ward; about 9 ms each): every note tokenised on every ask. Now read
  once per note (`dates::found_in`).
- **Concepts named in notes** (`resurface` 45 ms, `source_counts` 17 ms):
  every note scanned against every phrase, once per concept asked about.
  Now read once per note.
- **Backlinks** (`notes`, 31 ms): each note's backlinks found by reading
  every other note's links - the square of the shelf. Now one pass
  (`Notes::all_backlinks`).
- **Intentions** (`ready_with`, 14 ms): only lines written in the last few
  days are offered, so a note not edited since then is no longer read.

### 4. The memo, and why it cannot go stale

`crates/core/src/memo.rs`: a reading is stored with a **fingerprint of the
text it was read from** (and the offset and anchor it was read with). A
different text has a different fingerprint, so an old reading is never
handed back for new words, and no op has to remember to clear anything.

It is not derived state in the sense of rule 2: it is a pure function's
result keyed by its whole input, it is never written anywhere, a clone of
a projection drops it, and a session that replays the log from nothing
gives the same answers as one whose memo is warm
(`a_warm_memo_answers_as_a_fresh_replay_does`).

### 5. A bug the work found: a kept page is dated from the day it was kept

A kept page's dates were read against *today*. A fee notice kept in
November saying *15 Nov* would, four months on, have been taken for next
November and offered as coming up - a year after it was due. They are now
read against the day the page was kept, as a note's lines are read against
the instant they were written (ADR-0111).

### 6. Speed on this phone

Settings › Your data shows what the meter measured on the phone in hand:
opening, the last refresh, the slowest refresh, the three slowest answers.
Nothing is sent anywhere. A screenshot of it from a real phone is the
measurement this ADR does not have.

### 7. What the phone does, and what Horizon is for

Restating `dec-ai-layers` with a rule that can be checked:

- **The phone works out everything that can be worked out from the log.**
  Planning, re-planning, dates, facts, reminders, attendance, practice,
  search, what to review - all in the core, offline, with no account.
- **Saekhi Horizon is asked only for words a model has to write** - an
  explanation in another way, a drafted reply, an answer in sentences from
  the reader's notes - and only when the reader asked. It is never asked
  for something the core can answer, and the core never waits on it.
- A new feature starts in the core. It goes to Horizon only when it cannot
  be done without a model, and that is written in its ADR.

## Not done, said plainly

- **The target is 20 ms on the development machine** (taken as five times
  faster than a cheap phone, for a tap answered inside 100 ms). It is met
  on two months of ops and **not on a year (57 ms)**. `cost_test.dart`
  holds a ceiling of 120 ms so the work is not undone.
- **The refresh still runs on the drawing thread.** Moving it to a second
  isolate behind a lock on the handle would take the cost off the screen
  entirely. It changes the app's one write path from synchronous to
  asynchronous, which five hundred tests rely on, so it is its own step.
- **An op out of time order rebuilds every projection** (ADR-0067), about
  the cost of a replay. The phone writes in order, so this is paid on a
  merge or an import, not on a tap.
- Nothing here was measured on a phone.
