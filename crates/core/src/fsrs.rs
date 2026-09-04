//! Scheduling - the FSRS-6 memory model.
//!
//! Two numbers describe what a person knows about one card:
//!
//! - **Stability** (`S`), in days: how long until recall probability falls to
//!   90%. This is the number that grows as something is learned.
//! - **Difficulty** (`D`), from 1 to 10: how hard this particular item is for
//!   this particular person.
//!
//! From those, retrievability at any moment is a power function of elapsed time
//! over stability. That single curve drives the review queue, the decay view,
//! and how brightly a node burns on the map.
//!
//! ## Why not SM-2
//!
//! SM-2 (Anki's original algorithm) tracks an ease factor and multiplies. It has
//! no model of forgetting, so it cannot answer "how much of this have I lost",
//! which is the question our entire interface is built around. FSRS is fitted
//! against ~10^9 real reviews and predicts recall probability directly.
//!
//! ## Which version, and why
//!
//! **FSRS-6**, 21 weights. It is what `fsrs-rs`, Anki and every other serious
//! implementation ship. FSRS-7 exists as a published dual-curve research design
//! with 34 weights but has no production default anywhere, so adopting it now
//! would mean inventing parameters nobody has fitted.
//!
//! The two things FSRS-6 adds over FSRS-5 both matter to us specifically:
//!
//! - `w[20]` makes the **shape** of the forgetting curve fittable per user. Some
//!   people's memories decay far flatter than others', and the whole "cooling"
//!   idea in our interface is a claim about that shape.
//! - The **same-day** formula (`w[17..=19]`) is a separate model for reviews
//!   inside one sitting. Exam prep is mostly sittings, so this is not an edge
//!   case for us; it is the common path. See [`Params::next_state`].
//!
//! ## Purity
//!
//! Nothing here reads a clock. Elapsed time arrives as a parameter. That is what
//! makes replay deterministic (invariant I-4) and what lets us recompute a
//! user's entire history from the op log without drift.
//!
//! ## Conformance
//!
//! Every formula below is transcribed from `open-spaced-repetition/fsrs-rs`
//! (`src/model.rs`), and the `reference_vectors` tests pin the whole chain
//! against numbers published in that crate's own test suite. Invariant I-11.
//! **If you change anything in this module, those tests are the ones that
//! matter** - the property tests around them will happily pass on a subtly wrong
//! model, which is exactly how a scheduling bug stays invisible for a year.

use serde::{Deserialize, Serialize};

/// The FSRS revision these formulas implement.
///
/// Recorded so a future reader can tell at a glance whether the weights they are
/// looking at belong to this model. Weight counts differ between revisions, so a
/// mismatch is not subtle - it will not compile.
pub const FSRS_VERSION: u32 = 6;

/// How a review went.
///
/// Four grades rather than a continuous score, because self-assessed confidence
/// beyond four levels is noise.
///
/// The discriminants are load-bearing: the model's formulas use the grade as a
/// number, and `Ord` (used for the "recalled at all" test in the same-day
/// formula) follows them.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Grade {
    /// Failed to recall. A lapse.
    Again = 1,
    /// Recalled, with difficulty.
    Hard = 2,
    /// Recalled.
    Good = 3,
    /// Recalled immediately.
    Easy = 4,
}

impl Grade {
    /// Every grade, ascending.
    ///
    /// Also the order the four buttons appear in on a review screen. Worst to
    /// best reads left to right, and a surface that iterates this cannot get
    /// the order wrong or miss one when a fifth is ever added.
    pub const ALL: [Grade; 4] = [Grade::Again, Grade::Hard, Grade::Good, Grade::Easy];

    /// The grade as the number the model's formulas use.
    pub const fn as_f64(self) -> f64 {
        self as u8 as f64
    }

    /// Whether this grade counts as a lapse.
    pub const fn is_lapse(self) -> bool {
        matches!(self, Grade::Again)
    }
}

/// What the model knows about one card.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct MemoryState {
    /// Days until recall probability reaches 90%. Grows with successful recall.
    pub stability: f64,
    /// How hard this item is for this person, from 1 (easy) to 10 (hard).
    pub difficulty: f64,
}

/// The fitted FSRS-6 defaults.
///
/// Transcribed from `fsrs-rs`'s `DEFAULT_PARAMETERS`. These are the population
/// average - the starting point before a user has enough reviews to fit their
/// own. Do not hand-tune them; the way to improve them is to fit them.
pub const DEFAULT_WEIGHTS: [f64; 21] = [
    0.212, 1.2931, 2.3065, 8.2956, 6.4133, 0.8334, 3.0194, 0.001, 1.8722, 0.1666, 0.796,
    1.4835, 0.0614, 0.2629, 1.6483, 0.6014, 1.8729, 0.5425, 0.0912, 0.0658, 0.1542,
];

/// One remembering-or-forgetting, as the fitter sees it.
///
/// Everything needed to ask "how surprised was the model by this?" and nothing
/// else. Collected during replay, so a fit needs no extra storage and no extra
/// op - the history was already in the log.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Recalled {
    /// Stability at the moment of the review, in days.
    pub stability: f64,
    /// How long since the previous review.
    pub elapsed_days: f64,
    /// Whether it was recalled.
    pub remembered: bool,
}

/// How much work a fit is allowed to do.
///
/// **Counted in steps, never in milliseconds**, and that is the whole point.
///
/// A time-budgeted optimiser gives different answers on a fast phone and a slow
/// one, which would break replay purity (I-4) and cross-surface parity (I-9) in
/// a way that only shows up as two devices disagreeing about a user's schedule.
/// So the core is told *how much work to do* and the caller decides *when it is
/// affordable*. A phone that only fits while charging and a desktop that fits on
/// every load reach the same numbers.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Budget {
    /// Candidate values to try. More is finer, and cost is exactly linear.
    pub steps: u32,
}

impl Default for Budget {
    /// Enough to resolve the curve shape to about three decimal places, and
    /// small enough that the whole fit is microseconds on any device made this
    /// century.
    fn default() -> Self {
        Self { steps: 128 }
    }
}

/// The result of fitting the forgetting curve to one person.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Fitted {
    /// The fitted `w[20]`.
    pub w20: f64,
    /// The decay exponent it implies. Negative; closer to zero is flatter.
    pub decay: f64,
    /// How many observations it was fitted from.
    pub samples: usize,
    /// Mean log-loss at the fitted value. Lower is a better-calibrated model.
    pub loss: f64,
    /// Mean log-loss at the population default, for comparison.
    pub baseline: f64,
}

impl Fitted {
    /// How much better the fit is than the population average, as a share.
    ///
    /// Zero when the default was already right for this person - which is a
    /// perfectly good outcome and happens often.
    pub fn improvement(&self) -> f64 {
        if self.baseline <= 0.0 {
            return 0.0;
        }
        ((self.baseline - self.loss) / self.baseline).max(0.0)
    }
}

/// The range `w[20]` is searched over.
///
/// Matches the bounds `fsrs-rs` uses for the same weight. Wider would let a
/// thin, unlucky history produce a curve shape no human memory has.
const W20_RANGE: (f64, f64) = (0.1, 0.8);

/// Observations needed before a fitted curve beats the population average.
///
/// Below this the fit is describing a fortnight's luck. The published guidance
/// for FSRS optimisation is around a thousand reviews for the full weight set;
/// one parameter needs far less, but not *little*.
pub const FIT_MINIMUM: usize = 120;

/// One review inside a card's chain, as the full-weight fitter sees it.
///
/// [`Recalled`] is enough to fit the *shape* of the curve, because that
/// parameter only reads a stability and an elapsed time. The other twenty
/// weights govern how stability and difficulty **evolve**, and no snapshot can
/// show that: to score them you have to replay a card's whole history under
/// candidate weights and see where it ends up. So the fitter needs chains, not
/// points.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Rep {
    /// Days since the previous review of this card. Zero for the first.
    pub elapsed_days: f64,
    /// What the user pressed.
    pub grade: Grade,
}

