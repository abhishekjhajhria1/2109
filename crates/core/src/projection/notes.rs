//! What the user wrote, read back.
//!
//! Four op kinds have been in the schema since v1 - `NoteCreated`,
//! `NoteTitled`, `BlockUpserted`, `BlockRemoved` - and until this projection
//! existed **nothing folded them into anything**. A surface could write a note
//! and no surface could ever show it again. [`crate::blocks`] answered which
//! block is which after an edit and [`crate::markdown`] answers where one block
//! ends; this is the thing that holds the result.
//!
//! # What it owns
//!
//! One [`Page`] per note: its title, its blocks, and when it was last touched.
//! Reading order is a pre-order walk of the parent/order tree, which is where
//! the nesting that `reconcile` computed actually becomes a document.
//!
//! # The link graph, and why it is here rather than in the concept graph
//!
//! `[[wikilinks]]` between notes are **not** concept edges. A concept edge is a
//! claim about how two units of knowledge relate, it is typed, and only
//! `Requires` constrains learning order (ADR-0005). A wikilink is somebody
//! saying "this is related to that" while typing a sentence, and typing it
//! should not silently assert an edge in the graph the scheduler reads. So
//! links live here, they are untyped, and they answer navigation questions -
//! backlinks, orphans - rather than scheduling ones.
//!
//! # Titles are how a link resolves, and titles are not unique
//!
//! A wikilink names a title, because that is what somebody types. Two notes may
//! carry the same title, and when they do the link resolves to the **lowest
//! note id**. That is arbitrary and it is *stated* rather than left to
//! iteration order, because the alternative - whichever the map happened to
//! yield - would resolve differently on two devices and quietly disagree about
//! what a note links to.

use crate::ids::{BlockId, NoteId};
use crate::markdown;
use crate::op::{Op, OpKind};
use crate::projection::Projection;
use crate::time::Timestamp;
use std::collections::{BTreeMap, BTreeSet};

/// One block of a note, as this projection holds it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Held {
    /// Its stable identity.
    pub block: BlockId,
    /// Its parent, or `None` at the top level.
    pub parent: Option<BlockId>,
    /// Position among siblings.
    pub order: u32,
    /// The markdown source, exactly as it was written.
    pub text: String,
    /// How deep it sits, computed from the parent chain when the page is read.
    pub depth: u16,
}

/// A note and everything in it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Page {
    /// Which note.
    pub note: NoteId,
    /// What it is called. `None` until somebody names it - **not** a default
    /// like "Untitled", because a surface drawing a placeholder and a note
    /// genuinely called "Untitled" are different things and only the surface
    /// can tell them apart.
    pub title: Option<String>,
    /// When the note was created, from the op that created it.
    pub created: Timestamp,
    /// When a block in it last changed.
    pub edited: Timestamp,
    /// Blocks by id. Order is the tree, not this map.
    blocks: BTreeMap<BlockId, Held>,
}

impl Page {
    /// Every block, in reading order.
    ///
    /// A pre-order walk: a block, then its children, then its next sibling.
    /// Siblings are ordered by `order` and then by block id, so two blocks that
    /// somehow claimed the same position still come out the same way on every
    /// device rather than in whatever order the map yielded.
    ///
    /// A block whose parent is missing - possible mid-sync, when the op that
    /// created the parent has not arrived - is walked as a **root** rather than
    /// dropped. Losing somebody's paragraph because its heading is in flight is
    /// not an acceptable way to be strict.
    pub fn in_order(&self) -> Vec<Held> {
        let mut children: BTreeMap<Option<&BlockId>, Vec<&Held>> = BTreeMap::new();
        for held in self.blocks.values() {
            let parent = held
                .parent
                .as_ref()
                .filter(|parent| self.blocks.contains_key(*parent))
                // Guarded by the `contains_key` immediately above; this reads
                // back the key that check just found, to borrow it rather than
                // clone it.
                .map(|parent| {
                    #[allow(clippy::expect_used)]
                    self.blocks.get_key_value(parent).expect("just checked").0
                });
            children.entry(parent).or_default().push(held);
        }
        for kin in children.values_mut() {
            kin.sort_by(|left, right| {
                left.order.cmp(&right.order).then_with(|| left.block.cmp(&right.block))
            });
        }

        let mut out = Vec::with_capacity(self.blocks.len());
        // A cycle needs two blocks each claiming the other as parent, which no
        // reconcile can produce - but the log is client-writable, so the walk
        // refuses to visit a block twice rather than trusting that.
        thread(&children, None, 0, &mut out, &mut BTreeSet::new());
        out
    }

