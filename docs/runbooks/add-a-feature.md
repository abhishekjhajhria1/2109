# Add a feature

**When:** you are adding anything users can see.
**Time:** varies; the wiring below is minutes.
**You need:** to have read `docs/glossary.md` and ADR-0007.

This is the most-used runbook in the repo. The architecture is built so that
adding something touches few files — if you find yourself editing many, stop and
re-read this, because you are probably working against the grain.

## Decide which shape it is

| Shape | Where it goes | Example |
|---|---|---|
| A new thing that can happen | An `OpKind` variant | "the user linked two notes" |
| A new thing derived from what happened | A projection | "which notes link to which" |
| A new answer combining existing parts | A `Session` method | "which of your notes are orphaned" |
| A new way to show what already exists | A surface only | a different map layout |

**Most features are the third or fourth.** Reach for a new op only when
something genuinely new happens in the world, and for a new projection only when
you need to accumulate state across ops. Adding either when a `Session` method
would do is the most common way this codebase gets worse.

---

## Adding an op variant

Schema changes are the expensive kind. Everything else here is cheap.

1. **Write the ADR first.** Non-negotiable — see `docs/adr/README.md`. Ops are
   permanent; the reasoning has to outlive you.
2. Add the variant to `OpKind` in `crates/core/src/op.rs`. Past tense, domain
   language, self-contained. No ids minted in the core, no wall clock.
3. `cargo build` — **it will fail** in `OpKind::category()`. That is the seam
   working. Categorise the variant, and while you are there ask which
   projections should care.
4. Handle it in those projections' `apply`.
5. Bump `SCHEMA_VERSION` in `lib.rs`.
6. **Add a migration step** in `crates/core/src/migrate.rs`. Even for a purely
   additive variant, the chain must stay contiguous — a test enforces this and
   will fail otherwise. A step for a new variant is usually a no-op with a
   `reason` explaining that.
7. Tests: at minimum, one proving the migration is load-bearing (old shape does
   not decode without it) and one proving it is idempotent.

## Adding a projection

1. Write it in `crates/core/src/projection/`. `Default`, implement `Projection`,
   `BTreeMap` only — never `HashMap`, and `clippy.toml` will stop you.
2. Add one field to `Projections` in `projection/mod.rs` and one line to its
   `apply`.
3. Add an accessor on `Session`.

**That is the whole wiring.** Every surface, every test and every future crate
sees it, because they all go through `Projections`.

Remember the split: a projection cannot see time. Anything needing "now" is a
Query that takes `Now` and is therefore a method, not a field.

## Adding a cross-feature answer

1. A method on `Session` in `crates/core/src/session.rs`, returning a plain
   struct defined next to it.
2. Take `Now` if the answer depends on elapsed time. Almost all do.
3. Test it through `Session`, not through the parts.

If the method needs more than composing what `Session` already holds, the piece
you are missing belongs in a projection or the graph first.

## Exposing it to a surface

**WASM / the extension**

1. A method on `Brain` in `crates/wasm/src/lib.rs`: one `session.*` call, shaped
   into a DTO. Nothing else.
2. Rebuild: see `build-and-load-the-extension.md`.
3. A handler in `extension/src/background.js`, then render it.

If a WASM method needs more than one `session.*` call, the composition belongs in
`Session`. That rule is the only thing keeping the boundary thin.

If the feature needs a new Chrome API or a new file loaded from a content
script, the manifest changes too - and `wiring.cjs` is what tells you, rather
than a blank screen in a browser. It fails in both directions on purpose: a
missing permission *and* an unused one, a resource a content script imports
without listing *and* a resource listed that nobody imports.

## Adding a disclosure rung

The feature should not simply appear. Add it to the ladder:

1. A `Feature` variant in `op.rs`.
2. A `Trigger` variant in `projection/readiness.rs`, if no existing one fits, and
   an arm in `satisfies`.
3. A row in `LADDER`, in rung order.
4. Copy for it in `extension/src/popup.js`.

**Only add a rung if there is a detectable moment where a user is in pain that
this solves.** No detectable pain, no rung — and probably no feature. If you
cannot write an honest trigger, leave the rung out and say why in a comment, as
rungs 5 and 11 do.

## Before you are done

```bash
cargo test --workspace
cargo clippy --workspace --all-targets -- -D warnings
cargo fmt
node extension/test/wiring.cjs     # always - it needs no build
node extension/test/smoke.cjs      # if the boundary changed
```

And the documentation, in the same change:

- [ ] New vocabulary added to `docs/glossary.md`
- [ ] An ADR if you chose between real alternatives
- [ ] `docs/invariants.md` if you added a property that must hold
- [ ] `docs/known-traps.md` if something here looks wrong and is not
- [ ] `DECISIONS.md` if this settles or opens a question

A stale doc is worse than a missing one, because it gets trusted.

## If it goes wrong

**`category()` will not compile.** Working as intended. Decide where the variant
belongs.

**A projection is not updating.** Check you added the line to `Projections::apply`
and not only the field.

**The migration chain test fails.** `SCHEMA_VERSION` moved without a step, or a
step skips a version. Both would break every existing install.

**A `Session` method needs the clock but has no `Now`.** It is a Query. Take
`Now` as a parameter — never reach for the system clock, which `clippy.toml`
forbids anyway.
