# ADR-0002: Rust core compiled to three surfaces

- **Status:** Accepted
- **Date:** 2026-08-28

## Context

The product ships a browser extension (which *must* be TypeScript - MV3 allows
nothing else), a Flutter app on five platforms, and a server. All three need
identical logic for op handling, indexing, FSRS scheduling, and graph traversal.
Three implementations would silently diverge, and divergence in a scheduling
algorithm is invisible until a user's review queue is quietly wrong.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Logic in each surface | Fastest per-surface | Guaranteed divergence; three sets of bugs |
| Server-authoritative, thin clients | One implementation | No offline; every action needs a round trip; kills the extension's speed |
| **Rust core to WASM / FFI / native** | One implementation, runs everywhere, offline-capable | Build complexity across targets; slower iteration; Rust learning curve |

## Decision

All logic lives in a Rust core library, compiled three ways: **WASM** for the
extension, **FFI** (`flutter_rust_bridge` v2) for Flutter, **native** for the
axum server. Surfaces render and collect input; they decide nothing.

## Consequences

**Easy:** correctness parity across surfaces by construction. Offline-first
everywhere. Server and clients share types, so no serialization mismatch.

**Hard:** cross-compilation and CI across five platforms plus WASM. The
edit-compile-test loop is slower than a `.ts` save. A Rust bug blocks all three
surfaces at once.

**Forecloses:** cheap contribution from developers who only know TypeScript.

## Revisit when

FFI or WASM build maintenance consistently costs more than the divergence it
prevents. Measure before deciding.
