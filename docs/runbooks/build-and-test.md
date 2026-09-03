# Build and test the core

**When:** you have just cloned this, or you changed anything under `crates/`.
**Time:** two minutes after the toolchain is in place.
**You need:** rustup. Nothing else - no Visual Studio, no system libraries.

## Steps

```bash
# rustup reads rust-toolchain.toml and installs the right version itself.
rustup show

cargo test --workspace                                  # 302 tests + 1 doc-test
cargo clippy --workspace --all-targets -- -D warnings   # guardrails, see below
cargo fmt --check                                       # 96 columns

node extension/test/wiring.cjs   # manifest vs. code; needs no build
```

All four must pass before anything is committed. There is no CI yet - this repo
is not under version control - so "must pass" currently means a human runs them.

## Running the worker without a browser

```bash
cd crates/wasm
wasm-pack build --target nodejs --out-dir ../../target/wasm-nodetest --out-name brain --release
cd ../.. && node extension/test/worker.cjs
```

Executes the real `background.js` against a fake `chrome` and a fake IndexedDB.
Run it after touching the worker, `lib/db.js`, or anything either of them calls.

It exists because the one severe bug this project has had lived in the seam
between a correct core and a correct store, in the sequence only the worker
performs, and 253 unit tests could not see it. **Prove it still bites** the way
you prove the clippy guardrails do: make `Session::load_stored` fold into the
projections without calling `reinstate`, rebuild, and watch ten checks fail with
`opsStored: 4` after five saves.

The fakes are the limit. They model documented behaviour and no more, so a
green run says the worker is coherent, not that Chrome agrees.

## What the core costs

```bash
cd crates/wasm
wasm-pack build --target nodejs --out-dir ../../target/wasm-nodetest --out-name brain --release
cd ../.. && node extension/test/cost.cjs
```

Measured rather than estimated, because "will this run on a phone" decides
whether half the product is possible. Desktop numbers; a mid-range phone is
roughly 2-4x slower on the same WASM.

What to look for, and what should worry you:

- **Every query sub-2ms at every size.** `today`, `checkIn`, `mapNodes`,
  `dueCards`. These are on the interactive path and must stay there.
- **Cold replay linear at about 4µs/op.** If µs/op climbs with the op count,
  something in a projection's `apply` is O(n) per op. That has happened twice
  already - see the header of `cost.cjs`.
- **`refit` flat at about 40ms** regardless of log size, because the sample
  buffer is capped. If it starts growing, the cap is not working.

Run it after touching anything in `Projection::apply`, `migrate`, or the fit.
It is not in CI - it is a script you run when you have changed something that
could plausibly cost time, and the numbers in ADR-0017 are the baseline.

## Verify

`cargo test --workspace` ends with `228 passed` for the core, `20 passed` for
the server, `27 passed` for the WASM crate, `15 passed` for the C boundary
and `11 passed` for the store. The doc-test in `lib.rs`
passes too - that one is the worked example in the crate docs, so if it
fails the documentation is lying.

Two groups inside that run are worth knowing about by name, because they are the
ones that fail when something is *subtly* wrong rather than broken:

- `fsrs::tests::reference_vectors` pins the scheduler against published numbers
  from `open-spaced-repetition/fsrs-rs`. The rest of the FSRS tests check the
  model is sane; only these check it is the **right** model. See ADR-0008.
- `migrate::tests` prove every migration step is load-bearing and idempotent,
  and that the chain has no gaps. See ADR-0007.

## The guardrails, and how to check they still work

`clippy.toml` denies `SystemTime`, `Instant`, `HashMap` and `HashSet` inside the
core. A lint that silently stops working is worse than no lint, so prove it
fires rather than trusting it:

```bash
cat > crates/core/src/_probe.rs <<'EOF'
//! Temporary.
use std::collections::HashMap;
/// Probe.
pub fn probe() -> usize { let m: HashMap<u8,u8> = HashMap::new(); m.len() }
EOF
sed -i 's|^pub mod fsrs;$|pub mod _probe;\npub mod fsrs;|' crates/core/src/lib.rs

cargo clippy -p brain-core --lib   # must fail: "iteration order varies per process"

rm crates/core/src/_probe.rs
sed -i '/^pub mod _probe;$/d' crates/core/src/lib.rs
```

If that clippy run *passes*, the guardrail is broken and invariant I-2 is
unprotected. Fix it before doing anything else.

## If it goes wrong

**`cargo` not found.** rustup installs to `~/.cargo/bin`, which a shell opened
before the install will not have on PATH. Open a new shell, or
`export PATH="$HOME/.cargo/bin:$PATH"`.

**Toolchain download fails with `os error 10054`.** A connection reset partway
through. Retry with `RUSTUP_USE_CURL=1` and `RUSTUP_MAX_RETRIES=10` - the
default backend gives up where curl keeps going.

**`link.exe not found`.** You are on the MSVC target without Visual Studio Build
Tools. Either install them, or use the GNU host this repo pins:
`rustup default stable-x86_64-pc-windows-gnu`.

**Formatting fights you.** `cargo fmt` rewrites; `cargo fmt --check` only
reports. `rustfmt.toml` deliberately omits `imports_granularity` and
`group_imports` because they are nightly-only and would warn on every run.

## The server

```bash
cargo run -p brain-server              # 127.0.0.1:8787
cargo test -p brain-server             # 20 tests, none open a socket
```

It prints what it is not on every start - stub auth, in-memory logs, no TLS.
Those lines are load-bearing; do not quiet them until they stop being true.

`handle(&App, &Req) -> Reply` is the whole router and it never touches a socket,
so tests drive it directly. If you need to prove the transport too:

```bash
curl -s localhost:8787/v1/health
curl -s 'localhost:8787/v1/ops?since=0&schema=2' -H 'Authorization: Bearer ana'
```

**If the build fails on `dlltool`**, read `docs/known-traps.md`. The pinned GNU
toolchain cannot compile anything that reaches for `windows-sys`, which rules
out tokio and everything built on it.

## The prototypes

```bash
node docs/prototypes/check-how-things-work.cjs
```

Screen prototypes in `docs/prototypes/` run the core's real queries, transcribed
into JS. The check slices that logic out of the HTML and asserts the same things
the Rust tests do, so **changing `workings()` in the core breaks it** - which is
what stops a prototype drifting into fiction and then being used as evidence.

They are single files with no build step. Open the `.html` directly.
