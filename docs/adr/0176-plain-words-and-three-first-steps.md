# ADR-0176: Plain words, and three first steps on Today

- **Status:** Accepted - 12 Nov 2026. Built the same day; tested in the
  core, across the C and WASM boundaries, and on Today and Path in the app
  and the camera. **Not yet on a device**, and not yet watched in a
  student's hands.
- **Date:** 2026-11-12
- **Deciders:** the owner, with Claude. The owner asked on 10 Nov 2026
  *"What else can be done to make it more usable and understandable"* and
  chose, of four, *it is not clear what to do* and *things are hard to find*
  (`q-plain-words`). The clearer screens were drawn for approval
  (https://claude.ai/artifact/2vsAruucJYQ68pBXUEWQie). On 12 Nov, after a
  list of what remains with this recommended first, they said *"Do what you
  can"*.
- **Builds on:** ADR-0156 (day one asks four questions), ADR-0158 (Today
  minimal and true), ADR-0159 (the frost build), `dec-first-minute`.
- **No schema change.**

## Context

Walking the app's day-one frames as a new student (10 Nov) found that
Today, after the four questions, says *"Integers next: 38 concepts stand on
it"* and offers nothing that makes the plan real; Path says *"0 of 41 held"*;
and at 200% text on a small phone Path breaks its own words (*"1 hel / d"*,
*"ahea / d"*).

## Decision

### 1. Three first steps, decided by the core

`start::first_steps` answers a new reader's three steps, each done by what
the log already holds:

| Step | Done when |
|---|---|
| **Add your timetable** - "Take a photo of it. Your classes go into your day." | any weekly thing has times |
| **Keep one thing** - "Share a screenshot or write a note. Saekhi finds the dates in it." | a note, a page or a screenshot is kept |
| **Learn your first topic** - "Integers, about 5 minutes. 38 other topics build on it." | any topic has been met |

The list is empty once all three are done, and the card goes. A done step
stays as a tick until then, so the reader sees how far they came.
`brain_first_steps` carries it to the phone; the C and WASM answers are
compared.

### 2. *Start here* on Today

At the top of Today, under the safe-start notice and above *what to do
now*: *Start here*, *1 of 3 done*, a thin bar, and the three rows. Each row
opens what it names - the timetable import (`showQuarterly`: a photo, a
file, a link or typed), the capture sheet, the topic. A done row opens
nothing. Every word is the core's.

### 3. Plain words where nobody's choice is overruled

- The lead: *"Integers next: 38 **other topics build on it**."* (was
  *"concepts stand on it"*).
- Path and the share card: *"1 of 41 **learned**"* (was *held*), and the
  figures *learned*, *ready to learn*, *ahead*.

**Not changed, and asked instead:** *Atlas* and *go-ahead* are the owner's
own words, and the season beside the date (*End of Heat*) is ADR-0092's
decision. Each stays until the owner says.

### 4. Path keeps its words at 200%

The two captions under the path line wrap onto two lines rather than
squeezing the first until it breaks mid-word; the three figures stack as
full-width rows when the longest word, measured at the reader's text size,
would not fit a third of the card.

## Options considered

| Option | Why not |
|---|---|
| A tutorial on first launch | A tour before anything happens is what `dec-first-minute` refuses: one useful thing now, setup a bit at a time |
| Steps decided in Dart | Rule 3: whether a step is done is a reading of the log, the core's to answer |
| A dismiss button on the card | Three steps that each make the plan real are worth doing; a reader who does them sees it go |
| Rename Atlas and go-ahead now | They are the owner's words; changing them without a yes is the mistake `founder-advisor` lists |

## Not done, said plainly

- **Not on a device, and not watched.** The recommendation stands: five
  students, ten minutes each, before more is built on guesses.
- The rest of the drawn screens - Today on a full day as one Next card with
  one Start, the four labelled Add buttons, Ask's *Go to* list, You's counts
  only when there is something - are not built yet.
- The season label, *Atlas* and *go-ahead* wait on the owner.

## Revisit when

- A tester skips a step or does it somewhere the core does not count
  (a timetable kept as a note, say).
