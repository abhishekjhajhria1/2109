# ADR-0110: Notes kept like Keep - on Today, pinned, archived, labelled and ticked

- **Status:** Accepted - 17 Oct 2026. Supersedes the first bullet of
  [ADR-0054](0054-the-instrument-pass.md) §6 (*writing left Today for You*)
- **Date:** 2026-10-17
- **Deciders:** the owner (*"let's make it more like a second brain and let it
  have Google notes and oneplus plus mind app features too"*, 17 Oct 2026, and
  four answers the same day: **all three parts, in order** - Keep's basics,
  then a Mind Space that pulls dates out, then keeping the screen from a tile;
  notes **on Today**; **labels, not colours**; a **Quick Settings tile** for the
  screen), with Claude
- **Builds on:** [ADR-0048](0048-the-second-brain-had-no-door.md) (notes were
  written and nothing could show them), [ADR-0050](0050-a-note-is-stored-as-what-was-typed.md)
  (the editor), [ADR-0081](0081-today-composed-by-the-reader.md) (Today's bands),
  [ADR-0103](0103-tasks-and-a-day-the-core-plans.md) and
  [ADR-0104](0104-words-to-listen-for.md) (a task, and a line to come back to)

## Context

Google Keep is the notes app most phones in India already have, and it is good
at four things: a note is **one tap from the home screen**, the ones that
matter are **pinned** at the top, the rest can be **archived** without being
lost, and a list **ticks**. It also colours notes, labels them, reminds you of
one, holds photos and drawings, and is shared with other people.

What Nogging had on 17 Oct 2026, measured rather than remembered:

| Keep | Here |
|---|---|
| Write a note in one tap | **Two taps**: the capture key, then *Write it*. Then nowhere to see it again except a row on You |
| A grid of notes, pinned first | A list in a sheet opened from You, newest first. Nothing pins |
| Archive | **Nothing.** A note, once written, is on the list forever |
| Checklists you tick | `- [ ]` parses (`markdown::Kind::Task`), and the editor shows it as the raw characters. Nothing ticks |
| Labels | `#tags`, parsed by the core and drawn as words under a note. Nothing filters by them |
| Colours | None - and on purpose (below) |
| A reminder on a note | A *line* of a note can become a task at a chosen time (ADR-0104). A whole note cannot |
| Search | Done: BM25 over notes and captures (ADR-0063) |
| Read text out of a photo | Done: a shared screenshot is read on the phone (ADR-0083) |

**Writing was on Today once and was taken off it.** ADR-0054 §6 moved the
notes block and *Say it instead* to You, because they were the second and third
doors on the most crowded screen. The owner's answer on 17 Oct 2026 puts notes
back, and this ADR answers that ADR's reason rather than ignoring it: the band
is **one** door, not three; it is absent until there is a note; it is four
notes at most; and it is a band, so a reader who finds Today crowded turns it
off in *What Today shows* and the screen is as ADR-0054 left it.

The owner's Plus Mind half - one gesture keeps what is on screen, and the date
in it becomes a calendar entry - is Parts 2 and 3, each its own ADR. This one
is Keep's basics, because the other two keep things *into* the place this one
makes.

## Options considered

**Where notes live.**

| Option | Pro | Con |
|---|---|---|
| A fifth destination, *Mind* | Keep's own shape; room for a grid | A fifth peer in a four-tab bar, for a reader who opens the app two or three times a day to study |
| Where they are, improved | Nothing moves | The owner's whole complaint: a second brain you cannot see is not one |
| **A band on Today** (the owner's pick) | Seen on every open, in the screen the reader already comes to; the full grid is one tap below it | Today grows one band; a reader who composed their own Today has to turn it on |

**Colours.**

| Option | Pro | Con |
|---|---|---|
| Keep's colours | Familiar | **In this app a colour is a claim about how well somebody knows something** (`taste`, I-35). A yellow note beside an amber concept says two things in one colour, and one of them is false |
| **Labels, from the `#tags` that already exist** (the owner's pick) | Nothing new to learn or store; typing `#exam` in a note labels it, as it does in Keep | No colour at a glance - a label is a word |

**Pin and archive.** As settings outside the log, they would be lost on a
reinstall and differ between the phone and the browser, so they are ops. As
four ops (`NotePinned`, `NoteUnpinned`, ...) or as two carrying a bool: **two,
carrying the state**, as `TaskDone { done }` does - the last op for a note is
its state, and two devices disagreeing is the later op, with nothing to merge.

**Ticking a box.** A `TaskTicked` op would hold a second copy of something the
note's own text already says, and the two would disagree the first time a box
was ticked in one place and edited in the other. So **a tick rewrites the
block's own source**, `- [ ]` to `- [x]`, through the `BlockUpserted` every
edit already writes - **keeping the block's id**, so a card or highlight
anchored to that line survives (I-7).

**A reminder on a note.** A new op would be a second kind of reminder beside
`TaskSet`. A task already carries `TaskSource::Note`, so a note's reminder is
**a task**: *Come back to "Ratios"*, planned when the reader picks, through the
same sheet a line uses.

## Decision

1. **Two ops, a widening (schema 14 to 15):** `NotePinned { note, pinned }` and
   `NoteArchived { note, archived }`. The last one for a note is its state.
   Neither moves `edited`: pinning a note is not writing it.
2. **Archived is about the shelf, never about knowledge.** An archived note
   leaves Today and the grid's main shelf and sits on its own *Archive* shelf.
   It is still searched, still linked, still a backlink, and **its cards stay
   due and its concepts stay lit** - putting a note away is not forgetting what
   it taught (I-81). Restoring it brings back its pin as it was.
3. **`Band::Notes`**, drawn after *Waiting* in the default order (what you
   saved, then what you wrote), arriving on day one, **absent until there is a
   note** - the capture key's *Write it* is how the first one is written. It
   shows **pinned notes first, then the most recently edited, four at most**,
   each as a glimpse (its name and a few lines, boxes drawn as boxes), and one row
   to the grid. A reader who composed Today keeps their composition; the band
   is offered in *What Today shows*.
4. **The grid** replaces the notes list: *Pinned*, then everything else, newest
   work first; a row of labels to filter by, each with how many notes carry it;
   *Archive* at the foot; *Write a note* as its one primary action. The core
   answers the shelf - its notes, their order, the labels and the counts
   (`note_shelf`); the surface draws them.
5. **Ticked in the note.** Under the text, the note's boxes are drawn as boxes
   and tap to tick. The core flips the marker (`markdown::check`) and answers
   the one op; the editor saves what was typed first and reloads after, so
   nothing typed is lost.
6. **Pin, archive and *remind me* are rows at the foot of a note.** Archive is
   done at once and undone from the toast, never confirmed.
7. **No colour anywhere on a note.** Labels are ink on a sunk chip, as tags
   already are.

## Consequences

- **Easy:** a note is one tap from Today and can be kept at the top or put
  away; a shopping list or a revision list ticks; `#exam` is a filter.
- **Nothing on disk moves.** Old logs read unchanged; an older build refuses a
  log holding the new ops, which is what the version is for (ADR-0014).
- **Readers who composed Today do not see the band** until they turn it on.
  That is ADR-0081's rule, kept: a choice made stays made.
- **Today's photographs change.** The camera's Today frames gain the band for a
  log with notes in it; the goldens are rendered on Windows (`check.yml`'s
  note) and are re-shot there.
- **Forecloses:** a separate *trash* that empties itself. In an append-only log
  nothing is erased, and an archive that is honest about that is the only kind
  of delete this product has.
- **Not here, and not refused:** photos and drawings in a note (they need the
  blob store), sharing a note with a partner (a box carries a shape, never
  text), an AI that writes a list (the reader's own key can, later), Mind Space
  and pulling dates out (Part 2), and keeping the screen from a tile (Part 3).

## Revisit when

- Readers keep notes they never open again: archive is then being used as a
  bin, and an honest bin might be its own decision.
- A note needs a picture more often than not.
- The owner asks for colour after living with labels.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
