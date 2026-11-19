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

use crate::dates::FoundDate;
use crate::ids::{BlockId, NoteId};
use crate::markdown;
use crate::memo::{self, Memo};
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
    /// When its words last changed (ADR-0111).
    ///
    /// Not when the block was last upserted: moving a block, or ticking its
    /// box, rewrites it without writing anything new in it, and *tomorrow* in
    /// a line written on Monday must still mean Tuesday after it is ticked on
    /// Wednesday. [`crate::dates`] reads relative dates against this.
    pub written: Timestamp,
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
    /// Whether the reader keeps it at the top of the shelf (ADR-0110).
    pub pinned: bool,
    /// Whether the reader put it away (ADR-0110). **About the shelf only**:
    /// an archived note is still searched, linked and studied from (I-81).
    pub archived: bool,
    /// Blocks by id. Order is the tree, not this map.
    blocks: BTreeMap<BlockId, Held>,
}

impl Page {
    /// A fingerprint of everything a reading of this note depends on: its
    /// title, and every block's place, words and the instant they were
    /// written (ADR-0160). Two pages with the same fingerprint read the same.
    pub fn fingerprint(&self) -> u64 {
        let mut parts: Vec<Vec<u8>> = Vec::with_capacity(self.blocks.len() * 4 + 1);
        parts.push(self.title.as_deref().unwrap_or("\u{0}").as_bytes().to_vec());
        for (id, held) in &self.blocks {
            parts.push(id.as_str().as_bytes().to_vec());
            parts.push(
                held.parent.as_ref().map_or(&b""[..], |p| p.as_str().as_bytes()).to_vec(),
            );
            let mut placed = held.order.to_le_bytes().to_vec();
            placed.extend_from_slice(&held.written.as_millis().to_le_bytes());
            parts.push(placed);
            parts.push(held.text.as_bytes().to_vec());
        }
        let borrowed: Vec<&[u8]> = parts.iter().map(Vec::as_slice).collect();
        memo::print(&borrowed)
    }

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

    /// The first few lines of the note, as a card draws them (ADR-0110).
    ///
    /// **A box stays a box**, so a list pinned to Today reads as a list and
    /// not as a run of brackets; a heading says it is one; everything else is
    /// its plain words, each line cut on a word at `characters`. Blank lines
    /// and dividers are skipped - a card is too small to spend a line on
    /// nothing. The second half is whether there is more than was shown, so a
    /// surface can say so rather than letting the card look like the note.
    pub fn glimpse(&self, lines: usize, characters: usize) -> (Vec<Glimpse>, bool) {
        let mut out: Vec<Glimpse> = Vec::new();
        let mut more = false;
        for held in self.in_order() {
            let Some(line) = markdown::parse(&held.text).into_iter().next() else {
                continue;
            };
            let look = match line.kind {
                markdown::Kind::Heading(_) => Look::Heading,
                markdown::Kind::Task(done) => Look::Box { done },
                markdown::Kind::Divider => continue,
                _ => Look::Line,
            };
            let words = markdown::shown(&line.text);
            if words.is_empty() {
                continue;
            }
            if out.len() == lines {
                more = true;
                break;
            }
            out.push(Glimpse { look, text: cut(&words, characters) });
        }
        (out, more)
    }

    /// The note's boxes, in reading order: which block, whether it is ticked,
    /// and its plain words (ADR-0110).
    ///
    /// What a note sheet draws as boxes to tick. The block is what a tick
    /// rewrites, through [`crate::markdown::check`], so the box a reader taps
    /// is the line that changes and nothing else does.
    pub fn checklist(&self) -> Vec<(BlockId, bool, String)> {
        let mut out = Vec::new();
        for held in self.in_order() {
            if let Some(line) = markdown::parse(&held.text).into_iter().next() {
                if let markdown::Kind::Task(done) = line.kind {
                    out.push((held.block.clone(), done, markdown::shown(&line.text)));
                }
            }
        }
        out
    }

