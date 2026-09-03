# ADR-0020: A file, not a database

- **Status:** Accepted
- **Date:** 2026-08-29
- **Builds on:** [ADR-0001](0001-append-only-op-log.md) (the op log),
  [ADR-0011](0011-the-server-and-what-we-keep.md) (the server),
  [ADR-0019](0019-one-wire-format-two-boundaries.md) (the C boundary)

## Context

Two things were blocked on the same missing piece.

**Cross-device sync needed a server that remembers.** `brain-server` kept every
log in a `MemoryLog`, so a restart lost everyone's history. A sync server that
forgets is not a sync server.

**The phone app needed storage.** `crates/ffi` could answer questions but held
everything in memory, so an app would have had to implement persistence itself
in Swift and again in Kotlin — the two places most likely to get sequence
handling wrong, and the exact bug that once ate the extension's log.

`crates/store` did not exist. `DECISIONS.md` had "Postgres is one `OpLog` impl"
written down as the assumed answer.

## Decision

### 1. One op per line, in a file. No database.

`FileLog` appends JSON Lines and nothing else. No SQLite, no Postgres, no
engine, no dependency beyond the core and serde.

Not minimalism for its own sake. **The data model is literally an append-only
log**: never updated, never deleted, read only in sequence order or in full. A
relational database would spend its entire feature set on things this never
does, and cost a C toolchain on every platform we ship to — which for Android
and iOS cross-compilation is a real tax, not a theoretical one.

It also keeps the promise the archive already makes (ADR-0018): the file is
readable without our code. `tail -n 5` shows the last five things that happened.

Postgres is still the right answer the day one process stops being enough. It
is another implementation of a four-method trait, and the conformance suite is
how it gets proved equivalent rather than assumed to be.

### 2. The newline is the commit

A crash mid-append leaves a partial line. On open, everything after the last
newline is treated as never having been written, and truncated. A torn write
costs the op that was in flight and nothing else.

Truncating rather than merely ignoring is what makes the repair durable: leaving
the partial bytes means the next append writes onto the end of them and produces
a line that is genuinely corrupt rather than merely incomplete — turning a
recoverable state into an unrecoverable one.

**A malformed line in the middle is refused, not skipped.** That is not a torn
write, it is corruption, and skipping it would lose one op invisibly.

`Recovered` is returned rather than logged, and reaches a phone as
`brain_recovered`, because a store that silently discards bytes is a store
nobody should trust.

### 3. It wraps `MemoryLog` rather than reimplementing it

Reads never touch the disk, and the whole conformance suite comes along for
free — `a_file_log_is_indistinguishable_from_the_reference_log` runs the same
four checks the reference log passes.

Holding the whole log in memory sounds expensive and changes nothing: every
surface already replays the entire log into memory on startup. If the log ever
outgrows memory, the fix is the chunked decoding that cold replay needs anyway.

### 4. Two verbs, and they are genuinely different

| | Does |
|---|---|
| `append(PendingOp)` | **Mints** a position for something that just happened. What a server does. |
| `store(&[Op])` | **Mirrors** something already sequenced. What a client does with what its `Session` committed, or what a sync pulled down. |

Letting the file mint positions for a client too would give one op two different
positions — the shape of the bug that ate the extension's log. `store` also pays
for durability once per batch, which is the difference between a 300ms restore
and a coffee break.

### 5. `brain_open(path)` — the app writes no storage at all

The phone calls one function. The file and its parent directories are created if
missing, every op in it is replayed, and from then on each op is written through
and flushed **before the call that made it returns**.

So an app killed the instant after a review still has the review, and neither
Swift nor Kotlin ever touches a sequence number. `brain_new` stays for tests and
tools, and says so.

One `fsync` per user action is the right trade for the one thing in this system
that cannot be rebuilt.

## Consequences

**Easy:** the server survives restarts, and cross-device sync — the thing that
was actually asked for — is now blocked on nothing but authentication. A phone
app's hardest correctness problem is solved before the app exists. The same
implementation serves both, so a storage bug found on one is fixed for the other.

**Hard, and stated plainly:** **one writer.** No file locking. Two processes
appending to one file will interleave and corrupt it. The server holds one
handle per user behind a mutex and a phone app is one process, so this is fine
today and is a wall the day horizontal scaling matters.

A user id also names a file now, so `user_of` was tightened to accept only
letters, digits, dash, underscore and dot. That makes `log_root.join(user)` safe
by construction rather than by a traversal check somebody has to remember — and
rules out the characters Windows will not put in a filename, which would
otherwise be a user who simply cannot sync and no obvious reason why.

**Not measured yet.** The `fsync`-per-append cost has not been put through
`cost.cjs`, because that harness drives the WASM build and this path is native.
If a bulk import turns out slow on a phone, `store` already batches; the
per-append case is the one to watch.

## What this does not do

**It does not serve syllabus content.** Keeping roadmaps on the server was asked
for in the same breath and is a different thing: the concept DAG is *content*,
not user data, so it must not go in anybody's op log. `Session::with_graph`
already says so — content arrives with the build, and replacing it is how a
syllabus update reaches an existing user.

Serving it is a route, a version number and a device-side cache. It is designed
and unbuilt, and the blocker is not the pipe: **nobody has authored a syllabus
yet**. Building a delivery mechanism for content that does not exist would be
building the easy half.

## Revisit when

One server process is not enough (then: Postgres, proved by the conformance
suite), or a log outgrows memory on the smallest device we support (then:
chunked replay, which cold start needs anyway).
