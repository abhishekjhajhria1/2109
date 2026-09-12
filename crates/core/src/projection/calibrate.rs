//! Calibration - the four numbers the product had been guessing.
//!
//! Every scheduler ships with constants that were fitted to somebody else:
//! Anki suspends a card at eight lapses, offers twenty new cards a day, and has
//! no opinion at all about when you are too tired to keep going. Those numbers
//! are not wrong so much as **not yours**, and this projection is where they
//! stop being constants.
//!
//! ```text
//!    ops --> Calibration --> session_length    how long before you degrade
//!                        --> leech_threshold   when a card has stopped paying
//!                        --> difficulty_prior  how hard a new card starts here
//!                        --> weekly_intake     how much new is too much
//! ```
//!
//! # Why these are folds and not a model
//!
//! ADR-0017 settled the shape of learning in this codebase: deterministic,
//! explainable, microseconds, no dependencies. A net trained per user would be
//! worse at every one of these than counting is, and its training loop would
//! break I-4 the moment it touched a clock. Each answer below is a ratio of two
//! integers, and a person could check any of them by hand.
//!
//! # The rule every one of them obeys
//!
//! **A calibration that has not earned its evidence returns `None`, and the
//! caller uses the population default.** This is the honesty gate the companion
//! applies to sentences (I-23), pointed at numbers instead: a threshold derived
//! from nine reviews is not a personalisation, it is noise wearing the word
//! *personal*. Every constant below that says "before this means anything" is
//! that gate, and the tests assert the silence rather than the number.
//!
//! See ADR-0029.

use crate::fsrs::Grade;
use crate::ids::{CardId, ConceptId};
use crate::op::{Op, OpKind, TouchDepth};
use crate::projection::Projection;
use crate::time::Timestamp;
use std::collections::{BTreeMap, BTreeSet};

/// Milliseconds in a day.
const DAY_MS: i64 = 86_400_000;

/// The gap that ends a sitting.
///
/// Ten minutes. Long enough to answer the door and come back to the same
/// session, short enough that this evening and tomorrow morning are never
/// counted as one run of concentration. Measured between *reviews*, so a person
/// who reads for an hour between two cards has started a new sitting - which is
/// right, because what is being measured is a run of recall effort.
const SITTING_GAP_MS: i64 = 10 * 60 * 1000;

/// Where the counting buckets end, inclusive, with the last one open.
///
/// Coarse on purpose. The question is "does this person fall off a cliff, and
/// roughly where", and a hundred one-card buckets would answer it with a
/// hundred numbers each too small to trust.
const EDGES: [u32; 6] = [10, 20, 30, 45, 70, u32::MAX];

/// Lapse counts tracked before they are all lumped together.
///
/// Thirteen, because Anki's default leech threshold is eight and a calibration
/// that cannot see past its own default has nothing to say about it.
const LAPSE_BUCKETS: usize = 13;

/// How many days of new-concept intake are held for the pacing window.
const INTAKE_WINDOW_DAYS: i64 = 7;

/// Reviews needed inside a bucket before its rate is evidence.
///
/// Thirty is where a proportion's 95% interval is roughly plus or minus 18
/// points at p = 0.5 - wide, but narrow enough to see a cliff. Two buckets
/// either side of a threshold both need it, which is the real bar.
const MIN_BUCKET: u32 = 30;

/// Total reviews before any of this is offered at all.
///
/// Two hundred. Below it the buckets cannot all be populated, and a session
/// length derived from one long evening is a description of that evening.
const MIN_REVIEWS: u32 = 200;

/// How far accuracy must fall before it counts as falling.
///
/// Ten points. Smaller than this and it is the noise the interval above admits
/// to; much larger and a real, gradual decline never trips it.
const DROP: f64 = 0.10;

/// One (right, total) tally.
#[derive(Clone, Copy, Default, PartialEq, Eq, Debug)]
struct Tally {
    right: u32,
    total: u32,
}

impl Tally {
    fn saw(&mut self, remembered: bool) {
        self.total = self.total.saturating_add(1);
        if remembered {
            self.right = self.right.saturating_add(1);
        }
    }

    /// The rate, or `None` when there is not enough of it to divide.
    fn rate(self, floor: u32) -> Option<f64> {
        (self.total >= floor).then(|| f64::from(self.right) / f64::from(self.total))
    }

