//! Finding things again.
//!
//! A second brain that cannot be searched is a drawer. This is the index -
//! `core/search` was the last unbuilt module named in `architecture.md`, and it
//! was the one every other part of the product was quietly assuming.
//!
//! # BM25, and why not something cleverer
//!
//! Okapi BM25: the ranking function every full-text engine has used for thirty
//! years, four lines of arithmetic, and a person can check any score by hand.
//! The alternatives were considered and each loses something this project will
//! not give up:
//!
//! - **Vector search** needs an embedding, which needs a model call, which
//!   needs the network - and search that stops working on a train is not
//!   search. It belongs *beside* this later (`pgvector` is already in the
//!   plan), never instead of it.
//! - **A trained ranker** would need clicks nobody has yet, and would break
//!   I-4 the moment it learned anything, because learning needs a clock.
//! - **Substring matching** is not ranking. It finds the same forty documents
//!   in an order nobody chose.
//!
//! # Exact in the index, forgiving in the query
//!
//! The index holds words exactly as written. Every bit of forgiveness -
//! plurals, prefixes, typos - happens at **query time**, on the way in.
//!
//! That is deliberate and it is the opposite of what most engines do. A
//! stemmer applied at index time destroys a distinction permanently and
//! silently: `crates/core/src/lexicon.rs` refuses one for exactly that reason,
//! because a concept match that fires on the wrong word lights the wrong star.
//! Doing the widening on the query side keeps the index honest, keeps the
//! failure visible in one place, and lets it be **graded**: a word and its
//! other grammatical number are the same search and are looked up together,
//! while a prefix or an edit away is a *guess* and only earns a turn when
//! nothing real was found. So an exact match is never diluted by one that
//! merely looks similar.
//!
//! # What it does not do
//!
//! No phrase queries. Phrases need term positions, which roughly doubles the
//! index, and nothing in this product has yet wanted one badly enough to pay
//! for it. No boolean operators - somebody typing `AND` is searching for the
//! word "and". Both are additions, not redesigns, when a real reader asks.

use crate::ids::{BlockId, CaptureId, HighlightId, NoteId};
use crate::lexicon::normalise;
use crate::markdown;
use crate::op::{Op, OpKind};
use crate::projection::Projection;
use std::collections::{BTreeMap, BTreeSet};

/// Where something was found.
///
/// Deliberately not a single opaque id: a hit in a note's title and a hit in
/// one of its paragraphs are different answers, and a surface that wants to
/// scroll to the paragraph needs to be told which one.
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Where {
    /// A saved page, matched on its title.
    Capture(CaptureId),
    /// A saved page, matched on its words (ADR-0115). Its own document rather
    /// than folded into the title's, so a title match still ranks above a
    /// word on page forty, and the excerpt is the passage that matched.
    Page(CaptureId),
    /// A note, matched on its title.
    Note(NoteId),
    /// One block inside a note.
    Block(NoteId, BlockId),
    /// A marked passage inside a capture.
    Highlight(CaptureId, HighlightId),
}

impl Where {
    /// Which of the three kinds of thing this is, for filtering.
    pub fn sort(&self) -> Sort {
        match self {
            Where::Capture(_) | Where::Page(_) => Sort::Capture,
            Where::Note(_) | Where::Block(_, _) => Sort::Note,
            Where::Highlight(_, _) => Sort::Highlight,
        }
    }
}

/// The kinds of thing that can be searched.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Sort {
    /// Something the reader saved.
    Capture,
    /// Something the reader wrote.
    Note,
    /// Something the reader marked.
    Highlight,
}

/// Which kinds of thing to look in.
///
/// A parameter rather than query syntax (`in:notes`) because the core decides
/// and the surface renders: a filter chip is a control, and a control's state
/// belongs in the call, not parsed back out of a string somebody typed.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Scope {
    /// Saved pages.
    pub captures: bool,
    /// Written notes and their blocks.
    pub notes: bool,
    /// Marked passages.
    pub highlights: bool,
}

impl Default for Scope {
    fn default() -> Self {
        Self::everything()
    }
}

impl Scope {
    /// Everywhere.
    pub const fn everything() -> Self {
        Self { captures: true, notes: true, highlights: true }
    }

    /// Only one kind.
    pub const fn only(sort: Sort) -> Self {
        Self {
            captures: matches!(sort, Sort::Capture),
            notes: matches!(sort, Sort::Note),
            highlights: matches!(sort, Sort::Highlight),
        }
    }

    /// Whether this scope admits a hit.
    pub fn admits(&self, at: &Where) -> bool {
        match at.sort() {
            Sort::Capture => self.captures,
            Sort::Note => self.notes,
            Sort::Highlight => self.highlights,
        }
    }
}