    /// The words of the note, with the markdown taken off.
    ///
    /// For counting and for indexing, never for showing. See
    /// [`crate::markdown::plain`].
    pub fn plain(&self) -> String {
        let mut out = String::new();
        for held in self.in_order() {
            if !out.is_empty() {
                out.push('\n');
            }
            out.push_str(&markdown::plain(&held.text));
        }
        out
    }

    /// The whole note as markdown, exactly as an editor needs it back.
    ///
    /// **The other half of writing one.** A note is stored as blocks so that a
    /// highlight, a card and a link can each point at a paragraph; a person
    /// edits a document. This is the join, and it is the core's job rather than
    /// a surface's because deciding that two bullets sit on consecutive lines
    /// and two paragraphs do not is a fact about markdown, and markdown is
    /// [`crate::markdown`]'s.
    ///
    /// Re-saving what this returns writes no ops. That is not a nicety: without
    /// it, every reload of every note would look like an edit the reader made.
    pub fn source(&self) -> String {
        let blocks: Vec<String> =
            self.in_order().into_iter().map(|held| held.text.clone()).collect();
        markdown::document(&blocks)
    }

    /// How many words are in it.
    pub fn words(&self) -> usize {
        self.plain().split_whitespace().count()
    }

    /// How many blocks it holds.
    pub fn len(&self) -> usize {
        self.blocks.len()
    }

    /// Whether it holds nothing. A created, never-written note is empty.
    pub fn is_empty(&self) -> bool {
        self.blocks.is_empty()
    }

    /// One block by id.
    pub fn block(&self, block: &BlockId) -> Option<&Held> {
        self.blocks.get(block)
    }

    /// The first line of the note, for a surface that needs something to show
    /// when there is no title.
    ///
    /// Its *plain* text, truncated on a word boundary. Returns `None` for an
    /// empty note rather than an empty string, so a caller has to decide what
    /// to draw instead.
    pub fn opening(&self, characters: usize) -> Option<String> {
        let first = self.in_order().into_iter().next()?;
        let plain = markdown::plain(&first.text);
        let plain = plain.trim();
        if plain.is_empty() {
            return None;
        }
        if plain.chars().count() <= characters {
            return Some(plain.to_owned());
        }

        let cut: String = plain.chars().take(characters).collect();
        let cut = cut.rsplit_once(' ').map_or(cut.as_str(), |(head, _)| head);
        Some(format!("{}…", cut.trim_end()))
    }

    /// What this note links to, by the title each link names.
    pub fn links(&self) -> Vec<String> {
        let mut out: Vec<String> = Vec::new();
        let mut seen: BTreeSet<String> = BTreeSet::new();
        for held in self.blocks.values() {
            for target in markdown::links(&held.text) {
                if seen.insert(target.clone()) {
                    out.push(target);
                }
            }
        }
        out.sort();
        out
    }

    /// Every `#tag` anywhere in the note.
    pub fn tags(&self) -> Vec<String> {
        let mut seen: BTreeSet<String> = BTreeSet::new();
        for held in self.blocks.values() {
            for tag in markdown::tags(&held.text) {
                seen.insert(tag);
            }
        }
        seen.into_iter().collect()
    }
}

