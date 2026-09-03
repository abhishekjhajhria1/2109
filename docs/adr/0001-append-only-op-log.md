# ADR-0001: Append-only op log as single source of truth

- **Status:** Accepted
- **Date:** 2026-08-28

## Context

The product needs, eventually: cross-device sync, undo, auto-logging of study
activity, "what have you learned over time" visualisations, spaced-repetition
history, and analytics. Each of those is normally built as a separate mechanism.
Building six mechanisms is how a small team drowns.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Mutable rows, sync by last-write-wins | Simplest to start | No history, no undo, no analytics; sync conflicts are lossy |
| CRDT (Yjs / Automerge / Loro) | Real-time collaborative editing, automatic conflict resolution | Weeks of work, large runtime, we have no multiplayer requirement |
| **Append-only op log + derived projections** | One mechanism yields sync, undo, history, analytics, time-travel | Requires discipline; projections must be rebuildable; storage grows |

## Decision

Every user action becomes an immutable **Op** appended to a per-user log with a
monotonic sequence number. All other state - graph, mastery, queue, search
indexes, roadmap - is a **Projection** rebuilt by replaying the log.

Sync is "give me every Op after sequence N". No CRDTs in v1.

## Consequences

**Easy:** sync, undo, auto-logging, learning history, offline-first, and adding a
new derived view later without a migration (just replay the log into a new
projection).

**Hard:** every contributor must resist mutating state directly. Storage grows
monotonically; we will need compaction eventually. A projection bug can look like
data loss even though nothing was lost.

**Forecloses:** real-time collaborative editing without adding CRDTs on top
later. That is an accepted cost - we have no multiplayer requirement.

## Revisit when

We need real-time multi-user editing of the same Note, or the log for a heavy
user exceeds ~100MB and replay becomes slow enough to notice.