    /// How many of the note's boxes are ticked, and how many there are.
    ///
    /// **Two counts, never a percentage** - "3 of 7" is a list half done; "43%"
    /// is a score, and a shopping list is not graded.
    pub fn boxes(&self) -> (usize, usize) {
        let mut done = 0;
        let mut total = 0;
        for held in self.blocks.values() {
            if let Some(line) = markdown::parse(&held.text).into_iter().next() {
                if let markdown::Kind::Task(ticked) = line.kind {
                    total += 1;
                    done += usize::from(ticked);
                }
            }
        }
        (done, total)
    }

    /// Whether there is nothing on it at all: no name and no words.
    ///
    /// A note started and left before a word was typed. It is in the log, as
    /// everything is, and it has nothing a card could show.
    pub fn is_blank(&self) -> bool {
        self.title.as_ref().map_or(true, |title| title.trim().is_empty()) && self.words() == 0
    }
}

/// How a line of a note looks on a card (ADR-0110).
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Look {
    /// A heading in the note.
    Heading,
    /// A box, ticked or not.
    Box {
        /// Whether it is ticked.
        done: bool,
    },
    /// Anything else: a paragraph, a bullet, a quote, a line of code.
    Line,
}

/// One line of a note as a card shows it: [`Page::glimpse`].
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Glimpse {
    /// How it looks.
    pub look: Look,
    /// Its plain words, cut on a word.
    pub text: String,
}

