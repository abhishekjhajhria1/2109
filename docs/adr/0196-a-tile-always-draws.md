# ADR-0196: A tile always draws, and Needs you does not repeat Come back to

- **Status:** Accepted - 7 Dec 2026. Built with M1 of
  `docs/plans/2026-12-07-simple-first.md`; **not run on a phone**.
- **Date:** 2026-12-07
- **Deciders:** the builder, from a code review of M1 (commit 70165a7).
  It follows the owner's own choice in ADR-0195 §6 (*"Number sections as
  tiles"*, *"Each person picks"*); nothing here asks a new question of
  them. Amends ADR-0195 §4.

## Context

ADR-0195 §4 was written before tiles. It says a section with nothing in it
is left out, and that once the reader has spent anything, *Money leaves
out a day with nothing spent*. That is right for rows: a list that would
say nothing is noise. §6 then made Money a tile by default, with a plus
that opens the money sheet. A review of M1 found what the two together
did: **on every quiet day after the first spend, the Money tile, plus and
all, disappeared**, exactly on the mornings the reader opens Today to log
the first spend of the day. The same review found two more:

- the *Timetable* starter showed only when the reader had no course of
  any kind, so a reader whose only course was the gym (a weekly course,
  not a class) turned Timetable on and saw nothing;
- with *Come back to* on Today (it is in the Learner setup), the one note
  `resurface` brings back was drawn twice on one screen: once in its own
  section and again in *Needs you* as *Back to this*.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **A tile always draws; rows are left out when empty** (chosen) | A tile is a place to act, and its figure (*₹0*, *Nothing spent yet*) is true and useful; rows keep §4's quiet | A tile holds its space on a quiet day |
| Leave a quiet Money tile out, as §4 says | Matches the letter of §4 | The plus vanishes when it is wanted; a switch that sometimes draws nothing reads as broken (§4's own reason for starter lines) |
| A Money tile only on days with spending, a starter line otherwise | Never shows ₹0 | Two words for one state, and the tile's figure jumps between kinds |

For the duplicate: **Needs you declines to repeat the note when Today
already has a *Come back to* section** (chosen), or the core leaves the
note out of `resurface` when the section is on. The second would also
empty the Library's own *Back to this* row, on another screen, where the
repeat does no harm; and the first follows the precedent of `readyKeys`
(ADR-0157), which keeps a task in *Ready for your go-ahead* out of the
week's cards.

## Decision

1. **A section drawn as a tile is always on Today when switched on.**
   Rows are still left out when there is nothing to list. `Section::draws`
   in `today.rs` says which, and `Session::sections` keeps only those.
   Money as a tile on a quiet day reads *₹0*, *Nothing spent yet*, with its
   plus; Money as rows leaves the day out, as §4 says.
2. **Timetable says how to start whenever there is no class to list**:
   none set up, or only the gym and other weekly kinds.
3. **Practice's seven dots are the seven days up to today for the skill
   the tile names**: oldest first, today last, never a day after today,
   never another skill's minutes. (ADR-0195 §6 says *the last seven days*;
   the first build drew the whole practice calendar's tail, which ran past
   today and summed every skill.)
4. ***Needs you* does not offer the thing come back to when Today draws
   a *Come back to* section** (`backHere` in `needs_you.dart`). Whether
   the section is there is the core's answer, carried in `day.sections`;
   the screen only declines to say it twice. The count *Needs you* shows
   follows the same rule.

No op, no schema change, no new word.

## Consequences

- A reader who makes every section a tile sees every one of them every
  day. That is the look they chose; Edit Today turns any of them to rows
  or off.
- I-89 still holds: Dart decides neither presence nor look. Point 4 is
  a screen not repeating itself, like `readyKeys`, and is tested
  (`needs_you_test.dart`).
- Tested in `crates/core/tests/edit_today.rs`:
  `a_money_tile_stays_on_a_day_with_nothing_spent_and_keeps_its_plus`,
  `money_stops_saying_how_to_start_once_anything_was_spent` (rows),
  `timetable_says_how_to_start_when_the_only_course_is_not_a_class`,
  `the_practice_dots_are_the_seven_days_to_today_for_the_skill_named`.

## Revisit when

A tile that is never touched for a fortnight is worth asking about: if
readers keep a tile only to look past it, the core could offer to turn it
to rows. Not before there is a reader to ask.