/// One card's review history, oldest first.
#[derive(Clone, PartialEq, Debug, Default)]
pub struct Trace {
    /// Every review, in the order they happened.
    pub reps: Vec<Rep>,
}

impl Trace {
    /// How many of these reviews the model can be scored against.
    ///
    /// One fewer than the number of reviews: the first has nothing before it,
    /// so there was no prediction to be wrong about.
    pub fn scorable(&self) -> usize {
        self.reps.len().saturating_sub(1)
    }
}

/// How much work a full-weight fit is allowed to do.
///
/// Counted in steps and rounds, never in milliseconds, for exactly the reason
/// [`Budget`] is - see its documentation. Total model evaluations are
/// [`Effort::evaluations`] and nothing about the answer depends on how fast the
/// machine is.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Effort {
    /// Candidate values tried per weight per round.
    pub steps: u32,
    /// How many times the whole weight set is swept.
    ///
    /// Each round searches a window half as wide as the last, centred on the
    /// value the previous round chose. Round one is a coarse pass over the
    /// whole legal range; round four resolves to about an eighth of it.
    pub rounds: u32,
}

impl Default for Effort {
    /// Twelve candidates, four rounds: 1,008 evaluations, which resolves every
    /// weight to roughly 1% of its range and costs a few hundred milliseconds
    /// on the largest history this core will hold.
    fn default() -> Self {
        Self { steps: 12, rounds: 4 }
    }
}

impl Effort {
    /// Exactly how many times the model will be replayed over the training
    /// slice. Linear in both fields, so a caller can trade precision for time
    /// with no surprises.
    pub fn evaluations(&self) -> u64 {
        u64::from(self.steps) * u64::from(self.rounds) * TRAINABLE.len() as u64
    }
}

/// The result of fitting the whole weight set to one person.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct FitAll {
    /// The fitted weights.
    pub w: [f64; 21],
    /// Reviews the fit was scored against - excludes the first review of each
    /// card, which nothing predicted.
    pub samples: usize,
    /// How many cards contributed a chain.
    pub cards: usize,
    /// Mean log-loss on the **held-out** slice at the fitted weights.
    pub loss: f64,
    /// Mean log-loss on the same held-out slice at the population default.
    pub baseline: f64,
    /// Mean log-loss on the slice the fit actually trained on.
    ///
    /// Reported so the gap between this and [`FitAll::loss`] is visible. A fit
    /// that is much better on what it trained on than on what it did not has
    /// learned that reader's accidents, and the gate below rejected it - but
    /// the number is worth being able to look at rather than inferring from a
    /// refusal.
    pub train_loss: f64,
}

impl FitAll {
    /// How much better the fit is than the population average, as a share of
    /// the baseline loss, measured on reviews the fit never saw.
    pub fn improvement(&self) -> f64 {
        if self.baseline <= 0.0 {
            return 0.0;
        }
        ((self.baseline - self.loss) / self.baseline).max(0.0)
    }
}

/// The range each weight is searched over.
///
/// These are the bounds the reference implementation clips its optimiser to.
/// They are not decoration: `w[9]` is an exponent on stability and a negative
/// one inverts the spacing effect, `w[4]` below 1.0 puts initial difficulty
/// outside the scale it is measured on, and several of the exponentials
/// overflow to infinity within a few units of their legal top. A thin, unlucky
/// history left unbounded will happily produce any of those, and the resulting
/// schedule looks fine until somebody's intervals are measured in centuries.
const WEIGHT_BOUNDS: [(f64, f64); 21] = [
    (0.001, 100.0), // w0..w3: initial stability per grade
    (0.001, 100.0),
    (0.001, 100.0),
    (0.001, 100.0),
    (1.0, 10.0),                // w4: initial difficulty intercept
    (0.001, 4.0),               // w5: initial difficulty curvature
    (0.001, 4.0),               // w6: difficulty step per grade
    (0.001, 0.75),              // w7: mean reversion strength
    (0.0, 4.5),                 // w8: stability gain scale
    (0.0, 0.8),                 // w9: diminishing return on stability
    (0.001, 3.5),               // w10: spacing-effect strength
    (0.001, 5.0),               // w11: post-lapse recovery scale
    (0.001, 0.25),              // w12: post-lapse difficulty penalty
    (0.001, 0.9),               // w13: post-lapse stability exponent
    (0.0, 4.0),                 // w14: post-lapse retrievability term
    (0.0, 1.0),                 // w15: hard penalty
    (1.0, 6.0),                 // w16: easy bonus
    (0.0, 2.0),                 // w17: same-day gain scale
    (0.0, 2.0),                 // w18: same-day grade offset
    (0.0, 0.8),                 // w19: same-day damping by stability
    (W20_RANGE.0, W20_RANGE.1), // w20: curve shape
];

/// Which weights the fitter moves, and in what order.
///
/// All twenty-one, swept low to high. The order is fixed rather than sorted by
/// sensitivity because coordinate descent's answer depends on it, and a fixed
/// order is the same on every device (I-24) where a data-dependent one is not.
const TRAINABLE: [usize; 21] =
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20];

/// One trace in every this many is held out and never trained on.
///
/// Four means a quarter held out, which is the usual trade: enough validation
/// to catch a fit that has learned the training slice's accidents, not so much
/// that the training slice stops being representative. Chosen by position in a
/// list sorted by card id, so the split is identical on every device.
const VALIDATION_EVERY: usize = 4;

/// Scorable reviews needed before a full-weight fit is attempted.
///
/// The published guidance for optimising the whole FSRS weight set is around a
/// thousand reviews; below a few hundred the optimiser is describing which
/// cards happened to come up. This is the floor at which it is worth *trying* -
/// the held-out gate below is what decides whether the attempt is kept.
pub const FIT_ALL_MINIMUM: usize = 400;

/// Cards needed before a full-weight fit is attempted.
///
/// Four hundred reviews spread over five cards is one fortnight with five
/// cards, not a memory. Twenty weights fitted to that would be twenty numbers
/// describing those five items.
pub const FIT_ALL_CARDS: usize = 40;

/// How much better than the population default a full fit must be, on reviews
/// it never saw, before it is allowed to change anybody's schedule.
///
/// One percent. Below that the difference is inside the noise of *which*
/// quarter of the cards landed in the validation slice, and a schedule change
/// cannot be undone - you cannot un-forget somebody's cards. A fit that clears
/// the floor and not the margin returns `None` and the population default
/// stands, which is the correct outcome and a common one.
pub const FIT_ALL_MARGIN: f64 = 0.01;

/// Model constants.
///
/// Held in a struct rather than as globals so a future per-user fit is a value
/// change rather than a rewrite - optimising these against a user's own review
/// history is the natural next step once there is enough data.
///
/// Not persisted in the op log. It is derived configuration, so changing a
/// weight needs no migration: rebuilding the projections is enough.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct Params {
    /// The twenty-one fitted weights. See [`DEFAULT_WEIGHTS`].
    pub w: [f64; 21],
    /// Recall probability to schedule for. Higher means more reviews and
    /// better retention; 0.9 is the standard trade.
    pub desired_retention: f64,
    /// Ceiling on any interval, in days. Keeps a well-known card from
    /// disappearing for a decade.
    pub maximum_interval: f64,
}

/// Stability is clamped to this range at every step, matching `fsrs-rs`.
///
/// The floor stops a run of lapses collapsing an interval to zero and putting a
/// card into an infinite loop; the ceiling is a hundred years, past which the
/// power function stops being meaningful anyway.
const STABILITY_RANGE: (f64, f64) = (0.001, 36_500.0);

/// Difficulty is clamped to this range at every step.
const DIFFICULTY_RANGE: (f64, f64) = (1.0, 10.0);

/// Below this many days elapsed, a review is treated as same-day.
///
/// **A deliberate divergence, and the only one in this module.** Anki computes
/// elapsed time in whole days against the user's configured day-cutoff, so
/// "same day" means `delta_t == 0`. We have no day-cutoff - the op log stores
/// real timestamps - so we use "less than twenty-four hours since the last
/// review" instead.
///
/// It disagrees with Anki only for a review that crosses a cutoff within a day
/// (study at 23:00, review at 01:00). Inventing a cutoff we do not have would
/// disagree in more cases, not fewer. See `docs/known-traps.md`.
const SAME_DAY_DAYS: f64 = 1.0;

