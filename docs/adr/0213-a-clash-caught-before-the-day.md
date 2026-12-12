# ADR-0213: A clash caught before the day

- **Status:** Accepted
- **Date:** 2026-12-12
- **Deciders:** The owner, Abhishek. They chose a clash caught as one of
  the core four on 11 Dec (`dec-core-four`). On 12 Dec they said *"Well
  build the core but we will soon be using AWS to host a small model..."*
  (`dec-build-core-four`). Claude built it.

## Context

A student books a dentist at 12 on Wednesday and forgets the Maths paper
at 10. Or an interview lands on Tuesday at 10:30, over Physics, which is
one miss from the 75% line. Nothing says so until the class is missed.

The core already has both halves:

- the calendar's busy times, with `SignalAllowed { calendar }`, and their
  names only with `SignalAllowed { meeting_titles }` (ADR-0146, ADR-0192);
- the timetable's classes, each course's exam (ADR-0201), its days off
  (ADR-0203) and its standing: how many misses are left before the line
  (ADR-0210's line before a class).

Plan 2026-12-11, *A clash caught*, asks for one line in *Needs you* when
they overlap.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **A query on today's life, over the week ahead** (chosen) | No op, no schema change. Nothing is kept: the busy times are read each time, as the day plans with them. The same numbers as the line before a class | The phone does not draw it yet |
| A notification when the event is made | Said at the moment it matters most | Saekhi does not watch the calendar change, and must not start to: that would be a new signal (rule 4). A line read when the reader opens Today is enough |
| Move the event or the class | Fewer taps | The event is someone else's, and the class is the college's. Saekhi says; the reader decides |
| Count only an overlap of 15 minutes or more | Fewer lines | Five minutes into a lab is late for a lab. Any overlap is said, and an event that only touches the class is not |

## Decision

1. **`life::clashes(life, busy, now, offset)` is a query.** It looks from
   now to the end of the sixth day after today. `Session::life_today` fills
   `Today::clashes`; the wire's life answer carries them as `clashes`,
   soonest first.
2. **What is over what.**
   - A class or a lab: a course of kind `Class` in its slot. A weekly slot
     (the gym, a shift) is planned around and never marked, so nothing
     over it is a clash.
   - An exam: the course's exam time, taken to last **three hours**, the
     length of a university paper. The reader gives only when it begins.
   - Overlap is strict. An event that ends as the class starts, or starts
     as it ends, says nothing.
3. **What is not a clash.**
   - A class already gone, or one already marked at or after its start.
   - A class on a day off (ADR-0203): college is not on.
   - **The class itself in the calendar**: a busy time whose start and end
     are each within ten minutes of the class's.
   - **A whole day marked** (12 hours or longer): a festival or a trip says
     nothing about one class.
   - **A plan being weighed** (ADR-0173). What if reads the reader's own
     words as busy time, but a plan they are trying out is not over
     anything yet. `Session::meetings` keeps adding it for the day's plan;
     the clash reads the calendar alone.
4. **The line**, in the core's words:
   - *Tomorrow: Interview at 10:30 am is over Physics.*
   - then, from the course's standing:
     - one miss left or more: *You have 1 miss to spare.* / *You have 2
       misses to spare.*
     - none: *Miss it and you drop under 75%.*
     - under the line: *Attendance 33%, under 75%: you need this one.*
     - nothing marked yet: nothing more.
   - An exam: *Wednesday: Dentist at 12:00 pm is over your Maths exam.*
   - Without the names' grant the event is *Something in your calendar*.
5. **Nothing is looked at without the calendar's yes.** No grant, no busy
   times, no clash, whatever the phone sent (rule 4).

No op and no schema change.

## Consequences

- `crates/core/tests/clash.rs` holds ten tests through the public session:
  the standing's four wordings, the week's order, an event touching the
  class, the class itself, a whole day, an exam's three hours, the grants,
  a plan weighed, a class gone, marked, on a day off or not a class, and
  the same answer twice.
- `Session::meetings` is now the calendar (`calendar_busy`) plus what is
  weighed, the same as before.
- **The phone does not draw it yet.** Today's *Needs you* ("What's in the
  way", `TodayLife.taps`) ignores `clashes`. Drawing it is a Dart change
  with no new screen: a row per clash, as a crunch is drawn.
- A clash is said again each time Today is read until the class is gone or
  marked. There is no *dismiss*: the event or the class has to change.

## Revisit when

- The phone draws it, and readers say whether a line a day for a week is
  too many.
- A course's exam can carry its length.
- The calendar's events carry a place, and travel time makes an event that
  ends as the class starts a clash after all.
