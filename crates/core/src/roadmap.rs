//! What to study next.
//!
//! The roadmap is where the three halves of the system meet: structure from
//! [`crate::graph::ConceptGraph`], priority from [`crate::syllabus`], and
//! personal state from [`crate::projection::Knowledge`]. None of them can answer
//! "what should I do tonight" alone.
//!
//! # The ordering rule
//!
//! Revision beats acquisition. A concept you are actively forgetting outranks
//! any new one, because you already paid for it and losing it wastes that
//! payment. Only once nothing is slipping does the roadmap reach for new
//! material, and then it prefers whatever the exam weights heavily and whatever
//! unlocks the most.
//!
//! Blocked concepts are still returned, marked with what blocks them. Hiding
//! them would make the map look smaller than the exam actually is, which is the
//! one lie this product must not tell.
//!
//! This is a Query: it takes [`Now`], because cooling is a function of elapsed
//! time. See ADR-0005 on the Projection/Query split.

use crate::graph::ConceptGraph;
use crate::ids::ConceptId;
use crate::projection::{Knowledge, Temperature};
use crate::syllabus::Weight;
use crate::time::Now;
use std::collections::BTreeMap;

/// Why a step sits where it does.
///
/// Carried on every step so the interface can explain its own ordering. A
/// roadmap that cannot say why something is next is asking for trust it has not
/// earned.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Priority {
    /// Already learned and now slipping. Costs least to recover, and recovering
    /// it protects everything built on top.
    Slipping,
    /// Every prerequisite is warm. Ready to be learned.
    Ready,
    /// Something underneath it is missing.
    Blocked,
}

/// One entry on the roadmap.
#[derive(Clone, PartialEq, Debug)]
pub struct Step {
    /// The concept.
    pub concept: ConceptId,
    /// Why it sits here.
    pub priority: Priority,
    /// How well it is currently known.
    pub temperature: Temperature,
    /// How heavily the exam tests it.
    pub weight: Weight,
    /// How many concepts this transitively opens up.
    pub unlocks: usize,
    /// Prerequisites not yet warm enough to build on. Empty unless blocked.
    pub blocked_by: Vec<ConceptId>,
    /// The ranking score. Exposed for debugging and for explaining order in the
    /// interface, not for callers to re-sort by.
    pub score: f64,
    /// Which of the followed paths need it, in the order they were chosen.
    ///
    /// Empty until [`Roadmap::for_paths`] fills it. A plan over several paths
    /// is merged into one order (ADR-0055), and this is what lets a step still
    /// say *both* or *GRE only* without the surface re-reading every syllabus
    /// to find out.
    pub paths: Vec<crate::ids::ExamId>,
}

impl Step {
    /// Whether this can be started right now.
    pub fn is_actionable(&self) -> bool {
        !matches!(self.priority, Priority::Blocked)
    }

    /// Whether this is something still to *learn*.
    ///
    /// **Actionable and unlearned are not the same question**, and conflating
    /// them put `Fractions - Mastered` under a heading that says *Next* on the
    /// home screen. `Priority::Ready` means only that nothing underneath is
    /// missing, which is as true of a concept somebody has held for a month as
    /// of one they have never opened.
    ///
    /// `Mastered` is the only temperature excluded, deliberately. `Encoded` is
    /// learned-once and genuinely still being learned; `Cooling` is the most
    /// urgent thing on the list. Only `Mastered` means *held*, and telling
    /// somebody to go and learn what they hold is the kind of false claim this
    /// product cannot afford anywhere, least of all on the screen it opens on.
    pub fn is_unlearned(&self) -> bool {
        self.is_actionable() && self.temperature != Temperature::Mastered
    }
}

/// An ordered plan through a syllabus.
#[derive(Clone, PartialEq, Debug)]
pub struct Roadmap {
    steps: Vec<Step>,
}

