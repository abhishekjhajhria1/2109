//! What the user knows - the projection the whole interface is drawn from.
//!
//! This is the one that matters. The constellation, the roadmap ordering, the
//! review queue and the "you are forgetting this" view are all queries against
//! this single structure. If it is right, the product is possible; if it drifts,
//! everything downstream lies.
//!
//! ## The five states
//!
//! Every concept sits at exactly one [`Temperature`], and the map paints them
//! directly:
//!
//! | State | Earned by |
//! |---|---|
//! | Unlit | nothing yet |
//! | Seen | reading or saving something about it |
//! | Encoded | writing about it in your own words |
//! | Mastered | recalling it, repeatedly, over spaced intervals |
//! | Cooling | having recalled it, and now measurably forgetting |
//!
//! Cooling is the interesting one. It is not stored anywhere - it is computed
//! from elapsed time against stability, which is why temperature is a Query and
//! not a field.

use crate::deck::DeckCard;
use crate::fsrs::{
    Budget, Effort, FitAll, Fitted, Grade, MemoryState, Params, Recalled, Rep, Trace,
};
use crate::graph::ConceptGraph;
use crate::ids::{BlockId, CardId, ConceptId};
use crate::op::{EdgeKind, Op, OpKind, TouchDepth};
use crate::projection::Projection;
use crate::time::{Now, Timestamp};
use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, BTreeSet};

/// How well a concept is known, right now.
///
/// Ordered from cold to hot, with [`Temperature::Cooling`] deliberately outside
/// that order - a cooling concept was once hot, so it is neither better nor
/// worse than `Encoded`, it is a different situation needing a different
/// response.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Temperature {
    /// Never touched. Present on the map from the first second, so the scope of
    /// what is ahead is visible on day one.
    Unlit,
    /// Read about, saved. Exposure without effort.
    Seen,
    /// Written about in the user's own words.
    Encoded,
    /// Recalled successfully and still comfortably above the retention target.
    Mastered,
    /// Recalled in the past, and now measurably slipping.
    Cooling,
}

/// Recall probability below which a previously-learned concept is cooling.
///
/// Matches the scheduler's default retention target: the moment a card becomes
/// due is the moment its concept starts to dim, so the map and the queue
/// agree. Easy days (ADR-0214) are the one exception, and a bounded one: a
/// review spread a day or two either way, or asked the day before a day off,
/// is due a little before or after its concept dims.
const COOLING_BELOW: f64 = 0.9;

/// Reviews needed before a concept can be called mastered.
///
/// One correct answer is a coin flip; three spaced ones are evidence.
const MASTERY_REPS: u32 = 3;

/// How many answer times are kept per card.
///
/// Enough for a median that survives one distracted evening, few enough that a
/// card reviewed for a decade holds a fixed amount of memory. Eight is also
/// small enough that the number moves when someone genuinely gets faster, which
/// is the whole point of measuring it.
const PACE_SAMPLES: usize = 8;

/// How much slower than usual counts as slow.
///
/// Against *this user's own* median, never a constant: a careful reader whose
/// every answer takes twelve seconds is not slow, they are careful, and a fixed
/// threshold would tell them off for their own temperament. Half again as long
/// as your normal is a difference you would notice yourself.
const SLOW_MULTIPLE: f64 = 1.5;

/// How many review outcomes are kept for fitting the forgetting curve.
///
/// Four thousand is years of serious study, costs about a hundred kilobytes,
/// and is far more than the fit needs to be stable. Bounded because a
/// projection that grows without limit is a leak with a very long fuse.
const FIT_SAMPLES: usize = 4_000;

/// How many cards keep a full review chain for the full-weight fit.
///
/// [`FIT_SAMPLES`] holds loose observations, which is all the curve *shape*
/// needs. The other twenty weights describe how a memory evolves, so they can
/// only be scored by replaying a card from its first review - which means
/// keeping chains, and a chain is a great deal more expensive than a point.
///
/// Five hundred and twelve cards at [`TRACE_REPS`] reviews each is about two
/// hundred kilobytes, and it is far more than the fit needs: the published
/// guidance asks for a thousand reviews and this holds twelve.
const TRACE_CARDS: usize = 512;

/// How many reviews of one card are kept in its chain.
///
/// The head, not the tail, and deliberately: **the early reviews are where the
/// weights are identifiable.** Stability and difficulty move fast over the
/// first few repetitions and then settle, so review forty of a mature card
/// tells the optimiser almost nothing that review four did not. Keeping the
/// head also makes recording O(1) - there is no window to slide, which is the
/// shape that turned replay quadratic once already.
const TRACE_REPS: usize = 24;

/// The middle value, or `None` for nothing.
///
/// Sorts in place. On an even count it takes the lower of the two middles
/// rather than averaging them - the result stays a number that actually
/// happened, and averaging two timings invents a third that never did.
fn median(samples: &mut [u32]) -> Option<u32> {
    if samples.is_empty() {
        return None;
    }
    samples.sort_unstable();
    Some(samples[(samples.len() - 1) / 2])
}

/// One card's history, folded from its reviews.
#[derive(Clone, PartialEq, Debug)]
pub struct CardState {
    /// What it tests.
    pub concept: ConceptId,
    /// The question to show.
    ///
    /// Kept, not discarded. A projection that knows a card is due but not what
    /// the card says can only ever build a dashboard - every surface would have
    /// to fetch the text from somewhere else, and there is nowhere else.
    pub prompt: String,
    /// The expected recall.
    pub answer: String,
    /// Where it came from, when it came from a block. Lets a review screen show
    /// the passage that taught it without a second lookup.
    pub source: Option<BlockId>,
    /// The memory model's state, once it has been reviewed at least once.
    pub memory: Option<MemoryState>,
    /// When it was last reviewed.
    pub last_review: Option<Timestamp>,
    /// How many times it has been reviewed.
    pub reps: u32,
    /// How many of those were failures.
    pub lapses: u32,
    /// Whether it is out of rotation.
    pub suspended: bool,
    /// How long the last few answers took, in milliseconds, oldest first.
    ///
    /// Bounded at [`PACE_SAMPLES`]. Speed is half of what these exams measure
    /// and the memory model does not model it at all - FSRS grades whether you
    /// recalled a thing, never how long you stared at it first.
    pub recent_ms: Vec<u32>,
}

/// A card ready to be asked, with everything a surface needs to ask it.
///
/// Assembled once rather than in four boundary calls: the review screen opens
/// on a keystroke and each crossing costs a serialisation.
#[derive(Clone, PartialEq, Debug)]
pub struct DueCard {
    /// The card.
    pub card: CardId,
    /// What it tests.
    pub concept: ConceptId,
    /// The question to show.
    pub prompt: String,
    /// The answer to reveal.
    pub answer: String,
    /// Chance of recalling it right now, 0 to 1.
    pub recall: f64,
    /// How many times it has been failed.
    pub lapses: u32,
    /// What each grade would schedule, in ascending grade order.
    pub schedule: [Scheduled; 4],
    /// Whether this is the first time it will ever be asked.
    ///
    /// A new card's `recall` is 0 and means nothing, because there is no
    /// history to predict from. A surface that drew "0% - about to be lost"
    /// over a question nobody has ever seen would be lying in the most
    /// discouraging direction available, so the flag is here rather than
    /// left to be inferred from a suspiciously round number.
    pub is_new: bool,
}

/// What one grade would do to a card.
///
/// `interval` is what the *scheduler* would choose. Whether a failed card also
/// comes back before the session ends is a queue policy and not a schedule -
/// this crate has no learning steps, and inventing a ten-minute interval here
/// would put a number in the model that the model never produced.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Scheduled {
    /// The grade.
    pub grade: Grade,
    /// Days until it would next come up.
    pub interval: f64,
    /// The memory state it would leave behind.
    pub memory: MemoryState,
}