impl Default for Params {
    fn default() -> Self {
        Self { w: DEFAULT_WEIGHTS, desired_retention: 0.9, maximum_interval: STABILITY_RANGE.1 }
    }
}

impl Params {
    /// Exponent of the forgetting curve.
    ///
    /// Negative. FSRS-5 and earlier fixed this at -0.5; FSRS-6 fits it, which is
    /// what lets one person's memory decay visibly flatter than another's.
    pub fn decay(&self) -> f64 {
        -self.w[20]
    }

    /// Fits the shape of the forgetting curve to one person's own history.
    ///
    /// This is the model that gets better with use, and it is the honest
    /// meaning of that phrase: no prompt, no inference, no model call - just
    /// the parameter FSRS-6 added *because it varies between people*, chosen to
    /// minimise how surprised the model is by what this person actually did.
    ///
    /// A flatter curve means longer intervals for the same retention, which the
    /// user feels as **fewer reviews for the same result**. A steeper one means
    /// the opposite, and someone whose memory really is steeper has been quietly
    /// under-served by the population average their whole time here.
    ///
    /// Grid search rather than gradient descent. One parameter over a bounded
    /// range does not need calculus, and a grid is exactly reproducible on every
    /// device, which gradient descent with a convergence test is not.
    ///
    /// Returns `None` when there is not enough history to beat guessing - see
    /// [`FIT_MINIMUM`]. Silence is the right answer to a thin log.
    pub fn fit_shape(&self, observations: &[Recalled], budget: Budget) -> Option<Fitted> {
        if observations.len() < FIT_MINIMUM || budget.steps < 2 {
            return None;
        }

        let loss_at = |w20: f64| -> f64 {
            let mut candidate = *self;
            candidate.w[20] = w20;

            let total: f64 = observations
                .iter()
                .map(|seen| {
                    let predicted = candidate
                        .retrievability(seen.elapsed_days, seen.stability)
                        // Never 0 or 1: a confident wrong answer would be an
                        // infinite loss and one unlucky review would dominate
                        // the whole fit.
                        .clamp(1e-6, 1.0 - 1e-6);

                    if seen.remembered {
                        -predicted.ln()
                    } else {
                        -(1.0 - predicted).ln()
                    }
                })
                .sum();

            total / observations.len() as f64
        };

        let (low, high) = W20_RANGE;
        let span = high - low;
        let steps = budget.steps;

        let mut best = (low, loss_at(low));
        for step in 1..steps {
            let w20 = low + span * f64::from(step) / f64::from(steps - 1);
            let loss = loss_at(w20);
            // Strictly better, so a tie keeps the lower value and the search is
            // reproducible rather than dependent on iteration order.
            if loss < best.1 {
                best = (w20, loss);
            }
        }

        let mut fitted = *self;
        fitted.w[20] = best.0;

        Some(Fitted {
            w20: best.0,
            decay: fitted.decay(),
            samples: observations.len(),
            loss: best.1,
            baseline: loss_at(DEFAULT_WEIGHTS[20]),
        })
    }

    /// This person's parameters, with the fitted curve shape in place.
    pub fn with_shape(mut self, fitted: Fitted) -> Self {
        self.w[20] = fitted.w20;
        self
    }

    /// Mean log-loss of these weights over a set of review chains.
    ///
    /// Replays each card from its first review under *these* parameters and
    /// asks, at every review after the first, how surprised the model was by
    /// what happened. The first review of a card scores nothing: there was no
    /// prior state, so there was no prediction to be wrong about.
    ///
    /// Returns `None` when there is nothing scorable, which is not the same as
    /// a loss of zero and must not be silently treated as one.
    pub fn loss_over(&self, traces: &[&Trace]) -> Option<f64> {
        let mut total = 0.0;
        let mut scored = 0usize;

        for trace in traces {
            let mut state: Option<MemoryState> = None;

            for rep in &trace.reps {
                match state {
                    None => state = Some(self.initial_state(rep.grade)),
                    Some(memory) => {
                        let predicted = self
                            .retrievability(rep.elapsed_days, memory.stability)
                            // Never 0 or 1: a confident wrong answer would cost
                            // infinity and one unlucky review would decide the
                            // whole fit.
                            .clamp(1e-6, 1.0 - 1e-6);

                        total += if rep.grade.is_lapse() {
                            -(1.0 - predicted).ln()
                        } else {
                            -predicted.ln()
                        };
                        scored += 1;

                        state = Some(self.next_state(memory, rep.elapsed_days, rep.grade));
                    }
                }
            }
        }

        (scored > 0).then(|| total / scored as f64)
    }

    /// Fits **all twenty-one weights** to one person's own review history.
    ///
    /// [`Params::fit_shape`] fits the one weight FSRS-6 added because it varies
    /// between people. This fits the rest: how fast stability grows, how much a
    /// lapse costs, how quickly difficulty reverts, how much a card gains from
    /// being retrieved late. Those are the parameters that decide *when* every
    /// card comes back, and until now every reader in this system was scheduled
    /// by the population average of somebody else's memory.
    ///
    /// # Why coordinate descent over a grid, and not gradient descent
    ///
    /// The same reason [`Params::fit_shape`] uses a grid, and it matters more
    /// here, not less. Two devices given the same log and the same [`Effort`]
    /// must reach identical weights (I-24), and gradient descent has a learning
    /// rate, an initialisation and a convergence test - three places for
    /// wasm32 and native to disagree in the last bits of a float and then
    /// diverge. A grid has none. It is also *checkable*: every value tried is a
    /// value a person could write down.
    ///
    /// Each round searches a window half as wide as the last, centred on what
    /// the previous round chose, so a fixed budget buys exponential precision
    /// rather than linear. Each coordinate starts its search from the value it
    /// already holds, so **a round can never make training loss worse.**
    ///
    /// # The gate
    ///
    /// A quarter of the chains are held out and never trained on
    /// ([`VALIDATION_EVERY`]). The fit is kept only if it beats the population
    /// default on *those*, by [`FIT_ALL_MARGIN`]. A fit that has memorised the
    /// training slice's accidents looks excellent on it and no better than the
    /// default on the rest, which is exactly what the gate catches.
    ///
    /// Returns `None` when the history is too thin ([`FIT_ALL_MINIMUM`],
    /// [`FIT_ALL_CARDS`]), when there is nothing held out to check against, or
    /// when the fit did not earn its place. **Silence is the common answer and
    /// the right one** - see invariant I-29.
    pub fn fit_all(&self, traces: &[Trace], effort: Effort) -> Option<FitAll> {
        if effort.steps < 2 || effort.rounds == 0 {
            return None;
        }

        let scorable: usize = traces.iter().map(Trace::scorable).sum();
        if scorable < FIT_ALL_MINIMUM || traces.len() < FIT_ALL_CARDS {
            return None;
        }

        // Positional split over a list the caller sorted by card id, so the
        // same log produces the same slices on every device.
        let mut train: Vec<&Trace> = Vec::new();
        let mut check: Vec<&Trace> = Vec::new();
        for (index, trace) in traces.iter().enumerate() {
            if index % VALIDATION_EVERY == VALIDATION_EVERY - 1 {
                check.push(trace);
            } else {
                train.push(trace);
            }
        }

        // Both slices have to be able to say something. A log of forty cards
        // where every held-out one had a single review has nothing to check.
        let mut candidate = *self;
        let mut best_train = candidate.loss_over(&train)?;
        let default = Params { w: DEFAULT_WEIGHTS, ..*self };
        let baseline = default.loss_over(&check)?;

        for round in 0..effort.rounds {
            // Halves every round: round 0 sweeps the whole legal range, round 3
            // resolves to an eighth of it around wherever round 2 landed.
            let shrink = 0.5f64.powi(round as i32);

            for &index in &TRAINABLE {
                let (floor, ceiling) = WEIGHT_BOUNDS[index];
                let half = (ceiling - floor) * shrink / 2.0;
                let held = candidate.w[index];
                let low = (held - half).max(floor);
                let high = (held + half).min(ceiling);
                if high <= low {
                    continue;
                }

                // Seeded with the value already held, so the sweep is a search
                // for an improvement and never a chance to regress.
                let mut best = (held, best_train);

                for step in 0..effort.steps {
                    let value =
                        low + (high - low) * f64::from(step) / f64::from(effort.steps - 1);
                    candidate.w[index] = value;

                    let Some(loss) = candidate.loss_over(&train) else {
                        continue;
                    };

                    // Strictly better, so a tie keeps the incumbent and the
                    // search is reproducible rather than order-dependent.
                    if loss < best.1 {
                        best = (value, loss);
                    }
                }

                candidate.w[index] = best.0;
                best_train = best.1;
            }
        }

        let loss = candidate.loss_over(&check)?;

        // The floor a fit must clear, and the whole reason this is safe to
        // ship: the worst case is that nothing happens.
        if baseline <= 0.0 || (baseline - loss) / baseline < FIT_ALL_MARGIN {
            return None;
        }

        Some(FitAll {
            w: candidate.w,
            samples: scorable,
            cards: traces.len(),
            loss,
            baseline,
            train_loss: best_train,
        })
    }

