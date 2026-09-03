# wire

What every surface says, in one place.

The extension, the phone and the desktop ask the core the same questions and
must get back the same answers, byte for byte — that is I-9. The only way to
keep that true as surfaces multiply is **one implementation of the answer**
rather than three careful ones. See ADR-0019.

```text
                       ┌── brain-wasm ──> the extension
  Session ──> wire ────┤
                       └── brain-ffi  ──> iOS, Android, desktop
```

## Owns

- The shape of every reply — the DTOs, and the names given to enum variants.
- The construction of every op a surface can write.

## Does NOT own

- **Any decision.** Ask `Session` for the answer; shape it here.
- **Transport.** No JavaScript, no C ABI, no HTTP. Those are the adapters' job.
- **Storage or the clock.** Same as the core.

## Why not in the core

The core's types are internal and must stay free to change. These DTOs are a
deliberate, separate contract with the UI, so a rename inside `Knowledge` cannot
silently break a screen, and a field a screen needs does not force itself into a
projection.

## Why not in `brain-wasm`

It was, while there was one surface, and that was the right call at the time.
With two, leaving it there meant either wasm-bindgen inside an iOS binary or a
second copy of every DTO — and a second copy is two contracts that agree until
the day they do not. ADR-0019 has the full reasoning.

## Adding an endpoint

Ask `Session` for the answer and shape it into a DTO here. Every function is one
`session.*` call plus a struct; if a new one needs more than that, the missing
composition belongs in `Session`, not here. See ADR-0007.

Then add the one-line adapter in **both** `brain-wasm` and `brain-ffi` — and in
`brain-ffi`, the declaration in `include/brain.h` too, or `tests/header.rs`
fails.

## Traps

- **An adapter must never shape a reply.** If you find yourself writing
  `format!` or building a struct in `brain-wasm` or `brain-ffi`, it belongs
  here. `the_c_and_wasm_boundaries_return_identical_bytes` in `brain-ffi` is
  what catches it, and it is the reason that test exists.
- **`SAME_PRINCIPLES_SHOWN` is transport, not policy.** The core sorts the
  most-recognisable siblings first and does not limit them; the slice happens
  here, and the untruncated count travels alongside so a surface can say how
  many it is not showing rather than pretending the list ended.
- **The name maps are the contract.** `temperature_name`, `notice_name`,
  `tone_name` and friends turn core enums into the strings surfaces switch on.
  Renaming a variant here breaks every surface silently — the JSON still parses,
  the branch just never matches.

## Tests

This crate has no tests of its own, deliberately. It is exercised through both
adapters — 27 tests in `brain-wasm`, 8 in `brain-ffi`, plus the extension's
`smoke.cjs` and `worker.cjs` against the real WASM build. A test here would
duplicate those and could pass while both surfaces were broken.

## Related

ADR-0002 (three surfaces), ADR-0007 (where an endpoint goes),
ADR-0019 (one wire format, two boundaries).
Upstream: `crates/core`. Downstream: `crates/wasm`, `crates/ffi`.
