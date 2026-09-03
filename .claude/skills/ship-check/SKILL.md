---
name: ship-check
description: Run the full verification sweep for Constellation - Rust tests, clippy, fmt and the extension harnesses - and check that the docs are not claiming more than was actually run. Use before saying a change is done or complete, before a release, after any non-trivial edit to crates/ or extension/, and whenever asked whether the project is green, whether tests pass, or whether something is ready to ship.
---

# Ship check

Nothing here is optional and nothing here is slow enough to skip. The whole
sweep is under three minutes.

## The sweep

Run from the repo root. **Report the real numbers, not "all passed".**

```bash
cargo test --workspace                     # every crate
cargo clippy --workspace --all-targets -- -D warnings
cargo fmt --check                          # max_width 96, Unix newlines

node extension/test/wiring.cjs             # the popup against a fake chrome
node extension/test/smoke.cjs              # the wasm boundary
node extension/test/worker.cjs             # background.js against fake IndexedDB

```

**That is the whole sweep now.** The Flutter app was deleted on 2 Sep 2026, so
`flutter analyze`, `flutter test`, the content-sync check and the host-library
copy are all gone with it. **When a surface is rebuilt, this list gets longer
in the same change** - a verification step that exists only in somebody's head
is one that stops running the week they are busy.

The rule that made the old Dart step worth writing down, kept here because it
will apply again: **a stale host library passes every test while answering
yesterday's questions.** `cargo` does not update a copied `.dll`/`.so`/`.dylib`,
a schema check catches a schema move but never a logic change, and an FFI test
that **skips** because the library was never built is not a pass.

## Then check the docs are still true

This project's documentation makes falsifiable claims, and stale ones are worse
than none - somebody trusts them. After any change that alters what has been
verified, check these and fix what drifted:

- **`docs/architecture.md`** - the status banner names test counts and what has
  and has not been run on real hardware.
- **`DECISIONS.md`** - the open-questions list at the bottom. If your change
  closed one, close it. If it opened one, add it.
- **`docs/known-traps.md`** - if you lost more than ten minutes to something
  non-obvious, it goes here. That is what the file is for.
- **The runbook you used**, if a command in it turned out to be wrong.
- **`docs/invariants.md`** - if you added an invariant, it must name a test that
  actually runs. An invariant with no test is a wish.

**Report the counts you actually measured.** Two files claim numbers and both
have been wrong before, because a passing sweep feels like permission to skip
updating them. A stale count is worse than none: somebody trusts it.

## What "green" means, and what it does not

Green means: every test passed, clippy is silent at `-D warnings`, fmt is clean,
and the docs claim exactly what was run.

It does **not** mean the extension works in Chrome. That has never been done,
and there is no app at all any more. Say so rather than letting a green sweep
imply them.

## If something fails

Read the failure before changing anything. This codebase has had three separate
bugs where **the test harness was wrong and the code was right**, and each one
made a broken thing look correct for a while. A test that fails in a way that
does not make sense is a reason to distrust the test, not to weaken the
assertion.
