# ADR-0156: Day one asks, three tabs, and paper with glass only on the bar

- **Status:** Accepted - 9 Nov 2026. §1 superseded in part by
  [ADR-0185](0185-what-fills-your-days.md) (18 Nov 2026): the goal is no
  longer required; *what fills your days* is. Built the same day: `SleepSet`
  (schema 27) and the reader's sleeping hours in the core
  (`crates/core/src/rest.rs`, `start.rs`), `brain_start_with`, the day-one
  questions (`app/lib/screens/begin.dart`), the bar as Today, Grow and You
  with the Ask box at Today's foot, panes and sheets as paper, neutral
  tiles. Supersedes [ADR-0155](0155-quieter-glass-and-places-found-in-ask.md)
  in part (soft tinted tiles; Ask as a tab), ADR-0152 in part (first light,
  frost) and ADR-0150 in part (Ask in the bar). Not yet on a device.
- **Date:** 2026-11-09
- **Deciders:** the owner, with Claude. Their words, 9 Nov 2026: *"Please make
  it minimal and cool a bit inspired from earlier design...redo the app
  architecture and feel keep it minimal easy to navigate through and super
  easy to understand and update the core we may start supporting user fully
  at day 1 as per his choice ... let's take inspiration from ravenphone the y
  combinator startup"*. Then, choosing: on day one, *"Ask them all certain
  questions what they are studying what they'd like to study when they'd like
  to gym do they sleep around a fixed time most of time or not if user skips
  questions other than users goals then detect users schedule"*; on the bar,
  *"Today, Grow, You + Ask box on Today (Recommended)"*; on the look, *"1,
  but more redo and change more other things"* (calm ink and paper, glass
  only on the bar).
- **Builds on:** ADR-0145 (exercise and courses), ADR-0153 (skills),
  ADR-0090 (topics of one's own), ADR-0073 (nights as an argument, never an
  op), ADR-0155 (doors found in Ask)

## Context

Day one was an exam picker: until a reader followed a roadmap, there was no
bar and nothing else. A college student, a professional learning a skill or
someone who only wanted their day planned had nowhere to start. Quiet hours
were 23:00 to 07:00 for everyone, so a student who sleeps at one was "in
quiet hours" at half past eleven. Four tabs plus rooms, sheets and colour
had made the app harder to read than it needed to be.

Raven (YC Fall 2026, pre-orders 4 Nov 2026) describes its phone as
"rebuilt around agents" with the line "More done. Less time on screen.":
one daily schedule ("Plans, promises and commitments in one daily
schedule"), replies that "appear right where you type", actions "Ready for
your go-ahead". Its own pages are marketing copy; no screen count or setup
flow is documented (ravenphone.com; runtimewire.com, 4 Nov 2026).

## Options considered

| Option | For | Against |
|---|---|---|
| Keep the exam picker, add Skip | Smallest change | Still says "exams" to everyone first; a skipped reader is known by nothing |
| No questions, straight to an empty Today | Fastest start | The plan has nothing to plan; the owner asked for questions |
| **Four short questions, the goal required, the rest skippable and learned from the phone** | Supports every kind of reader from minute one; each answer is an op the core already knows; a skipped schedule still gets real hours | Four pages before Today |

## Decision

1. **Day one asks four things**, one to a page (`begin.dart`): what you are
   studying (courses, an exam or roadmap, something of your own), what you
   would like to learn (a skill, a roadmap, a topic), when you go to the
   gym (days a week and a part of the day), and whether you sleep at a fixed
   time (bed and waking, or "not really"). Every answer is written on the
   tap. **The goal is required**: the core's `started` is true once there
   is an exam, a course, a skill or a topic. If the gym or sleep was
   skipped, a last page offers to learn the schedule from the phone -
   Health Connect's sleep and the calendar's busy times - each behind its
   own grant (rule 4).
2. **`SleepSet { fixed, bed, wake }`** (schema 27, widening): the reader's
   own answer, superseding the last. `fixed: false` asks the core to work
   the hours out.
3. **The core's sleeping hours** (`rest::hours`): what was said when fixed;
   else the middle bedtime and waking of the latest fortnight of nights the
   phone reports (three nights at least, naps under three hours left out,
   rounded to a quarter hour); else 23:00 to 07:00. Bed after midnight is
   kept past 1440, so quiet hours run from bed to waking across midnight.
   The day plan, the gym week (a hard session ends an hour before bed) and
   the session reminders all read it. Nights stay an argument, never an op.
4. **`brain_start_with`**: `{started, exams, courses, skills, topics, gym,
   sleep, bed, wake, hours_from}`. The shell draws the bar once `started`.
5. **The bar is Today, Grow, You.** Grow is Path renamed, holding roadmaps
   and skills. **Ask is a box at Today's foot**, beside the capture key; it
   opens Ask as a room with the keyboard up, where answers appear above the
   box and a named place is offered under *Go to* (ADR-0155). With the box
   there, *Begin review* moves up under the lead, so the foot is one row at
   every text size.
6. **Paper, and glass only on the bar.** No first light on the
   destinations or sheets; panes are the surface with a hairline; sheets are
   a lifted page with a shadow; door tiles are the app's well with an ink
   mark. The bar keeps its single blur and its lens.
7. The old arrival screen (`screens/arrival.dart`) is deleted; following a
   roadmap is in the roadmaps sheet, reached from day one and from Grow.

## Consequences

- A reader of any kind starts on day one with what they told the app.
- Tests: Rust - the hours from nights, a fixed answer winning, a loose one
  deferring, a bed after midnight, quiet hours moving both ways in the plan,
  `started`, the wire round trip (1,269 pass). Flutter - `begin_test.dart`
  (5), the three-tab bar, the Ask box; 478 pass. The camera redrawn with a
  `begin` set; the `arrival` and first-start `ask` frames removed.
- Both `libbrain.so` rebuilt and stamped; `expectedSchema` is 27. No WASM
  twin for `brain_start_with`: the extension has no day one.
- Not done: Today rebuilt around one schedule with "ready for your go-ahead"
  (Raven's shape); the butler's morning brief still clamps to 07:00 rather
  than the reader's waking; Settings has no row yet to change the sleep
  answer (day one only).

## Revisit when

- Testers stall on the four pages, or skip the goal by naming nothing real.
- The worked-out hours are wrong for shift workers or split sleepers.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
