# ADR-0184: Needs you - Today shows the day, and what waits on a tap is behind one row

- **Status:** Accepted - 18 Nov 2026. Built the same day: the row and the
  sheet in `app/lib/screens/needs_you.dart`, tested against literal core
  answers (`app/test/needs_you_test.dart`), the camera's Today frames
  redrawn. **Not on a device.**
- **Date:** 2026-11-18
- **Deciders:** the owner, with Claude. On 16 Nov 2026 the owner said *"I
  believe another restructuring of app can be done and things can be
  improved alot"* and *"let's not only keep this for students let's build
  it for managers working in any industry"* (`q-restructure`,
  `dec-beyond-students`). A drawing was made for a yes
  (https://claude.ai/artifact/P59BT8kKuA8YvFa8mU7DFs); on 18 Nov the owner
  said *"Continue building"*, read as yes to its first step. The drawing's
  three questions are still open.
- **Builds on:** ADR-0157 (ready for your go-ahead), ADR-0158 (Today minimal
  and true), ADR-0159 (Day and Week), ADR-0145 (the week in view), ADR-0169
  (what can wait), ADR-0182 (while you were busy), ADR-0183 (your own rules).
- **No schema change.** Nothing new is recorded; cards moved.

## Context

Since ADR-0158 made Today *the hour's light, the core's sentence, a Now card
and the day as a timeline*, eight features each added a card under Now:
while you were busy, what you watch, Saekhi's offers, ready for your
go-ahead, the week in view (with a class at risk and what's in the way),
what can wait, your rule, first steps. Each was right alone. Together, on a
day with two offers, the day's own timeline started a full screen below the
fold in the camera's 412-wide frame - the thing Today exists to show was the
thing least seen.

Most of those cards are one kind of thing: something prepared that waits on
a yes, a reply or a choice. A working person's day - the owner's next
readers - adds more of that kind (people to get back to), not less.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Today keeps the day; what waits on a tap goes behind one counted row** (chosen) | The day rises a screen; one address for "what does Saekhi want from me"; each card unchanged; scales to a working day | One more tap to answer an offer |
| Collapse each card to one line on Today | Everything still on the screen | Eight one-liners is still eight things above the day |
| Let the reader hide cards (the bands' composition, ADR-0081) | The reader decides | Hidden is not answered; an offer missed is worse than one a tap away |
| A fifth tab for it | Very visible | The bar was settled at four (ADR-0159); a tab for a list that is empty most of the day |

## Decision

1. **Today draws, in order:** the date, the switch, the core's sentence (and
   now, under it, the reader's own rule when it is why study is thinner),
   the day's arc, Now and what to do next, Add, **one *Needs you* row**,
   what is about right now - the stop sign, what cannot be missed, the
   invitation to set up the week until it is - then the bands.
2. **The row** says how many things wait and of which kinds - *2 things need
   you · Ready for your go-ahead* - and is **absent when nothing waits**,
   which is most of the day. It closes over an answered thing with the
   go-ahead list's own 200 ms rather than jumping.
3. **The sheet** holds, in Today's old order: while you were busy, ready for
   your go-ahead, a class at risk and what's in the way, what you watch,
   Saekhi's own offers (the look-backs, the week's offer, a paused nudge,
   something brought back), what can wait. Every card is the same widget,
   reading the same answer and writing the same op on the same tap. It is
   live: a card answered there goes from there. Emptied, it says *Nothing
   waits on you* rather than going blank.
4. **The count is each card's own filter**, exposed beside the card
   (`TodayLife.taps`, `Watching.found`, `WardCard.count`), so the row and
   the sheet read one answer and cannot disagree. It is a sum of what is
   drawn, not a rule about the reader; the core decides every item.
5. **The week's cards move to the Week side** of the switch, above the week
   ahead: today's exercise, what keeps moving, a heavy week ahead, how full
   the week is.

## Consequences

- On the camera's Today, the timeline starts about a screen higher.
- `TodayLife` takes a `part` (`now`, `taps`, `week`, `all`); `all` is the
  old behaviour and what any other caller gets.
- `_Ward` is now `WardCard`, public, so the sheet can draw it.

## Not done, said plainly

- **First steps stay on Today**, against the drawing. They are a new
  reader's first minute (`dec-first-minute`); behind a row on day one they
  would be the one thing a newcomer must find.
- **Notes, what you asked to come back to and curiosity are still bands on
  Today.** The bands are the core's composition in the reader's own order
  (ADR-0081); moving them to You and Path changes that, and is the next
  step, not this one.
- **Settings is still one sheet.** Its rooms are a later step of the drawing.
- **Nothing for a working day is built here** - day one's first question,
  work hours, a meeting block, people to get back to. Those wait on the
  drawing's questions 2 and 3.
- **The sheet has no camera frame**, only widget tests.
- **Not on a device.**

## Revisit when

- The owner, using it, finds an offer they missed because it was behind the
  row - then the row should say more, or one urgent kind should stay out.
- *Needs you* is empty nearly always for real readers - then the row is
  enough and nothing else needs to move.
