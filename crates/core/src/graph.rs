//! The concept graph - structure, as opposed to state.
//!
//! This module knows how concepts relate. It does not know how well anyone
//! knows them; that is [`crate::projection::Knowledge`]. The split matters:
//! structure is shared by every user and comes from authored content, while
//! state is personal and comes from the op log.
//!
//! ```text
//!   authored syllabus files  ─┐
//!                             ├─>  ConceptGraph  (structure, shared)
//!   user-asserted edges (ops) ─┘         +
//!                                   Knowledge    (state, personal)
//!                                        │
//!                                        v
//!                                  the roadmap
//! ```
//!
//! # Why indices
//!
//! Concept ids are strings, because the syllabus is content that lives in files
//! and gets reviewed in diffs (ADR-0005). Strings are the wrong thing to run
//! graph algorithms over, so ids are interned to dense `u32` indices on
//! construction. The indices never escape this module.

use crate::ids::ConceptId;
use crate::op::{EdgeKind, Op, OpKind};
use std::collections::{BTreeMap, BTreeSet, VecDeque};
use std::error::Error;
use std::fmt;

/// A concept's position in the interned arrays.
///
/// Deliberately private to this module. Callers speak in [`ConceptId`].
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
struct Idx(u32);

impl Idx {
    fn get(self) -> usize {
        self.0 as usize
    }
}

/// What went wrong building or validating a graph.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum GraphError {
    /// A `requires` cycle exists, so no learning order can satisfy it.
    ///
    /// Carries the concepts caught in it, because "there is a cycle somewhere in
    /// 4,000 concepts" is not an actionable message for whoever authored the
    /// syllabus.
    PrerequisiteCycle(Vec<ConceptId>),
}

impl fmt::Display for GraphError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            GraphError::PrerequisiteCycle(involved) => {
                write!(f, "prerequisite cycle among {} concepts: ", involved.len())?;
                for (n, concept) in involved.iter().enumerate() {
                    if n > 0 {
                        f.write_str(", ")?;
                    }
                    f.write_str(concept.as_str())?;
                }
                Ok(())
            }
        }
    }
}

impl Error for GraphError {}

/// Builds a [`ConceptGraph`] from authored content and from ops.
///
/// Both sources feed the same structure: curated edges arrive with the syllabus
/// files, and user-asserted ones arrive through the log. Neither is privileged.
#[derive(Clone, Default, Debug)]
pub struct ConceptGraphBuilder {
    concepts: BTreeSet<ConceptId>,
    edges: BTreeSet<(ConceptId, EdgeKind, ConceptId)>,
}

impl ConceptGraphBuilder {
    /// An empty builder.
    pub fn new() -> Self {
        Self::default()
    }

    /// Adds a concept, whether or not it has any edges.
    ///
    /// Isolated concepts matter: an unlit node with no prerequisites is exactly
    /// what a beginner should be shown first.
    pub fn concept(&mut self, concept: ConceptId) -> &mut Self {
        self.concepts.insert(concept);
        self
    }

    /// Adds a typed edge, registering either endpoint that is new.
    pub fn edge(&mut self, from: ConceptId, kind: EdgeKind, to: ConceptId) -> &mut Self {
        self.concepts.insert(from.clone());
        self.concepts.insert(to.clone());
        self.edges.insert((from, kind, to));
        self
    }

    /// Folds user-asserted and retracted edges out of the op log.
    pub fn absorb(&mut self, op: &Op) -> &mut Self {
        match &op.kind {
            OpKind::EdgeAsserted { from, to, kind } => {
                self.edge(from.clone(), *kind, to.clone());
            }
            OpKind::EdgeRetracted { from, to, kind } => {
                self.edges.remove(&(from.clone(), *kind, to.clone()));
            }
            OpKind::ConceptTouched { concept, .. } => {
                // A concept the user has engaged with belongs on the map even
                // if no syllabus mentions it.
                self.concept(concept.clone());
            }
            _ => {}
        }
        self
    }

