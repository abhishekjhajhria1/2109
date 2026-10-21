# ADR-0054: The instrument pass — graphite, your own sky, and every number drawn

- **Status:** Accepted — proposed 10 Sep 2026, built 11 Sep 2026. §6's first §5 (mono capitals for labels) and the graphite neutrals superseded by [ADR-0118](0118-the-calm-look.md) (21 Oct 2026).
  bullet (*writing left Today for You*) superseded by
  [ADR-0110](0110-notes-kept-like-keep-on-today-pinned-archived-labelled-ticked.md),
  17 Oct 2026: notes are a band on Today again, one door, four notes at most
- **Date:** 2026-09-11
- **Deciders:** the user, who asked for slate grey and black instead of blue
  space, and on 11 Sep 2026 chose to finish this pass before building the
  surfaces for ADR-0055 to 0057
- **Builds on:** [ADR-0053](0053-one-voice-per-screen-and-colour-that-only-means-heat.md)

## Context

ADR-0053 took colour off everything that was not a temperature and gave each
screen one display voice. What it left was a quieter version of the same
layout: filled panels of rows, a tile on every row, a chevron at the end of
each, and numbers stated in sentences — `12 things you know will have faded`,
`3 of 48 held`, a grey bar for a review queue.

Two things were still true of that layout:

1. **The ground carried a hue.** The neutrals leaned blue so the paper read as
   "under a night sky". The user asked for slate grey and black, and it is the
   better answer for this product's one colour rule in particular: the less
   colour the ground has, the more unmistakably the five temperatures are the
   only colour on the screen.
2. **Most numbers were said rather than shown.** The core already computes
   things that are pictures — the census is a count per concept, the outlook
   is the forgetting curve run forward, a roadmap is a set of concepts with a
   position each on the map — and the screens turned every one of them back
   into a sentence.

## Decision

### 1. Graphite neutrals, the same five temperatures

Neutrals with almost no hue in both themes: `#f0f1f2` ground and `#111214` ink
on paper, `#050506` ground and `#ecedef` ink on black. The panel still
separates from the ground by value alone in dark (`#141518` on `#050506`).

The five temperatures are the same five, a step deeper on paper so each reads
as ink against a ground that no longer tints it, and a step brighter on black
so they read as light. Unlit is grey in both and is drawn as a ring (ADR-0053).

### 2. Today opens on the reader's own sky

The 84pt band becomes the top of the screen (`SkyTuning.todayHero`, 188pt): the
reader's own concepts at the positions they always hold. The census stands on
its horizon as a **ruler of ticks, one per concept** — a count a reader can
check with a finger, where a proportional bar could only be estimated. When a
review changes the counts, the lit ticks rise out of the horizon: the only
animation on Today, and the only one that means something.

### 3. Every new mark is a picture of a number the core already has

| Mark | What it draws | From |
|---|---|---|
| Census ticks | One tick per concept, lit ones in their temperature | `today.census` |
| Fade line | What would still be held on each day to the exam, with no more study | `Outlook::curve`, which the core already computed and no surface read |
| Queue ticks | One tick per card in a review, the current one taller | the session's own queue |
| Sigil | A roadmap's own concepts, placed by the map's hash, lit where the reader holds them | the content's exam overlay, via `Territory.syllabi` |
| Neighbourhood | A card's concept as a ring, over what it stands on at the reader's temperatures | the map's own `requires` edges, via `Territory.standsOn` |

**The fade line is a floor, not a forecast** (I-30). It can only fall, only
studying lifts it, and it replaces the sentence that said the same thing. It is
drawn in ink, because a count of things held is not a temperature.

### 4. One filled object per screen

The ink **capsule** is the only filled thing on a screen: *Begin review* on
Today, *Show answer* and *Close* in Review. It sits at thumb height; on Today it
floats over the foot of the list, which fades out under it. The four grades are
outlined rather than filled, so after the reveal there is nothing on the screen
competing with the choice.

Everything else is a **ledger**: rows as type between hairlines, on the ground,
aligned to the margin like any other block of type, ending in a drawn arrow
rather than a chevron (`AppRow.flat`). The tiles went with the panels.

### 5. One instrument voice for labels and readouts

Section labels, the words beside a ruler and the units under a figure are IBM
Plex Mono capitals (`Typo.section`, `Typo.instrument`), and a figure read at a
glance is `Typo.readout`. Mono, so a count that changes never makes the line
beside it jump. Fraunces stays the one display voice (ADR-0053).

### 6. What moved

- **Writing left Today for You.** The Notes block and *Say it instead* were the
  second and third doors on the most crowded screen; You is where somebody
  looks for a thing they know they have. This narrows ADR-0050, which reached
  notes from both.
- The *N things will have faded* row became the fade line.
- Path's held count moved from the end of a sentence to a readout beside the
  title, and every stop has an order number.
- The roadmap sheet toggles: a followed roadmap shows its ring and `FOLLOWING`,
  and a second tap drops it (ADR-0055).

## Consequences

- Every golden has to be retaken. The camera fixes Today's date, because the
  eyebrow names the day and a golden that changes every morning fails every
  morning.
- Tests moved with the design: the count displaced from Today's headline is now
  asserted on the capsule; the writing tests moved to You, with one asserting
  Today no longer carries it; the review progress test counts ticks instead of
  measuring a bar.
- Every screen and sheet is on the new layout **except the Atlas**, whose lens
  switch and bottom toolbar still predate it. The sheets followed on 12 Sep
  2026 — concept, notes, note, library, speak, shot, share and the curious list
  — with their tiles gone along with their panels.
- **The extension moved with it** on 12 Sep 2026: `popup.css` and the hand-kept
  copy in `content.js` carry the graphite values, and the popup preview was
  regenerated from them. The palette now lives in three places, which is how it
  drifted for a day; one source generating the other two is owed.
- The shell draws a scroll-edge fade under the status bar on every
  destination, found on the emulator when scrolled text slid under the clock —
  a state the camera never photographs, because it shoots screens unscrolled.

## What was considered and rejected

**Glow, HUD brackets, gradient borders, glass on content.** Rejected for the
reason ADR-0053 gives: in this product an unearned visual emphasis is an
unearned claim.

**A percentage readout on Path.** It would set beautifully and it is a score.
`03 / 48 HELD` is the same fact and cannot be a leaderboard entry.

**Interpolating the fade line on the surface** between the two outlook numbers
that already crossed the boundary. Rejected: it would draw a curve the
forgetting model never produced. The core's points are drawn as they are.

## Revisit condition

When a screen needs a second filled object — two primary actions genuinely of
equal rank — the one-capsule rule needs a second form rather than an exception.
