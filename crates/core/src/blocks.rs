//! Deciding which block is which, after somebody edits a note.
//!
//! A note is stored as blocks, not as a string, and every block has an id that
//! other things point at: a highlight anchors to one, a card cites one, a link
//! targets one. So the identity of a block is load-bearing, and **invariant
//! I-7 is that a block's id survives edits to the blocks around it**. Type a
//! new paragraph at the top of a page and every highlight below it must still
//! land.
//!
//! That sounds automatic and it is the opposite. The obvious implementation -
//! id from position, or id from a hash of the text - fails immediately:
//!
//! - **Position as identity** breaks on insert. Everything below a new
//!   paragraph shifts, so every anchor below it moves to the wrong block. This
//!   is the bug, and it is silent.
//! - **Content hash as identity** breaks on edit. Fix a typo and the block
//!   becomes a different block, taking every highlight on it out of existence.
//!
//! Ids are therefore **minted once and remembered**, and the job of this module
//! is the one that is left: given the blocks a note already has and the text it
//! now contains, work out *which existing block each new one is*. That is a
//! diff, and getting it right is what makes the ids stable.
//!
//! # The three passes
//!
//! 1. **Unchanged blocks anchor.** Identical text, matched left to right, each
//!    old block used at most once. This alone handles insertion, deletion and
//!    reordering of neighbours - the whole of I-7's stated case.
//! 2. **Edited blocks match inside the gaps between anchors.** An unmatched new
//!    block is paired with an unmatched old block in the same gap, in order,
//!    if the two are recognisably the same paragraph. That is what carries an
//!    id through a typo fix.
//! 3. **What is left over is genuinely new, or genuinely gone.**
//!
//! Every step is a comparison of normalised words. No scoring model, no
//! heuristic that could not be checked by hand on a whiteboard - because when
//! this is wrong, somebody's highlights move, and an explanation of *why* they
//! moved has to exist.

use crate::ids::BlockId;
use crate::lexicon::normalise;
use crate::markdown::Line;
use std::collections::BTreeSet;

/// One block of a note, as the log holds it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Block {
    /// Its stable identity.
    pub id: BlockId,
    /// Its parent, or `None` at the top level.
    pub parent: Option<BlockId>,
    /// Position among siblings.
    pub order: u32,
    /// The markdown source.
    pub text: String,
}

/// What has to be written to bring a note's blocks up to date.
///
/// Deliberately not ops: constructing an op needs an op id and a clock, both of
/// which belong at a surface. This says what changed; `brain-wire` turns it
/// into [`crate::op::OpKind::BlockUpserted`] and
/// [`crate::op::OpKind::BlockRemoved`].
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Change {
    /// This block is new, or its text or position moved.
    Upsert {
        /// Which block.
        block: BlockId,
        /// Its parent.
        parent: Option<BlockId>,
        /// Position among siblings.
        order: u32,
        /// The markdown source.
        text: String,
    },
    /// This block is no longer in the note.
    Remove {
        /// Which block.
        block: BlockId,
    },
}

/// How much of the shorter block's vocabulary the two must share to be read as
/// the same paragraph edited, rather than one replaced by another.
///
/// Measured against the **shorter** of the two so that appending a sentence to
/// a paragraph still recognises it - the added words dilute a symmetric measure
/// until it stops matching, which is exactly the case that matters most.
///
/// Six tenths is a judgement, and the failure modes are not symmetric. Too low
/// and two unrelated paragraphs in the same gap swap ids, which silently moves
/// highlights - the worst outcome available. Too high and an edited block is
/// treated as a delete plus an insert, which loses the highlights on that one
/// block, loudly and locally. The threshold leans towards the failure that is
/// visible and confined.
const SAME_PARAGRAPH: f32 = 0.6;

/// Whether two blocks read as the same paragraph, one of them edited.
fn same_paragraph(before: &str, after: &str) -> bool {
    let a = words(before);
    let b = words(after);
    if a.is_empty() || b.is_empty() {
        return false;
    }

    let shared = a.intersection(&b).count();
    let floor = a.len().min(b.len());
    shared as f32 >= floor as f32 * SAME_PARAGRAPH
}