impl Roadmap {
    /// Builds a roadmap over the concepts in `scope`.
    ///
    /// `scope` is a merged weighting from [`crate::syllabus::SyllabusSet::merged_scope`],
    /// so a candidate sitting two exams gets one plan rather than two.
    /// Concepts absent from the graph are still ranked - a syllabus may name
    /// something no edge mentions yet, and dropping it would quietly shrink the
    /// exam.
    pub fn build(
        graph: &ConceptGraph,
        scope: &BTreeMap<ConceptId, Weight>,
        knowledge: &Knowledge,
        now: Now,
    ) -> Self {
        let mut steps: Vec<Step> = scope
            .iter()
            .map(|(concept, weight)| {
                let temperature = knowledge.temperature(concept, now);
                let unlocks = graph
                    .downstream(concept)
                    .into_iter()
                    .filter(|downstream| scope.contains_key(downstream))
                    .count();

                let blocked_by =
                    Self::cold_prerequisites(graph, scope, knowledge, concept, now);

                let priority = if temperature == Temperature::Cooling {
                    Priority::Slipping
                } else if blocked_by.is_empty() {
                    Priority::Ready
                } else {
                    Priority::Blocked
                };

                let score = Self::score(*weight, unlocks, temperature);

                Step {
                    concept: concept.clone(),
                    priority,
                    temperature,
                    weight: *weight,
                    unlocks,
                    blocked_by,
                    score,
                    paths: Vec::new(),
                }
            })
            .collect();

        // Priority first, then score descending, then id. The id tie-break is
        // not cosmetic: without it two equally-scored concepts could swap places
        // between runs, and a plan that reshuffles itself is not a plan.
        steps.sort_by(|a, b| {
            a.priority
                .cmp(&b.priority)
                .then_with(|| b.score.total_cmp(&a.score))
                .then_with(|| a.concept.cmp(&b.concept))
        });

        Self { steps }
    }

    /// Prerequisites within scope that are not warm enough to build on.
    fn cold_prerequisites(
        graph: &ConceptGraph,
        scope: &BTreeMap<ConceptId, Weight>,
        knowledge: &Knowledge,
        concept: &ConceptId,
        now: Now,
    ) -> Vec<ConceptId> {
        graph
            .prerequisites_of(concept)
            .into_iter()
            .filter(|prerequisite| scope.contains_key(prerequisite))
            .filter(|prerequisite| {
                matches!(
                    knowledge.temperature(prerequisite, now),
                    Temperature::Unlit | Temperature::Seen
                )
            })
            .collect()
    }

    /// Ranks a concept within its priority band.
    ///
    /// Weight dominates - an exam's own emphasis is better evidence than any
    /// structural measure - and leverage breaks ties among equally weighted
    /// concepts. The logarithm keeps one enormously connected concept from
    /// flattening everything else into irrelevance.
    fn score(weight: Weight, unlocks: usize, temperature: Temperature) -> f64 {
        let leverage = ((unlocks + 1) as f64).ln() + 1.0;
        let progress = match temperature {
            // Something half-learned is cheaper to finish than to start.
            Temperature::Encoded => 1.3,
            Temperature::Seen => 1.15,
            _ => 1.0,
        };
        weight.factor() * leverage * progress
    }

    /// Tells every step which of `exams` need it.
    ///
    /// A separate step rather than an argument to [`Roadmap::build`], because
    /// the order does not depend on it: which paths want a concept changes what
    /// a step *says*, never where it sits. Keeping it out of `build` keeps that
    /// true by construction, and the test below holds it there.
    pub fn for_paths(
        mut self,
        syllabi: &crate::syllabus::SyllabusSet,
        exams: &[crate::ids::ExamId],
    ) -> Self {
        for step in &mut self.steps {
            step.paths = syllabi.covering(exams, &step.concept);
        }
        self
    }

    /// Every step, in order.
    pub fn steps(&self) -> &[Step] {
        &self.steps
    }

    /// The next few things worth doing, skipping anything blocked.
    ///
    /// What the Today screen shows.
    pub fn next(&self, count: usize) -> Vec<&Step> {
        self.steps.iter().filter(|step| step.is_unlearned()).take(count).collect()
    }

    /// Steps in one priority band.
    pub fn in_band(&self, priority: Priority) -> Vec<&Step> {
        self.steps.iter().filter(|step| step.priority == priority).collect()
    }

