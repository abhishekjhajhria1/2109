//! Asking what you kept (ADR-0129): a question answered from the reader's own
//! notes and saved pages, each passage cited, and **no model at all**.
//!
//! The index finds; this decides when a query is a question and which of its
//! words carry it. `Session::ask` joins the two and gathers the passages by
//! what holds them, so an answer is a few of the reader's own sentences, each
//! with where it came from. When nothing kept says it, the answer says so and
//! is never filled in - a second brain that invents is worse than a drawer.

/// The most things one answer cites.
pub const MOST_CITED: usize = 3;

/// The words that open a question.
const ASKING: &[&str] = &[
    "what", "when", "where", "who", "whom", "whose", "which", "why", "how", "is", "are", "was",
    "were", "do", "does", "did", "can", "could", "should", "will", "would", "have", "has",
    "had", "am",
];

/// Words that carry no part of what is asked.
const FILLER: &[&str] = &[
    "a", "an", "the", "of", "to", "in", "on", "at", "for", "from", "by", "with", "about",
    "and", "or", "my", "me", "i", "you", "your", "it", "its", "this", "that", "these", "those",
    "there", "be", "been", "any", "some", "did", "do", "does", "is", "are", "was", "were",
    "what", "when", "where", "who", "whom", "whose", "which", "why", "how", "can", "could",
    "should", "will", "would", "have", "has", "had", "am", "tell", "show", "find", "ask",
    "please", "say", "said", "know", "remember", "again", "ever",
];

/// Whether a query is a question: it ends with a question mark, or opens with
/// a question word or `ask`. A query of one word is never one.
pub fn is_question(query: &str) -> bool {
    let query = query.trim();
    if query.split_whitespace().count() < 2 {
        return false;
    }
    if query.ends_with('?') {
        return true;
    }
    let first = query
        .split_whitespace()
        .next()
        .unwrap_or("")
        .trim_matches(|c: char| !c.is_alphanumeric())
        .to_lowercase();
    first == "ask" || ASKING.contains(&first.as_str())
}

/// The words of a question that carry what is asked, in order, each once:
/// `what is my GMAT application number?` is `gmat application number`.
pub fn terms(question: &str) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for word in question.split_whitespace() {
        let word: String = word
            .trim_matches(|c: char| !c.is_alphanumeric())
            .trim_end_matches("'s")
            .to_lowercase();
        if word.is_empty() || FILLER.contains(&word.as_str()) || out.contains(&word) {
            continue;
        }
        out.push(word);
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_question_is_said_like_one() {
        assert!(is_question("what is my GMAT application number"));
        assert!(is_question("ratio rules?"));
        assert!(is_question("Ask about the mock test"));
        assert!(!is_question("ratios"), "one word is a search");
        assert!(!is_question("ratio rules"));
        assert!(!is_question("?"));
    }

    #[test]
    fn only_the_words_that_carry_it_are_kept() {
        assert_eq!(
            terms("What is my GMAT application number?"),
            vec!["gmat", "application", "number"]
        );
        assert_eq!(terms("when's the mock test, the mock?"), vec!["mock", "test"]);
        assert!(terms("what is it?").is_empty());
    }
}