    /// Interns everything and checks for prerequisite cycles.
    ///
    /// Returns [`GraphError::PrerequisiteCycle`] rather than building an
    /// unusable graph - invariant I-6.
    pub fn build(&self) -> Result<ConceptGraph, GraphError> {
        let ids: Vec<ConceptId> = self.concepts.iter().cloned().collect();
        let index: BTreeMap<ConceptId, u32> = ids
            .iter()
            .enumerate()
            .map(|(position, id)| (id.clone(), position as u32))
            .collect();

        let mut outgoing = vec![Vec::new(); ids.len()];
        let mut incoming = vec![Vec::new(); ids.len()];

        for (from, kind, to) in &self.edges {
            let (Some(&from_idx), Some(&to_idx)) = (index.get(from), index.get(to)) else {
                continue;
            };
            outgoing[from_idx as usize].push((Idx(to_idx), *kind));
            incoming[to_idx as usize].push((Idx(from_idx), *kind));
        }

        let graph = ConceptGraph { ids, index, outgoing, incoming };
        graph.check_acyclic()?;
        Ok(graph)
    }
}

/// The concept graph: who requires whom, and what unlocks what.
///
/// Immutable once built. Rebuild it when content or asserted edges change -
/// construction is cheap and an immutable graph cannot drift out of sync with
/// its own indices.
#[derive(Clone, Debug)]
pub struct ConceptGraph {
    ids: Vec<ConceptId>,
    index: BTreeMap<ConceptId, u32>,
    outgoing: Vec<Vec<(Idx, EdgeKind)>>,
    incoming: Vec<Vec<(Idx, EdgeKind)>>,
}

impl ConceptGraph {
    /// A builder.
    pub fn builder() -> ConceptGraphBuilder {
        ConceptGraphBuilder::new()
    }

    /// How many concepts the graph holds.
    pub fn len(&self) -> usize {
        self.ids.len()
    }

    /// Whether the graph is empty.
    pub fn is_empty(&self) -> bool {
        self.ids.is_empty()
    }

    /// Whether this concept exists here.
    pub fn contains(&self, concept: &ConceptId) -> bool {
        self.index.contains_key(concept)
    }

    /// Every concept, in stable sorted order.
    pub fn concepts(&self) -> impl Iterator<Item = &ConceptId> {
        self.ids.iter()
    }

