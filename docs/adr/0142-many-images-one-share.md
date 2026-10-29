# ADR-0142: Many images in one share, each reviewed on its own

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words, 25 Oct 2026:
  *"Complete the pending half baked and planned but priorities features
  first"*, then *"Do whatever is and will be good"*.
- **Plan step:** the rest of M17 (`docs/plans/2026-10-19-the-plan.md`),
  which ADR-0121 left unbuilt: several images in one share, and Direct Share
  ranking on every share.
- **Numbering:** 0119-0137 are held by the plan's steps.

## Context

A reader who photographs three pages of a book, or screenshots a thread in
four parts, shares them together. Until now Nogging took one image per share
(`ACTION_SEND`), so a share of several did not offer Nogging at all. The
rule that matters is ADR-0083's: a shared image is read to show the review,
written only on *Keep*, and the image is never kept.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **One review per image, in order, read only when it shows** (chosen) | The same review and the same rule as one image; nothing is read that the reader skips past | A share of ten is ten taps |
| One sheet listing every image, with *Keep all* | Fewest taps | Every image read before the reader looks at any; *Keep all* keeps words nobody saw |
| Join the images into one note | One note for one book page run | Pages that are not one text get glued; the core reads each image alone |
| No cap | Nothing left out | Forty sheets in a row; a cap said out loud is kinder |

## Decision

1. **`SEND_MULTIPLE` for `image/*`** on `MainActivity`. The first
   **ten** (`MOST_SHARED`) are taken; how many more there were is passed on
   and said once - *"4 more were in the share. Ten at a time - share them
   again."* - never dropped silently.
2. **Each image has its own review**, with *Image 2 of 4* above it. *Keep*
   writes that image's note and moves on; *Not this one* moves on; an image
   with nothing to read offers *Next image*. Each is **read only when its
   review shows**, so an image never reached is never read.
3. **No note opens on top of the queue.** After the last, *Kept as notes.*
   is said when anything was kept; a single shared image still opens its
   note, as before.
4. **Direct Share ranking on every share.** A share through the *Keep*
   target reports the shortcut used; any other share pushes it again
   (`pushDynamicShortcut`), which the system also counts.

## Consequences

- No schema change: each kept image is the note one image already made.
- The channel's `pending` and `shared` now carry `{uris, left}`; Dart reads
  a bare uri too.
- **It forecloses** *Keep all*, and reading an image before its own review.

## Revisit when

- Readers share runs of book pages and want one note: join them on *Keep*,
  in a new ADR.
- Readers hit the cap often.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
