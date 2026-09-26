//! The reader's own concepts - what they are studying that no syllabus holds.
//!
//! A syllabus is content: loaded, shared, the same for everybody on a release
//! (ADR-0021). But a reader preparing for CAT also has a coaching class's
//! chapter on *Venn diagrams with three sets*, and a book's idea of
//! *elimination in critical reasoning*, and until this existed a card they
//! wrote about either had nowhere to go - `CardCreated` needs a concept, and
//! every concept came from a bundle. See ADR-0090.
//!
//! This projection is only the names. Everything else a concept has - cards,
//! temperature, what it stands on - comes from the ops that already carried
//! those facts for curated concepts: `CardCreated`, `CardReviewed`,
//! `EdgeAsserted`. A concept of the reader's own is the same kind of thing as
//! any other, with one difference: somebody who is not a curator named it.
//!
//! # Only under the prefix
//!
//! A declaration of an id outside [`OWN_CONCEPTS`] is **ignored**, not refused
//! loudly: the log is append-only and cannot be told no after the fact, so the
//! fold is where the rule holds. Otherwise a reader could rename *Bayes'
//! theorem* in their own log, and every screen that says the concept's name
//! would be showing content the curator never wrote.

use crate::ids::ConceptId;
use crate::op::{is_own_concept, Op, OpKind, OWN_CONCEPTS};
use crate::projection::Projection;
use crate::time::Timestamp;
use std::collections::BTreeMap;

/// One concept a reader named.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Declared {
    /// What they called it, as of the latest declaration.
    pub title: String,
    /// When it was first declared. A rename does not move it: the concept is
    /// as old as the first time somebody needed it.
    pub since: Timestamp,
}

/// Every concept this reader has named.
#[derive(Clone, Default, Debug)]
pub struct Yours {
    /// By id. `BTreeMap` so a rebuild iterates identically (I-2).
    declared: BTreeMap<ConceptId, Declared>,
}

impl Projection for Yours {
    fn apply(&mut self, op: &Op) {
        let OpKind::ConceptDeclared { concept, title } = &op.kind else {
            return;
        };
        let title = title.trim();
        if !is_own_concept(concept) || title.is_empty() {
            return;
        }
        match self.declared.get_mut(concept) {
            Some(held) => held.title = title.to_owned(),
            None => {
                self.declared.insert(
                    concept.clone(),
                    Declared { title: title.to_owned(), since: op.at },
                );
            }
        }
    }
}

impl Yours {
    /// Every declared concept, by id.
    pub fn all(&self) -> impl Iterator<Item = (&ConceptId, &Declared)> {
        self.declared.iter()
    }

    /// One declared concept.
    pub fn get(&self, concept: &ConceptId) -> Option<&Declared> {
        self.declared.get(concept)
    }

    /// How many there are.
    pub fn len(&self) -> usize {
        self.declared.len()
    }

    /// Whether the reader has named none.
    pub fn is_empty(&self) -> bool {
        self.declared.is_empty()
    }

    /// The prefix, for callers that mint ids.
    pub const PREFIX: &'static str = OWN_CONCEPTS;
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::PendingOp;

    fn op(n: u64, at: i64, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), Timestamp::from_millis(at), kind)
            .commit(Seq::new(n))
    }

    fn declared(concept: &str, title: &str) -> OpKind {
        OpKind::ConceptDeclared { concept: ConceptId::new(concept), title: title.to_owned() }
    }

    #[test]
    fn a_declared_concept_is_held_with_its_title() {
        let mut yours = Yours::default();
        yours.apply(&op(1, 100, declared("yours/topics/venn", "Three-set Venn")));

        let held = yours.get(&ConceptId::new("yours/topics/venn")).expect("declared");
        assert_eq!(held.title, "Three-set Venn");
        assert_eq!(held.since, Timestamp::from_millis(100));
    }

    #[test]
    fn declaring_again_renames_and_keeps_the_first_date() {
        let mut yours = Yours::default();
        yours.apply(&op(1, 100, declared("yours/topics/venn", "Venn")));
        yours.apply(&op(2, 900, declared("yours/topics/venn", "Three-set Venn")));

        let held = yours.get(&ConceptId::new("yours/topics/venn")).expect("declared");
        assert_eq!(held.title, "Three-set Venn");
        assert_eq!(held.since, Timestamp::from_millis(100));
        assert_eq!(yours.len(), 1);
    }

    #[test]
    fn a_curated_concept_cannot_be_renamed_through_the_log() {
        let mut yours = Yours::default();
        yours.apply(&op(1, 100, declared("quant/probability/bayes", "Something else")));
        assert!(yours.is_empty());
    }

    #[test]
    fn a_blank_title_names_nothing() {
        let mut yours = Yours::default();
        yours.apply(&op(1, 100, declared("yours/topics/x", "   ")));
        assert!(yours.is_empty());
    }

    #[test]
    fn rebuilding_twice_gives_the_same_answer() {
        let ops = [
            op(1, 100, declared("yours/topics/b", "B")),
            op(2, 200, declared("yours/topics/a", "A")),
            op(3, 300, declared("yours/topics/b", "B, renamed")),
        ];
        let build = || {
            let mut yours = Yours::default();
            for o in &ops {
                yours.apply(o);
            }
            yours.all().map(|(id, d)| (id.clone(), d.clone())).collect::<Vec<_>>()
        };
        assert_eq!(build(), build());
    }
}