/// A concept and how warm it is for this reader, right now.
#[derive(Clone, PartialEq, Debug)]
pub struct Lit {
    /// Which concept.
    pub concept: ConceptId,
    /// Its temperature at the instant this was asked.
    pub temperature: Temperature,
}

impl Lit {
    /// Whether this is a principle the reader does not yet hold.
    ///
    /// Deliberately the same test as [`Knowledge::missing_prerequisites`]:
    /// `Seen` is exposure without effort and `Cooling` is measurably slipping,
    /// so neither is something an explanation can safely stand on.
    pub fn is_a_gap(&self) -> bool {
        matches!(
            self.temperature,
            Temperature::Unlit | Temperature::Seen | Temperature::Cooling
        )
    }

    /// Sort key for "you have seen this before" - lower sorts first.
    ///
    /// This is *not* the how-well-known order. `Cooling` ranks second here
    /// because a concept you knew last month is highly recognisable, even
    /// though as a foundation it is unsafe (see [`Lit::is_a_gap`], where it
    /// counts as a gap). Recognition and reliability are different questions
    /// and this type answers both, separately, on purpose.
    fn recognition(&self) -> u8 {
        match self.temperature {
            Temperature::Mastered => 0,
            Temperature::Cooling => 1,
            Temperature::Encoded => 2,
            Temperature::Seen => 3,
            Temperature::Unlit => 4,
        }
    }
}

/// How one thing works, assembled against what this reader already holds.
///
/// Named for the book: principles first, then the cutaway, then the
/// cross-references that make a principle pay for itself. What the book cannot
/// do and this can is draw every principle at the reader's own temperature.
#[derive(Clone, PartialEq, Debug)]
pub struct Workings {
    /// The thing being explained.
    pub concept: ConceptId,
    /// The principles it stands on.
    pub rests_on: Vec<Lit>,
    /// The parts it is assembled from.
    pub made_of: Vec<Lit>,
    /// Examples that illustrate it.
    pub shown_by: Vec<Lit>,
    /// Other things standing on the same principles, most recognisable first.
    pub same_principles: Vec<Lit>,
    /// What this is a prerequisite for.
    ///
    /// The only section a root concept has. Without it the foundations - the
    /// pages a beginner opens first - are the emptiest in the book, which is
    /// exactly backwards: a principle is worth learning *because* of what
    /// stands on it, and that is the sentence those pages should be making.
    pub leads_to: Vec<Lit>,
    /// Principles in `rests_on` the reader does not hold yet.
    ///
    /// Not a refusal to show the page. The explanation still renders - this is
    /// what lets it say *which part will not land yet, and where to go first*,
    /// which is the honest version of a paywall on understanding.
    pub gaps: Vec<ConceptId>,
}

/// One concept's accumulated state.
#[derive(Clone, Default, PartialEq, Debug)]
pub struct ConceptState {
    /// The deepest engagement so far. Never downgraded.
    pub touch: Option<TouchDepth>,
    /// Cards testing this concept.
    pub cards: BTreeSet<CardId>,
}

/// The knowledge projection.
///
/// `BTreeMap` throughout, never `HashMap` - iteration order has to be defined
/// or rebuilds would differ between runs and invariant I-2 would fail silently.
#[derive(Clone, Debug, Default)]
pub struct Knowledge {
    concepts: BTreeMap<ConceptId, ConceptState>,
    cards: BTreeMap<CardId, CardState>,
    edges: BTreeSet<(ConceptId, EdgeKind, ConceptId)>,
    params: Params,
    /// What the model predicted against what happened, for fitting the curve.
    ///
    /// A fixed-capacity ring: newest kept, oldest overwritten. Somebody's memory
    /// in 2024 is weak evidence about their memory now, and an unbounded vector
    /// in a projection is a leak with a very long fuse.
    observed: Vec<Recalled>,
    /// Where the next write lands once the ring is full.
    oldest: usize,
    /// Whole review chains, per card, for the full-weight fit.
    ///
    /// Bounded two ways - [`TRACE_CARDS`] chains, [`TRACE_REPS`] reviews each -
    /// and evicted oldest-last-review-first, so a reader with ten thousand
    /// cards keeps the five hundred they are actually working on.
    traces: BTreeMap<CardId, Chain>,
    /// The days the reader took off, each with the offset from UTC it was
    /// said in (ADR-0214): what keeps a review off them. Also folded by
    /// `Life`, which plans the day; this one schedules, and a day off said
    /// with no offset is not here, because nobody can say when it begins.
    off: BTreeMap<i64, i16>,
}

/// One card's review chain, and when it was last touched.
///
/// The timestamp is here rather than looked up on [`CardState`] so eviction is
/// a scan of one map: it comes from `op.at`, which is op data, not a clock.
#[derive(Clone, PartialEq, Debug, Default)]
struct Chain {
    reps: Vec<Rep>,
    last: Option<Timestamp>,
}

impl Projection for Knowledge {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::ConceptTouched { concept, depth, .. } => {
                let state = self.concepts.entry(concept.clone()).or_default();
                // A deeper touch wins; a later shallow one never demotes.
                state.touch = Some(match state.touch {
                    Some(existing) => existing.max(*depth),
                    None => *depth,
                });
            }

            OpKind::EdgeAsserted { from, to, kind } => {
                self.edges.insert((from.clone(), *kind, to.clone()));
            }

            OpKind::EdgeRetracted { from, to, kind } => {
                self.edges.remove(&(from.clone(), *kind, to.clone()));
            }

            OpKind::CardCreated { card, concept, source, prompt, answer } => {
                self.concepts.entry(concept.clone()).or_default().cards.insert(card.clone());

                self.cards.insert(
                    card.clone(),
                    CardState {
                        concept: concept.clone(),
                        prompt: prompt.clone(),
                        answer: answer.clone(),
                        source: source.clone(),
                        memory: None,
                        last_review: None,
                        reps: 0,
                        lapses: 0,
                        suspended: false,
                        recent_ms: Vec::new(),
                    },
                );
            }

            OpKind::CardReviewed { card, grade, took_ms, .. } => {
                let Some(state) = self.cards.get_mut(card) else {
                    // A review for a card we have never seen created. Possible
                    // during a partial sync; ignoring it is correct, because the
                    // creating op will arrive and this review will be replayed
                    // in order on the next full rebuild.
                    return;
                };

                // The chain, recorded before anything is mutated, because
                // `elapsed` is measured against the *previous* review. Kept
                // separately from `observed` above: that is a bag of points and
                // this is an ordered history, and the twenty weights that
                // govern how a memory evolves can only be scored against the
                // second one. See `Params::fit_all`.
                let elapsed_days = state.last_review.map_or(0.0, |last| last.days_until(op.at));
                let rep = Rep { elapsed_days, grade: *grade };

                match self.traces.get_mut(card) {
                    Some(chain) => {
                        if chain.reps.len() < TRACE_REPS {
                            chain.reps.push(rep);
                        }
                        chain.last = Some(op.at);
                    }
                    None => {
                        if self.traces.len() >= TRACE_CARDS {
                            // Oldest last review goes, card id breaking the tie
                            // so the choice is the same on every device.
                            let stalest = self
                                .traces
                                .iter()
                                .min_by(|left, right| {
                                    left.1
                                        .last
                                        .cmp(&right.1.last)
                                        .then_with(|| left.0.cmp(right.0))
                                })
                                .map(|(id, _)| id.clone());
                            if let Some(stalest) = stalest {
                                self.traces.remove(&stalest);
                            }
                        }
                        self.traces
                            .insert(card.clone(), Chain { reps: vec![rep], last: Some(op.at) });
                    }
                }

                let Some(state) = self.cards.get_mut(card) else { return };

                state.memory = Some(match (state.memory, state.last_review) {
                    (Some(memory), Some(last)) => {
                        // Elapsed time comes from the ops themselves - both
                        // timestamps are in the log, so this stays pure.
                        let elapsed = last.days_until(op.at);

                        // What the model believed, and what actually happened.
                        // Collected here because this is the only place both
                        // are known at once, and it is what lets the forgetting
                        // curve be fitted to this person later - no extra op,
                        // no extra storage, the history was already in the log.
                        let seen = Recalled {
                            stability: memory.stability,
                            elapsed_days: elapsed,
                            remembered: !grade.is_lapse(),
                        };

                        // A ring, not a shifting window. `Vec::remove(0)` here
                        // costs a memmove of the whole buffer on every review
                        // past the cap, which turns replay from linear into
                        // quadratic - measured at 1.5s for 36k ops before this
                        // was a ring and 60ms after. See `test/cost.cjs`.
                        //
                        // Overwriting in place scrambles the order, which is
                        // fine: the fit is a sum over observations and does not
                        // care what order they arrive in.
                        if self.observed.len() < FIT_SAMPLES {
                            self.observed.push(seen);
                        } else {
                            self.observed[self.oldest] = seen;
                            self.oldest = (self.oldest + 1) % FIT_SAMPLES;
                        }

                        self.params.next_state(memory, elapsed, *grade)
                    }
                    _ => self.params.initial_state(*grade),
                });

                state.last_review = Some(op.at);
                state.reps = state.reps.saturating_add(1);
                if grade.is_lapse() {
                    state.lapses = state.lapses.saturating_add(1);
                }

                // How long it took. Recorded on every review since v1 and read
                // by nothing until now - which mattered, because on a timed
                // exam "knows it slowly" is a different failure from "does not
                // know it" and needs a different fix.
                //
                // Bounded at the last few, oldest dropped: someone who was slow
                // a year ago and is quick now is quick, and an unbounded vector
                // in a projection is a memory leak with a long fuse.
                state.recent_ms.push(*took_ms);
                if state.recent_ms.len() > PACE_SAMPLES {
                    state.recent_ms.remove(0);
                }
            }

