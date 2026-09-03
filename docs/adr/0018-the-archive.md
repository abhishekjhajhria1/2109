# ADR-0018: The archive, and what a backup has to survive

- **Status:** Accepted
- **Date:** 2026-08-29
- **Builds on:** [ADR-0001](0001-append-only-op-log.md) (the op log),
  [ADR-0007](0007-extension-seams.md) (migration),
  [ADR-0014](0014-widening-the-schema.md) (two kinds of version bump)

## Context

An audit of the whole project on 29 Aug 2026 found the single highest-severity
gap, and it was not a bug in anything built - it was something absent. **There
was no way to get the data out.** No export, no import, no backup, no sync.
Every op a user had ever written lived in one IndexedDB in one Chrome profile.

That matters more here than in most apps. Projections are disposable folds
(I-2), the graph and syllabus ship with the build, and the fitted curve is
derived. The log is the only thing in the system that cannot be rebuilt, and it
*is* the product: the record of what someone knows, accumulated over months of
exam preparation. Losing it is not an inconvenience, it is the whole loss.

`unlimitedStorage` lifts the quota. It is not a backup, and it does not survive
a reinstall, a profile reset, or a dead laptop.

Looking for where an export would attach turned up a second thing, which turned
out to be worse - see the last section.

## Decision

### 1. Plain JSON, and a promise attached to it

One object: a small envelope, then every op in order.

```json
{ "app": "constellation", "format": 1, "schema": 5,
  "exported_at": 1756400000000, "ops": [ ... ] }
```

Not compressed, not encrypted, not a custom container. The promise is *your
record of what you know, readable without our app*, and **a format that needs
our code to open is a hostage, not a backup**. An archive zips to about a tenth
of its size with any tool the user already has, which is where the size argument
ends.

`archive::tests::an_archive_is_readable_without_our_code` asserts the promise
directly: it decodes the file with nothing but `serde_json` and reads a title
out of it. If that test ever needs a helper from this crate, the promise is
broken.

### 2. Two version numbers, moving independently

`format` versions the envelope; `schema` versions the ops inside it. Adding a
checksum or a device name to the envelope must not claim the ops changed, and a
new op variant must not invalidate every archive ever written.

- A **newer `format`** is refused outright. A build that does not know what a
  field means cannot know whether ignoring it is safe.
- An **older `schema`** is not refused. It goes through `migrate`, the same path
  a stored log takes on startup, so an archive written a year ago opens today
  and there is one migration story rather than two.

### 3. Import merges. It never replaces

Every op is offered to the log as a *pending* op, so the log mints a fresh
position and recognises any id it already holds. One code path, three
behaviours:

| Into | Result |
|---|---|
| An empty log | An exact restore |
| A log holding other work | A union - nothing is lost from either side |
| The same archive twice | Nothing the second time |

**Positions are deliberately not preserved.** They are local bookkeeping: the
server assigns its own on sync, and two devices' logs would collide on them
anyway. Op ids are the identity; sequence numbers are only an order. Imported
ops therefore arrive with their original timestamps and new positions, which is
exactly the case I-13 already covers.

The alternative - replace-on-import - was rejected in one line. A user restoring
a laptop backup onto a phone that has a week of its own work on it must not be
asked which week to destroy.

### 4. Refuse the whole file, or take all of it

A partial import is worse than a refused one: the user believes they have their
data back and discovers otherwise months later, with no way to tell what is
missing. Every failure - not ours, from the future, one undecodable op - refuses
before a single op is applied.

### 5. The file handling lives in the popup, not the worker

A service worker has no DOM, so no `URL.createObjectURL` and no anchor to click.
The alternative is the `downloads` permission, which is a third broad permission
asked for one button. The popup is an extension page with a real document: it
makes the blob and reads the file, the worker does the thinking. Same split as
everywhere else.

## What this found on the way

Looking for where an export would attach turned up a **live data-loss bug that
253 passing tests did not catch**, because no test had ever exercised the
sequence the real system runs on every single wake.

`Session::load_stored` replayed the stored log into the *projections only*. The
`MemoryLog` came back up empty. So after every service-worker restart - which
Chrome forces after roughly thirty idle seconds - the next `record` handed out
sequence 1 again, and IndexedDB, whose object store is keyed by `seq`, `put` the
new op **over the oldest one**. The log quietly ate itself from the front, one
op per wake.

The fix is `MemoryLog::reinstate`: rehydration rather than writing, restoring an
op at the position it already holds, refusing a position claimed by a different
op id, and returning whether the op was new so a projection is never folded
twice. `load_stored` and `absorb` both go through it.

Two things are worth keeping from this:

- **The bug was in the seam, not in either side.** The log was correct. The
  projections were correct. Nothing tested them *composed the way the worker
  composes them*, and that is where it lived for as long as it existed.
- **Sync would have inherited it.** `absorb` had the same shape and no callers
  yet. It was fixed in the same change, along with a second latent fault: it
  applied every op unconditionally, so an overlapping pull would have
  double-counted reviews.

## Consequences

**Easy:** a real backup story, and most of a restore-on-new-device story, for
about 200 lines. Merge semantics come free from the log's existing idempotency -
`append` already deduplicated by op id, so import needed no new merge rule.
Cross-device merge works today, before any server exists.

**Hard:** export is the one operation that is linear in the size of the log and
returns all of it, so it must be treated as a download rather than a query.
Nothing throttles or streams it yet.

Measured on desktop, release WASM (`extension/test/cost.cjs`; a mid-range
phone is 2-4x slower):

| Log | Archive | `export` | `import` | Cold replay, for scale |
|---|---|---|---|---|
| 1,050 ops | 121 KB | 3 ms | 9 ms | 8 ms |
| 8,200 ops | 976 KB | 23 ms | 69 ms | 40 ms |
| 36,600 ops | 4.4 MB | 108 ms | 272 ms | 457 ms |

Both stay in the same order as a cold replay, which is the ratio to watch: an
export costing much more than a replay of the same log means something is
copying it again.

That ratio earned its keep immediately. The first working version imported
36k ops in **1.93 seconds**, seven times worse than the replay it should have
matched. The cause was not the import - it was the WASM boundary shaping its
reply through `serde_json::Value`, building a whole intermediate tree per op
before serialising. Borrowing the ops directly took it to **272 ms**. The
unit tests passed at both speeds.

**Forecloses:** nothing. A future format 2 can compress, encrypt or shard; the
version field is there so it can.

## Revisit when

Sync exists (an archive is then one of two ways data moves and they should not
disagree), or a log gets large enough that a single-shot export is not viable -
which the cost harness will show before a user does.
