---
name: rust-core
description: How to write Rust in the Constellation core — the purity rules that clippy enforces, the Projection/Query split that keeps the clock out of replay, ops and ids, BTreeMap over HashMap, the wire/FFI/WASM boundary layering, error handling, and the test idioms that catch this codebase's real bugs. Use for any work in crates/ — adding or changing a projection, a query, scheduling, the graph, sync, the server, the wire DTOs, or the FFI and WASM boundaries, and whenever a cargo build or clippy failure needs diagnosing. Read it BEFORE writing core Rust, because the determinism rules are invisible until mastery scores drift weeks later.
---

# Rust, in this core

The core is a **pure function of the op log**. Everything hard about this
codebase follows from defending that.

## The purity rules, and what enforces them

`clippy.toml` denies four types outright, and the reasons are invariants:

| Denied | Use instead | Because |
|---|---|---|
| `SystemTime`, `Instant` | take `Now` as a parameter | A projection that reads a clock replays differently each time (I-4) |
| `HashMap`, `HashSet` | `BTreeMap`, `BTreeSet` | Iteration order varies per process, so a rebuild differs from the original (I-2) |

These are not style preferences. A `HashMap` in a projection produces a
**different answer on each rebuild**, and the symptom is mastery scores drifting
weeks later with nothing in the diff to blame. Randomness is out for the same
reason — ids are minted at the edge and arrive inside ops (ADR-0005).

## Projection or Query — the split that keeps time out

```rust
impl Projection for Thing {
    fn apply(&mut self, op: &Op) { ... }   // no time, no I/O, no RNG
}

impl Thing {
    pub fn answer(&self, now: Now) -> Answer { ... }   // time arrives here
}
```

**`Projection::apply` receives no `Now` and there is no way to get one.** That is
structural, not a convention: anything needing "now" is a *query*, and takes it
as an argument. Ops carry their own `at`, so a fold can compare timestamps to
each other — it just cannot compare them to the present.

A projection is disposable by definition. Deleting one and rebuilding it from the
log must produce a byte-identical result (I-2), and that is the intended repair
procedure for a corrupt index rather than a disaster.

**Adding a projection is two lines** in `projection/mod.rs`: one field on
`Projections`, one call in `apply`. Everything else — `Session`, the WASM
boundary, the server, every test — picks it up for free. The hand-written list of
calls is deliberate and is in `known-traps.md`; a loop over boxed trait objects
would cost a virtual call per op per projection and buy nothing.

## Ops

Four rules govern every variant, and they are in `op.rs`'s own header:

1. **Self-contained.** Applying an op must never require a lookup outside the
   log. This is why `PartnerPinned` carries the name rather than fetching it.
2. **Past tense, domain language.** `HighlightAdded`, never `AddHighlight` and
   never `ClickedHighlightButton`.
3. **No ids minted here.** They arrive from the edge.
4. **No wall clock.** Every op carries its own `at`.

There is no edit and no delete. `HighlightRemoved` supersedes `HighlightAdded`
and the original stays forever — that is what makes undo, history and "what did
you know last month" fall out for free instead of being features.

**`OpKind::category` has no wildcard arm on purpose.** A new variant will not
compile until it has been categorised, which forces whoever adds it to decide
where it belongs instead of it slipping past every projection silently.

Adding a variant needs an ADR, a `SCHEMA_VERSION` bump and a `Change::Widens`
step — use the `new-op` skill, which has the full order.

## Typed ids

Every id is a distinct newtype (`ids.rs`), so passing a `CardId` where a
`ConceptId` belongs is a compile error rather than a mystery at runtime. In a
codebase where nearly every function takes an id, this carries real weight.

When you add an entity, add its id type. The macro makes it three lines, and
`PartnerId` versus `UserId` — the same shape, deliberately different types — is
the worked example of why sameness is not a reason to share a type.

## Layering

```
Session  ──>  brain-wire  ──┬──> brain-ffi   (C ABI)   ──> iOS, Android, desktop
                            └──> brain-wasm  (bindgen) ──> the extension
```

