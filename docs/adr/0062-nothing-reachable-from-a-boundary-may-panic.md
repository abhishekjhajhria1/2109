# ADR-0062: Nothing reachable from a boundary may panic on data

- **Status:** Accepted — built 12 Sep 2026
- **Date:** 2026-09-12
- **Deciders:** Part 14's standing entry, "a panic in the core kills the host
  app in release… the real fix is an audit of every `expect`/`unwrap` reachable
  from the boundary"
- **Builds on:** [ADR-0002](0002-rust-core-three-surfaces.md)

## Context

The release profile sets `panic = "abort"` to keep the WASM bundle small. The
FFI wraps every entry point in `catch_unwind`, and its own header comment is
honest that this **holds in debug and test and nowhere else**: with `abort`
there is no unwinding to catch. So a panic anywhere reachable from a boundary
takes the host application down, on a device, with no crash reporter to say why.

Part 14 asked for an audit. The audit was run on 12 Sep 2026 and **came back
almost empty** — which is the interesting result. Outside test modules the whole
core had nine panicking calls:

- **Six in `log::conformance`**, a public module of assertions other crates run
  against their own `OpLog`. It is test code that happens not to live behind
  `cfg(test)`, because the crate under test is a different one.
- **Three genuine invariants**, each provable from the line above it: a
  `last_mut` on a vector the previous statement pushed to, a `get_key_value`
  guarded by `contains_key`, and `build()` on a graph with no edges, whose only
  failure is a cycle.

Byte-slicing was checked separately and is boundary-safe throughout: every
offset comes from `str::find` or from counting ASCII markers, and `Page::opening`
truncates with `chars().take(n)` rather than by byte index — which matters for a
product whose readers write in Devanagari.

**A clean audit is worth almost nothing on its own.** It is true on the day it
is run and silently untrue a fortnight later.

## Decision

The audit is kept by a lint rather than by a memory.

```rust
#![cfg_attr(not(test), deny(
    clippy::unwrap_used, clippy::expect_used,
    clippy::panic, clippy::todo, clippy::unimplemented))]
```

in `brain-core`, `brain-wire`, `brain-ffi`, `brain-wasm` and `brain-store` — the
five crates on the path from a boundary to the disk. Not `brain-server`, which
is a process of its own: a panic there kills a request handler, not somebody's
phone.

**Outside `cfg(test)` only**, because panicking is how a test reports. Every
surviving call carries its own `#[allow]` and a sentence saying why it cannot
fire — so the justification is written down beside the code rather than argued
again each time somebody reads it.

Clippy already runs with `-D warnings` in CI (ADR-0058), so this is enforced on
every push from the day it lands.

## Consequences

- A new `unwrap` on the boundary path is a build failure, not a code review.
  Verified by putting one in and watching it fail.
- The three real invariants are now documented at the point of use, which they
  were not.
- Nothing changed at runtime. This commit cannot fix a crash; it can only stop
  the next one being written.

## What was considered and rejected

**`panic = "unwind"` so `catch_unwind` works in release.** It would make the FFI
boundary genuinely safe rather than safe-in-debug, and it costs binary size on
every platform to buy a net over a path that the lint now keeps empty. Worth
revisiting the day a crash report says otherwise — which needs crash reporting,
which does not exist yet.

**`clippy::indexing_slicing` as well.** Fifty-four sites, nearly all provably
safe, and the noise would push somebody to allow the lint file-wide, which is
worse than not having it. The slicing was audited by hand instead and the result
is written above.

## Revisit condition

When crash reporting exists and reports a panic anyway — at which point the
question is `panic = "unwind"`, and the size cost becomes a measurement rather
than an argument.
