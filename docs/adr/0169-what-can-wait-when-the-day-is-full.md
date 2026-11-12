# ADR-0169: What can wait, when the day is full

- **Status:** Accepted - 12 Nov 2026. Built the same day; tested in the
  core, at the wire and on Today's panel. **Not yet on a device**, and not
  walked in the real app (the walk's students have nothing overdue).
- **Date:** 2026-11-12
- **Deciders:** the owner, with Claude. The problem is the owner's third
  part of the unorganized life: more on the plate than anyone can hold
  (`dec-core-unorganized`, plan step M36). Built at *"Continue with
  development"*.
- **Builds on:** ADR-0103 (the day planned by the core), ADR-0145 (the
  can't-miss list), ADR-0146 (fixed blocks from the reader's week).
- **No schema change:** bringing a task back is the task's own `TaskSet`
  with `planned` set.

## Context

The plan placed every owed task - due today, overdue, or meant for a time
already passed - one after another from now. On a full day it ran them up
to bedtime, where quiet hours cut the last ones to nothing and they
silently disappeared from Today. The can't-miss list said what must happen;
nothing said what could give.

The plan step's rule: *due later, smaller, already held well in memory,
explainable in a sentence the log proves; something the reader marked as
must-do never waits.*

Close choices:

1. **"Full" against what.** The day's study size (`capacity`: the routine's
   minutes, sized to the record) or the hours left before bed. The study
   size is 30 minutes for a reader with no routine, so measuring tasks
   against it would push out the second chore of anyone who never set one.
   **The free time before bed** - after classes, the gym and busy times,
   with a ten-minute break each fifty minutes - is what "the day's work is
   more than its hours" means, and a reader can check it.
2. **What may wait.** The reader has no "must-do" mark. A task **due today
   or overdue never waits**: those are the can't-miss list's, and saying
   they can wait would be a lie. A task owed only because the time the
   reader planned for it passed may wait.
3. **Which first.** No date first (nothing says when), then the latest
   date, then the biggest - fewest tasks moved for the room needed. *"Held
   well in memory"* belongs to cards, and cards are already capped by the
   review ceiling; it does not apply to tasks.
4. **Bringing one back.** A tap that only un-waits it would put it back in
   a day with no room. **Back to a time**: the core names the first free
   time after the day's work that ends before bed; the tap writes the
   task again with `planned` there, so it is placed at that time as one the
   reader chose. No free time, no button.

## Decision

- `day::plan` splits what is owed. When it will not fit the free time
  before bed, tasks not due today wait, in the order above, until the rest
  fits. A task quiet hours still leave no room for waits too, with *"No
  room before bed tonight"* (or, if due today, *"Due today, and there is
  no room before bed - do the part that matters"* - it is never hidden).
- `Plan::can_wait: Vec<Waiting { task, title, why, back }>` and
  `Plan::can_wait_said()`: *"2 things can wait, so today fits."*; reasons
  *"No date on it, and today is full"*, *"Due Friday, and today is full"*,
  *"Due tomorrow, and today is full"*.
- `Session::bring_back(task, at, now)` builds the `TaskSet`, everything
  carried over; `brain_bring_back` returns it unwritten and the app
  appends it on the tap.
- The day's answer (`brain_day` and every answer that carries a day) has
  `can_wait` and `can_wait_said`.
- **Today** shows *Can wait* under what cannot be missed: the sentence,
  each task with why, and **Bring back** where there is room. Absent on a
  day that fits.
- **Ask** answers *"what can wait?"*, *"I have too much to do today"* from
  the same plan.

## Not done, said plainly

- **Not on a device**, and not walked with the real core in the app.
- Study blocks (review, the next concept) were already sized out of a full
  day before this; they are not listed as waiting.
- No "must-do" mark of the reader's own: due today is the only shield.
- A notification when things start to wait is not sent.

## Revisit when

- Testers say a task they meant to do today was moved: then a must-do mark
  on a task, which is an op and a schema change, with its own ADR.
