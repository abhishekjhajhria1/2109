//! A concept's diagram: a flowchart, a cycle, a tree or a comparison table,
//! and where each box goes (ADR-0097).
//!
//! The owner asked for *"diagrams and flow charts to make things easy to
//! understand"*. A bundle describes a diagram as boxes and arrows; this module
//! refuses a malformed one at load, naming the concept, and lays out a good
//! one. **The core decides where each box stands**, so the phone and the
//! browser draw the same picture, and a surface only draws boxes at the places
//! it is given.
//!
//! # The four kinds, and why only four
//!
//! | Kind | For | Laid out |
//! |---|---|---|
//! | `flow` | a process, an order of steps, a chain of cause | in layers, top to bottom |
//! | `cycle` | something that returns to its start | round a circle, in order |
//! | `tree` | a classification, a hierarchy | in layers from the root |
//! | `compare` | how two to three things differ | a table |
//!
//! A general graph drawer would draw anything, and most of what it drew would be
//! a tangle on a phone. These four are the shapes a textbook uses for teaching,
//! each has one obvious layout, and each fits a phone's width.

use std::collections::{BTreeMap, BTreeSet};

/// The most boxes a flow may hold: nine fit a phone in three layers of three.
pub const MAX_FLOW: usize = 9;
/// The most a cycle may: eight round a circle still read in order.
pub const MAX_CYCLE: usize = 8;
/// The most a tree may: a root, three children and their children.
pub const MAX_TREE: usize = 12;
/// A box's label, in characters: what fits at 200% type on a 360pt phone.
pub const MAX_LABEL: usize = 32;
/// An arrow's label.
pub const MAX_EDGE_LABEL: usize = 18;
/// A table cell.
pub const MAX_CELL: usize = 44;

/// Which of the four shapes.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Kind {
    /// Steps in order.
    Flow,
    /// Steps that come back round.
    Cycle,
    /// A hierarchy from one root.
    Tree,
    /// A table of differences.
    Compare,
}

impl Kind {
    /// The bundle's word.
    pub fn word(self) -> &'static str {
        match self {
            Kind::Flow => "flow",
            Kind::Cycle => "cycle",
            Kind::Tree => "tree",
            Kind::Compare => "compare",
        }
    }
}

/// One box.
#[derive(Clone, PartialEq, Debug)]
pub struct Node {
    /// Its id within the diagram.
    pub id: String,
    /// What it says.
    pub label: String,
}

/// One arrow.
#[derive(Clone, PartialEq, Debug)]
pub struct Edge {
    /// From this box.
    pub from: String,
    /// To this one.
    pub to: String,
    /// What the arrow says, if anything.
    pub label: Option<String>,
}

/// A diagram as a bundle describes it.
#[derive(Clone, PartialEq, Debug)]
pub struct Diagram {
    /// Which shape.
    pub kind: Kind,
    /// One line under it.
    pub caption: Option<String>,
    /// The boxes (flow, cycle, tree).
    pub nodes: Vec<Node>,
    /// The arrows (flow, tree). A cycle's are its nodes' order.
    pub edges: Vec<Edge>,
    /// The table's headings (compare); the first heads the row labels.
    pub columns: Vec<String>,
    /// The table's rows (compare), each as long as `columns`.
    pub rows: Vec<Vec<String>>,
}

/// A box, placed.
#[derive(Clone, PartialEq, Debug)]
pub struct Placed {
    /// Its id.
    pub id: String,
    /// What it says.
    pub label: String,
    /// Its centre across, 0 (left) to 1 (right).
    pub x: f64,
    /// Its centre down, 0 (top) to 1 (bottom).
    pub y: f64,
}

/// A diagram, laid out and ready to draw.
#[derive(Clone, PartialEq, Debug)]
pub struct Laid {
    /// Which shape.
    pub kind: Kind,
    /// One line under it.
    pub caption: Option<String>,
    /// The boxes, placed. Empty for a table.
    pub nodes: Vec<Placed>,
    /// The arrows. For a cycle, each node to the next and the last to the first.
    pub edges: Vec<Edge>,
    /// How many rows of boxes: how tall a surface should make it.
    pub layers: usize,
    /// The widest row of boxes: how narrow a box must be.
    pub widest: usize,
    /// The table (compare only).
    pub columns: Vec<String>,
    /// The table's rows (compare only).
    pub rows: Vec<Vec<String>>,
}

