# ADR-0061: A duplicate is refused before it is written

- **Status:** Accepted — built 12 Sep 2026
- **Date:** 2026-09-12
- **Deciders:** the comment in `extension/src/background.js` that had been
  describing this defect, and pointing at the missing query, since the library
  projection was written
- **Builds on:** [ADR-0005](0005-op-schema.md) — the log is append-only, and
  that is what decides where this check has to go

## Context

`Library` has indexed captures by content hash from the day it was written, and
`duplicates_of` has answered "what else carries this capture's content" for just
as long. **No boundary exposed either.** So the extension carried a comment
saying that a re-save of the same article makes a second capture and there was
nothing it could do about that.

The cost is quiet and permanent: the same article saved from a newsletter, then
from a search result, is two rows in the inbox with one title, two reading-time
estimates in the queue's total, and two separate triage decisions to make. The
second capture is indistinguishable from a deliberate re-save, so nothing can
clean it up afterwards either.

`duplicates_of` could not have fixed it. **It takes a capture that already
exists**, which is one capture too late for the only caller that matters.

## Decision

**The question is asked from a hash alone, before the op is built.**

- `Library::with_content_hash(&str) -> Vec<&Item>` — the index was already
  there; nothing but an accessor was missing.
- `brain_wire::duplicates_of_hash` answers the same `ItemDto` rows `inbox` does,
  so a caller can say *which* thing it already holds rather than only that it
  holds one.
- Exported on **both** boundaries — `Brain::duplicates_of_hash` and
  `brain_duplicates_of_hash`, in `brain.h` (I-45), in the null-handle sweep, and
  in the C/WASM parity test (I-9), which asserts the answer contains a capture
  before comparing the two, because two empty lists agree about everything.
- The extension asks before writing, and on a match writes **nothing** and says
  so.

**Refused rather than merged**, because the log is append-only (ADR-0005). There
is no operation that removes a capture, so a duplicate written is a duplicate
kept; the only place the decision can be made is before the op exists.

**The duplicate toast offers no undo.** `undoing` archives the capture it is
handed, and on this path that is the capture the reader saved deliberately on
some other day — an undo there would throw away the original.

## Consequences

- Saving the same page twice is now a sentence, not a second row.
- The phone gains a call it does not use. It is on the C boundary because I-9 is
  about the two boundaries agreeing, not about who happens to call today, and
  because a phone that captures pages is on the list.
- `libbrain.so` was rebuilt for all three ABIs — not for this call, which the
  app never makes, but because ADR-0060 changed `brain_today`, which it does.

## What was considered and rejected

**Merging the two captures after the fact.** There is no op that removes one,
and inventing one to paper over a save the reader did not intend would be the
first destructive op in the log.

**Matching on URL.** The whole point of the content hash is that the same
article arrives under three URLs. A URL match would miss every real case and
catch only the one nobody has.

**Letting the second save through and de-duplicating in the inbox view.** The
count would still be wrong everywhere the count is used, and the reader would
still have two triage decisions to make.

## What is not proved

**The extension's own use of this is untested**, like everything else in
`extension/src`: there is no runtime harness, and `wiring.cjs` is a static
check. What is pinned is the contract underneath it — `the_missing_screens.rs`
asserts the field names `id`, `title` and `url` that the toast reads, because a
rename there is a toast that says "undefined" and a test that never noticed.

## Revisit condition

When a reader wants a second copy on purpose — a page that genuinely changed
under the same hash cannot happen, but a *quote* saved twice from the same
article can, and today that is refused with the same sentence.
