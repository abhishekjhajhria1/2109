# ADR-0126: Pictures you choose, and a folder you link

- **Status:** Accepted - 25 Oct 2026 (the photo picker and the linked folder;
  the document scanner waits on the owner, below)
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude. The owner's words:
  - 19 Oct 2026: *"can't our app access a part of gallery let's say
    screenshot folder"*.
  - 25 Oct 2026: *"Complete the pending half baked and planned but
    priorities features first"*, then *"Do whatever is and will be good"*.
- **Plan step:** M22 (`docs/plans/2026-10-19-the-plan.md`). The plan
  reserved schema 18; it takes 21, the next free, by the plan's
  renumbering rule.
- **Supersedes:** one sentence of ADR-0083 - *"A screenshot reaches 11x only
  because the reader shared it"* - for readers who link a folder. The
  watcher's removal and the refusal of `READ_MEDIA_IMAGES` stand.

## Context

Since ADR-0083 a screenshot arrives only by share. The owner asked for the
app to see the Screenshots folder. Android lets an app see one folder the
reader picks, through the Storage Access Framework's folder picker, with no
media permission - the reader's choice of folder and Android's own *Allow*
are the asking. Separately, Android's photo picker lets the reader choose
pictures with no permission at all.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **The folder picker, one folder, listed only while the app is open** (chosen) | No media permission; the reader picks the folder; nothing runs in the background | Listing by name and date is a look at the folder, so it needs its own consent op |
| `READ_MEDIA_IMAGES` and a watcher | Sees every screenshot | Refused by ADR-0083 and by Play for an app that is not a gallery |
| A background observer on the folder | New ones noticed at once | A process watching the reader's pictures; refused |
| Share only (no change) | Nothing new to trust | The owner asked for this |

## Decision

1. **The photo picker** (`ACTION_PICK_IMAGES`, up to ten): *From your
   photos* on the capture sheet. No permission; only what was chosen is
   handed over, into the review a share of many takes (ADR-0142).
2. **The linked folder.** Settings > Ways in, *Your screenshots folder*:
   the op `CatchingAllowed { source: Folder, granted: true }` is written,
   then Android's folder picker opens at Pictures/Screenshots; a cancelled
   picker writes `granted: false` the same moment. The grant is kept with
   `takePersistableUriPermission`, read only. **The op never names the
   folder.**
3. **Listed only while the app is open and in front** - when the Desk is
   built and when the app resumes - and only when `may_catch(Folder)` and
   Android's grant both say yes. Pictures modified since the last look, at
   most 30, none older than 14 days. No service, no WorkManager, no
   observer.
4. **Nothing is read until Keep.** The Desk says *3 new screenshots*;
   *Look* opens them one by one in the shot review, each read only when it
   shows; *Not now* moves the mark. The mark lives in preferences, not the
   log. The original file is never moved or deleted.
5. **Stopping** writes `granted: false` and hands the grant back to Android.
   A grant Android took back is said: *Can't see the folder any more*.
6. **`Catch::Screenshot` is not this.** That grant governed the removed
   watcher and is never read as a folder grant.
7. **The document scanner is not built.** It needs Google Play services'
   ML Kit scanner as a dependency, which the plan leaves to the owner (no
   scanner on de-Googled phones; the picker and the folder still work).

## Consequences

- **Schema 20 to 21**, a widening: `Catch::Folder`.
- `brain_catching` gains `folder` and `folder_answered`.
- Play: no media permission, so no Photos and Videos declaration; the
  review notes name the folder picker. The privacy policy says what is
  listed and when.
- **It forecloses** listing in the background, more than one folder, and
  reading a picture before the reader keeps it.

## Revisit when

- Samsung's DCIM/Screenshots is the common case: open the picker there.
- The owner accepts the scanner dependency.
- Readers link Download or the whole storage: Android refuses those, and
  the row should say so.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
