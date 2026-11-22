//! Catching a thought that was spoken rather than typed.
//!
//! The extension captures what you are **reading**. A phone has to capture what
//! you are **thinking**, and the reason no second-brain product has ever done
//! that well is that typing on a phone is bad enough to lose the thought on the
//! way to the keyboard.
//!
//! # What is on the phone and what is here
//!
//! Turning sound into words is the platform's job - `SFSpeechRecognizer` on
//! iOS, `SpeechRecognizer` on Android, both on-device, both free, neither
//! sending audio anywhere. That is perception, it needs a microphone, and it is
//! the one part of this that cannot be a pure function.
//!
//! **Everything after the words is here.** Which concepts the sentence touched,
//! what the sentence should read like once the disfluencies are gone, and what
//! ops it becomes. Those are decisions, three surfaces have to agree about
//! them, and a matcher written twice is two matchers that disagree the first
//! time somebody mumbles.
//!
//! # The three states, and why the middle one exists
//!
//! Hold to talk, release to read it back, tap to commit. **Release is not
//! commit.** A recogniser deciding what you said is not an explicit user
//! action, and nothing is captured without one - so stopping shows you the
//! transcript and lets you fix it, and the op is written when you send it.
//!
//! The audio is never kept. The transcript is the capture. There is no
//! recording to leak, to sync, or to have to explain.
//!
//! # Why the live matching is the feature
//!
//! A voice memo app gives you a file. This gives you a thought that has already
//! landed somewhere in the syllabus before you finish the sentence, and
//! watching a concept light up while you are still talking is the moment the
//! product explains itself. That is why [`Utterance::hear`] takes partial
//! transcripts and reports what is *newly* named rather than everything named:
//! the surface wants to animate an arrival, not redraw a list.

use crate::deck::CardDeck;
use crate::fsrs::Grade;
use crate::ids::ConceptId;
use crate::lexicon::{normalise, tokens, Lexicon, Mention};
use std::collections::BTreeSet;

/// Words that carry nothing and that everybody says.
///
/// Deliberately short, and deliberately only words that are **not English words
/// in any other use**. `like`, `right`, `so` and `well` are all fillers half the
/// time and load-bearing the other half, and a transcript that quietly deletes
/// them is a transcript that lies about what somebody said. Getting this list
/// wrong in the safe direction leaves an `um` in a note; getting it wrong in
/// the other direction changes the meaning of a sentence.
const FILLERS: &[&str] = &["um", "uh", "uhm", "umm", "erm", "er", "ah", "hmm", "hm", "mhm"];

/// What a partial transcript turned out to name.
#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Heard {
    /// Every concept named so far, in the order first said.
    pub named: Vec<ConceptId>,
    /// Those named for the first time by this instalment. What to animate.
    pub fresh: Vec<ConceptId>,
}

/// One spoken capture, in progress or finished.
///
/// Holds the transcript and what it has matched. No clock, no randomness, no
/// I/O: feed it the same partials in the same order and it reaches the same
/// state, which is what lets the phone and a test agree.
#[derive(Clone, Default, Debug)]
pub struct Utterance {
    said: String,
    named: Vec<ConceptId>,
}

impl Utterance {
    /// Nothing said yet.
    pub fn new() -> Self {
        Self::default()
    }

    /// An utterance that has already named these, picking up where it left off.
    ///
    /// **For a boundary, which cannot hold state between two calls.** A surface
    /// hands back what it has been told so far and gets the same answer a
    /// long-lived `Utterance` would give - so the matcher stays in one place
    /// rather than being written a second time on the other side of an FFI,
    /// where the two would disagree the first time somebody mumbled.
    pub fn resuming(named: Vec<ConceptId>) -> Self {
        Self { said: String::new(), named }
    }