            OpKind::CardSuspended { card } => {
                if let Some(state) = self.cards.get_mut(card) {
                    state.suspended = true;
                }
            }

            OpKind::DayOffSet { date, off, utc_offset_minutes } => {
                match (off, utc_offset_minutes) {
                    (true, Some(offset)) => {
                        self.off.insert(*date, *offset);
                    }
                    (true, None) => {}
                    (false, _) => {
                        self.off.remove(date);
                    }
                }
            }

            // Every other op belongs to a different projection. Listing them
            // implicitly rather than with a wildcard would mean a new variant
            // compiles here silently; the wildcard is deliberate and the
            // compiler still catches renamed fields above.
            _ => {}
        }
    }
}

impl Knowledge {
    /// How well this concept is known at `now`.
    ///
    /// A Query, not a projection: it takes the clock explicitly, because
    /// cooling is a function of elapsed time and nothing else.
    pub fn temperature(&self, concept: &ConceptId, now: Now) -> Temperature {
        let Some(state) = self.concepts.get(concept) else {
            return Temperature::Unlit;
        };

        let reviewed: Vec<&CardState> = state
            .cards
            .iter()
            .filter_map(|card| self.cards.get(card))
            .filter(|card| !card.suspended && card.reps > 0)
            .collect();

        if reviewed.is_empty() {
            return match state.touch {
                Some(TouchDepth::Encoded) => Temperature::Encoded,
                Some(TouchDepth::Seen) => Temperature::Seen,
                None => Temperature::Unlit,
            };
        }

        let total_reps: u32 = reviewed.iter().map(|card| card.reps).sum();
        let recall = self.mean_retrievability(&reviewed, now);

        if recall < COOLING_BELOW {
            Temperature::Cooling
        } else if total_reps >= MASTERY_REPS {
            Temperature::Mastered
        } else {
            // Recalled, but not yet often enough to call it learned. Encoded is
            // the honest description.
            Temperature::Encoded
        }
    }

    /// Mean recall probability across a concept's live cards at `now`.
    ///
    /// Returns `1.0` for a concept with nothing to recall, so callers never
    /// have to special-case emptiness.
    pub fn recall(&self, concept: &ConceptId, now: Now) -> f64 {
        let Some(state) = self.concepts.get(concept) else {
            return 1.0;
        };
        let reviewed: Vec<&CardState> = state
            .cards
            .iter()
            .filter_map(|card| self.cards.get(card))
            .filter(|card| !card.suspended && card.reps > 0)
            .collect();

        self.mean_retrievability(&reviewed, now)
    }

    /// Mean recall probability across a concept's live **answered** cards at
    /// `now`, or `None` when none has been answered yet.
    ///
    /// [`Knowledge::recall`] answers `1.0` for that case so a caller asking
    /// "is this slipping" never has to special-case emptiness. A caller asking
    /// "how much of this could the reader recall" must not get that answer: a
    /// concept only seen - a page saved about it, its Workings opened - has
    /// nothing the forgetting curve can speak for, and counting it as fully
    /// recalled would be the most flattering possible wrong number.
    pub fn recalled(&self, concept: &ConceptId, now: Now) -> Option<f64> {
        let state = self.concepts.get(concept)?;
        let reviewed: Vec<&CardState> = state
            .cards
            .iter()
            .filter_map(|card| self.cards.get(card))
            .filter(|card| !card.suspended && card.reps > 0)
            .collect();
        if reviewed.is_empty() {
            return None;
        }
        Some(self.mean_retrievability(&reviewed, now))
    }

    /// The parameters this projection actually schedules with.
    ///
    /// The single owner. A surface that wants to show an interval must ask
    /// here rather than construct its own `Params::default()` - the moment a
    /// per-user fit exists, a second default would show intervals computed
    /// from weights the projection never used, and nothing would flag it.
    pub fn params(&self) -> Params {
        self.params
    }

    fn mean_retrievability(&self, cards: &[&CardState], now: Now) -> f64 {
        if cards.is_empty() {
            return 1.0;
        }
        let sum: f64 = cards
            .iter()
            .map(|card| match (card.memory, card.last_review) {
                (Some(memory), Some(last)) => {
                    let elapsed = last.days_until(now.instant());
                    self.params.retrievability(elapsed, memory.stability)
                }
                _ => 1.0,
            })
            .sum();
        sum / cards.len() as f64
    }

    /// Cards due for review at `now`, soonest-overdue first.
    ///
    /// A Query. Ordering is by recall probability ascending, so the thing
    /// closest to being lost comes first rather than the thing that happened to
    /// be scheduled earliest.
    pub fn due(&self, now: Now) -> Vec<CardId> {
        let mut due: Vec<(CardId, f64)> = self
            .cards
            .iter()
            .filter(|(_, card)| !card.suspended)
            .filter_map(|(id, card)| {
                let (memory, last) = (card.memory?, card.last_review?);
                let elapsed = last.days_until(now.instant());
                let recall = self.params.retrievability(elapsed, memory.stability);
                let due = match self.easy_due(id, memory, last) {
                    Some(at) => now.instant() >= at,
                    None => recall < self.params.desired_retention,
                };
                due.then(|| (id.clone(), recall))
            })
            .collect();

        // total_cmp rather than partial_cmp: NaN would otherwise make the sort
        // order depend on input order, and a nondeterministic queue is a
        // nondeterministic projection by another name.
        due.sort_by(|a, b| a.1.total_cmp(&b.1).then_with(|| a.0.cmp(&b.0)));
        due.into_iter().map(|(id, _)| id).collect()
    }

    /// When easy days (ADR-0214) move a card's review: spread a few days
    /// either way, kept off a day off. `None` leaves it to the model, due
    /// the moment its recall falls below the target.
    fn easy_due(
        &self,
        card: &CardId,
        memory: MemoryState,
        last: Timestamp,
    ) -> Option<Timestamp> {
        let interval = self.params.interval(memory.stability);
        let natural = last
            .plus_days(self.params.days_until(memory.stability, self.params.desired_retention));
        crate::easy::due_at(card, last, natural, interval, &self.off)
    }