/// How a query term was matched, best kind first.
///
/// Carried out to the caller because "did this match what I typed, or something
/// that looked like it?" is a question a search box has to be able to answer.
/// A result that only matched on a guessed spelling should say so rather than
/// sitting silently among the exact ones - which is why [`Ranked::how`] reports
/// the **strongest** kind the hit has: a row badged "did you mean" is one where
/// nothing the reader actually typed was found.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Match {
    /// The word, as typed.
    Exact,
    /// Its singular or plural.
    Number,
    /// A word starting with what was typed. Only ever the last term, because
    /// only the last term is one somebody might still be typing.
    Prefix,
    /// A word an edit or two away. The last resort.
    Near,
}

/// How much a match of each kind counts, relative to an exact one.
///
/// A prefix match on a half-typed word is a guess about intent and a near match
/// is a guess about spelling; neither should outrank somebody's actual word.
/// The gaps are wide on purpose - a document matching two terms exactly must
/// beat one matching three where two were guesses.
const CONFIDENCE: [f64; 4] = [1.0, 0.85, 0.6, 0.4];

impl Match {
    fn confidence(self) -> f64 {
        CONFIDENCE[self as usize]
    }
}

/// One result.
#[derive(Clone, PartialEq, Debug)]
pub struct Ranked {
    /// Where it is.
    pub at: Where,
    /// Its BM25 score, discounted by how much of the match was guessed.
    pub score: f64,
    /// The indexed words that actually matched, in query order.
    pub matched: Vec<String>,
    /// The strongest kind of match this hit has. `Exact` when any query word
    /// was found as written; `Near` only when every one of them was a guess.
    pub how: Match,
}

/// BM25's term-frequency saturation. The standard value.
///
/// Controls how quickly repetition stops helping: a word appearing ten times in
/// a paragraph does not make it ten times more about that word.
const K1: f64 = 1.2;

/// BM25's length normalisation. The standard value.
///
/// How much a long document is penalised for being long. Zero would let a
/// thousand-word note outrank a one-line note that is entirely about the term.
const B: f64 = 0.75;

/// How much a title counts, as a multiple of a word in the body.
///
/// A note called "Ratios" is *about* ratios in a way that a note mentioning the
/// word three times is not. Three is a judgement, and the standard cheap way to
/// weight a field inside a single-field BM25: count the term that many times.
const TITLE_WEIGHT: u32 = 3;

/// The shortest word a prefix match will expand.
///
/// Two characters match most of the vocabulary and rank it by nothing. Three is
/// where a prefix starts to mean something.
const PREFIX_FLOOR: usize = 3;

/// How many vocabulary words one prefix may expand to.
///
/// A cap rather than a cliff: the expansion is taken in the index's own order,
/// which is alphabetical, so a very common prefix takes the first slice rather
/// than an arbitrary one. Deterministic either way, which is the requirement.
const PREFIX_FANOUT: usize = 24;

/// The shortest word a near match will be attempted for.
///
/// Below this an edit away is a different word: `cat` and `car` are not a typo
/// for each other, and correcting one to the other is worse than finding
/// nothing.
const NEAR_FLOOR: usize = 4;

/// How far a near match may reach, by word length.
///
/// One edit for a short word, two for a long one. A long word is more likely to
/// be mistyped and less likely to collide with a different word.
fn near_distance(word: &str) -> usize {
    if word.chars().count() >= 8 {
        2
    } else {
        1
    }
}

/// The inverted index.
///
/// `BTreeMap` throughout, and not only for I-2: the *ordering* is what makes
/// prefix expansion a range scan rather than a full sweep of the vocabulary.
#[derive(Clone, Debug, Default)]
pub struct Index {
    /// Word to the documents holding it, and how often.
    postings: BTreeMap<String, BTreeMap<Where, u32>>,
    /// Length of each document, in words.
    lengths: BTreeMap<Where, u32>,
    /// The distinct words each document contributed, so taking it out again
    /// touches only its own posting lists.
    ///
    /// **A forward index, and it exists to stop `erase` being quadratic.**
    /// Without it the only way to find a document in the postings is to walk
    /// every word in the vocabulary, and `write` erases before it writes - so
    /// every re-save of a block paid for the whole corpus. Measured at 100 edits
    /// against a vocabulary of 1k, 5k and 20k documents: 1.6ms, 12.7ms, 418ms.
    /// Nothing about that is visible in a test, and it gets worse as a reader
    /// saves more.
    ///
    /// **One allocation per document, not one per word.** The words are held
    /// joined by a single space, which costs nothing to produce and nothing to
    /// read back: `normalise` has already guaranteed that a word contains no
    /// space, so splitting on one is exact. A boxed slice of boxed words was
    /// the obvious shape and made a cold replay of 100k ops 27% slower - a
    /// hundred thousand small allocations, to fix a path that runs on a save.
    ///
    /// The cost is still memory: roughly the words the postings already hold.
    /// Interning them to integers would remove the duplication and is the right
    /// shape if this ever matters; it is a larger change than the bug warrants.
    terms: BTreeMap<Where, Box<str>>,
    /// Which note a block belongs to, and which capture a highlight is in.
    ///
    /// **A removal op carries only the half that was removed.** `BlockRemoved`
    /// names the block and not its note, so the only way to build the `Where`
    /// was to scan every document in the index looking for a matching block -
    /// once per removed block, and deleting a note removes all of them at once.
    /// Measured at 200 removals against a corpus of 5k and 50k documents: 5.0ms
    /// and 126.8ms. Ten times the corpus, twenty-five times the cost, for an op
    /// that is emphatically not rare.
    owners: Owners,
    /// Sum of every length, for the average.
    total: u64,
}

