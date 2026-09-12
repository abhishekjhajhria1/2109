//! Per-exam overlays onto shared concepts - ADR-0003.
//!
//! A [`crate::ids::ConceptId`] is global and exam-agnostic: there is exactly one
//! "ratio and proportion" in the system. A [`SyllabusNode`] is one exam's
//! opinion about it - whether it is examined at all, how heavily, and in what
//! formats.
//!
//! That indirection is what lets GMAT, GRE and CAT share content at roughly
//! 1.3x the cost of one exam instead of 3x, and it is why a correction to a
//! concept reaches every exam at once.
//!
//! The mistake to avoid is collapsing the two. They look almost identical in a
//! struct definition, and merging them means duplicating all content per exam -
//! see `docs/known-traps.md`.

use crate::ids::{ConceptId, ExamId};
use std::collections::{BTreeMap, BTreeSet};

/// How heavily an exam tests a concept.
///
/// Ordered, so `Core > Common`. Deliberately four coarse bands rather than a
/// percentage: syllabus weighting is a judgement made from past papers, and
/// false precision in the type would invite false precision in the content.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Weight {
    /// Appears occasionally; safe to leave until late.
    Rare,
    /// Turns up most sittings.
    Occasional,
    /// Reliably present.
    Common,
    /// Cannot be skipped without losing marks.
    Core,
}

impl Weight {
    /// A multiplier for ranking. Spread widely enough that a Core concept
    /// outranks a Rare one even when the Rare one unlocks more.
    pub const fn factor(self) -> f64 {
        match self {
            Weight::Rare => 1.0,
            Weight::Occasional => 2.0,
            Weight::Common => 4.0,
            Weight::Core => 8.0,
        }
    }
}

/// The shape a question takes.
///
/// Deliberately shared across exams: a GMAT problem-solving item and a CAT
/// problem-solving item are the same skill, and pretending otherwise would
/// fragment the content again.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum QuestionFormat {
    /// Solve it and pick the answer.
    ProblemSolving,
    /// Decide whether the given statements suffice.
    DataSufficiency,
    /// Read a chart or table and answer from it.
    DataInterpretation,
    /// Compare two quantities.
    QuantComparison,
    /// Answer from a passage.
    ReadingComprehension,
    /// Evaluate an argument.
    CriticalReasoning,
    /// Fix the sentence.
    SentenceCorrection,
    /// Fill the blanks.
    TextCompletion,
    /// Arrange, group, or deduce.
    LogicalReasoning,
}

/// One exam's opinion about one concept.
#[derive(Clone, PartialEq, Debug)]
pub struct SyllabusNode {
    /// The shared concept this describes.
    pub concept: ConceptId,
    /// How heavily this exam tests it.
    pub weight: Weight,
    /// The formats it shows up in.
    pub formats: BTreeSet<QuestionFormat>,
    /// Roughly how many past papers in ten contain it. Used for ranking, and
    /// shown to the user because "appears in 8 of the last 10" is far more
    /// persuasive than a weight label.
    pub papers_in_ten: u8,
}

impl SyllabusNode {
    /// A node with a weight and nothing else known yet.
    ///
    /// Formats and past-paper frequency are refined as content is curated; a
    /// concept should be able to enter the syllabus before every field is filled.
    pub fn new(concept: ConceptId, weight: Weight) -> Self {
        Self { concept, weight, formats: BTreeSet::new(), papers_in_ten: 0 }
    }

    /// Adds a format this concept is examined in.
    pub fn in_format(mut self, format: QuestionFormat) -> Self {
        self.formats.insert(format);
        self
    }

    /// Records how many of the last ten papers contained it.
    ///
    /// Saturates at ten - a larger number means the curator miscounted, and a
    /// silently absurd frequency would skew every ranking downstream.
    pub fn seen_in(mut self, papers_in_ten: u8) -> Self {
        self.papers_in_ten = papers_in_ten.min(10);
        self
    }
}

