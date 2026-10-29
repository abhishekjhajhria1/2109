//! What a concept is called, and finding one in a sentence.
//!
//! Three things arrive as prose and have to become knowledge: a page the
//! extension captured, a photograph of a page, and a sentence somebody said
//! out loud. They are the same problem after the first step, and this module is
//! that step - **turning free text into the concepts it names.**
//!
//! # Why this is not in `graph`
//!
//! [`crate::graph::ConceptGraph`] answers *what requires what*. It is about
//! structure and it must stay about structure. What something is called is a
//! different fact with different sources: the syllabus supplies a title, a
//! content author may supply aliases, and the id itself supplies a fallback.
//! Folding names into the graph would give one type two jobs and make a rename
//! look like a topology change.
//!
//! # Why this is in the core at all
//!
//! Because otherwise it happens three times. Today the Flutter app parses the
//! content bundle itself to get a title, and the extension derives one by
//! splitting the id on `/` - two surfaces, two answers, and the beginning of
//! exactly the drift invariant I-9 exists to stop. A concept is called one
//! thing, so one place decides what.
//!
//! And matching is worse than naming: a matcher on a phone and a matcher in a
//! browser that disagree would light different stars for the same sentence.
//!
//! # What this deliberately is not
//!
//! Not a stemmer, not a fuzzy matcher, not an embedding. Every rule here is a
//! fold you could do on paper, because **a user watching concepts light up
//! while they talk is being shown a claim about what they said**, and a claim
//! that cannot be explained is a claim that cannot be trusted. A miss is
//! recoverable - the text is still captured. A confident wrong match teaches
//! somebody that the map guesses.
//!
//! When a real phrase does not match, the fix is an alias in the content
//! bundle, not a cleverer algorithm here.
//!
//! # And the one thing that changed, which is not a relaxation of the above
//!
//! Nothing above stops a miss being *silent*, and until [`Lexicon::near_misses`]
//! every one of them was: a star that does not light has no pixels, so a
//! missing alias was found only when somebody happened to notice an absence.
//! That is the worst possible discovery mechanism for the fix this module says
//! is the right one.
//!
//! So near misses are reported - **as a suggestion for the bundle, never as a
//! match.** They produce no [`Mention`], light nothing, and write no op. The
//! rule that matching stays explainable is untouched; what changed is that the
//! escape hatch now has something pointing at it. See ADR-0031.

use crate::ids::ConceptId;
use std::collections::{BTreeMap, BTreeSet};

/// One word of input, and where it sat in the original text.
///
/// The span is what lets a caller rewrite the source - replacing what somebody
/// said with the syllabus's spelling of it - without re-tokenising.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Token {
    /// The word, normalised.
    pub word: String,
    /// Byte offset of the first character in the source.
    pub start: usize,
    /// Byte offset one past the last character in the source.
    pub end: usize,
}

/// A concept found in a stretch of text.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Mention {
    /// Which concept was named.
    pub concept: ConceptId,
    /// Byte offset of the first character of the phrase in the source.
    pub start: usize,
    /// Byte offset one past the last character of the phrase.
    pub end: usize,
    /// How many words the matched phrase had. A three-word match is stronger
    /// evidence than a one-word match, and a caller ranking hits wants to know.
    pub words: usize,
}

/// Reduces a word to the form the index is keyed on.
///
/// Lowercases, drops apostrophes entirely so `Bayes'` and `Bayes` are one word,
/// and turns everything that is not a letter or a digit into a separator.
/// Nothing else. In particular there is **no stemming**: `factorisation` and
/// `factorise` stay different words, because a stemmer that collapses them also
/// collapses pairs that mean different things, and the failure is silent.
///
/// Digits survive, because `n-1` and `2x2` are real names for real things.
pub fn normalise(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    let mut wants_space = false;

    for ch in text.chars() {
        if ch == '\'' || ch == '\u{2019}' {
            // Not a separator. `Bayes' theorem` is two words, not three.
            continue;
        }
        if ch.is_alphanumeric() {
            if wants_space && !out.is_empty() {
                out.push(' ');
            }
            wants_space = false;
            for lower in ch.to_lowercase() {
                out.push(lower);
            }
        } else {
            wants_space = true;
        }
    }

    out
}

