//! Progressive disclosure - which feature to offer, and when.
//!
//! Day one is four buttons. Everything else appears at the moment a detected
//! condition says the user is hitting the problem it solves.
//!
//! The ladder is **data, not control flow**. Every rung is a row in
//! [`LADDER`], so the whole disclosure policy can be read in one screen and
//! changed without touching a single branch. A feature buried in an `if` three
//! functions deep is a feature nobody can audit.
//!
//! # The rules the engine enforces
//!
//! - **Offered once.** Once a `FeatureOffered` op exists, that rung never fires
//!   again, accepted or not.
//! - **Dismissed is forever.** No second asking.
//! - **One at a time.** [`Readiness::next_offer`] returns at most one feature,
//!   so a surface physically cannot show two in a session. Two unlocks in one
//!   sitting reads as a tutorial, which is the thing this whole approach exists
//!   to avoid.
//! - **Ladder order.** When several rungs qualify at once, the lowest wins -
//!   highlighting before flashcards before the queue, because that is the order
//!   in which the concepts make sense.
//!
//! Hidden is not absent: nothing here gates a feature. A surface is free to
//! expose everything from settings, and should. This decides only what to
//! *volunteer*.

use crate::ids::{CaptureId, CardId, ConceptId};
use crate::op::{CaptureKind, Feature, Op, OpKind, TriageState};
use crate::projection::{Knowledge, Projection, Temperature};
use crate::time::Now;
use std::collections::{BTreeMap, BTreeSet};

/// A detectable condition that makes a feature worth offering.
///
/// Each variant is something a user is visibly doing or visibly struggling
/// with - never a milestone, a timer, or a day count for its own sake.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Trigger {
    /// Enough saved that skimming has become a problem.
    CapturesSaved(u32),
    /// Marking things up, which is one step from wanting to remember them.
    HighlightsMade(u32),
    /// Has reviewed at least this many cards.
    CardsReviewed(u32),
    /// Enough of the map is lit for it to be worth looking at.
    ConceptsLit(u32),
    /// The same card has been failed this many times - the strongest signal in
    /// the system that something underneath is missing.
    SameCardFailed(u32),
    /// Something previously learned is measurably slipping.
    SomethingCooling,
    /// The inbox has become a backlog.
    InboxUnread(u32),
    /// Saving video, which needs a different queue than articles.
    VideosSaved(u32),
    /// Has written something of their own.
    NotesWritten(u32),
    /// Has been active on this many distinct days.
    ActiveDays(u32),
    /// Preparing for this many exams.
    ExamsChosen(u32),
}

/// One rung: a condition, and what it earns.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Rung {
    /// Position on the ladder. Lower fires first when several qualify.
    pub position: u8,
    /// What must be true.
    pub trigger: Trigger,
    /// What becomes visible.
    pub feature: Feature,
}