    /// How much of the scope is mastered, from 0.0 to 1.0.
    ///
    /// Cooling deliberately does not count. Telling someone they have mastered
    /// something they are demonstrably forgetting is the kind of flattery that
    /// makes a progress bar worthless.
    pub fn mastery_fraction(&self) -> f64 {
        if self.steps.is_empty() {
            return 0.0;
        }
        let mastered =
            self.steps.iter().filter(|step| step.temperature == Temperature::Mastered).count();
        mastered as f64 / self.steps.len() as f64
    }

    /// How many concepts are in the plan.
    pub fn len(&self) -> usize {
        self.steps.len()
    }

    /// Whether the plan is empty.
    pub fn is_empty(&self) -> bool {
        self.steps.is_empty()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fsrs::Grade;
    use crate::ids::{CaptureId, CardId, OpId, Seq};
    use crate::op::{EdgeKind, Op, OpKind, PendingOp, TouchDepth, TouchSource};
    use crate::projection::Projection;
    use crate::time::Timestamp;

    const DAY: i64 = 86_400_000;

    fn c(name: &str) -> ConceptId {
        ConceptId::new(name)
    }

    fn at(day: i64) -> Timestamp {
        Timestamp::from_millis(day * DAY)
    }

    fn now(day: i64) -> Now {
        Now::at(at(day))
    }

    fn graph() -> ConceptGraph {
        let mut builder = ConceptGraph::builder();
        builder
            .edge(c("fractions"), EdgeKind::Requires, c("ratio"))
            .edge(c("ratio"), EdgeKind::Requires, c("speed"))
            .concept(c("percentages"));
        builder.build().expect("acyclic")
    }

    fn scope() -> BTreeMap<ConceptId, Weight> {
        BTreeMap::from([
            (c("fractions"), Weight::Core),
            (c("ratio"), Weight::Core),
            (c("speed"), Weight::Common),
            (c("percentages"), Weight::Rare),
        ])
    }

    struct Ops {
        ops: Vec<Op>,
        next: u64,
    }

    impl Ops {
        fn new() -> Self {
            Self { ops: Vec::new(), next: 0 }
        }

        fn push(mut self, day: i64, kind: OpKind) -> Self {
            self.next += 1;
            let id = OpId::new(format!("op-{}", self.next));
            self.ops.push(PendingOp::new(id, at(day), kind).commit(Seq::new(self.next)));
            self
        }

        fn knowledge(&self) -> Knowledge {
            Knowledge::rebuild(self.ops.iter())
        }
    }

    fn touch(concept: &str, depth: TouchDepth) -> OpKind {
        OpKind::ConceptTouched {
            concept: c(concept),
            depth,
            via: TouchSource::Capture { capture: CaptureId::new("cap") },
        }
    }

    fn card(id: &str, concept: &str) -> OpKind {
        OpKind::CardCreated {
            card: CardId::new(id),
            concept: c(concept),
            source: None,
            prompt: "q".into(),
            answer: "a".into(),
        }
    }

    fn review(id: &str, grade: Grade) -> OpKind {
        OpKind::CardReviewed {
            card: CardId::new(id),
            grade,
            took_ms: 1_000,
            revealed_ms: None,
            via: None,
        }
    }

    #[test]
    fn every_step_says_which_followed_paths_need_it_and_the_order_does_not_move() {
        use crate::ids::ExamId;
        use crate::syllabus::{Syllabus, SyllabusNode, SyllabusSet};

        let syllabi = SyllabusSet::new()
            .with(
                Syllabus::new(ExamId::new("gmat"))
                    .with(SyllabusNode::new(c("fractions"), Weight::Core))
                    .with(SyllabusNode::new(c("ratio"), Weight::Core)),
            )
            .with(
                Syllabus::new(ExamId::new("gre"))
                    .with(SyllabusNode::new(c("fractions"), Weight::Core))
                    .with(SyllabusNode::new(c("percentages"), Weight::Rare)),
            );
        let exams = [ExamId::new("gmat"), ExamId::new("gre")];

        let plain = Roadmap::build(&graph(), &scope(), &Knowledge::default(), now(0));
        let annotated = plain.clone().for_paths(&syllabi, &exams);

        let order = |roadmap: &Roadmap| {
            roadmap.steps().iter().map(|s| s.concept.clone()).collect::<Vec<_>>()
        };
        assert_eq!(order(&plain), order(&annotated), "which paths want a step never moves it");

        let paths = |name: &str| {
            annotated
                .steps()
                .iter()
                .find(|s| s.concept == c(name))
                .expect("present")
                .paths
                .clone()
        };
        assert_eq!(paths("fractions"), exams.to_vec());
        assert_eq!(paths("percentages"), vec![ExamId::new("gre")]);
        assert!(paths("speed").is_empty(), "in scope, and tested by neither followed path");
    }

    #[test]
    fn an_untouched_syllabus_starts_at_its_roots() {
        let roadmap = Roadmap::build(&graph(), &scope(), &Knowledge::default(), now(0));

        let first = &roadmap.steps()[0];
        assert_eq!(first.concept, c("fractions"));
        assert_eq!(first.priority, Priority::Ready);
    }

    #[test]
    fn concepts_behind_a_cold_prerequisite_are_blocked() {
        let roadmap = Roadmap::build(&graph(), &scope(), &Knowledge::default(), now(0));

        let speed =
            roadmap.steps().iter().find(|step| step.concept == c("speed")).expect("present");

        assert_eq!(speed.priority, Priority::Blocked);
        assert_eq!(speed.blocked_by, vec![c("ratio")]);
    }

    #[test]
    fn blocked_concepts_stay_in_the_plan() {
        // The map must never look smaller than the exam actually is.
        let roadmap = Roadmap::build(&graph(), &scope(), &Knowledge::default(), now(0));
        assert_eq!(roadmap.len(), 4);
        assert_eq!(roadmap.in_band(Priority::Blocked).len(), 2);
    }

    #[test]
    fn a_slipping_concept_outranks_everything_new() {
        // Revision beats acquisition: recovering something already paid for
        // protects everything built on top of it.
        let ops = Ops::new()
            .push(0, card("card-1", "percentages"))
            .push(0, review("card-1", Grade::Good))
            .push(1, review("card-1", Grade::Good))
            .push(4, review("card-1", Grade::Good));

        let roadmap = Roadmap::build(&graph(), &scope(), &ops.knowledge(), now(3_000));

        let first = &roadmap.steps()[0];
        assert_eq!(first.concept, c("percentages"));
        assert_eq!(first.priority, Priority::Slipping);
        assert_eq!(first.temperature, Temperature::Cooling);
        // Despite being the least examined concept in the whole syllabus.
        assert_eq!(first.weight, Weight::Rare);
    }

    #[test]
    fn warming_a_prerequisite_unblocks_what_sits_on_it() {
        let ops = Ops::new()
            .push(0, touch("fractions", TouchDepth::Encoded))
            .push(0, touch("ratio", TouchDepth::Encoded));

        let roadmap = Roadmap::build(&graph(), &scope(), &ops.knowledge(), now(0));
        let speed =
            roadmap.steps().iter().find(|step| step.concept == c("speed")).expect("present");

        assert_eq!(speed.priority, Priority::Ready);
        assert!(speed.blocked_by.is_empty());
    }

    #[test]
    fn merely_reading_about_a_prerequisite_does_not_unblock_it() {
        // Seen is exposure without effort, and building on exposure is how
        // people end up failing the thing three levels up.
        let ops = Ops::new().push(0, touch("ratio", TouchDepth::Seen));
        let roadmap = Roadmap::build(&graph(), &scope(), &ops.knowledge(), now(0));

        let speed =
            roadmap.steps().iter().find(|step| step.concept == c("speed")).expect("present");
        assert_eq!(speed.priority, Priority::Blocked);
    }

    #[test]
    fn leverage_breaks_ties_between_equally_weighted_concepts() {
        // fractions and ratio are both Core; fractions opens more.
        let roadmap = Roadmap::build(&graph(), &scope(), &Knowledge::default(), now(0));
        let order: Vec<&str> =
            roadmap.steps().iter().map(|step| step.concept.as_str()).collect();

        let fractions = order.iter().position(|id| *id == "fractions").unwrap();
        let ratio = order.iter().position(|id| *id == "ratio").unwrap();
        assert!(fractions < ratio);
    }

    #[test]
    fn next_skips_blocked_steps() {
        let roadmap = Roadmap::build(&graph(), &scope(), &Knowledge::default(), now(0));
        let next = roadmap.next(10);

        assert!(next.iter().all(|step| step.is_actionable()));
        assert_eq!(next.len(), 2);
    }

    #[test]
    fn next_does_not_offer_to_teach_what_is_already_held() {
        // **The home screen says "Next" over this list.** A concept somebody
        // has mastered is `Ready` - nothing underneath it is missing - and for
        // a while that was enough to put it under a heading promising things
        // left to learn. Telling a reader to go and learn what they hold is a
        // false claim on the screen they open first.
        let ops = Ops::new()
            .push(0, card("card-1", "fractions"))
            .push(0, review("card-1", Grade::Good))
            .push(1, review("card-1", Grade::Good))
            .push(4, review("card-1", Grade::Good));
        let knowledge = ops.knowledge();
        let roadmap = Roadmap::build(&graph(), &scope(), &knowledge, now(4));

        let held = roadmap
            .steps()
            .iter()
            .find(|step| step.concept == c("fractions"))
            .expect("present");
        assert_eq!(held.temperature, Temperature::Mastered);
        assert!(held.is_actionable(), "it is still ready - nothing blocks it");
        assert!(!held.is_unlearned(), "but it is not left to learn");

        let next: Vec<&str> =
            roadmap.next(10).iter().map(|step| step.concept.as_str()).collect();
        assert!(
            !next.contains(&"fractions"),
            "mastered concepts must not be offered as next: {next:?}"
        );
    }

    #[test]
    fn next_still_offers_something_being_learned() {
        // The line is `Mastered` and only `Mastered`. `Encoded` is
        // learned-once and genuinely still being learned, so it stays - the
        // fix must not empty the list.
        let ops = Ops::new().push(0, touch("fractions", TouchDepth::Encoded));
        let roadmap = Roadmap::build(&graph(), &scope(), &ops.knowledge(), now(0));

        let next: Vec<&str> =
            roadmap.next(10).iter().map(|step| step.concept.as_str()).collect();
        assert!(next.contains(&"fractions"), "encoded is still to learn: {next:?}");
    }

    #[test]
    fn mastery_fraction_ignores_cooling() {
        let ops = Ops::new()
            .push(0, card("card-1", "percentages"))
            .push(0, review("card-1", Grade::Good))
            .push(1, review("card-1", Grade::Good))
            .push(4, review("card-1", Grade::Good));

        let knowledge = ops.knowledge();

        let fresh = Roadmap::build(&graph(), &scope(), &knowledge, now(4));
        assert!((fresh.mastery_fraction() - 0.25).abs() < 1e-9);

        // Same log, much later. Nothing was forgotten on purpose, but the
        // progress bar must not keep claiming credit for it.
        let stale = Roadmap::build(&graph(), &scope(), &knowledge, now(3_000));
        assert_eq!(stale.mastery_fraction(), 0.0);
    }

    #[test]
    fn an_empty_scope_produces_an_empty_plan_not_a_panic() {
        let roadmap = Roadmap::build(&graph(), &BTreeMap::new(), &Knowledge::default(), now(0));
        assert!(roadmap.is_empty());
        assert_eq!(roadmap.mastery_fraction(), 0.0);
        assert!(roadmap.next(5).is_empty());
    }

    #[test]
    fn unlock_counts_stay_inside_the_scope() {
        // A concept outside the chosen exams must not inflate leverage.
        let narrow = BTreeMap::from([(c("fractions"), Weight::Core)]);
        let roadmap = Roadmap::build(&graph(), &narrow, &Knowledge::default(), now(0));
        assert_eq!(roadmap.steps()[0].unlocks, 0);
    }

    #[test]
    fn the_plan_is_deterministic() {
        let ops = Ops::new().push(0, touch("fractions", TouchDepth::Encoded));
        let knowledge = ops.knowledge();

        let first = Roadmap::build(&graph(), &scope(), &knowledge, now(10));
        let second = Roadmap::build(&graph(), &scope(), &knowledge, now(10));
        assert_eq!(first, second);
    }
}
