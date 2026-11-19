# ADR-0185: What fills your days - day one lets everyone in

- **Status:** Accepted - 18 Nov 2026. Built the same day: `DaysSaid`
  (schema 36), `started` from it in `crates/core/src/start.rs`, day one's
  first page in `app/lib/screens/begin.dart`, the answer changeable in
  Settings > Your rhythm, first steps and Path in a working person's words.
  Both phone cores rebuilt and stamped. **Not on a device.** Supersedes
  [ADR-0156](0156-day-one-questions-three-tabs-and-paper.md) §1 in part
  (the goal is no longer required).
- **Date:** 2026-11-18
- **Deciders:** the owner, with Claude. On 16 Nov 2026 the owner said
  *"let's not only keep this for students let's build it for managers
  working in any industry, let's also build it for other people"*
  (`dec-beyond-students`). Step 2 of the restructure drawing
  (https://claude.ai/artifact/P59BT8kKuA8YvFa8mU7DFs), which the owner
  answered on 18 Nov with *"Continue building"* (`q-restructure`).
- **Builds on:** ADR-0156 (day one asks), ADR-0176 (first steps), ADR-0184
  (step 1 of the same drawing).

## Context

Day one's first question was *What are you studying?*, and day one would
not end until the reader had named an exam, a course, a skill or a topic:
the core's `started` counted nothing else. A manager who opens Saekhi to
have their day planned could not get past page two without inventing
something to learn. The owner asked for Saekhi to serve working people too,
and the drawing proposed one first question that fits any day.

## Options considered

| Option | For | Against |
|---|---|---|
| Keep the goal required; add "I work" as a kind of goal | No schema change | A job is not a goal; the improving half would be faked to get in |
| Drop the requirement; `started` after any answer at all | No new op | Nothing records *who* the reader is, so no surface can choose its words, and "started" would mean "tapped anything" |
| **`DaysSaid { days }`: studying, working, both, something else - required, one tap** | Nobody is turned away; one fact every later step reads (the studying page, first steps, Path, and step 3's work hours); the reader's own answer, never inferred | A schema step |

## Decision

1. **`DaysSaid { days: Days }`** (schema 36, a widening): `studying`,
   `working`, `both` or `other`. The reader's own answer, the whole answer,
   superseding the last. Folded by the life projection; `Days::studies()`
   and `Days::works()` are what other code asks.
2. **`started` is true once `DaysSaid` exists**, or - for a reader from
   before it - once there is something to work towards, as before. A log
   from before schema 36 starts exactly as it did.
3. **Day one opens on *What fills your days?*** Four choices, one tap,
   written on the tap. It is the one required answer; "Something else" is
   always there, so it never turns anyone away. *What are you studying?*
   follows only for studying or both. The next page is optional for
   everyone: *What would you like to learn?* for those who study, *Anything
   you want to get better at?* for those who do not. Gym, sleep and the
   offer to learn the rest from the phone are unchanged. The count reads
   "1 of 5" or "1 of 4" as the pages do.
4. **The words that follow.** The first step that points at Path says
   *Pick something to get better at* to someone who does not study, and
   *Pick something to learn* otherwise (the core, `start::first_steps`).
   Path's empty state offers *Add a roadmap* - a career path or a subject -
   rather than an exam first. `brain_start_with` carries `days`.
5. **Changeable in Settings > Your rhythm** (*What fills your days*), as day
   one says. Found in Ask by typing "work", "job" or "studying".

## Consequences

- A working person gets in with one tap and is spoken to without exams.
- Tests: Rust - `started` for every answer with no goal, the old rule for
  logs without it, first steps' words, the wire builder and `start_with`
  (`what_fills_the_days_begins_the_app_with_no_goal`). Flutter -
  `begin_test.dart` (7), and the real-core walk as a working person
  (`walk_work_test.dart`, its own file: a second boot of the app in one
  test file draws a blank screen). The camera's `begin` frames redrawn.
- Both `libbrain.so` rebuilt and stamped; `expectedSchema` is 36. No WASM
  twin: the extension has no day one, and `life_op` builds the op as for
  every life op.
- **Not done, and next in the drawing:** work hours and a meeting block
  (step 3, waiting on `q-meeting-titles` and `q-work-day-catch`), people to
  get back to (step 4), Settings in rooms (step 5). The day plan still says
  "minutes of study" and Settings still says "Days you mean to work" for the
  study routine; those words move with step 3, when a working day has hours.

## Revisit when

- Testers who chose "Something else" turn out to be one group with a need
  of its own (a home, a job search) - then it earns its own answer.
- Step 3 needs work hours on day one; the working page joins here.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
