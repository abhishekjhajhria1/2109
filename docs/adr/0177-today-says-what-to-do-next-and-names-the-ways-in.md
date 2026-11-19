# ADR-0177: Today says what to do next, and names the ways in

- **Status:** Accepted - 13 Nov 2026. Built the same day; tested in widget
  tests and the camera. **Not yet on a device**, and not yet watched in a
  student's hands.
- **Date:** 2026-11-13
- **Deciders:** the owner, with Claude. The clearer screens were drawn on
  10 Nov (https://claude.ai/artifact/2vsAruucJYQ68pBXUEWQie: *'Next' is its
  own card with one big Start button*; *'Add' has four labelled buttons ... so
  it is no longer an unlabelled circle floating over the page*). On 12 Nov the
  owner said *"Do what you can"*; on 13 Nov, *"Continue and please make app
  look clean calm minimal and more effective so students actually use it"*.
- **Supersedes in part:** ADR-0074 (the capture key in the foot, the same size
  in the same corner every day). The capture sheet itself stays.
- **Builds on:** ADR-0158 (Today minimal and true: one filled button), ADR-0176
  (first steps), `q-plain-words` (*it is not clear what to do*, *things are
  hard to find*).
- **No schema change.**

## Context

Two things on Today failed the question a student opens it with - *what do I
do now?*

1. **While a class was on, the next thing to do was a small row inside the
   class's card.** The card said *Now · Physics*, and *Begin review* sat under
   it as a quiet row. The one action on the screen looked like a footnote.
2. **The way to put something in was a round key with a microphone on it,
   floating in the corner**, opening a list of eight. Nothing said it was for
   notes, photos or reminders; walking day one as a student read it as voice
   only, or as decoration.

## Decision

### 1. *Next*, as its own card, when now has nothing to press

A class, the gym, a rest and a busy hour are gone to, not pressed
(`_Now.acts`). When the block on now is one of them, the first thing that
**can** be pressed stands under it as its own card:

- cards due: a card headed *Next* holding the review capsule;
- otherwise the next block with an action (a topic to learn, a task to open,
  a practice to start), drawn as the Now card draws a block that has not
  started: *Next · 2 pm · in 3 h*, with its button.

When the block on now has its own action, nothing changes: its button, and the
review as a quiet row under it - **still one filled button on the screen**.

### 2. A block's action is the width of its card

*Start*, *Begin review*, *Open*: full width, not a small pill at the left. The
answer to *what do I do now?* is the biggest thing on the card.

### 3. *Add*: four labelled buttons in the page

Under the Now and Next cards: **Note** (a blank note), **Reminder** (the list,
where a thing to do gets a date and a time), **Photo** (Android's picker, then
the review a shared image goes through), **Speak** (say it, read it back,
keep it). Each is a 64 pt tile with its word under its mark; four across while
the longest word fits a quarter of the width at the reader's text size, two by
two when it does not (`AddRow`).

The round key is gone from Today's foot. The other ways in - recording a room,
scanning a page, a PDF - stay in the capture sheet, reached from You's key and
from Ask's *Go to*.

The row is part of the spine (ADR-0081 §2): no composition removes it, so a
reader can never compose away the door.

### Not changed, and still the owner's

*Ready for your go-ahead* (their word), the season beside the date (ADR-0092),
and the arc of the day stay as they are. The drawing proposed a thin line for
the arc and *Waiting for your yes*; neither is built without a yes.

## Options considered

| Option | Why not |
|---|---|
| Keep the floating key and add labels around it | Two ways to do one thing (AGENTS.md), and a label beside a floating circle still covers the list |
| One labelled *Add* button opening the sheet | The decision the sheet asks (which of eight?) is the one students stall on; four named doors answer it for what they reach for most |
| Make the review the bottom capsule on a full day too | It sat in the foot only when Today had no Ask box; with the Ask tab, the page is where the eye already is, and a card says *Next* in words |
| Show *Next* even when now has its own action | Two filled buttons, and two answers to one question |

## Consequences

- `test/capture_test.dart` checks the four, their size, two by two at 200% on
  a small phone, and that a tap opens what each names; `compose_test.dart`
  checks the empty composition still leaves the row.
- The camera's Today shots were re-recorded (only Today and the panes that
  hold it changed).

## Not done, said plainly

- Not on a device; not watched. The recommendation stands: five students, ten
  minutes each.
- Reading the reminder list's sheet from *Reminder* is one more tap than a
  sheet that opens straight on a new reminder; if testers miss it, that sheet
  is the next change.

## Revisit when

- A tester looks for a way in the four do not name (a PDF, a recording), or
  presses *Next*'s card expecting something else.
