# ADR-0208: On the map, the arrow goes back to the list

- **Status:** Accepted
- **Date:** 2026-12-09
- **Deciders:** The owner, Abhishek. On 9 Dec, after the Atlas redesign (ADR-0207): *"Once map is opened a small back arrow next to atlas can to the work of getting back to list ...."* (`dec-atlas-back-to-list`). Claude built it.

## Context

ADR-0207 gave the Atlas one head with two choices drawn as pills:
`[List | Map]` beside the title on both the list and the map, and
`[Terrain | Stars]` on a second row on the map. The owner looked at it and
pointed out that once the map is open, the back arrow next to *Atlas* can
take the reader back to the list. A `List` pill on the map said the same
thing as that arrow, in a second place.

Two things were not said and had to be chosen:

- **How the list reaches the map**, once there is no `[List | Map]` choice.
- **What system back does on the map.** If the arrow goes to the list but
  Android's back leaves the room, the same gesture means two things on one
  screen, which `mobile-ux` and `apple-feel` both rule out.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Keep `[List \| Map]` on both heads and also send the arrow to the list | Nothing moves | Two controls for one act, the duplication the owner pointed at |
| **The map's arrow goes to the list, system back too; the list has one ink *Map* button; the lenses move up beside the title** (chosen) | One way back, said once; the map's head shrinks to one row, so more of the map shows; the list's way to the map stays as visible as the owner asked in ADR-0207 | A reader who came to the map from a row on Today (`MapTarget`) needs one more back to leave: map, then list, then out |
| The list reaches the map through a picture of the map at the top of the list | Shows what the map is | A second door shaped like Path's, and the list's first screen loses a third of its height to it |
| An outlined (quiet) *Map* button on the list | Lighter | The owner asked in ADR-0207 that the way into the map be clearly visible, and outlined it reads as secondary |

## Decision

1. **On the map, the head's arrow goes back to the list** the Atlas opens on
   (ADR-0140). TalkBack hears it as *Back to the list*. Where the map stands
   alone (`onList` null), the arrow leaves the room as before.
2. **System back while the map is up goes to the list too.** `AtlasHome`
   claims back from the shell (`claimBack`, as Review does). On the list it
   does not, and back leaves the room as in every other room.
3. **The map's head holds no `[List | Map]` choice.** `[Terrain | Stars]`
   moves up to the head's far end, beside the title, and steps onto its own
   row under the title at sizes where it does not fit (`RoomHead.fitsBeside`).
4. **The list's head has one ink *Map* button** in place of the choice, sized
   at the reader's text size (`InkButton.sizeFor`) so the head is measured
   before it lays out, as ADR-0207 measured the pills.
5. A screen that asked for a place on the map (Today's rows, `MapTarget`)
   still opens on the map. Back from there is the list, then out - the same
   rule everywhere, rather than a map whose back depends on how it was
   reached.

Supersedes ADR-0207 §Decision's `[List | Map]` choice on both heads and its
lenses on a row of their own. Everything else in ADR-0207 stands.

## Consequences

- One way back from the map, said once. The map's head is one row of glass
  at ordinary sizes instead of two, so about 50 more points of the map show
  under it.
- `RoomHead` gained `backLabel` (what the arrow says to TalkBack) and
  `fitsBeside`. Its `below` row is no longer used by any room; it is kept
  for the next room that has more than one control, and costs nothing.
- `atlasViews` is gone; nothing else used it.
- **Forecloses** switching between the list and the map with one control on
  either screen; the list's way there is the *Map* button, and the way back
  is the arrow.
- 12 goldens re-recorded (the map, the stars, the callout, the list and the
  list scrolled); no other surface moved. No op, no schema change.

## Revisit when

- A reader on a phone backs out of the Atlas by mistake from the map, or
  expects the arrow to close the Atlas - then the arrow on the map may need
  to say where it goes in words.
- The owner reaches the map from Today's rows often and finds the extra back
  tiresome - then a map opened at a place (`MapTarget`) could leave the room
  on back.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