/// The whole disclosure policy, in ladder order.
///
/// Two rungs from the design are deliberately absent, because honest triggers
/// for them do not exist in the op schema yet and a guessed proxy would be
/// worse than a missing rung:
///
/// - *Roadmap lens after opening the map three times* needs a "map opened"
///   signal. There is no such op. `ConceptsLit(20)` stands in below, which is a
///   proxy, and it is marked as one.
/// - *Suggested links after five notes with no links* needs a `LinkCreated` op.
///   Adding one requires an ADR, so the rung waits.
pub const LADDER: &[Rung] = &[
    Rung { position: 1, trigger: Trigger::CapturesSaved(5), feature: Feature::Highlighting },
    Rung { position: 2, trigger: Trigger::HighlightsMade(3), feature: Feature::Flashcards },
    Rung { position: 3, trigger: Trigger::CardsReviewed(1), feature: Feature::ReviewQueue },
    // **A chosen roadmap, not lit concepts** - and the history of this rung is
    // the argument.
    //
    // It was ten, chosen when the destination was a hashed sky of *touched*
    // concepts and nothing else: a sky of two stars is not worth a tab. Ten
    // took several real sessions to reach, so the screen the whole product is a
    // metaphor for was invisible for a week. It was lowered to three for that
    // reason.
    //
    // ADR-0036 then made the map draw the **whole syllabus**, most of it unlit,
    // rather than only what has been touched - and that removed the premise
    // both numbers rested on. There is a world to look at the moment a roadmap
    // is in scope, and gating it behind lighting anything means a reader who
    // has just chosen a syllabus is told there is no map of it.
    //
    // So the trigger is the thing that actually creates the world.
    Rung { position: 4, trigger: Trigger::ExamsChosen(1), feature: Feature::Map },
    // Proxy: the real signal is "opened the map three times". See above.
    Rung { position: 5, trigger: Trigger::ConceptsLit(20), feature: Feature::RoadmapLens },
    Rung {
        position: 6,
        trigger: Trigger::SameCardFailed(3),
        feature: Feature::PrerequisiteDiagnosis,
    },
    Rung { position: 7, trigger: Trigger::SomethingCooling, feature: Feature::DecayView },
    Rung { position: 8, trigger: Trigger::InboxUnread(20), feature: Feature::TriageTools },
    Rung { position: 9, trigger: Trigger::VideosSaved(3), feature: Feature::WatchQueue },
    Rung { position: 10, trigger: Trigger::NotesWritten(1), feature: Feature::Linking },
    Rung { position: 12, trigger: Trigger::ActiveDays(30), feature: Feature::ProgressOverTime },
    Rung { position: 13, trigger: Trigger::ExamsChosen(2), feature: Feature::SubjectFilters },
    Rung { position: 14, trigger: Trigger::ActiveDays(14), feature: Feature::FreeRecall },
    Rung { position: 15, trigger: Trigger::ConceptsLit(40), feature: Feature::OverlapView },
];

/// Counters folded from the op log.
///
/// A projection: pure, no clock. The one time-dependent trigger
/// ([`Trigger::SomethingCooling`]) is resolved in [`Readiness::next_offer`],
/// which takes [`Now`] and is therefore a Query.
#[derive(Clone, Default, Debug)]
pub struct Readiness {
    captures_saved: u32,
    videos_saved: u32,
    highlights_live: u32,
    cards_reviewed: u32,
    notes_written: u32,
    lapses_per_card: BTreeMap<CardId, u32>,
    inbox: BTreeSet<CaptureId>,
    concepts_lit: BTreeSet<ConceptId>,
    /// Which concept each card tests, so a review can light one.
    ///
    /// Kept here rather than asked of `Knowledge` because this projection is a
    /// pure fold with no clock and no view of its siblings, and the mapping is
    /// carried by an op it already sees.
    concept_of_card: BTreeMap<CardId, ConceptId>,
    exams_chosen: BTreeSet<crate::ids::ExamId>,
    active_days: BTreeSet<i64>,
    offered: BTreeSet<Feature>,
    dismissed: BTreeSet<Feature>,
    enabled: BTreeSet<Feature>,
    /// The latest word on each feature: `true` for `FeatureEnabled`, `false`
    /// for `FeatureDismissed`. Only a switch reads it (ADR-0131); the ladder's
    /// features keep the sets above, where a dismissal after an enabling never
    /// turned anything off.
    latest: BTreeMap<Feature, bool>,
}

