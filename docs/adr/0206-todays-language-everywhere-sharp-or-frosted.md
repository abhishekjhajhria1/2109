# ADR-0206: Today's language on every screen, Sharp or Frosted, with glass on the bar

- **Status:** Accepted
- **Date:** 2026-12-09
- **Deciders:** The owner, Abhishek. On 8 Dec they asked: *"Make them look like today section we may use frost and glass morphism but more shrp and minimal like today section ..."* (`dec-today-everywhere`). On 9 Dec, shown the two drawn directions, they answered: *"Both in customisation options"* (`dec-sharp-or-frost`). Claude built it.

## Context

By 8 Dec every surface was paper (M4-M6 of
`docs/plans/2026-12-08-one-look-everywhere.md`), but only Today spoke in
Today's language:

- one big Bricolage sentence;
- the day's things as rounded colour blocks;
- tiles that each carry one big figure;
- one ink button per block.

Path, You, Settings and the sheets were plain hairline lists, so the
app looked like two products. `dec-one-new-look` (5 Dec) had also said *no
glass*. The owner's 8 Dec words relaxed that, as long as the glass stays sharp
and minimal.

Two directions were drawn before any code, as the owner's rule asks
(https://claude.ai/artifact/EQ4upNCKqsQoESxVcYCmB9):

- **A.** Today's solid blocks and tiles everywhere. Glass only on what floats
  over moving content: the bar, and a room's head once it has scrolled.
- **B.** The same layout, but the tiles are frosted glass over a band of
  soft bars in the day's colours.

The research behind A:

- Apple's Liquid Glass keeps glass on the navigation layer and never puts
  glass on glass.
- NN/g finds that glass needs heavy blur and a solid tint to stay legible.
- This project's own `glass-and-depth` skill says the same.

The owner chose both, for the reader to pick.

Two things did not matter, and the reasons are recorded here:

- **Whether the setting should be an op.** It is how this phone shows the
  record, not something that happened, so it sits beside Theme, Rows and Row
  spacing in the phone's settings file (ADR-0191).
- **A per-screen choice.** One switch keeps one look. Today follows it too.

## Options considered

| Option | Pro | Con |
|---|---|---|
| A only (the recommendation) | Glass stays on the navigation layer, as Apple and the skill say; nothing to measure | The owner asked for both |
| B only | The most visible change | Glass on content, which every source warns against for legibility; a backdrop blur in every scrolling list, cost unmeasured |
| **Both, the reader picks, Sharp the default** | The owner's answer; a phone that had the app opens unchanged; Frosted is one tap away | Two looks to keep correct; the camera grows by 13 shots |
| Frosted, but painted with no blur (the band drawn already blurred inside each tile) | No backdrop sampling at all | A fake: the band would not move under a tile that scrolls; worth it only if B janks on a phone |

## Decision

**1. A setting, *Tiles: Sharp or Frosted*,** sits in Settings > Look and
data, under Theme, with one plain line:
*"Frosted puts the tiles on soft glass over colour. Sharp is plain paper."*

- In code it is `Surfaces` and `Settings.surfaces` in `shell/prefs.dart`,
  stored under the JSON key `surfaces`.
- A missing or unknown word reads as Sharp.
- It is not an op.
- The word is *Frosted* rather than *Frost* because `Frost` was the
  deleted old-look widget, and `one_look_test` keeps it from returning.

**2. Today's language on every screen** (`design/paper/tile.dart`):

- **`PaperTile`** is a name, one big figure, a line, and at most one action.
  The action is a plus circle or an ink pill. When the tile stands alone it
  sits beside the words.
- **`PaperTiles`** pairs tiles when half the column fits `tileMin` at the
  reader's text size, and stacks them when it does not.
- **`PaperBlock`** is the rounded card that holds rows.

Each screen uses them like this:

- **Path** opens on its sentence (*"Integers next: 38 concepts stand on
  it."*). Under it is a Next tile with *Open*, then Review and The exam.
  - The exam shows its **date**, never a countdown (ADR-0029). The drawing
    showed "47 days"; the built one shows "24 Jan".
  - The horizon sits in a block.
- **You** has Money and Food and water as tiles with a plus each, and its
  counts as tiles.
- **Settings' index** is five room tiles, each with its figure: bedtime, the
  assistant's name, how many signals are on, Devices and apps, and the
  theme.
- **The Money sheet** opens on its figure in the sentence face, with *Where
  it went* as tiles.
  - The words are the core's: the figure is the core's total and the line
    under it is the core's sentence (`slice_words_test`).
- **Review's card** takes the study fill under Pastel. It is **never
  frosted**, because it is the text being read.

**3. Sharp glass on what floats, under both settings** (`PaperGlass`,
`design/paper/glass.dart`):

- **What the glass is:** the paper at 72% over a 20-sigma blur with
  saturation 1.5, a hairline rim and a 1.5 px line of light inside the rim.
  It has no shadow.
- **The bar** (`shell/bar.dart`) is that glass. Before, it was solid
  ground with a hairline.
- **A room's head** (`shell/room.dart`) starts with no glass and no rule. It
  becomes the same glass, faded in, once the body has scrolled past zero.
  The status inset above it stays solid ground (I-86 holds).

**4. Frosted tiles** (`TileFace`, `TileBand`):

- **The band.** Behind each group of tiles, one `CustomPainter` draws a band
  of five soft bars rotated -9°. It is clipped 12 px past the tiles and faded
  over 20 px, so it never bleeds behind the rows above and below.
- **The tile.** Each tile is sheet colour at 52% (48% in dark) over a 16-sigma
  blur at saturation 1.4, with an ink rim at 8% (12% in dark) and a line of
  light at the top.
- **Cost.** The tiles in one group share a `BackdropGroup`, so the band is
  sampled once per group and not once per tile.
- **Pastel and Calm.** Under Pastel the bars are the five kind fills. Under
  Calm they are greys (sunk, hairline, rule), so Calm keeps its promise of
  ink and greys only.

**5. Glass is switched off by high contrast.** With
`MediaQuery.highContrastOf` on:

- Frosted draws as Sharp;
- the bar and the room head draw solid ground with a rule-coloured rim.

Flutter exposes no Reduce Transparency signal. High contrast is the one the
platform gives, and the skill says legibility beats material.

## Consequences

- **The app reads as one product again.** The tile, the block and the
  sentence are shared widgets, so the next screen to convert, the Atlas and
  day one (M7), uses them rather than inventing a fourth way.
- **This supersedes `dec-one-new-look`'s "no glass"** in three places: the
  bar, a scrolled room head, and Frosted tiles. Glass stays off everything
  else. That includes sheets, rows, the review card, and anything that
  holds text being read.
- **The `glass-and-depth` skill's rule bends once, by the owner's choice.**
  Frosted tiles are glass on content. The skill is amended to say so, and to
  say that the bend is a setting with Sharp as the default, never the
  default look.
- **Frosted is unmeasured on a phone.** There is no device here, and
  `BackdropFilter` inside a scrolling list is the costliest thing this app
  now draws.
  - If a phone shows jank scrolling Frosted, the fallback is option 4 above:
    paint the band already blurred inside each tile and sample nothing.
  - It is not built before that measurement (AGENTS.md: no optimising before
    a measurement).
- **Two looks to keep correct.** Sharp keeps the camera's full matrix. Frosted
  gets 13 shots: Today in both themes, at 200%, under Calm and under high
  contrast, plus Path, You, the Settings index and Review in both themes.
  That brings the camera to 411.
- **What it forecloses:** a Frosted that differs per screen, and glass on any
  sheet. Each would need its own ADR.

## Revisit when

- A phone janks while scrolling Frosted: build the painted fallback.
- Readers who try Frosted mostly switch back: retire it and say so here.
- Flutter exposes Reduce Transparency: honour it beside high contrast.
- The owner asks for glass anywhere else.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