    /// This person's parameters, with the whole fitted weight set in place.
    ///
    /// `desired_retention` and `maximum_interval` are policy rather than model
    /// and are deliberately left alone: they are what the *reader* asked for,
    /// not what their memory does.
    pub fn with_weights(mut self, fitted: FitAll) -> Self {
        self.w = fitted.w;
        self
    }

    /// Scales elapsed time against stability so that `R = 0.9` exactly when
    /// `elapsed == stability` - which is the definition of stability, and so
    /// must hold for every value of [`Params::decay`].
    pub fn factor(&self) -> f64 {
        (0.9f64.ln() / self.decay()).exp() - 1.0
    }

    /// Probability of recalling an item now.
    ///
    /// `elapsed_days` is time since the last review. Returns 1.0 for a review
    /// happening immediately, decaying towards zero.
    pub fn retrievability(&self, elapsed_days: f64, stability: f64) -> f64 {
        if stability <= 0.0 {
            return 0.0;
        }
        let elapsed = elapsed_days.max(0.0);
        (elapsed / stability * self.factor() + 1.0).powf(self.decay())
    }

    /// Days until this stability decays to an arbitrary recall probability.
    ///
    /// The inverse of [`Params::retrievability`]. Unclamped, and useful in its
    /// own right: "when does this fall to 70%" is the question the decay view
    /// asks, and it is not the same question as "when should this be reviewed".
    pub fn days_until(&self, stability: f64, retention: f64) -> f64 {
        stability / self.factor() * (retention.powf(1.0 / self.decay()) - 1.0)
    }

    /// How many days until this stability decays to
    /// [`Params::desired_retention`], as a schedulable interval.
    ///
    /// Clamped to at least one day, because an interval shorter than that is a
    /// same-day review and belongs to a different part of the interface, and to
    /// [`Params::maximum_interval`] at the top.
    pub fn interval(&self, stability: f64) -> f64 {
        self.days_until(stability, self.desired_retention).clamp(1.0, self.maximum_interval)
    }

    /// The state of a card being seen for the first time.
    pub fn initial_state(&self, grade: Grade) -> MemoryState {
        MemoryState {
            stability: self.w[grade as usize - 1].clamp(STABILITY_RANGE.0, STABILITY_RANGE.1),
            difficulty: self
                .initial_difficulty(grade)
                .clamp(DIFFICULTY_RANGE.0, DIFFICULTY_RANGE.1),
        }
    }

    /// The state after reviewing a card that already has history.
    ///
    /// `elapsed_days` is the time since its previous review.
    ///
    /// Three separate formulas meet here, and picking the wrong one is the
    /// difference between a working scheduler and a plausible-looking one:
    ///
    /// - **Same day** ([`SAME_DAY_DAYS`]) uses the short-term formula, whatever
    ///   the grade. The long-term formula cannot be used here: at zero elapsed
    ///   time retrievability is 1, the spacing term `e^(w10 * (1 - R)) - 1`
    ///   collapses to zero, and stability comes out unchanged - so relearning a
    ///   card you just failed would teach the model nothing.
    /// - **A lapse** after a real gap shrinks stability.
    /// - **A recall** after a real gap grows it, by more the longer the gap.
    pub fn next_state(
        &self,
        current: MemoryState,
        elapsed_days: f64,
        grade: Grade,
    ) -> MemoryState {
        let stability = current.stability.clamp(STABILITY_RANGE.0, STABILITY_RANGE.1);
        let difficulty = current.difficulty.clamp(DIFFICULTY_RANGE.0, DIFFICULTY_RANGE.1);
        let retrievability = self.retrievability(elapsed_days, stability);

        let next = if elapsed_days < SAME_DAY_DAYS {
            self.stability_short_term(stability, grade)
        } else if grade.is_lapse() {
            self.stability_after_failure(stability, difficulty, retrievability)
        } else {
            self.stability_after_success(stability, difficulty, retrievability, grade)
        };

        MemoryState {
            stability: next.clamp(STABILITY_RANGE.0, STABILITY_RANGE.1),
            difficulty: self.next_difficulty(difficulty, grade),
        }
    }

    /// `D0(G)`. Deliberately unclamped.
    ///
    /// Callers clamp; [`Params::next_difficulty`] must not, because mean
    /// reversion pulls towards the raw `D0(Easy)`, and with the fitted defaults
    /// that value is **negative** (about -4.8). Clamping it to 1.0 first would
    /// weaken the reversion and silently change every difficulty in the system.
    fn initial_difficulty(&self, grade: Grade) -> f64 {
        self.w[4] - (self.w[5] * (grade.as_f64() - 1.0)).exp() + 1.0
    }

    fn next_difficulty(&self, current: f64, grade: Grade) -> f64 {
        // Linear damping: a change matters less the closer difficulty already
        // is to the hard end of the range.
        let delta = -self.w[6] * (grade.as_f64() - 3.0);
        let damped = current + (10.0 - current) * delta / 9.0;

        // Mean reversion pulls difficulty back towards the "easy first review"
        // baseline, so one bad day does not permanently mark a card as hard.
        let reverted = self.w[7] * (self.initial_difficulty(Grade::Easy) - damped) + damped;

        reverted.clamp(DIFFICULTY_RANGE.0, DIFFICULTY_RANGE.1)
    }

    fn stability_after_success(
        &self,
        stability: f64,
        difficulty: f64,
        retrievability: f64,
        grade: Grade,
    ) -> f64 {
        let hard_penalty = if grade == Grade::Hard { self.w[15] } else { 1.0 };
        let easy_bonus = if grade == Grade::Easy { self.w[16] } else { 1.0 };

        // The lower the retrievability at review time, the more the memory
        // gains from being retrieved - the spacing effect, made explicit.
        let gain = self.w[8].exp()
            * (11.0 - difficulty)
            * stability.powf(-self.w[9])
            * (((1.0 - retrievability) * self.w[10]).exp() - 1.0)
            * hard_penalty
            * easy_bonus;

        stability * (gain + 1.0)
    }

    fn stability_after_failure(
        &self,
        stability: f64,
        difficulty: f64,
        retrievability: f64,
    ) -> f64 {
        let recovered = self.w[11]
            * difficulty.powf(-self.w[12])
            * ((stability + 1.0).powf(self.w[13]) - 1.0)
            * ((1.0 - retrievability) * self.w[14]).exp();

        // A lapse must lose ground. Not `min(stability)` - the ceiling is
        // strictly below it, so forgetting always costs something even when the
        // formula above returns an optimistic number.
        let ceiling = stability / (self.w[17] * self.w[18]).exp();
        recovered.min(ceiling)
    }

