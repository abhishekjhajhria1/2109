# ADR-0194: A person to get back to is a task with a reply source, reminded when the busy stretch ends

- **Status:** Accepted - 7 Dec 2026. Built in the core, at the boundary and
  on Today, tested; **not run on a phone**.
- **Date:** 2026-12-07
- **Deciders:** the owner. Shown the replies drawing
  (https://claude.ai/artifact/6dEas1H5JhW7VsT2Hp5zpR) and asked three
  questions, they answered *"Yes, build them (Recommended)"*, *"A: own group
  on Today (Recommended)"* and *"When class/gym/meeting ends
  (Recommended)"* (`q-replies-look`, `dec-reply-reminders`). Built by Claude.
- **Builds on:** [ADR-0103](0103-tasks-and-a-day-the-core-plans.md)
  (tasks), [ADR-0104](0104-words-to-listen-for.md)
  (a task's source), [ADR-0116](0116-what-you-said-you-would-do-becomes-a-task.md)
  (Ask writes tasks), [ADR-0182](0182-messages-while-you-are-busy.md) (While you were
  busy) and [ADR-0189](0189-a-reminder-for-a-later-day-rings-without-opening-the-app.md)
  (rings the phone holds). `docs/plans/2026-12-05-the-redo-and-sharing.md`
  Part 6c, item 3.

## Context

Someone writes while the reader is in a class, and the reader means to answer
later. Today nothing holds that. *While you were busy* (ADR-0182) shows who
wrote, but only for a day and only on the phone, and *Done* clears it. A
message shared in offers replies to copy and nothing else. Ask can write
*"reply to Aman"* as a task, but the task does not know it is about a
person, so it is placed and reminded like homework.

The owner said yes to three screens: a *Get back to* group on Today, a sheet
for each person, and *Reply later* on *While you were busy* and on a shared
message. Building them needed one choice about the record and one about when
to ring.

**The record.** A person to get back to has to survive a restart, sync to the
laptop, tick off with Undo and move with *Later* - everything a task does. So
it should be a task. What the task needs on top is *who*, and for the
screens, *which app* and *when they wrote*.

ADR-0033 rejected `PartnerSeen` because an append-only log would carry a
permanent record of another person's habits. A person to get back to is close
to that line, so the line is drawn here:

- **What is kept:** a name the reader saw or typed, the app it came on, and
  the minute the message arrived. That is what anyone writes on a to-do list:
  *"Aman, WhatsApp, 10:12 - reply"*. It is kept only when the reader taps
  *Reply later* or says it to Ask, one person at a time.
- **What is never kept:** anything the person wrote, or whether they write
  often, or when. The message stays phone-only for a day, as ADR-0182 says.
  Nothing about the other person is collected without a tap, and nothing is
  inferred about them.

**When to ring.** The owner chose *when the class, gym or meeting ends*.
*While you were busy* is mostly read after the stretch has ended, so a ring
anchored on when the message came would usually be in the past. The ring is
anchored on when the reader added the person instead.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **A `Reply` source on `TaskSet`: person, app, when they wrote, and where it was added from** | Done, Later, Undo, sync and the laptop all work as they do for every task. One widening step | A source the planner must keep out of placement and deadline rings |
| A new op, `ReplyOwed` | Nothing else to filter | A second kind of to-do with its own done, drop and later. Two ways to do one thing |
| A task with only the title *"Get back to Aman"* | No schema change | The core cannot tell it from homework: it would be placed in study time, and the sheet could not say who or where |
| Keep the message words too | The sheet could show what was asked | Another person's words in a forever log. ADR-0182 keeps them a day; this would break that |
| Ring when the message came, if busy | What the drawing's example showed | Usually in the past by the time the reader sees it |

## Decision

1. **`TaskSource::Reply { person, app, wrote, via }`** (schema 37 → 38, a
   widening step). `person` is the name as the notification showed it, or as
   the reader typed or said it. `app` and `wrote` are set only when Saekhi
   saw the message (*While you were busy*). `via` says where the reader added
   them from: `busy`, `told` (Saekhi had already sent the reader's busy
   reply), `shared` or `said`.
2. **The title is the core's:** *"Get back to {person}"*, when the surface
   sends no title of its own. `task_set_op` takes the person, app, when they
   wrote and `via` (empty or negative is none), and every surface that
   rewrites a task sends them back, as it already sends a note and a line.
3. **A reply is not placed and not reminded as a deadline.** The planner
   leaves reply tasks out of the day's rows, the *Due soon* list and the two
   deadline rings (ADR-0193). They show in their own *Get back to* group on
   Today, the person who has waited longest first.
4. **The ring** (`get_back::reminders`):
   - added during a class, the gym or a busy hour in the calendar: when that
     ends, moved past the next one if they touch;
   - added at any other time: an hour later, moved past any of those;
   - never in the sleep hours: then the next morning at nine, or waking if
     later;
   - a time the reader chose (*Later*, or *"reply to Aman tonight"*) is the
     one ring instead;
   - people whose rings fall on the same minute share one ring, *"Get back
     to Aman and Mom"*. One person's ring has Done and Later; a shared one
     opens Today;
   - a ring already past is not moved on: the person stays on Today until
     ticked.
   Work hours are not busy (ADR-0192). Rings stay within today and the six
   days after it (ADR-0189).
5. **Ask reads *reply to*, *get back to*, *respond to*, *text … back* and
   *call … back*** as a person to get back to, offered with or without a
   time.
6. **Every word is the core's**: the group's lines (*"WhatsApp, while you
   were busy"*), the sheet's (*"Wrote on WhatsApp at 10:12, while you were
   busy"*, *"Reminder at 11:00, when class ends"*) and the rings'.
7. **Opening the chat** is offered only when the person is one of the
   reader's picked people with a number (ADR-0182), through the same
   `chat_link`. Otherwise the sheet has Replied and Later.

## Consequences

- **Easy:** *Reply later* is one tap from *While you were busy*, and the
  person survives *Done* clearing the messages. A shared message gets
  *Reply later* with a name field, because Android does not say who sent it.
- **Every surface that rewrites a task must echo the reply fields**, or a
  *Later* would turn *"Get back to Aman"* into plain homework. The three
  Dart paths that rewrite a task (`inbox.dart`, the tasks sheet's Later and
  its drop Undo) pass them back; a test covers it.
- **The log now holds names of people the reader meant to answer**, with an
  app and a minute. They leave with the reader's archive and are theirs. A
  dropped task keeps its history, as every task does.
- **No migration.** Old ops have no `Reply` source and mean what they meant.
- **Forecloses:** reading who wrote from a shared message (Android does not
  say), opening an app other than WhatsApp's chat, and any reminder driven
  by what a message says.

## Revisit when

- Readers tick people off without ever opening the sheet. Then the group can
  be lighter.
- Readers often tap Later on the ring. Then the hour-later default is too
  soon.
- A real chat connector is built and allowed. Then *Open* can go to any app's
  chat, under its own consent op.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
