# ADR-0210: A line before a class, only when there is a reason

- **Status:** Accepted
- **Date:** 2026-12-11
- **Deciders:** The owner, Abhishek. Asked what Claude Duet could lend Saekhi, they chose four ideas on 11 Dec (*"Line before each class (Recommended)"*, *"Saekhi's messages in Ask chat"*, *"What Saekhi knows & may do"*, *"Tell it what to hear, in words"*), then said *"So if we have planned let's continue working on it"*. This is the first of the four. Claude built it. The research is in `docs/memory/research/2026-12-11-claude-duet.md`.

## Context

Claude Duet, Anthropic's work agent, sends a short note before each meeting
with what is worth knowing for it. The owner's version of that for a student
is a line before a class.

Saekhi already speaks about a class once: five minutes after it ends, *Were
you there?*, with *Attended* and *Missed* (ADR-0146). Before the class it says
nothing, even when the class matters more than usual: attendance under the
line, one miss from dropping under it, or an exam inside the revision window
(ADR-0201).

A line before every class would be noise. Most classes need nothing said
before them, and a reminder that a class exists repeats the timetable the
reader gave. So the line has to earn its place.

Two facts about the existing nudge pipe shaped the choice:

- `NudgeKind` is written into the log in every `NudgeHeard` op, so a new
  variant is a schema change (new-op skill, ADR, `SCHEMA_VERSION` bump,
  migration step, every surface taught the name).
- Android shows *Attended* and *Missed* only on a class nudge that carries a
  course (`Nudges.kt`: `kind == "class" && !course.isNullOrEmpty()`), and the
  allowance (ADR-0138) never limits a class nudge.

## Options considered

| Option | Pro | Con |
|---|---|---|
| A line before every class | Simple; Duet does this for every meeting | Most lines repeat the timetable; a reader who learns to swipe them away misses the one that mattered |
| **A line only when attendance, the exam or today's revision gives one; reuse `NudgeKind::Class` with no course** (chosen) | No schema change; no buttons, because there is no course; never limited, as a class nudge never was; every word from the reader's own marks, timetable and exam date | *Class* in `NudgeHeard` now covers two moments; telling them apart in the log needs the time against the timetable |
| A new `NudgeKind::BeforeClass` | The log says exactly which moment was heard | Schema 42 → 43, a migration step and every surface taught a new name, for a distinction nothing reads yet |
| Put the note in the after-class nudge instead | One nudge | Too late: the point is to change what the reader does before the class |

## Decision

1. **Ten minutes before a class** (the same lead the gym has), the plan sets
   a `NudgeKind::Class` nudge titled *Physics at 9:00 am*, with
   `course: None`, `task: None`, `minutes: None` and `exact: false`. No
   course means Android shows no buttons: there is nothing to mark before a
   class.
2. **It is set only when there is something to say.**
   `life::before_class` returns `None` otherwise, and that is most classes.
   It speaks of, in this order:
   - **Attendance**, from `life::standing`:
     - under the line: *Attendance 50%, under 75%: attend the next 4 to get
       back over.*, or *this one gets you back over.* when one is enough;
     - one miss from dropping under (`safe_misses == 0`): *Attendance 80%:
       miss this one and you drop under 75%.* (Not "right on the line": 4 of
       5 is 80%, and 4 of 6 is under 75%.)
     - one to spare: *Attendance 87%: you can miss 1 more class.*
     - two or more to spare, no marks yet, no rule, or a course that needs
       every class: nothing.
   - **The exam**, when it is after the class and inside the course's
     revision window (`revision::window_for`): *Exam today.*, *Exam
     tomorrow.*, *Exam in 5 days.* Further out: nothing.
   - **Today's revision for the course**, when the plan placed it after the
     class: *Revision at 10:00 am today.* A revision placed before the class
     has already happened or is under way, so it is not news.
3. **Only a class.** Something done every week (a shift, a standup) is
   planned around and never marked (ADR-0146), so it gets neither nudge.
4. **Not after its time, not in quiet hours.** The same rule as the gym and
   the after-class nudge: the moment must be after now and before the
   reader's bedtime (`plan.quiet_from`).
5. **Never limited.** Class nudges never counted against the allowance
   (ADR-0138) and this one does not either: the reader gave the timetable,
   and the line only comes when it matters.

No op, no schema change. The wording is the core's (I-9); the phone shows it.

## Consequences

- A student who is under the line, or one miss from it, hears it before the
  class rather than reading it later on the You screen.
- A class with nothing to say stays silent, so the line keeps its weight.
- `NudgeHeard { kind: Class }` now covers two moments. Today nothing reads
  the difference; the allowance does not count class nudges. If the nudge
  limit ever learns per moment (`dec-nudge-learns`), it will need a new kind
  then, with its schema step, and this ADR should be superseded.
- Every Android alarm is one of `MOST` (56) slots; a day of five classes adds
  at most five.
- **Not tried on a phone.** Tested in `crates/core/tests/week.rs`; the
  Android path (no course, so no buttons) is read, not run.

## Revisit when

- Readers swipe the line away as often as they open it: the threshold is too
  low, or the wording does not help.
- Something needs to tell the two class moments apart in the log (a per-kind
  limit, an analysis of what is opened): give the line its own kind then.
- Duet's other ideas (Saekhi's messages in the Ask chat) bring a place to
  answer the line in words; it may then say more, and say it there.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
