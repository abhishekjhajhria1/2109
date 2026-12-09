# ADR-0091: The Atlas is laid out by what stands on what - a tree inside each district, and districts beside the ones they link to

- **Status:** Accepted — **built 26 Sep 2026**, measured on the shipped
  syllabus and seen in the camera. The research round that morning proposed
  an HTML prototype first; the layout was built straight in Dart instead and
  **the owner has not yet seen it on a phone**. A label fix found while
  recording this is part of it (§4). Distant roads *drawn faint* superseded
  by ADR-0207 (9 Dec 2026): not drawn at rest, drawn in full when traced.
- **Date:** 2026-09-26
- **Deciders:** Claude, on the owner's request that morning to make the
  Atlas's angles mean something
- **Builds on:** [ADR-0058](0058-the-sky-is-the-path.md) (the sky is the
  path), [ADR-0053](0053-one-voice-per-screen-and-colour-that-only-means-heat.md)
  (colour only means heat)

## Context

The Atlas draws each district as a sunflower: radius is depth, which is true,
and **angle is index × the golden angle, which means nothing**. So a
prerequisite link inside a district was a chord at a random angle, and 649 of
them crossed each other. Districts were packed by size alone, so algebra
landed wherever it fitted and its links to arithmetic ran across the whole
map - the longest road on the screen was the least meaningful one.

Measured on the shipped content (608 links inside districts, 93 across):

| | Median link inside a district | Crossings inside | All crossings | Median link across | World | Longest link |
|---|---|---|---|---|---|---|
| Sunflower, packed by size | 70.7 | 649 | 1,419 | 287.6 | 1612 × 2630 | 1334 |
| **Tree, placed by links (chosen, `_touch` = 1.25)** | **42.7** | **153** | **420** | **180.7** | 1692 × 2872 | 928 |
| Tree at `_touch` = 1.0 | 42.1 | 81 | 332 | 182.1 | 1633 × 2886 | 1102 |
| Tree at `_touch` = 1.5 | 46.3 | 191 | 476 | 175.6 | 1759 × 2895 | 928 |
| Links matched to seats, no tree | 57.9 | 351 | 678 | 180.7 | 1942 × 2735 | 901 |

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keep the sunflower | Nothing to build | Angle carries nothing, and crossings are most of what the eye sees |
| Force-directed layout | Familiar | A simulation: a different map on every phone and every run, which costs the spatial memory the map exists to build |
| Match links to the sunflower's seats | Keeps the look | Half the crossings the tree removes stay |
| **A radial tree per district, districts placed by shared links** (chosen) | Every step is a sort or a closed form: the same world every time. Links become short spokes | The world is slightly larger, and places sit closer together |

## Decision

### 1. Inside a district, a radial tree

Each place hangs from the deepest thing it stands on in the same district. A
foundation owns a slice of the circle in proportion to what stands on it, and
what stands on it sits one ring further out, inside that slice. A
prerequisite is a short spoke outward, and distance from the middle is still
depth. A district with no links inside keeps the sunflower. Places are at
least `_touch` = 1.25 spacings apart, which is the measured middle of the
table above: at 1.0 dots nearly touch at whole-world zoom, and at 1.5 places
slide off their foundations' slices and give back a third of the crossings.

### 2. Districts beside the districts they link to

The most-connected district goes first; each next one is the one most
connected to what is already placed, set at the free spot nearest the pull of
its neighbours. Regions are placed the same way. Size only breaks ties.

### 3. Each district turned to face its links

A rotation about its own centre, so the places with links outside it face the
districts those links go to, and nothing it was packed against moves.

### 4. What the drawing does with it

- **A long road is not a more important road.** Beyond `farRoad` (nine
  spacings) a link is drawn faint, and in full only when traced.
- **No name is drawn across a star the reader knows.** Every lit or traced
  place reserves its pin before any name is laid, and a name tries below, then
  right, left and above before it is dropped. Found in the camera while this
  ADR was being written: packed by links, *Factors and multiples* ran straight
  through *Integers*, and *Integers* lost its name.
- The reader's own topics (ADR-0090) are one district, `yours/topics`, placed
  like any other.

## Consequences

**Easy:** the Atlas finally draws the one thing it claims - what stands on
what - and a reader can follow a chain by eye without tracing it.

**Hard:**

- **Every place moved.** A reader who had learned where things were on the
  old map has to learn it again, once. The sky on Today is unaffected: it is
  placed by hash (ADR-0058), not by this.
- Places sit closer together, so labels compete harder; §4's rules are what
  keep that from showing.
- The world is 5% wider and 9% taller.

**What it forecloses:** a layout that is not a pure function of the
territory. Nothing here holds a velocity or a clock, and nothing may.

## Revisit when

- The owner has used it on a phone and says where it reads wrong.
- A district grows past about forty places, where a single-level tree starts
  running out of slice.
- Crossings climb back as content grows - re-measure with the same test
  before and after any change to the constants.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
