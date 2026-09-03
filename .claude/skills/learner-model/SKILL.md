---
name: learner-model
description: How to build, fit, change and evaluate the models in Constellation — FSRS-6 scheduling, per-user curve fitting, the four calibrations, and the evidence gate that keeps a personalisation from being noise. Covers determinism, why grid search beats gradient descent here, how to prove a change beats the population default before shipping it, and where a hosted LLM belongs versus where counting belongs. Use whenever you touch scheduling, intervals, retention, difficulty, leeches, stability, the forgetting curve, calibration, personalisation, "make it adapt to the user", "make it smarter", or any proposal involving training, ML, embeddings or an AI model inside this product. Read it BEFORE changing any number that affects a schedule — a bad schedule is invisible for weeks and then irreversible.
---

# The model, and what is allowed to be one

This product's claim is that it models *the learner*, not the library. That makes
model changes the highest-stakes edits in the codebase — and the least likely to
fail loudly. A wrong schedule looks fine, feels fine, and shows up six weeks
later as somebody having forgotten things the app said they knew.

## The three layers, and what each is allowed to be

| Layer | What it is | Where |
|---|---|---|
| **Memory model** | FSRS-6, 21 weights. Stability, difficulty, retrievability | `core/fsrs.rs` |
| **Fit** | `w[20]`, the *shape* of this person's forgetting curve, by grid search | `Params::fit_shape`, `Session::refit` |
| **Calibrations** | Four numbers that were constants: session length, leech threshold, difficulty prior, weekly intake | `projection/calibrate.rs` |

Everything above is deterministic arithmetic over the op log. That is the whole
design (ADR-0017): **no clock, no RNG, no training loop, microseconds, and a
person could check any of it by hand.**

## The rule that governs every one of them

> **A calibration that has not earned its evidence returns `None`, and the caller
> uses the population default.**

This is invariant I-29, and it is the difference between personalisation and
noise. A leech threshold derived from nine reviews is not personal, it is a
coincidence wearing the word. Every constant in `calibrate.rs` that says "before
this means anything" is that gate.

**So most readers see nothing from these for months, and a surface must draw the
absence rather than a default.** When you add a calibration, the tests that
matter are the ones asserting *silence*:

```rust
nothing_is_offered_before_there_is_enough_to_offer
a_reader_who_never_degrades_has_no_session_length
a_reader_who_eventually_cracks_everything_never_loses_a_card
```

The last two assert the absence of a finding, which is the half a threshold gets
wrong dangerously.

## Determinism is not negotiable

**Two devices given the same log and the same budget must reach the same curve**
(I-24). That is why:

- **Grid search, not gradient descent.** Not because calculus is hard — because a
  fixed grid gives the identical answer on every device, every time, with no
  learning rate, no initialisation, and no float-ordering surprise between
  wasm32 and native.
- **`Budget` counts steps, never milliseconds.** A time-boxed fit finds a
  different answer on a fast phone than a slow one, which silently breaks I-24.
- Iteration is fine and expected: each rebuild recomputes every stability against
  the new curve, which changes what the next fit sees. It converges in a handful
  of rounds; one round gets most of the benefit.
- **`refit` returning `Some` twice in a row is not a bug** — see
  `known-traps.md`.

## The floor a fit must clear

A fitted curve is **never allowed to be worse calibrated than the population
default**, and it still pins `R = 0.9` at `elapsed == stability` (I-25). Those
two together are what make fitting safe to ship: the worst case is that it does
nothing.

If you add a fittable parameter, add both properties as tests. `a_fit_finds_the_
curve_the_history_was_generated_from` is the pattern — generate synthetic history
from a known curve, then assert the fit recovers it.

## Changing a number that affects a schedule

This is the part to slow down for. **Do not optimise before there is a
measurement** — and here, "a measurement" has a specific meaning.

1. **Read `known-traps.md` first.** Several things that look like bugs are
   load-bearing: FSRS treats anything under 24 hours as same-day rather than just
   zero; `initial_difficulty` is deliberately unclamped and its caller depends on
   it; `interval()` at 90% retention is identical for every curve shape, which is
   the *definition* of stability rather than a broken fit; the reference vectors
   do not all use the default weights.
