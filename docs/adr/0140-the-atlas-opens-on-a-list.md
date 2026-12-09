# ADR-0140: The Atlas opens on a list, with a search the core answers

- **Status:** Accepted - 25 Oct 2026. The *List* and *Map* links superseded by ADR-0207 (9 Dec 2026): a choice of two pills in the room's head
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words:
  - 20 Oct 2026: *"the atlas section is hard to scroll and dive through the
    colour and graph we use to show things is hard to read and access and not
    that appealing too"*.
  - 21 Oct 2026, shown three redesigns: all three, as views of one Atlas, the
    list first (`docs/memory/research/atlas.md` §4).
- **Amends:** ADR-0036 (the Atlas is a map) - the map stays, behind the list.
- **Numbering:** 0119-0137 are held by the plan's steps.

## Context

The research found the map hard for reasons drawing cannot fix: no search,
no list, an opening zoom at which no concept is named, colours that could not
be told apart in light mode, labels that vanish at 200%, and a canvas
TalkBack cannot read. ADR-0036 had refused a list scrolling *over* the
canvas, because it fights every pan.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **A list as its own view, the map one tap away** (chosen) | One axis to scroll; every row read in order; works at 200%; answers the tester | A second view of one world to keep honest |
| Fix the map only (labels, zoom buttons, contrast) | Smallest change | Still no way to find a topic by name |
| A list sheet over the live map | One screen | ADR-0036's refusal stands: it fights the pan |
| Search in Dart over the titles | No boundary work | A second index of names on one surface (rule 3) |

## Decision

1. **The Atlas opens on a list**: the title, *Map* in the action colour, a
   search (*Find a topic*), *Your paths* / *Everything*, then one row per
   district - its name and, in words, how much of it is held (`1 mastered ·
   22 unlit`) - opening to its concepts, foundations first, each with its
   temperature word beside its pip (I-35). A row opens the concept sheet.
2. **The search is the core's**: `Lexicon::find` (every typed word begins a
   word of a name or alias; a name beginning with the whole query first, then
   the shorter, then by title), `brain_find_concepts` / `findConcepts`, in
   the byte-parity test.
3. **The map is the other view** of the same world, with *List* beside its
   lens switch. A screen that aims at a concept (`MapTarget`) gets the map.
4. **Districts and their order are the syllabus's shape** (`Territory`), as
   the map already reads them (ADR-0036): a property of the content, the same
   for every reader. A district the content does not name is called by its
   first two topics, never by its id. The counts are the core's temperatures
   added up per district, nothing more.

## Consequences

- One scroll axis, no canvas gestures on the default view, and a way in by
  name. The map's own fixes (zoom buttons, shapes per temperature, Semantics,
  the panel's scroll) are not in this step.
- The Stars lens stays for now; removing it needs its own ADR (ADR-0037).
- **It forecloses** a percentage or a ring per district, and sorting districts
  by how well the reader is doing.

## Revisit when

- Readers never open the map: it may become the explore mode only.
- District names read as wrong: the content should author them.
- The zoomable level map lands (the layout moves into the core).

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