impl Diagram {
    /// Whether this diagram is one the app can draw, or why not.
    pub fn check(&self) -> Result<(), String> {
        if let Some(caption) = &self.caption {
            if caption.trim().is_empty() {
                return Err("its caption is blank; leave it out instead".into());
            }
        }
        if self.kind == Kind::Compare {
            return self.check_table();
        }
        let (min, max) = match self.kind {
            Kind::Tree => (2, MAX_TREE),
            Kind::Cycle => (3, MAX_CYCLE),
            _ => (2, MAX_FLOW),
        };
        if self.nodes.len() < min || self.nodes.len() > max {
            return Err(format!("a {} has {min} to {max} boxes", self.kind.word()));
        }
        let mut ids = BTreeSet::new();
        for node in &self.nodes {
            let id_ok = !node.id.is_empty()
                && node.id.len() <= 24
                && node
                    .id
                    .chars()
                    .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-');
            if !id_ok {
                return Err(format!("box id {:?} must be short, lowercase, hyphens", node.id));
            }
            if !ids.insert(node.id.as_str()) {
                return Err(format!("box id {:?} appears twice", node.id));
            }
            if node.label.trim().is_empty() {
                return Err(format!("box {:?} has no label", node.id));
            }
            if node.label.chars().count() > MAX_LABEL {
                return Err(format!(
                    "the label {:?} is longer than {MAX_LABEL} characters",
                    node.label
                ));
            }
        }
        if self.kind == Kind::Cycle {
            return if self.edges.is_empty() {
                Ok(())
            } else {
                Err("a cycle's order is its boxes' order; it takes no arrows".into())
            };
        }
        if self.edges.is_empty() {
            return Err(format!("a {} needs arrows", self.kind.word()));
        }
        let mut into: BTreeMap<&str, usize> = BTreeMap::new();
        let mut touched = BTreeSet::new();
        for edge in &self.edges {
            if !ids.contains(edge.from.as_str()) || !ids.contains(edge.to.as_str()) {
                return Err(format!(
                    "the arrow {} -> {} names a box it does not have",
                    edge.from, edge.to
                ));
            }
            if edge.from == edge.to {
                return Err(format!("the arrow from {} goes to itself", edge.from));
            }
            if let Some(label) = &edge.label {
                if label.chars().count() > MAX_EDGE_LABEL {
                    return Err(format!(
                        "the arrow label {label:?} is longer than {MAX_EDGE_LABEL}"
                    ));
                }
            }
            *into.entry(edge.to.as_str()).or_default() += 1;
            touched.insert(edge.from.as_str());
            touched.insert(edge.to.as_str());
        }
        if let Some(lonely) = ids.iter().find(|id| !touched.contains(*id)) {
            return Err(format!("box {lonely:?} is joined to nothing"));
        }
        if self.layering().is_none() {
            return Err(format!("the {} loops; draw a loop as a cycle", self.kind.word()));
        }
        if self.kind == Kind::Tree {
            let roots = ids.iter().filter(|id| !into.contains_key(*id)).count();
            if roots != 1 {
                return Err(format!("a tree has one root, and this has {roots}"));
            }
            if let Some((id, _)) = into.iter().find(|(_, n)| **n > 1) {
                return Err(format!("tree box {id:?} has more than one parent"));
            }
        }
        Ok(())
    }

    fn check_table(&self) -> Result<(), String> {
        if !self.nodes.is_empty() || !self.edges.is_empty() {
            return Err("a compare table has columns and rows, not boxes and arrows".into());
        }
        if self.columns.len() < 2 || self.columns.len() > 4 {
            return Err("a compare table has 2 to 4 columns".into());
        }
        if self.rows.len() < 2 || self.rows.len() > 8 {
            return Err("a compare table has 2 to 8 rows".into());
        }
        for (i, heading) in self.columns.iter().enumerate() {
            if i > 0 && heading.trim().is_empty() {
                return Err(format!("column {} has no heading", i + 1));
            }
            if heading.chars().count() > MAX_CELL {
                return Err(format!("the heading {heading:?} is too long"));
            }
        }
        for (i, row) in self.rows.iter().enumerate() {
            if row.len() != self.columns.len() {
                return Err(format!(
                    "row {} has {} cells and the table {} columns",
                    i + 1,
                    row.len(),
                    self.columns.len()
                ));
            }
            for cell in row {
                if cell.trim().is_empty() {
                    return Err(format!("row {} has an empty cell", i + 1));
                }
                if cell.chars().count() > MAX_CELL {
                    return Err(format!(
                        "the cell {cell:?} is longer than {MAX_CELL} characters"
                    ));
                }
            }
        }
        Ok(())
    }

