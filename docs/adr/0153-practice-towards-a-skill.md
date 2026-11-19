# ADR-0153: Practice towards a skill - hours, heat instead of a streak, levels and a calendar

- **Status:** Accepted - 5 Nov 2026. Phase 1 built the same day: `SkillSet`
  and `Practised` (schema 26), the core's reading (`crates/core/src/
  practice.rs`), `brain_practice`, "Your skills" on Path, a skill's sheet
  with its clock, its 26-week calendar and what it earned, and the form that
  adds, changes or stops a skill. Not yet on a device.
- **Date:** 2026-11-05
- **Deciders:** the owner, with Claude. Their words, 5 Nov 2026: *"I also saw
  an app called goated 10000 hours tracking things and stuff also tell me how
  we can add this apps all features in our app"*; on the streak, *"streak
  don't break but something else can be done maybe hours can be deducted if
  user doesn't touch app for whole week pr something else can be done"*, then,
  choosing the skill's heat, *"1 and we may have heatmap like GitHub... Maybe
  we can update atlas section let's plan this"*; on levels, *"Hours-based
  levels per skill (Recommended)"*; on what to build next, *"Practice
  tracking now (Recommended)"*.
- **Builds on:** ADR-0145 (life around the studying: exercise plans and
  courses, the shape this follows), ADR-0103 (the day's plan, which already
  has a practice block kind), ADR-0152 (the practice colour)

## Context

Goated is a 10,000-hours tracker: a one-tap timer per skill, a journal with
photos and videos, stats, streaks, levels, achievements and daily goals. The
owner asked for all of it inside Saekhi, with one change: **the streak must
not break**. A streak that resets to zero after one missed day is the thing
people say makes them quit such apps, and the `taste` skill already refuses
it. The owner floated taking hours away after an untouched week; hours taken
away are worse - they make the record lie about what was done.

Saekhi already knew how to do the shape: the exercise plan (ADR-0145) is a
weekly intention with sessions logged against it, read by the core.

## Options considered

| Option | For | Against |
|---|---|---|
| A streak, frozen instead of broken (Duolingo's freeze) | Familiar | Still a count that can go to zero; a freeze is a rule to learn |
| Take hours away after a quiet week (the owner's idea) | Gives a quiet week a cost | The hours stop being true; the one number that must only add up goes down |
| **Heat**: every session's minutes, halved for each week since, read as cold, cool, warm, hot or glowing | Nothing resets; a quiet week cools a skill and one session warms it back; it says *how alive* a skill is, which a streak only pretends to | A new word to teach; the thresholds are a guess until people use it |

## Decision

1. **Two new ops** (schema 26, widening, ADR rule 5): `SkillSet { skill,
   name, target_hours, per_week, minutes, dropped }` - a skill, its goal
   (10,000 hours unless the reader chose another) and their plan, written
   whole each time; and `Practised { skill, minutes, focus?, next?, lesson? }`
   - one session, at the time it began, with what was worked on, what to work
   on next time, and the saved lesson it came from (for phase 2's "a video
   counts as practice"). A dropped skill leaves the list; **its hours stay in
   the log**.
2. **Heat instead of a streak**: Σ minutes × 0.5^(days ÷ 7). Cold under 15,
   cool from 15, warm from 90, hot from 240, glowing from 600 - about a
   session a week keeps a skill cool to warm, most days keep it hot. **A
   session today always reads as at least warm**: the reader who just
   practised is never told the skill is cool.
3. **Levels by hours, per skill**: Beginner, Apprentice (20 h), Practitioner
   (100 h), Skilled (500 h), Expert (2,000 h), Master (5,000 h), Goated
   (10,000 h). The level's word and the minutes to the next one are the
   core's.
4. **Achievements** read from the sessions, each with when it was earned:
   first session, first hour, ten, a hundred, a thousand and ten thousand
   hours, two hours in one go, early bird (before 7), night owl (after 10),
   every day of a week, four weeks in a row. They are a reading, not ops: a
   change to a rule re-reads the whole history.
5. **A calendar like GitHub's**: the last 26 weeks, a column a week, Monday at
   the top, the deeper the practice colour the more minutes (four depths);
   days still to come this week are left out, so an empty square always means
   a day that passed. Per skill and across all of them.
6. **The pace**, worded by the core: at the last four weeks' rate, when the
   next level arrives.
7. **The running clock is not in the log.** A session is a start time in
   `practice-clock.json` beside `ops.jsonl`, written as one `Practised` when
   the reader stops it (adjustable by five minutes either way) or nothing at
   all if they cancel. One at a time. A clock older than sixteen hours is
   taken as forgotten. Time already done is logged by choosing its length.
8. **On Path**, as "Your skills", above the syllabus route: the hours are a
   path too. Each skill on a frosted pane with its level, hours and heat (its
   word always beside its colour, I-35) and Start.

## Consequences

- Rule 4 holds: nothing is recorded without a tap - Start and Stop, or a
  length chosen.
- Phone only for now, like ADR-0145's life ops: `brain_practice` has no WASM
  twin and the extension shows no skills. A twin comes with the first
  surface there that draws them (I-9).
- Phase 2, not built: sessions placed in the day's plan like exercise (the
  `practice` block kind exists), a reminder and a live notification for the
  running clock, a journal with photos and videos, sharing a Reel or a video
  into a skill, screen time beside practice, a saved learning video counted
  as practice (the `lesson` field is ready), and the Atlas showing skills as
  places (the owner: "Maybe we can update atlas section let's plan this").
- Tests: nine in the core (`practice.rs`), two at the wire, ten in Flutter
  (`test/practice_test.dart`), including the whole answer as the core gave it.
- Both `libbrain.so` rebuilt and stamped for schema 26.

## Revisit when

- People find heat words confusing, or a skill reads "cool" when they feel
  they kept it up: the thresholds move, the rule (nothing resets) stays.
- A reader asks for a goal other than the three offered.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