    /// This graph with more concepts in it, each standing alone.
    ///
    /// How a reader's own concepts join the curated ones (ADR-0090): they carry
    /// no curated edge, so adding them cannot create a prerequisite cycle and
    /// the rebuild cannot fail. Should it ever, the graph comes back unchanged
    /// rather than empty - losing the reader's additions from one screen is a
    /// smaller wrong than losing the syllabus from all of them.
    pub fn with_concepts<'a>(&self, extra: impl IntoIterator<Item = &'a ConceptId>) -> Self {
        let mut builder = ConceptGraph::builder();
        for concept in &self.ids {
            builder.concept(concept.clone());
        }
        for (from, kind, to) in self.edges() {
            builder.edge(from.clone(), kind, to.clone());
        }
        for concept in extra {
            builder.concept(concept.clone());
        }
        builder.build().unwrap_or_else(|_| self.clone())
    }

    /// Every edge, as `(from, kind, to)`.
    ///
    /// Exists so that a caller holding both edge stores can put them together.
    /// Curated edges arrive with the syllabus and live here; edges the user
    /// asserted arrive as ops and live in the knowledge projection. An explainer
    /// needs both, and only something that can see both can join them - which is
    /// `Session`, and deliberately not either store.
    pub fn edges(&self) -> impl Iterator<Item = (&ConceptId, EdgeKind, &ConceptId)> {
        self.outgoing.iter().enumerate().flat_map(move |(from, adjacency)| {
            adjacency
                .iter()
                .map(move |(to, kind)| (&self.ids[from], *kind, &self.ids[to.get()]))
        })
    }

    fn idx(&self, concept: &ConceptId) -> Option<Idx> {
        self.index.get(concept).copied().map(Idx)
    }

    /// Concepts that must be understood before this one.
    pub fn prerequisites_of(&self, concept: &ConceptId) -> Vec<ConceptId> {
        self.neighbours(concept, EdgeKind::Requires, Direction::In)
    }

    /// Concepts that directly become reachable once this one is understood.
    pub fn unlocks(&self, concept: &ConceptId) -> Vec<ConceptId> {
        self.neighbours(concept, EdgeKind::Requires, Direction::Out)
    }

    /// Neighbours across a given edge type, in one direction.
    pub fn related(&self, concept: &ConceptId, kind: EdgeKind) -> Vec<ConceptId> {
        self.neighbours(concept, kind, Direction::Out)
    }

    fn neighbours(
        &self,
        concept: &ConceptId,
        kind: EdgeKind,
        direction: Direction,
    ) -> Vec<ConceptId> {
        let Some(idx) = self.idx(concept) else {
            return Vec::new();
        };
        let adjacency = match direction {
            Direction::Out => &self.outgoing[idx.get()],
            Direction::In => &self.incoming[idx.get()],
        };
        let mut found: Vec<ConceptId> = adjacency
            .iter()
            .filter(|(_, edge)| *edge == kind)
            .map(|(other, _)| self.ids[other.get()].clone())
            .collect();
        found.sort();
        found.dedup();
        found
    }

    /// Everything this concept transitively depends on.
    ///
    /// What "you cannot start here yet" is computed from.
    pub fn prerequisite_closure(&self, concept: &ConceptId) -> Vec<ConceptId> {
        self.closure(concept, Direction::In)
    }

    /// Everything that transitively depends on this concept.
    ///
    /// The size of this set is what the interface means by *unlocks 4 topics* -
    /// it is the honest measure of what learning something buys you.
    pub fn downstream(&self, concept: &ConceptId) -> Vec<ConceptId> {
        self.closure(concept, Direction::Out)
    }

    fn closure(&self, concept: &ConceptId, direction: Direction) -> Vec<ConceptId> {
        let Some(start) = self.idx(concept) else {
            return Vec::new();
        };

        let mut seen = BTreeSet::new();
        let mut queue = VecDeque::from([start]);

        while let Some(current) = queue.pop_front() {
            let adjacency = match direction {
                Direction::Out => &self.outgoing[current.get()],
                Direction::In => &self.incoming[current.get()],
            };
            for (next, kind) in adjacency {
                if *kind != EdgeKind::Requires {
                    continue;
                }
                if seen.insert(*next) {
                    queue.push_back(*next);
                }
            }
        }

        seen.remove(&start);
        seen.into_iter().map(|idx| self.ids[idx.get()].clone()).collect()
    }

    /// Concepts with no prerequisites - where a beginner can actually start.
    pub fn roots(&self) -> Vec<ConceptId> {
        self.ids
            .iter()
            .enumerate()
            .filter(|(position, _)| {
                !self.incoming[*position].iter().any(|(_, kind)| *kind == EdgeKind::Requires)
            })
            .map(|(_, id)| id.clone())
            .collect()
    }

    /// A learning order: never a concept before something it requires.
    ///
    /// Kahn's algorithm, with ties broken by how much each concept unlocks
    /// (descending), then by id. Two reasons for that tie-break:
    ///
    /// - It is the right answer for a learner. Among things you *could* study
    ///   now, the one opening the most doors is the one worth studying.
    /// - It is deterministic. A tie broken arbitrarily would make the roadmap
    ///   reorder itself between runs, and a roadmap that moves is not a roadmap.
    pub fn learning_order(&self) -> Result<Vec<ConceptId>, GraphError> {
        let mut in_degree: Vec<usize> = (0..self.ids.len())
            .map(|position| {
                self.incoming[position]
                    .iter()
                    .filter(|(_, kind)| *kind == EdgeKind::Requires)
                    .count()
            })
            .collect();

        // Precomputed so the sort below does not repeat a traversal per node.
        let leverage: Vec<usize> =
            self.ids.iter().map(|id| self.downstream(id).len()).collect();

        let mut ready: Vec<Idx> = in_degree
            .iter()
            .enumerate()
            .filter(|(_, degree)| **degree == 0)
            .map(|(position, _)| Idx(position as u32))
            .collect();
        sort_by_leverage(&mut ready, &leverage, &self.ids);

        let mut order = Vec::with_capacity(self.ids.len());
        while let Some(current) = ready.pop() {
            order.push(self.ids[current.get()].clone());

            let mut freed = Vec::new();
            for (next, kind) in &self.outgoing[current.get()] {
                if *kind != EdgeKind::Requires {
                    continue;
                }
                let degree = &mut in_degree[next.get()];
                *degree -= 1;
                if *degree == 0 {
                    freed.push(*next);
                }
            }

            if !freed.is_empty() {
                ready.extend(freed);
                sort_by_leverage(&mut ready, &leverage, &self.ids);
            }
        }

        if order.len() != self.ids.len() {
            return Err(GraphError::PrerequisiteCycle(self.cycle_members(&in_degree)));
        }
        Ok(order)
    }

    /// Whether any prerequisite cycle exists - invariant I-6.
    pub fn check_acyclic(&self) -> Result<(), GraphError> {
        self.learning_order().map(|_| ())
    }

    /// Concepts still holding a nonzero in-degree once Kahn's algorithm stalls.
    ///
    /// Every member of a cycle is in this set, along with anything downstream of
    /// one. That is the right thing to show a content author: the whole knot,
    /// not one arbitrary edge from it.
    fn cycle_members(&self, in_degree: &[usize]) -> Vec<ConceptId> {
        in_degree
            .iter()
            .enumerate()
            .filter(|(_, degree)| **degree > 0)
            .map(|(position, _)| self.ids[position].clone())
            .collect()
    }
}