    fn plus(mut self, other: Tally) -> Tally {
        self.right = self.right.saturating_add(other.right);
        self.total = self.total.saturating_add(other.total);
        self
    }
}

/// What the product had been guessing, folded from what actually happened.
///
/// Bounded in everything but concept count: six position buckets, thirteen
/// lapse buckets, six intake buckets and a seven-day ring, however long
/// somebody studies for. The per-concept and per-card maps grow with the
/// syllabus rather than with the log, which is the shape [`Knowledge`] already
/// has.
///
/// [`Knowledge`]: crate::projection::Knowledge
#[derive(Clone, Default, Debug)]
pub struct Calibration {
    /// Accuracy by how deep into a sitting the review was.
    by_position: [Tally; EDGES.len()],
    /// Accuracy by how many times that card had already been failed.
    by_lapses: [Tally; LAPSE_BUCKETS],
    /// Lapses and reviews per concept, for the difficulty prior.
    by_concept: BTreeMap<ConceptId, Tally>,
    /// Accuracy by how much new material arrived in the preceding week.
    by_intake: [Tally; EDGES.len()],

    /// Lapses each card has taken so far. The fold's own count, because
    /// `by_lapses` needs it *at the moment of the review* and a projection may
    /// not reach into another one.
    lapses: BTreeMap<CardId, u32>,
    /// Which concept each card tests.
    tests: BTreeMap<CardId, ConceptId>,

    /// When the last review happened, for cutting sittings.
    last_review: Option<Timestamp>,
    /// How many reviews into the current sitting we are.
    position: u32,

    /// Concepts met at all, so a first encounter is recognisable as one.
    met: BTreeSet<ConceptId>,
    /// New concepts per day number, trimmed to the trailing window.
    intake: BTreeMap<i64, u32>,

    /// Every review, for the gate.
    reviews: u32,
}

impl Projection for Calibration {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::CardCreated { card, concept, .. } => {
                self.tests.insert(card.clone(), concept.clone());
            }

            OpKind::ConceptTouched { concept, depth, .. } => {
                // A first *encoded* touch is the arrival of new material. A
                // `Seen` touch is a name going past on a page, not an intake
                // decision, and counting it would make a day of reading look
                // like a day of study.
                if *depth == TouchDepth::Encoded && self.met.insert(concept.clone()) {
                    let day = op.at.as_millis().div_euclid(DAY_MS);
                    *self.intake.entry(day).or_insert(0) += 1;
                    self.intake.retain(|held, _| *held > day - INTAKE_WINDOW_DAYS * 2);
                }
            }

            OpKind::CardReviewed { card, grade, .. } => {
                self.reviews = self.reviews.saturating_add(1);
                let remembered = !grade.is_lapse();

                // -- where in the sitting -------------------------------------
                //
                // Ops fold in sequence order, which is not necessarily
                // wall-clock order (I-13). A review arriving out of order would
                // otherwise report a negative gap; treating any non-positive
                // gap as "still in this sitting" keeps a merged log from
                // inventing fatigue that never happened.
                let gap = self.last_review.map(|last| op.at.as_millis() - last.as_millis());
                self.position = match gap {
                    Some(ms) if ms <= SITTING_GAP_MS => self.position.saturating_add(1),
                    _ => 1,
                };
                self.last_review = Some(op.at);
                self.by_position[bucket_of(self.position)].saw(remembered);

                // -- how many times this card has beaten them already ---------
                let taken = self.lapses.entry(card.clone()).or_insert(0);
                let before = usize::try_from(*taken).unwrap_or(usize::MAX);
                self.by_lapses[before.min(LAPSE_BUCKETS - 1)].saw(remembered);
                if *grade == Grade::Again {
                    *taken = taken.saturating_add(1);
                }

                // -- which concept -------------------------------------------
                if let Some(concept) = self.tests.get(card) {
                    self.by_concept.entry(concept.clone()).or_default().saw(remembered);
                }

                // -- how much new arrived in the week before this -------------
                let day = op.at.as_millis().div_euclid(DAY_MS);
                let recent: u32 = self
                    .intake
                    .range(day - INTAKE_WINDOW_DAYS..=day)
                    .map(|(_, count)| *count)
                    .sum();
                self.by_intake[bucket_of(recent)].saw(remembered);
            }

            _ => {}
        }
    }
}

/// Which bucket a count falls in.
fn bucket_of(count: u32) -> usize {
    EDGES.iter().position(|edge| count <= *edge).unwrap_or(EDGES.len() - 1)
}

