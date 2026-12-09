# ADR-0207: The Atlas in Today's language, with one head and two clear choices

- **Status:** Accepted. Its `[List | Map]` choice on both heads and its lenses on a row of their own superseded by ADR-0208 (9 Dec 2026): on the map the arrow goes back to the list, the lenses stand beside the title, and the list has one ink *Map* button.
- **Date:** 2026-12-09
- **Deciders:** The owner, Abhishek. On 9 Dec they sent a screenshot of the top of the Atlas: *"Theme inconsistency.... Resolve this please ask questions if needed"*. Asked three questions, they answered: *"Well everything in it can be redesigned"*, *"Two control but make atlas more viable the minimalism is containing atlas option in it its not clearly visible and cool"*, and *"Build it now"* (`dec-atlas-redesign`). Claude built it.

## Context

By 9 Dec every screen but day one spoke Today's language (ADR-0206), except
the Atlas. It was the last screen still written in the old look, and the
owner's screenshot showed five things wrong with it:

1. **The map painted outside its box.** `CustomPaint(size: Size.infinite)`
   sat in a `Stack` with nothing clipping it, so the map drew under the clock
   and through the room's head. Every other screen keeps solid ground under
   the status bar (I-86).
2. **Two heads.** The room drew a back arrow (`Room(fill: true)`), and under
   it the Atlas drew its own display-size *Atlas* over a fade, with *List* in
   the action colour and the two lenses as faint words (*Terrain · Stars*,
   ADR-0058). Every other room has one head that turns to sharp glass once
   something is under it.
3. **The concept panel was the old glass**: a blur, a drop shadow and a
   white rim. The new look has no shadows, and a panel that is read is
   paper (ADR-0206).
4. **The list repeated it**: a second big *Atlas* with a *Map* link
   (ADR-0140), the old search field and the old rows.
5. **Long roads scribbled across the map.** ADR-0091 drew a road longer
   than `farRoad` faint. Faint, there were dozens of them, and together they
   were the grey scratch over the top of the screenshot.

None of this showed in the goldens, because the camera photographed the
Atlas standing alone, never inside its room - the known-traps "standing on
its own" gap.

**How "make atlas more viable" was read.** *Viable* as *visible*: keep the
two controls, but stop hiding them in faint words; make them plainly
visible. And make the Atlas itself easy to find, since its way in was a
plain row on Path. Both were done, and the owner was told this is how it
was read.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **One head for every room (`RoomHead`), the Atlas drawing it over its map; both controls as `PaperChoice` pills** (chosen) | One head on every screen; the choices read at a glance, chosen one filled in ink, said as *selected* to a screen reader; the same pill as everywhere else | The head gets a second row on the map, and a third at 200% on a narrow phone |
| Keep the Atlas's own title strip, restyled in paper | Smallest change | Still two heads inside a room: the inconsistency the owner sent |
| One control: a single menu holding List, Map, Terrain and Stars | Shortest head | The owner asked for two controls; a menu hides the choice behind a tap, which is the opposite of *clearly visible* |
| Leave distant roads faint, only thinner | Keeps every link on screen | Still a scratch over the map; a road is one tap away when traced, which is when it means something |

## Decision

1. **`RoomHead` in `shell/room.dart`** holds the back arrow, the title, an
   optional `trailing` control (beside the title while both fit on one line
   at the reader's size, on a row of its own when not) and an optional
   `below` row. It sits on `PaperGlass` and is glass when `under`. Plain
   rooms draw exactly the head they drew before; no other room's golden
   moved. `RoomHead.heightFor` measures the same rule, with the pills'
   real height (`PaperChoice.rowWidth` and `PaperChoice.heightFor`), so
   what pans or scrolls under the head starts below it on the first frame.
2. **A fill room is clipped under a solid status inset** and gives its
   screen the way back through `RoomScope`. The screen draws `RoomHead`
   itself. The Atlas's canvas also has its own `ClipRect`.
3. **The Atlas's head**: ← · *Atlas* · `[List | Map]`, then
   `[Terrain | Stars]` on the map. Always glass on the map; on the list,
   glass once it scrolls. `_TitleStrip`, `_Lenses`, `_LensSwitch`,
   `headerStacks` and the vignette are deleted. This supersedes ADR-0058's
   readout switch and ADR-0140's List and Map links.
4. **A road longer than `farRoad` is not drawn at rest**, only when a tap
   traces it. This supersedes ADR-0091's "drawn faint". The painter
   reports `drewFar` for the test.
5. **The map's names are set in the paper's face** at 13pt, districts in
   its label weight, in place of the instrument caption.
6. **The concept panel is a paper card**: the sheet's colour, the card's
   radius, a hairline, no blur and no shadow, solid under Frosted too. The
   temperature is a dot and its word (I-35), the steps are `PaperRow`s,
   *Back* and *Close* are word buttons, and one ink *Open* opens everything
   about the concept. The leader line from the star stays.
7. **The foot is a sharp-glass capsule, *How things work ›*.** That is the
   name the room it opens has had since M6; it said *Curious* over *What no
   syllabus claims*. `PaperGlass` gains a `radius` for it.
8. **The list** has no title of its own: a paper search field, *Your paths
   / Everything*, and each district a `PaperBlock` with its name, the
   temperatures in words, a thin bar in their colours, and its concepts as
   rows when opened. Search results are rows in a block.
9. **Path's door is a tile with the reader's own map**: `MapMiniature` (in
   `design/lenses.dart`, which reads the old palette so Path never does),
   still, its own layer, then *Atlas*, *Every concept as a map* and an ink
   *Open*. Without a world loaded it is the tile without the picture. **No
   count on it**: the whole map's number beside Path's own *41 concepts*
   would be two numbers for one word.
10. **`atlas.dart` and `atlas_list.dart` leave the old look's list.** The
    painters still take a `Palette`, read inside `lenses.dart`
    (`LensData.of`), until the old look is deleted (M7).

## Consequences

- The Atlas has one head, like every room, and the map never paints under
  the clock or the head.
- The camera now shoots the Atlas in its room: the map, the stars, the
  callout and the list (light, dark, 200% on the small phone, scrolled with
  a district open). 23 goldens re-recorded and 5 new, 416 in all. Only the
  Atlas's and Path's shots moved.
- A screen that floats anything over the map still owes the painter its
  rect (`known-traps.md`, the collision list): the head's measured height
  and the foot's are `insetTop` and `insetBottom`.
- A long road is invisible until traced, so the shape of the whole graph is
  no longer on screen at rest. The traced chain is where the product's
  sentence lives (*you never learned the thing under it*), and it is still
  drawn in full.
- **Not tried on a phone.** Pinch, pan and the stars' turn under a glass
  head, and the cost of the head's blur over a moving map, need a device.
  The glass is one `BackdropFilter` for the head and one for the foot, the
  bar's budget.
- **It forecloses** the Atlas drawing a title or controls of its own over
  the map: anything new goes in `RoomHead`'s `trailing` or `below`.

## Revisit when

- The owner, on a phone, finds the head too tall on the map, or the pills
  in the way of a pan. Then the lenses could move into the foot beside the
  door.
- A reader cannot find a prerequisite three districts away because its road
  is hidden at rest.
- The head's glass costs frames on a mid-range Android over a moving map.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
