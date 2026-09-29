# ADR-0101: Two panes - a detail beside its list

- **Status:** Accepted — **built 29 Sep 2026**: `PaneHost` in the shell, a
  `Sheet` that draws itself as the pane, a pane at rest, the bar kept off the
  seam, `app/test/panes_test.dart` (seven) and four camera frames (a tablet on
  its side and an open fold, both themes). Not on a tablet or a fold
- **Date:** 2026-09-29
- **Deciders:** the owner (asked 28 Aug 2026 for tablets, iPad and foldables;
  *"complete all the tasks"*, 29 Sep), with Claude
- **Builds on:** [ADR-0100 §6](0100-seven-deleted-decisions-recorded-again.md)
  (the window decides the layout - which named two-pane as deliberately not
  built), [ADR-0059](0059-a-sheet-is-a-route-said-by-hand.md) (a sheet is a
  route said by hand), [ADR-0088](0088-one-sheet-however-deep.md) (one sheet
  however deep)

## Context

The app follows the window: a rail at 840, a column capped at `measure`. On a
tablet that made every screen *correct* and none of them *worth* a tablet - a
600pt column in a sea of ground, and every concept, capture and note opening as
a phone's bottom sheet over it. The design book draws the answer: *every list
screen gains a companion pane at 840dp*, and a fold's hinge takes the window to
two panes from 600 with the divider on the seam. `Zone.panes(hinged:)` has
existed since the rebuild with nothing calling it.

ADR-0032 (now ADR-0100 §6) named why it was left: *selection has to live in the
left pane and the right pane must never navigate, which is a state machine the
shell does not have.*

## Options considered

| Option | Pro | Con |
|---|---|---|
| A second screen per destination for wide windows (list + detail written twice) | Each tuned for its size | Every screen designed twice; the book forbids "a panel written twice" |
| A per-screen `selected` state that each list passes to a pane it draws itself | Screens control their own pane | Four screens growing four copies of the same state machine, and detail pages that already exist as sheets rebuilt as panes |
| **The shell holds the pane; a `Sheet` drawn there is the pane** (chosen) | Every existing sheet becomes a pane with no change to its content; one state machine, in the one place that already owns the stack | A sheet no longer knows for certain what frame it is in |

## Decision

1. **Two panes when `Zone.panes` says so**: at 840 and up, or from 600 when a
   vertical hinge or fold runs down the window. The pane is 46% of what the
   rail leaves, never over 460pt; on a fold it is exactly the far side of the
   seam. The list pane is told its own width, so a `Measured` column centres in
   the room it has.
2. **A `Sheet` is the pane there.** The shell puts a `PaneHost` above every
   sheet it holds; a `Sheet` that finds a region draws its same content in it -
   full height, no scrim, fading in on the curve rather than rising, closed by
   *Close* or back - and claims it. The content is the same widget in both
   frames, as the book asks of every panel.
3. **Selection lives in the list; the pane never navigates.** A new pane
   replaces the pane directly under it: a second row shows that row, and back
   goes to the list, never to the first row. Depth inside a pane is the
   concept trail's own (ADR-0088), not a stack.
4. **A mode is not a detail.** Anything pushed through `pushSheet` that is not
   a `Sheet` - a review, Curious - ignores the pane and still covers the whole
   window, the list included.
5. **Beside a pane the list stays live**: in the semantics and focus trees and
   under the finger. Under a sheet or a mode it leaves both, as before.
6. **Nothing spans the seam.** On a fold the list stops at the seam's near
   edge, the pane starts at its far edge, nothing is drawn on it, and the bar
   stays under the list - at the thumb, not across the hinge.
7. **At rest the pane says one thing**: *What you open appears here.* No
   default page, no suggestion - anything else would make the pane a place with
   navigation of its own.

## Consequences

**Easy:** every concept, capture, note and settings sheet in the app works as
a pane with no change to it. A tablet shows Today and a lesson side by side; a
fold shows the Atlas on one side of the hinge and a concept on the other.

**Hard:**

- A sheet's frame is decided above it. Anything that assumed a bottom sheet
  (the `tall` growth, the keyboard lifting the panel) is ignored in a pane; the
  pane lifts its scroll instead.
- The pane claims itself a frame after it is built, so for one frame the shell
  still treats a new pane as a sheet (the list briefly leaves the semantics
  tree). Invisible, and recorded so nobody is surprised by it in a test.
- **The book's settings island is not built.** At expanded the book floats
  settings as a 420pt island; here they open in the pane like any other sheet.
  One presentation fewer, and a smaller departure than a panel written twice.
- **Not on a device.** Every number was checked in a widget test and the
  camera, not under a thumb on glass (ADR-0100 §6's own revisit condition).

**Forecloses:** a second navigation stack in the pane; any screen drawing its
own companion pane.

## Revisit when

- A reader on a tablet reaches for back to return to a previous row - then a
  pane history is wanted after all, and §3 is wrong.
- The settings island is designed for real, or a pane proves too narrow for a
  settings sheet at 200% type.
- The three-pane study desk the book draws (it needs captures indexed by
  concept, a core change).

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
