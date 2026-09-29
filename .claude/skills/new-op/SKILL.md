---
name: new-op
description: Add a new op kind, or a new field on an existing one, to the Constellation log. Covers the schema bump, the widening-versus-rewriting decision, the migration step, the ADR, and every one of the places a surface has to learn about it. Use whenever something new needs recording in the op log, whenever you find yourself wanting to store a fact that must survive a restart, and before adding any field to OpKind - this is the highest-friction change in the codebase and doing it out of order corrupts logs that already exist.
---

# Adding an op

The op log is append-only and every stored op is forever. A schema change is
therefore a promise, not an edit, and this is the highest-friction change in the
codebase - which is why the order below matters.

**Read ADR-0001 and ADR-0014 in `docs/adr/` before starting.** Not optional: the
distinction between widening and rewriting is the whole design, and getting it
wrong corrupts logs that already exist.

## First: which kind of change is it

| | `Change::Widens` | `Change::Rewrites` |
|---|---|---|
| What | A new variant, or a new optional field | An existing field changes meaning or shape |
| Old ops | Still valid, untouched | Must be transformed |
| `apply` | `nothing` | A real function, with tests |

**A new op kind is almost always a widening.** If you find yourself writing a
rewrite, stop and check whether a new variant would do instead - old ops keeping
their meaning is worth a slightly redundant enum.

## The order

1. **Write the ADR first.** `docs/adr/`, next number in sequence, from
   `0000-template.md`, and a row in `docs/adr/README.md`. What
   changes, why, and what was rejected. ADRs are immutable once written; a
   schema change without one is a change nobody can explain in a year.

2. **`crates/core/src/op.rs`** - add the `OpKind` variant. Doc-comment every
   field with what it means, not what its type is.

3. **`crates/core/src/lib.rs`** - bump `SCHEMA_VERSION`.

4. **`crates/core/src/migrate.rs`** - add a `Step` to `STEPS`. The `reason`
   string is read by humans during an upgrade that is going wrong; name the ADR
   in it, as every existing step does.

5. **Whatever folds it.** A projection somewhere has to care, or the op is
   inert. Projections are pure disposable folds (I-2) - no clocks, no I/O, `Now`
   arrives as a parameter (I-4).

6. **`crates/wire/src/lib.rs`** - a builder function if a surface constructs
   this op. Take primitives, not JSON: the builder exists so that no surface
   hand-writes a tagged enum. Look at `card_reviewed_op` for why - `grade` is
   the model's 1-4 scale and an off-by-one there corrupts every future interval
   without failing anything.

7. **The surfaces**, only if they need to write or read it:
   `crates/wasm` + `extension/src/` for the browser, `crates/ffi` +
   `app/lib/core/` for the phone. The app was deleted on 2 Sep 2026 and rebuilt
   on 2-3 Sep; this skill said "there is no app" until 29 Sep 2026.

8. **The phone's schema guard - every time, whichever surface the op is for.**
   `expectedSchema` in `app/lib/core/brain.dart` must equal `SCHEMA_VERSION`,
   and the two `libbrain.so` must be rebuilt (`--profile mobile`) and stamped
   (`node tools/core-freshness.cjs --record --profile mobile`) in the same
   change: the bump moves the number the guard compares, so a browser-only op
   still stops the phone opening until both sides agree. Two build systems that
   know nothing about each other mean this check is the only thing standing
   between a forgotten core rebuild and a subtly wrong schedule.

9. **A new C export?** Then also `crates/ffi/src/lib.rs` and
   `crates/ffi/include/brain.h`. **The `keep.c` step is currently missing and
   that is dangerous:** iOS links the core as a static archive and drops any
   export nothing references. The test that caught this was removed with the
   app - see the note at the top of `crates/ffi/tests/header.rs`. Until an iOS
   pod exists again, nothing enforces this, and an export added now will be
   stripped on the first iOS build.

10. **The matching WASM method**, and add the endpoint to
    `the_c_and_wasm_boundaries_return_identical_bytes` in `crates/ffi`. I-9 says
    every surface gives the same answer to the same question; a C export with no
    WASM twin is a boundary that has quietly stopped being compared.

11. **`docs/invariants.md` and `docs/glossary.md`.** A new op usually introduces a
    word (`Partner`, `Grain`, `Liveness`) that will otherwise get used loosely by
    the next three people. If the op enforces a rule, the rule is an invariant and
    it needs the test that proves it.

## Before you write the variant, ask whether it should be an op at all

Three things disqualify it, and each has a precedent:

- **It is a fact about somebody else.** ADR-0033 rejected `PartnerSeen` for this:
  append-only means forever, and the archive export would carry a permanent
  record of another person's habits with no way for them to withdraw it.
- **The client must not be able to assert it.** Entitlement is server-side and
  never an op (ADR-0022) - the log is client-writable, so a `TierChanged` op
  would have been a free upgrade for anybody who read the schema.
- **It is refetchable and only ever cached.** A response is not state.

Consent, though, *is* always an op - it must default off, be withdrawable, and be
auditable a year later (`WatchingAllowed`, `SharingAllowed`, AGENTS.md rule 4).

## Then

Run `/ship-check`. `cargo test --workspace` includes migration conformance -
every stored version has to walk forward to the current one, in order.

## The trap that has already happened here

A projection replayed correctly while the log itself was left empty, so the next
op reused sequence 1 and overwrote the oldest one. **253 tests passed with that
bug in.** Replay puts ops back in the log *and* the projections - see
`MemoryLog::reinstate` and why it is not `append`.
