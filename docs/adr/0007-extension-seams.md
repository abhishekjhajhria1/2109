# ADR-0007: Four seams that make this extensible

- **Status:** Accepted
- **Date:** 2026-08-28

## Context

The core worked, and adding to it was already unpleasant in four specific ways.
None were bugs; all were the kind of friction that compounds until a codebase
gets rewritten instead of extended.

1. **Adding a projection touched every call site.** Each surface hand-wired
   `knowledge.apply(op); library.apply(op); readiness.apply(op);`. A fourth
   projection meant finding all of them, and missing one meant a view silently
   falling behind.
2. **New op variants landed silently.** Every projection ended in `_ => {}`. A
   new `LinkCreated` would compile everywhere and be handled nowhere, and the
   symptom - a feature that quietly does nothing - surfaces weeks later.
3. **A schema bump meant data loss.** The extension refused to load ops written
   at a different version. Acceptable before launch, catastrophic after, and the
   op log is the one thing in the system that cannot be rebuilt.
4. **Features composed ad hoc.** Prerequisite diagnosis needs knowledge plus the
   graph; the roadmap needs both plus the syllabus. Each caller wired its own
   version, and "each caller wired its own version" in a scheduling system means
   two devices disagreeing about what is due.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Leave it; add abstraction when it hurts | No speculative design | Each of the four gets more expensive the more code depends on the current shape, and #3 becomes unfixable once users have data |
| A plugin architecture - dynamic projection registration, trait objects, an event bus | Maximally open | Virtual dispatch per op per projection, no compile-time exhaustiveness, and a set of projections that is fully known at compile time gains nothing from being dynamic |
| **Four targeted seams** | Each fixes a named, present problem; all are compile-time | Four new concepts to learn |

## Decision

### 1. `Projections` — a registry

One struct owning every projection, implementing `Projection` itself so it folds
an op into all of them. **Adding a projection is one field and one line**, and
every surface picks it up for free because they all go through it.

Deliberately not a `Vec<Box<dyn Projection>>`: the set is known at compile time,
so dynamic dispatch would cost a virtual call per op per projection and buy
nothing.

### 2. `OpKind::category()` — exhaustive, no wildcard

A `Category` enum plus a match with no `_` arm. **A new `OpKind` variant will not
compile until it has been categorised**, which turns "silently unhandled" into a
compiler error pointing at the exact place to think.

Projections keep their wildcards - they genuinely do not care about most ops -
but the category match guarantees nobody adds a variant without being stopped
once. It also earns its keep at runtime: activity grouping, undo batching, and
metering all read it.

### 3. `migrate` — a version chain

Steps in a `STEPS` table, one per version bump, applied in order to untyped JSON
before a single typed decode at the end. Adding a version is one row; callers
never change.

Untyped rather than keeping every historical `OpKind` compiled in forever - that
approach grows the type system without bound and makes old shapes keep deriving
traits they no longer need.

`Session::load_stored` is the only way to load persisted data, and it migrates
first, so **no caller can accidentally skip a migration**.

### 4. `Session` — where features meet

Owns the log, the projections, the graph and the syllabus, and exposes composed
answers: `agenda`, `diagnose`, `forgetting`, `progress`, `roadmap`. A surface
asks one question and renders the answer.

`diagnose` is the proof this seam is real: it needs readiness (which cards keep
failing), the graph (what sits underneath them) and knowledge (whether that
foundation is warm). No single part can answer it, and before `Session` there was
nowhere for it to live.

## Consequences

**Easy:** the WASM crate lost its hand-wiring and *gained* two endpoints
(`diagnose`, `forgetting`) that were pure delegation once `Session` existed.
Flutter and the server will get the same for free. Old logs load. New op variants
cannot slip in unnoticed.

**Hard:** four more concepts for a newcomer, and `Session` is a type that will
attract everything if nobody pushes back. The rule is in its module docs: a
method there composes existing parts and returns a plain struct. Logic that
belongs to one projection stays in that projection.

**Forecloses:** third-party projections registered at runtime. Nobody has asked
for that, and if a plugin system is ever wanted, `Projections` is the one place
it would go.

## Revisit when

`Session` exceeds roughly a dozen composed answers - that would mean the domain
has more than one aggregate and wants splitting - or a projection genuinely needs
to be optional at runtime.
