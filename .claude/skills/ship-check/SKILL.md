---
name: ship-check
description: Run the full verification sweep for Constellation - Rust tests, clippy, fmt, the Flutter analyzer and tests, the compiled-core freshness check and the extension harnesses including the real browser - and check that the docs are not claiming more than was actually run. Use before saying a change is done or complete, before a release, after any non-trivial edit to crates/, app/ or extension/, and whenever asked whether the project is green, whether tests pass, or whether something is ready to ship.
---

# Ship check

Nothing here is optional and nothing here is slow enough to skip. The whole
sweep is a few minutes.

## The sweep

Run from the repo root. **Report the real numbers, not "all passed".**

```bash
# The core
cargo test --workspace                     # every crate
cargo clippy --workspace --all-targets -- -D warnings
cargo fmt --check                          # max_width 96, Unix newlines

# The project's memory: no dangling links, no stale ADR or plan-step nodes
# (docs/memory/README.md). Run `sync` first if you added an ADR or a step.
node tools/memory.cjs check

# Is the core each surface CARRIES the core in crates/? See below - this is
# the check that nothing else in this list can make.
node tools/core-freshness.cjs

# ADR-0084: nothing in the iOS sources may crash on outside input. Nothing
# here can compile Swift on Windows, so this grep is the only look it gets.
! grep -nE 'try!|as! ' app/ios/Runner/*.swift app/ios/Glance/*.swift app/ios/Keep/*.swift

# I-42, and the same shape of question about content. Seven of the eight
# bundles left the APK in ADR-0082, so nothing checks them by shipping them
# any more. This refuses invalid JSON, a concept living in two bundles and a
# path id that is not a safe file name - each of which would be published
# and then fetched. `site/content/` is git-ignored, so building it IS the
# check; `--check` is for verifying a tree that already has one.
node tools/build-content-site.cjs

# The app
cd app && flutter analyze && flutter test && cd ..

# ... and the real app on the real core (ADR-0158): two students and a working
# person (ADR-0185) walk day one,
# Today, Ask, a review and Grow. `flutter test` SKIPS these loudly without a
# host core; this is the run that does not. It found a courses-only student
# told "10 cards due" that every hand-built view had missed.
cargo build -p brain-ffi
(cd app && LD_LIBRARY_PATH=../target/debug flutter test test/walk_test.dart test/walk_exam_test.dart test/walk_work_test.dart)

# The extension: ten harnesses that need nothing built ...
for t in palette page duration when ulid todo fading highlight popup scene; do
  node extension/test/$t.cjs || break
done

# `cost.cjs` and `preview.cjs` are in the same directory and are NOT in this
# list: one measures what the core costs to run and one builds a browsable
# popup, and **neither asserts anything**. Both exit 0 whatever they find, so
# running them in a sweep buys a green line and no information.

# ... and six that need the core built (vendor/ for the browser, the nodejs
# target for the rest). `vendor.cjs` and `browser.cjs` SKIP loudly rather than
# failing when the build is absent - `wiring.cjs` and `ai.cjs` do NOT, and
# listing them above cost a confusing red sweep on 20 Sep 2026 on a machine
# that had simply never built the wasm. `wiring` resolves every import in
# `background.js`, one of which is `../vendor/brain/brain.js`; `ai` requires
# the nodejs bundle outright and dies with MODULE_NOT_FOUND.
# Windows / Git Bash: the `wasm-pack` on PATH is a broken npm shim ("line 1:
# This: command not found"). Use "$(npm root -g)/wasm-pack/binary/wasm-pack.exe"
# in place of `wasm-pack` in both builds below - see docs/known-traps.md.
(cd crates/wasm && wasm-pack build --target web \
   --out-dir ../../extension/vendor/brain --out-name brain --release)
node extension/test/vendor.cjs
node extension/test/wiring.cjs
node extension/test/browser.cjs            # a real Chrome, see below
(cd crates/wasm && wasm-pack build --target nodejs \
   --out-dir ../../target/wasm-nodetest --out-name brain --release)
node tools/core-freshness.cjs --record --profile release   # the web bundle is one of the five
node extension/test/ai.cjs
node extension/test/smoke.cjs
node extension/test/worker.cjs
node extension/test/pairing.cjs           # a real Chrome and a real socket

# The connector host (ADR-0089), end to end with the same nodejs core: the
# phone's sealing, the host, and MCP as Claude sends it. 40 checks.
node connect/test/host.cjs

# The party host (ADR-0096): five readers on five phones, the real core,
# SQLite standing in for D1. 47 checks.
node party/test/host.cjs
```

## The one a green sweep used to hide

**`node tools/core-freshness.cjs`.** Three surfaces consume one core, and each
carries its own compiled copy built by hand at a different moment - two
`libbrain.so`, two `libbrain.a`, one `brain_bg.wasm`. Nothing rebuilds any of
them for you.

