# ADR-0046: The map arrives with the roadmap, and the roadmap list is a sheet

- **Status:** Accepted
- **Date:** 2026-09-06
- **Deciders:** the user, reporting that the Atlas had disappeared and that the
  roadmaps in You were an unreadable list
- **Supersedes:** the `ConceptsLit(3)` trigger on `Feature::Map`
- **Builds on:** [ADR-0036](0036-the-atlas-is-a-map-not-a-scatter.md),
  [ADR-0045](0045-a-roadmap-concept-carries-prose.md)

## Context

### The Atlas vanished, and the rung's own comment explained why

`Feature::Map` was gated on `ConceptsLit(3)`. Its comment records the history:
it was ten, chosen when the destination was a hashed sky of *touched* concepts,
because a sky of two stars is not worth a tab. Ten took several real sessions to
reach, so the screen the whole product is a metaphor for was invisible for a
week. It was lowered to three.

**ADR-0036 then removed the premise both numbers rested on.** The Atlas now
draws the entire syllabus — 338 concepts, most of them unlit — and does not
depend on what has been touched at all. A reader who has just chosen a roadmap
has a complete world to look at and was being told there was no map of it.

Which is exactly what happened: choosing a fresh roadmap made the tab disappear.

### Thirty-seven roadmaps do not fit on a settings screen

ADR-0045 took the count from 29 to 37, and You drew every one of them inline at
the bottom of the page. It was by a wide margin the longest thing on the screen,
in the place nobody scrolls to browse.

## Decision

### `Trigger::ExamsChosen(1)`

The map arrives when there is a world to draw, which is the moment a roadmap is
in scope. No new trigger variant, no schema change — `ExamsChosen` already
existed for subject filters at two.

On day one, before an exam is chosen, the map is still absent. That is correct
and costs nothing: Arrival is the only screen then anyway.

### The roadmap list is a sheet, reached from a row

You now shows one row — what is chosen, and how many more there are — that opens
the full list with the whole window. The sheet reuses the picker's row shape
(blurb, two lines, count at the trailing edge, shelves by group) rather than
reimplementing it: a second list of the same thirty-seven things with different
rules is how two screens start disagreeing about one set of facts.

What it adds over day one is the thing day one cannot know — which are already
yours, and how much of a new one you would already have done.

There is deliberately **no remove**. The log is append-only and un-choosing an
exam is a real op nobody has designed.

## Consequences

- Verified on the emulator: fresh install, choose a roadmap, and all four tabs
  are present with nothing lit.
- **A test broke for the right reason and was decoupled.**
  `answering_a_card_lights_its_concept` read the *map's* rung to find a
  `ConceptsLit` threshold. It hardcoded ten, was changed to key off the map when
  that became three, and broke again here. Twice it failed for reasons unrelated
  to what it proves, so it now takes the lowest rung using that trigger,
  whichever feature owns it.
- **The receipt in *What arrived* was wrong for one release of this change.**
  `exams_chosen` was worded "With a second exam" because only subject filters
  used it; the map's receipt then named a condition the reader had not met. It
  now branches on the count. A fixed string for a parameterised trigger is a
  bug waiting for the second caller, and this was the second caller.
- `_Exams` and `_ExamRow` were deleted from `you.dart` rather than left beside
  the sheet that replaced them.