/// Splits text into normalised words, each carrying its span in the source.
pub fn tokens(text: &str) -> Vec<Token> {
    let mut out = Vec::new();
    let mut word = String::new();
    let mut start = 0usize;
    // One past the last character actually kept, which is not the same as one
    // past the last character consumed. `Bayes'` swallows the apostrophe, and a
    // span reaching over it would hand a caller back a word it did not match.
    let mut end = 0usize;

    for (offset, ch) in text.char_indices() {
        if ch.is_alphanumeric() {
            if word.is_empty() {
                start = offset;
            }
            for lower in ch.to_lowercase() {
                word.push(lower);
            }
            end = offset + ch.len_utf8();
        } else if ch == '\'' || ch == '\u{2019}' {
            // Swallowed, and it does not end the word.
            continue;
        } else if !word.is_empty() {
            out.push(Token { word: std::mem::take(&mut word), start, end });
        }
    }

    if !word.is_empty() {
        out.push(Token { word, start, end });
    }

    out
}

/// Every name every concept goes by, and the index that finds them.
///
/// Built once from the content bundle and held on the session beside the graph
/// and the deck. Immutable: rebuild it when content changes.
#[derive(Clone, Default, Debug)]
pub struct Lexicon {
    titles: BTreeMap<ConceptId, String>,
    /// Normalised phrase -> everything it could mean. More than one entry is a
    /// content defect, and [`Lexicon::ambiguous`] reports it rather than
    /// hiding it.
    phrases: BTreeMap<String, BTreeSet<ConceptId>>,
    /// Words in the longest indexed phrase, so [`Lexicon::scan`] knows how wide
    /// a window to try before giving up.
    longest: usize,
}

impl Lexicon {
    /// An empty lexicon. Matches nothing and titles everything by its id.
    pub fn new() -> Self {
        Self::default()
    }

    /// Registers a concept under a display title.
    ///
    /// The title is also indexed as a name, which is the common case: nobody
    /// authors an alias for *Prime numbers* saying `prime numbers`.
    /// An empty title registers the concept without one, so [`Lexicon::title`]
    /// falls back to the readable id rather than returning nothing. Content
    /// bundles written before titles reached the core have no title on any
    /// concept, and a screen full of blank headings is a worse failure than a
    /// screen full of `Gcd lcm`.
    pub fn insert(&mut self, concept: ConceptId, title: impl Into<String>) -> &mut Self {
        let title = title.into();
        // The id's last segment, so a concept with no title is still findable:
        // `quant/arithmetic/gcd-lcm` answers to "gcd lcm".
        if let Some(leaf) = concept.as_str().rsplit('/').next() {
            self.index(leaf, &concept);
        }
        if !title.trim().is_empty() {
            self.index(&title, &concept);
            self.titles.insert(concept, title);
        }
        self
    }

    /// Registers another name for a concept already inserted.
    ///
    /// This is the escape hatch for everything the folds below cannot reach -
    /// `bayes rule` for *Bayes' theorem*, `hcf` for *Greatest common divisor*.
    /// Aliasing is cheap and explicit; guessing is neither.
    pub fn alias(&mut self, concept: &ConceptId, name: &str) -> &mut Self {
        self.index(name, concept);
        self
    }

    /// Adds one phrase and its two number-folds to the index.
    ///
    /// Only the last word is folded, and only by adding or removing a trailing
    /// `s`. That reaches *integer/integers* and *prime/primes* and does not
    /// reach *matrix/matrices*, which is what aliases are for. Folding is done
    /// at index time rather than at lookup time on purpose: what the index
    /// holds is inspectable, and a rule applied to user input is a rule that
    /// has to be right about words nobody authored.
    fn index(&mut self, phrase: &str, concept: &ConceptId) {
        let key = normalise(phrase);
        if key.is_empty() {
            return;
        }

        let words: Vec<&str> = key.split(' ').collect();
        self.longest = self.longest.max(words.len());

        let (head, last) = key.rsplit_once(' ').unwrap_or(("", key.as_str()));
        let mut folds = vec![key.clone()];

        // Only fold words long enough that a trailing `s` is plausibly plural.
        // `is`, `as` and `gas` are not.
        if last.len() > 3 {
            let folded = match last.strip_suffix('s') {
                Some(singular) => singular.to_owned(),
                None => format!("{last}s"),
            };
            folds.push(if head.is_empty() { folded } else { format!("{head} {folded}") });
        }

        for fold in folds {
            self.phrases.entry(fold).or_default().insert(concept.clone());
        }
    }

