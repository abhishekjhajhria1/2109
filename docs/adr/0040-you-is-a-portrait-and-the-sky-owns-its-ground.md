# ADR-0040: You opens with the reader's own sky, and the sky owns its ground

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, asking for You to be made striking
- **Builds on:** [ADR-0035](0035-the-promise-and-the-refusal-of-the-streak.md),
  [ADR-0039](0039-the-path-has-a-horizon.md)

## Context

You is the screen that measures the reader, and the one where a lesser product
would have grown a level, a rank and a badge shelf. Its own header says so.

It was, in practice, **ninety percent switches**: a census strip, one figure, and
then seven equally-loud display headings over five groups of pills. Nothing on
the screen called You was the person.

Two specific faults:

- **A percentage of a person.** It read `2%` over `of your syllabus held`. That
  is a **score** — the thing the file's own header refuses, three lines above
  where it was drawn — and it is the opposite of what Path had just settled one
  destination away, where the same quantity is stated as counts (ADR-0039).
- **Seven headings, all `Typo.title` in the display face.** Everything was
  equally loud, so nothing led, and five of the seven were settings.

## Decision

### The sky is the portrait

You opens with **this reader's own sky**, full-bleed above the safe area at 30%
of the window, fading into the ground, with the title over a vignette.

It is the same drawing Today puts in an 84pt band, given the room to be a
portrait instead of a mood — and it is the one place in the app where the
picture is of the *reader* rather than of the syllabus. Nothing about it is
invented: every star is a concept they have touched at the temperature the core
reports, and an empty sky on day one is an honest empty sky.

`SkyTuning.portrait` is its own named tuning rather than a borrowed one. The
first pass reused `sessionClose`, which is a constant named for a different
screen, and a tuning that means "the end of a review" being used on a settings
screen is how a named constant stops meaning anything.

### The figure is counts, and from Path's source

`1 of 48 held`, read from `roadmap.mastery × roadmap.total` — **the same source
Path reads**, rather than summed from the census. They happen to agree today
because the census covers exactly the syllabus, and "happens to agree" is how
two numbers on two screens drift apart.

### Four groups, not seven

Grouped by what a thing *is*, not by which subsystem stores it:

| Group | Holds |
|---|---|
| *(the portrait)* | the sky, the census, what is held |
| **Your rhythm** | routine, the promise measured, exam day |
| **Look and voice** | theme, sky style, tone |
| **Your data** | backup, what arrived, exams |

*Your rhythm* is the substantive merge: routine, kept and exam day are all the
same kind of fact — something the reader states about their own life, which the
app then has to be honest about — and they were three headings saying so three
times. *Look and voice* crosses a storage boundary on purpose: theme and sky
style live in `settings.json`, tone is an op (ADR-0015), and that distinction is
real to the codebase and meaningless to the reader.

### The sky always draws its dust, and paints its own ground

Two changes to `SkyView`, both found by putting it on a real device.

**The dust is the bed, not the empty state.** It used to draw only when there
were no stars at all, so a reader with four lit concepts got four dots in a
void — honest, and it reads as a rendering fault rather than as a beginning.
The dust is explicitly *not* concepts and never becomes any; it is the ground
the map is drawn on, so there was never a reason for it to appear only when the
map was empty. With it, four lit stars read as four bright things in a field.

**The sky fills its own background with `ground` before drawing.** A glowing
star uses a `MaskFilter.blur`, and a blur in a `CustomPainter` samples the
*layer* rather than the painter's own output — the same hazard `_paintFade`
already records for blend modes. With nothing opaque underneath, a glow inside a
scroll view pulled in content scrolled past the viewport and smeared a ghost of
it across the top of the portrait. **Dark-only**, because `glow` is 0 in light,
and visible only in a golden — the device never showed it. One `drawRect` makes
the sky self-contained wherever it is drawn, which it always was in intent.

## Consequences

- The screen called You now leads with the person, and the only number on it
  that could be compared to another person's is gone.
- Both sky changes apply to **Today's band as well**, and improve it for the
  same reasons: an early reader's band is a field rather than three specks.
- `SkyTuning` gains a sixth entry. Its own header says the sky is one picture at
  five sizes; it is now six, each named for where it is drawn.
- Path and You now state held-vs-total identically, from one source. If a third
  screen needs it, it reads `roadmap` too.
- The camera caught a defect the device could not, and the device caught a
  defect the camera could not — the void, which renders perfectly and is simply
  the wrong drawing. Neither harness is sufficient; this change needed both.
