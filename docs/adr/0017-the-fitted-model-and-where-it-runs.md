# ADR-0017: The fitted model, and where it runs

- **Status:** Accepted
- **Date:** 2026-08-29
- **Builds on:** [ADR-0002](0002-rust-core-three-surfaces.md) (three surfaces),
  [ADR-0008](0008-fsrs-6.md) (FSRS-6),
  [ADR-0016](0016-character-and-self-learning.md) (what self-learning means)

## Context

Two engines existed: the memory model (FSRS-6, real but frozen at the population
average) and the companion (a rule engine that calibrates thresholds to a
person). Neither *learned* in the sense that matters — the first never changed,
the second only ever adjusted numbers around fixed rules.

The ask was a third thing that genuinely evolves, carries personality by user
type, and is "smart af" — plus a direct question this ADR has to answer:

> How much hardware does this need? Server or device? Can it adapt itself to the
> compute available without interfering with the user's other apps?

There is also a scope correction worth recording: **the browser extension is an
input source, not the product.** The product is mobile and desktop. That is
already ADR-0002's architecture — `brain-core` has no browser dependency, and
the extension is one of three planned consumers — but it changes which
constraints matter. A service worker dying after 30 seconds is an extension
problem; battery, thermal throttling and background-execution limits are the
constraints that actually decide this design.

## Options considered

| Option | Pro | Con |
|---|---|---|
| Leave FSRS at population defaults | Zero work, zero risk | The published algorithm is *designed* to be fitted per user. Every user gets somebody else's memory |
| Fit all 21 weights by gradient descent | The full published benefit | Needs a real optimiser, a convergence test, and ~1000 reviews. A convergence test is wall-clock-shaped, which breaks determinism across devices |
| A small neural net trained per user | Sounds like the ask | Worse than FSRS at FSRS's own job, unexplainable, and a training loop on a phone is exactly the battery cost we are trying to avoid |
| An on-device LLM for the whole tier | Maximum "AI" | 1-3B params is 0.7-2GB of RAM and real battery. It cannot compute a schedule, and everything it *could* do is already done better by arithmetic |
| **Fit the one weight FSRS-6 added for this, by grid search** | Deterministic, microseconds, no dependencies, the codebase already documents it as the per-person parameter | One parameter, not twenty-one. Leaves benefit on the table |

## Decision

### 1. The third model is the memory model, fitted to the person

`w[20]` is the shape of the forgetting curve. FSRS-5 fixed it at 0.5; FSRS-6
made it fittable *specifically because it varies between people*, and this
repo's own module doc has said so since the day it was written. Fitting it is
completing an intention, not adding a feature.

`Params::fit_shape` maximises likelihood over the user's own review outcomes by
grid search. `Session::refit` rebuilds the projections against the result.

A flatter curve means longer intervals for the same retention — felt as **fewer
reviews for the same result**. A steeper one means the opposite, and somebody
whose memory really is steeper has been quietly under-served the whole time.

**It is iterative.** Each rebuild recomputes every stability against the new
curve, which changes what the next fit sees. It converges in a handful of
rounds; one round gets most of the benefit.

### 2. Grid search, not gradient descent — because of determinism

This is the load-bearing choice and it is not about simplicity.

A gradient optimiser stops on a convergence test, which in practice is shaped by
how much time it was given. Two devices with different speeds would stop at
different points and produce **different schedules from the same log**, breaking
I-4 and I-9 in a way that surfaces only as a phone and a laptop disagreeing
about what is due.

So the budget is in **steps, never milliseconds** ([`Budget`]). The core is told
how much work to do; the caller decides when it is affordable. A phone that only
fits while charging and a desktop that fits on every launch reach identical
numbers. Twenty-one weights become tractable later using the same rule.

### 3. Personality by user type is derived, never stored

`Archetype` — Magpie, Crammer, Steady, Deliberate — read from behaviour on every
query. There is no op for it, deliberately: it is not a fact about the user, it
is a reading that should change the moment the behaviour does. Storing it would
freeze a label onto somebody who has stopped deserving it.

