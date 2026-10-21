# ADR-0053: One voice per screen, and colour that only ever means heat

- **Status:** Accepted — built and shot on 10 Sep 2026 Colour-only-heat superseded in part by [ADR-0118](0118-the-calm-look.md) (21 Oct 2026): colour also means "can be acted on".
- **Date:** 2026-09-10
- **Deciders:** the user, asking how the UI and UX could be made
  "futuristically minimal and classy"
- **Builds on:** [ADR-0038](0038-the-diagnosis-reaches-a-screen.md),
  [ADR-0044](0044-every-control-says-what-it-sets.md). Also ADR-0025, which set
  the top of the scale to teal and is one of the seven removed with the app on
  2 Sep 2026 — the number is cited, the file is in the zip.

## Context

The brief was an aesthetic one, and the first job was deciding what it could
honestly mean here.

**"Futuristic" is the dangerous word.** Its usual vocabulary — neon glow, HUD
brackets, scanlines, monospace interface type, gradient borders, glass on every
panel — dates within about two years. It is also actively hostile to this
product, because in an app whose whole differentiator is that its claims are
checkable, a glowing element is a *claim of importance* that no projection
produced. Decoration that looks like information is the one thing this design
cannot afford, and it would discount every honest sentence sitting next to it.

So the work was not to add a visual language. It was to notice that **the app
already contained its own best answer and was not applying it everywhere.**

The Review screen is near-total void with one question and one button. The
Atlas is a contour field with three lit stars in it. Neither is trying to look
like anything; both read as expensive because nothing on them is unaccounted
for. Today, opened next to either of them, was a scroll of eight ideas in
filled cards.

Three specific defects, found by looking at the goldens rather than at the code:

### 1. Two headlines, and the wrong one won

`10 cards due.` was set as the hero at 30pt Fraunces. Two hundred points below
it, `You keep missing Factors and multiples.` was set at 22pt in the same face.
Both were serif, both were large, and the eye read the queue length first — a
number every flashcard app has shown since 2006 — while the sentence that is the
entire reason this product exists sat underneath it looking like a subheading.

Then *Next* and *Notes* were set at 22pt Fraunces as well, so one viewport held
four blocks of display type competing to be read first.

### 2. Colour had stopped meaning a temperature

Every row carried a 32pt saturated tile. Rows that had no temperature were given
one anyway: *Review* drew in the same amber that means `encoded` on the row
above it, and *Say it instead* drew in the `seen` orange. The palette's one rule
— colour means a learning temperature and nothing else — was being broken on the
most-opened screen in the app, by the component that exists to decorate a row.

And where a row genuinely *had* a temperature, the colour was spent on a block
of fill, so five rows of five temperatures read as five buttons rather than as
five states.

### 3. The map's hierarchy was carried by hue alone

`unlit` is `#c8ccd8` on a `#f1f3f7` ground: six points of luminance. In light
mode the unlit field was very nearly invisible, so the sky read as a handful of
dots floating in nothing. Greyscale collapsed the whole sequence into one value,
which is the check that catches what the eight percent of men with a colour
vision deficiency see.

## Decision

### 1. One display voice per screen, allocated in one place

A screen gets **exactly one block of Fraunces**, and which sentence receives it
is decided by a single widget rather than by convention.

On Today that is `_Lead`, and it gives the voice to the most specific true thing
the core can say:

- a **missing foundation** where there is one — it names a concept, says why the
  reader keeps failing it, and has rows under it pointing at what to do;
- otherwise the core's own **headline**, unchanged and uncomposed.

Exactly one of the two draws, ever. The count the headline used to carry moves
onto the *Review* row when it is displaced, so the queue is still stated exactly
once and never twice.

**Section labels leave the display face entirely.** `Heading` is now a small
sans in capitals, tracked 1.2 — which is the form Path, You and Atlas had each
independently hand-rolled, three copies of one style. `Typo.section` is now the
only definition and all four read it. The capitals are drawn, not announced:
`Semantics` carries the real words, because a screen reader spells out short
runs of capitals letter by letter.

