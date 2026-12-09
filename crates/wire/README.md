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

## Modules

- `lib.rs` - everything that predates the split below.
- `ai.rs` - the reader's own key: requests built without the key, answers
  checked (ADR-0070), and drafted cards (ADR-0090).
- `link.rs` - two of one reader's devices on one network (ADR-0069,
  ADR-0190): a phone and a browser, or since link v2 two phones. Pages
  carry their schema number and the number decides what is taken; an answer
  opens only for the call it answers; a switch that lets a device read or act
  never crosses (`OpKind::stays_on_device`).
- `tasks.rs` - what the reader means to do and the day the core plans
  (ADR-0103, ADR-0104). `task_set_op` takes a person to get back to since
  ADR-0194 - who, which app, when they wrote and how it came; a person or
  nothing, and never the message's words - and the day carries Today's
  `get_back_to` group, worded by `brain_core::get_back`.
- `sources.rs` - what a reader adds: a concept of their own, a save filed
  against what it names, and what speaks of each concept (ADR-0090).

## Traps

- **An adapter must never shape a reply.** If you find yourself writing
  `format!` or building a struct in `brain-wasm` or `brain-ffi`, it belongs
  here. `the_c_and_wasm_boundaries_return_identical_bytes` in `brain-ffi` is
  what catches it, and it is the reason that test exists.
- **`SAME_PRINCIPLES_SHOWN` is transport, not policy.** The core sorts the
  most-recognisable siblings first and does not limit them; the slice happens
  here, and the untruncated count travels alongside so a surface can say how
  many it is not showing rather than pretending the list ended.
- **`link::take` merges into the session before the boundary writes.** If
  the write then fails, the session holds ops the disk does not, and a second
  `take` of the same page finds them already held, takes nothing and moves
  the cursor past them. So a boundary that cannot write must throw the
  session away: `brain-ffi` poisons the handle (ADR-0084, ADR-0190 §4) - and
  does so for any call that fails after the session took ops, not only a
  failed write - and the extension lets the brain go and marks it dead, so
  nothing holding it writes again. Writing again from the same store is no
  fix: `FileLog::store` counts an op as held before it writes it, so a second
  store writes nothing.
- **The name maps are the contract.** `temperature_name`, `notice_name`,
  `tone_name` and friends turn core enums into the strings surfaces switch on.
  Renaming a variant here breaks every surface silently — the JSON still parses,
  the branch just never matches.

## Tests

Mostly end to end, in `tests/`: each file drives a whole feature through the
builders and queries a surface calls (`what_the_reader_adds.rs` for ADR-0090,
`your_own_key.rs` for ADR-0070, and so on). Modules with rules of their own
carry unit tests beside them (`sources.rs`). Both adapters are then compared
byte for byte by `the_c_and_wasm_boundaries_return_identical_bytes` in
`brain-ffi`, and the extension's `smoke.cjs` and `worker.cjs` run the real WASM
build.

`examples/` print literal answers for the Dart fixtures: `a_note`,
`what_the_reader_adds`. A fixture in `app/test/` is pasted from one of these,
never typed.

## Related

ADR-0002 (three surfaces), ADR-0007 (where an endpoint goes),
ADR-0019 (one wire format, two boundaries).
Upstream: `crates/core`. Downstream: `crates/wasm`, `crates/ffi`.