    /// Takes the transcript as it currently stands and reports what is new.
    ///
    /// **The whole partial, every time, not the delta.** Recognisers revise:
    /// `bays` becomes `Bayes` two words later, and a matcher fed only the tail
    /// would have already missed it and would never look again. Re-scanning a
    /// sentence costs nothing at the length a person speaks in one breath, and
    /// it makes revision free.
    ///
    /// A concept, once named, stays named even if a later revision removes the
    /// words that named it. Un-lighting a star somebody just watched light up
    /// reads as a bug, and the transcript they are about to confirm is the
    /// thing that decides what is actually written.
    pub fn hear(&mut self, partial: &str, lexicon: &Lexicon) -> Heard {
        self.said = partial.to_owned();

        let already: BTreeSet<ConceptId> = self.named.iter().cloned().collect();
        let mut fresh = Vec::new();

        for concept in lexicon.concepts_in(partial) {
            if !already.contains(&concept) {
                fresh.push(concept.clone());
                self.named.push(concept);
            }
        }

        Heard { named: self.named.clone(), fresh }
    }

    /// The transcript exactly as the recogniser last gave it.
    pub fn said(&self) -> &str {
        &self.said
    }

    /// Every concept this utterance has named, in the order first said.
    pub fn named(&self) -> &[ConceptId] {
        &self.named
    }

    /// How many words the capture holds, for `CaptureSaved { words }`.
    pub fn words(&self) -> u32 {
        tokens(&self.said).len() as u32
    }

    /// The transcript, cleaned up the way a person would have typed it.
    ///
    /// Four passes, and the restraint in each is the point:
    ///
    /// 1. **Fillers go.** Only the words in [`FILLERS`], only when standing
    ///    alone.
    /// 2. **An immediately repeated word collapses.** `the the base rate` is
    ///    something everybody says and nobody means.
    /// 3. **Names get their real spelling.** `bayes theorem` becomes
    ///    `Bayes' theorem` - but *only* when what was said and what the
    ///    syllabus calls it differ purely as spelling. If the match came
    ///    through an alias or a plural fold, the words stay exactly as spoken.
    ///    Replacing `the base rate` with `Base rates` mid-sentence would be a
    ///    product editing somebody's own thought.
    /// 4. **A sentence looks like a sentence.** Leading capital, closing full
    ///    stop if there is no terminal mark already.
    ///
    /// Punctuation between words survives untouched, because the recogniser
    /// puts it there and it is usually right.
    pub fn polish(&self, lexicon: &Lexicon) -> String {
        polish(&self.said, lexicon)
    }
}

/// [`Utterance::polish`], on any text.
///
/// Free-standing because the same cleanup is wanted for a transcript that never
/// became an `Utterance` - a shade capture handed straight in, or a block read
/// off a photograph.
pub fn polish(said: &str, lexicon: &Lexicon) -> String {
    let corrected = corrected(said);
    let said = corrected.as_str();
    let words = tokens(said);
    if words.is_empty() {
        return String::new();
    }

    // Where each mention begins, so a phrase is considered before its words are.
    let mentions: Vec<Mention> = lexicon.scan(said);

    let mut out = String::with_capacity(said.len());
    let mut previous: Option<String> = None;
    let mut at = 0usize;

    while at < words.len() {
        // A mention starting here is emitted whole, spelling corrected.
        let mention = mentions.iter().find(|m| m.start == words[at].start);
        let (text, width, last_word) = match mention {
            Some(mention) => {
                let width = mention.words;
                let spoken = &said[mention.start..mention.end];
                let title = lexicon.title(&mention.concept);
                let text = if respellable(spoken, &title) { title } else { spoken.to_owned() };
                let last = words[at + width - 1].word.clone();
                (text, width, last)
            }
            None => {
                let word = &words[at];
                if FILLERS.contains(&word.word.as_str()) {
                    at += 1;
                    continue;
                }
                if previous.as_deref() == Some(word.word.as_str()) {
                    at += 1;
                    continue;
                }
                (said[word.start..word.end].to_owned(), 1, word.word.clone())
            }
        };

        // The gap is whatever sat between this token and the one before it in
        // the source, dropped tokens included - so removing `um` from
        // `so, um, the rate` leaves one comma rather than two or none.
        if !out.is_empty() {
            let from = words[at - 1].end;
            let gap = &said[from..words[at].start];
            let kept = gap.trim_end();
            out.push_str(kept);
            out.push(' ');
        }

        out.push_str(&text);
        previous = Some(last_word);
        at += width;
    }

    // Whatever followed the last word in the source - the question mark on
    // `are integers whole?`. Measured from the last token in the text rather
    // than the last one emitted, so a trailing `um` that was dropped does not
    // come back in through the tail.
    let tail = &said[words[words.len() - 1].end..];
    out.push_str(tail.trim_end());

    finish(out)
}

