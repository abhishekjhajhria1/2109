# ADR-0166: Ask moves a task in time

- **Status:** Accepted - 11 Nov 2026. Built the same day; tested in the
  core and at the wire. **Not yet on a device.**
- **Date:** 2026-11-11
- **Deciders:** the owner, with Claude. The owner's words, 11 Nov 2026:
  *"And please add alot of functionality"*, then *"Continue"*.
- **Builds on:** ADR-0165 (Ask acts on what is said, with a tap), which
  listed moving things in time as not done.

## Decision

A seventh deed beside ADR-0165's six. *"Move the lab report to tomorrow
at 6 pm"*, *"push revision to 7 pm"*, *"reschedule call home for
Friday"*:

- `deed.rs` reads the verb (*move, push, shift, reschedule, postpone,
  delay*) and the words between it and the first word of the time; those
  name the task, matched against the list as ADR-0165's are.
- **When to is read by `intentions::read`**, the reader that already reads
  *"remind me tomorrow at 6"*, so a time means the same thing in both
  places. A day with no time is nine in the morning, as a reminder is.
- The offer is *Move "Lab report" to tomorrow at 6:00 pm?* with **Move
  it**, and the op is the task's own `TaskSet` with only `planned`
  changed - its title, due date, minutes, concept and source carried over.
  No new op.
- **No offer** when no time is said, when the time has gone, or when it is
  more than a week away: a move to nowhere, or to a day the week view
  cannot show, is not one.
- `brain_deed_with` now takes the reader's offset from UTC, which it needs
  to say *tomorrow* and to read *6 pm* on the reader's clock.

## Not done, said plainly

- **Not on a device**, and not walked in the real app: the walk's student
  has no task on their list to move.
- Only tasks move. A class is the timetable's; the gym session is placed by
  the core and re-placed when skipped (ADR-0146).
- *"Move everything after 5 to tomorrow"* - more than one task at once - is
  not read.

## Revisit when

- Testers try to move a class or the gym by saying so: then say plainly in
  Ask why it cannot, rather than offering nothing.