/// Walks buckets left to right and reports the first one that has fallen away
/// from the first bucket by [`DROP`].
///
/// Shared by all three cliff-finders, because they are the same question asked
/// of three different tallies, and three copies of it would drift apart. It
/// returns `None` rather than a guess in two distinct cases the caller does not
/// need to tell apart: nothing fell, and there is not enough to say. Both mean
/// *use the population default*.
fn cliff(buckets: &[Tally]) -> Option<usize> {
    let first = buckets.first()?.rate(MIN_BUCKET)?;
    for (index, tally) in buckets.iter().enumerate().skip(1) {
        // A bucket too thin to divide ends the walk. Reporting the last edge
        // that did hold up would dress a shortage of evidence as a finding -
        // somebody who has simply never studied that deep into a sitting would
        // be told they fall off there.
        let rate = tally.rate(MIN_BUCKET)?;
        if first - rate >= DROP {
            return Some(index);
        }
    }
    None
}

impl Calibration {
    /// How many cards into a sitting this person's accuracy falls away.
    ///
    /// `None` until there is enough history, and `None` again when it never
    /// falls - which is a real answer and not a failure. Somebody whose
    /// eightieth card is as good as their eighth does not have a session
    /// length, and inventing one would end sessions that were going fine.
    ///
    /// The number is the **end of the last bucket that held up**, so it is a
    /// length a plan can offer rather than the point of collapse.
    pub fn session_length(&self) -> Option<u32> {
        self.ready()?;
        cliff(&self.by_position).map(|index| EDGES[index - 1])
    }

    /// How many times a card may be failed before more attempts stop paying.
    ///
    /// The honest form of a leech threshold. Anki's constant eight says nothing
    /// about you; this says *at N failures your own chance of getting this one
    /// right has stopped improving*, which is the only thing that makes taking
    /// a card away defensible rather than merely tidy.
    ///
    /// `None` when the evidence is thin, and `None` when the rate never falls -
    /// somebody who does eventually crack every card should never have one
    /// removed.
    pub fn leech_threshold(&self) -> Option<u32> {
        self.ready()?;
        cliff(&self.by_lapses).and_then(|index| u32::try_from(index).ok())
    }

    /// How many new concepts a week this person absorbs without their existing
    /// recall paying for it.
    ///
    /// The direction is easy to get backwards and matters: this is not "how
    /// much did you learn". It is **how much new material was arriving in the
    /// week before a review, and did that review go worse**. Intake is the
    /// cause and recall is the effect, so the window looks backwards from each
    /// review rather than forwards from each day - which is also the only
    /// version of it a streaming fold can compute without seeing the future.
    ///
    /// `None` when nothing degrades, meaning their pace is not the limit.
    pub fn weekly_intake(&self) -> Option<u32> {
        self.ready()?;
        cliff(&self.by_intake).map(|index| EDGES[index - 1])
    }

    /// How hard a *new* card in this concept should start, as a multiple of
    /// this person's own average.
    ///
    /// Above 1 means this concept has beaten them more often than things
    /// generally do. FSRS starts every new card at a population `D0(grade)`,
    /// which is the right prior about a stranger and the wrong one about
    /// somebody who has failed conditional probability eleven times: their next
    /// card in it is not average, and starting it as though it were spends a
    /// week rediscovering what the log already holds.
    ///
    /// `None` for a concept with too little history, which is most of them and
    /// is fine - the caller falls back to the population default.
    pub fn difficulty_prior(&self, concept: &ConceptId) -> Option<f64> {
        self.ready()?;
        let overall = self.overall()?;
        let here = self.by_concept.get(concept)?.rate(MIN_BUCKET)?;
        // A ratio of *failure* rates, so "harder than usual" is a number above
        // one. Guarded against somebody who has never once failed anything, for
        // whom the ratio is undefined rather than infinite.
        let missed = 1.0 - overall;
        (missed > f64::EPSILON).then(|| (1.0 - here) / missed)
    }

    /// This person's recall rate across everything.
    pub fn overall(&self) -> Option<f64> {
        self.by_position
            .iter()
            .fold(Tally::default(), |sum, tally| sum.plus(*tally))
            .rate(MIN_BUCKET)
    }

    /// How many reviews have been folded.
    ///
    /// Exposed because every gate above is silent, and a surface asking *why it
    /// said nothing* deserves a better answer than none.
    pub fn reviews(&self) -> u32 {
        self.reviews
    }