/// The other half of a removal op, remembered when the thing was written.
#[derive(Clone, Default, Debug)]
struct Owners {
    blocks: BTreeMap<BlockId, NoteId>,
    highlights: BTreeMap<HighlightId, CaptureId>,
}

impl Projection for Index {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::CaptureSaved { capture, title, .. } => {
                // The url is deliberately not indexed. It is a bag of
                // characters nobody searches for, and indexing it makes every
                // document on one host a match for that host's name.
                self.write(Where::Capture(capture.clone()), title, TITLE_WEIGHT);
            }

            OpKind::CaptureRead { capture, text } => {
                self.write(Where::Page(capture.clone()), text, 1);
            }

            OpKind::NoteTitled { note, title } => {
                self.write(Where::Note(note.clone()), title, TITLE_WEIGHT);
            }

            OpKind::BlockUpserted { note, block, text, .. } => {
                self.owners.blocks.insert(block.clone(), note.clone());
                self.write(
                    Where::Block(note.clone(), block.clone()),
                    &markdown::plain(text),
                    1,
                );
            }

            OpKind::BlockRemoved { block } => {
                // The block's note is not on the op, so it is remembered from
                // when the block was written rather than searched for.
                if let Some(note) = self.owners.blocks.remove(block) {
                    self.erase(&Where::Block(note, block.clone()));
                }
            }

            OpKind::HighlightAdded { highlight, capture, anchor, note, .. } => {
                // The marked text and whatever was typed alongside it. The
                // prefix and suffix are context for finding the range again,
                // not content, so they are not indexed - a highlight would
                // otherwise match on the sentence next to the one somebody
                // marked.
                let mut text = anchor.exact.clone();
                if let Some(note) = note {
                    text.push(' ');
                    text.push_str(note);
                }
                self.owners.highlights.insert(highlight.clone(), capture.clone());
                self.write(Where::Highlight(capture.clone(), highlight.clone()), &text, 1);
            }

            OpKind::HighlightRemoved { highlight } => {
                if let Some(capture) = self.owners.highlights.remove(highlight) {
                    self.erase(&Where::Highlight(capture, highlight.clone()));
                }
            }

            _ => {}
        }
    }
}

impl Index {
    /// Replaces a document's terms with the ones in `text`.
    ///
    /// An upsert, because `BlockUpserted` is one: a block rewritten must not
    /// leave the words it used to contain in the index, or a search finds a
    /// paragraph by a word somebody deleted an hour ago.
    fn write(&mut self, at: Where, text: &str, weight: u32) {
        self.erase(&at);

        let mut counts: BTreeMap<String, u32> = BTreeMap::new();
        let mut length = 0u32;
        for word in normalise(text).split(' ').filter(|word| !word.is_empty()) {
            *counts.entry(word.to_owned()).or_insert(0) += weight;
            length = length.saturating_add(weight);
        }

        if length == 0 {
            return;
        }

        let mut held = String::new();
        for (word, count) in counts {
            if !held.is_empty() {
                held.push(' ');
            }
            held.push_str(&word);
            self.postings.entry(word).or_default().insert(at.clone(), count);
        }
        self.terms.insert(at.clone(), held.into_boxed_str());
        self.lengths.insert(at, length);
        self.total = self.total.saturating_add(u64::from(length));
    }

    /// Takes a document out of the index entirely.
    fn erase(&mut self, at: &Where) {
        let Some(length) = self.lengths.remove(at) else { return };
        self.total = self.total.saturating_sub(u64::from(length));

        // Only this document's own words. Empty posting lists are removed
        // rather than left behind, so the vocabulary a prefix scans stays the
        // vocabulary that exists.
        let Some(held) = self.terms.remove(at) else { return };
        for word in held.split(' ').filter(|word| !word.is_empty()) {
            let Some(docs) = self.postings.get_mut(word) else { continue };
            docs.remove(at);
            if docs.is_empty() {
                self.postings.remove(word);
            }
        }
    }

