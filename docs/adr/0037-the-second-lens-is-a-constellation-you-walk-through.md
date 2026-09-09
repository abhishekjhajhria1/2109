# ADR-0037: The second lens is a constellation, and the panel is a way in

- **Status:** Accepted
- **Date:** 2026-09-05
- **Deciders:** the user, correcting the reading of their own brief: *"i wanted
  to give a reference about DNA, i didn't want to have a similar thing"*
- **Supersedes:** the **Helix** section of
  [ADR-0036](0036-the-atlas-is-a-map-not-a-scatter.md). Everything else in
  ADR-0036 — the terrain, the constructed layout, the contour field — stands.

## Context

ADR-0036 built the Atlas's second lens as a literal double helix, because the
brief said *"like in sci-fi movies scientists explore DNA structures"*. That was
the wrong half of the sentence to build.

The reference was to **how somebody explores** in those scenes, not to what they
are looking at: they bring a piece of a structure to the middle, a panel opens
about it, they step from that panel into a neighbouring piece, and another panel
opens. The structure being a molecule is set dressing. The *stepping* is the
thing.

Read that way, two faults in the first version become obvious:

1. **A double helix is not this data.** A helix has one axis and one order.
   The prerequisite graph is a directed acyclic graph four or five layers deep.
   Forcing it into a coil meant the drawing said something about the data that
   was not true, and said nothing about the thing that is — the layering.
2. **There was nowhere to go.** Selecting a concept showed one row naming it,
   with a single tap through to the full sheet. That is a caption, not
   exploration. Nothing in the Atlas let a reader move *through* the graph.

The second is the important one and it applied to the terrain lens equally.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keep the helix, add a panel | Cheapest | Keeps a shape that misrepresents the graph, and the shape is what was objected to |
| A force-directed 3D graph | The obvious "explore a network in 3D" answer | Non-deterministic, and the resulting hairball is exactly the picture every other knowledge tool has and nobody uses twice |
| A 3D tree of the DAG | Shows the layering perfectly | It is the Path screen with perspective. Also unreadable past about forty nodes |
| **The terrain, lifted: same x and y, height for prerequisite depth** | Deterministic; the two lenses are one world; and the third dimension carries the one fact a plane cannot show | Needs a real camera — rotation alone is not enough to move around inside it |

## Decision

### The lens is a constellation, and it is the map lifted

`Cartography.stars` takes the **terrain's own coordinates** and adds
`z = depth × lift`. Nothing is re-laid-out. A reader who has learnt where
something is does not learn it twice, and turning the field shows the syllabus's
layering — foundations on the floor, advanced work above — which is not legible
on any other screen in the app.

Points of light and the lines between them, and nothing else in the frame: no
floor, no grid, no box, no axes. Each of those was in the helix version and each
turns a constellation into a laboratory diagram. A line is drawn only where the
content says one concept stands on another; a proximity thread is a claim
nothing made.

The field is entered **at an angle**, because square-on the layers stack along
the line of sight and the third dimension carries nothing at all.

### The panel is a junction, not a caption

Selecting a concept — in **either** lens — now:

1. **Flies the camera** so that concept sits a third of the way down the clear
   band. The world comes to the reader. Every step ends with the concept in the
   same place, so a chain of five steps is five readings of one layout rather
   than five hunts across a moving picture.
2. Draws a **reticle** on it and traces its chain in ink.
3. Hangs a **callout** beneath it on a leader line, naming it, where the reader
   stands with it, and — the point — **what it stands directly on and what
   stands directly on it**, each one tap away.

Taking one of those steps pushes where you were onto a **trail**. `Back` walks
out the way you came. Six steps in, six steps back.

The lists are **direct neighbours, capped at three**, with the remainder handed
to the concept sheet. A panel is a junction: past about three the reader is
choosing from an index rather than taking a step, and the sheet already shows
everything.

## Consequences

- The Atlas answers *"why am I failing this?"* by letting somebody walk down
  from the thing they are failing to the thing they never learnt, one panel at
  a time, watching the map move under them. That was computable before and was
  not reachable.
- Both lenses share one selection, one trail and one flight, so switching lens
  is a change of *drawing* and never a change of place.
- `MapCamera` grows `focus`, the model point held at the centre. Rotation alone
  can only look at a field from outside it; moving the point everything turns
  around is what lets somebody be *inside* it.
- The helix, its rungs, its backbones and its floor grid are deleted. So is the
  yaw clamp that a row of strands needed — a constellation has no front.
- **Four layout bugs were found by the widget test and by nothing else**, and
  all four render perfectly in a screenshot: `Expanded` and `Flexible` splitting
  a column evenly so the panel's header scrolled out of reach; `reverse: true`
  anchoring the panel to its footer; a `SizedBox` with only a width drawing a
  leader line of zero height; and `Column`'s default centre alignment giving one
  small panel three different alignments. They are in `docs/known-traps.md`.
- `placeRadius` is now modulated by nearness rather than by the raw perspective
  factor. Scaled by the divide, every star in a field this wide came out one or
  two pixels across and the whole thing drew as a web of lines with nothing at
  the joints.
