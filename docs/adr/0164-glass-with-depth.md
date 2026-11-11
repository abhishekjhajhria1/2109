# ADR-0164: Glass with depth, and four things that looked broken

- **Status:** Accepted - 11 Nov 2026. Built the same day; every frame of the
  camera redrawn; **not yet on a device**, so whether it reads as glass on
  the owner's phone is not known.
- **Date:** 2026-11-11
- **Deciders:** the owner, with Claude. Their words, 11 Nov 2026: *"The
  latest last two theme can be improved even more the glas morphism and
  alot of other elements are broken and theme also not look appealing"*.
- **Builds on:** ADR-0152 (why a shadow under glass is refused), ADR-0159
  (frost), ADR-0161 (four backgrounds)

## Context

The owner could not send pictures, so the camera's own frames of Soft
light and Moving light were read for what looks broken. Five things did:

1. **Panes were flat fills.** One translucent colour and a hairline: a grey
   box, not glass. Nothing lifted them off the ground.
2. **A hard stripe across the top** of the lit backgrounds: the fade under
   the status bar held the ground's colour at 90% for the bar's whole
   height before falling away, which is invisible on a flat ground and a
   band across a lit one.
3. **Four tiles each reading 0** on You, for a new reader.
4. **A hint cut off mid-word** (*"...and #tag i..."*) under *Write a note*.
5. **Two rules 26pt apart** between the notes and *A topic of your own*,
   which read as an empty row.

## Decision

- **`GlassPaint`** (`design/atmosphere.dart`) paints every pane - `Frost`
  and `Panel` - with the three things that make glass read as glass: a
  graded fill (brighter at the top left), a rim lit along the top edge, and
  a soft shadow **outside the pane only**, drawn as five rings between the
  pane's edge and a larger outline. ADR-0152 refused a shadow because a
  `BoxShadow` shows through a translucent fill as a darker box; rings drawn
  outside the edge cannot. No `BackdropFilter`, no `MaskFilter`, no layer:
  two gradients and five fills a pane.
- **The fade under the status bar is one smooth fall** from 72% to nothing.
- **A count of zero is not drawn.** *Notes* with no number, not *Notes 0*.
- The hint under *Write a note* is *"Anything worth keeping, in your own
  words"*; links and labels are taught in the editor.
- The gap between the two ledgers is 4pt.

High contrast and Paper keep their solid panes, unchanged.

## Tried and undone the same day

Dropping the fade above the bar on the lit backgrounds, so rows passed
under the capsule into the bar's blur. It looked worse: cards and their new
shadows showed below the bar. The fade stays.

## Not done, said plainly

- **Not on a device.** A camera frame is not a phone screen.
- **The round capture key still floats over the last row** at some scroll
  positions. It is a decided thing (ADR-0074, ADR-0117: the same key in the
  same corner); moving it is the owner's call.
- The date still carries the season's name (*End of Heat*, ADR-0092) with
  no explanation.
- The clearer screens drawn on 10 Nov (`q-plain-words`) are not built; the
  owner has not yet said yes or what to change.

## Revisit when

- The owner sees it on a phone and says what still looks wrong - with the
  screen's name and what is wrong with it, since pictures have not been
  arriving.
