# ADR-0050: A note is stored as what was typed, and the editor is the thing that found out it was not

- **Status:** Accepted
- **Date:** 2026-09-06
- **Builds on:** [ADR-0048](0048-the-second-brain-had-no-door.md),
  [ADR-0005](0005-ids-are-minted-at-the-edge.md)
- **Invariant touched:** I-7 (a block's id survives edits to its neighbours)

## Context

ADR-0048 opened the boundary onto `Notes` and closed with the honest line that
**no surface used any of it**. This is the surface, and building it found a
defect that nothing else could have.

`markdown::parse` splits a document into blocks and, for each one, **removes the
marker that identified it**: `# Bayes` becomes a `Heading(1)` whose text is
`Bayes`, `- prior` becomes a `Bullet` whose text is `prior`. That is right for
the module's own job — the kind is carried alongside, and everything that counts
words or extracts links wants the words.

`BlockUpserted` carries **no kind**. It has four fields: note, block, parent,
order, and text.

So `note_save_ops` was storing the stripped text into an op that could not say
what had been stripped. The consequence:

> Write a note with headings, bullets and a quote. Close it. Open it again.
> Every `#`, every `- `, every `> ` is gone. All the words are there, all the
> blocks are there, nothing failed, and the document is ruined.

Nothing in the core could notice. `words()` was right, `links()` was right,
`tags()` were right, `backlinks` were right. **Every test passed** — because
every existing test wrote a paragraph, and for a paragraph the stripped text and
the source line are the same string.

## Decision

### 1. A block holds its source line

`markdown::Line` gains `source`: the line exactly as typed, marker and indent
and fences included. `blocks::reconcile` stores that, and matches on it.

`text` stays as it was, because the two are genuinely different things and
collapsing them would break the other half: `text` is what the words *are*, and
it is what `plain`, the link scanner and the tag scanner want.

This is not a schema change. `BlockUpserted.text` is documented as *"the
markdown source"*, and until now it was not one.

### 2. Putting the note back together is the core's job

`Page::source()` joins the blocks in reading order, and `markdown::document`
decides what goes between two of them: a blank line between paragraphs,
headings and code; a single newline between consecutive list items, because a
blank line between two bullets is a different list.

That could have lived on the surface. It must not: deciding that two bullets sit
on consecutive lines is a fact about markdown, and a surface holding a second
opinion about markdown is a surface that will disagree with the parser inside a
week.

### 3. The join is a fixpoint, and that is a requirement rather than a nicety

Parse the rendered document and render it again and you get the same string. So
loading a note and saving it untouched writes **zero ops**.

Without that, every reload of every note would produce an edit — and it would
look exactly like an edit the reader made, in a log whose whole purpose is to be
the record of what they did. `reloading_a_note_and_saving_it_untouched_writes_
nothing` is the test, and it is the one to keep.

### 4. The editor makes one call

The surface hands over the text somebody typed and appends what comes back. It
never diffs, never decides what a block is, and never builds a block op. A
surface diffing for itself breaks I-7 on the first inserted paragraph, silently,
and takes every highlight and card below it to the wrong block.

Block ids are minted at the edge (ADR-0005) into a pool sized at *non-blank
lines + 8*, which can only over-count: every block is at least one non-blank
line, a soft-wrapped paragraph is one block, a ten-line fenced sample is one
block. Running short is an error naming the shortfall rather than a truncated
note.

### 5. Saving is on a five-second pause, the button, and the way out

Not per keystroke. Every save is real history in an append-only log that is
replayed at launch, and cold replay already degrades past 25k ops. Five seconds
of *silence* is the unit, and because an unchanged save writes nothing, saving
three times over is free.

The save on the way out is deferred by one frame. A sheet is dismissed by a tap
on the scrim or a flick of the handle, both mid-frame, and writing an op there
calls `setState` on the host while the tree above it is still building.

## Consequences

- **A sheet now lifts above the keyboard.** Nothing in this app took text inside
  a sheet before, so `Sheet` was correct and untested at the same time.
- **The app installs an `Overlay`.** Text selection handles and the copy menu
  live in one; there is no `Navigator` here, so nothing provided one, and an
  `EditableText` that asks for handles without one asserts the moment it takes
  focus. `Writing` degrades to a field with no handles when there is no overlay,
  so a screen mounted bare by a test or the camera does not crash.
- The roadmap search box and the note editor share one `Writing` widget in the
  kit. Its predecessor carried a note saying *"a shared component with one
  caller is a guess about the second one; when a second appears, this moves"* —
  and the guess it avoided was right about exactly one thing, which is that the
  two callers disagree only about how many rows they need.
- `wanted` names — links to notes nobody has written — are the app's only
  writing prompt, and the one that is also a concept opens the concept sheet.
  That is a lookup rather than a decision: the lexicon either has a concept by
  that name or it does not.

## What is still owed

- **Highlights have a boundary and no gesture.** `brain_highlight_added_op` is
  exported and nothing calls it. Marking a passage inside a capture is the next
  piece.
- **A note cannot be deleted.** There is no `NoteRemoved` op — only
  `BlockRemoved` — so emptying a note leaves a titled, blank page. That is a
  schema question, not a surface one.
- Wiki-link autocompletion while typing. The core can already answer *which
  notes exist*; the surface would need to watch the caret.