/// Whether what somebody said may be replaced by the syllabus's spelling of it.
///
/// **Only when the two differ in punctuation.** `bayes theorem` and
/// `Bayes' theorem` are the same words with an apostrophe missing, and putting
/// it back is a correction anybody would thank you for. `integers` and
/// `Integers` differ only in a capital, and that capital is there because a
/// title is a heading - forcing it into the middle of a sentence turns a common
/// noun into a proper one and makes the note read as though a machine wrote it.
///
/// So: same words once punctuation is stripped, different once it is not.
/// Capitalisation rides along with a punctuation fix, which is what makes
/// `bayes` become `Bayes` in a phrase that also gains an apostrophe - correct,
/// because it really is a name - and stay `integers` in one that does not.
fn respellable(spoken: &str, title: &str) -> bool {
    normalise(spoken) == normalise(title) && spoken.to_lowercase() != title.to_lowercase()
}

/// Leading capital, and a full stop if the sentence does not end in one.
fn finish(text: String) -> String {
    let trimmed = text.trim();
    if trimmed.is_empty() {
        return String::new();
    }

    let mut chars = trimmed.chars();
    let mut out: String = match chars.next() {
        Some(first) => first.to_uppercase().collect::<String>() + chars.as_str(),
        None => return String::new(),
    };

    if !out.ends_with(['.', '!', '?', ':', ';', '\u{2026}']) {
        out.push('.');
    }
    out
}

/// A free-recall attempt: say everything you know about one concept.
///
/// Rung fourteen, and the best-evidenced technique in the whole product. It was
/// unusable on a phone for one reason - nobody thumb-types four paragraphs -
/// and a microphone removes that reason entirely. Explaining something out loud
/// is also closer to what an exam actually tests than writing it is.
///
/// # Where the expected list comes from
///
/// **The concept's own cards.** Every card about it has an answer, and that
/// answer is prose written by a content author about this concept, so the
/// concepts *it* names are the ones somebody who understood this would reach
/// for. Nothing is invented and nothing is guessed: the same lexicon that
/// listens to the speaker reads the syllabus.
///
/// The target itself is never expected. Saying the name of the thing you were
/// asked about is not evidence of anything.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Recall {
    /// What was asked about.
    pub target: ConceptId,
    /// What somebody who knew it would be likely to mention.
    pub expected: Vec<ConceptId>,
}

/// What a free-recall attempt covered, and what it did not.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Marked {
    /// Expected concepts that were named.
    pub covered: Vec<ConceptId>,
    /// Expected concepts that were not.
    ///
    /// The honest half, and the reason the exercise works: this is the list of
    /// things somebody thought they knew.
    pub missed: Vec<ConceptId>,
    /// Concepts named that were not on the list. Not wrong - the answer may
    /// simply be better than the cards - and never counted against anybody.
    pub extra: Vec<ConceptId>,
    /// What to record as the review grade.
    pub grade: Grade,
}

impl Recall {
    /// Builds the expectation for a concept from the deck that teaches it.
    pub fn about(target: &ConceptId, deck: &CardDeck, lexicon: &Lexicon) -> Self {
        let mut seen = BTreeSet::new();
        let mut expected = Vec::new();

        for (_, card) in deck.about(target) {
            for concept in lexicon.concepts_in(&card.answer) {
                if &concept != target && seen.insert(concept.clone()) {
                    expected.push(concept);
                }
            }
        }

        Self { target: target.clone(), expected }
    }