/// One exam's whole syllabus.
#[derive(Clone, PartialEq, Debug)]
pub struct Syllabus {
    exam: ExamId,
    /// What a reader calls it: "GRE Quant", not `gre-quant`.
    ///
    /// Carried for the reason concept titles are (ADR-0026): the core now
    /// writes a sentence that names a path - "mostly GRE Quant today" - and a
    /// sentence with an id in it is a sentence nobody can read. The surface
    /// still reads the same field from the same file for its lists, so both
    /// answers come from one string. `None` for a bundle that never named it,
    /// and the id stands in.
    name: Option<String>,
    nodes: BTreeMap<ConceptId, SyllabusNode>,
}

impl Syllabus {
    /// An empty syllabus for an exam.
    pub fn new(exam: ExamId) -> Self {
        Self { exam, name: None, nodes: BTreeMap::new() }
    }

    /// Gives the exam the name a reader knows it by.
    ///
    /// A blank name is ignored rather than stored, so that [`Syllabus::name`]
    /// falling back to the id means exactly one thing: nobody named it.
    pub fn named(mut self, name: &str) -> Self {
        let name = name.trim();
        if !name.is_empty() {
            self.name = Some(name.to_owned());
        }
        self
    }

    /// What to call it in a sentence: its name, or its id when it has none.
    pub fn name(&self) -> &str {
        self.name.as_deref().unwrap_or(self.exam.as_str())
    }

    /// Which exam this describes.
    pub fn exam(&self) -> &ExamId {
        &self.exam
    }

    /// Adds or replaces a node.
    pub fn with(mut self, node: SyllabusNode) -> Self {
        self.nodes.insert(node.concept.clone(), node);
        self
    }

    /// Whether this exam tests the concept at all.
    pub fn covers(&self, concept: &ConceptId) -> bool {
        self.nodes.contains_key(concept)
    }

    /// This exam's opinion about a concept, if it has one.
    pub fn node(&self, concept: &ConceptId) -> Option<&SyllabusNode> {
        self.nodes.get(concept)
    }

    /// Every concept in scope, in stable order.
    pub fn concepts(&self) -> impl Iterator<Item = &ConceptId> {
        self.nodes.keys()
    }

    /// How many concepts are in scope.
    pub fn len(&self) -> usize {
        self.nodes.len()
    }

    /// Whether nothing is in scope.
    pub fn is_empty(&self) -> bool {
        self.nodes.is_empty()
    }

    /// Concepts at or above a weight - what to study when time runs short.
    pub fn at_least(&self, floor: Weight) -> Vec<&SyllabusNode> {
        self.nodes.values().filter(|node| node.weight >= floor).collect()
    }
}

/// Every syllabus the system knows, and the questions that span them.
#[derive(Clone, Default, PartialEq, Debug)]
pub struct SyllabusSet {
    syllabi: BTreeMap<ExamId, Syllabus>,
}

impl SyllabusSet {
    /// An empty set.
    pub fn new() -> Self {
        Self::default()
    }

    /// Adds or replaces one exam's syllabus.
    pub fn with(mut self, syllabus: Syllabus) -> Self {
        self.syllabi.insert(syllabus.exam.clone(), syllabus);
        self
    }

    /// One exam's syllabus.
    pub fn get(&self, exam: &ExamId) -> Option<&Syllabus> {
        self.syllabi.get(exam)
    }

    /// Every exam known.
    pub fn exams(&self) -> impl Iterator<Item = &ExamId> {
        self.syllabi.keys()
    }

    /// Concepts examined by every one of these exams.
    ///
    /// This is the honest version of *"you have already covered 40% of GRE from
    /// your CAT work"* - it counts shared concepts rather than guessing at
    /// similarity.
    pub fn shared_by(&self, exams: &[ExamId]) -> Vec<ConceptId> {
        let mut iter = exams.iter().filter_map(|exam| self.syllabi.get(exam));

        let Some(first) = iter.next() else {
            return Vec::new();
        };
        let mut shared: BTreeSet<ConceptId> = first.concepts().cloned().collect();

        for syllabus in iter {
            let theirs: BTreeSet<ConceptId> = syllabus.concepts().cloned().collect();
            shared = shared.intersection(&theirs).cloned().collect();
        }

        shared.into_iter().collect()
    }