2. **The reference vectors are the fence.** I-11 pins this implementation against
   the published FSRS test vectors. If your change breaks them, the change is
   wrong — this is not a place to have an opinion.
3. **Prove it against the population default on real logs.** A change that helps
   your synthetic fixture and nobody's actual history is a regression you cannot
   see. Compare log-likelihood of observed outcomes, on held-out reviews.
4. **Ship silent first if you can.** `difficulty_prior` is computed today and
   deliberately not consumed: feeding it into `Params::initial_state` changes
   every new card's schedule, and that needs a measurement that it beats the
   population prior before it ships. Copy that caution.
5. **Write the ADR.** Schedules are irreversible in practice — you cannot
   un-forget somebody's cards.

## Adding a calibration

The shape is always the same, and it is a fold plus a gate:

```rust
// 1. Fold the evidence. No clock (I-4), BTreeMap not HashMap (I-2).
fn apply(&mut self, op: &Op) { ... }

// 2. Answer None until the evidence exists.
pub fn thing(&self) -> Option<T> {
    if self.samples < ENOUGH { return None; }   // I-29
    ...
}
```

Then: name the constant with a comment saying *why that number*, make the buckets
coarse on purpose (a hundred one-card buckets answer the question with a hundred
numbers each too small to trust), and write the silence test before the value
test.

`SITTING_GAP_MS = 10 minutes` is the model for how to justify a constant — long
enough to answer the door, short enough that tonight and tomorrow morning are
never one sitting.

## Where an LLM is allowed, and where it is not

ADR-0004 settled that inference is a **hosted API**, not self-hosted models.
ADR-0030 settled the shape: a brief out, a proposal back, and nothing else.

The boundary that matters:

- **The companion writes its own sentences.** Every notice has copy in every
  tone, proven by I-22, so the app speaks with no model involved. A model is used
  only to make an already-decided sentence *sound like someone*. If the network
  is gone, the app still talks.
- **Nothing a model returns reaches the op log without existing ids and an
  explicit confirmation** (I-31). `Proposed::into_op` requires a `Confirmed` and
  returns an `OpKind`, never an `Op`, so `Session::record` still mints the
  position.
- **A brief carries learner state and no captured content or identity** (I-33).
  One function decides what leaves the device.
- **Text from outside the user's own typing cannot become an instruction**
  (I-32). `Untrusted` has no `Display`, no `Deref` and no `AsRef<str>`, so the
  characters are reachable only through `fenced`. That is not an oversight.

**When somebody asks to "make it smarter", the first question is whether
counting would do it.** Four of the numbers most people would reach for a model
for turned out to be ratios of two integers, and each is better as arithmetic:
explainable, instant, offline, and checkable by the person it describes. A net
trained per user would be worse at every one of them, and its training loop would
break I-4 the moment it touched a clock.

Reach for a model when the task is genuinely linguistic — wording, extraction
from prose, grading a free-recall attempt. Not when it is a threshold.

## Evaluating anything model-shaped

- **Held out, always.** Fit on one slice, score on another.
- **Compare against the honest baseline**, which is the population default, not
  against nothing.
- **Report the number that would change a decision.** "Log-likelihood improved
  0.3%" is a reason not to ship.
- **Determinism is part of correctness here.** Run it twice and assert equality —
  `a_refit_is_deterministic_across_two_sessions_of_the_same_log`.
- **Check wasm32 against native.** Float arithmetic across targets is a real
  source of divergence and I-9 requires the answers to match.

## Before you call model work done

- [ ] Reference vectors still pass (I-11).
- [ ] A fit is never worse than the population default, and pins R=0.9 at
      `elapsed == stability` (I-25).
- [ ] Determinism test: same log, same budget, same answer, twice (I-24).
- [ ] The silence test exists and asserts an absence (I-29).
- [ ] No clock, no RNG, no `HashMap` anywhere in the fold.
- [ ] `known-traps.md` read before "fixing" anything that looked wrong.
- [ ] An ADR, because a schedule change is not reversible.

## See also

`rust-core` for the purity rules; `new-op` if evidence needs a new op;
`docs/adr/0008-fsrs-6.md`, `0017-the-fitted-model-and-where-it-runs.md`,
`0029-the-four-calibrations-and-the-exam-floor.md`, `0030-the-rails-a-brief-out-and-a-proposal-back.md`.
