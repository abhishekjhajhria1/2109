# ADR-0123: Taps outside the app wait in an inbox until the core can record them

- **Status:** Accepted - 25 Oct 2026
- **Date:** 2026-10-25
- **Deciders:** the owner, with Claude (plan step M19).

## Context

*Done* on a notification and a tick on a widget happen while the Flutter
engine - and so the core - may not be running. Kotlin never calls the core.

## Options considered

| Option | Pro | Con |
|---|---|---|
| **An inbox file of the reader's taps, drained by Dart on the next open** (chosen) | The core still writes every op (rule 3); nothing is read but the tap | The op enters the log at the next open, not at the tap |
| Open the app on a route that records | Simple | *Done* becomes a full app launch |
| JNI or a headless engine into `libbrain` | Immediate | Large; deferred to M29, where headless answers need it anyway |

## Decision

`Inbox.kt` appends one JSON line per tap (`{kind, task, at_ms, later_ms}`)
to `inbox.jsonl` in `noBackupFilesDir`, synchronised, one write per line; a
torn last line is skipped. On every open and resume, `core/inbox.dart` reads
the lines, records each through the core with **the tap's own time**
(`task_done` -> `TaskDone`; `task_later` -> `TaskSet` with the new time and
the task's source carried), and only then clears them. A tap for a task the
core no longer has open is let go.

## Consequences

- The notification answers at once; the log learns at the next open.
- Never backed up: a tap belongs to this phone until it reaches the log.
- **It forecloses** anything in the inbox but the reader's own taps.

## Revisit when

- M29's native path lands: the inbox may record directly.

---
*ADRs are immutable. To change this decision, write a new ADR that supersedes it
and update the Status line above. Never edit the body of an accepted ADR.*
