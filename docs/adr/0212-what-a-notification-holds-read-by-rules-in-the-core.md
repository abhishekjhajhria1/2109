# ADR-0212: What a notification holds, read by rules in the core

- **Status:** Accepted
- **Date:** 2026-12-12
- **Deciders:** The owner, Abhishek. They chose the notification catch's
  rules as one of the core four on 11 Dec (*"Notification catch, core
  (Recommended)"*, `dec-core-four`). On 12 Dec they said *"Well build the
  core but we will soon be using AWS to host a small model..."*
  (`dec-build-core-four`). Claude built it.

## Context

A student's day changes through notifications:

- *"CS group: DBMS lab moved to Thursday 2 pm"*;
- *"Accounts: Semester fee due 20 Dec"*;
- *"Riya: can you send me your DBMS notes?"*

By evening they are gone from the shade. Plan 2026-12-11 section 1 asks for
two halves:

- the phone reads notifications from more apps;
- the core says what each one holds.

The phone half widens what Saekhi reads, so it waits on its drawing and its
own ADR. That ADR will also supersede ADR-0182's busy-stretch limit and
rewrite AGENTS.md rule 4's paragraph. The core half needs neither, so it
goes first.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Rules in the core, offered for a tap** (chosen) | Offline and free on every phone. The same answer on every surface (I-9). Every catch can be explained. A notification's words never leave the phone | Rules miss what they were not written for. Hinglish beyond the common words reads as nothing |
| A hosted model reads each notification | Reads anything | Every notification leaves the phone. It costs per message and needs a network. The owner's AWS question (`q-aws-model`) is open, and a model could add to rules later rather than replace them |
| Apply changes on their own (move the class, clear the day) | Fewer taps | A wrong catch moves a real class. Plan section 2 (*Change the day itself*) is not built or drawn. Offering first is what rule 4 asks for |

## Decision

1. **`catch::caught` is a query.** It reads one notification: its app,
   title, text and when it was posted. It returns at most one catch:
   - a **date**;
   - a **change**: cancelled, moved, postponed or holiday;
   - an **ask**.

   It writes nothing and sends nothing. It keeps nothing between calls.
   `Session::caught`, `brain_caught` and the WASM `caught` give it the same
   answer on every surface.
2. **Every catch is an offer.**
   - **Add** makes a task with the existing `TaskSet`. It carries a title
     the core chose, and a due or planned time.
   - **Move** names the reader's task or course and the new time.
   - **Clear** names the class it cancels (`class_at`), or the day.

   *Move* and *Clear* write nothing yet: they wait for plan section 2.
3. **An ask is never answered.** *Send me your notes* becomes the offer
   *Send your notes to Riya - add it?*. Nothing in a catch can send. This
   holds AGENTS.md rule 4's line that a message's words never drive an
   action.
4. **These are never caught**, whatever dates they carry:
   - login codes;
   - promotions (*50% off till Sunday*, *use code*, *sale*);
   - forwards;
   - bank and UPI alerts;
   - order updates.

   Old news is not caught either: a day already gone.
5. **It is matched against what the reader has.**
   - **A course** matches by its whole name, or by a word of its name no
     other course shares. Generic words (*engineering*, *lab*) don't count.
   - **An open task** matches when two or more of its words say which task.
     *Pay* and *submit* don't count: they open every task.
   - A cancel that names no course of the reader's, or names one with no
     class that day, is not their news and reads as nothing.
   - A date for a task already due at that time is not new: nothing is
     offered.
6. **Hinglish the common way**, before the date reader:
   - *aaj* is today, *kal* is tomorrow, *parso* is the day after;
   - *5 baje* is 5 pm (1 to 7 is the afternoon, 8 to 11 the morning);
   - *nahi hogi*, *cancel hai*, *chutti* and *bhej do* are read.
7. **The words are the notification's own**, cut to a line. The core adds
   who it is from and the offer as a question: *CS 3rd year: DBMS lab moved
   to Thursday 2 pm - move it?*. The time is said once, in the core's words
   (`intentions::when_words`, shared with Ask's reading).

No op and no schema change.

## Consequences

- Fifty-three real-shaped notifications are read as a reader would read
  them. They cover a college's mail and ERP, a class group in English and
  Hinglish, people asking, and what must never be caught
  (`catch::tests::fifty_real_shaped_notifications_are_read_as_a_reader_would`).
- Nothing on the phone calls it yet. `MessageWatch.kt` still reads only
  messaging apps, only in a busy stretch, and keeps nothing past a day
  (ADR-0182).
- These wait for their own ADR and the drawing:
  - reading every app;
  - the per-app list;
  - `TaskSource::Caught { app }`;
  - keeping the raw text for seven days.
- Calendar meetings are not matched yet. `Session::meetings` has their
  titles only with `SignalAllowed { meeting_titles }`, and a catch would
  need the phone's busy times handed in.

## Revisit when

- The phone side is drawn and its ADR is written.
- A hosted model is chosen (`q-aws-model`): rules first, the model for
  what they read as nothing, never a notification sent without the
  reader's yes.
- Readers' real notifications show a kind of catch the rules miss, or a
  catch that is wrong.