/// Pre-order: a block, then everything beneath it, then its next sibling.
fn thread<'a>(
    children: &BTreeMap<Option<&'a BlockId>, Vec<&'a Held>>,
    parent: Option<&'a BlockId>,
    depth: u16,
    out: &mut Vec<Held>,
    seen: &mut BTreeSet<&'a BlockId>,
) {
    let Some(kin) = children.get(&parent) else { return };
    for held in kin {
        if !seen.insert(&held.block) {
            continue;
        }
        out.push(Held { depth, ..(*held).clone() });
        thread(children, Some(&held.block), depth.saturating_add(1), out, seen);
    }
}

/// Everything the user has written.
#[derive(Clone, Debug, Default)]
pub struct Notes {
    pages: BTreeMap<NoteId, Page>,
    /// Which note a block belongs to.
    ///
    /// `BlockRemoved` carries only the block, because rule 1 of the op schema
    /// says an op must be self-contained *to apply* - and it is: this map was
    /// built by the upserts that came before it. Without it a removal would
    /// have to search every note.
    homes: BTreeMap<BlockId, NoteId>,
}

impl Projection for Notes {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::NoteCreated { note } => {
                self.pages.entry(note.clone()).or_insert_with(|| Page {
                    note: note.clone(),
                    title: None,
                    created: op.at,
                    edited: op.at,
                    blocks: BTreeMap::new(),
                });
            }

            OpKind::NoteTitled { note, title } => {
                // A title for a note nothing created is still a note. Sync
                // delivers in sequence order, but a partial pull can end
                // between two ops, and losing somebody's title because the
                // pull stopped one op early would be indefensible.
                let page = self.page_or_start(note, op.at);
                page.title = Some(title.clone());
                page.edited = op.at;
            }

            OpKind::BlockUpserted { note, block, parent, order, text } => {
                let page = self.page_or_start(note, op.at);
                page.blocks.insert(
                    block.clone(),
                    Held {
                        block: block.clone(),
                        parent: parent.clone(),
                        order: *order,
                        text: text.clone(),
                        // Filled in by `in_order`, which is the only place the
                        // whole tree is in view. Stored as zero so the field is
                        // never half-true.
                        depth: 0,
                    },
                );
                page.edited = op.at;
                self.homes.insert(block.clone(), note.clone());
            }

            OpKind::BlockRemoved { block } => {
                let Some(note) = self.homes.remove(block) else { return };
                if let Some(page) = self.pages.get_mut(&note) {
                    page.blocks.remove(block);
                    page.edited = op.at;

                    // Children are left pointing at a parent that is gone, and
                    // `in_order` walks such a block as a root - so deleting a
                    // heading lifts its section to the top level rather than
                    // taking the section with it. Rewriting the children here
                    // would mean this projection inventing parentage that no op
                    // in the log states, and a later rebuild would have to
                    // invent the same thing identically. The surface that
                    // deleted the heading knows what it meant and writes the
                    // upserts.
                }
            }

            // Every other op belongs to another projection.
            _ => {}
        }
    }
}

impl Notes {
    /// The page for a note, started if the creating op has not arrived.
    fn page_or_start(&mut self, note: &NoteId, at: Timestamp) -> &mut Page {
        self.pages.entry(note.clone()).or_insert_with(|| Page {
            note: note.clone(),
            title: None,
            created: at,
            edited: at,
            blocks: BTreeMap::new(),
        })
    }

    /// One note.
    pub fn page(&self, note: &NoteId) -> Option<&Page> {
        self.pages.get(note)
    }

    /// Every note, most recently edited first.
    ///
    /// Ties break on note id, so a batch of notes written in one import - which
    /// all carry the same timestamp - still comes out in the same order twice.
    pub fn pages(&self) -> Vec<&Page> {
        let mut out: Vec<&Page> = self.pages.values().collect();
        out.sort_by(|left, right| {
            right.edited.cmp(&left.edited).then_with(|| left.note.cmp(&right.note))
        });
        out
    }

    /// How many notes there are.
    pub fn len(&self) -> usize {
        self.pages.len()
    }

    /// Whether nothing has been written.
    pub fn is_empty(&self) -> bool {
        self.pages.is_empty()
    }