    /// Marks what was said against what was expected.
    ///
    /// # The thresholds, and why they are these
    ///
    /// Coverage is the fraction of the expected list that was named.
    ///
    /// | Covered | Grade | Why |
    /// |---|---|---|
    /// | nothing | `Again` | Not a partial answer. A blank is a lapse. |
    /// | under half | `Hard` | Something is there, and it is not enough. |
    /// | half or more | `Good` | The ordinary outcome of knowing it. |
    /// | all of it | `Easy` | Nothing left to prompt for. |
    ///
    /// A concept with **no** expected list - no cards, or cards whose answers
    /// name nothing else - cannot be marked by coverage. It grades `Good` if
    /// anything at all was said and `Again` if nothing was, because the
    /// alternative is punishing somebody for a gap in the content.
    pub fn mark(&self, said: &str, lexicon: &Lexicon) -> Marked {
        let named: BTreeSet<ConceptId> = lexicon.concepts_in(said).into_iter().collect();
        let expected: BTreeSet<&ConceptId> = self.expected.iter().collect();

        let covered: Vec<ConceptId> =
            self.expected.iter().filter(|c| named.contains(*c)).cloned().collect();
        let missed: Vec<ConceptId> =
            self.expected.iter().filter(|c| !named.contains(*c)).cloned().collect();
        let mut extra: Vec<ConceptId> = named
            .iter()
            .filter(|c| !expected.contains(*c) && *c != &self.target)
            .cloned()
            .collect();
        extra.sort();

        let said_anything = !tokens(said).is_empty();
        let grade = if self.expected.is_empty() {
            if said_anything {
                Grade::Good
            } else {
                Grade::Again
            }
        } else if covered.is_empty() {
            Grade::Again
        } else if covered.len() * 2 < self.expected.len() {
            Grade::Hard
        } else if covered.len() < self.expected.len() {
            Grade::Good
        } else {
            Grade::Easy
        };

        Marked { covered, missed, extra, grade }
    }
}

