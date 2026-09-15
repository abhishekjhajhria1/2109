# ADR-0067: Projections fold in the order things happened, not the order they arrived

- **Status:** Accepted
- **Date:** 2026-09-16
- **Deciders:** the user, choosing the phone as the hub that carries the
  extension's captures - which is the first design in which two devices'
  independent logs are routinely merged
- **Builds on:** [ADR-0001](0001-append-only-op-log.md) (the op log),
  [ADR-0012](0012-peer-to-peer-and-file-sharing.md) (devices on one network),
  [ADR-0018](0018-the-archive.md) (op ids are the identity),
  [ADR-0066](0066-a-video-carries-its-length-and-a-capture-can-ask-for-you-later.md)
  (reminders, which inherit this)

## Context

ADR-0001 made every projection a fold of the log, "rebuilt by replaying the
log" - which meant replaying it in sequence order. For as long as the only ops
in a log were the ones its own device recorded, sequence order *was* the order
things happened, because a device records with a clock that moves forward.

ADR-0018 quietly ended that. An archive import, and later `merge` for sync,
commit another device's ops **at fresh local positions**: an op's id is its
identity and its sequence number is local bookkeeping. That was the right call
and it is kept. But each merged op was also folded the moment it arrived, so a
projection saw another device's history in the order it was *delivered*.

It was proven before this was written, with a test run and then deleted:

> The extension grants watching at 1pm, offline. The phone revokes it at 3pm.
> Each merges the other's ops. **The phone now says watching is allowed; the
> extension says it is not.**

Two failures in one. A stale op overturned a newer decision - on a consent
flag, the one the product has promised "is only ever what the last op said" -
and two devices holding exactly the same ops gave different answers.

It is not confined to consent. Every fold that means "the latest one" folds by
position: tone, routine, goals, triage, reminders, edges, block text, the
sharing grain, exam scope. And it is worst where it is hardest to see:

- **Reviews.** `Knowledge` measures elapsed time against the review folded
  *before*, and sets `last_review` to the arriving op's `at`. An older review
  arriving late moves a card's last review **backwards in time**, and two
  devices compute different schedules for the same card.
- **Sittings.** `Calibration` clamps a negative gap between reviews to "same
  sitting", with a comment naming this exact case.

I-13 promised only that projections *tolerate* out-of-order ops. Its test
asserts that stability stays finite and the rep count is right, and its own
comment calls surviving the input "luck worth keeping deliberately". Tolerating
is not converging, and nothing asserted convergence.

**Latent until now.** Nothing in production merges two devices' independently
written logs. Phase 2 - the extension handing its captures to the phone - is
exactly that, in both directions, every time they meet.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **Per-fold guards** - each "latest wins" field remembers the `at` that set it and ignores anything older | Incremental; no rebuild ever | About twenty folds to change, and every future one has to remember. Does nothing for folds that accumulate an ordered history - the review chain, sitting gaps, pace samples, trace eviction |
| **One fold order for everything: `(at, rank, id)`**, refolding when an op arrives before what is already folded | One rule. Every projection converges, including ones not written yet, with no fold touched | A full refold when something arrives out of order; clock skew between devices decides which op is "later" |
| **Hybrid logical clocks** stamped on every op | Immune to clock skew | Changes how every op's time is minted, still needs a fold order on top, and solves a problem not yet observed |
| **Keep arrival order; let a server decide** | Nothing to change here | The phone-as-hub design has no server between the extension and the phone. They would disagree indefinitely |

## Decision

### 1. Projections fold in `(at, rank, id)` order

`Op::fold_key` is `(at, rank, id)`: when it happened; then, for ops sharing a
millisecond, whether the op brings something into being (`CardCreated`,
`CaptureSaved`, `NoteCreated`) or acts on something; then the id, so any tie
left folds in the same order on every device. Op ids are minted at the edge and
never collide, so the order is total.

The rank is not decoration. A surface records both halves of one gesture at one
instant - `review_ops` writes a curated card's creation and its first review
together, as `x~new` and `x` - and ids alone sort `x` first. `Knowledge` drops a
review of a card it has not seen, so under `(at, id)` the reader's first answer
to every curated card vanished on the first refold. The wire review-loop tests
caught it before anything shipped.

**Log positions do not change.** `seq` is still arrival order, still local
bookkeeping, still what storage keys on. I-1, I-3 and I-26 are untouched.
`log_order_is_arrival_order_not_wall_clock_order` stays exactly as true as it
was; what changes is that no projection reads that order any more.

### 2. In order is incremental; out of order is a refold

A device recording its own actions produces ops that sort after everything
already folded, so they fold one at a time exactly as before. That is every
keystroke.

Only an op that sorts *before* the newest one folded means the projections were
built in the wrong order. Then every projection is rebuilt from the whole log,
in fold order.

### 3. Batches enter the log first and fold once

Merge, import, sync and a cold load all put their ops into the log and then fold
once. Refolding per op would make a merge quadratic in its size.

### 4. A refold keeps the fitted curve

`Knowledge` holds the parameters `refit` and `refit_all` chose. They are not
derived from any op - fitting is an explicit call - so a refold that started
from `Default` would **silently reset every reader's personal forgetting curve
to the population default on their first merge**, and nothing would fail. A
refold carries the parameters across.

`refit` and `refit_all` rebuild `Knowledge` in fold order too. Left in position
order, the first refit after a merge would reintroduce this bug by itself.

### 5. I-13 is replaced by a stronger promise

**I-50: two sessions holding the same ops reach identical projections, whatever
order those ops arrived in.** I-13's test stays; it is no longer the promise.

## What does not change

**A log whose timestamps never decrease in sequence order folds exactly as it
did before this ADR** - identical projections, identical schedules. That is
every single-device log whose clock never jumped backwards, which is every log
that exists today. It is pinned by a test rather than asserted here.

## Consequences

**What this makes easy.** Merging in both directions is safe, and the phone as
hub can take the extension's history whenever they meet. Any projection written
from now on converges without its author having to know this ADR exists.

**What it costs.**

- *A refold is a cold load.* Measured before this change, natively, best of
  three: **577ms for 100,000 ops**, 468ms of it the fold. A mid-range phone is
  roughly two to four times slower. That is acceptable for a merge the reader
  just caused and unacceptable on a keystroke, which is why §2 exists.
- *Clock skew decides ties across devices.* A device whose clock runs ahead wins
  every conflict it is part of. Between one person's own paired devices, both
  kept to the second by the network, the window is seconds - and FSRS already
  treats anything under a day as the same day.
- *A device whose clock runs behind one it merged from refolds on every op it
  records*, until its own clock passes the newest op it took: each of those
  sorts before what is already folded. Between devices on network time that is
  a few seconds. A laptop set minutes wrong makes every action in those minutes
  a cold load.
- *A log with a backwards clock jump is re-ordered on its first load after this
  ships.* For scheduling that is closer to what happened - a card's last review
  can no longer move backwards - but two reviews on either side of the jump can
  swap places.

**What it forecloses.** A projection that depends on arrival order. Deliberately:
arrival order is a fact about the network, not about the reader.

## Revisit when

- A device with a skewed clock is seen winning a conflict it should have lost.
  That is the evidence hybrid logical clocks were waiting for.
- A refold measured on a real phone is felt during a merge, or recording is
  felt to slow down just after one. The next step is refolding only the
  projections the late ops touch.
- A surface needs arrival order for a legitimate reason. It reads the log, which
  still has it - not a projection.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