    /// Which note holds a block.
    pub fn home(&self, block: &BlockId) -> Option<&NoteId> {
        self.homes.get(block)
    }

    /// The note a title names, or `None` when nothing carries it.
    ///
    /// Case-insensitive, because somebody typing `[[ratios]]` means the note
    /// called `Ratios` and being strict here makes the feature feel broken.
    /// Ties go to the lowest note id - stated rather than incidental, so two
    /// devices resolve a duplicated title the same way.
    pub fn by_title(&self, title: &str) -> Option<&NoteId> {
        let wanted = title.trim().to_lowercase();
        self.pages
            .iter()
            .find(|(_, page)| {
                page.title.as_ref().is_some_and(|held| held.trim().to_lowercase() == wanted)
            })
            .map(|(note, _)| note)
    }

    /// Notes that link *to* this one.
    ///
    /// The half of a wiki that makes it worth having: the note you are reading
    /// tells you who cited it, and nobody had to maintain a list.
    pub fn backlinks(&self, note: &NoteId) -> Vec<&NoteId> {
        let mut out: Vec<&NoteId> = Vec::new();
        for (from, page) in &self.pages {
            if from == note {
                continue;
            }
            if page.links().iter().any(|title| self.by_title(title) == Some(note)) {
                out.push(from);
            }
        }
        out
    }

    /// Links that name a title no note carries.
    ///
    /// Not an error - in a wiki a link to a page that does not exist yet is how
    /// you say "I should write this". A surface draws them differently and
    /// offers to create one.
    pub fn wanted(&self) -> Vec<String> {
        let mut out: BTreeSet<String> = BTreeSet::new();
        for page in self.pages.values() {
            for title in page.links() {
                if self.by_title(&title).is_none() {
                    out.insert(title);
                }
            }
        }
        out.into_iter().collect()
    }

    /// Notes nothing links to and which link to nothing.
    ///
    /// The pile that a second brain accumulates and never surfaces again.
    /// Naming it is the first step to doing something about it.
    pub fn orphans(&self) -> Vec<&NoteId> {
        self.pages
            .iter()
            .filter(|(note, page)| page.links().is_empty() && self.backlinks(note).is_empty())
            .map(|(note, _)| note)
            .collect()
    }

    /// Every tag in use, with how many notes carry it.
    pub fn tags(&self) -> BTreeMap<String, usize> {
        let mut out: BTreeMap<String, usize> = BTreeMap::new();
        for page in self.pages.values() {
            for tag in page.tags() {
                *out.entry(tag).or_insert(0) += 1;
            }
        }
        out
    }

