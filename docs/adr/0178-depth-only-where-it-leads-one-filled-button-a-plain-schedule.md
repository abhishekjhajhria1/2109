# ADR-0178: Depth only where it leads, one filled button, a plain schedule

- **Status:** Accepted - 13 Nov 2026. Built the same day; tested in widget
  tests and the camera, both themes. **Not yet on a device.**
- **Date:** 2026-11-13
- **Deciders:** the owner, with Claude. Asked on 13 Nov 2026: *"Well alot of
  things can be improved andmadr luxe and minimal type and easy to use please
  do that so appeal and feel can be improved"*.
- **Builds on:** ADR-0164 (glass painted, with a shadow outside it), ADR-0158
  (one filled button on Today), ADR-0177 (Next and the labelled Add buttons).
  **Refines** ADR-0164's shadow and ADR-0117's key on You.
- **No schema change.**

## Context

Read through the `taste` skill, the screens after ADR-0177 were calmer but not
yet expensive. Four things made them busy:

1. **Every pane cast a shadow** - the Now card, each go-ahead, the week door,
   each block of the day, You's four tiles. When everything lifts, nothing is
   above anything: depth spent on texture.
2. **Up to four filled accent buttons at once** on a full day: *Begin
   review*, *I was there*, *Add to my list*. Four answers to *what do I press?*
3. **The rest of the day was five boxed cards, each with an arrow**, though
   the rail beside them already said they belonged together.
4. **You still had the round microphone key**, justified as "the same key in
   the same corner as on Today" - untrue since ADR-0177.

## Decision

1. **Only the pane that leads the screen casts a shadow** (`Frost(strong:
   true)` - the Now and Next cards). Every other pane keeps its frost fill and
   lit rim and sits flat; a `Panel` (a list) never lifts.
2. **One filled button.** A go-ahead's yes is now **soft**: the accent's word
   on a wash of the accent (`Act(soft: true)`), still clearly the answer,
   never a second solid button. The filled accent is what to do next.
3. **The rest of today is a schedule**: the time, the kind's dot on the rail,
   the title and its line - no box, no arrow. The whole row still opens the
   block, with the press's fade.
4. **The week door leaves Today once the week is set up**; it stays an
   invitation until then, and lives on You after. A door drawn on two screens
   was read twice.
5. **You's way in is labelled**: a *+ Add* pill in the corner the key held,
   opening every way in (say, record, write, photos, scan, a PDF, a thing to
   do).

Not changed, and still the owner's: *go-ahead*, the season label, the arc.

## Options considered

| Option | Why not |
|---|---|
| Drop the frost and go flat paper everywhere | The owner chose frost over the moving light (ADR-0159); the shadow was the busy part, not the glass |
| Keep shadows, make them fainter | Fainter on every card is still every card; hierarchy needs a difference, not a smaller sameness |
| Outline-only go-ahead buttons | Then *I was there* and *Missed it* look alike; the wash keeps the yes the answer |
| Remove You's way in entirely | Recording, scanning and PDFs would only be reachable from Ask's *Go to* |

## Consequences

- `notes_test.dart` checks You's *Add*; the camera's Today, You and Path shots
  were re-recorded (Path's panes lost their shadows; nothing else on it moved).

## Revisit when

- A tester misses the yes of a go-ahead, or presses a schedule row expecting
  nothing to happen.
