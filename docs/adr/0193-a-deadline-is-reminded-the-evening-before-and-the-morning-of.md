# ADR-0193: A deadline is reminded the evening before, in free time, and the morning of

- **Status:** Accepted - 7 Dec 2026. Built in the core and at the boundary,
  tested; **not run on a phone**.
- **Date:** 2026-12-07
- **Deciders:** the owner. Shown the deadlines drawing
  (https://claude.ai/artifact/2x7mczCfBoA9tgCy4NEwWx) and asked when Saekhi
  should remind before a deadline, they answered *"1, and if brain have
  learnt users behaviour then we may also remind user as per users free time
  ... Also for detecting behaviour of user we may connect with other apps and
  whatever that can communicate with our core and then decide actions for
  user"* (`dec-deadline-reminders`). Option 1 was the evening before and the
  morning of. Built by Claude.
- **Builds on:** [ADR-0116](0116-what-you-said-you-would-do-becomes-a-task.md), which reads
  a deadline out of what the reader says to Ask, and
  [ADR-0189](0189-a-reminder-for-a-later-day-rings-without-opening-the-app.md),
  which hands the phone the reminders for today and the six days after it.
  `docs/plans/2026-12-05-the-redo-and-sharing.md` Part 6c, item 2.

## Context

A deadline is `TaskSet.due`. The time the phone rings is `TaskSet.planned`.
Before this, only a `planned` time ever rang:

- Ask gave a deadline one ring, at nine on the day it was due. *"Submit the
  form by Friday"* rang on Friday morning, too late to do much about it.
- A deadline kept from a timetable, a shared page or a hand-made task had no
  `planned` at all, so it never rang.

Two things made the choice close:

- **When.** One ring on the day is easy to miss. A week ahead suits an essay
  and is noise for a form. The owner chose the evening before and the
  morning of.
- **"As per users free time".** The core has no learned model of a person's
  free time, and the owner's wider idea - learning behaviour from other apps
  that talk to the core - is not built. What the core does know is today's
  plan: classes, the gym, meetings, study blocks and work hours. "Free" here
  means outside all of those. That is honest about what exists and needs
  nothing new recorded.

What turned out not to matter: the op log. The reminders can be derived from
what is already recorded, so there is no schema change.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Derive two rings in the core, the evening before and the morning of, for a deadline with no reminder time of its own** | No op, no schema change. Rings for deadlines from every source. Moves with the day as the day changes | A deadline Ask wrote before today keeps its one nine o'clock ring |
| Write the two rings as `planned` when the task is made | The phone needs nothing new | `planned` holds one time. Every source would need changing. A ring written at 20:00 cannot move off the gym |
| One ring a week before for big tasks, as well | Helps an essay | The core cannot tell a big task from a small one without guessing. Not what the owner chose |
| Learn the reader's free time from their habits | Closer to *"if brain have learnt users behaviour"* | Nothing learns this today. It would be a model with no evidence gate (see the `learner-model` skill) |

## Decision

1. **Which tasks.** Every open task with a deadline (`due`) and no reminder
   time of its own (`planned`). A task with a `planned` time keeps that one
   ring and gets neither of these. A done or dropped task is not open, so it
   is not reminded.
2. **The evening before.** 20:00 on the day before the deadline. On today it
   moves on past every block the plan holds and every work stretch, to the
   first free minute. A later day keeps 20:00, the way later days keep the
   reader's usual hours (ADR-0189). It moves when that day comes and is
   planned. It never rings at or after the reader's bedtime (`quiet_from`).
3. **The morning of.** 9:00 on the deadline's day, the same morning Ask
   uses, or the reader's waking time if that is later.
4. **Never late, never in sleep.** Neither ring sounds after the deadline,
   in the past, or in the sleep hours. A deadline at 8 in the morning gets
   only the evening ring. Someone in bed at half past seven gets only the
   morning one.
5. **How far ahead.** Today and the six days after it (`AHEAD_DAYS`), so the
   phone holds them with the app closed (ADR-0189). Both are task nudges,
   with Done and Later. They are not exact, because the core chose the time
   and the reader did not.
6. **Ask writes no reminder time for a deadline.** *By, before, due, till*
   leave `planned` empty (`Intention::reminder`), so the core gives them
   these two rings. A day said with no deadline word (*"call the bank
   Wednesday"*) still rings once at nine. The reading still shows the time
   as before.
7. **The words come from the core.** The title is *"{task} is due tomorrow"*
   or *"{task} is due today"*. The line is *"At 5:00 pm."* or *"By the end of
   the day."*

## Consequences

- **Easy:** a deadline from any source now rings twice without anyone
  setting a time. That includes a timetable, a shared page and a hand-made
  task. The evening ring moves off the gym or a late shift on its own.
- **No migration.** Deadlines Ask wrote before this have `planned` at nine
  and keep that one ring. The log is not rewritten, and new deadlines get two.
- **Later replaces both.** Tapping *Later* on either ring writes the task's
  own `planned` time. From then on it has that one ring, and the morning
  ring goes too. The reader chose a time, and rule 1 keeps it.
- **A later day's evening ring is fixed until that day.** If the app is not
  opened on that day, the ring sounds at 20:00 even when the gym is then.
  The phone only knows what the core handed it.
- **More alarms.** One deadline can take two of the 56 alarms (ADR-0189).
  Alarms are keyed by place in the list, so two for one task is fine.
- **Forecloses:** a "remind me a week before" for big tasks, until something
  can tell a big task from a small one honestly. Learning free time from
  habits or other apps waits for its own ADR, under rule 4 (each source is a
  consent op).

## Revisit when

- The reader is shown to miss deadlines anyway, or asks to be reminded
  sooner. Then reconsider a reminder further ahead.
- A signal for free time beyond today's plan is built and allowed, such as
  phone use or a connected app. Then the evening ring can follow it.
- Readers often tap Later on the evening ring and then miss the morning.
  Then let a Later time before the deadline's day keep the morning ring.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