    /// New concepts taken in over the seven days ending today.
    ///
    /// The other half of [`Calibration::weekly_intake`]: that says where this
    /// person's recall starts paying for new material, and this says how much
    /// has arrived lately, so the two can be compared. A Query rather than part
    /// of the fold, because "this week" needs the clock and `apply` may not
    /// have one (I-4).
    pub fn intake_this_week(&self, now: crate::time::Now) -> u32 {
        let today = now.instant().as_millis().div_euclid(DAY_MS);
        self.intake.range(today - INTAKE_WINDOW_DAYS + 1..=today).map(|(_, count)| *count).sum()
    }

    /// Whether there is enough history for any of this to be offered.
    fn ready(&self) -> Option<()> {
        (self.reviews >= MIN_REVIEWS).then_some(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{PendingOp, TouchSource};

    const MINUTE: i64 = 60_000;

    /// A log builder that thinks in minutes, because everything this projection
    /// measures is about how close together two reviews were.
    #[derive(Default)]
    struct Ops {
        ops: Vec<Op>,
        next: u64,
        at: i64,
    }

    impl Ops {
        fn push(mut self, kind: OpKind) -> Self {
            self.next += 1;
            self.ops.push(
                PendingOp::new(
                    OpId::new(format!("op-{}", self.next)),
                    Timestamp::from_millis(self.at),
                    kind,
                )
                .commit(Seq::new(self.next)),
            );
            self
        }

        fn wait(mut self, minutes: i64) -> Self {
            self.at += minutes * MINUTE;
            self
        }

        fn card(self, id: &str, concept: &str) -> Self {
            self.push(OpKind::CardCreated {
                card: CardId::new(id.to_string()),
                concept: ConceptId::new(concept.to_string()),
                source: None,
                prompt: "q".into(),
                answer: "a".into(),
            })
        }

        fn met(self, concept: &str) -> Self {
            self.push(OpKind::ConceptTouched {
                concept: ConceptId::new(concept.to_string()),
                depth: TouchDepth::Encoded,
                via: TouchSource::Workings,
            })
        }

        fn review(self, id: &str, grade: Grade) -> Self {
            self.push(OpKind::CardReviewed {
                card: CardId::new(id.to_string()),
                grade,
                took_ms: 4_000,
                revealed_ms: None,
                via: None,
            })
        }

        /// `count` reviews a minute apart, `right` of them remembered, and the
        /// misses **spread evenly through the run**.
        ///
        /// The spread is the point. Putting the misses at the end is a cliff,
        /// and a fixture that does it by accident tests the opposite of what it
        /// says it does - which is how the first draft of
        /// `a_reader_who_never_degrades_has_no_session_length` came to describe
        /// a reader who degrades sharply at card 73.
        fn sitting(mut self, id: &str, count: u32, right: u32) -> Self {
            for i in 0..count {
                self = self.review(id, grade((i * right) % count < right)).wait(1);
            }
            self
        }

        /// One card taken up to `levels` lapses, passing `pass` times at each
        /// level before failing out of it, then failing `after` times straight.
        ///
        /// A card's lapse count only moves when it is failed, so the review
        /// that leaves a level is always a failure: a level where it passes
        /// four times before dropping through reads 4/5, not 4/4.
        fn ladder(mut self, id: &str, levels: u32, pass: u32, after: u32) -> Self {
            self = self.card(id, "k1");
            for _ in 0..levels {
                for _ in 0..pass {
                    self = self.review(id, Grade::Good).wait(30);
                }
                self = self.review(id, Grade::Again).wait(30);
            }
            for _ in 0..after {
                self = self.review(id, Grade::Again).wait(30);
            }
            self
        }

        fn build(&self) -> Calibration {
            Calibration::rebuild(self.ops.iter())
        }
    }

    fn grade(right: bool) -> Grade {
        if right {
            Grade::Good
        } else {
            Grade::Again
        }
    }

    #[test]
    fn nothing_is_offered_before_there_is_enough_to_offer() {
        // The whole point of the gate. A hundred and ninety-nine reviews of
        // somebody who visibly falls apart is still not a finding, because the
        // buckets behind it cannot all have filled.
        let mut ops = Ops::default().card("c1", "k1");
        for i in 0..(MIN_REVIEWS - 1) {
            ops = ops.review("c1", grade(i % 2 == 0)).wait(1);
        }
        let calibration = ops.build();

        assert_eq!(calibration.reviews(), MIN_REVIEWS - 1);
        assert_eq!(calibration.session_length(), None);
        assert_eq!(calibration.leech_threshold(), None);
        assert_eq!(calibration.weekly_intake(), None);
        assert_eq!(calibration.difficulty_prior(&ConceptId::new("k1")), None);
    }

    #[test]
    fn a_reader_who_never_degrades_has_no_session_length() {
        // Not a failure to find one - a finding. Handing this person a cap
        // would end sessions that were going perfectly well, which is what a
        // "sensible default" of twenty would have shipped.
        let mut ops = Ops::default().card("c1", "k1");
        for _ in 0..10 {
            ops = ops.sitting("c1", 80, 72).wait(600);
        }
        let calibration = ops.build();

        assert!(calibration.reviews() >= MIN_REVIEWS);
        assert_eq!(calibration.session_length(), None);
    }

    #[test]
    fn a_reader_who_falls_off_a_cliff_is_told_where() {
        // Strong early, poor past thirty. The answer is the end of the last
        // bucket that held up, so it is a length to offer rather than the point
        // things collapsed at.
        let mut ops = Ops::default().card("c1", "k1");
        for _ in 0..10 {
            for i in 0..60u32 {
                let ok = if i < 30 { i % 10 != 0 } else { i % 2 == 0 };
                ops = ops.review("c1", grade(ok)).wait(1);
            }
            ops = ops.wait(600);
        }
        let calibration = ops.build();

        assert_eq!(calibration.session_length(), Some(30));
    }

    #[test]
    fn a_gap_starts_a_new_sitting_and_the_count_starts_again() {
        // Twenty cards, a lunch break, twenty more is not a forty-card sitting.
        // Getting this wrong reports fatigue for anybody who studies twice a
        // day, which is most people with a job.
        let calibration = Ops::default()
            .card("c1", "k1")
            .sitting("c1", 20, 20)
            .wait(45)
            .sitting("c1", 20, 20)
            .build();

        assert_eq!(calibration.by_position[2].total, 0, "nothing reached the third bucket");
        assert_eq!(calibration.by_position[0].total + calibration.by_position[1].total, 40);
    }

    #[test]
    fn a_review_arriving_out_of_order_does_not_invent_a_sitting() {
        // I-13: ops may arrive out of wall-clock order after a merge, and a
        // negative gap must not read as "a long time passed".
        let mut ops = Ops::default().card("c1", "k1").sitting("c1", 5, 5);
        ops.at -= 60 * MINUTE;
        let calibration = ops.review("c1", Grade::Good).build();

        assert_eq!(
            calibration.by_position[0].total, 6,
            "the sixth continued the sitting rather than starting a second one"
        );
    }

    #[test]
    fn a_card_that_keeps_being_failed_sets_a_threshold_below_ankis_eight() {
        // Fresh cards go well; a card already failed four times does not. The
        // number is this person's, and it is nothing like the constant that
        // would otherwise have been used.
        // Four out of five at every level up to the fourth lapse, and nothing
        // at all after it.
        let mut ops = Ops::default();
        for card in 0..40 {
            ops = ops.ladder(&format!("c{card}"), 4, 4, 8);
        }
        let calibration = ops.build();

        assert_eq!(calibration.by_lapses[0].rate(MIN_BUCKET), Some(0.8), "fresh cards go well");
        assert_eq!(
            calibration.by_lapses[4].rate(MIN_BUCKET),
            Some(0.0),
            "the fifth attempt does not"
        );
        assert_eq!(calibration.leech_threshold(), Some(4));
    }

    #[test]
    fn a_reader_who_eventually_cracks_everything_never_loses_a_card() {
        // The failure mode that matters. A threshold is a licence to take
        // something away, and it must not fire for somebody whose tenth attempt
        // is as good as their first.
        // Four out of five at *every* level, all the way to twelve lapses. The
        // eleventh attempt is as good as the first, so there is no point at
        // which more attempts have stopped paying.
        let mut ops = Ops::default();
        for card in 0..40 {
            ops = ops.ladder(&format!("c{card}"), 12, 4, 0);
        }
        let calibration = ops.build();

        assert_eq!(calibration.by_lapses[0].rate(MIN_BUCKET), Some(0.8));
        assert_eq!(
            calibration.by_lapses[8].rate(MIN_BUCKET),
            Some(0.8),
            "past Anki's constant"
        );
        assert_eq!(calibration.leech_threshold(), None);
    }

    #[test]
    fn a_concept_that_beats_them_reports_a_prior_above_one() {
        // The number FSRS would otherwise have taken from the population.
        let mut ops = Ops::default().card("easy", "k-easy").card("hard", "k-hard");
        for i in 0..150 {
            ops = ops.review("easy", grade(i % 10 != 0)).wait(30);
            ops = ops.review("hard", grade(i % 2 == 0)).wait(30);
        }
        let calibration = ops.build();

        let easy = calibration.difficulty_prior(&ConceptId::new("k-easy")).unwrap();
        let hard = calibration.difficulty_prior(&ConceptId::new("k-hard")).unwrap();

        assert!(
            easy < 1.0,
            "the concept they rarely miss is easier than their average: {easy}"
        );
        assert!(hard > 1.0, "the concept that beats them is harder than their average: {hard}");
        assert!(hard > easy * 2.0, "and the two are not close: {easy} against {hard}");
    }

    #[test]
    fn a_concept_with_no_history_falls_back_rather_than_guessing() {
        let mut ops = Ops::default().card("c1", "k1");
        for i in 0..MIN_REVIEWS {
            ops = ops.review("c1", grade(i % 5 != 0)).wait(30);
        }
        let calibration = ops.build();

        assert!(calibration.difficulty_prior(&ConceptId::new("k1")).is_some());
        assert_eq!(calibration.difficulty_prior(&ConceptId::new("never-seen")), None);
    }

    #[test]
    fn only_an_encoded_touch_counts_as_new_material() {
        // A name going past on a page is not an intake decision. Counting a
        // `Seen` touch would make a day of reading look like a day of study and
        // put the pacing answer out by an order of magnitude.
        let calibration = Ops::default()
            .push(OpKind::ConceptTouched {
                concept: ConceptId::new("k1"),
                depth: TouchDepth::Seen,
                via: TouchSource::Workings,
            })
            .met("k2")
            .build();

        assert_eq!(calibration.intake.values().sum::<u32>(), 1);
    }

    #[test]
    fn the_intake_window_does_not_grow_with_the_log() {
        // The one unbounded thing this projection could have been. A decade of
        // daily study is a decade of day keys unless they are trimmed.
        let mut ops = Ops::default();
        for day in 0..400 {
            ops = ops.met(&format!("k{day}")).wait(24 * 60);
        }
        let calibration = ops.build();

        assert!(
            calibration.intake.len() <= (INTAKE_WINDOW_DAYS * 2 + 1) as usize,
            "held {} days of intake",
            calibration.intake.len()
        );
    }

    #[test]
    fn intake_is_measured_backwards_from_a_review_not_forwards_from_a_day() {
        // The direction is the whole finding. Weeks that were quiet before a
        // review go well; weeks with a flood of new material before a review go
        // badly. Reversing it would report that studying hard improves recall -
        // true, and not what this number is for.
        let mut ops = Ops::default().card("c1", "k1");

        for _ in 0..6 {
            for _ in 0..40 {
                ops = ops.review("c1", Grade::Good).wait(30);
            }
            ops = ops.wait(24 * 60);
        }
        for week in 0..6 {
            for new in 0..15 {
                ops = ops.met(&format!("k-{week}-{new}"));
            }
            for i in 0..40 {
                ops = ops.review("c1", grade(i % 2 == 0)).wait(30);
            }
            ops = ops.wait(24 * 60);
        }
        let calibration = ops.build();

        assert_eq!(calibration.weekly_intake(), Some(10));
    }

    #[test]
    fn rebuilding_twice_gives_the_same_answer() {
        // I-2, for this projection.
        let mut ops = Ops::default().card("c1", "k1").card("c2", "k2");
        for i in 0..300 {
            ops = ops.met(&format!("k{i}")).review("c1", grade(i % 3 != 0)).wait(20);
        }

        let once = Calibration::rebuild(ops.ops.iter());
        let twice = Calibration::rebuild(ops.ops.iter());

        assert_eq!(once.session_length(), twice.session_length());
        assert_eq!(once.leech_threshold(), twice.leech_threshold());
        assert_eq!(once.weekly_intake(), twice.weekly_intake());
        assert_eq!(once.overall(), twice.overall());
        assert_eq!(once.reviews(), twice.reviews());
    }
}