### 2. A tile carries no colour; a pip carries the temperature

`Tile` loses its `color` parameter — not defaulted, removed, so every one of the
nineteen call sites had to decide what its row actually claims. Tiles are now a
sunk neutral square with an inked glyph.

`AppRow` gains `temperature`, which draws a `Pip` immediately before the
subline's first word. Where it is set, the subline must open with that
temperature's own word, so the colour and the word arrive as one phrase and I-35
holds by construction rather than by review.

The pip lives **inside the text's line box** as a `WidgetSpan`, not beside the
column as a `Row`, so it stays attached to the word it qualifies when the
subline wraps or the reader is at 200%.

### 3. Unlit is a ring; everything above it is a disc

The one distinction on the map that is not a colour. Filled versus hollow is a
difference of *shape*, so it survives light mode, greyscale and a colour vision
deficiency — the three checks hue alone fails.

It is also the more honest drawing. Something not yet learned is an outline of a
thing rather than a dimmer copy of one, and a sky where the lit stars are the
only solid marks is a sky whose subject is what the reader knows.

### 4. Space instead of another edge

`M.sectionGap` (36pt, twice the block gap) separates a labelled block from the
one above it. A screen that fences every group in its own filled card reads as a
stack of competing objects, and the fix is not a quieter card — it is enough
empty ground that no fence is needed.

### 5. The census re-flexes, because the table always said it would

`D.census` (320ms) had been in the duration table since it was written and
**nothing referenced it**. The bar snapped: a reader graded a card, returned to
Today, and the proportions were simply different, with no evidence that what
they had just done was what changed them.

It is built from fractions of the measured width rather than from integer flex —
flex is an `int`, so a bar made of it can only move in whole-concept steps and
cannot be tweened at all. Under Reduce Motion it snaps, per the table.

The bar re-flexes. **The words below it never count up**, and that is unchanged:
a rolling odometer turns a fact into a slot machine.

## Consequences

- Today opens on the sentence nothing else on the market can say.
- **The rule is a test, not a convention.** `diagnosis_test.dart` asserts on the
  *typeface* — that exactly one `Text` on Today is set in Fraunces, and which
  one, in both the diagnosis and no-diagnosis states. A size is a number
  somebody will nudge; a second Fraunces block is the actual defect.
- Every golden was retaken. The camera is what found all three defects and it is
  what proved the fixes, at two device widths, both themes and three type sizes.
- `find.text` no longer matches a subline that carries a pip, because a
  `WidgetSpan` puts U+FFFC into the span's plain text. `semanticsLabel` keeps
  the announcement clean; one assertion moved to `find.textContaining`.
- Four hand-rolled section labels became one style. The next screen gets it for
  free rather than inventing a fifth.

## What was considered and rejected

**Deleting the star band from Today.** It is 84pt at the top of the most-opened
screen, and the reader has two better views of the same sky one tap away. This
was the higher-restraint option and I argued for it — but the band is *already*
drawn from the reader's own concepts, hashed to the same positions the extension
uses, so it was never decoration in the way it looked. Once unlit became a ring,
it reads as three lit things in a real field, which is what it always was. It
stays. If it ever stops earning that space, the removal is still the right move.

**A futuristic visual language** — glow, gradient borders, glass on content,
sci-fi chrome. Rejected for the reason in the context: in this product an
unearned visual emphasis is an unearned claim, and the credibility it would
spend is the thing every honest sentence in the app depends on.

## Revisit condition

Two things would reopen this.

**A screen where two sentences are genuinely equal.** The one-voice rule is
enforced by a test on Today only, because Today is the screen that had the
defect. If a future screen has two findings of the same rank and demoting either
one lies about it, the rule needs a second form — not an exception.

**A temperature that stops being the only meaning colour carries.** If the
product ever needs colour for something else — a second axis, a partner's marks
on a shared map — then the pip is no longer sufficient on its own and the
question of what a tile is for reopens with it.