    /// What to call a concept on a screen.
    ///
    /// Falls back to making the id readable rather than showing a path, because
    /// a concept can legitimately arrive from outside the syllabus - an edge
    /// asserted by the user, a page about something the exam never mentions -
    /// and those still need a heading. `quant/arithmetic/gcd-lcm` becomes
    /// `Gcd lcm`, which is worse than a real title and much better than a path.
    pub fn title(&self, concept: &ConceptId) -> String {
        if let Some(known) = self.titles.get(concept) {
            return known.clone();
        }

        let leaf = concept.as_str().rsplit('/').next().unwrap_or("");
        let words = leaf.replace(['-', '_'], " ");
        let trimmed = words.trim();
        if trimmed.is_empty() {
            return "Untitled".to_owned();
        }

        let mut chars = trimmed.chars();
        match chars.next() {
            Some(first) => first.to_uppercase().collect::<String>() + chars.as_str(),
            None => "Untitled".to_owned(),
        }
    }

    /// How many concepts have a registered title.
    pub fn len(&self) -> usize {
        self.titles.len()
    }

    /// Whether anything has been registered.
    pub fn is_empty(&self) -> bool {
        self.titles.is_empty()
    }

    /// Phrases that name more than one concept, with what they name.
    ///
    /// Every entry is a content defect: it means somebody saying that phrase
    /// gets nothing, because [`Lexicon::scan`] refuses to guess between them.
    /// Exposed so a content check can fail on it rather than a user discovering
    /// it as silence.
    pub fn ambiguous(&self) -> Vec<(&str, Vec<&ConceptId>)> {
        self.phrases
            .iter()
            .filter(|(_, concepts)| concepts.len() > 1)
            .map(|(phrase, concepts)| (phrase.as_str(), concepts.iter().collect()))
            .collect()
    }

    /// Every concept named in a stretch of text, in the order they appear.
    ///
    /// **Longest phrase wins, and matches never overlap.** Scanning left to
    /// right, the widest phrase starting at each word is taken and the scan
    /// resumes after it, so `prime factorisation` matches *Prime factorisation*
    /// and does not also match *Prime numbers* on its first word. That single
    /// rule is most of what makes the result explainable.
    ///
    /// A phrase that names more than one concept matches **nothing**. Lighting
    /// up two stars from one word does not teach somebody that a word was
    /// ambiguous; it teaches them the map is guessing.
    pub fn scan(&self, text: &str) -> Vec<Mention> {
        let tokens = tokens(text);
        let mut found = Vec::new();
        let mut at = 0usize;

        while at < tokens.len() {
            let mut taken = None;
            let widest = self.longest.min(tokens.len() - at);

            for width in (1..=widest).rev() {
                let phrase = tokens[at..at + width]
                    .iter()
                    .map(|token| token.word.as_str())
                    .collect::<Vec<_>>()
                    .join(" ");

                let Some(concepts) = self.phrases.get(&phrase) else {
                    continue;
                };
                // Ambiguous: consume the phrase so a narrower reading of the
                // same words cannot sneak in behind it, but name nothing.
                let Some(concept) = concepts.iter().next().filter(|_| concepts.len() == 1)
                else {
                    taken = Some((width, None));
                    break;
                };

                taken = Some((width, Some(concept.clone())));
                break;
            }

            match taken {
                Some((width, concept)) => {
                    if let Some(concept) = concept {
                        found.push(Mention {
                            concept,
                            start: tokens[at].start,
                            end: tokens[at + width - 1].end,
                            words: width,
                        });
                    }
                    at += width;
                }
                None => at += 1,
            }
        }

        found
    }

    /// Concepts whose name or alias a reader is typing (ADR-0140): every word
    /// of `query` must begin a word of the name, so `cond prob` finds
    /// *Conditional probability*. Best first - a name that begins with the
    /// whole query, then shorter names, then by title - and at most `limit`.
    ///
    /// Not [`Lexicon::scan`], which finds whole names inside prose: this is a
    /// search box, and a search box is asked half a word at a time.
    pub fn find(&self, query: &str, limit: usize) -> Vec<&ConceptId> {
        let query = normalise(query);
        let words: Vec<&str> = query.split(' ').filter(|w| !w.is_empty()).collect();
        if words.is_empty() || limit == 0 {
            return Vec::new();
        }
        let mut best: BTreeMap<&ConceptId, (u8, usize)> = BTreeMap::new();
        for (phrase, concepts) in &self.phrases {
            let names: Vec<&str> = phrase.split(' ').collect();
            if !words.iter().all(|w| names.iter().any(|n| n.starts_with(w))) {
                continue;
            }
            let rank = (u8::from(!phrase.starts_with(query.as_str())), phrase.len());
            for concept in concepts {
                best.entry(concept)
                    .and_modify(|held| *held = (*held).min(rank))
                    .or_insert(rank);
            }
        }
        let mut found: Vec<(&ConceptId, (u8, usize))> = best.into_iter().collect();
        found.sort_by(|a, b| {
            a.1.cmp(&b.1)
                .then_with(|| self.title(a.0).cmp(&self.title(b.0)))
                .then_with(|| a.0.cmp(b.0))
        });
        found.into_iter().take(limit).map(|(concept, _)| concept).collect()
    }

