# store

The op log, on disk. One op per line, JSON, appended.

No SQLite, no Postgres, no engine, no dependency beyond the core and serde —
because the data model is literally an append-only log and a database would
spend its entire feature set on things this never does. See ADR-0020.

Used by the server (one file per user) and by phones through
`brain_open` (one file per app). Same implementation, so a storage bug found on
one is fixed for the other.

## Owns

Writing ops to a file and reading them back, crash-safely.

## Does NOT own

- **Any decision.** It is an `OpLog` implementation and nothing else.
- **Sequence numbers, for a client.** `append` mints them, which only a server
  should do. A client uses `store`, which mirrors positions already assigned.
- **Locking.** One writer. See the traps.

## Two verbs

| | Does | Who |
|---|---|---|
| `append(PendingOp)` | **Mints** a position for something that just happened | The server |
| `store(&[Op])` | **Mirrors** ops already sequenced, skipping any it holds | A client, and sync |

Letting a client's file mint positions too would give one op two different
positions — the shape of the bug that once ate the extension's log.

## Traps

- **One writer, no locking.** Two processes appending to the same file will
  interleave and corrupt it. The server holds one handle per user behind a
  mutex; a phone app is one process. Anything else needs a design first, not a
  quick `flock`.
- **A malformed line in the middle is refused, not skipped.** Skipping would
  lose one op invisibly, which is the failure this whole architecture exists to
  prevent. Only a torn *tail* is repaired.
- **The repair truncates.** Leaving the partial bytes in place means the next
  append writes onto the end of them, turning an incomplete line into a corrupt
  one — recoverable into unrecoverable.
- **`Recovered` is returned, not logged.** Ignoring it means silently dropping
  someone's last review. Surface it.
- **It holds the whole log in memory.** Deliberate: every surface already
  replays everything on startup, so this changes no ceiling. Reads never touch
  the disk.
- **`store` returning 0 is normal.** A retried sync sends an overlapping range;
  everything already held is skipped and nothing is written.

## Tests

```bash
cargo test -p brain-store   # 11 tests
```

The first one matters most: `a_file_log_is_indistinguishable_from_the_reference_log`
runs `brain_core::log::conformance` against it. A projection rebuilt from disk
must equal the same projection rebuilt from memory, and that suite is how it is
proved rather than assumed.

The rest cover the failure modes: reopening, idempotency across a restart, a
torn final line, damage in the middle, two writers fighting, a missing file, and
that the file stays readable with `cat`.

## Related

ADR-0001 (the op log), ADR-0020 (a file, not a database),
ADR-0018 (the archive, which makes the same legibility promise).
Upstream: `crates/core`. Downstream: `crates/server`, `crates/ffi`.