    /// What fraction of `target` is already in scope for `already`.
    ///
    /// Returns 0.0 when the target has nothing in it, rather than dividing by
    /// zero - an unknown exam should read as "no head start", not as a crash.
    pub fn overlap_fraction(&self, already: &ExamId, target: &ExamId) -> f64 {
        let (Some(target_syllabus), Some(known)) =
            (self.syllabi.get(target), self.syllabi.get(already))
        else {
            return 0.0;
        };
        if target_syllabus.is_empty() {
            return 0.0;
        }

        let covered =
            target_syllabus.concepts().filter(|concept| known.covers(concept)).count();
        covered as f64 / target_syllabus.len() as f64
    }

    /// The combined scope for someone sitting more than one exam.
    ///
    /// Where exams disagree about weight, the heavier opinion wins: a concept
    /// that is Core for one and Rare for another still has to be learned
    /// properly, so understating it would be the more damaging error.
    pub fn merged_scope(&self, exams: &[ExamId]) -> BTreeMap<ConceptId, Weight> {
        let mut merged = BTreeMap::new();
        for exam in exams {
            let Some(syllabus) = self.syllabi.get(exam) else {
                continue;
            };
            for node in syllabus.nodes.values() {
                merged
                    .entry(node.concept.clone())
                    .and_modify(|existing: &mut Weight| {
                        *existing = (*existing).max(node.weight)
                    })
                    .or_insert(node.weight);
            }
        }
        merged
    }