impl Projection for Readiness {
    fn apply(&mut self, op: &Op) {
        // Every op counts towards activity, so a day of pure reading still
        // registers as a day the user showed up.
        self.active_days.insert(op.at.as_millis().div_euclid(86_400_000));

        match &op.kind {
            OpKind::CaptureSaved { capture, kind, .. } => {
                self.captures_saved = self.captures_saved.saturating_add(1);
                if *kind == CaptureKind::Video {
                    self.videos_saved = self.videos_saved.saturating_add(1);
                }
                // A capture starts in the inbox without needing a triage op.
                self.inbox.insert(capture.clone());
            }

            OpKind::CaptureTriaged { capture, state } => match state {
                TriageState::Inbox => {
                    self.inbox.insert(capture.clone());
                }
                TriageState::Later | TriageState::Archived => {
                    self.inbox.remove(capture);
                }
            },

            OpKind::HighlightAdded { .. } => {
                self.highlights_live = self.highlights_live.saturating_add(1);
            }
            OpKind::HighlightRemoved { .. } => {
                self.highlights_live = self.highlights_live.saturating_sub(1);
            }

            OpKind::ConceptTouched { concept, .. } => {
                self.concepts_lit.insert(concept.clone());
            }

            OpKind::CardCreated { card, concept, .. } => {
                self.concept_of_card.insert(card.clone(), concept.clone());
            }

            OpKind::CardReviewed { card, grade, .. } => {
                self.cards_reviewed = self.cards_reviewed.saturating_add(1);
                if grade.is_lapse() {
                    *self.lapses_per_card.entry(card.clone()).or_insert(0) += 1;
                }
                // **Answering a card lights its concept.**
                //
                // `concepts_lit` used to be fed by `ConceptTouched` alone - an
                // op no surface has ever written. The count was therefore zero
                // for every real reader, and the three rungs that depend on it
                // (the map at 10, the roadmap lens at 20, the overlap view at
                // 40) could not fire on any device. Somebody could master a
                // dozen concepts over five weeks and never be shown the map.
                //
                // Reviewing is the strongest *met this idea* signal the log
                // has, and it is one every surface already writes.
                if let Some(concept) = self.concept_of_card.get(card) {
                    self.concepts_lit.insert(concept.clone());
                }
            }

            OpKind::NoteCreated { .. } => {
                self.notes_written = self.notes_written.saturating_add(1);
            }

            OpKind::ExamChosen { exam } => {
                self.exams_chosen.insert(exam.clone());
            }
            OpKind::ExamDropped { exam } => {
                self.exams_chosen.remove(exam);
            }

            OpKind::FeatureOffered { feature } => {
                self.offered.insert(*feature);
            }
            OpKind::FeatureDismissed { feature } => {
                self.dismissed.insert(*feature);
                self.latest.insert(*feature, false);
            }
            OpKind::FeatureEnabled { feature } => {
                self.enabled.insert(*feature);
                self.latest.insert(*feature, true);
            }

            _ => {}
        }
    }
}

impl Readiness {
    /// The one feature worth volunteering right now, if any.
    ///
    /// A Query - [`Trigger::SomethingCooling`] depends on elapsed time.
    ///
    /// Returns at most one. A surface that calls this once per session cannot
    /// accidentally stack offers, which is the whole point of returning an
    /// `Option` rather than a list.
    pub fn next_offer(&self, knowledge: &Knowledge, now: Now) -> Option<Feature> {
        LADDER
            .iter()
            .filter(|rung| !self.already_handled(rung.feature))
            .find(|rung| self.satisfies(rung.trigger, knowledge, now))
            .map(|rung| rung.feature)
    }

    /// Whether a feature has been offered, dismissed or turned on already.
    pub fn already_handled(&self, feature: Feature) -> bool {
        self.offered.contains(&feature)
            || self.dismissed.contains(&feature)
            || self.enabled.contains(&feature)
    }

    /// Whether a feature is currently on.
    pub fn is_enabled(&self, feature: Feature) -> bool {
        self.enabled.contains(&feature)
    }

    /// Whether a switched feature is on: the latest of `FeatureEnabled` and
    /// `FeatureDismissed` for it, off when neither was ever written
    /// (ADR-0131).
    pub fn is_on(&self, feature: Feature) -> bool {
        self.latest.get(&feature).copied().unwrap_or(false)
    }

    /// Whether a condition currently holds.
    ///
    /// Public so a surface can explain an offer - *"you have saved five
    /// things"* is far better than an unexplained new button.
    pub fn satisfies(&self, trigger: Trigger, knowledge: &Knowledge, now: Now) -> bool {
        match trigger {
            Trigger::CapturesSaved(n) => self.captures_saved >= n,
            Trigger::HighlightsMade(n) => self.highlights_live >= n,
            Trigger::CardsReviewed(n) => self.cards_reviewed >= n,
            Trigger::ConceptsLit(n) => self.concepts_lit.len() as u32 >= n,
            Trigger::SameCardFailed(n) => {
                self.lapses_per_card.values().any(|lapses| *lapses >= n)
            }
            Trigger::SomethingCooling => knowledge
                .concepts()
                .any(|concept| knowledge.temperature(concept, now) == Temperature::Cooling),
            Trigger::InboxUnread(n) => self.inbox.len() as u32 >= n,
            Trigger::VideosSaved(n) => self.videos_saved >= n,
            Trigger::NotesWritten(n) => self.notes_written >= n,
            Trigger::ActiveDays(n) => self.active_days.len() as u32 >= n,
            Trigger::ExamsChosen(n) => self.exams_chosen.len() as u32 >= n,
        }
    }

