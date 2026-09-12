# ADR-0059: A sheet is a route, said by hand

- **Status:** Accepted — built 12 Sep 2026
- **Date:** 2026-09-12
- **Deciders:** the accessibility line in `WHAT-WE-ARE-BUILDING.md` Part 14,
  which turned out to be wrong in two places and right in the one nobody had
  looked at
- **Builds on:** [ADR-0046](0046-the-map-arrives-with-the-roadmap.md),
  [ADR-0058](0058-the-sky-is-the-path.md)

## Context

Part 14 said accessibility was half-done and named four things still missing:
a keyboard path through the popup, focus management on overlays, reduced-motion
handling for the sky, and a real screen reader on a real device.

Checked against the code, two of the four were already built and the doc had
simply never been corrected. The popup has `keydown` handlers on all three of
its overlays, moves focus on open, restores it on close, and carries
twenty-three `aria-*` attributes and nine roles. `sky.dart` reads `reduced(context)` and falls back
to a static Constellation, exactly as its own header comment claims.

The third was real, and worse than "focus management":

**The shell has no `Navigator`, so a sheet is a widget in a stack.** It draws
over the destination and leaves it precisely where it was — in the semantics
tree, in the focus order, and, for a second sheet, under the first. A modal
route would have given all three boundaries away for free. Nothing gave them to
this one. A reader on TalkBack swipes past the last control in the sheet and
lands in the destination behind it: rows they cannot see, behind a scrim that
refuses the tap they would then make.

And the panel's only grip is a 4pt bar moved by a vertical fling. A drag is not
an affordance a screen reader can use, so the sheet was a room with no door.

## Decision

**The shell declares by hand what a route would have declared for it.**

1. **Everything under the sheets leaves the semantics and focus trees while one
   is up** — `ExcludeSemantics` and `ExcludeFocus`, both driven by
   `_sheets.isNotEmpty`. Not a branch between two trees: the wrappers are always
   present and only their flag changes, because rebuilding the peers under a
   different parent would throw away every scroll position and any review in
   progress.
2. **Only the top sheet is reachable.** The same two wrappers, per sheet, on
   `i != _sheets.length - 1`.
3. **A sheet is a route scope** — `Semantics(scopesRoute: true,
   explicitChildNodes: true)` around the whole thing, which is what tells a
   screen reader a new surface arrived rather than that some controls appeared.
4. **Two spoken ways out.** The scrim is a button labelled *Dismiss*, the
   platform's own wording for a barrier; the handle is a button labelled
   *Close*, and being first in the panel it is heard before the contents. Both
   carry `onTap` rather than relying on a synthesised pointer, because the
   handle takes a vertical drag and no tap at all.

## Consequences

- The way out is announced before the contents of every sheet in the app —
  eleven `showSheet` call sites, none of which announced one before. The four
  places that reach past it for `pushSheet` directly, Review among them, draw
  their own chrome and get only the exclusions; a mode that fills the window
  has no scrim and no handle to label.
- Part 14's accessibility row is rewritten to say what is actually true. What
  remains is the one thing that cannot be tested from here: a real screen reader
  on a real device.
- Nothing changed on screen. Every one of the 113 goldens is byte-identical,
  which is the whole reason this survived six design passes.

## What was considered and rejected

**Giving the sheet a name to announce** (`namesRoute`), which would have meant
a label parameter on `showSheet` and eleven call sites inventing a title. The
scope is what a screen reader needs to change context; a name it can read off
the panel's own first line.

**Testing it with `find.bySemanticsLabel`.** It reads each render object's
cached semantics node, which outlives the node's removal from the tree — the
first version of both tests passed against the unfixed shell. They now walk
`tester.semantics.simulatedAccessibilityTraversal()`, which is the tree as the
platform receives it, and both were confirmed to fail with the fix backed out.

## Revisit condition

When a real screen reader on a real device finds an order that reads wrong —
at which point the fix is a traversal order on the panel, not another exclusion.
