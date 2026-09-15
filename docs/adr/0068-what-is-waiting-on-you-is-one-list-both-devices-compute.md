# ADR-0068: What is waiting on you is one list, and both devices compute it

- **Status:** Accepted
- **Date:** 2026-09-16
- **Deciders:** the user, asking that once the second brain has reached the
  phone, what they have to do that day - or have left for a while - reaches the
  browser, is suggested there, and is reminded, with the choice left to them
- **Builds on:** [ADR-0035](0035-the-promise-and-the-refusal-of-the-streak.md)
  (escalation is of specificity, never of pressure),
  [ADR-0066](0066-a-video-carries-its-length-and-a-capture-can-ask-for-you-later.md)
  (reminders), [ADR-0067](0067-projections-fold-in-the-order-things-happened.md)
  (two devices holding the same ops agree)

## Context

Every piece of the answer already exists, in a different place:

- **Reminders** (ADR-0066) are ops, but each one only ever fired as an alarm on
  the device where it was set.
- **The Plan** answers "what should I do with the next twenty minutes", and by
  design leaves out anything that does not fit.
- **Today** shows counts - cards due, minutes to read - and never names the
  thing somebody asked to come back to.
- **The fading page** lists what is slipping, and is reached only from a
  notification.

Nothing answered the question somebody has when they sit down at a laptop:
*what is on me today?* And nothing crossed from the phone to the browser except,
from Phase 2 on, ops.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **The phone computes the list and sends it** | The browser needs no content at all | Stale the moment the reader does anything on either device. A second source of truth, which I-9 exists to forbid. The browser cannot tick anything off while the phone is out of reach |
| **Ops cross; each device computes the list with the same core** | One implementation. Acting on either device changes both lists the next time they meet. Reminders set on the phone arm themselves from the log | The browser counts only the cards its own content bundle knows about |
| **A to-do op the reader types** | Tasks that are not captures | A new concept and a schema change nobody asked for. A capture with a reminder already *is* the reader's own ask |

## Decision

### 1. One Query: `Session::to_do(now, utc_offset_minutes)`

Four kinds, **in the order Today already argues for** - what is being lost, then
what was asked for, then what is due, then what has waited:

| Kind | What is listed | Row count |
|---|---|---|
| `fading` | Concepts measurably slipping, led by the one closest to gone | one row |
| `asked` | Captures in the inbox or Later whose reminder falls **before the reader's next midnight** - later today, or already past | one row each, oldest ask first |
| `review` | Cards due, the same number Today shows | one row |
| `waiting` | Inbox captures saved **a week or more ago** with no reminder | at most three named, oldest first; the rest counted |

- **Today ends at the reader's midnight**, not UTC's. It takes the offset for the
  same reason `kept` does: the core holds no timezone.
- **A week** is where "later" has plainly become "left". Said on a Monday, later
  usually means this week; anything shorter would call yesterday's saves
  neglected, which the data cannot support.
- **Three named**, for the Plan's reason: twenty neglected saves in a list are a
  reproach, not a choice.
- **Later is a decision, and a reminder is a date.** A capture moved to Later, or
  given a reminder for another day, is not "waiting" - the reader already said
  what they meant.

Every row arrives worded. One sentence summarises the whole list for a
notification, and there is no sentence at all when the list is empty.

### 2. Nothing crosses devices but ops

The phone does not send the browser a list. It sends ops, through the exchange
ADR-0069 describes, and the browser asks its own core. Both devices hold the same
ops and fold them in the same order (I-50), so the list is the same list - and it
stays right when the reader archives something on the laptop an hour after the
phone last saw it.

### 3. Delivery on the browser

- **A reminder speaks at its minute**, exactly as ADR-0066 built it. After every
  exchange the browser re-arms reminders from the log, so one set on the phone
  rings on the laptop.
- **The day's list shares the companion's single unprompted word per day**, in
  the reader's routine window. A Notice wins that slot when there is one; a day
  with neither says nothing. The list does not buy a second interruption.
- **The notification opens the list**, never by itself. On the page each row
  offers *Open*, *Tomorrow* (a `ReminderSet`), *Done* (archive) and *Not today*.

### 4. The choice is the reader's, and only decisions are ops

*Tomorrow* and *Done* are decisions about a capture, so they are ops and reach the
phone. *Not today* hides a row on this device until the reader's next midnight
and is kept in storage beside `lastNudgeDay`: which rows somebody waved away this
afternoon is delivery exhaust, and an append-only log that records it stops being
worth reading.

### 5. The phone shows the same thing

Today on the phone names what the reader asked to come back to, and the library
sets a reminder with the same three choices the browser offers.

**No schema change.** Every op this needs already exists.

## Consequences

**What this makes easy.** Whatever the reader dumps into the second brain on
either device is on both lists the next time the devices meet, and ticking
something off on one ticks it off on the other.

**What it costs.**

- *The browser knows less content than the phone.* A path downloaded on the
  phone adds fresh cards the browser's bundle has never heard of, so the browser's
  review row can be lower. Every reviewed card is in the log and counted on both.
- *A reminder due while both devices are asleep* is delivered by whichever wakes
  first, and once per device. Two devices each saying a thing once is the price
  of neither needing the other to be awake.
- *The phone does not notify.* The app has no notification dependency, and adding
  one is a separate decision. The phone shows the list; the browser rings.

**What it forecloses.** Nothing. A typed to-do is still open, below.

## Revisit when

- Readers ask to add things that are not captures. That is a `TaskAdded` op and
  its own ADR.
- Notifications from the extension are turned off at a noticeable rate. That is
  the reliable signal ADR-0035 names that this has become pressure.
- The phone needs to ring. Then the app takes a notification dependency, and
  this ADR's third consequence is superseded.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