    /// How many documents are indexed.
    pub fn len(&self) -> usize {
        self.lengths.len()
    }

    /// Whether nothing has been indexed.
    pub fn is_empty(&self) -> bool {
        self.lengths.is_empty()
    }

    /// How many distinct words are known.
    pub fn vocabulary(&self) -> usize {
        self.postings.len()
    }

    /// Ranks documents against a query.
    ///
    /// Terms are ANDed *softly*: a document matching more of them scores higher,
    /// and one matching only some still appears. Hard AND is the right default
    /// for a web index with a billion documents and the wrong one for a drawer
    /// with four hundred, where the common failure is finding nothing.
    ///
    /// Ties break on [`Where`], which is a total order, so two documents scoring
    /// identically - which happens constantly in a small corpus - come out the
    /// same way on every device (I-9).
    pub fn look(&self, query: &str, scope: Scope, limit: usize) -> Vec<Ranked> {
        let words: Vec<String> = normalise(query)
            .split(' ')
            .filter(|word| !word.is_empty())
            .map(str::to_owned)
            .collect();

        if words.is_empty() || self.lengths.is_empty() || limit == 0 {
            return Vec::new();
        }

        let docs = self.lengths.len() as f64;
        let average = self.total as f64 / docs;

        let mut scores: BTreeMap<Where, (f64, Vec<String>, Match)> = BTreeMap::new();

        for (at, word) in words.iter().enumerate() {
            // Only the last term may be a prefix: it is the only one somebody
            // might still be typing. Widening an earlier term would match words
            // the reader has already finished and moved past.
            let last = at + 1 == words.len();

            for (found, how) in self.widen(word, last) {
                let Some(postings) = self.postings.get(&found) else { continue };

                // Robertson-Sparck Jones idf, in the form every implementation
                // uses: a word in most documents tells you almost nothing.
                let holding = postings.len() as f64;
                let idf = (1.0 + (docs - holding + 0.5) / (holding + 0.5)).ln();

                for (doc, count) in postings {
                    if !scope.admits(doc) {
                        continue;
                    }
                    let length = f64::from(self.lengths.get(doc).copied().unwrap_or(1));
                    let frequency = f64::from(*count);

                    let saturated = frequency * (K1 + 1.0)
                        / (frequency + K1 * (1.0 - B + B * length / average));

                    let entry = scores.entry(doc.clone()).or_insert((0.0, Vec::new(), how));
                    entry.0 += idf * saturated * how.confidence();
                    if !entry.1.contains(&found) {
                        entry.1.push(found.clone());
                    }
                    entry.2 = entry.2.min(how);
                }
            }
        }

        let mut ranked: Vec<Ranked> = scores
            .into_iter()
            .map(|(at, (score, matched, how))| Ranked { at, score, matched, how })
            .collect();

        ranked.sort_by(|left, right| {
            right.score.total_cmp(&left.score).then_with(|| left.at.cmp(&right.at))
        });
        ranked.truncate(limit);
        ranked
    }

    /// The indexed words one query word should be tried against, best first.
    ///
    /// Tried **in order and stopping at the first kind that hits**: an exact
    /// match is never diluted by a near one. That is the whole reason the
    /// widening lives here rather than in the index.
    fn widen(&self, word: &str, last: bool) -> Vec<(String, Match)> {
        // The word and its other grammatical number go together rather than one
        // falling back to the other: somebody searching `ratio` wants the note
        // that says `ratios` as well, and `ratio` being in the index too is no
        // reason to hide it. Prefix and near are different - those are guesses,
        // and a guess only earns a turn when nothing real was found.
        let mut widened: Vec<(String, Match)> = Vec::new();
        if self.postings.contains_key(word) {
            widened.push((word.to_owned(), Match::Exact));
        }
        for other in number(word) {
            if other != word
                && self.postings.contains_key(&other)
                && !widened.iter().any(|(held, _)| *held == other)
            {
                widened.push((other, Match::Number));
            }
        }
        if !widened.is_empty() {
            return widened;
        }

        if last && word.chars().count() >= PREFIX_FLOOR {
            let expanded: Vec<(String, Match)> = self
                .postings
                .range(word.to_owned()..)
                .take_while(|(found, _)| found.starts_with(word))
                .take(PREFIX_FANOUT)
                .map(|(found, _)| (found.clone(), Match::Prefix))
                .collect();
            if !expanded.is_empty() {
                return expanded;
            }
        }

        if word.chars().count() >= NEAR_FLOOR {
            let reach = near_distance(word);
            // Best by distance, then by how many documents hold it, then
            // alphabetically. The middle term is what makes "recieve" find
            // "receive" rather than some hapax the same distance away.
            let mut best: Option<(usize, usize, String)> = None;
            for (found, docs) in &self.postings {
                let distance = edits(word, found, reach);
                if distance > reach {
                    continue;
                }
                let candidate = (distance, usize::MAX - docs.len(), found.clone());
                if best.as_ref().map_or(true, |held| candidate < *held) {
                    best = Some(candidate);
                }
            }
            if let Some((_, _, found)) = best {
                return vec![(found, Match::Near)];
            }
        }

        Vec::new()
    }
}