    /// Cards due at `now`, worst recall first, each ready to be asked.
    ///
    /// A Query. [`Knowledge::due`] plus the card's own words and the four
    /// outcomes. The outcomes are computed here rather than at a surface
    /// deliberately: a surface building its own [`Params`] would show intervals
    /// derived from weights this projection never scheduled with, and the
    /// moment a per-user fit exists nothing would flag the disagreement.
    pub fn due_cards(&self, now: Now) -> Vec<DueCard> {
        self.due(now).iter().filter_map(|card| self.prepare(card, now)).collect()
    }

    /// One card, prepared for review.
    ///
    /// `None` for a card that was never created, or never reviewed - a card
    /// with no memory state has no outcomes to predict, because the model's
    /// first review is a different formula from all the ones after it.
    pub fn prepare(&self, card: &CardId, now: Now) -> Option<DueCard> {
        let state = self.cards.get(card)?;
        let (memory, last) = (state.memory?, state.last_review?);
        let elapsed = last.days_until(now.instant());

        let schedule = Grade::ALL.map(|grade| {
            let next = self.params.next_state(memory, elapsed, grade);
            Scheduled { grade, interval: self.params.interval(next.stability), memory: next }
        });

        Some(DueCard {
            card: card.clone(),
            concept: state.concept.clone(),
            prompt: state.prompt.clone(),
            answer: state.answer.clone(),
            recall: self.params.retrievability(elapsed, memory.stability),
            lapses: state.lapses,
            schedule,
            is_new: false,
        })
    }

    /// A card being asked for the very first time, prepared the same way.
    ///
    /// A Query, and the missing half of [`Knowledge::prepare`]. That one
    /// answers `None` for a card with no history, because the model's first
    /// review is a different formula from every one after it - which left
    /// the review queue structurally unable to contain a card nobody had
    /// answered yet, and therefore unable to contain a first card at all.
    ///
    /// The four outcomes come from [`Params::initial_state`], so a surface
    /// still never computes an interval of its own. `recall` is 0: not a
    /// prediction, an admission that there is nothing to predict from, which
    /// is what [`DueCard::is_new`] is for.
    pub fn first_sight(&self, card: &CardId, entry: &DeckCard) -> DueCard {
        let schedule = Grade::ALL.map(|grade| {
            let memory = self.params.initial_state(grade);
            Scheduled { grade, interval: self.params.interval(memory.stability), memory }
        });

        DueCard {
            card: card.clone(),
            concept: entry.concept.clone(),
            prompt: entry.prompt.clone(),
            answer: entry.answer.clone(),
            recall: 0.0,
            lapses: 0,
            schedule,
            is_new: true,
        }
    }

    /// Cards in the log that have never been answered, oldest id first.
    ///
    /// Every curated card enters the log in the same gesture as its first
    /// answer (see [`crate::deck`]), so what is here is what the *reader* made:
    /// written by hand, or drafted by their own AI and kept. Suspended cards are
    /// left out - a card taken out of rotation before it was ever asked is a
    /// decision, not a backlog. ADR-0090.
    pub fn unasked(&self) -> Vec<(&CardId, &CardState)> {
        self.cards
            .iter()
            .filter(|(_, card)| !card.suspended && card.reps == 0 && card.memory.is_none())
            .collect()
    }

    /// Whether the log has ever heard of this card.
    ///
    /// What tells a curated question apart from one this reader has already
    /// answered - the first answer writes it into the log and it is never
    /// curated again. See [`crate::deck`].
    pub fn holds(&self, card: &CardId) -> bool {
        self.cards.contains_key(card)
    }

    /// Concepts that must be understood before `concept`.
    pub fn prerequisites_of(&self, concept: &ConceptId) -> Vec<ConceptId> {
        self.edges
            .iter()
            .filter(|(_, kind, to)| *kind == EdgeKind::Requires && to == concept)
            .map(|(from, _, _)| from.clone())
            .collect()
    }

    /// Prerequisites of `concept` that are not yet warm enough to build on.
    ///
    /// This answers the question behind the most valuable feature in the
    /// product: *you keep failing this card, and here is what is missing
    /// underneath it.*
    pub fn missing_prerequisites(&self, concept: &ConceptId, now: Now) -> Vec<ConceptId> {
        self.prerequisites_of(concept)
            .into_iter()
            .filter(|prerequisite| {
                matches!(
                    self.temperature(prerequisite, now),
                    Temperature::Unlit | Temperature::Seen | Temperature::Cooling
                )
            })
            .collect()
    }

    /// Every concept this projection has heard of.
    pub fn concepts(&self) -> impl Iterator<Item = &ConceptId> {
        self.concepts.keys()
    }

    /// The cards testing one concept, in stable order.
    ///
    /// Empty for a concept nobody has written a card about, which is the
    /// common case and not an error: a concept can be read about, lit and
    /// understood without any question ever being asked about it.
    pub fn cards_for(&self, concept: &ConceptId) -> Vec<CardId> {
        self.concepts
            .get(concept)
            .map(|state| state.cards.iter().cloned().collect())
            .unwrap_or_default()
    }

    /// One card's folded history.
    pub fn card(&self, card: &CardId) -> Option<&CardState> {
        self.cards.get(card)
    }

