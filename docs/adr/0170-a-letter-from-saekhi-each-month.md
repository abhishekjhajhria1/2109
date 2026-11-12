# ADR-0170: A letter from Saekhi, each month

- **Status:** Accepted - 12 Nov 2026. Built the same day; tested in the
  core, at the wire and on the sheet, and walked with the real core.
  **Not yet on a device.**
- **Date:** 2026-11-12
- **Deciders:** the owner, with Claude. The decision is the owner's, 28 Oct
  2026 (`dec-growth-view`): *growth is shown three ways - the Atlas as a
  map of what they know, plain facts from their record, and a letter from
  Saekhi, monthly or yearly; never ranks, badges or streaks.* Built at
  *"Continue"*. Plan step M44.
- **No schema change:** the letter is read from the log, never stored.

## Context

The record holds a month of a reader's life - practice by skill, exercise
sessions, days with reviews, tasks finished, spending, classes - and the
app showed it only as separate counts on separate screens. A letter says
it as a whole, once a month, the way someone who kept an eye on the month
would write it.

Close choices:

1. **Monthly or yearly first.** The owner said either. A year needs a year
   of use; nobody has one. **Monthly**, with this month so far one tap away
   so a new reader sees it fill.
2. **Comparisons.** Comparing with other people is out (`taste`, no
   ranks). Comparing with the reader's own month before is useful when it
   grew and stings when it shrank. **Only upward**: *"More than
   September's 1 h"* is said; a quieter month is never told it was less.
3. **The voice.** `dec-voice-choice` wants formal, warm or firm. The
   reader's tone (`ToneChosen`: Plain, Warm, Roast) already exists and is
   chosen in Settings; **the letter uses it** - its opening and closing
   change with it - rather than adding a second setting that means the
   same thing.
4. **Classes.** Attendance is kept as counts, not dated marks, so it
   cannot be cut to a month. It is said as it stands, *"so far"*, and only
   when the month has other things in it.

## Decision

`crates/core/src/letter.rs`: `write(record, now, offset, Month::Last |
Month::This) -> Letter { month, so_far, opening, lines, closing, signed,
empty }`. A line per part of the record that has something in it:

- *"You practised for 4 h 15 min: Guitar 3 h 30 min, Sketching 45 min.
  More than September's 1 h."*
- *"You worked out 2 times, 1 h 45 min in all."*
- *"You studied on 14 days, 320 cards in all."*
- *"You finished 23 things on your list."*
- *"You logged ₹8,400 of spending, most of it on food."*
- *"Across your classes, 42 of 48 attended so far."*

An empty month: *"Little of October is in the record, and that is all
right: a month can be quiet."* (Roast: *"October left almost nothing in
the record. Bold."*). Openings and closings by tone - Plain *"Here is
October, from your own record." / "November starts fresh."*; Warm *"October
was yours..." / "Be kind to yourself in November. Nothing you did is
lost."*; Roast *"October, by numbers you cannot argue with." / "November
is blank. Make it interesting."*. Signed with the name the reader gave
Saekhi.

Surfaces: `Session::letter`, `brain_letter(handle, now, offset,
this_month)`; **You** has *A letter for October* opening the letter, with
*November so far* one tap away; **Ask** answers *"how was last month"*,
*"how is this month going"*, *"how was October"*, *"my letter"* with the
opening and the lines, and a door to the whole letter.

## Not done, said plainly

- **Not on a device.**
- No yearly letter yet; no notification on the first of the month.
- What was kept (notes, screenshots, links) and goals met are not in it
  yet.
- Attendance cannot be cut to the month (counts, not dated marks).

## Revisit when

- Testers read it: if the first of the month is when they want it, a quiet
  notification then, behind the existing nudge limits.