    /// Each box's layer by its longest path from a start, or `None` on a loop.
    fn layering(&self) -> Option<BTreeMap<String, usize>> {
        let mut into: BTreeMap<&str, usize> =
            self.nodes.iter().map(|n| (n.id.as_str(), 0)).collect();
        let mut out: BTreeMap<&str, Vec<&str>> = BTreeMap::new();
        for edge in &self.edges {
            *into.get_mut(edge.to.as_str())? += 1;
            out.entry(edge.from.as_str()).or_default().push(edge.to.as_str());
        }
        // Kahn's order, in the bundle's own node order so equal answers are
        // stable: the first-written start is laid first.
        let mut ready: Vec<&str> = self
            .nodes
            .iter()
            .map(|n| n.id.as_str())
            .filter(|id| into.get(id) == Some(&0))
            .collect();
        let mut layer: BTreeMap<String, usize> = BTreeMap::new();
        for id in &ready {
            layer.insert((*id).to_owned(), 0);
        }
        let mut seen = 0;
        while let Some(id) = ready.first().copied() {
            ready.remove(0);
            seen += 1;
            let here = layer.get(id).copied().unwrap_or(0);
            for next in out.get(id).cloned().unwrap_or_default() {
                let deeper = layer.get(next).map_or(here + 1, |l| (*l).max(here + 1));
                layer.insert(next.to_owned(), deeper);
                let left = into.get_mut(next)?;
                *left -= 1;
                if *left == 0 {
                    ready.push(next);
                }
            }
        }
        (seen == self.nodes.len()).then_some(layer)
    }

