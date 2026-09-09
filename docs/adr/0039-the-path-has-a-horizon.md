# ADR-0039: The Path is one straight line with a horizon on it

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, asking for Path to be made "super cool and yet minimal
  too"
- **Builds on:** [ADR-0036](0036-the-atlas-is-a-map-not-a-scatter.md) — the same
  argument, on a different screen

## Context

Path drew the roadmap as a route: a line that swung 21pt left and right down the
margin, with a node at each swing, grouped under chapter headings derived from
concept ids.

Three faults, and the first is the one that matters:

1. **The swing claimed nothing.** A node's horizontal position carried no
   information whatsoever. It looked designed and was decoration wearing the
   costume of a chart — the exact failure ADR-0036 had just corrected on the
   Atlas, sitting unexamined one destination away.
2. **The core's three bands were invisible.** `brain_roadmap` answers
   *slipping*, *ready* and *blocked* — its entire priority judgement — and the
   screen flattened all three into chapters grouped by id. A reader could not
   see where "you can start this today" ended and "you cannot yet" began, which
   is the single most decision-relevant fact the roadmap holds.
3. **It was a wall again.** At 74pt a row, nine concepts filled a phone, and
   ten of them said `Unlocks 3`, `Unlocks 2`, `Unlocks 3` — a number that is 3
   on nine rows out of ten is not information, it is texture made of digits.
   The screen's own header comment said it had been rebuilt to stop being a
   wall of identical rows; the wall had simply moved from the rows to the
   sublines.

The chapter titles were also a stand-in: ids are hierarchical, so
`quant/arithmetic/integers` became "Arithmetic" by formatting an id, with a
four-character heuristic for acronyms. That was honest about being temporary and
had been temporary for a while.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keep the slalom, tighten the rhythm | Cheapest | Keeps a line that means nothing, which is what was objected to |
| Make the swing mean *depth* | The horizontal axis would finally carry something | Depth is already the Atlas's whole job, drawn better; and a 40-stop route would need 40 indent levels |
| Group by chapter, mark bands inside each | Keeps the subject grouping | The bands then appear eight times in eight places, and none of them is a horizon |
| **One straight line; the core's three bands as the structure; solid to the first blocked stop, dotted after** | The line carries one true thing, and it is the most useful thing on the screen | Loses subject grouping |

## Decision

**The line is dead straight, and the two things it carries are real.**

- **It changes character at the horizon.** Solid from the first stop down
  through everything slipping and everything ready; a faint dotted line from the
  first thing that is waiting. **The length of the solid part is the route that
  can be walked today** — readable in one glance, from across a room, without a
  word of text, and previously invisible.
- **The core's bands are the structure**, with a caption and a count each. An
  empty band is *absent*, not shown empty: a reader with nothing slipping should
  not be told there is a slipping section with nothing in it.

Chapters are gone, and with them the id-formatting heuristic.

### What each row is allowed to say

- Waiting → **`Needs Decimals`**. The blocker, named. `blockedBy` was already
  parsed and this is what makes the waiting band useful rather than a grey list:
  every one of thirty-eight stops says exactly what would clear it.
- High leverage → `Opens 38`, and only at five or more. Below that the number is
  noise.
- **Otherwise nothing.** The first pass fell back to the syllabus weight and put
  `Core` on four consecutive rows, which is the same wall in a different word.
  Most concepts in a syllabus are core; a label almost everything carries
  distinguishes nothing.

### Row heights are measured, not assumed

`_Layout.lay` lays out every title and subline with a `TextPainter` at the
reader's own text scale and gives each row exactly the height it needs.

This is what lets the screen be dense. A fixed row height has to fit the worst
case — a two-line title with a subline at 200% — so every short row pays for the
longest one. It is also the only version that cannot overflow: the first attempt
used `56 * scale` and clipped a wrapped title by three pixels at 200%, **caught
by the camera and invisible to every assertion**.

### The scale, as counts and never as a percentage

The subtitle reads `Toward CAT Quant · 1 of 48 held`. `mastery` is a fraction
and would set beautifully as `2%` — which is a score, and this product refuses
scores for the same reason it refuses streaks and ranks. Counts say the same
thing and cannot be a leaderboard entry.

The scale matters here specifically: a route with no length is a list, and a
reader eleven stops down has no idea whether that is most of it or none of it.

## Consequences

- Fifteen stops fit where nine did, and the three bands are legible in one
  screen on a real device.
- The waiting band went from thirty-eight grey names to thirty-eight specific
  unlocks — the graph earning its place, the same way the diagnosis does
  (ADR-0038) and the Atlas callout does (ADR-0037). Three screens now say the
  same kind of true thing in the same vocabulary.
- **Subject grouping is gone.** Concept titles carry it well enough
  (`Fractions`, `Prime numbers`), and when the content bundle grows real chapter
  titles it should come back as a *quiet* grouping inside a band, never as the
  top-level structure — the bands are what the core actually decided.
- `_Stop` now carries its own subtitle, because the layout has to know whether a
  row has a second line before the widget for that row exists. Two places
  deciding that is two places that will disagree, and it draws as a row clipped
  by exactly one line.
- A `path-horizon` camera shot was added. The horizon is the screen's whole idea
  and it lives below the fold, so it is only reachable by scrolling.
