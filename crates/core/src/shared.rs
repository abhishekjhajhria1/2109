//! What somebody else is allowed to see (ADR-0077).
//!
//! # The second function that decides what leaves the device
//!
//! [`Session::brief`](crate::session::Session::brief) is the first, and its
//! doc comment says why there should be exactly one place a reviewer has to
//! read to answer *what do we send?*. This is the second, and it is separate
//! for a reason worth stating: a brief goes to a **model**, this goes to a
//! **person the reader knows**, and the two have almost nothing in common about
//! what is safe. A brief may carry how long somebody has until an exam; a
//! guardian may not, because a date is a thing to be measured against.
//!
//! So there are two doors and no more, and each one is small enough to read in
//! a sitting.
//!
//! # Nothing leaves until an op says so
//!
//! [`shared`] answers `None` for a log that has never carried a
//! [`SharingAllowed`](crate::op::OpKind::SharingAllowed), and for one that
//! carried one and then took it back. The safe state is the *absence* of an op,
//! so nothing has to be written on first run to make the default true (I-39).
//!
//! # What is deliberately not in here
//!
//! The anti-comparison rule (ADR-0100 §1, ADR-0100 §7) is not a style note on this
//! file; it is the whole specification of the payload:
//!
//! - **No counts and no totals.** Not "34 concepts", not "12 of 48". A guardian
//!   can see a shape and judge it for themselves; a number is a thing to be
//!   ahead of.
//! - **No dates and no durations.** Not when something was met, not how long
//!   somebody studied, not an exam day. *When* invites *how often*, which is
//!   the attendance record this product refuses to keep about anybody.
//! - **No streak, no rank, no percentage, no recall figure.** Even at
//!   [`ShareGrain::Warmth`] what travels is the same five words the map draws,
//!   never the number underneath them.
//! - **No captured content, and no identity.** No note, no highlight, no
//!   capture, no title, no url, no name. Concept **ids** only — the receiver
//!   resolves them against the same syllabus they already hold, so sending a
//!   name would leak nothing extra and would still be a second copy of a
//!   lexicon that already exists on both sides.
//!
//! A test serialises the whole thing and searches it for every one of those.

use crate::graph::ConceptGraph;
use crate::ids::ConceptId;
use crate::op::ShareGrain;
use crate::projection::knowledge::{Knowledge, Temperature};
use crate::time::Now;
use std::collections::BTreeSet;

/// One concept the reader has met, as somebody else sees it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct SharedConcept {
    /// Which concept. An id, resolved by the receiver's own lexicon.
    pub concept: ConceptId,
    /// How well it is held — **only at [`ShareGrain::Warmth`]**, and `None` at
    /// every lesser grain. This is the field that would leak silently: a shape
    /// that quietly carried temperatures would look exactly like a shape.
    pub heat: Option<Temperature>,
}

/// The whole of what one reader lets their party see.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Shared {
    /// The grain this was made at.
    ///
    /// Carried so that a receiver cannot mistake a shape for a warmth, and so
    /// that a payload which lost its temperatures in transit is distinguishable
    /// from one that never had any.
    pub grain: ShareGrain,
    /// Concepts met, in id order. **Sorted, not fold order** — fold order is a
    /// history of when things happened, and the order things were learned in is
    /// exactly the sort of thing that turns into a race.
    pub concepts: Vec<SharedConcept>,
    /// Curated edges **between two concepts in [`Shared::concepts`]**, and no
    /// others.
    ///
    /// An edge with one end outside the list would say "this person is one step
    /// from X" about a concept they have never met, which is more than the
    /// grain they agreed to. Both ends or neither.
    pub edges: Vec<(ConceptId, ConceptId)>,
}

impl Shared {
    /// Whether anything at all is in here.
    ///
    /// A reader who has allowed sharing and met nothing yet produces an empty
    /// shape rather than `None` — the distinction matters, because "they said
    /// yes and have not started" and "they have not said yes" are different
    /// facts and a surface must be able to draw them differently.
    pub fn is_empty(&self) -> bool {
        self.concepts.is_empty()
    }
}

