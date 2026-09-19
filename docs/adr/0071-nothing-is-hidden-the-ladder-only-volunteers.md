# ADR-0071: Nothing is hidden; the ladder volunteers and never gates

- **Status:** Accepted
- **Date:** 2026-09-18
- **Deciders:** the user — *"lets just not hide them, we will just not promote
  them; we will only promote ourselves as a second brain app"*
- **Builds on:** ADR-0028 (the disclosure screen, deleted — the ADR itself was
  removed on 2 Sep 2026 and is in the zip; its argument survives in
  `WHAT-WE-ARE-BUILDING.md` Part 9),
  [ADR-0036](0036-the-atlas-is-a-map-not-a-scatter.md) (the map draws the whole
  syllabus)

## Context

The rule was already written down. `WHAT-WE-ARE-BUILDING.md` says of the
disclosure ladder: *"hidden is not absent — nothing on this ladder gates
anything. You must expose everything. The ladder decides only what to
volunteer."*

**One place disagreed with it: the navigation bar.** `CoreView.mapArrived` kept
the Map out of the bar until rung 4 fired, and two `onOpenMap` affordances —
including the tap on the reader's own sky — were null until then.

ADR-0036 had already removed the premise underneath that. The map used to draw
only *touched* concepts, so a map on day one was two stars and not worth a tab.
It now draws the **whole syllabus, most of it unlit**, which means there is a
world to look at the moment a roadmap is chosen. A reader who had just chosen
one was being told there was no map of it.

Separately, the product's own argument against a locked feature is ADR-0028's:
a list of what you cannot have is **a paywall with no price**. A feature that
exists and is withheld is that. A feature that exists and is simply not
advertised is not.

## Decision

### 1. No feature is gated

Everything is reachable from day one. The Map is in the bar as soon as there is
a bar, and both `onOpenMap` affordances always work. The rule is one function,
`barFor`, and it has a test — which the old rule never did, which is why a
written rule and the code disagreed for weeks.

### 2. The ladder stays, as a receipt and one quiet offer

`LADDER`, `Readiness`, `FeatureEnabled` and `FeatureDismissed` are unchanged.
They record when something became *worth* using, so You can show what turned up
and why, and so the companion can volunteer at most one thing. **They are never
permission.**

### 3. Day one still has no bar, and that is not a gate

One decision on screen and nowhere else to go. A bar there would be tabs
pointing at screens with nothing on them yet. The shell draws no bar for a
single destination, so this falls out rather than being enforced.

### 4. Promotion is the thing we restrict, not access

The app is described to the world as **a second brain**. Roadmaps, review, the
map, the diagnosis and the rest are found by using it — not hidden from the
reader, and not advertised at them either.

## Consequences

- **A reader on day one can open a nearly-empty Map.** That is the honest state
  and it is what ADR-0036's map is for: the scope of what is ahead, before any
  of it is yours.
- The *turn everything on now* row in You has less to do. It stays, because a
  dismissed feature is still something a reader can have back.
- `CoreView.mapArrived` and `hasArrived` are deleted. `LadderRung.arrived`
  stays, because the receipt still needs it.
- **The lesson, which is the durable part:** a rule written in the carry-over
  file is not enforced by having been written. This one was contradicted by the
  code, in the file most people read first, and nothing failed. It now has a
  test, and the test was mutation-checked by putting the gate back.

## Revisit when

Day one turns out to be genuinely confusing for real readers on a real device.
The answer then is **ordering and wording on Today** — which is already the one
screen allowed to have an opinion — and not hiding tabs again.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