    /// The distinct concepts named in a stretch of text, in first-mention
    /// order.
    pub fn concepts_in(&self, text: &str) -> Vec<ConceptId> {
        let mut seen = BTreeSet::new();
        let mut out = Vec::new();
        for mention in self.scan(text) {
            if seen.insert(mention.concept.clone()) {
                out.push(mention.concept);
            }
        }
        out
    }

    /// Phrases in `text` that **nearly** named a concept and did not.
    ///
    /// # Why this exists, and why it is not matching
    ///
    /// The module doc above rules out fuzzy matching, and it is right to: a
    /// star lighting up because two strings were *close* is the map guessing,
    /// and a person watching it cannot tell a good guess from a bad one. That
    /// rule is not relaxed here. **A near miss never becomes a [`Mention`],
    /// never lights anything, and never writes an op.**
    ///
    /// What it does is close the loop the module doc already names:
    ///
    /// > When a real phrase does not match, the fix is an alias in the content
    /// > bundle, not a cleverer algorithm here.
    ///
    /// True, and until now nothing in the system *found* the missing aliases.
    /// They were discovered by a person noticing that a star had not lit -
    /// which is exactly the thing nobody notices, because an absence has no
    /// pixels. This turns a silent miss into a reviewable suggestion: somebody
    /// said *bayes rule* nine times this month and the bundle only knows
    /// *bayes theorem*, so an author should probably add it.
    ///
    /// # The three rules, and each is one a person could apply by hand
    ///
    /// 1. **One word out of a multi-word name.** *greatest common factor*
    ///    against *greatest common divisor*. The commonest real miss, because
    ///    textbooks disagree about the last noun.
    /// 2. **One letter out of a long single word.** *factorization* against
    ///    *factorisation*. Both spellings turn up constantly in material
    ///    written for this audience, and an edit distance of one on a word this
    ///    long is not a coincidence.
    /// 3. **Nothing else.** No stems, no vectors, no thresholds anybody has to
    ///    take on trust. Every suggestion can be read next to the phrase it
    ///    came from and be obviously right or obviously wrong, which is the
    ///    property that makes it safe to show somebody.
    ///
    /// Returns at most one suggestion per distinct phrase, in first-mention
    /// order, and never one for a phrase that actually matched.
    pub fn near_misses(&self, text: &str) -> Vec<NearMiss> {
        let tokens = tokens(text);
        // Anything the exact scanner claimed is out of bounds. A phrase that
        // matched is not a near miss, and a *word inside* a phrase that matched
        // is part of a match rather than a candidate of its own.
        let claimed: Vec<(usize, usize)> =
            self.scan(text).into_iter().map(|found| (found.start, found.end)).collect();

        let mut out: Vec<NearMiss> = Vec::new();
        let mut seen: BTreeSet<String> = BTreeSet::new();

        for width in 1..=self.longest.max(1) {
            if width > tokens.len() {
                break;
            }
            for at in 0..=(tokens.len() - width) {
                let window = &tokens[at..at + width];
                let (start, end) = (window[0].start, window[width - 1].end);
                if claimed.iter().any(|(from, to)| start < *to && *from < end) {
                    continue;
                }

                let said: String = window
                    .iter()
                    .map(|token| token.word.as_str())
                    .collect::<Vec<_>>()
                    .join(" ");
                if self.phrases.contains_key(&said) || !seen.insert(said.clone()) {
                    continue;
                }

                if let Some(miss) = self.nearest(&said, start, end) {
                    out.push(miss);
                }
            }
        }

        out.sort_by(|a, b| a.start.cmp(&b.start).then_with(|| a.said.cmp(&b.said)));
        out
    }

