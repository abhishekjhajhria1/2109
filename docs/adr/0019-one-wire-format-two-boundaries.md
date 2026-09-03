# ADR-0019: One wire format, two boundaries

- **Status:** Accepted
- **Date:** 2026-08-29
- **Builds on:** [ADR-0002](0002-rust-core-three-surfaces.md) (three surfaces),
  [ADR-0007](0007-extension-seams.md) (where a new endpoint goes)

## Context

The browser extension is an input source. The product is a phone app and a
desktop app, and neither existed - `crates/ffi` was an open item with nothing
in it.

Writing that crate immediately hit something. `brain-wasm` did not only adapt
the core to JavaScript; it **owned the wire format** - every DTO, every name
map, every decision about what a reply looks like. Its own module docs said so
deliberately, and while there was one surface that was right.

With two surfaces it stops being right, because there are only bad options:

| | Cost |
|---|---|
| Duplicate the DTOs in `brain-ffi` | Two contracts that agree until the day they do not - and the day they diverge, the phone and the laptop disagree about what is due |
| Have `brain-ffi` depend on `brain-wasm` | wasm-bindgen inside an iOS binary |
| Let each surface shape its own replies | Exactly what ADR-0002 exists to prevent |

I-9 says every surface must give the same answer. That was a promise written in
a document and checked by nobody.

## Decision

### 1. A `brain-wire` crate owns the wire format

```text
                       ┌── brain-wasm ──> the extension
  Session ──> wire ────┤
                       └── brain-ffi  ──> iOS, Android, desktop
```

Every DTO, every name map and every op builder moved there. `brain-wasm` and
`brain-ffi` became adapters: one turns those functions into JavaScript methods,
the other into a C ABI, and **neither is allowed to decide anything**. A method
in either is one `wire::` call and nothing else.

It is not in `brain-core` for the reason `brain-wasm`'s docs gave originally,
which is still good: the core's types are internal and must stay free to
change, and these DTOs are a deliberate separate contract with the UI.

### 2. Parity is a test, not a promise

`the_c_and_wasm_boundaries_return_identical_bytes` drives the same log through
both boundaries and compares the actual strings for append, today, inbox, map,
review queue, companion, routine and archive.

It looks tautological - both call `brain_wire`, so of course they agree - and
that is the point. It fails the moment somebody shapes a reply inside one
adapter, which is how two surfaces drift in every codebase this has happened
to. It lives in `brain-ffi` because `brain-wasm` sets `unsafe_code = "forbid"`,
a rule worth more than the convenience of putting the test on the other side.

### 3. A plain C ABI, not UniFFI or flutter_rust_bridge

`extern "C"` with JSON strings. Callable from Dart FFI, Swift and JNI **without
a code generator in the build**. This repo already ships an extension with no
bundler for the same reason: a build step is one more thing to be broken at 2am,
and this boundary is small enough not to need one.

Three rules, and they hold everywhere with no exceptions:

1. **Every non-null `char *` returned must be freed** with `brain_string_free` -
   payloads and error messages alike. One rule with no special cases is a rule
   a Swift developer can follow on a Friday afternoon.
2. **Null means failure**, and `brain_last_error` says why. The error lives on
   the handle rather than in a thread-local, so two threads with two handles
   cannot overwrite each other's explanation.
3. **Every pointer argument may be null** and returns a failure rather than
   dereferencing. A crash in someone's app that traces back to our library
   costs more than the branch.

### 4. The header is hand-written, and a test keeps it honest

`include/brain.h` is written by a person, because a header someone reads is
worth more than one someone regenerates - it is where the three rules above are
stated, and where a Swift developer will actually meet them.

A hand-written header is a second source of truth, and those drift. So
`tests/header.rs` compares the exported symbols against the declarations and
fails if either side knows a function the other does not. Verified to bite: a
one-character typo in a declaration fails the test naming `brain_routine`.

## Panics, and an honest hole

A Rust panic unwinding across a C ABI is undefined behaviour, so every entry
point wraps its work in `catch_unwind`.

**That net does not hold in release builds.** The workspace sets
`panic = "abort"` (root `Cargo.toml`, where it exists to keep the WASM bundle
small), and an aborting panic cannot be caught by anything - so in a shipped app
a panic in the core takes the host process down with it.

`catch_unwind` still earns its place: it holds in debug and test builds, which
is where the containment test runs, and it means the day that profile changes
nothing has to be revisited. But the real answer is that **the core must not
panic**, and that is a property of the core rather than of this crate. Left
open in `DECISIONS.md` rather than papered over here.

## Consequences

**Easy:** a second surface is now an adapter, not a reimplementation. A third -
desktop, a CLI, a test harness - is a day's work rather than a rewrite. The
extension's own test suite passing unchanged against the rebuilt WASM bundle is
the evidence the move was behaviour-preserving.

**Verified portable, not verified working.** `cargo check --target
aarch64-apple-ios` and `--target aarch64-linux-android` both pass, which proves
there is no accidental host dependency in core, wire or ffi. It does not prove
anything runs on a phone: nothing has been linked, no NDK or Xcode toolchain is
installed here, and iOS cannot be built from Windows at all.

**Hard:** three crates to keep in step instead of one, and a `js_name` still
has to be written by hand on the wasm side so the JavaScript API keeps its
camelCase.

**Forecloses:** nothing. UniFFI can still be layered on later if the boundary
grows past what a person wants to maintain by hand.

## Revisit when

The boundary passes roughly forty functions, or a surface needs something other
than JSON across it - streaming a large export rather than returning it whole
is the first plausible case.
