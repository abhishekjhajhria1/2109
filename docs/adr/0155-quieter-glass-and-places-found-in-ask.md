# ADR-0155: Quieter glass, soft tiles, and places found in Ask instead of an All button

- **Status:** Accepted - 6 Nov 2026. Built the same day: the All button,
  the swipe up and the Everything sheet removed; the doors kept in
  `sheets/doors.dart` and offered by Ask as the reader types; hue tiles as
  soft tints; the bar's lens without a shadow and the selected destination
  in ink; a fainter first light inside sheets. Supersedes
  [ADR-0154](0154-everything-and-the-liquid-bar.md) in part. Not yet on a
  device. **Superseded in part by
  [ADR-0156](0156-day-one-questions-three-tabs-and-paper.md)** (9 Nov 2026):
  tiles are ink on the well, and Ask is a box on Today, not a tab. **Amended by
  [ADR-0197](0197-thirteen-doors-one-name-per-thing-six-haptics.md)** (7 Dec
  2026): Go to offers thirteen doors, then Settings' own rows.
- **Date:** 2026-11-06
- **Deciders:** the owner, with Claude. Their words, 6 Nov 2026: *"The theme
  looks very cartoonish can we do another round of adjustments and remove
  that everything/ all button from navigation bar just make things we
  already have easy to navigate and use and liquid glass and glassmorphisim
  should also be or have touch of minimalism"*.
- **Builds on:** ADR-0154 (the doors, the lens, glass sheets, cool Dawn),
  ADR-0150 (Ask in the bar)

## Context

ADR-0154 answered "too minimal, hard to get around" with an App
Library-style sheet behind an *All* button and saturated, app-icon tiles.
Seen in the screenshots and the APK, the owner found it cartoonish and did
not want a new button in the bar. Two things were still wanted: the places
the app already has should be easy to reach, and the glass should stay -
with restraint.

## Options considered

| Option | For | Against |
|---|---|---|
| Keep Everything, reach it from somewhere quieter (a corner, You) | No loss of the drawer | Still a second place to learn; a corner button is hidden navigation |
| Drop the drawer and the doors entirely | Simplest | Back to forty places reachable one way each - the original complaint |
| **Ask finds the places**: typing *gym*, *map*, *settings* offers the place above the box | Ask already answers "what do you want to know, or get done?"; no new control; the doors and their words are kept | Found by typing, not by browsing; the hint has to say so |

## Decision

1. **No All button, no swipe up, no Everything sheet.** The bar is the
   four destinations again, on one pane of glass with one blur.
2. **The doors stay** (`sheets/doors.dart`: `Door`, `allDoors`,
   `doorsFound`). As the reader types in Ask, up to three places the words
   name appear above the box under *Go to*, each a row; a tap opens it and
   clears the box. Two letters at least; nothing at all when nothing
   matches, so a question is never crowded by guesses. The box's hint says
   it: *Ask, or name a place to go*.
3. **Hue tiles are soft**: the door's colour at about 12% as the tile's
   fill, the mark in a deeper shade of the same colour (the light end by
   night). No gradient, no white mark, no highlight. The mark holds 3:1 on
   its tint in Dawn, Night and Dusk (`test/hue_test.dart`).
4. **Quieter liquid glass**: the lens loses its drop shadow and keeps a
   hairline rim; the destination showing is ink, one weight heavier, rather
   than the accent - the lens is the mark. Inside a sheet the first light is
   a breath of it (45%, shorter), not the destination's full sunrise.
5. Kept from ADR-0154: the lens that glides and follows a drag, glass
   sheets, cool Dawn, lighter wells by night, first light fading out.

## Consequences

- Every place is still one word away, from the bar's third tab.
- Tests: `test/doors_test.dart` (6: the bar holds four destinations and no
  All; a typed place is offered and opens; a word the app knows another way
  finds it; a question gets no *Go to*; limits; names), `test/hue_test.dart`
  (2). `everything_test.dart` removed. The camera redrawn; the `everything`
  frames removed, `chat-go-to` added.
- Not done: the bar shrinking on scroll, pure black, Dusk retinted, Today on
  Now and Next.

## Revisit when

- Testers cannot find a place and never think to type it in Ask.
- The soft tiles read as too faint in sunlight.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