    /// The one concept `said` nearly names, if exactly one qualifies.
    ///
    /// *Exactly* one **concept**, and the distinction is load-bearing rather
    /// than pedantic. The index holds several phrases per concept - a title, an
    /// id leaf, every alias, and a number fold of each - so *greatest common
    /// factor* comes within one word of both `greatest common divisor` and
    /// `greatest common divisors`. Counting phrases makes that look like an
    /// ambiguity and silently reports nothing; counting concepts sees one
    /// answer twice, which is what it is.
    ///
    /// A phrase genuinely a word away from two *different* concepts is not a
    /// missing alias. It is a phrase too generic to be one, and suggesting both
    /// would be worse than suggesting neither.
    fn nearest(&self, said: &str, start: usize, end: usize) -> Option<NearMiss> {
        let words: Vec<&str> = said.split(' ').collect();
        let mut hits: BTreeMap<ConceptId, Why> = BTreeMap::new();

        for (phrase, concepts) in &self.phrases {
            // Ambiguous phrases are a content defect that `ambiguous` already
            // reports. Proposing an alias onto one would deepen it.
            let Some(concept) = concepts.iter().next().filter(|_| concepts.len() == 1) else {
                continue;
            };

            let theirs: Vec<&str> = phrase.split(' ').collect();
            let why = if words.len() > 1 && words.len() == theirs.len() {
                let differing =
                    words.iter().zip(&theirs).filter(|(ours, theirs)| ours != theirs).count();
                (differing == 1).then_some(Why::OneWordOut)
            } else if words.len() == 1
                && theirs.len() == 1
                && said.chars().count() >= SPELLING_MIN
            {
                edits_within_one(said, phrase).then_some(Why::OneLetterOut)
            } else {
                None
            };

            let Some(why) = why else { continue };
            if hits.len() > 1 {
                return None;
            }
            // A concept reached by two of its own phrases keeps the stronger
            // reason: a whole word out says more than a letter out.
            hits.entry(concept.clone())
                .and_modify(|held| {
                    if why == Why::OneWordOut {
                        *held = why;
                    }
                })
                .or_insert(why);
        }

        let mut found = hits.into_iter();
        let (concept, why) = found.next()?;
        if found.next().is_some() {
            return None;
        }
        Some(NearMiss { said: said.to_string(), concept, why, start, end })
    }
}

/// How long a word must be before a one-letter difference is worth reporting.
///
/// Eight. Below it, one letter is most of the word: *ratio* and *ratios* are a
/// number fold the index already does, and *sum* against *sun* is a coincidence
/// rather than a spelling. Above it, an edit of one in a word this long is
/// almost always the same word - *factorisation*, *parallelogram*,
/// *denominator* - written by somebody who learned it in another country.
const SPELLING_MIN: usize = 8;

/// Why a phrase nearly matched.
///
/// Carried so a surface can *show* the rule rather than assert a similarity.
/// "You said *greatest common factor*; the syllabus calls it *greatest common
/// divisor*" is a sentence somebody can agree or disagree with. A score is not.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Why {
    /// Same number of words, exactly one of them different.
    OneWordOut,
    /// One long word, one letter different.
    OneLetterOut,
}

impl Why {
    /// The rule, as a word.
    pub const fn word(self) -> &'static str {
        match self {
            Why::OneWordOut => "one_word_out",
            Why::OneLetterOut => "one_letter_out",
        }
    }
}

/// A phrase somebody used that nearly named a concept.
///
/// **A suggestion for the content bundle, never a match.** It exists to be
/// shown to a person - an author, or the reader themselves - who then decides
/// whether it is an alias. Nothing in the core acts on one.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct NearMiss {
    /// What was actually said or written, normalised.
    pub said: String,
    /// The concept it nearly named.
    pub concept: ConceptId,
    /// Which rule nearly fired.
    pub why: Why,
    /// Byte offset of the first character in the source.
    pub start: usize,
    /// Byte offset one past the last character in the source.
    pub end: usize,
}