/// The other grammatical number of a word, when there is an obvious one.
///
/// Conservative on purpose. This is not a stemmer: it does not touch verb
/// endings, it does not collapse `factorise` into `factorisation`, and it only
/// ever *offers* an alternative that the index is then checked for. The
/// asymmetry with `lexicon::normalise`, which refuses stemming outright, is
/// deliberate and the reason is the cost of being wrong: a wrong concept match
/// lights the wrong star and is silent, while a wrong search match is a row the
/// reader scrolls past.
fn number(word: &str) -> Vec<String> {
    let mut out = Vec::new();
    let length = word.chars().count();

    if let Some(stem) = word.strip_suffix("ies") {
        if stem.chars().count() >= 2 {
            out.push(format!("{stem}y"));
        }
    }
    if let Some(stem) = word.strip_suffix("es") {
        if stem.chars().count() >= 3 {
            out.push(stem.to_owned());
        }
    }
    if let Some(stem) = word.strip_suffix('s') {
        if stem.chars().count() >= 3 && !word.ends_with("ss") {
            out.push(stem.to_owned());
        }
    }

    if length >= 3 && !word.ends_with('s') {
        out.push(format!("{word}s"));
        if let Some(stem) = word.strip_suffix('y') {
            out.push(format!("{stem}ies"));
        }
        if word.ends_with('x') || word.ends_with("ch") || word.ends_with("sh") {
            out.push(format!("{word}es"));
        }
    }

    out
}

/// Damerau-Levenshtein distance, giving up once it passes `cap`.
///
/// Transpositions count as one edit, which matters: `teh` for `the` and `taht`
/// for `that` are the two most common typos there are, and plain Levenshtein
/// charges two for both.
///
/// Two rows rather than a full matrix - except that a transposition needs the
/// row before last, so it keeps three. The early exit is what makes scanning
/// the whole vocabulary affordable: most words are eliminated by their length
/// before a single cell is computed.
fn edits(left: &str, right: &str, cap: usize) -> usize {
    let a: Vec<char> = left.chars().collect();
    let b: Vec<char> = right.chars().collect();

    if a.len().abs_diff(b.len()) > cap {
        return cap + 1;
    }

    let mut prev2: Vec<usize> = Vec::new();
    let mut prev: Vec<usize> = (0..=b.len()).collect();
    let mut current: Vec<usize> = vec![0; b.len() + 1];

    for i in 1..=a.len() {
        current[0] = i;
        let mut row_best = current[0];

        for j in 1..=b.len() {
            let cost = usize::from(a[i - 1] != b[j - 1]);
            let mut value = (current[j - 1] + 1).min(prev[j] + 1).min(prev[j - 1] + cost);

            if i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] {
                value = value.min(prev2[j - 2] + 1);
            }

            current[j] = value;
            row_best = row_best.min(value);
        }

        // Every remaining row can only add, so a row whose best already exceeds
        // the cap can never come back under it.
        if row_best > cap {
            return cap + 1;
        }

        prev2 = std::mem::take(&mut prev);
        prev = std::mem::replace(&mut current, vec![0; b.len() + 1]);
    }

    prev[b.len()]
}

/// Small words that say nothing about what a text is about, left out when a
/// text is asked what it is about (`Index::distinctive`).
const SAID_OF_EVERYTHING: [&str; 40] = [
    "the", "and", "for", "that", "this", "with", "are", "was", "but", "not", "you", "your",
    "have", "has", "had", "from", "they", "their", "there", "what", "when", "which", "will",
    "would", "can", "could", "into", "than", "then", "them", "these", "those", "its", "our",
    "all", "any", "about", "also", "been", "were",
];