    /// How many concepts sit at each temperature at `now`.
    ///
    /// What the progress readout is drawn from.
    pub fn census(&self, now: Now) -> BTreeMap<&'static str, usize> {
        let mut census = BTreeMap::new();
        for concept in self.concepts.keys() {
            let label = match self.temperature(concept, now) {
                Temperature::Unlit => "unlit",
                Temperature::Seen => "seen",
                Temperature::Encoded => "encoded",
                Temperature::Mastered => "mastered",
                Temperature::Cooling => "cooling",
            };
            *census.entry(label).or_insert(0) += 1;
        }
        census
    }

    // ---- how things work ----------------------------------------------------

    /// Edges of one kind pointing *at* `concept`.
    ///
    /// The counterpart nobody needed until the explainers: `Graph::related`
    /// reads outgoing edges, which answers "what is this a part of" and "what
    /// does this illustrate". Both explainer sections want the other direction.
    fn incoming(&self, concept: &ConceptId, kind: EdgeKind) -> Vec<ConceptId> {
        self.edges
            .iter()
            .filter(|(_, edge, to)| *edge == kind && to == concept)
            .map(|(from, _, _)| from.clone())
            .collect()
    }

    /// Fits the forgetting curve to this person, from their own history.
    ///
    /// `None` until there is enough of it. See [`Params::fit_shape`].
    pub fn fit(&self, budget: Budget) -> Option<Fitted> {
        self.params.fit_shape(&self.observed, budget)
    }

    /// The review chains kept for the full-weight fit, sorted by card id.
    ///
    /// The order is the sort order of the underlying `BTreeMap` and is
    /// load-bearing: `fit_all` splits held-out chains off by position, so two
    /// devices with the same log must see this list in the same order or they
    /// would validate against different quarters and reach different weights.
    pub fn traces(&self) -> Vec<Trace> {
        self.traces.values().map(|chain| Trace { reps: chain.reps.clone() }).collect()
    }

    /// Fits **every** weight to this person, from their own history.
    ///
    /// `None` until there is enough history and the fit has beaten the
    /// population default on chains it never trained on. See
    /// [`Params::fit_all`], and note that `None` is the ordinary answer for
    /// most readers for a long time (I-29).
    pub fn fit_weights(&self, effort: Effort) -> Option<FitAll> {
        self.params.fit_all(&self.traces(), effort)
    }

    /// How much chained history is available to fit the whole weight set
    /// against, and how much is needed: `(reviews, cards, reviews_needed,
    /// cards_needed)`.
    ///
    /// For a surface that answers "why has nothing been personalised yet?" with
    /// a number rather than a shrug.
    pub fn weight_fit_progress(&self) -> (usize, usize, usize, usize) {
        let reviews: usize =
            self.traces.values().map(|chain| chain.reps.len().saturating_sub(1)).sum();
        (reviews, self.traces.len(), crate::fsrs::FIT_ALL_MINIMUM, crate::fsrs::FIT_ALL_CARDS)
    }

    /// How many review outcomes are available to fit against.
    ///
    /// Worth showing a user who is curious why the app has not personalised
    /// anything yet: "94 of 120" is an answer, "not yet" is not.
    pub fn observations(&self) -> usize {
        self.observed.len()
    }

    /// The same projection, rebuilt against different parameters.
    ///
    /// Every stability in here was computed *with* the old parameters, so a
    /// fitted curve only takes effect on a rebuild - which is exactly what
    /// projections are for, and why they are disposable by design (I-2).
    pub fn with_params(params: Params) -> Self {
        Self { params, ..Self::default() }
    }

    /// How long this reader typically takes to answer a card about `concept`.
    ///
    /// Median rather than mean: one interrupted review would drag a mean
    /// upwards for months, and the question being asked is "what is normal for
    /// them here", which is exactly what a median answers.
    ///
    /// `None` when nothing about it has been answered yet.
    pub fn pace(&self, concept: &ConceptId) -> Option<u32> {
        let mut samples: Vec<u32> = self
            .concepts
            .get(concept)?
            .cards
            .iter()
            .filter_map(|card| self.cards.get(card))
            .filter(|card| !card.suspended)
            .flat_map(|card| card.recent_ms.iter().copied())
            .collect();

        median(&mut samples)
    }

    /// How long this reader takes to answer anything.
    ///
    /// The baseline every "slow" judgement is made against, so that slowness is
    /// always relative to the person rather than to a number somebody picked.
    pub fn typical_pace(&self) -> Option<u32> {
        let mut samples: Vec<u32> = self
            .cards
            .values()
            .filter(|card| !card.suspended)
            .flat_map(|card| card.recent_ms.iter().copied())
            .collect();

        median(&mut samples)
    }

    /// Concepts this reader knows and cannot answer quickly.
    ///
    /// The failure no other app measures, and the one these exams punish most:
    /// the recall is there, the speed is not. Warmest-first is deliberately
    /// *not* the order - slowest first is, because the worst offender is the
    /// one worth naming.
    ///
    /// Only counts concepts that are actually held. Being slow at something you
    /// do not know yet is not a finding, it is just not knowing it.
    pub fn known_but_slow(&self, now: Now) -> Vec<(ConceptId, u32)> {
        let Some(typical) = self.typical_pace() else {
            return Vec::new();
        };
        let threshold = (typical as f64 * SLOW_MULTIPLE) as u32;

        let mut found: Vec<(ConceptId, u32)> = self
            .concepts
            .keys()
            .filter(|concept| {
                matches!(
                    self.temperature(concept, now),
                    Temperature::Mastered | Temperature::Encoded
                )
            })
            .filter_map(|concept| self.pace(concept).map(|pace| (concept.clone(), pace)))
            .filter(|(_, pace)| *pace > threshold)
            .collect();

        found.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
        found
    }

    /// What `concept` is built out of. The cutaway.
    pub fn components_of(&self, concept: &ConceptId) -> Vec<ConceptId> {
        self.incoming(concept, EdgeKind::PartOf)
    }

    /// What illustrates `concept`. The worked examples.
    pub fn examples_of(&self, concept: &ConceptId) -> Vec<ConceptId> {
        self.incoming(concept, EdgeKind::ExampleOf)
    }

    /// Other things standing on at least one of the same principles.
    ///
    /// This is the cross-reference the book runs on: understanding the lever
    /// means partly understanding a dozen machines, and saying so out loud is
    /// what makes a principle feel worth the effort. `concept` itself is never
    /// included.
    pub fn shares_principles_with(&self, concept: &ConceptId) -> Vec<ConceptId> {
        let mut found = BTreeSet::new();
        for principle in self.prerequisites_of(concept) {
            for sibling in self.dependents_of(&principle) {
                if &sibling != concept {
                    found.insert(sibling);
                }
            }
        }
        found.into_iter().collect()
    }

    /// Concepts that list `concept` as a prerequisite.
    pub fn dependents_of(&self, concept: &ConceptId) -> Vec<ConceptId> {
        self.edges
            .iter()
            .filter(|(from, kind, _)| *kind == EdgeKind::Requires && from == concept)
            .map(|(_, _, to)| to.clone())
            .collect()
    }

    /// Everything an explainer needs about one thing, against what the reader
    /// already holds.
    ///
    /// The whole point is [`Lit::temperature`]: the principles under a thing are
    /// drawn at *this reader's* warmth, so the same page reads differently to
    /// two people. That is the difference between an encyclopaedia and a second
    /// brain, and it is why this returns temperatures rather than a concept list
    /// the surface would have to re-query one at a time.
    /// `curated` is the syllabus graph, which this projection cannot see.
    ///
    /// There are two edge stores and there have to be. Curated edges ship with
    /// the content and are the same for everyone; asserted edges are ops and
    /// belong to one person. A projection is a pure fold over that person's log
    /// (I-2), so it holds only the second - and a page built from only the
    /// second is empty for every reader who has never drawn their own edges,
    /// which is every reader on their first day.
    ///
    /// So the two are unioned here, once, and every section below is answered
    /// from the union. Both stores use the same direction convention:
    /// `(from, Requires, to)` means `from` must be understood before `to`.
    pub fn workings(&self, curated: &ConceptGraph, concept: &ConceptId, now: Now) -> Workings {
        let mut edges = self.edges.clone();
        edges.extend(curated.edges().map(|(from, kind, to)| (from.clone(), kind, to.clone())));

        let incoming = |kind: EdgeKind| -> Vec<ConceptId> {
            edges
                .iter()
                .filter(|(_, edge, to)| *edge == kind && to == concept)
                .map(|(from, _, _)| from.clone())
                .collect()
        };

        let lit = |concepts: Vec<ConceptId>| -> Vec<Lit> {
            concepts
                .into_iter()
                .map(|concept| {
                    let temperature = self.temperature(&concept, now);
                    Lit { concept, temperature }
                })
                .collect()
        };

        let principles = incoming(EdgeKind::Requires);

        // Everything else standing on at least one of the same principles. The
        // cross-reference the book runs on: understanding the lever means
        // partly understanding a dozen machines, and saying so is what makes a
        // principle feel worth the effort. `concept` itself is never included.
        let mut siblings = BTreeSet::new();
        for principle in &principles {
            for (from, kind, to) in &edges {
                if *kind == EdgeKind::Requires && from == principle && to != concept {
                    siblings.insert(to.clone());
                }
            }
        }

        let mut onwards: Vec<ConceptId> = edges
            .iter()
            .filter(|(from, kind, _)| *kind == EdgeKind::Requires && from == concept)
            .map(|(_, _, to)| to.clone())
            .collect();
        onwards.sort();
        onwards.dedup();

        let rests_on = lit(principles);
        let gaps = rests_on
            .iter()
            .filter(|principle| principle.is_a_gap())
            .map(|principle| principle.concept.clone())
            .collect();

        let mut same_principles = lit(siblings.into_iter().collect());
        // Warmest first, because this section exists to be *recognised*. A
        // principle you already hold turning up somewhere unexpected is the
        // moment worth putting at the top; unlit siblings below it are
        // invitations, which is a weaker job.
        same_principles.sort_by_key(|kin| (kin.recognition(), kin.concept.clone()));

        Workings {
            concept: concept.clone(),
            rests_on,
            made_of: lit(incoming(EdgeKind::PartOf)),
            shown_by: lit(incoming(EdgeKind::ExampleOf)),
            same_principles,
            leads_to: lit(onwards),
            gaps,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fsrs::Grade;
    use crate::ids::{CaptureId, OpId, Seq};
    use crate::op::{PendingOp, TouchSource};

    const DAY: i64 = 86_400_000;

    fn concept() -> ConceptId {
        ConceptId::new("quant/arithmetic/ratio-proportion")
    }

    /// No syllabus loaded.
    ///
    /// Most of these tests are about edges the *user* asserted, so they pass an
    /// empty graph and stay tests of exactly that. The curated half has its own
    /// test below.
    fn no_content() -> ConceptGraph {
        ConceptGraph::builder().build().expect("an empty graph is acyclic")
    }

    fn at(day: i64) -> Timestamp {
        Timestamp::from_millis(day * DAY)
    }

    fn now(day: i64) -> Now {
        Now::at(at(day))
    }

    struct Builder {
        ops: Vec<Op>,
        next: u64,
    }

    impl Builder {
        fn new() -> Self {
            Self { ops: Vec::new(), next: 0 }
        }

        fn push(mut self, day: i64, kind: OpKind) -> Self {
            self.next += 1;
            let id = OpId::new(format!("op-{}", self.next));
            self.ops.push(PendingOp::new(id, at(day), kind).commit(Seq::new(self.next)));
            self
        }

        fn build(&self) -> Knowledge {
            Knowledge::rebuild(self.ops.iter())
        }
    }

    fn touched(depth: TouchDepth) -> OpKind {
        OpKind::ConceptTouched {
            concept: concept(),
            depth,
            via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
        }
    }

    fn card_created() -> OpKind {
        OpKind::CardCreated {
            card: CardId::new("card-1"),
            concept: concept(),
            source: None,
            prompt: "a:b = 3:4, b:c = 6:5. a:c?".into(),
            answer: "9:10".into(),
        }
    }

    fn reviewed(grade: Grade) -> OpKind {
        OpKind::CardReviewed {
            card: CardId::new("card-1"),
            grade,
            took_ms: 4_000,
            revealed_ms: None,
            via: None,
        }
    }

    #[test]
    fn an_unknown_concept_is_unlit() {
        let knowledge = Knowledge::default();
        assert_eq!(knowledge.temperature(&concept(), now(0)), Temperature::Unlit);
    }

    #[test]
    fn saving_something_makes_a_concept_seen() {
        let knowledge = Builder::new().push(0, touched(TouchDepth::Seen)).build();
        assert_eq!(knowledge.temperature(&concept(), now(0)), Temperature::Seen);
    }

    #[test]
    fn writing_about_it_makes_a_concept_encoded() {
        let knowledge = Builder::new().push(0, touched(TouchDepth::Encoded)).build();
        assert_eq!(knowledge.temperature(&concept(), now(0)), Temperature::Encoded);
    }

    #[test]
    fn a_shallow_touch_never_demotes_a_deeper_one() {
        let knowledge = Builder::new()
            .push(0, touched(TouchDepth::Encoded))
            .push(1, touched(TouchDepth::Seen))
            .build();
        assert_eq!(knowledge.temperature(&concept(), now(1)), Temperature::Encoded);
    }

    #[test]
    fn repeated_recall_reaches_mastered() {
        let knowledge = Builder::new()
            .push(0, card_created())
            .push(0, reviewed(Grade::Good))
            .push(1, reviewed(Grade::Good))
            .push(4, reviewed(Grade::Good))
            .build();

        assert_eq!(knowledge.temperature(&concept(), now(4)), Temperature::Mastered);
    }

    #[test]
    fn mastery_cools_when_left_alone() {
        let knowledge = Builder::new()
            .push(0, card_created())
            .push(0, reviewed(Grade::Good))
            .push(1, reviewed(Grade::Good))
            .push(4, reviewed(Grade::Good))
            .build();

        assert_eq!(knowledge.temperature(&concept(), now(4)), Temperature::Mastered);
        // The same log, read much later. Nothing was recorded in between; the
        // concept dims purely because time passed.
        assert_eq!(knowledge.temperature(&concept(), now(4_000)), Temperature::Cooling);
    }

    #[test]
    fn one_correct_answer_is_not_mastery() {
        let knowledge =
            Builder::new().push(0, card_created()).push(0, reviewed(Grade::Good)).build();
        assert_eq!(knowledge.temperature(&concept(), now(0)), Temperature::Encoded);
    }

    #[test]
    fn a_suspended_card_stops_counting() {
        let knowledge = Builder::new()
            .push(0, touched(TouchDepth::Seen))
            .push(0, card_created())
            .push(0, reviewed(Grade::Good))
            .push(1, reviewed(Grade::Good))
            .push(4, reviewed(Grade::Good))
            .push(5, OpKind::CardSuspended { card: CardId::new("card-1") })
            .build();

        // Falls back to the touch depth, because nothing live is left to recall.
        assert_eq!(knowledge.temperature(&concept(), now(5)), Temperature::Seen);
    }

    #[test]
    fn due_cards_come_back_worst_first() {
        let knowledge =
            Builder::new().push(0, card_created()).push(0, reviewed(Grade::Again)).build();

        let due = knowledge.due(now(30));
        assert_eq!(due, vec![CardId::new("card-1")]);
        assert!(knowledge.due(now(0)).is_empty(), "nothing is due immediately");
    }

    #[test]
    fn missing_prerequisites_finds_the_cold_parent() {
        let ratio = concept();
        let fractions = ConceptId::new("quant/arithmetic/fractions");

        let knowledge = Builder::new()
            .push(
                0,
                OpKind::EdgeAsserted {
                    from: fractions.clone(),
                    to: ratio.clone(),
                    kind: EdgeKind::Requires,
                },
            )
            .push(0, touched(TouchDepth::Seen))
            .build();

        assert_eq!(knowledge.missing_prerequisites(&ratio, now(0)), vec![fractions]);
    }

    // ---- how things work ----------------------------------------------------

    /// The book's own example, as a graph.
    ///
    /// The inclined plane holds up the zipper, the screw and the wedge; the
    /// zipper is assembled from a slider and teeth; the ring-pull illustrates
    /// the lever. Everything below is a query against exactly this.
    fn machines() -> Builder {
        let edge = |from: &str, kind: EdgeKind, to: &str| OpKind::EdgeAsserted {
            from: ConceptId::new(from),
            to: ConceptId::new(to),
            kind,
        };
        Builder::new()
            .push(0, edge("inclined-plane", EdgeKind::Requires, "zipper"))
            .push(0, edge("friction", EdgeKind::Requires, "zipper"))
            .push(0, edge("inclined-plane", EdgeKind::Requires, "screw"))
            .push(0, edge("inclined-plane", EdgeKind::Requires, "wedge"))
            .push(0, edge("slider", EdgeKind::PartOf, "zipper"))
            .push(0, edge("teeth", EdgeKind::PartOf, "zipper"))
            .push(0, edge("ring-pull", EdgeKind::ExampleOf, "lever"))
    }

    fn touch(concept: &str, depth: TouchDepth) -> OpKind {
        OpKind::ConceptTouched {
            concept: ConceptId::new(concept),
            depth,
            via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
        }
    }

    fn names(lit: &[Lit]) -> Vec<String> {
        lit.iter().map(|l| l.concept.as_str().to_owned()).collect()
    }

    #[test]
    fn the_cutaway_and_the_examples_read_the_edge_the_other_way_round() {
        // The bug this exists to prevent: `Graph::related` only walks outgoing
        // edges, so asking it for a zipper's parts silently returns nothing.
        let knowledge = machines().build();

        assert_eq!(
            knowledge.components_of(&ConceptId::new("zipper")),
            vec![ConceptId::new("slider"), ConceptId::new("teeth")],
            "a zipper is made of its parts, not a part of them"
        );
        assert_eq!(
            knowledge.examples_of(&ConceptId::new("lever")),
            vec![ConceptId::new("ring-pull")],
        );
        assert!(
            knowledge.components_of(&ConceptId::new("slider")).is_empty(),
            "the direction must not be symmetric or every part becomes a whole"
        );
    }

    #[test]
    fn a_shared_principle_is_what_links_two_unrelated_machines() {
        let knowledge = machines().build();

        assert_eq!(
            knowledge.shares_principles_with(&ConceptId::new("zipper")),
            vec![ConceptId::new("screw"), ConceptId::new("wedge")],
            "all three stand on the inclined plane"
        );
        assert!(
            !knowledge
                .shares_principles_with(&ConceptId::new("zipper"))
                .contains(&ConceptId::new("zipper")),
            "a thing is not its own cross-reference"
        );
    }

    #[test]
    fn the_same_page_reads_differently_to_two_readers() {
        // The entire product claim of this feature in one assertion.
        let stranger = machines().build();
        let zipper = ConceptId::new("zipper");

        assert_eq!(
            stranger.workings(&no_content(), &zipper, now(0)).rests_on,
            vec![
                Lit { concept: ConceptId::new("friction"), temperature: Temperature::Unlit },
                Lit {
                    concept: ConceptId::new("inclined-plane"),
                    temperature: Temperature::Unlit
                },
            ],
        );

        let reader = machines().push(0, touch("inclined-plane", TouchDepth::Encoded)).build();
        let workings = reader.workings(&no_content(), &zipper, now(0));

        assert_eq!(
            workings.rests_on[1].temperature,
            Temperature::Encoded,
            "the principle this reader already wrote about is warm on the page"
        );
        assert_eq!(
            workings.gaps,
            vec![ConceptId::new("friction")],
            "and only the one they do not hold is named as a gap"
        );
    }

    #[test]
    fn gaps_never_disagree_with_the_diagnosis_query() {
        // Two paths to the same judgement. If they ever drift, the explainer
        // and the review diagnosis start telling the user different stories.
        let knowledge = machines().push(0, touch("inclined-plane", TouchDepth::Seen)).build();
        let zipper = ConceptId::new("zipper");

        assert_eq!(
            knowledge.workings(&no_content(), &zipper, now(0)).gaps,
            knowledge.missing_prerequisites(&zipper, now(0)),
        );
    }

    #[test]
    fn cross_references_lead_with_what_the_reader_will_recognise() {
        let knowledge = machines()
            .push(0, touch("screw", TouchDepth::Encoded))
            .push(0, touch("inclined-plane", TouchDepth::Seen))
            .build();

        assert_eq!(
            names(
                &knowledge
                    .workings(&no_content(), &ConceptId::new("zipper"), now(0))
                    .same_principles
            ),
            vec!["screw", "wedge"],
            "the one already written about comes first; unlit follows"
        );
    }

    #[test]
    fn a_thing_nobody_has_charted_still_renders() {
        // An explainer must never 404 on an unknown concept - the whole point
        // is arriving by curiosity, from outside the syllabus.
        let workings = Knowledge::default().workings(
            &no_content(),
            &ConceptId::new("the-mammoth"),
            now(0),
        );

        assert!(workings.rests_on.is_empty());
        assert!(workings.made_of.is_empty());
        assert!(workings.gaps.is_empty(), "nothing known cannot be missing anything");
        assert_eq!(workings.concept, ConceptId::new("the-mammoth"));
    }

    #[test]
    fn a_page_is_built_from_curated_content_for_a_reader_who_asserted_nothing() {
        // The bug this exists for: `workings` read only the edges in this
        // projection, which are folded from the user's own `EdgeAsserted` ops.
        // Every reader has none of those on their first day, so every explainer
        // was empty for exactly the readers it was written for - and no test
        // caught it, because every test wrote its edges as ops first.
        let mut graph = ConceptGraph::builder();
        graph
            .edge(
                ConceptId::new("inclined-plane"),
                EdgeKind::Requires,
                ConceptId::new("zipper"),
            )
            .edge(ConceptId::new("tooth"), EdgeKind::PartOf, ConceptId::new("zipper"))
            .edge(
                ConceptId::new("inclined-plane"),
                EdgeKind::Requires,
                ConceptId::new("screw"),
            );
        let curated = graph.build().expect("acyclic");

        let workings =
            Knowledge::default().workings(&curated, &ConceptId::new("zipper"), now(0));

        assert_eq!(names(&workings.rests_on), vec!["inclined-plane"]);
        assert_eq!(names(&workings.made_of), vec!["tooth"]);
        assert_eq!(
            names(&workings.same_principles),
            vec!["screw"],
            "the cross-reference the whole surface exists for"
        );
        assert_eq!(
            workings.gaps,
            vec![ConceptId::new("inclined-plane")],
            "a principle nobody has met is a gap, named and not a gate"
        );
    }

    #[test]
    fn what_the_reader_asserted_and_what_the_syllabus_says_are_both_on_the_page() {
        // Neither store wins: they are unioned. A reader who has drawn their own
        // edge onto a curated concept must not lose the curated ones, and a
        // syllabus update must not erase what they drew.
        let mut graph = ConceptGraph::builder();
        graph.edge(
            ConceptId::new("inclined-plane"),
            EdgeKind::Requires,
            ConceptId::new("zipper"),
        );
        let curated = graph.build().expect("acyclic");

        let knowledge = Builder::new()
            .push(
                0,
                OpKind::EdgeAsserted {
                    from: ConceptId::new("friction"),
                    to: ConceptId::new("zipper"),
                    kind: EdgeKind::Requires,
                },
            )
            .build();

        assert_eq!(
            names(&knowledge.workings(&curated, &ConceptId::new("zipper"), now(0)).rests_on),
            vec!["friction", "inclined-plane"],
        );
    }

    #[test]
    fn a_review_without_its_card_is_ignored_rather_than_panicking() {
        // Happens during a partial sync. The rebuild after the creating op
        // arrives puts it right.
        let knowledge = Builder::new().push(0, reviewed(Grade::Good)).build();
        assert!(knowledge.card(&CardId::new("card-1")).is_none());
    }

    #[test]
    fn rebuilding_twice_gives_the_same_answer() {
        // Invariant I-2 and I-4.
        let builder = Builder::new()
            .push(0, touched(TouchDepth::Seen))
            .push(0, card_created())
            .push(0, reviewed(Grade::Good))
            .push(3, reviewed(Grade::Hard))
            .push(9, reviewed(Grade::Good));

        let first = builder.build();
        let second = builder.build();

        assert_eq!(first.census(now(20)), second.census(now(20)));
        let a = first.card(&CardId::new("card-1")).expect("card exists");
        let b = second.card(&CardId::new("card-1")).expect("card exists");
        assert_eq!(a, b);
    }

    #[test]
    fn census_counts_every_known_concept() {
        let knowledge = Builder::new()
            .push(0, touched(TouchDepth::Seen))
            .push(
                0,
                OpKind::ConceptTouched {
                    concept: ConceptId::new("quant/algebra/quadratics"),
                    depth: TouchDepth::Encoded,
                    via: TouchSource::Capture { capture: CaptureId::new("cap-2") },
                },
            )
            .build();

        let census = knowledge.census(now(0));
        assert_eq!(census.get("seen"), Some(&1));
        assert_eq!(census.get("encoded"), Some(&1));
    }

    #[test]
    fn reviews_arriving_out_of_order_do_not_corrupt_memory() {
        // Two devices offline at once push in reconnect order, so the log can
        // hold a later timestamp sitting before an earlier one - see the sync
        // module. Elapsed time then comes out negative, which lands in the
        // scheduler's same-day branch: the one formula that ignores elapsed
        // time entirely. Nonsense input reaches the code that cannot be
        // poisoned by it, which is luck worth keeping deliberately.
        let knowledge = Builder::new()
            .push(0, card_created())
            .push(30, reviewed(Grade::Good))
            .push(2, reviewed(Grade::Good))
            .build();

        let card = knowledge.card(&CardId::new("card-1")).expect("card exists");
        let memory = card.memory.expect("reviewed at least once");

        assert!(memory.stability.is_finite(), "time going backwards must not break stability");
        assert!(memory.stability > 0.0);
        assert_eq!(card.reps, 2);
    }

    // ---- asking the card ----

    #[test]
    fn a_card_keeps_the_words_it_was_created_with() {
        let knowledge = Builder::new().push(0, card_created()).build();
        let card = knowledge.card(&CardId::new("card-1")).expect("card exists");

        assert_eq!(card.prompt, "a:b = 3:4, b:c = 6:5. a:c?");
        assert_eq!(card.answer, "9:10");
        assert_eq!(card.source, None);
    }

    #[test]
    fn a_due_card_arrives_ready_to_ask() {
        let knowledge =
            Builder::new().push(0, card_created()).push(0, reviewed(Grade::Good)).build();

        let due = knowledge.due_cards(now(40));
        assert_eq!(due.len(), 1, "one card, forty days after a single review");

        let card = &due[0];
        assert_eq!(card.card, CardId::new("card-1"));
        assert_eq!(card.concept, concept());
        assert_eq!(card.prompt, "a:b = 3:4, b:c = 6:5. a:c?");
        assert_eq!(card.answer, "9:10");
        assert!(card.recall < 0.9, "it would not be due otherwise");
        assert_eq!(card.lapses, 0);
    }

    #[test]
    fn every_grade_is_offered_in_order_and_better_ones_schedule_further_out() {
        let knowledge =
            Builder::new().push(0, card_created()).push(0, reviewed(Grade::Good)).build();

        let card = knowledge.prepare(&CardId::new("card-1"), now(40)).expect("reviewed once");

        let grades: Vec<Grade> = card.schedule.iter().map(|s| s.grade).collect();
        assert_eq!(grades, Grade::ALL.to_vec(), "the four buttons, worst to best");

        // Not merely different - monotonic. A scheduler where Hard buys a
        // longer interval than Good is one where honest grading is punished,
        // and that is the failure mode that makes people stop grading honestly.
        for pair in card.schedule.windows(2) {
            assert!(
                pair[1].interval >= pair[0].interval,
                "{:?} scheduled further out than {:?}",
                pair[0].grade,
                pair[1].grade
            );
        }
        assert!(card.schedule[3].interval > card.schedule[0].interval);
    }

    #[test]
    fn a_failed_card_still_comes_back_no_sooner_than_a_day() {
        // Documents a deliberate absence. This crate has no learning steps, so
        // the shortest thing it can schedule is one day. A surface that wants a
        // failed card again before the session ends re-queues it itself - that
        // is queue policy, and putting a ten-minute interval in here would be
        // reporting a number the model never produced.
        let knowledge =
            Builder::new().push(0, card_created()).push(0, reviewed(Grade::Good)).build();

        let card = knowledge.prepare(&CardId::new("card-1"), now(40)).expect("reviewed once");
        let again = card.schedule[0];

        assert_eq!(again.grade, Grade::Again);
        assert!(again.interval >= 1.0, "interval clamps at a day: {}", again.interval);
    }

    #[test]
    fn a_card_that_was_never_reviewed_cannot_be_prepared() {
        let knowledge = Builder::new().push(0, card_created()).build();
        assert_eq!(knowledge.prepare(&CardId::new("card-1"), now(1)), None);
        assert_eq!(knowledge.prepare(&CardId::new("no-such-card"), now(1)), None);
    }

    #[test]
    fn the_queue_and_the_prepared_queue_hold_the_same_cards_in_the_same_order() {
        // Two ways of asking the same question. If they ever diverge, Today's
        // count and the review screen's contents disagree, and the user is the
        // one who finds out.
        let knowledge = Builder::new()
            .push(0, card_created())
            .push(0, reviewed(Grade::Good))
            .push(
                0,
                OpKind::CardCreated {
                    card: CardId::new("card-2"),
                    concept: concept(),
                    source: None,
                    prompt: "12.5% of 96?".into(),
                    answer: "12".into(),
                },
            )
            .push(
                1,
                OpKind::CardReviewed {
                    card: CardId::new("card-2"),
                    grade: Grade::Hard,
                    took_ms: 4200,
                    revealed_ms: None,
                    via: None,
                },
            )
            .build();

        let ids: Vec<CardId> =
            knowledge.due_cards(now(60)).into_iter().map(|c| c.card).collect();
        assert_eq!(ids, knowledge.due(now(60)));
        assert_eq!(ids.len(), 2);
    }

    #[test]
    fn a_suspended_card_is_never_offered_for_review() {
        let knowledge = Builder::new()
            .push(0, card_created())
            .push(0, reviewed(Grade::Good))
            .push(1, OpKind::CardSuspended { card: CardId::new("card-1") })
            .build();

        assert!(knowledge.due_cards(now(60)).is_empty());
    }

    // ---- review chains, for the full-weight fit -----------------------------

    /// A deck of `cards` cards, each reviewed `reps` times a week apart.
    fn deck_reviewed(cards: usize, reps: usize) -> Builder {
        let mut builder = Builder::new();

        for card in 0..cards {
            let id = CardId::new(format!("card-{card}"));
            builder = builder.push(
                0,
                OpKind::CardCreated {
                    card: id.clone(),
                    concept: concept(),
                    source: None,
                    prompt: "p".into(),
                    answer: "a".into(),
                },
            );
            for rep in 0..reps {
                builder = builder.push(
                    (rep as i64) * 7,
                    OpKind::CardReviewed {
                        card: id.clone(),
                        grade: Grade::Good,
                        took_ms: 2_000,
                        revealed_ms: None,
                        via: None,
                    },
                );
            }
        }

        builder
    }

    #[test]
    fn a_chain_records_every_review_in_order_with_the_gap_before_it() {
        let knowledge = deck_reviewed(1, 3).build();
        let traces = knowledge.traces();

        assert_eq!(traces.len(), 1);
        let reps = &traces[0].reps;
        assert_eq!(reps.len(), 3);
        // The first has nothing before it, so its gap is zero and it scores
        // nothing; the rest carry the week that preceded them.
        assert_eq!(reps[0].elapsed_days, 0.0);
        assert!((reps[1].elapsed_days - 7.0).abs() < 1e-9);
        assert!((reps[2].elapsed_days - 7.0).abs() < 1e-9);
        assert_eq!(traces[0].scorable(), 2);
    }

    #[test]
    fn a_chain_stops_at_its_cap_rather_than_sliding() {
        // The head is kept, not the tail: the early reviews are where the
        // weights are identifiable, and a sliding window is the shape that
        // turned replay quadratic once already.
        let knowledge = deck_reviewed(1, TRACE_REPS + 10).build();
        let traces = knowledge.traces();

        assert_eq!(traces[0].reps.len(), TRACE_REPS);
        // Still the *first* reviews, so the chain still starts from a card with
        // no memory state - which is what makes w0..w7 fittable at all.
        assert_eq!(traces[0].reps[0].elapsed_days, 0.0);
    }

    #[test]
    fn chains_are_rebuilt_identically() {
        // I-2. Two rebuilds of one log must agree, or a fit performed after a
        // reload would reach different weights from one performed before it.
        let builder = deck_reviewed(6, 4);
        assert_eq!(builder.build().traces(), builder.build().traces());
    }

    #[test]
    fn nothing_is_fitted_from_a_deck_this_thin() {
        // I-29 at the projection's own boundary: the silence has to survive the
        // trip through `Knowledge`, not only through `Params`.
        let knowledge = deck_reviewed(3, 5).build();
        assert_eq!(knowledge.fit_weights(crate::fsrs::Effort::default()), None);

        let (reviews, cards, reviews_needed, cards_needed) = knowledge.weight_fit_progress();
        assert_eq!((reviews, cards), (12, 3));
        assert!(reviews < reviews_needed && cards < cards_needed);
    }
}
