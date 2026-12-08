# ffi

The C ABI. What iOS, Android and desktop call.

Plain `extern "C"` with JSON strings — no UniFFI, no flutter_rust_bridge, no
code generator in the build. See ADR-0019.

## Owns

Turning `brain-wire`'s functions into a C ABI, and nothing else.

## Does NOT own

- **Any decision.** Those are in `brain-core`.
- **The wire format.** That is `brain-wire`, so the phone and the extension
  return byte-identical answers. A DTO defined here would be a second contract.
- **Storage policy.** `brain_open` gives an app a durable log via
  `brain-store` — no SQLite, no persistence code in Swift or Kotlin. What it
  does not own is *where*: the app picks the path.

## The three rules

1. **Every non-null `char *` returned must be freed** with `brain_string_free`.
   Payloads and error messages alike, no exceptions.
2. **Null means failure.** `brain_last_error` says why, and that string must be
   freed too.
3. **Every pointer argument may be null** and returns a failure, never a crash.

**Any thread may call, one call at a time** (ADR-0199). The app reads its
refresh on a second isolate while writing on the first, so every entry point
that takes a handle enters `src/gate.rs` before it makes a reference from the
pointer. `brain_last_error` answers for the calling thread.

`include/brain.h` states these where a caller will actually meet them.

## Layout

| Path | Purpose |
|---|---|
| `src/lib.rs` | The boundary. Every function is one `brain_wire::` call plus pointer handling. |
| — | `brain_open` also carries a `brain_store::FileLog` and writes through on every append. |
| `include/brain.h` | Hand-written header. Where a Swift or Kotlin developer meets the rules. |
| `src/gate.rs` | The gate: one call into a handle at a time from any thread, in turn, reentrant (ADR-0199). |
| `tests/header.rs` | Fails if the header and the crate disagree about which functions exist. |
| `tests/gate.rs` | Fails if an entry point that takes a handle does not enter the gate (I-91). |

## Traps

- **A new entry point that takes a handle enters the gate first** -
  `let _inside = gate::enter();` before `handle.as_mut()`, or go through
  `answering`, which does. Without it the function compiles and passes every
  single-threaded test, and is undefined behaviour on the phone, where two
  isolates share the handle. `tests/gate.rs` catches it.
- **The gate is held for one call, not a sequence.** A caller that frees a
  handle must know no other thread is part-way through a run of calls on it;
  the app's `CoreHost._retire` waits for the refresh in flight.

- **`catch_unwind` does not save you in release.** The workspace sets
  `panic = "abort"`, so an aborting panic cannot be caught and a panic in the
  core takes the host app down. The wrapping is still correct — it holds in
  debug and test builds, and it means nothing needs revisiting if that profile
  changes — but the real protection is that the core must not panic. See
  ADR-0019.
- **The lib is named `brain`, not `brain_ffi`.** So the artefacts are
  `libbrain.a` and `libbrain.so`, which is what an Xcode or Gradle build
  expects. From Rust the crate is `brain`; `brain-ffi` is only the package name.
- **`brain_refit` returning the JSON `null` is a success.** It means there is
  not enough history yet, or the fitted curve was no better than the default.
  A null *pointer* is the failure; the four bytes `null` are an answer.
- **`brain_load` takes the schema the ops were WRITTEN at**, not the current
  one. Passing `brain_schema_version()` for an old store skips the migration
  and the ops fail to decode. Store the version alongside the ops.
- **Persist what `brain_append` returns, not what you passed in.** The reply
  carries the sequence number; the argument does not.
- **`brain_may_watch` returns false for a null handle.** Deliberate: rule 4 of
  `AGENTS.md` says no signal is read without a recorded grant, and a broken
  handle has certainly not granted anything.
- **A NULL (or -1) can also mean the handle is poisoned.** Any call that fails
  after the session took ops - a write to disk that failed, a `brain_load`
  refused part way - stops the handle, on a `brain_open` handle and a
  `brain_new` one alike, because memory now holds ops the caller was told were
  not kept. Check `brain_poisoned` after a failure and open a new handle if it
  says true. `answering` and `brain_load` apply the rule (`Brain::failed`), so
  a new entry point gets it without asking.
- **`brain_link_take` writes what it took before it returns the cursors**, as
  `brain_link_answer` does for the listener. Save both cursors only from a
  reply that came back; a NULL means keep the old cursors. If the write to
  disk failed, the handle is also poisoned (`brain_poisoned` says so), so
  reopen it: the new handle replays what is on disk, and the old cursors ask
  for the rest again.
  Hand it the call's `ticket` re-encoded as JSON, and call again while `more`
  is true. `brain_link_pick` is C only: a browser never shows a code. ADR-0190.

## Tests

```bash
cargo test -p brain-ffi        # 23 unit + 2 header tests

# Prove it is portable (needs no NDK or Xcode - it does not link)
cargo check -p brain-ffi --target aarch64-apple-ios
cargo check -p brain-ffi --target aarch64-linux-android
```

The unit tests cover the whole hostile surface: a null handle into every entry
point, a null string into every one that takes one, a failure followed by
`brain_last_error`, a success clearing a stale error, panic containment, a
write to a full disk poisoning the handle, a call that fails after the session
took ops poisoning it too (a stored handle, a memory-only one, and a load
refused part way), and a full export/import round trip through the C
boundary.

`the_c_and_wasm_boundaries_return_identical_bytes` is the important one. It
drives the same log through this crate and through `brain-wasm` and compares
the actual strings — I-9 as a test rather than a promise.

**Android is linked and running; iOS has never been built.** `libbrain.so` is
built for all three Android ABIs, packaged into the app, and driven on a device
- the ops it writes land in `files/ops.jsonl`. The two iOS targets only
type-check, which proves the crate has no host dependency and nothing more:
there is no `.a`, no framework and no Xcode project, and there cannot be from
Windows. See
[docs/runbooks/build-for-mobile.md](../../docs/runbooks/build-for-mobile.md),
which is also the only place the target-to-ABI mapping is written down.

## Related

ADR-0002 (three surfaces), ADR-0019 (one wire format, two boundaries),
ADR-0018 (the archive). Upstream: `crates/wire`, `crates/core`.
