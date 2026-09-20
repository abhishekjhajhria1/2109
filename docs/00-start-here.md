# Start here

You have ten minutes. This is what you need.

## What we are building

A second brain and learning roadmap for GMAT / GRE / CAT candidates (UPSC later).
It captures what you read, maps it onto an exam syllabus, and tells you what to
study and when.

The thing that makes it different: **it models the learner, not just the
library.** Obsidian knows a note exists. We know whether you understood it,
whether you are forgetting it, and what it depends on.

## The mental model, in one picture

```
  Browser extension  ─┐
  Flutter app        ─┼──>  RUST CORE  ──>  Op Log (append-only)
  Web view           ─┘         │                  │
                                │                  │ replay
                                v                  v
                          (no logic here)     Projections
                                              (graph, mastery,
                                               queue, roadmap,
                                               companion)
```

The companion is the one that speaks: it reads the others and decides what is
worth saying and when. It writes its own sentences, so the app is articulate
with no model attached - a model only ever rephrases. See ADR-0015.

Three rules follow from this and they explain most of the codebase:

1. **Ops are truth.** Everything else is derived and disposable.
2. **The Core decides. Surfaces render.** No logic in Dart or TypeScript.
3. **Nothing is captured without an explicit user action.**

## Reading order

1. `glossary.md` - **do not skip.** Our vocabulary is precise and the words are
   easy to confuse.
2. `architecture.md` - module map and boundaries.
3. `../DECISIONS.md` - what is settled, what is open.
4. `adr/` - why things are the way they are. Read the ones touching your area.
5. `day-one.md` - every door into the product, and the short list of things
   that genuinely cannot be true on the first day. Read it before adding a
   gate: this product holds nothing back as a reward, and that promise is only
   worth something if somebody keeps checking it.
5. `known-traps.md` - before you "fix" anything that looks wrong.
6. `../WHAT-WE-ARE-BUILDING.md` - the whole product in one file. Read it before
   building any surface; there is no app in this repo any more (see below).

## Your first task

Pick anything from the open list in `../DECISIONS.md` or an issue labelled
`good-first-task`. Before you write code:

- [ ] Read the glossary. Use its words exactly.
- [ ] Find the module you're changing and read its `README.md`.
- [ ] Check `known-traps.md` and `invariants.md`.
- [ ] Check `runbooks/` for a recipe covering your task.
- [ ] If you're choosing between real alternatives, plan to write an ADR.

## Getting it running

```bash
rustup show                                         # installs the pinned toolchain
cargo test --workspace                              # 599 tests + doc-tests
cargo clippy --workspace --all-targets -- -D warnings
cargo fmt --check
```

That is the whole setup. No system libraries, no Visual Studio - the repo pins
the GNU host in `rust-toolchain.toml` precisely so running the tests costs
nothing but a rustup install.

Details, including how to prove the lint guardrails still fire, are in
[runbooks/build-and-test.md](runbooks/build-and-test.md).

## If something here is wrong

Fix it in the same change. A stale doc is worse than a missing one, because it
gets trusted.
