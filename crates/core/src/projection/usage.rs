//! What the reader allowed the app to notice about how they study - ADR-0057.
//!
//! # Why this is its own projection
//!
//! Everything else in the log is something the reader *did*: saved, wrote,
//! answered. The signals here are *how* they did it - the pause before an
//! answer is revealed, where a review was put down, which screens they open,
//! whether they answered aloud. None of it is recorded until
//! `ObservingAllowed { granted: true }`, asked once on first start (rule 4 in
//! `AGENTS.md`), and the boundary refuses a surface that tries sooner.
//!
//! # It holds the line a second time, and it forgets
//!
//! An observation that arrives while observing is off is ignored rather than
//! counted, so a merged log from a device that got it wrong cannot smuggle one
//! in. And **withdrawing the grant forgets everything this fold had
//! concluded**. The ops themselves stay in the log - nothing is ever deleted
//! (I-1), and the log is the reader's to export - but the app stops acting on
//! them the moment it is told to, which is the only honest meaning "turn it
//! off" can have.
//!
//! Every answer here is silent until it has its evidence (I-29).

use crate::ids::{CardId, ConceptId};
use crate::op::{AnswerVia, Op, OpKind, Place};
use crate::projection::Projection;
use std::collections::BTreeMap;

/// Review stops kept, newest last.
///
/// The last two dozen, so a habit that changed last month is the habit
/// reported rather than one averaged away under a year of the old one.
const STOPS_KEPT: usize = 24;

/// Stops before a typical one is offered.
///
/// Five. Fewer and one interrupted evening is the whole answer.
const MIN_STOPS: usize = 5;

/// Reveal pauses kept per concept.
const REVEALS_PER_CONCEPT: usize = 12;

/// Reveal pauses kept across everything, for the baseline.
const REVEALS_KEPT: usize = 240;

/// Pauses on one concept before it is compared with anything.
const MIN_REVEALS: usize = 4;

/// Pauses overall before there is a baseline to compare against.
const MIN_BASELINE: usize = 30;

/// How much longer than usual a pause must be to count as hesitating.
///
/// Twice. Ordinary variation in how long a question takes to read sits well
/// inside that, so what clears it is a concept somebody is genuinely unsure of.
const HESITANT_RATIO: f64 = 2.0;

/// Answers before the share said aloud is reported.
const MIN_ANSWERS: u32 = 20;

/// Visits before a most-opened place is named.
const MIN_VISITS: u32 = 10;

/// What the reader allowed the app to notice, folded from the log.
#[derive(Clone, Default, PartialEq, Debug)]
pub struct Usage {
    /// Whether observing is allowed as of the last op folded.
    observing: bool,
    /// How often each place was opened.
    visits: BTreeMap<Place, u32>,
    /// Cards answered before each review was put down, newest last.
    stops: Vec<u32>,
    /// Which concept each card tests. Not an observation - it is in every
    /// card's own creation - so it is folded whether or not observing is on.
    tests: BTreeMap<CardId, ConceptId>,
    /// Recent reveal pauses per concept, in milliseconds.
    reveals: BTreeMap<ConceptId, Vec<u32>>,
    /// Recent reveal pauses across everything.
    baseline: Vec<u32>,
    /// Answers said aloud.
    voiced: u32,
    /// Answers tapped.
    tapped: u32,
}

impl Projection for Usage {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::ObservingAllowed { granted } => {
                self.observing = *granted;
                if !granted {
                    self.forget();
                }
            }

            OpKind::CardCreated { card, concept, .. } => {
                self.tests.insert(card.clone(), concept.clone());
            }

            // Everything below is an observation, and none of it counts unless
            // the reader had allowed it at the moment it happened.
            _ if !self.observing => {}

            OpKind::PlaceVisited { place } => {
                *self.visits.entry(*place).or_insert(0) += 1;
            }

            OpKind::ReviewLeft { answered, .. } => {
                self.stops.push(*answered);
                trim(&mut self.stops, STOPS_KEPT);
            }

            OpKind::CardReviewed { card, revealed_ms, via, .. } => {
                if let Some(ms) = revealed_ms {
                    if let Some(concept) = self.tests.get(card) {
                        let held = self.reveals.entry(concept.clone()).or_default();
                        held.push(*ms);
                        trim(held, REVEALS_PER_CONCEPT);
                    }
                    self.baseline.push(*ms);
                    trim(&mut self.baseline, REVEALS_KEPT);
                }
                match via {
                    Some(AnswerVia::Voice) => self.voiced = self.voiced.saturating_add(1),
                    Some(AnswerVia::Tap) => self.tapped = self.tapped.saturating_add(1),
                    None => {}
                }
            }