    /// Which of `exams` test this concept, in the order given.
    ///
    /// What lets one step on a merged plan say *both*, or *GRE only*. An exam
    /// with no syllabus here is skipped rather than reported, for the reason
    /// [`SyllabusSet::merged_scope`] skips it: a followed path whose content has
    /// not arrived yet tests nothing until it does.
    pub fn covering(&self, exams: &[ExamId], concept: &ConceptId) -> Vec<ExamId> {
        let mut out: Vec<ExamId> = Vec::new();
        for exam in exams {
            if out.contains(exam) {
                continue;
            }
            if self.syllabi.get(exam).is_some_and(|syllabus| syllabus.covers(concept)) {
                out.push(exam.clone());
            }
        }
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_concept_knows_which_followed_exams_test_it() {
        let set = both();
        let followed = [ExamId::new("gmat"), ExamId::new("cat")];

        assert_eq!(set.covering(&followed, &c("ratio")), followed.to_vec());
        assert_eq!(
            set.covering(&followed, &c("data-interpretation")),
            vec![ExamId::new("cat")]
        );
        // Only among the exams asked about: GMAT tests sentence correction, but
        // somebody following CAT alone is not told so.
        assert!(set.covering(&[ExamId::new("cat")], &c("sentence-correction")).is_empty());
        // An exam with no syllabus loaded tests nothing yet.
        assert!(set.covering(&[ExamId::new("gre")], &c("ratio")).is_empty());
    }

    #[test]
    fn a_syllabus_is_called_by_its_name_and_falls_back_to_its_id() {
        assert_eq!(gmat().named("GMAT Focus").name(), "GMAT Focus");
        assert_eq!(gmat().name(), "gmat");
        assert_eq!(gmat().named("   ").name(), "gmat", "a blank name is no name");
    }

    fn c(name: &str) -> ConceptId {
        ConceptId::new(name)
    }

    fn gmat() -> Syllabus {
        Syllabus::new(ExamId::new("gmat"))
            .with(
                SyllabusNode::new(c("ratio"), Weight::Core)
                    .in_format(QuestionFormat::ProblemSolving)
                    .in_format(QuestionFormat::DataSufficiency)
                    .seen_in(9),
            )
            .with(SyllabusNode::new(c("speed"), Weight::Common).seen_in(6))
            .with(SyllabusNode::new(c("sentence-correction"), Weight::Core).seen_in(10))
    }

    fn cat() -> Syllabus {
        Syllabus::new(ExamId::new("cat"))
            .with(SyllabusNode::new(c("ratio"), Weight::Core).seen_in(10))
            .with(SyllabusNode::new(c("speed"), Weight::Core).seen_in(8))
            .with(SyllabusNode::new(c("data-interpretation"), Weight::Core).seen_in(10))
    }

    fn both() -> SyllabusSet {
        SyllabusSet::new().with(gmat()).with(cat())
    }

    #[test]
    fn a_syllabus_reports_its_own_scope() {
        let syllabus = gmat();
        assert!(syllabus.covers(&c("ratio")));
        assert!(!syllabus.covers(&c("calculus")));
        assert_eq!(syllabus.len(), 3);
    }

    #[test]
    fn the_same_concept_carries_different_weights_per_exam() {
        // The whole point of ADR-0003: one concept, several opinions.
        let set = both();
        let gmat_speed = set.get(&ExamId::new("gmat")).unwrap().node(&c("speed")).unwrap();
        let cat_speed = set.get(&ExamId::new("cat")).unwrap().node(&c("speed")).unwrap();

        assert_eq!(gmat_speed.weight, Weight::Common);
        assert_eq!(cat_speed.weight, Weight::Core);
        assert_eq!(gmat_speed.concept, cat_speed.concept);
    }

    #[test]
    fn shared_concepts_are_the_intersection() {
        let set = both();
        let shared = set.shared_by(&[ExamId::new("gmat"), ExamId::new("cat")]);
        assert_eq!(shared, vec![c("ratio"), c("speed")]);
    }

    #[test]
    fn overlap_is_measured_against_the_target_exam() {
        let set = both();
        // Two of CAT's three concepts are already in GMAT's scope.
        let fraction = set.overlap_fraction(&ExamId::new("gmat"), &ExamId::new("cat"));
        assert!((fraction - 2.0 / 3.0).abs() < 1e-9);
    }

    #[test]
    fn overlap_with_an_unknown_exam_is_zero_not_a_panic() {
        let set = both();
        assert_eq!(set.overlap_fraction(&ExamId::new("gmat"), &ExamId::new("upsc")), 0.0);
        assert_eq!(set.overlap_fraction(&ExamId::new("upsc"), &ExamId::new("gmat")), 0.0);
    }

    #[test]
    fn merging_two_exams_keeps_the_heavier_weight() {
        let set = both();
        let merged = set.merged_scope(&[ExamId::new("gmat"), ExamId::new("cat")]);

        // Common for GMAT, Core for CAT - a candidate sitting both must learn
        // it properly, so the heavier opinion survives.
        assert_eq!(merged.get(&c("speed")), Some(&Weight::Core));
        assert_eq!(merged.len(), 4);
    }

    #[test]
    fn weights_are_ordered_and_spread() {
        assert!(Weight::Core > Weight::Common);
        assert!(Weight::Common > Weight::Occasional);
        assert!(Weight::Occasional > Weight::Rare);
        assert!(Weight::Core.factor() > Weight::Rare.factor() * 4.0);
    }

    #[test]
    fn at_least_filters_by_weight() {
        let syllabus = gmat();
        let core = syllabus.at_least(Weight::Core);
        assert_eq!(core.len(), 2);
        assert_eq!(syllabus.at_least(Weight::Rare).len(), 3);
    }

    #[test]
    fn past_paper_frequency_cannot_exceed_ten() {
        let node = SyllabusNode::new(c("ratio"), Weight::Core).seen_in(42);
        assert_eq!(node.papers_in_ten, 10);
    }

    #[test]
    fn shared_by_nothing_is_empty_rather_than_everything() {
        let set = both();
        assert!(set.shared_by(&[]).is_empty());
    }

    #[test]
    fn formats_are_a_set_so_repeats_collapse() {
        let node = SyllabusNode::new(c("ratio"), Weight::Core)
            .in_format(QuestionFormat::ProblemSolving)
            .in_format(QuestionFormat::ProblemSolving);
        assert_eq!(node.formats.len(), 1);
    }
}