It shapes **what is offered** and which tone the setup screen leads with. It
never decides what is true and never gates a notice. A Crammer inside 30 days of
their exam stops being offered somewhere to browse; that is the whole of its
authority.

### 4. Everything that matters runs on the user's device

Measured, not estimated — `extension/test/cost.cjs`, desktop, release WASM:

| | 1k ops | 8k ops | 25k ops | 37k ops |
|---|---|---|---|---|
| Cold replay | 8 ms | 47 ms | 100 ms | 577 ms |
| `today()` | 1.6 ms | 0.6 ms | 1.2 ms | 1.4 ms |
| `checkIn()` | 1.4 ms | 0.3 ms | 0.6 ms | 0.7 ms |
| `refit()` | 10 ms | 38 ms | 39 ms | 39 ms |

Every *query* is sub-2ms at every size — free on any device, on any surface.
Cold replay is linear at ~4µs/op to about 25k ops. `refit` is bounded by the
sample cap, so it stops growing: **~40ms on a desktop, so ~100-160ms on a
mid-range phone, once.**

There is nothing here that needs a server. Not one part of the learning is a
network call.

### 5. Adapting to the device, without stealing from it

Three mechanisms, in order of how much they matter:

1. **The budget is work, not time.** A cheap device passes fewer steps. It gets
   a slightly coarser curve, not a different one, and never a stalled UI.
2. **Refitting is scheduled, not reactive.** It is a full replay, so it belongs
   where the platform already has an idea of "free": `WorkManager` with a
   charging constraint on Android, `BGProcessingTask` on iOS, idle callbacks on
   desktop. The core exposes `refit(budget)` and expresses no opinion about when.
3. **Nothing is ever on the interactive path.** Queries are sub-2ms. A fit that
   never runs costs a user nothing but the population average.

The honest version of "without interfering with other apps" is: **do the
expensive thing rarely, off the main thread, when the OS says the device is
free** — not "detect the CPU and scale". Scaling to a CPU measurement would
reintroduce exactly the device-dependent behaviour §2 rules out.

### 6. What the Pro plan is actually for

It follows from §4 rather than being a pricing decision looking for a
justification. Nothing about the intelligence needs a server, so nothing about
the intelligence should be paywalled:

**Free, forever, on-device:** scheduling, the fitted curve, the map, the
roadmap, review, workings, the whole companion including every notice it can
make. All of it works offline and none of it costs us anything per user.

**Pro, because it genuinely costs per use:** anything crossing the network on a
user's behalf — sync between devices and the storage behind it, the phrasing
call that makes a notice sound like a person (ADR-0015 §2), card drafting and
DAG extension (ADR-0004).

The line is *marginal cost*, not *value*. A user who never pays gets a complete,
intelligent, self-improving app, which is the only version of this worth
shipping.

## Consequences

**The extension stops being the reference surface.** Nothing in this ADR is
browser-shaped. `crates/ffi` does not exist yet and is the next surface.

**A performance floor now has a number.** `cost.cjs` is a committed script, not
a benchmark harness, and it has already caught two real regressions - a
quadratic `Vec::remove(0)` in the fit buffer, and `migrate` deep-cloning the log
when there was nothing to migrate.

**Replay past ~25k ops is a known problem.** ADR-0005 targets 200ms for 100k
ops; we are at 577ms for 37k. The suspect is WASM linear-memory growth with the
parsed tree and the decoded ops both alive. Open, with a direction: decode in
chunks instead of parsing the whole log first.

**Twenty of twenty-one weights are still the population average.** The machinery
generalises; the remaining weights need a real optimiser under the same
step-budget rule.

## Revisit when

- Anyone proposes a wall-clock or CPU-detecting budget. §2 is the whole argument.
- A user's log passes ~25k ops in practice, which makes the replay ceiling real
  rather than theoretical.
- Someone wants the other twenty weights. The seam is `Params::fit_shape`; the
  constraint it must keep is determinism, not the search method.
- An on-device LLM becomes cheap enough to be the *phrasing* layer rather than a
  server call. That would move a Pro cost back to free, which is the right
  direction, and it changes nothing else here.