/// The distinct normalised words of a block.
fn words(text: &str) -> BTreeSet<String> {
    normalise(text).split(' ').filter(|word| !word.is_empty()).map(str::to_owned).collect()
}

/// Works out which existing block each incoming paragraph is.
///
/// `existing` is the note's blocks in order. `incoming` is what the note now
/// contains, top to bottom. `mint` is called once for each block that is
/// genuinely new - ids come from a surface, like op ids do, because the id has
/// to exist before the op that carries it.
///
/// Returns only what changed: a block whose text, parent and order are all
/// unmoved produces nothing. Writing an op that changes nothing would grow the
/// log for no reason and make "what did I edit last Tuesday" unanswerable.
///
/// Nesting arrives with the incoming lines - [`crate::markdown::parse`]
/// resolves a depth per line and this turns that into a parent: **the nearest
/// earlier line with a strictly smaller depth**. Order is position among
/// siblings, not position in the document, so inserting a paragraph in one
/// section leaves the numbering of every other section alone.
///
/// Matching runs on text and ignores depth entirely. That is deliberate:
/// indenting a paragraph is a move, not a replacement, and a block that
/// changed parent has to keep its id or every highlight on it dies.
pub fn reconcile(
    existing: &[Block],
    incoming: &[Line],
    mut mint: impl FnMut() -> BlockId,
) -> Vec<Change> {
    let mut matched: Vec<Option<usize>> = vec![None; incoming.len()];
    let mut taken: Vec<bool> = vec![false; existing.len()];

    // Pass one: identical text, and **the matching only ever moves forward**.
    // A cursor rather than a search of the whole note, because without one a
    // paragraph near the bottom can claim an identical block near the top,
    // cross every anchor in between, and leave the blocks it jumped over to be
    // matched against the wrong things. That is the id theft this module
    // exists to prevent, and it is only prevented by refusing to go backwards.
    let mut cursor = 0usize;
    for (new_at, text) in incoming.iter().enumerate() {
        // **The source line, not the stripped text.** A block is stored as it
        // was typed so that a note survives the round trip through the log; a
        // comparison against the stripped text would match `# Ratios` to a
        // paragraph reading `Ratios` and quietly demote the heading.
        let text = &text.source;
        if let Some(old_at) = (cursor..existing.len()).find(|at| existing[*at].text == *text) {
            matched[new_at] = Some(old_at);
            taken[old_at] = true;
            cursor = old_at + 1;
        }
    }

    // Pass two: edits, inside the gap between two anchors. Confining the search
    // to the gap is what stops an edited paragraph from adopting the id of a
    // similar paragraph elsewhere in the note.
    let mut new_at = 0usize;
    while new_at < incoming.len() {
        if matched[new_at].is_some() {
            new_at += 1;
            continue;
        }

        let gap_start =
            incoming[..new_at].iter().enumerate().rev().find_map(|(at, _)| matched[at]);
        let gap_end = incoming[new_at..]
            .iter()
            .enumerate()
            .find_map(|(offset, _)| matched[new_at + offset]);

        let from = gap_start.map_or(0, |at| at + 1);
        let to = gap_end.unwrap_or(existing.len());

        for old_at in from..to {
            if !taken[old_at]
                && same_paragraph(&existing[old_at].text, &incoming[new_at].source)
            {
                matched[new_at] = Some(old_at);
                taken[old_at] = true;
                break;
            }
        }
        new_at += 1;
    }

    // Pass two and a half: a block that moved. The forward-only rule in pass
    // one cannot follow a paragraph that swapped places with another, so any
    // leftover new block takes an identical leftover old one wherever it sits.
    // Safe precisely because both ends are unclaimed by now - there is no
    // anchor left for this to cross, and no better home for either.
    for new_at in 0..incoming.len() {
        if matched[new_at].is_some() {
            continue;
        }
        if let Some(old_at) = (0..existing.len())
            .find(|at| !taken[*at] && existing[*at].text == incoming[new_at].source)
        {
            matched[new_at] = Some(old_at);
            taken[old_at] = true;
        }
    }

    // Pass three: settle every incoming block's id, since a parent is an id
    // and a line cannot name its parent until the parent has one.
    let ids: Vec<BlockId> = (0..incoming.len())
        .map(|new_at| match matched[new_at] {
            Some(old_at) => existing[old_at].id.clone(),
            None => mint(),
        })
        .collect();

    // Pass four: parents from depth, and order among siblings.
    //
    // `open` holds the id of the last line seen at each depth, so the parent of
    // a line at depth d is whatever sits at d-1. Truncating on the way back out
    // is what stops a later section adopting a child of an earlier one.
    //
    // `counts` numbers siblings, and is truncated at the same moment: order is
    // position among *siblings*, not position in the document, so inserting a
    // paragraph in one section renumbers nothing in any other.
    let mut open: Vec<BlockId> = Vec::new();
    let mut counts: Vec<u32> = Vec::new();
    let mut parents: Vec<Option<BlockId>> = Vec::with_capacity(incoming.len());
    let mut orders: Vec<u32> = Vec::with_capacity(incoming.len());

    for (new_at, line) in incoming.iter().enumerate() {
        // A line deeper than one level past its predecessor cannot have a
        // parent that does not exist, so it sits as deep as the tree allows.
        let depth = usize::from(line.depth).min(open.len());

        open.truncate(depth);
        counts.truncate(depth + 1);
        while counts.len() <= depth {
            counts.push(0);
        }

        parents.push(depth.checked_sub(1).map(|above| open[above].clone()));
        orders.push(counts[depth]);
        counts[depth] += 1;
        open.push(ids[new_at].clone());
    }

    // Pass five: write what moved.
    let mut changes = Vec::new();

    for (new_at, line) in incoming.iter().enumerate() {
        let order = orders[new_at];
        let parent = parents[new_at].clone();

        match matched[new_at] {
            Some(old_at) => {
                let was = &existing[old_at];
                if was.text != line.source || was.order != order || was.parent != parent {
                    changes.push(Change::Upsert {
                        block: was.id.clone(),
                        parent,
                        order,
                        text: line.source.clone(),
                    });
                }
            }
            None => changes.push(Change::Upsert {
                block: ids[new_at].clone(),
                parent,
                order,
                text: line.source.clone(),
            }),
        }
    }

    for (old_at, block) in existing.iter().enumerate() {
        if !taken[old_at] {
            changes.push(Change::Remove { block: block.id.clone() });
        }
    }

    changes
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::markdown::Kind;

    /// Incoming lines with no nesting, which is what most of these tests are
    /// about: the matching passes ignore depth entirely.
    fn flat(texts: &[&str]) -> Vec<Line> {
        texts
            .iter()
            .map(|text| Line {
                kind: Kind::Paragraph,
                text: (*text).to_owned(),
                source: (*text).to_owned(),
                depth: 0,
            })
            .collect()
    }

    fn block(id: &str, order: u32, text: &str) -> Block {
        Block { id: BlockId::new(id), parent: None, order, text: text.into() }
    }

    /// Ids for anything genuinely new, so a test can see which is which.
    fn minter() -> impl FnMut() -> BlockId {
        let mut n = 0;
        move || {
            n += 1;
            BlockId::new(format!("new-{n}"))
        }
    }

    fn ids(changes: &[Change]) -> Vec<String> {
        changes
            .iter()
            .map(|change| match change {
                Change::Upsert { block, .. } => block.as_str().to_owned(),
                Change::Remove { block } => format!("-{}", block.as_str()),
            })
            .collect()
    }

    #[test]
    fn nothing_changed_writes_nothing() {
        let existing = vec![block("a", 0, "First."), block("b", 1, "Second.")];
        let incoming = flat(&["First.", "Second."]);

        assert!(reconcile(&existing, &incoming, minter()).is_empty());
    }

    #[test]
    fn inserting_at_the_top_does_not_move_any_other_id() {
        // I-7, stated as a test. `b` and `c` keep their ids; only their order
        // moves, and nothing else in the note is disturbed.
        let existing = vec![block("b", 0, "Second."), block("c", 1, "Third.")];
        let incoming = flat(&["First.", "Second.", "Third."]);

        let changes = reconcile(&existing, &incoming, minter());
        assert_eq!(ids(&changes), ["new-1", "b", "c"]);

        match &changes[1] {
            Change::Upsert { block, order, .. } => {
                assert_eq!(block.as_str(), "b");
                assert_eq!(*order, 1, "moved down one, same block");
            }
            other => panic!("expected an upsert, got {other:?}"),
        }
    }

    #[test]
    fn deleting_a_block_leaves_its_neighbours_alone() {
        let existing =
            vec![block("a", 0, "First."), block("b", 1, "Second."), block("c", 2, "Third.")];
        let incoming = flat(&["First.", "Third."]);

        let changes = reconcile(&existing, &incoming, minter());
        // `a` is untouched, `c` moves up, `b` goes.
        assert_eq!(ids(&changes), ["c", "-b"]);
    }

    #[test]
    fn fixing_a_typo_keeps_the_block_that_had_it() {
        let existing = vec![block("a", 0, "The base rate is how comon the thing is.")];
        let incoming = flat(&["The base rate is how common the thing is."]);

        let changes = reconcile(&existing, &incoming, minter());
        assert_eq!(ids(&changes), ["a"], "an edit, not a replacement");
    }

    #[test]
    fn appending_a_sentence_keeps_the_block() {
        let existing = vec![block("a", 0, "Start from the base rate.")];
        let incoming = flat(&["Start from the base rate. Then multiply by the likelihood."]);

        assert_eq!(ids(&reconcile(&existing, &incoming, minter())), ["a"]);
    }

    #[test]
    fn replacing_a_paragraph_outright_is_a_new_block_and_a_removal() {
        let existing = vec![block("a", 0, "Something about integers entirely.")];
        let incoming = flat(&["A totally different remark on geometry."]);

        assert_eq!(ids(&reconcile(&existing, &incoming, minter())), ["new-1", "-a"]);
    }

    #[test]
    fn an_edited_block_does_not_steal_an_id_from_across_the_note() {
        // Two near-identical paragraphs far apart. Editing the first must not
        // adopt the id of the second, or a highlight would jump the page.
        let existing = vec![
            block("a", 0, "Start from the base rate every time."),
            block("mid", 1, "An unrelated middle paragraph about geometry."),
            block("z", 2, "Start from the base rate every time."),
        ];
        let incoming = flat(&[
            "Start from the base rate, every single time.",
            "An unrelated middle paragraph about geometry.",
            "Start from the base rate every time.",
        ]);

        let changes = reconcile(&existing, &incoming, minter());
        // `mid` and `z` anchor on their identical text. The edit then lands on
        // `a`, the only unclaimed block in the gap before `mid`. Nothing else
        // moved, so nothing else is written.
        assert_eq!(ids(&changes), ["a"]);
    }

    #[test]
    fn two_blocks_that_swap_places_keep_both_ids() {
        let existing = vec![block("a", 0, "About integers."), block("b", 1, "About primes.")];
        let incoming = flat(&["About primes.", "About integers."]);

        let changes = reconcile(&existing, &incoming, minter());
        assert_eq!(ids(&changes), ["b", "a"], "reordered, not replaced");
    }

    #[test]
    fn a_duplicated_paragraph_claims_the_nearest_id_and_mints_the_other() {
        let existing = vec![block("a", 0, "Repeated.")];
        let incoming = flat(&["Repeated.", "Repeated."]);

        let changes = reconcile(&existing, &incoming, minter());
        assert_eq!(ids(&changes), ["new-1"], "`a` is unmoved; the copy is new");
    }

    #[test]
    fn emptying_a_note_removes_every_block() {
        let existing = vec![block("a", 0, "One."), block("b", 1, "Two.")];
        assert_eq!(ids(&reconcile(&existing, &[], minter())), ["-a", "-b"]);
    }

    #[test]
    fn a_note_that_never_existed_mints_everything() {
        let incoming = flat(&["One.", "Two."]);
        assert_eq!(ids(&reconcile(&[], &incoming, minter())), ["new-1", "new-2"]);
    }

    #[test]
    fn reconciling_twice_is_idempotent() {
        let existing = vec![block("a", 0, "First."), block("b", 1, "Second.")];
        let incoming = flat(&["Zeroth.", "First.", "Second, edited."]);

        let once = reconcile(&existing, &incoming, minter());
        let after = apply(existing, &once);

        assert_eq!(
            after.iter().map(|b| b.text.as_str()).collect::<Vec<_>>(),
            incoming.iter().map(|line| line.source.as_str()).collect::<Vec<_>>()
        );
        assert!(
            reconcile(&after, &incoming, minter()).is_empty(),
            "reconciling settled blocks against the text they hold says nothing"
        );
    }

    /// Applies changes the way a log replay would, so a test can reconcile
    /// against the result rather than against a hand-built guess at it.
    fn apply(mut blocks: Vec<Block>, changes: &[Change]) -> Vec<Block> {
        for change in changes {
            match change {
                Change::Remove { block } => blocks.retain(|held| &held.id != block),
                Change::Upsert { block, parent, order, text } => {
                    match blocks.iter_mut().find(|held| &held.id == block) {
                        Some(held) => {
                            held.parent = parent.clone();
                            held.order = *order;
                            held.text = text.clone();
                        }
                        None => blocks.push(Block {
                            id: block.clone(),
                            parent: parent.clone(),
                            order: *order,
                            text: text.clone(),
                        }),
                    }
                }
            }
        }
        blocks.sort_by_key(|held| held.order);
        blocks
    }

    #[test]
    fn similarity_is_measured_against_the_shorter_block() {
        assert!(same_paragraph("the base rate", "the base rate and much more besides here"));
        assert!(!same_paragraph("the base rate", "entirely unrelated geometry content"));
        assert!(!same_paragraph("", "anything"));
    }

    // ---- nesting ------------------------------------------------------------

    /// The parsed shape of real markdown, which is what the editor will hand
    /// this in practice.
    fn typed(source: &str) -> Vec<Line> {
        crate::markdown::parse(source)
    }

    fn upserts(changes: &[Change]) -> Vec<(String, Option<String>, u32)> {
        changes
            .iter()
            .filter_map(|change| match change {
                Change::Upsert { block, parent, order, .. } => Some((
                    block.as_str().to_owned(),
                    parent.as_ref().map(|id| id.as_str().to_owned()),
                    *order,
                )),
                Change::Remove { .. } => None,
            })
            .collect()
    }

    #[test]
    fn a_heading_becomes_the_parent_of_what_follows_it() {
        let changes =
            reconcile(&[], &typed("# Ratios\n\nCompares two quantities.\n"), minter());

        assert_eq!(
            upserts(&changes),
            vec![
                ("new-1".to_owned(), None, 0),
                ("new-2".to_owned(), Some("new-1".to_owned()), 0),
            ]
        );
    }

    #[test]
    fn order_is_position_among_siblings_and_not_position_in_the_document() {
        // The whole reason order is per-parent: adding a bullet under one
        // heading must not renumber a single block under any other.
        let changes =
            reconcile(&[], &typed("# A\n\n- one\n- two\n\n# B\n\n- three\n"), minter());
        let orders: Vec<u32> =
            upserts(&changes).into_iter().map(|(_, _, order)| order).collect();

        // A(0) one(0) two(1) B(1) three(0)
        assert_eq!(orders, vec![0, 0, 1, 1, 0]);
    }

    #[test]
    fn indenting_a_block_keeps_its_id() {
        // A move, not a replacement. If the id changed here, every highlight on
        // that paragraph would die because somebody pressed Tab.
        let existing = vec![block("a", 0, "About ratios."), block("b", 1, "A worked example.")];
        let changes =
            reconcile(&existing, &typed("About ratios.\n\n  A worked example.\n"), minter());

        assert_eq!(
            upserts(&changes),
            vec![("b".to_owned(), Some("a".to_owned()), 0)],
            "only the moved block is written, and it keeps its id"
        );
    }

    #[test]
    fn a_line_cannot_be_deeper_than_the_tree_that_holds_it() {
        // Four spaces of indent with nothing above it has no parent to attach
        // to, so it sits as deep as the document actually allows rather than
        // pointing at a block that does not exist.
        let changes = reconcile(&[], &typed("    stranded\n"), minter());
        assert_eq!(upserts(&changes), vec![("new-1".to_owned(), None, 0)]);
    }
}