    /// Cards failed at least `threshold` times.
    ///
    /// Feeds prerequisite diagnosis: these are the cards where the honest answer
    /// is usually "you are missing something underneath this", not "try harder".
    pub fn repeatedly_failed(&self, threshold: u32) -> Vec<CardId> {
        self.lapses_per_card
            .iter()
            .filter(|(_, lapses)| **lapses >= threshold)
            .map(|(card, _)| card.clone())
            .collect()
    }

    /// How many captures are sitting unread.
    pub fn inbox_size(&self) -> usize {
        self.inbox.len()
    }

    /// Distinct days with any activity.
    pub fn active_days(&self) -> usize {
        self.active_days.len()
    }

    /// Features currently on.
    pub fn enabled_features(&self) -> impl Iterator<Item = &Feature> {
        self.enabled.iter()
    }

    /// Which exams the reader is preparing for, in stable order.
    ///
    /// `ExamChosen` was written, counted for one ladder rung, and then read by
    /// nothing. That is why the roadmap was empty for every reader who had not
    /// been constructed in a test: the scope is a syllabus lookup keyed on this
    /// list, and the list came only from a builder no surface ever called.
    ///
    /// Dropping removes rather than tombstones, because the question this
    /// answers is present tense. The log still holds both ops, so what somebody
    /// once intended is recoverable; the scope is about tonight.
    pub fn exams_chosen(&self) -> impl Iterator<Item = &crate::ids::ExamId> {
        self.exams_chosen.iter()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fsrs::Grade;
    use crate::ids::{ExamId, HighlightId, NoteId, OpId, Seq};
    use crate::op::{HighlightColour, PendingOp, TextAnchor, TouchDepth, TouchSource};
    use crate::time::Timestamp;

    const DAY: i64 = 86_400_000;

    fn now(day: i64) -> Now {
        Now::at(Timestamp::from_millis(day * DAY))
    }

    #[derive(Default)]
    struct Ops {
        ops: Vec<Op>,
        next: u64,
    }

    impl Ops {
        fn push(mut self, day: i64, kind: OpKind) -> Self {
            self.next += 1;
            self.ops.push(
                PendingOp::new(
                    OpId::new(format!("op-{}", self.next)),
                    Timestamp::from_millis(day * DAY),
                    kind,
                )
                .commit(Seq::new(self.next)),
            );
            self
        }

        fn readiness(&self) -> Readiness {
            Readiness::rebuild(self.ops.iter())
        }

        fn knowledge(&self) -> Knowledge {
            Knowledge::rebuild(self.ops.iter())
        }
    }

    fn saved(n: u64, kind: CaptureKind) -> OpKind {
        OpKind::CaptureSaved {
            capture: CaptureId::new(format!("cap-{n}")),
            url: format!("https://example.test/{n}"),
            title: format!("Item {n}"),
            kind,
            content_hash: format!("hash-{n}"),
            words: 500,
            seconds: None,
        }
    }

    fn highlighted(n: u64) -> OpKind {
        OpKind::HighlightAdded {
            highlight: HighlightId::new(format!("hl-{n}")),
            capture: CaptureId::new("cap-1"),
            anchor: TextAnchor {
                exact: "a:b = 3:4".into(),
                prefix: "given ".into(),
                suffix: " find".into(),
                start_hint: 0,
            },
            colour: HighlightColour::Important,
            note: None,
        }
    }

    #[test]
    fn a_fresh_user_is_offered_nothing() {
        let ops = Ops::default();
        assert_eq!(ops.readiness().next_offer(&ops.knowledge(), now(0)), None);
    }

    #[test]
    fn five_saves_earns_highlighting() {
        let mut ops = Ops::default();
        for n in 1..=5 {
            ops = ops.push(0, saved(n, CaptureKind::Article));
        }
        assert_eq!(
            ops.readiness().next_offer(&ops.knowledge(), now(0)),
            Some(Feature::Highlighting)
        );
    }

    #[test]
    fn four_saves_does_not() {
        let mut ops = Ops::default();
        for n in 1..=4 {
            ops = ops.push(0, saved(n, CaptureKind::Article));
        }
        assert_eq!(ops.readiness().next_offer(&ops.knowledge(), now(0)), None);
    }

    #[test]
    fn an_offer_is_never_repeated() {
        let mut ops = Ops::default();
        for n in 1..=5 {
            ops = ops.push(0, saved(n, CaptureKind::Article));
        }
        ops = ops.push(0, OpKind::FeatureOffered { feature: Feature::Highlighting });

        // Highlighting is spent. Nothing else qualifies yet.
        assert_eq!(ops.readiness().next_offer(&ops.knowledge(), now(0)), None);
    }

    #[test]
    fn a_dismissal_is_permanent() {
        let mut ops = Ops::default();
        for n in 1..=5 {
            ops = ops.push(0, saved(n, CaptureKind::Article));
        }
        ops = ops.push(0, OpKind::FeatureDismissed { feature: Feature::Highlighting });

        let readiness = ops.readiness();
        assert!(readiness.already_handled(Feature::Highlighting));
        assert_eq!(readiness.next_offer(&ops.knowledge(), now(0)), None);
    }

    #[test]
    fn only_one_feature_is_ever_offered_at_once() {
        // Qualify for several rungs simultaneously; the ladder still hands back
        // exactly one, and it is the lowest.
        let mut ops = Ops::default();
        for n in 1..=25 {
            ops = ops.push(0, saved(n, CaptureKind::Video));
        }
        for n in 1..=5 {
            ops = ops.push(0, highlighted(n));
        }

        let readiness = ops.readiness();
        let knowledge = ops.knowledge();

        assert!(readiness.satisfies(Trigger::CapturesSaved(5), &knowledge, now(0)));
        assert!(readiness.satisfies(Trigger::HighlightsMade(3), &knowledge, now(0)));
        assert!(readiness.satisfies(Trigger::InboxUnread(20), &knowledge, now(0)));
        assert!(readiness.satisfies(Trigger::VideosSaved(3), &knowledge, now(0)));

        assert_eq!(
            readiness.next_offer(&knowledge, now(0)),
            Some(Feature::Highlighting),
            "the lowest qualifying rung wins"
        );
    }

    #[test]
    fn removing_highlights_lowers_the_count_again() {
        let ops = Ops::default()
            .push(0, highlighted(1))
            .push(0, highlighted(2))
            .push(0, highlighted(3))
            .push(1, OpKind::HighlightRemoved { highlight: HighlightId::new("hl-3") });

        let readiness = ops.readiness();
        assert!(!readiness.satisfies(Trigger::HighlightsMade(3), &ops.knowledge(), now(1)));
    }

    #[test]
    fn triaging_out_of_the_inbox_shrinks_the_backlog() {
        let ops = Ops::default()
            .push(0, saved(1, CaptureKind::Article))
            .push(0, saved(2, CaptureKind::Article))
            .push(
                1,
                OpKind::CaptureTriaged {
                    capture: CaptureId::new("cap-1"),
                    state: TriageState::Archived,
                },
            );

        assert_eq!(ops.readiness().inbox_size(), 1);
    }

    #[test]
    fn failing_one_card_three_times_earns_prerequisite_diagnosis() {
        // Rung 6 - the most valuable feature in the product, offered at the
        // exact moment of maximum frustration.
        let mut ops = Ops::default()
            .push(0, OpKind::FeatureOffered { feature: Feature::Highlighting })
            .push(0, OpKind::FeatureOffered { feature: Feature::Flashcards })
            .push(0, OpKind::FeatureOffered { feature: Feature::ReviewQueue })
            .push(0, OpKind::FeatureOffered { feature: Feature::Map })
            .push(0, OpKind::FeatureOffered { feature: Feature::RoadmapLens });

        for day in 0..3 {
            ops = ops.push(
                day,
                OpKind::CardReviewed {
                    card: CardId::new("card-1"),
                    grade: Grade::Again,
                    took_ms: 9_000,
                    revealed_ms: None,
                    via: None,
                },
            );
        }

        let readiness = ops.readiness();
        assert_eq!(readiness.repeatedly_failed(3), vec![CardId::new("card-1")]);
        assert_eq!(
            readiness.next_offer(&ops.knowledge(), now(3)),
            Some(Feature::PrerequisiteDiagnosis)
        );
    }

    #[test]
    fn failures_spread_across_cards_do_not_trigger_diagnosis() {
        // Three different cards failed once each is ordinary. The same card
        // three times is a missing prerequisite.
        let mut ops = Ops::default();
        for n in 1..=3 {
            ops = ops.push(
                0,
                OpKind::CardReviewed {
                    card: CardId::new(format!("card-{n}")),
                    grade: Grade::Again,
                    took_ms: 5_000,
                    revealed_ms: None,
                    via: None,
                },
            );
        }
        assert!(ops.readiness().repeatedly_failed(3).is_empty());
    }

    #[test]
    fn active_days_counts_distinct_days_not_ops() {
        let ops = Ops::default()
            .push(0, saved(1, CaptureKind::Article))
            .push(0, saved(2, CaptureKind::Article))
            .push(0, saved(3, CaptureKind::Article))
            .push(5, saved(4, CaptureKind::Article));

        assert_eq!(ops.readiness().active_days(), 2);
    }

    #[test]
    fn cooling_knowledge_earns_the_decay_view() {
        let mut ops = Ops::default();
        for rung in LADDER.iter().take_while(|r| r.position < 7) {
            ops = ops.push(0, OpKind::FeatureOffered { feature: rung.feature });
        }

        ops = ops
            .push(
                0,
                OpKind::CardCreated {
                    card: CardId::new("card-1"),
                    concept: ConceptId::new("quant/ratio"),
                    source: None,
                    prompt: "q".into(),
                    answer: "a".into(),
                },
            )
            .push(
                0,
                OpKind::ConceptTouched {
                    concept: ConceptId::new("quant/ratio"),
                    depth: TouchDepth::Encoded,
                    via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
                },
            )
            .push(
                0,
                OpKind::CardReviewed {
                    card: CardId::new("card-1"),
                    grade: Grade::Good,
                    took_ms: 1_000,
                    revealed_ms: None,
                    via: None,
                },
            );

        let readiness = ops.readiness();
        let knowledge = ops.knowledge();

        assert!(!readiness.satisfies(Trigger::SomethingCooling, &knowledge, now(0)));
        assert!(readiness.satisfies(Trigger::SomethingCooling, &knowledge, now(2_000)));
        assert_eq!(readiness.next_offer(&knowledge, now(2_000)), Some(Feature::DecayView));
    }

    #[test]
    fn a_second_exam_earns_subject_filters() {
        let mut ops = Ops::default();
        for rung in LADDER.iter().take_while(|r| r.position < 13) {
            ops = ops.push(0, OpKind::FeatureOffered { feature: rung.feature });
        }
        ops = ops
            .push(0, OpKind::ExamChosen { exam: ExamId::new("gmat") })
            .push(1, OpKind::ExamChosen { exam: ExamId::new("cat") });

        assert_eq!(
            ops.readiness().next_offer(&ops.knowledge(), now(1)),
            Some(Feature::SubjectFilters)
        );
    }

    /// **The map could not arrive on any device, and nothing failed.**
    ///
    /// `concepts_lit` was fed by `ConceptTouched` alone, and no surface has
    /// ever written that op - not the phone, not the extension. The count was
    /// therefore zero for every real reader, and the three rungs that depend on
    /// it could not fire on any device: somebody could master a dozen concepts
    /// over five weeks and never be shown the map the product is built around.
    /// Found by installing the app on an emulator and noticing the sky band
    /// missing. (The map itself no longer waits on this count at all - see
    /// ADR-0046 - but the roadmap lens and the overlap view still do.)
    #[test]
    fn answering_a_card_lights_its_concept() {
        // **The threshold is read from the ladder, and from whichever rung
        // happens to use this trigger** - not from the map's.
        //
        // It hardcoded ten, then keyed off the map's rung when that was lowered
        // to three, and broke again when ADR-0036 moved the map onto
        // `ExamsChosen`. Twice now this test has failed for a reason that has
        // nothing to do with what it proves: that *answering* a card lights its
        // concept and merely creating one does not. So it takes the lowest rung
        // that counts lit concepts, whichever feature that is.
        let (want, feature) = LADDER
            .iter()
            .find_map(|rung| match rung.trigger {
                Trigger::ConceptsLit(n) => Some((n as usize, rung.feature)),
                _ => None,
            })
            .expect("some rung arrives on a count of lit concepts");

        let mut ops = Ops::default();
        for rung in LADDER.iter().take_while(|r| r.feature != feature) {
            ops = ops.push(0, OpKind::FeatureOffered { feature: rung.feature });
        }

        for n in 0..want {
            ops = ops.push(
                0,
                OpKind::CardCreated {
                    card: CardId::new(format!("card-{n}")),
                    concept: ConceptId::new(format!("concept-{n}")),
                    source: None,
                    prompt: "q".into(),
                    answer: "a".into(),
                },
            );
        }

        // One short. The last card exists and has never been seen, which is not
        // the same as having met the idea.
        for n in 0..want - 1 {
            ops = ops.push(
                1,
                OpKind::CardReviewed {
                    card: CardId::new(format!("card-{n}")),
                    grade: Grade::Good,
                    took_ms: 1_000,
                    revealed_ms: None,
                    via: None,
                },
            );
        }
        assert_ne!(
            ops.readiness().next_offer(&ops.knowledge(), now(1)),
            Some(feature),
            "a card that was created but never answered is not a concept met"
        );

        ops = ops.push(
            1,
            OpKind::CardReviewed {
                card: CardId::new(format!("card-{}", want - 1)),
                grade: Grade::Again,
                took_ms: 1_000,
                revealed_ms: None,
                via: None,
            },
        );
        assert_eq!(
            ops.readiness().next_offer(&ops.knowledge(), now(1)),
            Some(feature),
            "answering the last one met it - and failing it still counts as met"
        );
    }

    /// Three cards on one concept is one concept.
    #[test]
    fn the_same_concept_twice_is_lit_once() {
        let mut ops = Ops::default();
        for n in 0..3 {
            ops = ops
                .push(
                    0,
                    OpKind::CardCreated {
                        card: CardId::new(format!("card-{n}")),
                        concept: ConceptId::new("the-one-concept"),
                        source: None,
                        prompt: "q".into(),
                        answer: "a".into(),
                    },
                )
                .push(
                    1,
                    OpKind::CardReviewed {
                        card: CardId::new(format!("card-{n}")),
                        grade: Grade::Good,
                        took_ms: 1_000,
                        revealed_ms: None,
                        via: None,
                    },
                );
        }
        // Rung 4 wants ten. One concept, however many cards it has, is one.
        assert_ne!(ops.readiness().next_offer(&ops.knowledge(), now(1)), Some(Feature::Map));
    }

    #[test]
    fn writing_a_note_earns_linking() {
        let mut ops = Ops::default();
        for rung in LADDER.iter().take_while(|r| r.position < 10) {
            ops = ops.push(0, OpKind::FeatureOffered { feature: rung.feature });
        }
        ops = ops.push(0, OpKind::NoteCreated { note: NoteId::new("note-1") });

        assert_eq!(
            ops.readiness().next_offer(&ops.knowledge(), now(0)),
            Some(Feature::Linking)
        );
    }

    #[test]
    fn the_ladder_is_ordered_and_offers_each_feature_once() {
        let mut positions: Vec<u8> = LADDER.iter().map(|rung| rung.position).collect();
        let sorted = {
            let mut copy = positions.clone();
            copy.sort_unstable();
            copy
        };
        assert_eq!(positions, sorted, "LADDER must be written in rung order");

        positions.dedup();
        assert_eq!(positions.len(), LADDER.len(), "rung positions must be unique");

        let features: BTreeSet<Feature> = LADDER.iter().map(|rung| rung.feature).collect();
        assert_eq!(features.len(), LADDER.len(), "a feature appears on one rung only");
    }

    #[test]
    fn rebuilding_gives_the_same_answer() {
        let ops = Ops::default()
            .push(0, saved(1, CaptureKind::Article))
            .push(1, highlighted(1))
            .push(2, OpKind::NoteCreated { note: NoteId::new("note-1") });

        let knowledge = ops.knowledge();
        assert_eq!(
            ops.readiness().next_offer(&knowledge, now(2)),
            ops.readiness().next_offer(&knowledge, now(2))
        );
    }
}
