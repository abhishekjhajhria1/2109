# ADR-0202: What someone owes the reader is a task with an owed source, asked about on its day

- **Status:** Accepted - 8 Dec 2026. Step 4 of
  `docs/plans/2026-12-08-goldmine.md`; **built, not run on a phone**.
  Schema 40 to 41 (a widening).
- **Date:** 2026-12-08
- **Deciders:** the owner, who asked to make Saekhi *"an goldmine for
  managers, corporate employees,and college students"* (`dec-goldmine`,
  8 Dec 2026); the builder, for the shape below.
- **Builds on:** [ADR-0194](0194-a-person-to-get-back-to-is-a-task-with-a-reply-source.md),
  whose mirror this is, and [ADR-0193](0193-a-deadline-is-reminded-the-evening-before-and-the-morning-of.md)
  (deadlines on Today).

## Context

A manager hands work off and has to remember to check on it: *Arjun owes
me the deck by Thursday*. The research behind the goldmine plan (§M4)
found that following through on what was handed off is where managers
lose track. Saekhi held what the reader owes, and since ADR-0194 who the
reader owes a reply. It held nothing that someone owes the reader.

Ask could already write *"Arjun owes me the deck by Thursday"* as a dated
task. But the task did not know it is about someone else's work, which
caused three problems:

- it was placed in the reader's day as work;
- it rang the evening before as if the reader had to do it;
- *"What am I waiting on?"* had nothing to read.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **An `Owed` source on `TaskSet`: who owes it** | Done, Later, Undo, sync and the laptop work as for every task, as ADR-0194 found for replies. One widening step | The planner must keep it out of placement and give it its own ring |
| A `ReplyVia::Owed` on the existing reply source | No new variant | Everything that reads a reply (the *Get back to* group, its rings) would take it for someone the reader must answer |
| A new op, `OwedNoted` | Nothing else to filter | A second kind of to-do with its own done, drop and later. Two ways to do one thing |
| A plain dated task, as before | No schema change | Placed as the reader's work, rung the evening before, and unanswerable |

## Decision

1. **`TaskSource::Owed { person }`** (schema 40 → 41, a widening step).
   - `person` is the name as the reader typed or said it.
   - Nothing about the person is collected, inferred or read from a
     message. It is what anyone writes on a to-do list.
2. **The title is the question it will ask**:
   - *"Did Arjun send the deck?"*;
   - *"Did Kabir share the mocks?"*, *"Did Mom bring you the charger?"*,
     with the verb the reader used;
   - *"Did Priya pay 500?"* when the thing is an amount, and *"Did Rahul
     pay you back?"* for *"Rahul owes me"*;
   - *"Did Priya get back to you?"* when nothing was named.

   Ticking it means it came. A day said with it is when it is due from
   them, so it is read as a deadline whether it was said with *by* or
   not. On Today it is a dated task in *Due soon* until a group of its own
   is drawn for the owner.
3. **Not placed and not rung as the reader's deadline.**
   - It is kept out of the day's rows, out of *can wait*, and out of
     ADR-0193's evening-before and morning-of rings.
   - It has **one ring on its day**, its title as the words:
     - at the time said, *"Due at 5:00 pm. Tick it if it came."*;
     - with no time, or a time in the sleep hours, at the deadline
       morning, *"Due today. Tick it if it came."*;
     - a time the reader gave it with *Later* is its ring instead.
   - The ring is handed to the phone up to six days ahead like any task
     ring (ADR-0189), with *Done* and *Later* on it.
4. **Ask reads it** from these forms:
   - *"Arjun owes me the deck by Thursday"*;
   - *"waiting on Priya for the numbers by Friday"*;
   - *"waiting for the report from Kabir"*;
   - *"Arjun will send the deck on Monday"*.

   It is offered with or without a date, as a reply is. A name is one to
   three words; a pronoun, a determiner or a thing (*waiting for
   results*, *the client owes me*) is no name, and those words stay a
   plain to-do in the reader's own words. *"What am I waiting on?"* and
   *"Who owes me?"* are answered from the open ones, soonest due first,
   and the answer's door is the to-do list. *"Who is waiting on me?"*
   stays the replies the reader owes.
5. **On the wire**, the task's `reply` object carries `{person, via:
   "owed"}`, and `task_set_op` takes `via` `owed` to build the source.
   Every surface path that already sends a reply back when it rewrites a
   task (ADR-0194 §Consequences) therefore sends this back too, and **no
   surface changes**. The name `reply` is wider than it was: on the wire
   it is *who the task is about*.

## Consequences

- Handing work off becomes one sentence, and the reader is asked on the
  day rather than having to remember.
- The log now holds names of people who owe the reader something, as it
  holds people the reader owes a reply. They leave with the reader's
  archive and are theirs.
- `reply` on the wire's task means one of two things, told apart by `via`.
  A surface that shows *Reply* or *Open chat* for any task with a `reply`
  would be wrong. None does today: the *Get back to* rows come from the
  core's own list, which reads only the reply source.
- **Forecloses:** nudging the other person. Saekhi never writes to Arjun.
  A message to him is the reader's own, through the share sheet.
- No migration. Old ops have no `Owed` source and mean what they meant.

## Revisit when

- The owner approves a drawing of a *Waiting on* group on Today. The rows
  then move out of *Due soon*.
- Readers tick these without the day's ring having helped. Then the ring
  may move to when the reader's work day ends.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