    /// Where every box goes. A diagram that fails [`Diagram::check`] lays out as
    /// nothing, never as a guess.
    pub fn laid(&self) -> Option<Laid> {
        self.check().ok()?;
        let base = Laid {
            kind: self.kind,
            caption: self.caption.clone(),
            nodes: Vec::new(),
            edges: self.edges.clone(),
            layers: 0,
            widest: 0,
            columns: self.columns.clone(),
            rows: self.rows.clone(),
        };
        Some(match self.kind {
            Kind::Compare => base,
            Kind::Cycle => {
                let n = self.nodes.len();
                let nodes = self
                    .nodes
                    .iter()
                    .enumerate()
                    .map(|(i, node)| {
                        // Clockwise from the top, as a clock is read.
                        let a = -std::f64::consts::FRAC_PI_2
                            + 2.0 * std::f64::consts::PI * i as f64 / n as f64;
                        Placed {
                            id: node.id.clone(),
                            label: node.label.clone(),
                            x: 0.5 + 0.36 * a.cos(),
                            y: 0.5 + 0.40 * a.sin(),
                        }
                    })
                    .collect();
                let edges = (0..n)
                    .map(|i| Edge {
                        from: self.nodes[i].id.clone(),
                        to: self.nodes[(i + 1) % n].id.clone(),
                        label: None,
                    })
                    .collect();
                Laid { nodes, edges, layers: 3, widest: 3, ..base }
            }
            Kind::Flow | Kind::Tree => {
                let layer = self.layering()?;
                let layers = layer.values().max().map_or(1, |deepest| deepest + 1);
                let mut rows: Vec<Vec<&Node>> = vec![Vec::new(); layers];
                for node in &self.nodes {
                    rows[layer.get(&node.id).copied().unwrap_or(0)].push(node);
                }
                // Within a row, each box under the boxes that point at it
                // (their mean position), so arrows lean rather than cross.
                let mut across: BTreeMap<String, f64> = BTreeMap::new();
                for (depth, row) in rows.iter_mut().enumerate() {
                    if depth > 0 {
                        let pull = |node: &Node| -> f64 {
                            let parents: Vec<f64> = self
                                .edges
                                .iter()
                                .filter(|e| e.to == node.id)
                                .filter_map(|e| across.get(&e.from).copied())
                                .collect();
                            if parents.is_empty() {
                                0.5
                            } else {
                                parents.iter().sum::<f64>() / parents.len() as f64
                            }
                        };
                        row.sort_by(|a, b| pull(a).total_cmp(&pull(b)));
                    }
                    let n = row.len();
                    for (i, node) in row.iter().enumerate() {
                        across.insert(node.id.clone(), (i as f64 + 0.5) / n as f64);
                    }
                }
                let widest = rows.iter().map(Vec::len).max().unwrap_or(1);
                let nodes = self
                    .nodes
                    .iter()
                    .map(|node| {
                        let depth = layer.get(&node.id).copied().unwrap_or(0);
                        Placed {
                            id: node.id.clone(),
                            label: node.label.clone(),
                            x: across.get(&node.id).copied().unwrap_or(0.5),
                            y: if layers == 1 {
                                0.5
                            } else {
                                (depth as f64 + 0.5) / layers as f64
                            },
                        }
                    })
                    .collect();
                Laid { nodes, layers, widest, ..base }
            }
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn node(id: &str) -> Node {
        Node { id: id.into(), label: id.to_uppercase() }
    }

    fn edge(from: &str, to: &str) -> Edge {
        Edge { from: from.into(), to: to.into(), label: None }
    }

    fn diagram(kind: Kind, nodes: &[&str], edges: &[(&str, &str)]) -> Diagram {
        Diagram {
            kind,
            caption: None,
            nodes: nodes.iter().map(|n| node(n)).collect(),
            edges: edges.iter().map(|(a, b)| edge(a, b)).collect(),
            columns: Vec::new(),
            rows: Vec::new(),
        }
    }

    #[test]
    fn a_flow_is_laid_in_layers_and_a_box_sits_under_what_points_at_it() {
        let laid = diagram(
            Kind::Flow,
            &["intro", "lok", "rajya", "assent"],
            &[("intro", "lok"), ("lok", "rajya"), ("rajya", "assent")],
        )
        .laid()
        .expect("draws");
        assert_eq!((laid.layers, laid.widest), (4, 1));
        let y: Vec<f64> = laid.nodes.iter().map(|n| n.y).collect();
        assert!(y.windows(2).all(|w| w[0] < w[1]), "top to bottom: {y:?}");
    }

    #[test]
    fn a_step_waits_for_the_longest_path_into_it() {
        // a -> b -> d, and a -> d: d goes below b, not beside it.
        let laid = diagram(Kind::Flow, &["a", "b", "d"], &[("a", "b"), ("b", "d"), ("a", "d")])
            .laid()
            .expect("draws");
        let y = |id: &str| laid.nodes.iter().find(|n| n.id == id).map(|n| n.y).unwrap_or(-1.0);
        assert!(y("b") < y("d"));
        assert_eq!(laid.layers, 3);
    }

    #[test]
    fn a_cycle_goes_round_clockwise_from_the_top_and_closes() {
        let laid = diagram(Kind::Cycle, &["fill", "contract", "eject", "relax"], &[])
            .laid()
            .expect("draws");
        assert!(laid.nodes[0].y < 0.2, "the first step at the top");
        assert!(laid.nodes[1].x > 0.8, "the second to its right");
        assert_eq!(laid.edges.len(), 4);
        assert_eq!(laid.edges[3].to, "fill", "the last comes back to the first");
    }

    #[test]
    fn a_tree_has_one_root_and_one_parent_each() {
        let good =
            diagram(Kind::Tree, &["writs", "hc", "man"], &[("writs", "hc"), ("writs", "man")]);
        assert!(good.check().is_ok());
        let two_roots = diagram(Kind::Tree, &["a", "b", "c"], &[("a", "c"), ("b", "c")]);
        assert!(two_roots.check().is_err());
    }

    #[test]
    fn a_loop_in_a_flow_is_refused_and_so_is_a_box_joined_to_nothing() {
        let looped = diagram(Kind::Flow, &["a", "b"], &[("a", "b"), ("b", "a")]);
        assert!(looped.check().unwrap_err().contains("loops"));
        let lonely = diagram(Kind::Flow, &["a", "b", "c"], &[("a", "b")]);
        assert!(lonely.check().unwrap_err().contains("joined to nothing"));
        assert_eq!(looped.laid(), None, "never drawn as a guess");
    }

    #[test]
    fn a_table_is_rows_as_long_as_its_columns() {
        let mut table = diagram(Kind::Compare, &[], &[]);
        table.columns = vec!["".into(), "Mitosis".into(), "Meiosis".into()];
        table.rows = vec![
            vec!["Divisions".into(), "One".into(), "Two".into()],
            vec!["Daughter cells".into(), "Two".into(), "Four".into()],
        ];
        assert!(table.check().is_ok());
        table.rows[1].pop();
        assert!(table.check().unwrap_err().contains("row 2"));
    }

    #[test]
    fn labels_are_held_to_what_fits_a_phone() {
        let mut long = diagram(Kind::Flow, &["a", "b"], &[("a", "b")]);
        long.nodes[0].label = "x".repeat(MAX_LABEL + 1);
        assert!(long.check().is_err());
    }
}