- **`crates/core`** owns logic and its types are internal, free to change.
- **`crates/wire`** owns the DTOs and every op builder. It is a deliberate,
  separate contract with the UI, so a rename inside `Knowledge` cannot break a
  screen. One implementation of every answer — that is invariant I-9.
- **`brain-ffi` and `brain-wasm` are adapters that decide nothing.** If you are
  writing an `if` in either, the missing composition belongs in `Session`.

**Adding an endpoint:** ask `Session` for the answer, shape it into a DTO in
`wire`. If it needs more than one `session.*` call plus a struct, the composition
is missing from `Session`.

**Both boundaries must agree.** `the_c_and_wasm_boundaries_return_identical_bytes`
compares actual bytes; add your endpoint to it. A C export also needs
`include/brain.h`. It **used** to also need `app/ios/brain/keep.c`, because iOS
drops any export nothing references - that pod and the test that enforced it
were deleted with the app on 2 Sep 2026, so nothing enforces it today. Read the
note at the top of `crates/ffi/tests/header.rs` before building for iOS.

## Numbers and models

Scheduling lives in `fsrs.rs` (FSRS-6, 21 weights), pinned against the reference
implementation's published vectors (I-11). Do not adjust a weight, a clamp or a
formula without reading `known-traps.md` first — several things there look like
bugs and are load-bearing:

- FSRS treats anything under 24 hours as "same day", not just zero elapsed.
- `initial_difficulty` is deliberately not clamped, and its caller depends on it.
- `interval()` at 90% retention is the same for every curve shape — that is the
  definition of stability, not a broken fit.
- The reference vectors do not all use the default weights.

See the `learner-model` skill before changing anything that affects a schedule.

## Errors

- **Libraries return `Result` with a typed error**; nothing in `crates/core`
  panics on data. A malformed op is `Err`, never `unwrap`.
- `expect` is acceptable **in tests** and where a failure is a programming error
  that cannot depend on input.
- Error messages are read by humans mid-incident. `MigrationError`'s `Display`
  is the standard to match: it names what was found, what was expected, and
  where.
- **Refuse loudly rather than degrade silently.** A schema mismatch refuses the
  whole exchange (I-12) because dropping an op it cannot parse is unacceptable in
  an append-only system.

## Tests

Test names here are sentences, and that is doing work — `cargo test` output is a
readable spec of the product. `a_grant_can_be_taken_back` beats `test_sharing_2`.

Three idioms that catch this codebase's actual bugs:

**Assert absences.** The half a threshold gets wrong dangerously is the silent
half. `nothing_is_offered_before_there_is_enough_to_offer` and
`the_reply_carries_no_liveness_and_nothing_that_could_be_compared` both assert
that something is *not* there.

**Rebuild twice and compare.** One test per projection, proving I-2. It is three
lines and it is the only thing that catches a `HashMap` that slipped past clippy
in a nested type.

**Replay puts ops back in the log *and* the projections.** The worst bug this
repo has had was a replay that rebuilt projections while leaving the log empty,
so the next op reused sequence 1 and overwrote the oldest. **253 tests passed
with it in.** `MemoryLog::reinstate` restores positions; `append` mints them;
nothing else writes. If you touch loading, test that a reloaded session continues
rather than restarts (I-26).

## Docs

Doc comments here explain **why**, because what is recoverable from the code and
why is not. Comment a field with what it means, not what its type is. When you
choose between real alternatives, write an ADR — `docs/adr/`, immutable, and the
single most valuable thing you can leave behind.

## Before you call core work done

- [ ] `cargo test --workspace` — report the number, not "all passed".
- [ ] `cargo clippy --workspace --all-targets -- -D warnings`
- [ ] `cargo fmt --check`
- [ ] No clock, no RNG, no `HashMap` inside a projection.
- [ ] A new projection has a rebuild-twice test.
- [ ] A new wire endpoint is in the C/WASM parity test.
- [ ] An invariant you touched still names a passing test in `docs/invariants.md`.
- [ ] A real decision got an ADR.

Then run `/ship-check`, which also checks the docs are not claiming more than was
actually run.