/// What the party may see, or `None` when they may see nothing.
///
/// `grain` is the party's, from the log. Everything else is read from the
/// knowledge projection and the curated graph, so the shape a partner sees and
/// the map the reader sees are drawn from **one source** and cannot disagree.
pub fn shared(
    grain: ShareGrain,
    knowledge: &Knowledge,
    graph: &ConceptGraph,
    now: Now,
) -> Option<Shared> {
    // I-39. The absence of a grant and a withdrawn one are the same state, and
    // that state is answered here rather than by every caller remembering to.
    if grain == ShareGrain::Nothing {
        return None;
    }

    // `BTreeSet` rather than a `Vec` + sort: the membership test below is the
    // hot part, and iteration order has to be identical on every rebuild (I-2).
    let met: BTreeSet<ConceptId> = knowledge.concepts().cloned().collect();

    let concepts = met
        .iter()
        .map(|concept| SharedConcept {
            concept: concept.clone(),
            // The one place the grain changes what is carried rather than
            // whether anything is.
            heat: match grain {
                ShareGrain::Warmth => Some(knowledge.temperature(concept, now)),
                _ => None,
            },
        })
        .collect();

    let mut edges: Vec<(ConceptId, ConceptId)> = graph
        .edges()
        .filter(|(from, _, to)| met.contains(*from) && met.contains(*to))
        .map(|(from, _, to)| (from.clone(), to.clone()))
        .collect();
    // Sorted and de-duplicated: two edge kinds between the same pair are one
    // line on anybody's drawing, and the kind is not carried — *why* two things
    // are connected is the syllabus's business and the receiver has the same
    // syllabus.
    edges.sort();
    edges.dedup();

    Some(Shared { grain, concepts, edges })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::graph::ConceptGraphBuilder;
    use crate::ids::{CaptureId, OpId, Seq};
    use crate::op::{EdgeKind, Op, OpKind, TouchDepth, TouchSource};
    use crate::projection::Projection;
    use crate::time::Timestamp;

    fn concept(id: &str) -> ConceptId {
        ConceptId::new(id)
    }

    fn touched(seq: u64, id: &str, depth: TouchDepth) -> Op {
        Op {
            id: OpId::new(format!("op-{seq}")),
            seq: Seq::new(seq),
            at: Timestamp::from_millis(1_700_000_000_000 + seq as i64 * 1000),
            kind: OpKind::ConceptTouched {
                concept: concept(id),
                depth,
                via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
            },
        }
    }

    /// Three concepts met, one never touched, and a chain through all four.
    fn world() -> (Knowledge, ConceptGraph) {
        let ops = [
            touched(1, "a/one", TouchDepth::Seen),
            touched(2, "a/two", TouchDepth::Encoded),
            touched(3, "a/three", TouchDepth::Seen),
        ];
        let knowledge = Knowledge::rebuild(ops.iter());

        let mut builder = ConceptGraphBuilder::new();
        builder
            .edge(concept("a/one"), EdgeKind::Requires, concept("a/two"))
            .edge(concept("a/two"), EdgeKind::Requires, concept("a/three"))
            // The end of this one was never met, and must not travel.
            .edge(concept("a/three"), EdgeKind::Requires, concept("a/unmet"))
            .concept(concept("a/unmet"));
        (knowledge, builder.build().expect("a chain has no cycle"))
    }

    fn now() -> Now {
        Now::at(Timestamp::from_millis(1_700_000_100_000))
    }

    #[test]
    fn nothing_leaves_before_anybody_says_so() {
        let (knowledge, graph) = world();
        assert_eq!(
            shared(ShareGrain::Nothing, &knowledge, &graph, now()),
            None,
            "the absence of a grant and a withdrawn grant are the same state"
        );
    }

    #[test]
    fn a_shape_carries_no_temperature_at_all() {
        // **The leak that would look exactly like the feature working.** A
        // shape that quietly carried warmth is a shape on every screen that
        // draws it, and the reader agreed to the lesser grain.
        let (knowledge, graph) = world();
        let out =
            shared(ShareGrain::Shape, &knowledge, &graph, now()).expect("shape is shared");

        assert_eq!(out.grain, ShareGrain::Shape);
        assert!(!out.is_empty());
        assert!(
            out.concepts.iter().all(|one| one.heat.is_none()),
            "not one concept may carry a temperature at this grain"
        );
    }

    #[test]
    fn warmth_carries_it_and_the_grain_says_so() {
        let (knowledge, graph) = world();
        let out =
            shared(ShareGrain::Warmth, &knowledge, &graph, now()).expect("warmth is shared");

        assert_eq!(out.grain, ShareGrain::Warmth);
        assert!(out.concepts.iter().all(|one| one.heat.is_some()));
    }

    #[test]
    fn an_edge_to_something_never_met_does_not_travel() {
        // It would say "this person is one step from `a/unmet`" about a concept
        // they have never touched, which is more than either grain agreed to.
        let (knowledge, graph) = world();
        let out = shared(ShareGrain::Shape, &knowledge, &graph, now()).expect("shared");

        let met: BTreeSet<ConceptId> =
            out.concepts.iter().map(|one| one.concept.clone()).collect();
        assert!(
            out.edges.iter().all(|(from, to)| met.contains(from) && met.contains(to)),
            "both ends or neither: {:?}",
            out.edges
        );
        assert_eq!(out.edges.len(), 2, "the chain minus the step into the dark");
    }

    #[test]
    fn a_reader_who_said_yes_and_has_done_nothing_is_empty_rather_than_absent() {
        // "They said yes and have not started" and "they have not said yes" are
        // different facts, and a surface has to be able to draw them apart.
        let knowledge = Knowledge::rebuild(std::iter::empty());
        let graph = ConceptGraphBuilder::new().build().expect("empty is fine");
        let out = shared(ShareGrain::Shape, &knowledge, &graph, now());

        assert!(out.is_some(), "consent was given, so this is not None");
        assert!(out.expect("some").is_empty());
    }

    #[test]
    fn what_leaves_is_in_a_fixed_order_and_is_the_same_twice() {
        // Two devices with the same log must produce the same bytes, and the
        // order must not be the order things were learned in - that is a
        // history of when, and when invites how often.
        let (knowledge, graph) = world();
        let first = shared(ShareGrain::Warmth, &knowledge, &graph, now()).expect("shared");
        let second = shared(ShareGrain::Warmth, &knowledge, &graph, now()).expect("shared");
        assert_eq!(first, second);

        let ids: Vec<String> =
            first.concepts.iter().map(|one| one.concept.to_string()).collect();
        let mut sorted = ids.clone();
        sorted.sort();
        assert_eq!(ids, sorted, "id order, never fold order");

        // **The edges too, and this one is a contract rather than a catch.**
        // `ConceptGraph` happens to iterate in sorted order today, so removing
        // the `sort()` in `shared` changes nothing and no test can tell — a
        // mutation check confirmed exactly that on 20 Sep 2026. The assertion
        // is here so that the day the graph's storage changes, the thing that
        // fails is this, rather than two devices quietly disagreeing about the
        // bytes they send.
        let mut edges = first.edges.clone();
        edges.sort();
        assert_eq!(first.edges, edges, "edges leave in a fixed order");
    }
}