impl Index {
    /// The words of `text` that most set it apart from everything indexed:
    /// how often each occurs in it, times how rare it is in the index. Small
    /// words and words of two letters are never distinctive.
    ///
    /// What [`crate::session::Session::related`] asks the index with: a note's
    /// own most distinctive words, as a query, find what else is about the same
    /// thing.
    pub fn distinctive(&self, text: &str, count: usize) -> Vec<String> {
        let mut counts: BTreeMap<String, u32> = BTreeMap::new();
        for word in normalise(text).split(' ') {
            if word.chars().count() > 2 && !SAID_OF_EVERYTHING.contains(&word) {
                *counts.entry(word.to_owned()).or_insert(0) += 1;
            }
        }
        let docs = self.lengths.len().max(1) as f64;
        let mut scored: Vec<(f64, String)> = counts
            .into_iter()
            .map(|(word, count)| {
                let holding = self.postings.get(&word).map_or(0, BTreeMap::len) as f64;
                let rarity = ((docs - holding + 0.5) / (holding + 0.5) + 1.0).ln();
                (f64::from(count) * rarity, word)
            })
            .collect();
        scored.sort_by(|(a, x), (b, y)| b.total_cmp(a).then_with(|| x.cmp(y)));
        scored.into_iter().take(count).map(|(_, word)| word).collect()
    }
}

