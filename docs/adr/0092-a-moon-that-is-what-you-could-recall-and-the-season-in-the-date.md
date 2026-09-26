# ADR-0092: A moon that is what you could recall, and the season in the date

- **Status:** Accepted — **built 26 Sep 2026** through the core, both
  boundaries and Today, and seen on the emulator: a Frontend reader's new moon
  on *SAT 26 SEP · AUTUMN EQUINOX*, then an 11% crescent after one answer.
  Answers the owner's request the same day, and builds ADR-0087's N3, which
  was still proposed
- **Date:** 2026-09-26
- **Deciders:** the owner (*"today's top area - add something good and cool,
  maybe something that a Japanese anime artist might have added"*), with Claude
- **Builds on:** [ADR-0087](0087-ink-paper-and-the-seal.md) (ink, paper and
  the seal: every effect shows something real),
  [ADR-0058](0058-the-sky-is-the-path.md) (the sky is the path),
  [ADR-0054](0054-the-instrument-pass.md) (every mark a number),
  [ADR-0029](0029-the-four-calibrations-and-the-exam-floor.md) (the floor)

## Context

The top of Today is the reader's sky: a star per concept on their paths, the
census standing on its horizon, the date and the path's name above. On a
first morning it is dust and rings, and the owner asked for something an anime
artist would add.

What an anime artist adds to a night sky is not a mystery: **a moon**, drawn
large and crisp as the one thing in the frame the eye goes to first, and **the
season**, because a Japanese calendar marks the day by it. ADR-0087 had
already refused the costume version - blossoms, waves, a seasonal skin - and
set the rule this has to pass: every effect shows something real.

## Options considered

| Option | Pro | Con |
|---|---|---|
| The real moon, tonight's phase | True, and full on the owner's tsukimi weekend | In a sky where every star is data, a moon that is not would be read as data - *why is my moon full? I have not studied* - and be the one mark that lies |
| **A moon whose lit share is what the reader could recall now** (chosen) | The product's whole subject in one shape: it waxes with every answer and wanes between them, because memory does | A number that needs a key |
| A moon lit by the share of concepts touched | Simple | The census ruler already counts that; and a touch is not a memory |
| Shooting stars when a concept is lit | Striking | Review's session close already ignites what moved (ADR-0087 #3); particles are refused there |
| Kanji on the screen | Unmistakably Japanese | No CJK face is bundled (ADR-0086), and a script most readers cannot read is decoration |
| **The solar term beside the date** (chosen) | A true fact about the day, kept by the Japanese, Korean and Chinese calendars alike | Needs a table, not a formula; and it is not India's own calendar, whose sankrantis are sidereal steps of thirty degrees |

## Decision

### 1. The moon is how much of the path you could recall right now

`Session::within_recall`: the mean probability of recall across everything
the chosen paths cover, **weighted by exam weight**, for the reason
`Outlook::covered` is (an unweighted share is wrong in the reassuring
direction). It is the outlook's own sum asked at *now*, so it needs no exam
date. Today's answer carries it as `recall`, null with no path.

**Only what the forgetting curve can speak for counts.** A concept adds its
recall once a card about it has been answered (`Knowledge::recalled`), and
nothing before. A page saved about it is exposure, not memory: with
`Knowledge::recall` - which answers 1.0 for a concept with nothing answered -
two saved pages made an 80% moon, and a test now holds that at 0.

It is new on day one, waxes with an answer, and wanes between them. Nothing in
it is consecutive, so there is nothing to break (the anti-streak rule); and it
leads with what is being lost, which is the one urgency this product allows.

### 2. Drawn as a manga artist draws a moon

- **Screentone** on the side in shadow: ink dots on a 45° grid, the printed
  way to make a tone with nothing but ink, so the moon lives on paper and in
  the sky with one drawing.
- **The lit side clean**: the page's white on paper, moonlight in the dark,
  where it glows - stars glow in the sky and never on paper.
- **An inked limb** round the whole disc, so a new moon is still a moon - over
  the light on paper, where without it a crescent is only a gap in the dots,
  and under it in the dark.
- A few crater rings on the lit side, fixed like the real moon's: the
  difference between a moon and a pie chart.
- **The lit area is the share**, not only the silhouette: the terminator is
  half an ellipse of width `r·|1 − 2·lit|`, so 25% covers a quarter of the
  disc. A test samples it.
- Waxing, lit from the right, as the moon is seen from India and Japan.
- **Under the stars, over the threads.** A star that falls on the moon is cut
  out of it with a ring of ground, as tone is cleared from behind a figure,
  and stays tappable. Radius 23pt, its limb on the margin the path's name ends
  on; never scaled with type, because it is part of the picture.

### 3. It moves only when the answer moved

The lit share tweens over `D.census` on the one curve - the same time the
ticks rise - so a review's effect reads as one consequence. A rebuild with the
same share starts nothing. Under Reduce Motion it is simply at the new share.

### 4. It is said, and keyed

- **The legend** keys it last: a crescent symbol and `11% RECALL`. A symbol,
  not a small copy of tonight's moon, because at legend size a copy of 11% is
  a grey ring - the shape that means *unlit* everywhere else. **Absent below
  1%**: a new moon on day one is a beginning, and `00% RECALL` under it would
  be a zero said out loud.
- **A screen reader** hears it last in the hero: the date and season, the
  path, the census, then *"The moon is 11 percent lit: you could recall about
  11 percent of what your path covers, right now."* Found on the phone: it was
  first.

### 5. The season is a table, never a formula

`season::term_at` answers which of the twenty-four solar terms an instant is
in, and Today's answer carries its English name (`season`). The table holds
every term from the December solstice of 2024 to that of 2040, **computed
from VSOP87** (PyEphem, apparent longitude of date, bisected well under a
second) **and checked against Japan's National Astronomical Observatory**: for
2025, 2026 and 2027 all seventy-two dates agree and every instant is within
forty seconds of the observatory's rounded minute - including 2025's winter
solstice at 00:03 in Tokyo, three minutes past midnight, where an estimate a
few minutes out would name the wrong day. The 2026 dates are kept as a test. A term begins at an instant, so
Delhi and Tokyo turn over together and neither can be a day out. Outside the
table the answer is null and the date stands alone.

On the line it is *SAT 26 SEP · AUTUMN EQUINOX* **when the whole line fits**,
and the date alone when it does not: the path's name keeps its place, and the
season goes whole rather than as *AWAKENING OF IN…*. A screen reader hears a
comma, not a middle dot.

### 6. Found on the way: the outlook counted a saved page as held

`Session::outlook` read `Knowledge::recall`, so a concept only seen - a saved
page, an opened Workings - was *held now and on the day*, for ever. Harmless
while opening Workings was the only such touch; since ADR-0090 files every
save, it would have told a reader who kept three pages that they hold six
things. It reads `recalled` now, and such a concept counts as `untouched`.

## Consequences

**Easy:** the first thing on the first screen is the product's thesis, drawn:
what you learn waxes, what you leave wanes, and a review visibly moves it. The
day-one sky has a focal point that is honest about being empty.

**Hard:**

- **The camera had to change its date.** Each Today shot is now dated on its
  fixture's own day (2 Sep 2026, 4 Sep 2025), because the season beside a
  fixed date that is not the fixture's would photograph a label that was never
  true.
- The table runs out in December 2040. Extending it is the same computation
  and one more year checked against the observatory.
- The extension's popup has a sky and no moon yet. The core answers it; the
  popup does not draw it.

**What it forecloses:** a moon that is the real moon, any ambient animation
on it, and a season computed by formula.

## Revisit when

- Readers read the moon as the real moon. Then the key is not enough, and the
  moon needs its word on the picture.
- ADR-0086 lands Japanese or Korean type: 秋分 and 추분 are in the table's
  comments, and the season can take them.
- A reader asks why their moon is small after weeks of study. A share of the
  whole path is honest and can feel slow on a big syllabus; a moon per path, or
  of the current stage, is the change to weigh - not a flattering number.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
