# ADR-0203: A day off on one date clears its work hours, classes and study

- **Status:** Accepted - 8 Dec 2026. Gap (a2) of
  `docs/plans/2026-12-08-frugal-first-ask-as-a-chat.md`, under the owner's
  goldmine go-ahead; **built, not run on a phone**. Schema 41 to 42 (a
  widening).
- **Date:** 2026-12-08
- **Deciders:** the owner, who approved the 8 Dec plan and asked to make
  Saekhi *"an goldmine for managers, corporate employees,and college
  students"* (`dec-goldmine`); the builder, for the shape below.
- **Builds on:** [ADR-0183](0183-the-readers-own-rules-for-their-days.md)
  (the weekly day off), [ADR-0146](0146-the-week-built-around-the-timetable-and-the-calendar.md) (a course's kind: `class` or
  `weekly`).

## Context

A holiday, a day of leave, or a college closed for a festival is one date.
Saekhi could not hold one:

- Work hours (`life::work_stretches`) and classes (`life::classes_on`) come
  from weekly slots, so on a holiday Today still blocked out 9 to 6 and
  still listed Physics at 10.
- After the class time, it still asked whether the reader went.
- *"Holiday on Friday"* said to Ask was read as the weekly rule `DayOff`,
  *"Fridays kept free of study."*: every Friday, from then on. The offer
  said so, but there was nothing else to choose.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **A new op, `DayOffSet { date, off }`**, folded into the life projection; the timetable's readers skip that date | Every place that reads the timetable (Today, the week, the widget, Ask's *"Do I have class tomorrow?"*, the attendance question) agrees without each being taught. Undone with the same op, `off: false` | One more op kind; a schema step |
| A `Rule::DayOffOn { date }` beside the weekly rule | Reuses `RuleSet` | A rule is *"until they take it away"* (ADR-0183); a date passes on its own. The rules list would fill with spent dates |
| An all-day busy block on the calendar | No schema change | Saekhi does not write to the reader's calendar, and a busy block does not stop the attendance question |

## Decision

1. **`OpKind::DayOffSet { date, off }`** (schema 41 → 42, a widening).
   - `date` is a day of the reader's own calendar, counted in days from 1
     January 1970. It is not an instant: Friday 11 December stays that
     Friday if the reader's time zone changes.
   - `off: false` takes it back.
   - It is folded into `Life::days_off`. It travels to paired devices like
     the rest of the life projection.
2. **On a day off:**
   - work hours are empty (`life::work_stretches`);
   - classes kept as `class` are not on the timetable (`life::classes_on`),
     so they are neither placed nor asked about. A `weekly` slot (the gym,
     coaching, a shift) still stands, as the weekly day off leaves it;
   - no study is placed, exactly as for the weekly day off (ADR-0183), and
     Today says *"Not one of your days. Nothing is planned."* when nothing
     else is left;
   - what the reader timed themselves (tasks with a time, the calendar)
     still stands.
3. **Ask reads it** from *"I'm off tomorrow"*, *"holiday on Friday"*,
   *"taking leave on 15 Dec"*, *"college is closed on Monday"*, *"kal
   chhutti hai"*.
   - It is offered as a deed: *"Friday 11 December off? No work, classes
     or study planned that day."*, with the button *Take the day off*.
     Nothing is written until the tap.
   - A date in the past is not offered.
4. **The weekly rule is kept for what is said weekly**:
   - a plural weekday (*"Saturdays off"*);
   - *every*, *each* or *keep* (*"keep Sunday free"*);
   - a study rule (*"no study on Friday"*);
   - *"sunday ko chhutti"*, as before.

   A single weekday said with *off*, *holiday* or *leave*, or a date or a
   relative day, is one date.

## Consequences

- One sentence clears a holiday from every surface at once, and the
  attendance question stops asking about a class that did not happen.
- A day off does not change attendance counts. Those are counted from what
  the reader marked, never from the timetable.
- The Work hours sheet does not yet list days off or take them back. Ask
  sets them; *"I'm not off on Friday"* is not read yet. A *Days off* list is
  drawn for the owner first.
- **What it forecloses:** half days. A day off is the whole day. *"Off
  after 2"* would need a time, so a new field.

## Revisit when

- The owner approves a drawing of a *Days off* list in Work hours.
- Readers ask for half days or ranges (*"off from the 24th to the 2nd"*).
  A range is several ops today.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