/// A time or a day said again straight after a correcting word keeps only
/// the second: *"at 4 pm, actually 3"* becomes *"at 3"*, *"Tuesday, no,
/// Wednesday"* becomes *"Wednesday"* (ADR-0186).
///
/// Narrow on purpose, like [`FILLERS`]: only when the words on both sides of
/// *actually*, *no*, *sorry*, *wait* or *I mean* are the same kind - two
/// times or two days - is anything dropped. *"No, I can't"* and *"actually
/// it was good"* pass through as said, because rewriting a sentence the
/// reader did not correct is worse than leaving a correction in.
pub fn corrected(said: &str) -> String {
    #[derive(PartialEq, Clone, Copy)]
    enum Kind {
        Time,
        Day,
    }
    fn bare(w: &str) -> String {
        w.trim_matches(|c: char| !c.is_alphanumeric() && c != ':' && c != '.')
            .trim_end_matches('.')
            .to_lowercase()
    }
    fn meridiem(w: &str) -> bool {
        matches!(bare(w).as_str(), "am" | "pm" | "a.m" | "p.m")
    }
    fn kind(w: &str) -> Option<Kind> {
        let b = bare(w);
        const DAYS: &[&str] = &[
            "monday",
            "tuesday",
            "wednesday",
            "thursday",
            "friday",
            "saturday",
            "sunday",
            "today",
            "tomorrow",
            "tonight",
        ];
        if DAYS.contains(&b.as_str()) {
            return Some(Kind::Day);
        }
        let digits = b.trim_end_matches("am").trim_end_matches("pm");
        let ok = !digits.is_empty()
            && digits.len() <= 5
            && digits.chars().all(|c| c.is_ascii_digit() || c == ':' || c == '.')
            && digits.chars().next().is_some_and(|c| c.is_ascii_digit());
        ok.then_some(Kind::Time)
    }
    let words: Vec<&str> = said.split_whitespace().collect();
    let mut out: Vec<&str> = Vec::with_capacity(words.len());
    let mut i = 0;
    while i < words.len() {
        let marker = match bare(words[i]).as_str() {
            "actually" | "no" | "sorry" | "wait" => 1,
            "i" if words.get(i + 1).is_some_and(|w| bare(w) == "mean") => 2,
            _ => 0,
        };
        let next = words.get(i + marker).copied();
        if marker > 0 && !out.is_empty() {
            // What came before the marker: a time (with its am/pm) or a day.
            let mut back = out.len() - 1;
            if meridiem(out[back]) && back > 0 {
                back -= 1;
            }
            let before = kind(out[back]);
            if let (Some(k), Some(n)) = (before, next) {
                if kind(n) == Some(k) {
                    // Keep whatever punctuation closed the corrected phrase off
                    // only if the replacement has none of its own.
                    out.truncate(back);
                    i += marker;
                    continue;
                }
            }
        }
        out.push(words[i]);
        i += 1;
    }
    out.join(" ")
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::deck::DeckCard;
    use crate::ids::CardId;

    fn c(id: &str) -> ConceptId {
        ConceptId::new(id)
    }

    fn lex() -> Lexicon {
        let mut lex = Lexicon::new();
        lex.insert(c("p/bayes"), "Bayes' theorem");
        lex.insert(c("p/base-rates"), "Base rates");
        lex.insert(c("p/conditional"), "Conditional probability");
        lex.insert(c("p/false-positives"), "False positives");
        lex.insert(c("a/integers"), "Integers");
        lex
    }

    #[test]
    fn a_concept_lights_up_mid_sentence_and_only_once() {
        let lex = lex();
        let mut said = Utterance::new();

        let first = said.hear("the thing I keep getting wrong about Bayes", &lex);
        assert_eq!(first.fresh, [c("p/bayes")]);

        let second = said.hear("the thing I keep getting wrong about Bayes' theorem is", &lex);
        assert!(second.fresh.is_empty(), "already lit");
        assert_eq!(second.named, [c("p/bayes")]);

        let third = said
            .hear("the thing I keep getting wrong about Bayes' theorem is the base rate", &lex);
        assert_eq!(third.fresh, [c("p/base-rates")]);
        assert_eq!(third.named, [c("p/bayes"), c("p/base-rates")]);
    }

    #[test]
    fn a_revision_that_removes_a_word_does_not_unlight_a_star() {
        let lex = lex();
        let mut said = Utterance::new();

        said.hear("about integers", &lex);
        let after = said.hear("about in tigers", &lex);

        assert!(after.fresh.is_empty());
        assert_eq!(after.named, [c("a/integers")], "it lit; it stays lit");
    }

    #[test]
    fn fillers_go_and_the_punctuation_around_them_survives() {
        let lex = lex();
        assert_eq!(polish("so, um, the base rate matters", &lex), "So, the base rate matters.");
        // `integers` stays lower case: the title's capital is a heading's, not
        // a name's, and see `respellable`.
        assert_eq!(polish("uh I think er integers", &lex), "I think integers.");
    }

    #[test]
    fn a_filler_at_the_very_end_does_not_come_back_through_the_tail() {
        let lex = lex();
        assert_eq!(polish("the base rate um", &lex), "The base rate.");
        assert_eq!(polish("is it whole, um?", &lex), "Is it whole?");
    }

    #[test]
    fn a_repeated_word_collapses() {
        let lex = lex();
        assert_eq!(polish("the the thing about it", &lex), "The thing about it.");
    }

    #[test]
    fn a_name_is_respelled_only_when_the_difference_is_spelling() {
        let lex = lex();
        // Said as the title, minus the apostrophe and the capital: correctable.
        assert_eq!(polish("bayes theorem is the one", &lex), "Bayes' theorem is the one.");
        // Reached through the plural fold. `Base rates` would change the
        // sentence, so the speaker's words stand.
        assert_eq!(polish("the base rate comes first", &lex), "The base rate comes first.");
    }

    #[test]
    fn a_sentence_gets_a_capital_and_a_full_stop_and_keeps_one_it_has() {
        let lex = lex();
        assert_eq!(polish("integers are whole", &lex), "Integers are whole.");
        assert_eq!(polish("are integers whole?", &lex), "Are integers whole?");
        assert_eq!(polish("   ", &lex), "");
    }

    #[test]
    fn the_whole_worked_example_comes_out_readable() {
        let lex = lex();
        let raw = "um the thing I keep getting wrong about bayes theorem is that I start \
                   from the accuracy of the test instead of how rare the condition is, \
                   the base rate has to come first";
        assert_eq!(
            polish(raw, &lex),
            "The thing I keep getting wrong about Bayes' theorem is that I start from the \
             accuracy of the test instead of how rare the condition is, the base rate has \
             to come first."
        );
    }

    #[test]
    fn words_counts_what_was_said_not_what_was_polished() {
        let lex = lex();
        let mut said = Utterance::new();
        said.hear("um the base rate", &lex);
        assert_eq!(said.words(), 4);
    }

    fn deck() -> CardDeck {
        let mut deck = CardDeck::new();
        deck.insert(
            CardId::new("b1"),
            DeckCard {
                concept: c("p/bayes"),
                prompt: "Why does the base rate matter?".into(),
                answer: "Start from base rates, then conditional probability. Ignoring the \
                         base rate is what produces false positives."
                    .into(),
            },
        );
        deck
    }

    #[test]
    fn what_is_expected_comes_from_the_concepts_own_cards() {
        let recall = Recall::about(&c("p/bayes"), &deck(), &lex());
        assert_eq!(
            recall.expected,
            [c("p/base-rates"), c("p/conditional"), c("p/false-positives")]
        );
        assert!(!recall.expected.contains(&c("p/bayes")), "never expect the target itself");
    }

    #[test]
    fn the_miss_list_is_the_part_you_thought_you_knew() {
        let lex = lex();
        let recall = Recall::about(&c("p/bayes"), &deck(), &lex);
        let marked = recall.mark("you start from the base rate and multiply", &lex);

        assert_eq!(marked.covered, [c("p/base-rates")]);
        assert_eq!(marked.missed, [c("p/conditional"), c("p/false-positives")]);
        assert_eq!(marked.grade, Grade::Hard, "one of three");
    }

    #[test]
    fn covering_everything_is_easy_and_covering_nothing_is_again() {
        let lex = lex();
        let recall = Recall::about(&c("p/bayes"), &deck(), &lex);

        let all =
            recall.mark("base rates, then conditional probability, and false positives", &lex);
        assert!(all.missed.is_empty());
        assert_eq!(all.grade, Grade::Easy);

        assert_eq!(recall.mark("I have no idea", &lex).grade, Grade::Again);
    }

    #[test]
    fn half_covered_is_good() {
        let lex = lex();
        let recall = Recall::about(&c("p/bayes"), &deck(), &lex);
        let marked = recall.mark("base rates and conditional probability", &lex);
        assert_eq!(marked.covered.len(), 2);
        assert_eq!(marked.grade, Grade::Good, "two of three is over half");
    }

    #[test]
    fn saying_something_the_cards_did_not_is_extra_and_never_a_penalty() {
        let lex = lex();
        let recall = Recall::about(&c("p/bayes"), &deck(), &lex);
        let marked = recall
            .mark("base rates, conditional probability, false positives, and integers", &lex);
        assert_eq!(marked.extra, [c("a/integers")]);
        assert_eq!(marked.grade, Grade::Easy, "extra never lowers a grade");
    }

    #[test]
    fn a_concept_with_no_expectation_is_not_punished_for_it() {
        let lex = lex();
        let recall = Recall::about(&c("a/integers"), &CardDeck::new(), &lex);
        assert!(recall.expected.is_empty());
        assert_eq!(
            recall.mark("whole numbers, positive and negative", &lex).grade,
            Grade::Good
        );
        assert_eq!(recall.mark("", &lex).grade, Grade::Again);
    }

    #[test]
    fn hearing_the_same_partials_twice_reaches_the_same_state() {
        let lex = lex();
        let feed =
            ["about bayes", "about bayes theorem and", "about bayes theorem and integers"];

        let mut one = Utterance::new();
        let mut two = Utterance::new();
        for partial in feed {
            one.hear(partial, &lex);
            two.hear(partial, &lex);
        }

        assert_eq!(one.named(), two.named());
        assert_eq!(one.polish(&lex), two.polish(&lex));
    }

    #[test]
    fn a_time_or_a_day_said_again_after_a_correction_keeps_the_second() {
        assert_eq!(corrected("meet Asha at 4 pm, actually 3 pm"), "meet Asha at 3 pm");
        assert_eq!(
            corrected("lab record due Tuesday, no, Wednesday"),
            "lab record due Wednesday"
        );
        assert_eq!(corrected("set an alarm for 7 sorry 6:30"), "set an alarm for 6:30");
        assert_eq!(corrected("call at 5 I mean 6"), "call at 6");
        assert_eq!(corrected("today wait tomorrow at 9"), "tomorrow at 9");
    }

    #[test]
    fn a_correcting_word_between_unlike_things_changes_nothing() {
        for said in [
            "no, I can't come",
            "actually it was good",
            "at 4 actually Tuesday",
            "I mean it",
            "sorry I am late",
            "Tuesday no",
        ] {
            assert_eq!(corrected(said), said, "{said}");
        }
    }
}