/// Whether two words are within one insertion, deletion or substitution.
///
/// A bounded Levenshtein - it gives up as soon as two edits are needed rather
/// than computing a full matrix, so it is linear and allocates nothing. That is
/// not an optimisation for its own sake: this runs over every unmatched word in
/// a captured page against every phrase in the syllabus, and the honest version
/// of "fast enough" is a function that cannot be slow.
fn edits_within_one(one: &str, two: &str) -> bool {
    let (a, b): (Vec<char>, Vec<char>) = (one.chars().collect(), two.chars().collect());
    if a == b {
        return false;
    }
    let (long, short) = if a.len() >= b.len() { (&a, &b) } else { (&b, &a) };
    if long.len() - short.len() > 1 {
        return false;
    }

    let mut at_long = 0;
    let mut at_short = 0;
    let mut spent = false;
    while at_long < long.len() && at_short < short.len() {
        if long[at_long] == short[at_short] {
            at_long += 1;
            at_short += 1;
            continue;
        }
        if spent {
            return false;
        }
        spent = true;
        // A substitution when the lengths match, an insertion when they do not.
        if long.len() == short.len() {
            at_short += 1;
        }
        at_long += 1;
    }
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    fn c(id: &str) -> ConceptId {
        ConceptId::new(id)
    }

    fn quant() -> Lexicon {
        let mut lex = Lexicon::new();
        lex.insert(c("quant/arithmetic/integers"), "Integers");
        lex.insert(c("quant/arithmetic/primes"), "Prime numbers");
        lex.insert(c("quant/arithmetic/prime-factorisation"), "Prime factorisation");
        lex.insert(c("quant/probability/bayes"), "Bayes' theorem");
        lex.alias(&c("quant/probability/bayes"), "bayes rule");
        lex.insert(c("quant/probability/base-rates"), "Base rates");
        lex
    }

    fn gcd() -> Lexicon {
        let mut lex = Lexicon::new();
        lex.insert(c("quant/arithmetic/gcd"), "Greatest common divisor");
        // A single-word name, because the spelling rule only ever applies to
        // one word against one word - `prime factorisation` is two, and a
        // reader who writes `factorization` on its own would otherwise be
        // compared against nothing.
        lex.insert(c("quant/arithmetic/factorisation"), "Factorisation");
        lex
    }

    #[test]
    fn a_phrase_that_matched_is_never_also_a_near_miss() {
        // The rule the whole feature depends on. A near miss is what to do
        // about an *absence*, and reporting one over a phrase that lit a star
        // would ask somebody to fix something that already works.
        let lex = quant();
        assert!(lex.near_misses("bayes theorem").is_empty());
        assert!(lex.near_misses("prime numbers").is_empty());
    }

    #[test]
    fn one_word_out_of_a_multi_word_name_is_reported() {
        // The commonest real miss: textbooks disagree about the last noun, so
        // a reader says *factor* where the syllabus says *divisor* and nothing
        // lights up, for ever, silently.
        let found = gcd().near_misses("we used the greatest common factor here");

        assert_eq!(found.len(), 1, "{found:?}");
        assert_eq!(found[0].said, "greatest common factor");
        assert_eq!(found[0].concept.as_str(), "quant/arithmetic/gcd");
        assert_eq!(found[0].why, Why::OneWordOut);
    }

    #[test]
    fn a_spelling_variant_of_a_long_word_is_reported() {
        // Material written for this audience carries both spellings constantly.
        let found = gcd().near_misses("the factorization of 84");

        assert_eq!(found.len(), 1, "{found:?}");
        assert_eq!(found[0].said, "factorization");
        assert_eq!(found[0].why, Why::OneLetterOut);
        assert_eq!(found[0].concept.as_str(), "quant/arithmetic/factorisation");
    }

    #[test]
    fn a_short_word_one_letter_out_is_not_a_spelling_variant() {
        // *sum* against *sun* is a coincidence, not a missing alias. Below the
        // length floor, one letter is most of the word and this would fire on
        // half the sentence.
        let mut lex = Lexicon::new();
        lex.insert(c("quant/arithmetic/sums"), "");

        assert!(lex.near_misses("the sun was out").is_empty());
    }

    #[test]
    fn a_phrase_a_word_away_from_two_concepts_suggests_neither() {
        // Too generic to be a missing alias. Proposing both would be worse than
        // proposing nothing, and picking one would be a guess wearing a rule.
        let mut lex = Lexicon::new();
        lex.insert(c("a/one"), "common ratio");
        lex.insert(c("a/two"), "common difference");

        assert!(lex.near_misses("the common factor").is_empty());
    }

    #[test]
    fn near_misses_never_produce_a_mention() {
        // Stated as a test rather than a comment because it is the guarantee
        // the module doc's objection to fuzzy matching depends on. Near misses
        // are a separate return type reached by a separate call; there is no
        // path by which one becomes a match.
        let lex = gcd();
        let text = "the greatest common factor";

        assert!(lex.scan(text).is_empty(), "nothing lit");
        assert!(lex.concepts_in(text).is_empty(), "nothing was named");
        assert_eq!(lex.near_misses(text).len(), 1, "and yet there is something to say");
    }

    #[test]
    fn finding_near_misses_is_deterministic() {
        // I-9. Two surfaces suggesting different aliases for the same sentence
        // would put two authors on two different content bundles.
        let lex = gcd();
        let text = "greatest common factor and prime factorization";
        assert_eq!(lex.near_misses(text), lex.near_misses(text));
    }

    #[test]
    fn an_edit_of_one_is_recognised_in_every_direction() {
        assert!(edits_within_one("factorisation", "factorization"), "substitution");
        assert!(edits_within_one("parallelogram", "parallelogramm"), "insertion");
        assert!(edits_within_one("denominators", "denominator"), "deletion");
        assert!(!edits_within_one("ratio", "ratio"), "identical is not an edit");
        assert!(!edits_within_one("integers", "integrals"), "two edits is too far");
    }

    #[test]
    fn an_apostrophe_does_not_split_a_word() {
        assert_eq!(normalise("Bayes' theorem"), "bayes theorem");
        assert_eq!(normalise("Bayes\u{2019} theorem"), "bayes theorem");
    }

    #[test]
    fn punctuation_separates_and_digits_survive() {
        assert_eq!(normalise("n-1, then 2x2!"), "n 1 then 2x2");
    }

    #[test]
    fn tokens_carry_spans_that_index_the_source() {
        let text = "About Bayes' theorem.";
        let found = tokens(text);
        assert_eq!(
            found.iter().map(|t| t.word.as_str()).collect::<Vec<_>>(),
            ["about", "bayes", "theorem"]
        );
        assert_eq!(&text[found[1].start..found[1].end], "Bayes");
        assert_eq!(&text[found[2].start..found[2].end], "theorem");
    }

    #[test]
    fn the_longest_phrase_wins_and_matches_never_overlap() {
        let lex = quant();
        let found = lex.scan("I keep messing up prime factorisation");

        assert_eq!(found.len(), 1, "one match, not also `prime`");
        assert_eq!(found[0].concept, c("quant/arithmetic/prime-factorisation"));
        assert_eq!(found[0].words, 2);
    }

    #[test]
    fn a_title_is_a_name_and_so_is_the_id_leaf() {
        let lex = quant();
        assert_eq!(lex.concepts_in("about integers"), [c("quant/arithmetic/integers")]);
        // "primes" is the id leaf; the title is "Prime numbers".
        assert_eq!(lex.concepts_in("primes are hard"), [c("quant/arithmetic/primes")]);
        assert_eq!(lex.concepts_in("prime numbers are hard"), [c("quant/arithmetic/primes")]);
    }

    #[test]
    fn a_trailing_s_is_folded_in_both_directions() {
        let lex = quant();
        // Indexed plural, said singular.
        assert_eq!(
            lex.concepts_in("the base rate matters"),
            [c("quant/probability/base-rates")]
        );
        // Indexed singular, said plural.
        assert_eq!(lex.concepts_in("two integer"), [c("quant/arithmetic/integers")]);
    }

    #[test]
    fn a_short_word_is_never_folded() {
        let mut lex = Lexicon::new();
        lex.insert(c("stats/gas"), "Gas");
        // Folding would index `ga`, which nothing should answer to.
        assert!(lex.concepts_in("ga").is_empty());
        assert_eq!(lex.concepts_in("gas laws"), [c("stats/gas")]);
    }

    #[test]
    fn an_alias_reaches_what_the_folds_cannot() {
        let lex = quant();
        assert_eq!(lex.concepts_in("bayes rule says"), [c("quant/probability/bayes")]);
        assert_eq!(lex.concepts_in("Bayes' theorem"), [c("quant/probability/bayes")]);
    }

    #[test]
    fn an_ambiguous_phrase_names_nothing_and_is_reported() {
        let mut lex = Lexicon::new();
        lex.insert(c("quant/mean"), "Average");
        lex.insert(c("stats/mean"), "Average");

        assert!(lex.scan("the average of these").is_empty(), "no guess between two");

        let reported = lex.ambiguous();
        let phrases: Vec<&str> = reported.iter().map(|(phrase, _)| *phrase).collect();
        assert!(phrases.contains(&"average"), "got {phrases:?}");
        // The number-fold and both id leaves collide too, and every one of them
        // is a real phrase somebody could say. All of them are reported.
        assert!(phrases.contains(&"mean"), "got {phrases:?}");
        for (_, concepts) in &reported {
            assert_eq!(concepts.len(), 2);
        }
    }

    #[test]
    fn an_ambiguous_phrase_does_not_fall_back_to_a_narrower_reading() {
        let mut lex = Lexicon::new();
        lex.insert(c("a/one"), "Sample space");
        lex.insert(c("b/two"), "Sample space");
        lex.insert(c("c/three"), "Sample");

        // `sample space` is ambiguous. It must consume both words rather than
        // letting `sample` match behind it, or ambiguity would silently
        // resolve to whichever concept happened to own the shorter name.
        assert!(lex.scan("the sample space here").is_empty());
    }

    #[test]
    fn mentions_come_back_in_reading_order_with_usable_spans() {
        let lex = quant();
        let text = "Start from base rates, not integers.";
        let found = lex.scan(text);

        assert_eq!(found.len(), 2);
        assert_eq!(&text[found[0].start..found[0].end], "base rates");
        assert_eq!(&text[found[1].start..found[1].end], "integers");
        assert!(found[0].start < found[1].start);
    }

    #[test]
    fn a_concept_is_named_once_however_often_it_is_said() {
        let lex = quant();
        let said = "integers, more integers, and integers again";
        assert_eq!(lex.scan(said).len(), 3, "every mention is a mention");
        assert_eq!(lex.concepts_in(said).len(), 1, "one concept");
    }

    #[test]
    fn an_unknown_id_still_gets_a_readable_heading() {
        let lex = quant();
        assert_eq!(lex.title(&c("quant/arithmetic/gcd-lcm")), "Gcd lcm");
        assert_eq!(lex.title(&c("")), "Untitled");
        assert_eq!(lex.title(&c("quant/arithmetic/integers")), "Integers");
    }

    #[test]
    fn scanning_is_deterministic_and_free_of_the_clock() {
        let lex = quant();
        let text = "prime factorisation, integers, and Bayes' theorem";
        assert_eq!(lex.scan(text), lex.scan(text));
    }
    #[test]
    fn a_search_box_finds_a_name_half_a_word_at_a_time() {
        let mut lexicon = Lexicon::new();
        lexicon.insert(ConceptId::new("q/prob/conditional"), "Conditional probability");
        lexicon.insert(ConceptId::new("q/prob/basic"), "Probability");
        lexicon.insert(ConceptId::new("q/ratio"), "Ratios");
        let found = |q: &str| -> Vec<String> {
            lexicon.find(q, 10).into_iter().map(|c| c.as_str().to_owned()).collect()
        };
        assert_eq!(found("cond prob"), vec!["q/prob/conditional"]);
        assert_eq!(
            found("prob"),
            vec!["q/prob/basic", "q/prob/conditional"],
            "begins-with first"
        );
        assert_eq!(found("rat"), vec!["q/ratio"]);
        assert!(found("   ").is_empty());
        assert!(found("zebra").is_empty());
        assert_eq!(lexicon.find("prob", 1).len(), 1);
    }
}