            _ => {}
        }
    }
}

impl Usage {
    /// Whether the reader allowed the app to notice how they study.
    ///
    /// **Defaults to false and is never inferred.** The boundary checks this
    /// before building any observing op, so the log never holds one the reader
    /// did not agree to.
    pub fn may_observe(&self) -> bool {
        self.observing
    }

    /// How often a place has been opened while observing was allowed.
    pub fn visits(&self, place: Place) -> u32 {
        self.visits.get(&place).copied().unwrap_or(0)
    }

    /// How many cards this reader usually answers before putting a review
    /// down: the median of recent stops.
    ///
    /// `None` until there have been [`MIN_STOPS`] of them. Always a number that
    /// was actually observed - the lower middle for an even count, never an
    /// average of two.
    pub fn typical_stop(&self) -> Option<u32> {
        if self.stops.len() < MIN_STOPS {
            return None;
        }
        median(&self.stops)
    }

    /// Concepts this reader pauses on far longer than on anything else before
    /// checking the answer, longest pause first, with that pause in ms.
    ///
    /// Relative to their own baseline rather than to a number, because a slow
    /// reader's every pause is long and a fast one's never is - what matters is
    /// the concept that is slow *for them*.
    pub fn hesitant(&self) -> Vec<(ConceptId, u32)> {
        if self.baseline.len() < MIN_BASELINE {
            return Vec::new();
        }
        let Some(usual) = median(&self.baseline) else {
            return Vec::new();
        };
        let usual = f64::from(usual.max(1));

        let mut out: Vec<(ConceptId, u32)> = self
            .reveals
            .iter()
            .filter(|(_, pauses)| pauses.len() >= MIN_REVEALS)
            .filter_map(|(concept, pauses)| {
                let pause = median(pauses)?;
                (f64::from(pause) >= usual * HESITANT_RATIO).then(|| (concept.clone(), pause))
            })
            .collect();
        out.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
        out
    }

    /// The share of answers said aloud, once there are enough to say.
    pub fn voice_share(&self) -> Option<f64> {
        let total = self.voiced.saturating_add(self.tapped);
        (total >= MIN_ANSWERS).then(|| f64::from(self.voiced) / f64::from(total))
    }

    /// The place opened most, once there have been enough visits to say.
    ///
    /// Ties go to the place declared first, so the answer is the same on every
    /// rebuild (I-2).
    pub fn favourite(&self) -> Option<(Place, u32)> {
        let total: u32 = self.visits.values().sum();
        if total < MIN_VISITS {
            return None;
        }
        self.visits
            .iter()
            .max_by(|a, b| a.1.cmp(b.1).then_with(|| b.0.cmp(a.0)))
            .map(|(place, count)| (*place, *count))
    }

    /// Drops everything concluded from observations.
    ///
    /// What withdrawing the grant does. `tests` survives because it is not an
    /// observation - it comes from each card's own creation.
    fn forget(&mut self) {
        self.visits.clear();
        self.stops.clear();
        self.reveals.clear();
        self.baseline.clear();
        self.voiced = 0;
        self.tapped = 0;
    }
}

/// Keeps only the newest `keep` values.
fn trim(held: &mut Vec<u32>, keep: usize) {
    if held.len() > keep {
        let excess = held.len() - keep;
        held.drain(..excess);
    }
}