/// Cuts plain words to at most `characters`, on a word, with an ellipsis.
fn cut(plain: &str, characters: usize) -> String {
    let plain = plain.trim();
    if plain.chars().count() <= characters {
        return plain.to_owned();
    }
    let head: String = plain.chars().take(characters).collect();
    let head = head.rsplit_once(' ').map_or(head.as_str(), |(head, _)| head);
    format!("{}…", head.trim_end())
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
    /// Which note a block was written in, **kept after the block is removed**.
    ///
    /// A card cut from a note names a block as its source (`CardCreated`), and
    /// the card outlives the line it came from: rewriting a note must not cut
    /// the card loose from it. Block ids are minted once and never reused, so
    /// this never has to forget anything.
    origins: BTreeMap<BlockId, NoteId>,
    /// Dates found in a note that the reader said not to offer (ADR-0111):
    /// the note, the block and the words that said it.
    hidden: BTreeSet<(NoteId, BlockId, String)>,
    /// The dates read out of each note, kept until the note's words change
    /// (ADR-0160). Not part of what the notes are: see [`crate::memo`].
    dates: Memo<(NoteId, i16), Vec<FoundDate>>,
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
                    pinned: false,
                    archived: false,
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
                // The same words, perhaps with the box ticked the other way, are
                // not new words: when they were written stays.
                let unticked = |text: &str| {
                    markdown::check(text, false).unwrap_or_else(|| text.to_owned())
                };
                let written = page
                    .blocks
                    .get(block)
                    .filter(|held| unticked(&held.text) == unticked(text))
                    .map_or(op.at, |held| held.written);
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
                        written,
                    },
                );
                page.edited = op.at;
                self.homes.insert(block.clone(), note.clone());
                self.origins.entry(block.clone()).or_insert_with(|| note.clone());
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

            // **Neither moves `edited`.** Pinning a note or putting it away is
            // the reader arranging the shelf, not writing, and a note that
            // jumped to the top of "newest" because it was pinned would be
            // lying about when it was last touched. A note these name before
            // its creating op has arrived is started, for the reason a title
            // is: losing a pin because a pull stopped one op early is not a
            // way to be strict.
            OpKind::NotePinned { note, pinned } => {
                self.page_or_start(note, op.at).pinned = *pinned;
            }

            OpKind::NoteArchived { note, archived } => {
                self.page_or_start(note, op.at).archived = *archived;
            }

            // Not a page's state: a hidden date belongs to words that may not
            // have arrived yet, and to a note that may be archived and back.
            OpKind::DateHidden { note, block, said, hidden } => {
                let key = (note.clone(), block.clone(), said.clone());
                if *hidden {
                    self.hidden.insert(key);
                } else {
                    self.hidden.remove(&key);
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
            pinned: false,
            archived: false,
            blocks: BTreeMap::new(),
        })
    }

    /// Whether the reader said a date found in `note` is not to be offered
    /// (ADR-0111).
    pub fn is_hidden(&self, note: &NoteId, block: &BlockId, said: &str) -> bool {
        self.hidden.contains(&(note.clone(), block.clone(), said.to_owned()))
    }

    /// What reading a note for its dates found, remembered until the note
    /// changes (ADR-0160). [`crate::dates::found_in`] is the way in.
    pub(crate) fn dates_memo(&self) -> &Memo<(NoteId, i16), Vec<FoundDate>> {
        &self.dates
    }

    /// One note.
    pub fn page(&self, note: &NoteId) -> Option<&Page> {
        self.pages.get(note)
    }

    /// The note a block was written in, even after the block was removed.
    ///
    /// What a card made from a note points back through (ADR-0117 §6): the
    /// line it was cut from may be long gone, and the note is still where it
    /// came from.
    pub fn note_of(&self, block: &BlockId) -> Option<&Page> {
        self.origins.get(block).and_then(|note| self.pages.get(note))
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

    /// The notes on one shelf, in the order a grid draws them (ADR-0110).
    ///
    /// `archived` picks the shelf: the reader's notes, or the ones they put
    /// away. On the reader's own shelf **pinned notes come first**, then the
    /// rest, each most recently edited first; on the archive a pin means
    /// nothing until the note comes back, so it is newest first only. A
    /// `label` narrows either shelf to the notes carrying that `#tag`,
    /// ignoring case. Blank notes - started and never written, with no name -
    /// are on no shelf: there is nothing on them to show.
    pub fn shelf(&self, archived: bool, label: Option<&str>) -> Vec<&Page> {
        let wanted = label.map(str::to_lowercase);
        let mut out: Vec<&Page> = self
            .pages
            .values()
            .filter(|page| page.archived == archived && !page.is_blank())
            .filter(|page| {
                wanted.as_ref().map_or(true, |wanted| {
                    page.tags().iter().any(|tag| tag.to_lowercase() == *wanted)
                })
            })
            .collect();
        out.sort_by(|left, right| {
            let pins = if archived {
                std::cmp::Ordering::Equal
            } else {
                right.pinned.cmp(&left.pinned)
            };
            pins.then_with(|| right.edited.cmp(&left.edited))
                .then_with(|| left.note.cmp(&right.note))
        });
        out
    }

    /// Every label on one shelf, and how many of its notes carry it.
    ///
    /// A label is a `#tag` (ADR-0110: labels, not colours). Alphabetical, so
    /// the row of labels stays where the reader last saw it however the counts
    /// move; the spelling is the one the first note in id order used, so
    /// `#Exam` and `#exam` are one label and always show the same way.
    pub fn labels(&self, archived: bool) -> Vec<(String, usize)> {
        let mut found: BTreeMap<String, (String, usize)> = BTreeMap::new();
        for page in self.pages.values() {
            if page.archived != archived || page.is_blank() {
                continue;
            }
            let mut on_page: BTreeSet<String> = BTreeSet::new();
            for tag in page.tags() {
                let key = tag.to_lowercase();
                if on_page.insert(key.clone()) {
                    found.entry(key).or_insert_with(|| (tag.clone(), 0)).1 += 1;
                }
            }
        }
        found.into_values().collect()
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

    /// Who links to every note, in one pass (ADR-0160): the same answer as
    /// asking [`Self::backlinks`] of each note in turn, without reading every
    /// note's links once per note.
    ///
    /// A list of all notes wants the backlinks of each. Asked one at a time
    /// that is every note's links read once for every other note - the square
    /// of the shelf, and a tenth of a refresh on a year of notes. Here each
    /// note's links are read once, against one index of titles.
    pub fn all_backlinks(&self) -> BTreeMap<&NoteId, Vec<&NoteId>> {
        // Title -> the note it names. The lowest id wins a duplicated title,
        // as in [`Self::by_title`]: the map is walked in id order and the
        // first to claim a title keeps it.
        let mut titled: BTreeMap<String, &NoteId> = BTreeMap::new();
        for (note, page) in &self.pages {
            if let Some(title) = &page.title {
                titled.entry(title.trim().to_lowercase()).or_insert(note);
            }
        }
        let mut out: BTreeMap<&NoteId, Vec<&NoteId>> = BTreeMap::new();
        for (from, page) in &self.pages {
            let mut named: BTreeSet<&NoteId> = BTreeSet::new();
            for link in page.links() {
                if let Some(to) = titled.get(&link.trim().to_lowercase()) {
                    if *to != from {
                        named.insert(*to);
                    }
                }
            }
            // `from` arrives in id order, so each list is in id order too.
            for to in named {
                out.entry(to).or_default().push(from);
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

        fn pinned(self, day: i64, note: &str, pinned: bool) -> Self {
            self.push(day, OpKind::NotePinned { note: NoteId::new(note), pinned })
        }

        fn archived(self, day: i64, note: &str, archived: bool) -> Self {
            self.push(day, OpKind::NoteArchived { note: NoteId::new(note), archived })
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
    fn every_notes_backlinks_in_one_pass_match_asking_each_note() {
        // Two notes share a title (the lowest id is the one a link means), a
        // note links to itself, one links twice, and one links to nothing.
        let notes = nested()
            .note(0, "n2")
            .titled(0, "n2", "Proportion")
            .block(0, "n2", "c1", None, 0, "builds on [[ratios]] and [[Ratios]] again")
            .note(0, "n3")
            .titled(0, "n3", "ratios")
            .block(0, "n3", "d1", None, 0, "see [[Proportion]], and [[ratios]] itself")
            .note(0, "n4")
            .block(0, "n4", "e1", None, 0, "about [[Nothing written yet]] and [[PROPORTION]]")
            .build();

        let all = notes.all_backlinks();
        for id in ["n1", "n2", "n3", "n4"] {
            let note = NoteId::new(id);
            let one_at_a_time = notes.backlinks(&note);
            let in_one_pass = all.get(&note).cloned().unwrap_or_default();
            assert_eq!(in_one_pass, one_at_a_time, "backlinks of {id}");
        }
        assert_eq!(
            all.get(&NoteId::new("n1")).cloned().unwrap_or_default(),
            vec![&NoteId::new("n2"), &NoteId::new("n3")],
            "the lowest id carries a shared title"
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
    fn a_block_still_names_its_note_after_it_is_removed() {
        // ADR-0117 §6: a card cut from a line outlives the line.
        let notes = nested().removed(1, "b2").build();

        assert!(notes.page(&NoteId::new("n1")).is_some_and(|page| page
            .in_order()
            .iter()
            .all(|held| held.block.as_str() != "b2")));
        assert_eq!(
            notes.note_of(&BlockId::new("b2")).map(|page| page.note.as_str()),
            Some("n1")
        );
        assert!(notes.note_of(&BlockId::new("never-written")).is_none());
    }

    #[test]
    fn a_rebuild_keeps_every_pin_and_every_archive() {
        // I-2 for ADR-0110's two ops: the shelf a rebuild draws is the shelf
        // the log describes, in the same order, twice.
        let builder = nested()
            .note(1, "n2")
            .block(1, "n2", "c1", None, 0, "#exam - [ ] past papers")
            .pinned(2, "n2", true)
            .archived(3, "n1", true);

        let once = builder.build();
        let twice = builder.build();

        for archived in [false, true] {
            let left: Vec<&NoteId> =
                once.shelf(archived, None).iter().map(|p| &p.note).collect();
            let right: Vec<&NoteId> =
                twice.shelf(archived, None).iter().map(|p| &p.note).collect();
            assert_eq!(left, right);
            assert_eq!(once.labels(archived), twice.labels(archived));
        }
    }

    // ---- ADR-0110: kept like Keep ----

    /// Three written notes, a day apart: `old`, `mid`, `new`.
    fn three() -> Builder {
        Builder::new()
            .note(0, "old")
            .block(0, "old", "o1", None, 0, "First thing written #exam")
            .note(1, "mid")
            .block(1, "mid", "m1", None, 0, "Middle #Exam #trip")
            .note(2, "new")
            .block(2, "new", "w1", None, 0, "Newest")
    }

    fn ids(pages: &[&Page]) -> Vec<String> {
        pages.iter().map(|page| page.note.as_str().to_owned()).collect()
    }

    #[test]
    fn a_pinned_note_leads_the_shelf_and_the_rest_are_newest_first() {
        let notes = three().pinned(3, "old", true).build();
        assert_eq!(ids(&notes.shelf(false, None)), vec!["old", "new", "mid"]);
    }

    #[test]
    fn pinning_a_note_does_not_make_it_newer() {
        // Pinning is arranging, not writing: `edited` is when a word changed.
        let before = three().build();
        let after = three().pinned(9, "old", true).pinned(10, "old", false).build();
        let edited = |notes: &Notes| notes.page(&NoteId::new("old")).map(|page| page.edited);
        assert_eq!(edited(&before), edited(&after));
        assert_eq!(ids(&after.shelf(false, None)), vec!["new", "mid", "old"]);
    }

    #[test]
    fn the_last_pin_for_a_note_is_its_state() {
        let notes = three().pinned(3, "mid", true).pinned(4, "mid", false).build();
        assert!(!notes.page(&NoteId::new("mid")).is_some_and(|page| page.pinned));
        assert_eq!(ids(&notes.shelf(false, None)), vec!["new", "mid", "old"]);
    }

    #[test]
    fn an_archived_note_leaves_the_shelf_for_the_archive_and_comes_back() {
        let put_away = three().archived(3, "mid", true).build();
        assert_eq!(ids(&put_away.shelf(false, None)), vec!["new", "old"]);
        assert_eq!(ids(&put_away.shelf(true, None)), vec!["mid"]);

        let back = three().archived(3, "mid", true).archived(4, "mid", false).build();
        assert_eq!(ids(&back.shelf(false, None)), vec!["new", "mid", "old"]);
        assert!(back.shelf(true, None).is_empty());
    }

    #[test]
    fn a_pin_waits_on_the_archive_and_returns_with_the_note() {
        // A pinned note put away is not pinned at the top of anything; brought
        // back, it is pinned again, because nobody unpinned it.
        let notes = three().pinned(3, "old", true).archived(4, "old", true).build();
        assert_eq!(ids(&notes.shelf(false, None)), vec!["new", "mid"]);

        let back = three()
            .pinned(3, "old", true)
            .archived(4, "old", true)
            .archived(5, "old", false)
            .build();
        assert_eq!(ids(&back.shelf(false, None)), vec!["old", "new", "mid"]);
    }

    #[test]
    fn archiving_a_note_changes_its_shelf_and_nothing_it_holds() {
        // I-81. What the note says, links to and is linked from is the same
        // archived as not: putting a note away is not forgetting it.
        let base = nested().note(1, "n2").block(1, "n2", "c1", None, 0, "See [[Ratios]] #exam");
        let kept = base.build();
        let away = nested()
            .note(1, "n2")
            .block(1, "n2", "c1", None, 0, "See [[Ratios]] #exam")
            .archived(2, "n1", true)
            .archived(2, "n2", true)
            .build();

        for note in ["n1", "n2"] {
            let id = NoteId::new(note);
            let (Some(left), Some(right)) = (kept.page(&id), away.page(&id)) else {
                panic!("{note} is missing");
            };
            assert_eq!(left.in_order(), right.in_order());
            assert_eq!(left.source(), right.source());
            assert_eq!(left.links(), right.links());
            assert_eq!(left.tags(), right.tags());
            assert_eq!(left.edited, right.edited);
            assert_eq!(kept.backlinks(&id), away.backlinks(&id));
        }
        assert_eq!(kept.wanted(), away.wanted());
        assert_eq!(kept.tags(), away.tags());
    }

    #[test]
    fn a_pin_for_a_note_not_yet_arrived_is_not_lost() {
        let notes = Builder::new()
            .pinned(0, "early", true)
            .note(1, "early")
            .block(1, "early", "e1", None, 0, "Arrived after its pin")
            .build();
        assert!(notes.page(&NoteId::new("early")).is_some_and(|page| page.pinned));
    }

    #[test]
    fn a_note_with_no_name_and_no_words_is_on_no_shelf() {
        let notes = three().note(5, "blank").titled(6, "named", "Packing").build();
        assert_eq!(ids(&notes.shelf(false, None)), vec!["named", "new", "mid", "old"]);
    }

    #[test]
    fn a_label_narrows_a_shelf_whatever_its_case() {
        let notes = three().build();
        assert_eq!(ids(&notes.shelf(false, Some("exam"))), vec!["mid", "old"]);
        assert_eq!(ids(&notes.shelf(false, Some("TRIP"))), vec!["mid"]);
        assert!(notes.shelf(false, Some("nothing")).is_empty());
    }

    #[test]
    fn labels_are_counted_per_note_case_folded_and_alphabetical() {
        let notes = three().build();
        // `#exam` and `#Exam` are one label, spelt as the first note in id
        // order had it - `mid`, which wrote `#Exam`.
        assert_eq!(notes.labels(false), vec![("Exam".to_owned(), 2), ("trip".to_owned(), 1)]);
        let away = three().archived(3, "mid", true).build();
        assert_eq!(away.labels(false), vec![("exam".to_owned(), 1)]);
        assert_eq!(away.labels(true), vec![("Exam".to_owned(), 1), ("trip".to_owned(), 1)]);
    }

    #[test]
    fn a_glimpse_keeps_boxes_as_boxes_and_says_when_there_is_more() {
        let notes = Builder::new()
            .note(0, "list")
            .block(0, "list", "h", None, 0, "# Packing")
            .block(0, "list", "a", Some("h"), 0, "- [x] passport")
            .block(0, "list", "b", Some("h"), 1, "- [ ] charger")
            .block(0, "list", "d", Some("h"), 2, "---")
            .block(0, "list", "c", Some("h"), 3, "Leave by **six**")
            .build();
        let Some(page) = notes.page(&NoteId::new("list")) else { panic!("no note") };

        let (all, more) = page.glimpse(10, 80);
        assert!(!more);
        assert_eq!(
            all,
            vec![
                Glimpse { look: Look::Heading, text: "Packing".into() },
                Glimpse { look: Look::Box { done: true }, text: "passport".into() },
                Glimpse { look: Look::Box { done: false }, text: "charger".into() },
                // The divider is skipped; the emphasis is taken off.
                Glimpse { look: Look::Line, text: "Leave by six".into() },
            ]
        );

        let (two, more) = page.glimpse(2, 80);
        assert_eq!(two.len(), 2);
        assert!(more);
        assert_eq!(page.boxes(), (1, 2));
    }

    #[test]
    fn a_long_line_in_a_glimpse_is_cut_on_a_word() {
        let notes = Builder::new()
            .note(0, "long")
            .block(0, "long", "a", None, 0, "one two three four five six")
            .build();
        let Some(page) = notes.page(&NoteId::new("long")) else { panic!("no note") };
        let (lines, _) = page.glimpse(1, 12);
        assert_eq!(lines[0].text, "one two…");
    }

    #[test]
    fn the_plain_text_of_a_note_is_its_words_without_its_punctuation() {
        let notes = nested().build();
        let page = notes.page(&NoteId::new("n1")).expect("exists");

        assert_eq!(page.plain(), "Ratios\nCompares two quantities.\n- part to part\n- a:b");
        assert_eq!(page.words(), 10);
    }
}
