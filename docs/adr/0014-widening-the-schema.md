# ADR-0014: Widening the schema without rewriting it

- **Status:** Accepted
- **Date:** 2026-08-29
- **Builds on:** [ADR-0005](0005-op-schema.md) (the op schema),
  [ADR-0013](0013-how-things-work.md) (the feature that forced it)

## Context

ADR-0013's workings surface needs to record that a concept was read about on a
page. `ConceptTouched` already exists and already carries a `TouchSource`, but
that enum had three variants — `Capture`, `Highlight`, `Block` — and a workings
page is none of them. There is no honest value to put there.

So the surface needed a fourth variant, and that ran straight into a rule and an
invariant that turn out to disagree with each other:

- **ADR-0005 and `SCHEMA_VERSION`'s own doc comment:** the version is bumped
  whenever the set of shapes an op can hold changes.
- **I-16:** the migration chain must be contiguous and reach `SCHEMA_VERSION`.
- **I-17:** every migration step is idempotent **and load-bearing** — there is a
  fixture proving the old shape does not decode without it.

Adding a variant satisfies the first and cannot satisfy the third. Every stored
op is still valid; there is nothing for a step to rewrite. Bump the version and
I-16 demands a step that I-17 forbids.

The thing that makes this worth an ADR rather than a shrug: **the two failure
modes point in opposite directions.**

|  | A field changed | A variant was added |
|---|---|---|
| Old ops in a new build | do not decode | decode fine |
| New ops in an old build | (also broken) | **do not decode** |
| Needs a migration | yes | no |
| Needs the version guard | yes | **yes** |

The second column is the dangerous one precisely because it looks harmless.
From inside the new build everything works — every test passes, the extension
runs, the log loads. The break only appears on a *different* machine running a
*older* build, at which point the op is already written and the sync guard is
the only thing that could have refused it.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Don't bump; a variant is additive | No mechanism needed | The version guard silently stops covering the one case it was built for. Two builds both claim v2 and one cannot read the other's ops |
| Bump, add a no-op step | Chain stays contiguous | Violates I-17 as written, and a step that does nothing teaches the next person that steps may do nothing |
| Relax I-17 to "load-bearing where applicable" | One-line doc change | "Where applicable" is decided by whoever is writing the step, which is exactly when nobody is objective |
| **Bump, and give the step a declared kind** | The chain stays honest, the guard keeps working, and each kind gets the scrutiny it actually needs | One more concept in `migrate.rs` |

## Decision

`Step` carries a `Change`, and the two kinds are tested differently.

```rust
pub enum Change {
    /// Old ops do not decode until `apply` rewrites them.
    Rewrites,
    /// The variant set grew. Nothing on disk moves.
    Widens,
}
```

- A **rewriting** step must be load-bearing, proven by a fixture of the old
  shape failing to decode (I-17, unchanged for this kind).
- A **widening** step must touch nothing, proven generically for every such step
  by `a_widening_step_never_touches_an_op`. Its `apply` is the shared `nothing`
  function, named rather than inlined so that reading `STEPS` tells you the data
  stays put.

`SCHEMA_VERSION` bumps for both, because in both cases some pair of builds
cannot read each other's ops, and that is the only question the number answers.

### Why widening still earns a bump

It buys nothing for the data and everything for I-12. A stale client asked to
sync a log containing `{"source":"workings"}` has exactly two possible
behaviours: refuse the whole exchange loudly, or drop the op it cannot parse.
The second is unacceptable in an append-only system — the log is the one thing
that cannot be rebuilt — and the version number is what makes the first happen.

## Consequences

**Easy.** Adding a variant is now a two-line change with an obvious home and a
test that already covers it. The next one — `ReminderSet`, or the `Feature`
variant a workings rung would need — costs a step and a sentence.

**Honest.** `plan()` output, which the extension logs before migrating, now
names widening bumps too, so a support conversation can see that a version moved
without the data moving.

**Hard.** Version numbers climb faster than the data changes, so "what schema is
this log" stops being a proxy for "what shape is this log". That was always a
false proxy; it is now visibly false.

**Forecloses.** Silently additive schema changes. There is no longer a version
of this that skips the bump, because the widening step is where you put the
reason and `a_plan_explains_itself` requires one.

## Revisit when

- The chain grows long enough that walking it per load is measurable — the
  widening steps are free to collapse, since by definition they do nothing.
- Anyone proposes a tolerant decoder (an `#[serde(other)]` catch-all on op
  enums). That would be a real alternative to this whole mechanism, and a much
  bigger decision: it trades a loud refusal for a silent partial read, in the
  one file that has to be exact.