#[cfg(test)]
mod writing_systems {
    //! What [`tokens`] does to writing systems that are not English.
    //!
    //! These assertions pin **current behaviour, including where it is wrong**,
    //! because the wrongness is invisible: nothing errors, nothing is empty, and
    //! a screen simply never lights a concept up.

    /// A whole Japanese sentence comes back as **one token**, so nothing matches.
    ///
    /// `char::is_alphanumeric` is true for kana and kanji — they are Unicode
    /// letters — and Japanese puts no spaces between words. So the separator
    /// this tokeniser relies on never appears, and a sentence is a single word
    /// that can only match a concept whose title is that entire sentence.
    ///
    /// **Concept matching and search are therefore non-functional in Japanese**,
    /// not degraded. Fixing it needs a real segmenter (a dictionary-driven one
    /// such as Lindera/MeCab), which is a decision with a size cost attached and
    /// has not been taken. See ADR-0078 when it exists.
    #[test]
    fn japanese_has_no_spaces_so_a_sentence_is_one_word() {
        let tokens = super::tokens("ベイズの定理を勉強する");
        assert_eq!(tokens.len(), 1, "{tokens:?}");
        assert_eq!(tokens[0].word, "ベイズの定理を勉強する");

        // And so the concept hidden inside it cannot be found.
        assert!(!tokens.iter().any(|t| t.word == "ベイズ"));
    }

    /// Korean splits, but every word arrives with its particle attached.
    ///
    /// Korean does use spaces, so the tokeniser produces words — but the
    /// language is agglutinative, and `정리를` (*the theorem*, as an object) is
    /// not the string `정리`. Matching is therefore **unreliable rather than
    /// absent**, which is the harder failure to notice.
    #[test]
    fn korean_splits_but_carries_its_particles() {
        let tokens: Vec<String> =
            super::tokens("베이즈 정리를 공부한다").into_iter().map(|t| t.word).collect();
        assert_eq!(tokens, vec!["베이즈", "정리를", "공부한다"]);
        assert!(
            !tokens.contains(&"정리".to_owned()),
            "the bare stem never appears, so a concept named 정리 is missed"
        );
    }

    /// The case this tokeniser was written for, unchanged.
    #[test]
    fn english_still_splits_the_way_it_always_did() {
        let tokens: Vec<String> =
            super::tokens("studying Bayes' theorem").into_iter().map(|t| t.word).collect();
        assert_eq!(tokens, vec!["studying", "bayes", "theorem"]);
    }
}
