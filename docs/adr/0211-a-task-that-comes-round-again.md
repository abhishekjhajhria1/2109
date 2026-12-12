# ADR-0211: A task that comes round again

- **Status:** Accepted
- **Date:** 2026-12-12
- **Deciders:** The owner, Abhishek. The owner chose repeating tasks on 11 Dec
  as one of the four core pieces (`dec-core-four`). The medicine course from
  the student ten (`dec-student-ten`) needs one to end. On 12 Dec they said
  *"Well build the core but we will soon be using AWS to host a small model
  the one they provide to startup for first 100 or so users so our main key
  features doesn't get copied..."* (`dec-build-core-four`). Claude built it.

## Context

Rent on the 1st, a recharge every 28 days, gym fees every 3 months, a
medicine three times a day for five days, *har mahine 5 ko mess fee*. A
student's month is full of things that come round again. Saekhi could only
hold one-off tasks: a reader typed the rent in again each month, or it fell
off the list once ticked.

What a `TaskSet` could already say: a title, a due time, a planned time, an
estimate, a concept and a source. A `TaskDone` said done or not done. Nothing
in either said *again*.

Three facts shaped the choice:

- **Old surfaces keep writing `TaskSet`.** The phone's edit sheet, the
  browser and every builder before this change send a task's fields without
  a repeat. If an absent repeat meant *none*, renaming the rent would quietly
  stop it repeating.
- **The same tick can arrive twice.** Two devices that both show *Pay rent*
  can both be ticked before they sync. For a plain task that is harmless:
  done is done. For a series, two ticks would skip a month.
- **Two rhythms are different.** Rent is owed every month: paid late on the
  6th, the next is still the 1st. A recharge counts from the day it was done:
  done late on the 3rd, the next is 28 days after the 3rd. Todoist calls the
  second one *every!*.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Widen `TaskSet` with `repeat`, `TaskDone` with `occurrence`; derive the current time from the rule and the ticks** (chosen) | One task, one id, one row for the whole series. The next time is a fold of the log, so a rebuild gives the same dates (I-2). Two devices ticking the same time are one tick | A schema step. The fold keeps the series' first time and its ticks beside the task |
| Write a new `TaskSet` for the next time on each tick | No new fields on `TaskDone` | The surface would compute the next date, which is logic outside the core (rule 3). Two devices would each write a different next task |
| A new op kind, `RepeatSet`, beside the task | The task op unchanged | Two ops to say one thing. A task dropped would leave a rule behind, or need a third op to drop it |
| A rule with no end, and add *ends* later | A smaller first step | The medicine course needs an end from the start, and adding it later is a second schema step for the same field |

## Decision

1. **`TaskSet.repeat: Option<Repeat>`**, optional and absent on every older
   op. A `Repeat` has:
   - `every`, one of:
     - `day` with optional `at` minutes, for doses;
     - `week` with a bitset of days, Monday = 1 to Sunday = 64, or 0 for
       the first time's weekday;
     - `month` with a `day` (0 for the first time's) and `months` (0 or 1
       monthly, 3 quarterly, 12 yearly);
     - `days { n }`.
   - `from_done`: whether it counts from when it was done (a recharge) or is
     owed on its own rhythm (rent).
   - `ends`: `after { times }` or `on { at }`, or none.
   - `utc_offset_minutes`: the reader's offset when it was set. It is kept in
     the rule so the local calendar the rule falls on is the same on every
     rebuild, whatever device folds it.
2. **An absent `repeat` keeps the repeat the task had.** An older surface
   editing a series leaves it a series. A series ends with `ends` or with
   `TaskDropped`, never with a `TaskSet` that leaves the field out.
3. **`TaskDone.occurrence: Option<Timestamp>`** says which time a tick was
   for. A tick for a time the series has moved past is that tick again, from
   a second device, and changes nothing. A tick with no occurrence is for the
   current time. An undo takes back the last tick if it was for that time.
4. **The current time is derived, never written.** The fold keeps the times
   the task was set with and each tick. `repeat::standing` walks the rule
   through the ticks and gives the time now owed, and whether the series has
   ended. The task's `due` (or `planned`, when it has no due) is that time;
   a `planned` set before `due` keeps its distance before it. An ended
   series is done.
5. **The 31st falls on the month's last day** and comes back to the 31st the
   month after. The rule's day is read against the series' first time, not
   the current one.
6. **An edit that moves the times or changes the rule starts the series again
   from the new times.** A surface sends the time it showed, which is the
   current one. Ticks before the edit still count towards `ends.after`.
7. **The core reads the words.** `repeat::read` finds the rhythm in what
   Ask is told, Hinglish included: *every month on the 1st*, *roz*, *har
   mahine 5 ko*, *3 times a day for 5 days*, *every other day*, *every Mon,
   Wed and Fri*, *until Friday*. `intentions` takes it out before reading
   the date. A repeat with no first day said starts on the next day its rule
   falls on. *Until Friday* ends it and is not its deadline. Words that only
   look like a rhythm stay a title: *Revise the 3 times table*, *Everyone
   submits the form*.
8. **The row says it.** A repeating task's to-do line adds the repeat to
   what it already says: *Due today, every month on the 1st*. The task list
   carries the same words as `repeats`. Ask's reading says *Every month on
   the 1st, from Sunday 1 November*. No count of times done is shown: a tally
   is a score (ADR-0103 §5). What is left of a course is shown: *once more*,
   *4 more times*.

Schema 42 → 43, `Change::Widens`, nothing to rewrite. The + Ask chat's
history, which the 8 Dec plan named as schema 43, takes the next free step.

## Consequences

- *Pay rent on the 1st every month* typed into Ask becomes one task that
  stays on the list, says when it is next due, and moves a month on each
  tick, however late it was paid.
- The medicine course (`dec-student-ten`) can be built on this with no
  further schema step: a course is a `Repeat` with dose times and an end.
- Nothing on the phone sends `occurrence` yet. Its tick is for the current
  time, which is right on one phone. Two devices ticking the same time before
  they sync would still count twice, until the phone sends the time it
  showed. That is a builder and a field on the tick, not a schema change.
- The phone's edit sheet cannot set or change a repeat yet. It can only keep
  one (decision 2). A repeat is made by words in Ask or a note.
- `Task` gained `repeat`, `times_done` and `first`, all derived. `first` is
  the series' first time, which the words are read against.

## Revisit when

- The phone shows repeats and needs to send `occurrence` (decision 3).
- A reader asks for a rhythm this cannot say: the last Friday of the month,
  or every weekday except holidays.
- A series needs to skip one time without ticking it. Today the reader ticks
  it or moves it.