/// The middle value - the lower of the two middles for an even count, so the
/// answer is always one that was actually observed.
fn median(values: &[u32]) -> Option<u32> {
    let mut sorted = values.to_vec();
    sorted.sort_unstable();
    sorted.get(sorted.len().checked_sub(1)? / 2).copied()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fsrs::Grade;
    use crate::ids::{OpId, Seq};
    use crate::op::PendingOp;
    use crate::time::Timestamp;

    struct Ops {
        ops: Vec<Op>,
        next: u64,
    }

    impl Ops {
        fn new() -> Self {
            Self { ops: Vec::new(), next: 0 }
        }

        fn push(mut self, kind: OpKind) -> Self {
            self.next += 1;
            let id = OpId::new(format!("op-{}", self.next));
            let at = Timestamp::from_millis(i64::try_from(self.next).expect("small") * 1_000);
            self.ops.push(PendingOp::new(id, at, kind).commit(Seq::new(self.next)));
            self
        }

        fn times(mut self, n: usize, kind: &OpKind) -> Self {
            for _ in 0..n {
                self = self.push(kind.clone());
            }
            self
        }

        fn usage(&self) -> Usage {
            Usage::rebuild(self.ops.iter())
        }
    }

    fn allowed(granted: bool) -> OpKind {
        OpKind::ObservingAllowed { granted }
    }

    fn visit(place: Place) -> OpKind {
        OpKind::PlaceVisited { place }
    }

    fn card(id: &str, concept: &str) -> OpKind {
        OpKind::CardCreated {
            card: CardId::new(id),
            concept: ConceptId::new(concept),
            source: None,
            prompt: "q".into(),
            answer: "a".into(),
        }
    }

    fn answered(id: &str, pause: u32, via: AnswerVia) -> OpKind {
        OpKind::CardReviewed {
            card: CardId::new(id),
            grade: Grade::Good,
            took_ms: pause + 2_000,
            revealed_ms: Some(pause),
            via: Some(via),
        }
    }

    #[test]
    fn observing_is_never_allowed_by_default() {
        assert!(!Usage::default().may_observe());
    }

    #[test]
    fn nothing_is_counted_that_arrived_before_the_reader_allowed_it() {
        let usage = Ops::new()
            .times(12, &visit(Place::Map))
            .push(OpKind::ReviewLeft { answered: 9, left: 3 })
            .usage();

        assert_eq!(usage.visits(Place::Map), 0);
        assert_eq!(usage.favourite(), None);
        assert_eq!(usage.typical_stop(), None);
    }

    #[test]
    fn once_allowed_the_place_opened_most_is_named() {
        let usage = Ops::new()
            .push(allowed(true))
            .times(7, &visit(Place::Map))
            .times(3, &visit(Place::Today))
            .usage();

        assert_eq!(usage.favourite(), Some((Place::Map, 7)));
    }

    #[test]
    fn a_typical_stop_needs_five_stops_and_is_one_that_happened() {
        let left = |answered| OpKind::ReviewLeft { answered, left: 4 };
        let four = Ops::new()
            .push(allowed(true))
            .push(left(8))
            .push(left(12))
            .push(left(9))
            .push(left(30));
        assert_eq!(four.usage().typical_stop(), None, "four stops is not a habit");

        let five = four.push(left(11));
        assert_eq!(five.usage().typical_stop(), Some(11));
    }

    #[test]
    fn a_pause_far_longer_than_usual_is_hesitation_and_an_ordinary_one_is_not() {
        let usage = Ops::new()
            .push(allowed(true))
            .push(card("easy", "quant/ratio"))
            .push(card("hard", "quant/probability"))
            .times(30, &answered("easy", 2_000, AnswerVia::Tap))
            .times(4, &answered("hard", 6_000, AnswerVia::Tap))
            .usage();

        assert_eq!(usage.hesitant(), vec![(ConceptId::new("quant/probability"), 6_000)]);
    }

    #[test]
    fn hesitation_is_silent_until_there_is_a_baseline() {
        let usage = Ops::new()
            .push(allowed(true))
            .push(card("hard", "quant/probability"))
            .times(6, &answered("hard", 9_000, AnswerVia::Tap))
            .usage();
        assert!(usage.hesitant().is_empty(), "six answers is not a baseline");
    }

    #[test]
    fn the_share_said_aloud_waits_for_twenty_answers() {
        let nineteen = Ops::new()
            .push(allowed(true))
            .push(card("c", "quant/ratio"))
            .times(10, &answered("c", 1_000, AnswerVia::Voice))
            .times(9, &answered("c", 1_000, AnswerVia::Tap));
        assert_eq!(nineteen.usage().voice_share(), None);

        let twenty = nineteen.push(answered("c", 1_000, AnswerVia::Tap));
        assert_eq!(twenty.usage().voice_share(), Some(0.5));
    }

    #[test]
    fn withdrawing_forgets_what_was_concluded_and_stops_counting() {
        let usage = Ops::new()
            .push(allowed(true))
            .times(12, &visit(Place::Map))
            .times(6, &OpKind::ReviewLeft { answered: 10, left: 2 })
            .push(allowed(false))
            .times(12, &visit(Place::Path))
            .usage();

        assert!(!usage.may_observe());
        assert_eq!(usage.visits(Place::Map), 0, "taking it back makes the app forget");
        assert_eq!(usage.visits(Place::Path), 0, "and nothing after it counts");
        assert_eq!(usage.typical_stop(), None);
        assert_eq!(usage.favourite(), None);
    }

    #[test]
    fn rebuilding_twice_gives_the_same_answer() {
        let ops = Ops::new()
            .push(allowed(true))
            .push(card("c", "quant/ratio"))
            .times(3, &visit(Place::Review))
            .times(5, &answered("c", 1_500, AnswerVia::Voice))
            .push(OpKind::ReviewLeft { answered: 5, left: 5 });
        assert_eq!(ops.usage(), ops.usage());
    }
}