/// Which way to walk an edge.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Direction {
    /// Towards what this concept points at.
    Out,
    /// Towards what points at this concept.
    In,
}

/// Sorts a ready-set so that `pop` yields the highest-leverage concept.
///
/// Ascending here because [`Vec::pop`] takes from the back.
fn sort_by_leverage(ready: &mut [Idx], leverage: &[usize], ids: &[ConceptId]) {
    ready.sort_by(|a, b| {
        leverage[a.get()].cmp(&leverage[b.get()]).then_with(|| ids[b.get()].cmp(&ids[a.get()]))
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    fn c(name: &str) -> ConceptId {
        ConceptId::new(name)
    }

    /// A small, honest slice of quant: fractions underpin ratio, ratio
    /// underpins both speed and mixtures, and percentages stand apart.
    fn quant() -> ConceptGraph {
        let mut builder = ConceptGraph::builder();
        builder
            .edge(c("fractions"), EdgeKind::Requires, c("ratio"))
            .edge(c("ratio"), EdgeKind::Requires, c("speed"))
            .edge(c("ratio"), EdgeKind::Requires, c("mixtures"))
            .edge(c("speed"), EdgeKind::Requires, c("boats-streams"))
            .concept(c("percentages"));
        builder.build().expect("acyclic")
    }

    #[test]
    fn a_graph_knows_its_concepts() {
        let graph = quant();
        assert_eq!(graph.len(), 6);
        assert!(graph.contains(&c("ratio")));
        assert!(!graph.contains(&c("calculus")));
    }

    #[test]
    fn prerequisites_look_upstream_and_unlocks_looks_down() {
        let graph = quant();
        assert_eq!(graph.prerequisites_of(&c("ratio")), vec![c("fractions")]);
        assert_eq!(graph.unlocks(&c("ratio")), vec![c("mixtures"), c("speed")]);
    }

    #[test]
    fn closures_are_transitive_and_exclude_the_start() {
        let graph = quant();

        let mut upstream = graph.prerequisite_closure(&c("boats-streams"));
        upstream.sort();
        assert_eq!(upstream, vec![c("fractions"), c("ratio"), c("speed")]);

        let mut downstream = graph.downstream(&c("fractions"));
        downstream.sort();
        assert_eq!(downstream, vec![c("boats-streams"), c("mixtures"), c("ratio"), c("speed")]);
    }

    #[test]
    fn roots_are_where_a_beginner_can_start() {
        let graph = quant();
        let mut roots = graph.roots();
        roots.sort();
        assert_eq!(roots, vec![c("fractions"), c("percentages")]);
    }

    #[test]
    fn learning_order_never_puts_a_concept_before_its_prerequisite() {
        let graph = quant();
        let order = graph.learning_order().expect("acyclic");
        assert_eq!(order.len(), graph.len());

        let position =
            |name: &str| order.iter().position(|id| id.as_str() == name).expect("present");
        assert!(position("fractions") < position("ratio"));
        assert!(position("ratio") < position("speed"));
        assert!(position("speed") < position("boats-streams"));
        assert!(position("ratio") < position("mixtures"));
    }

    #[test]
    fn learning_order_prefers_what_unlocks_the_most() {
        let graph = quant();
        let order = graph.learning_order().expect("acyclic");
        // fractions opens four topics; percentages opens none. Both are
        // available immediately, so the one worth doing first comes first.
        assert_eq!(order[0], c("fractions"));
        assert_eq!(order.last(), Some(&c("percentages")));
    }

    #[test]
    fn learning_order_is_deterministic() {
        // A roadmap that reorders itself between runs is not a roadmap.
        let graph = quant();
        assert_eq!(
            graph.learning_order().expect("acyclic"),
            graph.learning_order().expect("acyclic")
        );
    }

    #[test]
    fn a_cycle_is_refused_at_build_time_and_names_its_members() {
        // Invariant I-6.
        let mut builder = ConceptGraph::builder();
        builder
            .edge(c("a"), EdgeKind::Requires, c("b"))
            .edge(c("b"), EdgeKind::Requires, c("c"))
            .edge(c("c"), EdgeKind::Requires, c("a"))
            .edge(c("standalone"), EdgeKind::Requires, c("also-fine"));

        let error = builder.build().expect_err("cycle must be refused");
        let GraphError::PrerequisiteCycle(involved) = error;

        assert!(involved.contains(&c("a")));
        assert!(involved.contains(&c("b")));
        assert!(involved.contains(&c("c")));
        assert!(
            !involved.contains(&c("standalone")),
            "concepts outside the knot must not be blamed for it"
        );
    }

    #[test]
    fn non_requires_edges_never_create_a_cycle() {
        // Two concepts can be examples of each other without that being a
        // contradiction; only `Requires` constrains order.
        let mut builder = ConceptGraph::builder();
        builder.edge(c("a"), EdgeKind::ExampleOf, c("b")).edge(
            c("b"),
            EdgeKind::ExampleOf,
            c("a"),
        );
        assert!(builder.build().is_ok());
    }

    #[test]
    fn related_reads_a_single_edge_type() {
        let mut builder = ConceptGraph::builder();
        builder.edge(c("newton-three"), EdgeKind::Contradicts, c("aristotle")).edge(
            c("newton-three"),
            EdgeKind::Requires,
            c("forces"),
        );

        let graph = builder.build().expect("acyclic");
        assert_eq!(
            graph.related(&c("newton-three"), EdgeKind::Contradicts),
            vec![c("aristotle")]
        );
        assert!(graph.related(&c("newton-three"), EdgeKind::PartOf).is_empty());
    }

    #[test]
    fn an_unknown_concept_answers_emptily_rather_than_panicking() {
        let graph = quant();
        assert!(graph.prerequisites_of(&c("nonexistent")).is_empty());
        assert!(graph.downstream(&c("nonexistent")).is_empty());
    }

    #[test]
    fn asserted_edges_are_absorbed_from_the_log() {
        use crate::ids::{OpId, Seq};
        use crate::op::PendingOp;
        use crate::time::Timestamp;

        let op = PendingOp::new(
            OpId::new("op-1"),
            Timestamp::from_millis(0),
            OpKind::EdgeAsserted {
                from: c("fractions"),
                to: c("decimals"),
                kind: EdgeKind::Requires,
            },
        )
        .commit(Seq::new(1));

        let mut builder = ConceptGraph::builder();
        builder.absorb(&op);
        let graph = builder.build().expect("acyclic");

        assert_eq!(graph.unlocks(&c("fractions")), vec![c("decimals")]);
    }

    #[test]
    fn a_retraction_undoes_an_assertion() {
        use crate::ids::{OpId, Seq};
        use crate::op::PendingOp;
        use crate::time::Timestamp;

        let assert_edge = PendingOp::new(
            OpId::new("op-1"),
            Timestamp::from_millis(0),
            OpKind::EdgeAsserted { from: c("a"), to: c("b"), kind: EdgeKind::Requires },
        )
        .commit(Seq::new(1));

        let retract_edge = PendingOp::new(
            OpId::new("op-2"),
            Timestamp::from_millis(1),
            OpKind::EdgeRetracted { from: c("a"), to: c("b"), kind: EdgeKind::Requires },
        )
        .commit(Seq::new(2));

        let mut builder = ConceptGraph::builder();
        builder.absorb(&assert_edge).absorb(&retract_edge);
        let graph = builder.build().expect("acyclic");

        // Both concepts survive - the user engaged with them - but the claimed
        // relationship is gone.
        assert!(graph.contains(&c("a")));
        assert!(graph.unlocks(&c("a")).is_empty());
    }

    #[test]
    fn an_isolated_concept_is_its_own_root() {
        let mut builder = ConceptGraph::builder();
        builder.concept(c("alone"));
        let graph = builder.build().expect("acyclic");
        assert_eq!(graph.roots(), vec![c("alone")]);
        assert_eq!(graph.learning_order().expect("acyclic"), vec![c("alone")]);
    }
}
