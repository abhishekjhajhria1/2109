# ADR-0063: The tree was half the replay, and the search index is most of the rest

- **Status:** Accepted — built 12 Sep 2026
- **Date:** 2026-09-12
- **Deciders:** Part 14's "cold replay climbs past 25k ops", open since it was
  first measured
- **Builds on:** [ADR-0005](0005-op-schema.md)

## Context

`extension/test/cost.cjs` had a standing note: replay is linear at about 4µs per
op to roughly 25k ops and then climbs, the suspect is WASM linear-memory growth
with the parsed tree and the decoded ops both alive, and the fix is to decode in
chunks. ADR-0005 targets 200ms for 100k ops.

That harness needs `wasm-pack`, which is not installed here, and the checked-in
build under `target/wasm-nodetest/` is from 30 August — three schema versions
stale. So the standing diagnosis could not be re-checked, and had not been.

## Decision

### 1. Measure natively, and say what that can and cannot show

`cargo run -p brain-wire --release --example replay_cost` builds logs of 1k to
100k ops and times a cold `load`, split into **decode** and **fold**, best of
three. It cannot see WASM memory growth and does not claim to. It can see
everything that is not platform-specific, which turned out to be most of it.

### 2. A current log is decoded straight from its text

`migrate::decode(stored_version, ops_json)` replaces "parse the whole log into a
`serde_json::Value`, then walk that tree into typed ops". When the stored version
is the current one — every launch that is not the first after an upgrade — the
ops are deserialised directly from the string and no tree is built at all.

A log that needs migrating still goes through the tree, because a step patches op
shapes this build has no types for and there is nothing else it could patch.

When the fast decode fails, it falls back to the tree purely to say *which* op
was undecodable. A precise fault is worth a re-parse on a path that is failing
anyway.

### 3. What it measured

100k ops, best of three, the same binary with only that branch changed:

| | decode | fold | total |
|---|---|---|---|
| through the tree | 542.8 ms | 560.8 ms | **1103.7 ms** |
| straight from the text | 149.3 ms | 525.9 ms | **675.2 ms** |

**The decode is 3.6× faster and the whole replay 1.6×.** The fold is unchanged,
as it should be.

### 4. And the standing diagnosis was wrong about where the rest is

With the tree gone, the fold is **78% of what remains**, and it is not spread
evenly. Applying 100k ops to each projection alone:

| | |
|---|---|
| `search::Index` | **218.9 ms** |
| `library::Library` | **149.2 ms** |
| `readiness::Readiness` | 35.4 ms |
| the other seven, together | under 14 ms |

**The search index is the single most expensive thing in a cold replay** — more
than decoding the entire log. Nothing in the project said so, and the note that
did exist pointed at the JSON tree, which is now gone and was only ever half.

## Consequences

- 675ms for 100k ops natively, against ADR-0005's 200ms. Still over, and now
  over for a reason that is written down and attributable.
- The note at the top of `cost.cjs` is corrected. It was the only record of the
  diagnosis and it was sending the next person at the wrong half.
- `libbrain.so` rebuilt for three ABIs: the load path changed.

## What was considered and rejected

**Streaming the array one op at a time.** `serde_json` streams concatenated
values, not array elements, so this needs a seed visitor. The tree is gone
either way; what is left resident is the `Vec<Op>`, and the log keeps those
anyway. It would buy peak memory, not time — worth revisiting if and when WASM
memory growth is confirmed as a real effect rather than a suspicion.

**Chasing the index now.** It is the biggest number and the fix is a design
question, not an optimisation: an index that exists to answer searches does not
have to be built before anyone has searched. Making it lazy changes when the
cost is paid and who waits for it. That deserves its own decision.

## Revisit condition

When `wasm-pack` is installed and `cost.cjs` can run against a current build —
at which point the WASM curve past 25k ops can finally be re-measured, and the
memory-growth suspicion either confirmed or dropped.