On 20 Sep 2026 that cost a week. `libbrain.so` was seven days behind `crates/`
and missing twenty exports the Dart side looks up **by name**, so the Android
app could not start - while `cargo test`, `cargo clippy`, `flutter analyze`,
`flutter test` and every extension harness were green, because **not one of
them looks at a `.so`**.

The old rule, which is the same rule: *a stale host library passes every test
while answering yesterday's questions.* `cargo` does not update a copied
`.dll`/`.so`/`.dylib`. The schema guard in `brain.dart` catches only the case
where the schema number moved - a changed interval, a fixed lexicon or a new
export moves nothing it can see.

The check compares a content fingerprint, not a timestamp, because a fresh
clone gives every file the same mtime. After rebuilding a core, **stamp it in
the same breath**: `node tools/core-freshness.cjs --record --profile mobile` for the phone libraries, `--profile release` for the wasm (ADR-0084).

## `browser.cjs`, and what it finally proved

Every other extension harness runs against fakes. `worker.cjs` executes the
real `background.js` against a hand-written `chrome` and a hand-written
IndexedDB - a good test that bites, and blind to the half of the extension that
*is* Chrome.

`browser.cjs` loads the extension into a real Chrome over CDP and drives it:
the manifest accepted, the service worker started, WASM instantiated inside it,
the content script in its own isolated world, extraction off a real DOM, a save
into real IndexedDB, dedup on the second save, the popup drawn by a real
renderer with no console error, a card graded, an archive blob-urled and
clicked, and the whole thing surviving the worker being killed.

**All of that was under "written, and never run" in
`WHAT-WE-ARE-BUILDING.md` from 30 Aug to 20 Sep 2026.** It passes, 16 checks.

It SKIPs with exit 0 when there is no Chrome or no `extension/vendor/brain/`.
`--load-extension` does not work - Chrome 138 removed it and the flag now fails
**silently**, which is worth knowing before you try to debug this by hand.

`pairing.cjs` is its companion and answers the question
`docs/runbooks/pair-the-phone-and-the-browser.md` called unprovable: **does
Chrome's Local Network Access gating let an extension reach a private
address?** It stands a phone up on this machine's own LAN IPv4 - not loopback,
which is the case Chrome treats differently - backed by the same WASM core the
phone runs through C, and drives a real Chrome through `pairPhone`,
`confirmPhone` and `reachPhone`. **It does allow it**, measured 20 Sep 2026 on
Chrome 153: nine checks, both sides computing the same six digits
independently, and the phone's capture arriving in the browser's inbox.

It cannot prove two *different* machines can reach each other. Client isolation
on campus and hotel Wi-Fi is real and no test on one machine can see it.

## Then check the docs are still true

This project's documentation makes falsifiable claims, and stale ones are worse
than none - somebody trusts them. After any change that alters what has been
verified, check these and fix what drifted:

- **`docs/architecture.md`** - the status banner names test counts and what has
  and has not been run on real hardware.
- **`WHAT-WE-ARE-BUILDING.md` Part 14** - the "known-broken", "never run" and
  "built and verified" lists. This is the file most likely to be read by
  somebody starting fresh, and the most expensive one to leave wrong.
- **`AGENTS.md`** - it describes the state of the tree and has been wrong about
  the ABI count and the skill list before.
- **`DECISIONS.md`** - the open-questions list at the bottom. If your change
  closed one, close it. If it opened one, add it.
- **`docs/known-traps.md`** - if you lost more than ten minutes to something
  non-obvious, it goes here. That is what the file is for.
- **The runbook you used**, if a command in it turned out to be wrong.
- **`docs/invariants.md`** - if you added an invariant, it must name a test that
  actually runs. An invariant with no test is a wish.

**Report the counts you actually measured.** Several files claim numbers and
several have been wrong before, because a passing sweep feels like permission
to skip updating them. A stale count is worse than none: somebody trusts it.

## What "green" means, and what it does not

Green means: every test passed, clippy is silent at `-D warnings`, fmt is
clean, every compiled core matches `crates/`, and the docs claim exactly what
was run.

It does **not** mean the app works. Three harnesses and a hundred goldens were
green while `ShellScope` was broken for every destination, and again on
20 Sep 2026 while Curious drew a second screen on top of Today with no ground
under it - a screen photographed alone has nothing behind it to show through.
**Run it on a device before calling a surface done**
(`docs/runbooks/run-on-android.md`, `run-on-ios.md`).

It does not mean iOS works either. The Swift half of all seven channels is
written and **has been compiled exactly once**; the widget is not a target yet.

## If something fails

Read the failure before changing anything. This codebase has had three separate
bugs where **the test harness was wrong and the code was right**, and each one
made a broken thing look correct for a while. A test that fails in a way that
does not make sense is a reason to distrust the test, not to weaken the
assertion.