    /// How many blocks exist across every note.
    pub fn block_count(&self) -> usize {
        self.pages.values().map(Page::len).sum()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::PendingOp;
    use crate::time::Timestamp;

    const DAY: i64 = 86_400_000;

    struct Builder {
        ops: Vec<Op>,
        next: u64,
    }

    impl Builder {
        fn new() -> Self {
            Self { ops: Vec::new(), next: 0 }
        }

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

        fn note(self, day: i64, note: &str) -> Self {
            self.push(day, OpKind::NoteCreated { note: NoteId::new(note) })
        }

        fn titled(self, day: i64, note: &str, title: &str) -> Self {
            self.push(day, OpKind::NoteTitled { note: NoteId::new(note), title: title.into() })
        }

        fn block(
            self,
            day: i64,
            note: &str,
            id: &str,
            parent: Option<&str>,
            order: u32,
            text: &str,
        ) -> Self {
            self.push(
                day,
                OpKind::BlockUpserted {
                    note: NoteId::new(note),
                    block: BlockId::new(id),
                    parent: parent.map(BlockId::new),
                    order,
                    text: text.into(),
                },
            )
        }

        fn removed(self, day: i64, id: &str) -> Self {
            self.push(day, OpKind::BlockRemoved { block: BlockId::new(id) })
        }

        fn build(&self) -> Notes {
            Notes::rebuild(self.ops.iter())
        }
    }

    /// A note with a heading, a paragraph under it and two bullets under that.
    fn nested() -> Builder {
        Builder::new()
            .note(0, "n1")
            .titled(0, "n1", "Ratios")
            .block(0, "n1", "b1", None, 0, "# Ratios")
            .block(0, "n1", "b2", Some("b1"), 0, "Compares two quantities.")
            .block(0, "n1", "b3", Some("b1"), 1, "- part to part")
            .block(0, "n1", "b4", Some("b3"), 0, "- a:b")
    }

    #[test]
    fn a_note_can_be_read_back_after_it_is_written() {
        // The hole this projection fills: four op kinds have been writable
        // since v1 and nothing could show what they wrote.
        let notes = nested().build();
        let page = notes.page(&NoteId::new("n1")).expect("the note exists");

        assert_eq!(page.title.as_deref(), Some("Ratios"));
        assert_eq!(page.len(), 4);
    }

    #[test]
    fn reading_order_is_the_tree_and_not_the_map() {
        let notes = nested().build();
        let page = notes.page(&NoteId::new("n1")).expect("the note exists");

        let read = page.in_order();
        let order: Vec<(&str, u16)> =
            read.iter().map(|held| (held.block.as_str(), held.depth)).collect();

        assert_eq!(
            order,
            vec![("b1", 0), ("b2", 1), ("b3", 1), ("b4", 2)],
            "a block, then everything beneath it, then its next sibling"
        );
    }

    #[test]
    fn a_block_whose_parent_has_not_arrived_is_still_shown() {
        // Mid-sync. Dropping somebody's paragraph because its heading is in
        // flight is not an acceptable way to be strict.
        let notes = Builder::new()
            .note(0, "n1")
            .block(0, "n1", "orphan", Some("not-here"), 0, "text")
            .build();

        let page = notes.page(&NoteId::new("n1")).expect("the note exists");
        assert_eq!(page.in_order().len(), 1);
        assert_eq!(page.in_order()[0].depth, 0, "walked as a root");
    }

    #[test]
    fn two_blocks_claiming_each_other_as_parent_do_not_hang_the_walk() {
        // The log is client-writable, so the walk refuses to visit a block
        // twice rather than trusting that no cycle can be written.
        let notes = Builder::new()
            .note(0, "n1")
            .block(0, "n1", "a", Some("b"), 0, "first")
            .block(0, "n1", "b", Some("a"), 0, "second")
            .build();

        let page = notes.page(&NoteId::new("n1")).expect("the note exists");
        // Neither is a root, so the pre-order walk from `None` finds nothing -
        // but it terminates, which is the property under test.
        assert!(page.in_order().len() <= 2);
    }

    #[test]
    fn removing_a_block_takes_it_out_of_its_note_and_nothing_else() {
        let notes = nested().removed(1, "b2").build();
        let page = notes.page(&NoteId::new("n1")).expect("the note exists");

        assert_eq!(page.len(), 3);
        assert!(page.block(&BlockId::new("b2")).is_none());
        assert!(page.block(&BlockId::new("b3")).is_some());
        assert_eq!(page.edited, Timestamp::from_millis(DAY));
    }

    #[test]
    fn a_removal_for_a_block_nobody_has_seen_is_ignored() {
        let notes = Builder::new().note(0, "n1").removed(1, "never-existed").build();
        assert_eq!(notes.page(&NoteId::new("n1")).expect("exists").len(), 0);
    }

    #[test]
    fn a_title_arriving_before_its_note_still_makes_a_note() {
        // A partial pull can end between two ops. Losing somebody's title
        // because it stopped one op early would be indefensible.
        let notes = Builder::new().titled(0, "n1", "Ratios").build();
        assert_eq!(
            notes.page(&NoteId::new("n1")).expect("started").title.as_deref(),
            Some("Ratios")
        );
    }

    #[test]
    fn a_note_with_no_title_has_no_title_rather_than_a_placeholder() {
        // "Untitled" is a thing a surface draws, not a thing the core claims.
        // A note genuinely called "Untitled" has to be distinguishable.
        let notes =
            Builder::new().note(0, "n1").block(0, "n1", "b1", None, 0, "just text").build();
        let page = notes.page(&NoteId::new("n1")).expect("exists");

        assert_eq!(page.title, None);
        assert_eq!(page.opening(40).as_deref(), Some("just text"));
    }

    #[test]
    fn an_opening_line_is_cut_on_a_word() {
        let notes = Builder::new()
            .note(0, "n1")
            .block(0, "n1", "b1", None, 0, "**Ratios** compare two quantities directly")
            .build();

        assert_eq!(
            notes.page(&NoteId::new("n1")).expect("exists").opening(20).as_deref(),
            Some("Ratios compare two…")
        );
    }

    #[test]
    fn a_link_finds_its_note_whatever_the_case() {
        let notes = nested()
            .note(0, "n2")
            .titled(0, "n2", "Proportion")
            .block(0, "n2", "c1", None, 0, "builds on [[ratios]]")
            .build();

        assert_eq!(notes.by_title("RATIOS"), Some(&NoteId::new("n1")));
        assert_eq!(notes.backlinks(&NoteId::new("n1")), vec![&NoteId::new("n2")]);
    }

    #[test]
    fn a_link_to_a_note_that_does_not_exist_is_a_thing_to_write_not_an_error() {
        let notes = nested().block(0, "n1", "b5", None, 9, "see also [[Percentages]]").build();

        assert_eq!(notes.wanted(), vec!["Percentages".to_owned()]);
    }

    #[test]
    fn an_orphan_links_to_nothing_and_nothing_links_to_it() {
        let notes = nested()
            .note(0, "n2")
            .titled(0, "n2", "Proportion")
            .block(0, "n2", "c1", None, 0, "builds on [[Ratios]]")
            .note(0, "n3")
            .titled(0, "n3", "Loose")
            .block(0, "n3", "d1", None, 0, "nothing points here")
            .build();

        // n1 is linked to, n2 links out, n3 does neither.
        assert_eq!(notes.orphans(), vec![&NoteId::new("n3")]);
    }

    #[test]
    fn tags_are_counted_per_note_and_not_per_mention() {
        let notes = nested()
            .block(0, "n1", "b5", None, 9, "#gmat and #gmat again")
            .note(0, "n2")
            .block(0, "n2", "c1", None, 0, "#gmat #verbal")
            .build();

        let tags = notes.tags();
        assert_eq!(tags.get("gmat"), Some(&2));
        assert_eq!(tags.get("verbal"), Some(&1));
    }

    #[test]
    fn notes_are_listed_most_recently_edited_first() {
        let notes = Builder::new()
            .note(0, "n1")
            .block(0, "n1", "b1", None, 0, "old")
            .note(0, "n2")
            .block(5, "n2", "c1", None, 0, "new")
            .build();

        assert_eq!(
            notes.pages().iter().map(|page| page.note.as_str()).collect::<Vec<_>>(),
            vec!["n2", "n1"]
        );
    }

    #[test]
    fn a_rebuild_is_identical() {
        // I-2. Three lines, and the only thing that catches a `HashMap` that
        // slipped past clippy inside a nested type.
        let builder = nested().note(0, "n2").block(1, "n2", "c1", None, 0, "[[Ratios]]");

        let once = builder.build();
        let twice = builder.build();

        assert_eq!(once.pages().len(), twice.pages().len());
        for (left, right) in once.pages().iter().zip(twice.pages()) {
            assert_eq!(*left, right);
            assert_eq!(left.in_order(), right.in_order());
        }
        assert_eq!(once.tags(), twice.tags());
        assert_eq!(once.wanted(), twice.wanted());
    }

    #[test]
    fn the_plain_text_of_a_note_is_its_words_without_its_punctuation() {
        let notes = nested().build();
        let page = notes.page(&NoteId::new("n1")).expect("exists");

        assert_eq!(page.plain(), "Ratios\nCompares two quantities.\n- part to part\n- a:b");
        assert_eq!(page.words(), 10);
    }
}
