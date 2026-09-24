# ADR-0088: One sheet however deep, with the road back across its top

- **Status:** Accepted — built 24 Sep 2026
- **Date:** 2026-09-24
- **Deciders:** the owner ("it gets really clumsy when diving deeper and
  deeper … can something be done about it"), and the design below
- **Builds on:** [ADR-0059](0059-a-sheet-is-a-route-said-by-hand.md) (a sheet
  is a route declared by hand)

## Context

A concept's sheet is a door. Every name on it (*Built on*, *Made of*, *Shown
by*, *Leads to*, *On the same principles*) opens that concept's own page, and
following an idea through them is how a reader learns why something matters
rather than looking it up. That recursion is the point, and nothing here
changes it.

How it was drawn was a different matter. `showConcept` pushed a **whole new
sheet** for every tap, from anywhere, including from inside a sheet. Its only
recorded reason was a comment: a reader who followed a chain of foundations
walks back out of it the way they came in. That part is right, and it is kept.
Everything else about it scaled badly with depth:

- **A scrim per level.** Each sheet brings its own 44% black. Three deep, the
  screen behind is about 82% black, and the reader has lost the room they
  started in without having left it.
- **Panels behind panels.** Each page sizes itself, so a short page over a tall
  one shows the edge of the one below above its own top. What shows is layers,
  not a place.
- **No word for where you are.** Nothing named the concepts above this one.
  Three taps in, *how did I get here* had no answer except backing out to see.
- **One tap per level to leave.** The scrim closed only the top sheet, so
  leaving from five deep took five taps, and each one looked like a fresh
  panel falling away.
- **Loops grew the stack.** Primes is built on Factors, and Factors leads to
  Primes. Walking between the two stacked them forever.
- **Every step rose from the bottom.** A sheet rises, so every sideways move
  through the graph was drawn as a new layer arriving from below. That is the
  wrong direction for what happened (`apple-feel` §8: enter and exit along the
  same path).

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keep the stack; soften the scrims and give each panel a close-all | Smallest change | Still layers of panels, still no account of where you are; a close-all is a second way out bolted onto the first |
| Replace the page with no history | One panel, simplest code | Back no longer means back, and walking back out the way you came in is the one thing the old design got right |
| Cap the depth (say, three) | Bounds the damage | An arbitrary number where the syllabus has none; the fourth door silently stops being one |
| Push inside the sheet as an iOS navigation stack does: full-width slide, the previous page parallaxed beneath | The most native reading on iOS; a tracking edge swipe falls out of it | Two pages of different heights in one panel mid-swipe; a full-width slide inside a bottom sheet reads as a second navigation system; the most code |
| **One sheet with a trail: each step replaces the page, and the concepts before it are named across the top** | One scrim, one panel, and a place named at every depth; back still walks out step by step; leaving is one act | A new moment in the motion table; the trail row has to survive 200% type on a 360pt phone |

## Decision

**One sheet, however deep.** Tapping a neighbour inside a concept sheet
replaces the page in the same panel. Tapping a concept anywhere else (a star,
a Path row, a note) still opens a sheet of its own, and a trail starts there.

1. **The trail is the road back, and each concept is on it once.** Reaching a
   concept already on the trail goes *back* to it, cutting off everything
   after it, so the trail is always a simple path home and never a loop.
2. **Back steps out one concept at a time.** System back (claimed through
   `ShellScope.claimBack` while the sheet is on top), the chevron at the start
   of the trail, or any name on the trail to go straight to it. Back from the
   first concept closes the sheet.
3. **Leaving is one act from any depth.** A tap on the scrim or a drag on the
   handle closes the whole trail.
4. **The trail is drawn only when it has something to say.** At the first
   concept there is none, and the sheet looks exactly as it always has. From
   the second, a row under the handle holds a drawn chevron and the concepts
   before this one, oldest first, and it stays in place while the page
   scrolls. The page's own name is not repeated; it is the title just below.
   A long trail scrolls sideways and opens on its end, so the step back is
   always in view. Nothing is cut to an ellipsis.
5. **The sheet grows once.** On the first step the panel rises to its full
   height (90% of the window, as every sheet's ceiling already was) and stays
   there, so its top edge never moves between pages.
6. **A step is a fade-through, 16pt along the direction of travel**, on the
   one curve: out in 100ms, in over 200ms. Deeper travels left, back travels
   right. The old page is gone before the new one arrives, so two pages never
   overlap, and the scroll is restored while nothing is drawn. A second tap
   mid-step turns the page round from where it is. **Not a spring:** a tap has
   no velocity to inherit. Reduced motion keeps the fade and drops the 16pt.
   The row is added to the duration table (`D.trail`, `D.trailOut`).
7. **Each page reopens where it was left.** Going back returns to the same
   scroll line. A page stepped back past is finished with: reached again later
   it opens at its top.
8. **A page changed in place is announced** by name to the screen reader. A
   sheet arriving is a new route scope and is announced by that; a page
   swapped inside one is not, and TalkBack would otherwise hear nothing happen.
9. **Nothing is recorded.** Where a reader wandered is not a fact about what
   they know. The concept sheet has never written an op and still does not.

## Consequences

- **Easy:** following an idea five concepts deep costs one scrim, one panel
  and one tap to leave, and at every depth the reader can see how they got
  there.
- **Easy:** `Sheet` gained three optional, inert-by-default parameters (a
  pinned `header`, a `controller`, and `tall`, which is nullable so that no
  other sheet animates its height). Every other sheet renders exactly as
  before, and all 122 existing goldens are unchanged.
- **Hard:** there is no finger-tracking swipe back *inside* the sheet. Android
  has its system back gesture, which works. iOS has the chevron and the names,
  but no edge swipe, and `apple-feel` ranks a missing back gesture fifth among
  the things that give a build away. It is left out because a swipe that does
  not track 1:1 is worse than none, and tracking one properly needs the
  previous page drawn underneath, which this fade-through deliberately never
  does.
- **Forecloses:** two concept sheets stacked on each other from inside a
  concept sheet. A concept sheet over a *note* sheet still stacks, because
  that is two different objects rather than one walk.
- Checked by `app/test/trail_test.dart` (eight tests, through the real shell,
  on the core's own answers in `test/fixtures/trail.json`) and a new camera
  shot, `trail`, three concepts deep at both widths, both themes and all three
  type sizes.

## Revisit when

- iOS ships and the missing edge swipe is felt on a device. The answer is then
  likely a tracking swipe that drags the page aside and fades the previous one
  in beneath it: a new ADR, since it changes what a step draws.
- Readers routinely go deeper than the trail row can show at 200%. The signal
  would be a trail that is mostly scrolled off, on the phones people actually
  hold.
- A second kind of sheet starts wanting a trail (notes linking notes is the
  likely one). Lift the trail out of `concept.dart` then, not before.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