    /// Reviews inside one sitting, where elapsed time carries no information.
    ///
    /// The grade is all there is to go on, so the model uses it directly rather
    /// than through the forgetting curve. `w[19]` damps the effect for cards
    /// that are already stable: drilling something you know well in the same
    /// session should not convince the model you have learned it.
    fn stability_short_term(&self, stability: f64, grade: Grade) -> f64 {
        let increase = (self.w[17] * (grade.as_f64() - 3.0 + self.w[18])).exp()
            * stability.powf(-self.w[19]);

        // Anything short of a lapse may not lose ground within a session.
        let increase = if grade >= Grade::Hard { increase.max(1.0) } else { increase };

        stability * increase
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn params() -> Params {
        Params::default()
    }

    /// A synthetic history from somebody whose memory really has `truth` shaped
    /// decay, generated deterministically so the fit has a right answer to find.
    ///
    /// Outcomes are assigned by comparing the true retrievability against an
    /// even sweep rather than against random numbers: a seeded RNG would still
    /// be a source of nondeterminism to reason about, and a sweep gives exactly
    /// the expected pass rate at every point on the curve.
    fn history(truth: f64, count: usize) -> Vec<Recalled> {
        const BUCKETS: usize = 30;

        let mut real = Params::default();
        real.w[20] = truth;

        // Each bucket is one point on the curve, repeated, with exactly the
        // share remembered that the true curve predicts there.
        //
        // Not a seeded RNG, and not a modular "sweep" either: the first is one
        // more source of nondeterminism to reason about, and the second makes
        // the roll correlate with the curve position, which biases the fit
        // towards whatever the correlation happens to encode. This is the only
        // version with no hidden structure in it.
        let per_bucket = count.div_ceil(BUCKETS).max(1);
        let mut out = Vec::with_capacity(BUCKETS * per_bucket);

        for bucket in 0..BUCKETS {
            let stability = 1.0 + bucket as f64;
            // Retrievability depends only on elapsed/stability, so the ratio is
            // what has to vary. Sweeping it across the whole useful range gives
            // the fit thirty genuinely different points on the curve rather
            // than the same few repeated.
            let elapsed = stability * (0.1 + 0.1 * bucket as f64);
            let remembered =
                (real.retrievability(elapsed, stability) * per_bucket as f64).round() as usize;

            for n in 0..per_bucket {
                out.push(Recalled {
                    stability,
                    elapsed_days: elapsed,
                    remembered: n < remembered,
                });
            }
        }

        out.truncate(count);
        out
    }

    #[test]
    fn a_fit_finds_the_curve_the_history_was_generated_from() {
        // The claim the whole per-user model rests on: given somebody whose
        // memory decays flatter than average, the fit says so.
        let flat = history(0.7, 1_500);
        let fitted = params().fit_shape(&flat, Budget::default()).expect("enough history");

        assert!(
            (fitted.w20 - 0.7).abs() < 0.1,
            "fitted {} from a history generated at 0.7",
            fitted.w20
        );
        assert!(fitted.decay < 0.0, "decay is negative by construction");
        assert!(
            fitted.loss <= fitted.baseline,
            "a fit that is worse than the default is not a fit: {} vs {}",
            fitted.loss,
            fitted.baseline
        );

        // And the other direction, so the test cannot pass by always guessing
        // the same number.
        let steep = history(0.2, 1_500);
        let fitted = params().fit_shape(&steep, Budget::default()).expect("enough history");
        assert!((fitted.w20 - 0.2).abs() < 0.1, "fitted {} from 0.2", fitted.w20);
    }

    #[test]
    fn a_thin_history_is_refused_rather_than_guessed() {
        // Below the minimum the fit would be describing a fortnight's luck, and
        // a confident wrong curve is worse than the population average.
        let thin = history(0.7, FIT_MINIMUM - 1);
        assert!(params().fit_shape(&thin, Budget::default()).is_none());

        let enough = history(0.7, FIT_MINIMUM);
        assert!(params().fit_shape(&enough, Budget::default()).is_some());
    }

    #[test]
    fn a_fit_is_identical_on_every_device_given_the_same_budget() {
        // I-9 in miniature. The budget is in steps, never milliseconds, exactly
        // so that a slow phone and a fast desktop reach the same number - a
        // time-boxed optimiser would quietly give two devices two schedules.
        let observations = history(0.55, 900);

        let once = params().fit_shape(&observations, Budget { steps: 64 }).expect("fits");
        let twice = params().fit_shape(&observations, Budget { steps: 64 }).expect("fits");
        assert_eq!(once, twice);

        // Spending more finds the same optimum, not a different one.
        //
        // Deliberately not asserted as "finer is strictly better". Two grids
        // over the same range do not nest unless their step counts divide, so a
        // coarse grid can straddle the minimum slightly more luckily than a fine
        // one - here by five parts in ten billion. What matters is that the
        // budget changes how precisely the answer is found and never *which*
        // answer, and agreeing to six decimal places on a log-loss is that.
        let finer = params().fit_shape(&observations, Budget { steps: 512 }).expect("fits");
        assert!(
            (finer.loss - once.loss).abs() < 1e-6,
            "budgets should find the same optimum: {} vs {}",
            finer.loss,
            once.loss
        );
        assert!((finer.w20 - once.w20).abs() < 0.02);
    }

    #[test]
    fn fitting_changes_the_intervals_a_user_actually_gets() {
        // The point of all of it: a flatter curve waits longer for the same
        // retention, which is what a user feels as fewer reviews.
        //
        // Measured at 80% rather than the default 90%, and that is not a detail
        // - at exactly 90% the interval *is* the stability by definition, for
        // every curve shape, because that is what `factor()` guarantees. A test
        // written at 0.9 would compare two identical numbers and pass forever
        // no matter how badly the fit was broken.
        let flat = params().fit_shape(&history(0.15, 1_500), Budget::default()).expect("fits");
        let steep = params().fit_shape(&history(0.7, 1_500), Budget::default()).expect("fits");

        assert!(flat.w20 < steep.w20, "smaller w20 is the flatter curve");

        let flat_wait = params().with_shape(flat).days_until(10.0, 0.8);
        let steep_wait = params().with_shape(steep).days_until(10.0, 0.8);

        assert!(
            flat_wait > steep_wait,
            "flatter memory should wait longer: {flat_wait} vs {steep_wait}"
        );

        // And both still agree about the definition of stability itself.
        for fitted in [flat, steep] {
            let at_stability = params().with_shape(fitted).days_until(10.0, 0.9);
            assert!((at_stability - 10.0).abs() < 1e-9);
        }
    }

    #[test]
    fn a_fitted_curve_still_pins_retrievability_at_the_definition_of_stability() {
        // R = 0.9 exactly when elapsed == stability, for *every* curve shape.
        // `factor()` exists to keep that true, and a fit is precisely where a
        // broken `factor` would start telling lies.
        for w20 in [0.1, 0.3, 0.5, 0.8] {
            let mut fitted = params();
            fitted.w[20] = w20;
            let recall = fitted.retrievability(10.0, 10.0);
            assert!((recall - 0.9).abs() < 1e-9, "w20 {w20} gave {recall}");
        }
    }

    /// The FSRS-5 parameter set `fsrs-rs` uses in its own regression tests,
    /// carried forward to 21 weights exactly as its `check_and_fill_parameters`
    /// does: `w[19] = 0` (no damping of same-day gains) and `w[20] = 0.5` (the
    /// fixed decay every version before FSRS-6 used).
    ///
    /// Worth having for two reasons. It gives the vectors below a **second,
    /// differently-shaped curve** to run through every formula, so a weight
    /// index that happens to look right under one set has to be right under
    /// both. And it demonstrates the generalisation is real: with these values
    /// this module *is* FSRS-5, which is what a stored per-user fit from an
    /// older build would need.
    const FSRS5_WEIGHTS: [f64; 21] = [
        0.684_542_2,
        1.679_082_5,
        4.734_942_4,
        10.042_885,
        7.441_023_3,
        0.642_197_97,
        1.071_918,
        0.002_519_525_4,
        1.432_437,
        0.1544,
        0.869_276_6,
        2.069_675_2,
        0.0953,
        0.2975,
        2.469_124_8,
        0.195_420_35,
        3.201_072,
        0.180_462_61,
        0.121_442_534,
        0.0,
        0.5,
    ];

    fn fsrs5() -> Params {
        Params { w: FSRS5_WEIGHTS, ..Params::default() }
    }

    /// Replays a review history the way the knowledge projection does.
    fn replay(p: &Params, history: &[(Grade, f64)]) -> MemoryState {
        let mut steps = history.iter();
        let (first, _) = *steps.next().expect("a history needs a first review");
        let mut state = p.initial_state(first);
        for &(grade, elapsed) in steps {
            state = p.next_state(state, elapsed, grade);
        }
        state
    }

    fn close(actual: f64, expected: f64, what: &str) {
        // The reference implementation is f32; these expectations carry about
        // seven significant digits and accumulate f32 rounding across the chain.
        // A relative 1e-4 is tight enough to catch any transcription error and
        // loose enough not to fail on precision we deliberately do not share.
        let tolerance = expected.abs() * 1e-4;
        assert!(
            (actual - expected).abs() <= tolerance,
            "{what}: expected {expected}, got {actual} (tolerance {tolerance})"
        );
    }

    /// Numbers published in `fsrs-rs`'s own test suite.
    ///
    /// These are the tests that close invariant I-11. Everything else in this
    /// file checks that the model behaves sensibly; only these check that it is
    /// the *right* model. A transcription slip anywhere - a swapped weight
    /// index, a missing `+ 1`, the wrong branch for same-day reviews - moves
    /// these numbers and nothing else.
    mod reference_vectors {
        use super::*;

        #[test]
        fn the_default_weights_are_the_published_ones() {
            assert_eq!(DEFAULT_WEIGHTS.len(), 21, "FSRS-6 has 21 weights");
            assert_eq!(DEFAULT_WEIGHTS[20], 0.1542, "w20 is the fitted decay");
            assert_eq!(FSRS_VERSION, 6);
        }

        #[test]
        fn decay_and_factor_match_the_reference() {
            let p = params();
            close(p.decay(), -0.1542, "decay");
            // exp(ln(0.9) / -0.1542) - 1
            close(p.factor(), 0.980_378_9, "factor");
        }

        #[test]
        fn memory_state_after_a_lapse_and_five_recalls() {
            // fsrs-rs `test_memory_state`: ratings [1,3,3,3,3,3] at elapsed
            // [0,0,1,3,8,21]. Exercises every branch: initial, same-day,
            // and four long-term recalls.
            let state = replay(
                &params(),
                &[
                    (Grade::Again, 0.0),
                    (Grade::Good, 0.0),
                    (Grade::Good, 1.0),
                    (Grade::Good, 3.0),
                    (Grade::Good, 8.0),
                    (Grade::Good, 21.0),
                ],
            );
            close(state.stability, 53.626_91, "stability");
            close(state.difficulty, 6.357_486_7, "difficulty");
        }

        #[test]
        fn memory_state_without_the_short_term_weights() {
            // The same history with w17..=w19 zeroed. fsrs-rs expects a
            // *different* stability, which is the proof the same-day branch is
            // load-bearing rather than decorative.
            let mut p = params();
            p.w[17] = 0.0;
            p.w[18] = 0.0;
            p.w[19] = 0.0;

            let state = replay(
                &p,
                &[
                    (Grade::Again, 0.0),
                    (Grade::Good, 0.0),
                    (Grade::Good, 1.0),
                    (Grade::Good, 3.0),
                    (Grade::Good, 8.0),
                    (Grade::Good, 21.0),
                ],
            );
            close(state.stability, 53.335_106, "stability");
            close(state.difficulty, 6.357_486_7, "difficulty");
        }

        #[test]
        fn every_grade_from_one_state_matches() {
            // fsrs-rs `test_next_states`: after [1,3,3,3] at [0,1,3,8], grade
            // each of the four options at 21 days elapsed.
            //
            // Runs on FSRS5_WEIGHTS because that test does - it builds its FSRS
            // from the test-local `PARAMETERS`, not from the defaults. Reading
            // the expected numbers without checking which parameter set produced
            // them is an easy and completely silent way to "verify" against the
            // wrong oracle.
            let p = fsrs5();
            let state = replay(
                &p,
                &[
                    (Grade::Again, 0.0),
                    (Grade::Good, 1.0),
                    (Grade::Good, 3.0),
                    (Grade::Good, 8.0),
                ],
            );

            let expected = [
                (Grade::Again, 2.969_145_5, 8.000_659),
                (Grade::Hard, 17.091_452, 7.691_393_4),
                (Grade::Good, 31.722_992, 7.382_128),
                (Grade::Easy, 71.750_2, 7.072_862_6),
            ];

            for (grade, stability, difficulty) in expected {
                let next = p.next_state(state, 21.0, grade);
                close(next.stability, stability, &format!("{grade:?} stability"));
                close(next.difficulty, difficulty, &format!("{grade:?} difficulty"));
            }
        }

        #[test]
        fn a_full_history_under_fsrs5_parameters() {
            // fsrs-rs `test_memo_state`. Same formulas, a differently-shaped
            // curve: decay fixed at 0.5 and same-day damping switched off.
            let state = replay(
                &fsrs5(),
                &[
                    (Grade::Again, 0.0),
                    (Grade::Good, 1.0),
                    (Grade::Good, 3.0),
                    (Grade::Good, 8.0),
                    (Grade::Good, 21.0),
                ],
            );
            close(state.stability, 31.722_992, "stability");
            close(state.difficulty, 7.382_128, "difficulty");
        }

        #[test]
        fn one_step_from_an_arbitrary_state() {
            // The second half of `test_memo_state`. Starts from a state with no
            // history behind it, so it isolates a single application of the
            // recall formula from any accumulated drift.
            let p = fsrs5();
            let state = MemoryState { stability: 20.925_528, difficulty: 7.005_062 };
            let next = p.next_state(state, 21.0, Grade::Good);
            close(next.stability, 40.874_56, "stability");
            close(next.difficulty, 6.991_380_7, "difficulty");
        }

        #[test]
        fn intervals_match_across_the_retention_range() {
            // fsrs-rs `test_next_interval`: stability 1.0, desired retention
            // stepping 0.1 to 1.0. Uses the unclamped `days_until`, because
            // `interval` deliberately clamps and these run past a century.
            let p = params();
            let expected = [3_116_766.0, 34_793.0, 2_508.0, 387.0, 90.0, 27.0, 9.0, 3.0, 1.0];

            for (step, want) in expected.iter().enumerate() {
                let retention = (step + 1) as f64 / 10.0;
                let got = p.days_until(1.0, retention).round();
                // Rounding to whole days makes the f32/f64 gap irrelevant
                // everywhere except the two huge values, which need the
                // relative check.
                let tolerance = (want * 1e-4f64).max(1.0);
                assert!(
                    (got - want).abs() <= tolerance,
                    "retention {retention}: expected {want}, got {got}"
                );
            }
            assert_eq!(p.days_until(1.0, 1.0).round(), 0.0, "no decay, no wait");
        }
    }

    #[test]
    fn retrievability_is_one_at_zero_elapsed() {
        let p = params();
        assert!((p.retrievability(0.0, 5.0) - 1.0).abs() < 1e-12);
    }

    #[test]
    fn retrievability_is_ninety_percent_at_one_stability() {
        // The definition of stability: recall sits at 0.9 when elapsed == S.
        // Must hold for any decay, so check a fitted-flat curve too.
        for decay in [0.1542, 0.2, 0.5, 0.8] {
            let mut p = params();
            p.w[20] = decay;
            let r = p.retrievability(10.0, 10.0);
            assert!((r - 0.9).abs() < 1e-9, "decay {decay}: expected 0.9, got {r}");
        }
    }

    #[test]
    fn days_until_inverts_retrievability() {
        let p = params();
        for retention in [0.95, 0.9, 0.8, 0.7, 0.5] {
            let days = p.days_until(30.0, retention);
            let round_tripped = p.retrievability(days, 30.0);
            assert!(
                (round_tripped - retention).abs() < 1e-9,
                "{retention} round-tripped to {round_tripped}"
            );
        }
    }

    #[test]
    fn retrievability_falls_monotonically() {
        let p = params();
        let mut previous = 1.0;
        for day in 1..60 {
            let r = p.retrievability(day as f64, 10.0);
            assert!(r < previous, "retrievability rose at day {day}");
            previous = r;
        }
    }

    #[test]
    fn better_grades_produce_more_initial_stability() {
        let p = params();
        let again = p.initial_state(Grade::Again).stability;
        let hard = p.initial_state(Grade::Hard).stability;
        let good = p.initial_state(Grade::Good).stability;
        let easy = p.initial_state(Grade::Easy).stability;
        assert!(again < hard && hard < good && good < easy);
    }

    #[test]
    fn better_grades_produce_lower_initial_difficulty() {
        let p = params();
        assert!(
            p.initial_state(Grade::Easy).difficulty < p.initial_state(Grade::Again).difficulty
        );
    }

    #[test]
    fn successful_recall_grows_stability() {
        let p = params();
        let start = p.initial_state(Grade::Good);
        let after = p.next_state(start, 5.0, Grade::Good);
        assert!(
            after.stability > start.stability,
            "stability should grow: {} -> {}",
            start.stability,
            after.stability
        );
    }

    #[test]
    fn a_lapse_strictly_loses_ground() {
        // Stronger than "does not grow": forgetting has to cost something, or a
        // card can sit at the same interval forever while being failed.
        let p = params();
        let mut state = p.initial_state(Grade::Easy);
        for _ in 0..3 {
            state = p.next_state(state, 20.0, Grade::Good);
        }
        let before = state.stability;
        let after = p.next_state(state, 20.0, Grade::Again).stability;
        assert!(after < before, "lapse did not lose ground: {before} -> {after}");
    }

    #[test]
    fn a_same_day_review_moves_the_model() {
        // The hole the short-term formula fills. Under the long-term formula
        // alone, elapsed 0 means R = 1, the spacing term vanishes and stability
        // comes out exactly unchanged - so a relearn taught us nothing.
        let p = params();
        let start = p.initial_state(Grade::Again);

        let good = p.next_state(start, 0.0, Grade::Good).stability;
        assert!(good > start.stability, "same-day recall must gain: {start:?} -> {good}");

        let again = p.next_state(start, 0.0, Grade::Again).stability;
        assert!(again < start.stability, "same-day lapse must lose: {start:?} -> {again}");
    }

    #[test]
    fn same_day_grades_are_ordered() {
        let p = params();
        let start = p.initial_state(Grade::Good);
        let of = |grade| p.next_state(start, 0.0, grade).stability;
        assert!(of(Grade::Again) < of(Grade::Hard));
        assert!(of(Grade::Hard) <= of(Grade::Good));
        assert!(of(Grade::Good) < of(Grade::Easy));
    }

    #[test]
    fn drilling_a_stable_card_barely_helps() {
        // w19 damps same-day gains for cards that are already well known, so
        // cramming cannot inflate a mature card's interval.
        let p = params();
        let fresh = MemoryState { stability: 1.0, difficulty: 5.0 };
        let mature = MemoryState { stability: 200.0, difficulty: 5.0 };

        let fresh_gain = p.next_state(fresh, 0.0, Grade::Good).stability / fresh.stability;
        let mature_gain = p.next_state(mature, 0.0, Grade::Good).stability / mature.stability;

        assert!(
            mature_gain < fresh_gain,
            "mature gain {mature_gain} should be under fresh gain {fresh_gain}"
        );
    }

    #[test]
    fn difficulty_stays_in_range_under_abuse() {
        let p = params();
        let mut state = p.initial_state(Grade::Good);
        for round in 0..200 {
            let grade = if round % 2 == 0 { Grade::Again } else { Grade::Easy };
            state = p.next_state(state, 1.0, grade);
            assert!(
                (DIFFICULTY_RANGE.0..=DIFFICULTY_RANGE.1).contains(&state.difficulty),
                "difficulty escaped range at round {round}: {}",
                state.difficulty
            );
        }
    }

    #[test]
    fn stability_stays_in_range_under_abuse() {
        let p = params();
        for grade in [Grade::Again, Grade::Easy] {
            let mut state = p.initial_state(grade);
            for _ in 0..500 {
                state = p.next_state(state, 0.0, grade);
                assert!(
                    (STABILITY_RANGE.0..=STABILITY_RANGE.1).contains(&state.stability),
                    "stability escaped range: {}",
                    state.stability
                );
                assert!(state.stability.is_finite());
            }
        }
    }

    #[test]
    fn intervals_are_clamped_at_both_ends() {
        let p = params();
        assert_eq!(p.interval(0.0001), 1.0);
        assert_eq!(p.interval(f64::MAX), p.maximum_interval);
    }

    #[test]
    fn ninety_percent_retention_always_costs_exactly_one_stability() {
        // Not a coincidence to be rediscovered later: stability is *defined* as
        // the time to fall to 0.9, so `factor` is derived to make this identity
        // hold for every decay. If a refactor breaks it, `factor` is wrong.
        for decay in [0.1, 0.1542, 0.5, 0.8] {
            let mut p = params();
            p.w[20] = decay;
            let days = p.days_until(37.0, 0.9);
            assert!((days - 37.0).abs() < 1e-9, "decay {decay} gave {days}, not 37");
        }
    }

    #[test]
    fn a_flatter_curve_schedules_further_out() {
        // What w20 buys: a user whose memory decays more slowly can wait longer
        // for the same retention. Fixed-decay FSRS-5 could not express this.
        //
        // Has to be measured away from 0.9, where the identity above pins every
        // curve to the same answer regardless of shape.
        let mut steep = params();
        steep.w[20] = 0.8;
        let mut flat = params();
        flat.w[20] = 0.1;

        let (a, b) = (flat.days_until(30.0, 0.8), steep.days_until(30.0, 0.8));
        assert!(a > b, "flat {a} should exceed steep {b}");
    }

    #[test]
    fn scheduling_is_deterministic() {
        // Invariant I-4 in miniature: identical inputs, identical outputs, so
        // replaying a log twice cannot drift.
        let p = params();
        let run = || {
            let mut state = p.initial_state(Grade::Good);
            for _ in 0..25 {
                state = p.next_state(state, 3.0, Grade::Good);
            }
            state
        };
        let a = run();
        let b = run();
        assert_eq!(a.stability.to_bits(), b.stability.to_bits());
        assert_eq!(a.difficulty.to_bits(), b.difficulty.to_bits());
    }

    // ---- the full weight set ------------------------------------------------

    /// Review chains from somebody whose memory really runs on `truth`.
    ///
    /// Intervals are scheduled by the true model and then stretched or squeezed
    /// deterministically, so the chains see a spread of retrievabilities rather
    /// than the 0.9 the scheduler aims at - a history taken only at the target
    /// says nothing about the curve anywhere else, and a fit against it would
    /// be underdetermined.
    ///
    /// Outcomes come from a fixed roll compared against the true probability.
    /// No RNG: a seeded one is still one more source of nondeterminism to
    /// reason about, and the multipliers here are coprime to the modulus so the
    /// roll does not track curve position.
    /// A value in [0, 1) for one position in one card's history, with no
    /// reachable relationship to where on the forgetting curve that review
    /// happened.
    ///
    /// **This is the one place in the repository where a sweep is the wrong
    /// tool, and it took two wrong fixtures to see why.** Elsewhere - see
    /// `history` above - an even sweep beats a seeded RNG because it gives
    /// exactly the expected pass rate at every point with nothing to reason
    /// about. Here the outcome feeds back into the state, so the next
    /// retrievability is a function of the previous rolls: `index % 100` and a
    /// golden-ratio Weyl sequence are both *smooth* in the index, the model is
    /// smooth in the same index, and a twenty-one parameter fit will happily
    /// chase the generator instead of the memory. Both let `fit_all` claim a
    /// double-digit held-out "improvement" on a reader whose memory was exactly
    /// the population average, which is the precise failure this fixture exists
    /// to rule out.
    ///
    /// SplitMix64 is a finalising mixer: deterministic, identical on every
    /// platform because it is integer arithmetic on `u64`, reproducible from a
    /// fixed seed - and avalanching, so no smooth model can track it. That last
    /// property is the one that matters, and it is the one a sweep does not
    /// have.
    fn roll_at(index: usize) -> f64 {
        let mut z = (index as u64)
            .wrapping_mul(0x9E37_79B9_7F4A_7C15)
            .wrapping_add(0x2545_F491_4F6C_DD1D);
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^= z >> 31;
        // Top 53 bits: every f64 in [0, 1) with a uniform spacing.
        (z >> 11) as f64 / (1u64 << 53) as f64
    }

    fn chains(truth: &Params, cards: usize, reps: usize) -> Vec<Trace> {
        let mut out = Vec::with_capacity(cards);

        for card in 0..cards {
            // Varying the first grade varies initial stability and difficulty
            // across the deck, which is what makes w0..w7 identifiable at all.
            let first = Grade::ALL[card % Grade::ALL.len()];
            let mut trace = Trace { reps: vec![Rep { elapsed_days: 0.0, grade: first }] };
            let mut state = truth.initial_state(first);

            for rep in 1..reps {
                let slack = 0.4 + 0.2 * ((card * 7 + rep * 3) % 11) as f64;
                let elapsed = (truth.interval(state.stability) * slack).max(0.05);

                let recalled = truth.retrievability(elapsed, state.stability);
                let roll = roll_at(card * reps + rep);
                let grade = if roll < recalled { Grade::Good } else { Grade::Again };

                trace.reps.push(Rep { elapsed_days: elapsed, grade });
                state = truth.next_state(state, elapsed, grade);
            }

            out.push(trace);
        }

        out
    }

    /// A memory unlike the population average: gains stability faster, loses
    /// less to a lapse, and forgets on a flatter curve.
    fn unusual() -> Params {
        let mut truth = Params::default();
        truth.w[8] = 2.6; // more gained per successful retrieval
        truth.w[11] = 0.4; // a lapse costs less
        truth.w[16] = 3.2; // easy is worth more
        truth.w[20] = 0.42; // flatter forgetting
        truth
    }

    #[test]
    fn the_loss_scores_every_review_except_the_first() {
        // The first review of a card had nothing before it, so there was no
        // prediction to be wrong about. Counting it would score the model on
        // something it never claimed.
        let one = Trace {
            reps: vec![
                Rep { elapsed_days: 0.0, grade: Grade::Good },
                Rep { elapsed_days: 3.0, grade: Grade::Good },
            ],
        };
        assert_eq!(one.scorable(), 1);

        let alone = Trace { reps: vec![Rep { elapsed_days: 0.0, grade: Grade::Good }] };
        assert_eq!(alone.scorable(), 0);
        assert_eq!(
            params().loss_over(&[&alone]),
            None,
            "nothing to score is not a loss of zero"
        );
    }

    #[test]
    fn a_full_fit_beats_the_population_default_on_chains_it_never_saw() {
        // The claim the whole per-user model rests on, for the twenty weights
        // that were never fitted before: given somebody whose memory does not
        // work like the average, the fit says so - measured on held-out cards.
        let truth = unusual();
        let history = chains(&truth, 80, 18);

        let fitted = params()
            .fit_all(&history, Effort { steps: 8, rounds: 3 })
            .expect("eighty cards of unusual history is enough");

        assert!(
            fitted.improvement() >= FIT_ALL_MARGIN,
            "improvement {} did not clear the margin",
            fitted.improvement()
        );
        assert!(fitted.loss < fitted.baseline);
        assert_eq!(fitted.cards, 80);
    }

    #[test]
    fn a_full_fit_is_deterministic() {
        // I-24. Two devices, one log, one effort, identical weights - or the
        // same reader is scheduled differently on their phone and their laptop.
        let history = chains(&unusual(), 60, 16);
        let effort = Effort { steps: 6, rounds: 2 };

        let once = params().fit_all(&history, effort).expect("enough history");
        let twice = params().fit_all(&history, effort).expect("enough history");

        assert_eq!(once.w, twice.w);
        assert_eq!(once.loss, twice.loss);
    }

    #[test]
    fn nothing_is_fitted_before_there_is_enough_to_fit() {
        // I-29, the half a threshold gets wrong dangerously. Twenty weights
        // fitted to a fortnight are twenty coincidences.
        let thin = chains(&unusual(), 10, 6);
        assert_eq!(
            params().fit_all(&thin, Effort::default()),
            None,
            "ten cards is not a memory"
        );

        // Enough reviews, far too few cards: four hundred reviews over five
        // cards describes five items, not a person.
        let narrow = chains(&unusual(), 5, 100);
        assert!(narrow.iter().map(Trace::scorable).sum::<usize>() >= FIT_ALL_MINIMUM);
        assert_eq!(params().fit_all(&narrow, Effort::default()), None);
    }

    #[test]
    fn a_history_the_population_default_already_explains_is_left_alone() {
        // The safety property, and the reason this can ship: a reader whose
        // memory *is* average gets the average, not twenty numbers fitted to
        // their noise. `None` here means the schedule does not move.
        let ordinary = chains(&Params::default(), 80, 18);
        let fitted = params().fit_all(&ordinary, Effort { steps: 8, rounds: 3 });

        if let Some(fitted) = fitted {
            panic!(
                "fitted an average reader anyway, claiming {:.4} improvement",
                fitted.improvement()
            );
        }
    }

    #[test]
    fn a_fitted_weight_never_leaves_the_range_the_formula_is_meaningful_in() {
        let fitted = params()
            .fit_all(&chains(&unusual(), 80, 18), Effort { steps: 8, rounds: 3 })
            .expect("enough history");

        for (index, weight) in fitted.w.iter().enumerate() {
            let (floor, ceiling) = WEIGHT_BOUNDS[index];
            assert!(
                *weight >= floor && *weight <= ceiling,
                "w[{index}] = {weight} is outside {floor}..={ceiling}"
            );
            assert!(weight.is_finite(), "w[{index}] is not finite");
        }
    }

    #[test]
    fn a_full_fit_still_pins_recall_at_ninety_percent_when_elapsed_equals_stability() {
        // I-25. Stability *means* the point where recall is 90%; a fit that
        // moved it would have changed what the word denotes, and every interval
        // in the system with it.
        let fitted = params()
            .fit_all(&chains(&unusual(), 80, 18), Effort { steps: 8, rounds: 3 })
            .expect("enough history");
        let fitted = params().with_weights(fitted);

        for stability in [0.5, 1.0, 7.0, 365.0] {
            assert!((fitted.retrievability(stability, stability) - 0.9).abs() < 1e-9);
        }
    }

    #[test]
    fn a_round_can_never_make_the_training_fit_worse() {
        // Each coordinate starts its sweep from the value it already holds, so
        // more effort is always at least as good. Without that seed a coarse
        // grid can step off a good value and never step back.
        let history = chains(&unusual(), 60, 16);

        let coarse =
            params().fit_all(&history, Effort { steps: 4, rounds: 1 }).expect("enough history");
        let fine =
            params().fit_all(&history, Effort { steps: 4, rounds: 4 }).expect("enough history");

        // On the *training* slice, which is the only place the guarantee
        // holds. Held-out loss may go either way with more effort - that is
        // what overfitting is, and it is what the validation slice is for.
        assert!(
            fine.train_loss <= coarse.train_loss + 1e-9,
            "four rounds ({}) fit the training slice worse than one ({})",
            fine.train_loss,
            coarse.train_loss
        );
    }

    #[test]
    fn effort_says_exactly_how_much_work_it_will_do() {
        // Steps, never milliseconds: the caller decides when a fit is
        // affordable and the answer never depends on how fast the device is.
        assert_eq!(Effort { steps: 10, rounds: 3 }.evaluations(), 10 * 3 * 21);
    }
}