/// A short passage of `text` around the first word that matched, for a result
/// row.
///
/// Lives here rather than at the surface because two surfaces showing the same
/// hit must show the same passage, and because "where does the excerpt start"
/// is a decision (rule 3 in `AGENTS.md`).
///
/// Returns the head of the text when nothing matched, which is what a hit
/// scored entirely on a title looks like.
pub fn excerpt(text: &str, matched: &[String], characters: usize) -> String {
    let plain = markdown::plain(text);
    let lowered = normalise(&plain);

    let wanted: BTreeSet<&str> = matched.iter().map(String::as_str).collect();

    // Word offsets into the plain text, so the window can be cut on a word.
    let words: Vec<&str> = plain.split_whitespace().collect();
    let lowered_words: Vec<&str> = lowered.split(' ').filter(|word| !word.is_empty()).collect();

    let hit = lowered_words.iter().position(|word| wanted.contains(word));

    // A couple of words of lead-in, so the match is not flush against the edge.
    let start = hit.map_or(0, |at| at.saturating_sub(3));
    let mut out = String::new();
    for word in words.iter().skip(start) {
        if out.chars().count() + word.chars().count() + 1 > characters {
            break;
        }
        if !out.is_empty() {
            out.push(' ');
        }
        out.push_str(word);
    }

    if start > 0 {
        out.insert(0, '…');
    }
    if out.split_whitespace().count() + start < words.len() {
        out.push('…');
    }

    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{CaptureKind, HighlightColour, PendingOp, TextAnchor};
    use crate::time::Timestamp;

    struct Builder {
        ops: Vec<Op>,
        next: u64,
    }

    impl Builder {
        fn new() -> Self {
            Self { ops: Vec::new(), next: 0 }
        }

        fn push(mut self, kind: OpKind) -> Self {
            self.next += 1;
            self.ops.push(
                PendingOp::new(
                    OpId::new(format!("op-{}", self.next)),
                    Timestamp::from_millis(0),
                    kind,
                )
                .commit(Seq::new(self.next)),
            );
            self
        }

        fn capture(self, id: &str, title: &str) -> Self {
            self.push(OpKind::CaptureSaved {
                capture: CaptureId::new(id),
                url: format!("https://example.test/{id}"),
                title: title.into(),
                kind: CaptureKind::Article,
                content_hash: id.into(),
                words: 500,
                seconds: None,
            })
        }

        fn note(self, id: &str, title: &str) -> Self {
            self.push(OpKind::NoteTitled { note: NoteId::new(id), title: title.into() })
        }

        fn block(self, note: &str, id: &str, text: &str) -> Self {
            self.push(OpKind::BlockUpserted {
                note: NoteId::new(note),
                block: BlockId::new(id),
                parent: None,
                order: 0,
                text: text.into(),
            })
        }

        fn highlight(self, id: &str, capture: &str, exact: &str) -> Self {
            self.push(OpKind::HighlightAdded {
                highlight: HighlightId::new(id),
                capture: CaptureId::new(capture),
                anchor: TextAnchor {
                    exact: exact.into(),
                    prefix: "the sentence before".into(),
                    suffix: "the sentence after".into(),
                    start_hint: 0,
                },
                colour: HighlightColour::Important,
                note: None,
            })
        }

        fn build(&self) -> Index {
            Index::rebuild(self.ops.iter())
        }
    }

    fn corpus() -> Builder {
        Builder::new()
            .capture("c1", "A guide to ratio and proportion")
            .capture("c2", "Standard deviation explained")
            .note("n1", "Ratios")
            .block("n1", "b1", "A **ratio** compares two quantities directly.")
            .block("n1", "b2", "Proportion is an equality between two ratios.")
            .note("n2", "Probability")
            .block("n2", "c1b", "Conditional probability underlies Bayes.")
            .highlight("h1", "c2", "the standard deviation is the square root of the variance")
    }

    fn found(index: &Index, query: &str) -> Vec<Where> {
        index.look(query, Scope::everything(), 10).into_iter().map(|hit| hit.at).collect()
    }

    #[test]
    fn a_word_finds_the_things_that_hold_it() {
        let hits = found(&corpus().build(), "proportion");

        assert!(hits.contains(&Where::Capture(CaptureId::new("c1"))));
        assert!(hits.contains(&Where::Block(NoteId::new("n1"), BlockId::new("b2"))));
        assert!(!hits.contains(&Where::Note(NoteId::new("n2"))));
    }

    #[test]
    fn a_title_outranks_a_mention() {
        // A note *called* "Ratios" is about ratios in a way a paragraph that
        // uses the word is not.
        let hits = corpus().build().look("ratios", Scope::everything(), 10);
        assert_eq!(hits[0].at, Where::Note(NoteId::new("n1")));
    }

    #[test]
    fn a_plural_finds_the_singular_and_the_other_way_round() {
        let index = corpus().build();

        // "ratio" is in b1; "ratios" is the note title and in b2.
        assert!(found(&index, "ratio")
            .contains(&Where::Block(NoteId::new("n1"), BlockId::new("b2"))));
        assert!(found(&index, "quantity")
            .contains(&Where::Block(NoteId::new("n1"), BlockId::new("b1"))));
    }

    #[test]
    fn a_typo_still_finds_the_word() {
        let index = corpus().build();
        let hits = index.look("deviaton", Scope::everything(), 10);

        assert!(!hits.is_empty(), "one transposed letter should not lose the document");
        assert_eq!(hits[0].how, Match::Near, "and the caller is told it was a guess");
        assert_eq!(hits[0].matched, vec!["deviation".to_owned()]);
    }

    #[test]
    fn an_exact_match_is_never_diluted_by_a_guessed_one() {
        // The reason widening is tried in order and stops at the first hit.
        let index = corpus().build();
        let hits = index.look("probability", Scope::everything(), 10);

        assert_eq!(hits[0].how, Match::Exact);
        assert_eq!(hits[0].matched, vec!["probability".to_owned()]);
    }

    #[test]
    fn only_the_last_word_is_treated_as_half_typed() {
        let index = corpus().build();

        // "prop" as the only word is somebody still typing.
        assert!(!index.look("prop", Scope::everything(), 10).is_empty());
        // "prop" followed by another word is a word they finished.
        let hits = index.look("prop bayes", Scope::everything(), 10);
        assert!(hits.iter().all(|hit| !hit.matched.contains(&"proportion".to_owned())));
    }

    #[test]
    fn a_scope_keeps_out_what_it_excludes() {
        let index = corpus().build();
        let only_notes = index.look("ratio", Scope::only(Sort::Note), 10);

        assert!(!only_notes.is_empty());
        assert!(only_notes.iter().all(|hit| hit.at.sort() == Sort::Note));
    }

    #[test]
    fn a_rewritten_block_stops_matching_what_it_used_to_say() {
        // The upsert trap: without erasing first, a search finds a paragraph by
        // a word somebody deleted an hour ago.
        let index = corpus().block("n1", "b1", "Nothing about that subject at all.").build();

        assert!(!found(&index, "compares")
            .contains(&Where::Block(NoteId::new("n1"), BlockId::new("b1"))));
        assert!(found(&index, "subject")
            .contains(&Where::Block(NoteId::new("n1"), BlockId::new("b1"))));
    }

    #[test]
    fn a_removed_block_leaves_the_index() {
        let index = corpus().push(OpKind::BlockRemoved { block: BlockId::new("b2") }).build();

        assert!(!found(&index, "equality")
            .contains(&Where::Block(NoteId::new("n1"), BlockId::new("b2"))));
    }

    #[test]
    fn a_removed_highlight_leaves_the_index() {
        let index = corpus()
            .push(OpKind::HighlightRemoved { highlight: HighlightId::new("h1") })
            .build();

        assert!(found(&index, "variance").is_empty());
    }

    #[test]
    fn the_context_around_a_highlight_is_not_its_content() {
        // Indexing the prefix and suffix would make a highlight match on the
        // sentence next to the one somebody marked.
        let index = corpus().build();
        assert!(found(&index, "sentence").is_empty());
    }

    #[test]
    fn a_url_is_not_searchable_text() {
        // Otherwise every document on one host matches that host's name.
        assert!(found(&corpus().build(), "example").is_empty());
    }

    #[test]
    fn nothing_matches_nothing() {
        let index = corpus().build();
        assert!(index.look("", Scope::everything(), 10).is_empty());
        assert!(index.look("zzzzqqqq", Scope::everything(), 10).is_empty());
        assert!(index.look("ratio", Scope::everything(), 0).is_empty());
        assert!(Index::default().look("ratio", Scope::everything(), 10).is_empty());
    }

    #[test]
    fn a_block_written_again_after_being_removed_is_findable() {
        // The index now remembers which note owns a block, and a removal takes
        // that memory out. Writing the block again has to put it back, or the
        // block is indexed once and then never removable again - a search that
        // returns a block the reader deleted, with no way to fix it but a
        // rebuild.
        let index = Builder::new()
            .block("n1", "b1", "ratio and proportion")
            .push(OpKind::BlockRemoved { block: BlockId::new("b1") })
            .block("n1", "b1", "standard deviation")
            .push(OpKind::BlockRemoved { block: BlockId::new("b1") })
            .build();

        assert!(found(&index, "deviation").is_empty(), "the second write is gone too");
        assert!(found(&index, "ratio").is_empty(), "and so is the first");
    }

    #[test]
    fn rewriting_a_document_takes_its_old_words_out_of_the_index() {
        // **What the forward index has to get exactly right.** `write` erases
        // before it writes, and erase used to find the document by walking the
        // whole vocabulary - correct, and quadratic. It now walks only the words
        // the document itself contributed, which is only equivalent if that list
        // is complete. A word left behind is a search that returns a document
        // not containing it, and nothing else in the suite would notice.
        let index = Builder::new()
            .block("n1", "b1", "quantities compared directly")
            .block("n1", "b1", "proportion between two ratios")
            .build();

        assert!(
            found(&index, "quantities").is_empty(),
            "the replaced text must leave no posting behind"
        );
        assert!(found(&index, "directly").is_empty(), "nor any of its other words");
        // And the vocabulary is exactly the one a fresh index of the final text
        // has - a stale word left behind would show up here as a larger one.
        let fresh = Builder::new().block("n1", "b1", "proportion between two ratios").build();
        assert_eq!(index.vocabulary(), fresh.vocabulary());

        // The new text is findable, so the erase did not take too much either.
        assert!(!found(&index, "proportion").is_empty());
    }

    #[test]
    fn erasing_one_document_leaves_a_word_another_still_holds() {
        // The other direction: a shared word must survive one of its holders
        // being rewritten. Removing the posting list wholesale would pass the
        // test above and break every search in the product.
        let index = Builder::new()
            .block("n1", "b1", "ratio and proportion")
            .block("n2", "b2", "ratio and rates")
            .block("n1", "b1", "something else entirely")
            .build();

        let hits = found(&index, "ratio");
        assert_eq!(hits.len(), 1, "n2 still holds it: {hits:?}");
    }

    #[test]
    fn a_rebuild_is_identical() {
        // I-2.
        let builder = corpus();
        let once = builder.build();
        let twice = builder.build();

        assert_eq!(once.len(), twice.len());
        assert_eq!(once.vocabulary(), twice.vocabulary());
        assert_eq!(
            once.look("ratio proportion", Scope::everything(), 10),
            twice.look("ratio proportion", Scope::everything(), 10)
        );
    }

    #[test]
    fn two_documents_that_score_the_same_come_out_in_the_same_order_twice() {
        // Constant in a small corpus, and the reason the tie-break is a total
        // order on `Where` rather than whatever the map yielded.
        let index = corpus().build();
        let first = index.look("two", Scope::everything(), 10);
        let again = index.look("two", Scope::everything(), 10);
        assert_eq!(first, again);
    }

    #[test]
    fn transposing_two_letters_costs_one_edit_and_not_two() {
        assert_eq!(edits("teh", "the", 2), 1);
        assert_eq!(edits("taht", "that", 2), 1);
        assert_eq!(edits("ratio", "ratio", 2), 0);
        assert_eq!(edits("ratio", "rational", 2), 3, "gives up past the cap");
    }

    #[test]
    fn the_number_fold_leaves_alone_what_it_is_unsure_of() {
        assert_eq!(number("ratios"), vec!["ratio".to_owned()]);
        assert_eq!(
            number("quantities"),
            vec!["quantity".to_owned(), "quantiti".to_owned(), "quantitie".to_owned()],
            "offers all three and lets the index decide which exists"
        );
        // Not a plural.
        assert!(!number("class").contains(&"clas".to_owned()));
        // Too short to fold either way.
        assert!(number("is").is_empty());
    }

    #[test]
    fn an_excerpt_is_cut_around_the_word_that_matched() {
        let text =
            "The first part is filler. The standard deviation measures spread. More filler.";
        let cut = excerpt(text, &["deviation".to_owned()], 48);

        assert!(cut.contains("deviation"), "got {cut}");
        assert!(cut.starts_with('…'), "the lead-in is marked as cut: {cut}");
    }

    #[test]
    fn an_excerpt_with_nothing_to_centre_on_takes_the_head() {
        let cut = excerpt("A short piece of text.", &["absent".to_owned()], 40);
        assert_eq!(cut, "A short piece of text.");
    }
}
