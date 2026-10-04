//! Words the reader wants found in what they record and keep (ADR-0104).
//!
//! Two pure functions: [`clean`] turns what the reader typed into the list the
//! log's projection holds, and [`hits`] finds the lines of a text that hold any
//! of them. Nothing here reads a clock or keeps anything.

/// At most this many words. A list longer than this is a search, not a watch.
pub const MOST_WORDS: usize = 24;

/// The longest word or phrase kept, in characters.
pub const LONGEST_WORD: usize = 40;

/// A line longer than this is split into sentences before searching: a
/// transcript with no line breaks is one line forty minutes long, and "the
/// line it was in" has to be something a person can read.
const LONG_LINE: usize = 280;

/// The reader's words, trimmed, blank ones dropped, a repeat (ignoring case
/// and accents) kept once, at most [`MOST_WORDS`] of at most [`LONGEST_WORD`]
/// characters. The order the reader wrote them in is kept.
pub fn clean(words: &[String]) -> Vec<String> {
    let mut kept: Vec<String> = Vec::new();
    for word in words {
        let word: String = word.split_whitespace().collect::<Vec<_>>().join(" ");
        if word.is_empty() || word.chars().count() > LONGEST_WORD {
            continue;
        }
        if kept.iter().any(|k| fold(k) == fold(&word)) {
            continue;
        }
        kept.push(word);
        if kept.len() == MOST_WORDS {
            break;
        }
    }
    kept
}

/// One line that holds at least one of the words.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Hit {
    /// Which line, counting from zero, of the lines [`lines`] makes.
    pub line: usize,
    /// The line itself.
    pub text: String,
    /// Which of the reader's words it holds, in the reader's order.
    pub words: Vec<String>,
}

/// The lines of `text` a person would call lines: its own line breaks, and
/// sentences inside any line too long to read as one.
pub fn lines(text: &str) -> Vec<String> {
    let mut out = Vec::new();
    for raw in text.lines() {
        let raw = raw.trim();
        if raw.is_empty() {
            continue;
        }
        if raw.chars().count() <= LONG_LINE {
            out.push(raw.to_owned());
            continue;
        }
        let mut sentence = String::new();
        let chars: Vec<char> = raw.chars().collect();
        for (i, c) in chars.iter().enumerate() {
            sentence.push(*c);
            let ends = matches!(c, '.' | '?' | '!' | '।')
                && chars.get(i + 1).map_or(true, |next| next.is_whitespace());
            if ends {
                let s = sentence.trim();
                if !s.is_empty() {
                    out.push(s.to_owned());
                }
                sentence.clear();
            }
        }
        let s = sentence.trim();
        if !s.is_empty() {
            out.push(s.to_owned());
        }
    }
    out
}

/// Every line of `text` holding one of `words`, whole words only, ignoring
/// case and accents.
pub fn hits(text: &str, words: &[String]) -> Vec<Hit> {
    if words.is_empty() {
        return Vec::new();
    }
    let folded_words: Vec<(String, String)> =
        words.iter().map(|w| (w.clone(), fold(w))).filter(|(_, f)| !f.is_empty()).collect();
    lines(text)
        .into_iter()
        .enumerate()
        .filter_map(|(line, text)| {
            let hay = fold(&text);
            let found: Vec<String> = folded_words
                .iter()
                .filter(|(_, needle)| holds_word(&hay, needle))
                .map(|(word, _)| word.clone())
                .collect();
            (!found.is_empty()).then_some(Hit { line, text, words: found })
        })
        .collect()
}

/// Whether `hay` holds `needle` as a whole word or phrase.
fn holds_word(hay: &str, needle: &str) -> bool {
    let mut from = 0;
    while let Some(at) = hay[from..].find(needle) {
        let start = from + at;
        let end = start + needle.len();
        let before = hay[..start].chars().next_back();
        let after = hay[end..].chars().next();
        let boundary = |c: Option<char>| c.map_or(true, |c| !c.is_alphanumeric());
        if boundary(before) && boundary(after) {
            return true;
        }
        from = start + hay[start..].chars().next().map_or(1, char::len_utf8);
    }
    false
}

/// Lowercase, with the accents of Latin letters taken off, so *résumé* finds
/// *resume* and *Exam* finds *exam*. Other scripts are only lowercased.
fn fold(text: &str) -> String {
    text.chars()
        .flat_map(char::to_lowercase)
        .map(|c| match c {
            'à' | 'á' | 'â' | 'ã' | 'ä' | 'å' | 'ā' => 'a',
            'ç' | 'ć' | 'č' => 'c',
            'è' | 'é' | 'ê' | 'ë' | 'ē' => 'e',
            'ì' | 'í' | 'î' | 'ï' | 'ī' => 'i',
            'ñ' | 'ń' => 'n',
            'ò' | 'ó' | 'ô' | 'õ' | 'ö' | 'ō' | 'ø' => 'o',
            'ù' | 'ú' | 'û' | 'ü' | 'ū' => 'u',
            'ý' | 'ÿ' => 'y',
            'š' | 'ś' => 's',
            'ž' | 'ź' | 'ż' => 'z',
            other => other,
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn w(words: &[&str]) -> Vec<String> {
        words.iter().map(|s| (*s).to_owned()).collect()
    }

    #[test]
    fn the_list_is_cleaned_and_kept_in_order() {
        let long = "x".repeat(41);
        assert_eq!(
            clean(&w(&["  exam ", "Exam", "", "assignment  due", &long, "résumé", "resume"])),
            w(&["exam", "assignment due", "résumé"])
        );
        let many: Vec<String> = (0..40).map(|i| format!("word{i}")).collect();
        assert_eq!(clean(&many).len(), MOST_WORDS);
    }

    #[test]
    fn a_long_transcript_is_found_by_sentence() {
        let transcript = format!(
            "{} This will be in the exam. {} The assignment is due Friday. Thank you.",
            "Filler sentence here. ".repeat(20),
            "More filler talk. ".repeat(10)
        );
        let found = hits(&transcript, &w(&["exam", "assignment"]));
        assert_eq!(found.len(), 2, "{found:?}");
        assert_eq!(found[0].text, "This will be in the exam.");
        assert_eq!(found[0].words, w(&["exam"]));
        assert_eq!(found[1].text, "The assignment is due Friday.");
    }

    #[test]
    fn whole_words_only_ignoring_case_and_accents() {
        let text = "An example is not the Exam.\nWe met at the café.\nPhrase: due date soon";
        let found = hits(text, &w(&["exam", "cafe", "due date"]));
        let lines: Vec<usize> = found.iter().map(|h| h.line).collect();
        assert_eq!(lines, vec![0, 1, 2]);
        assert!(hits("Examples everywhere", &w(&["exam"])).is_empty(), "exam is not example");
        assert!(hits("anything", &[]).is_empty());
    }

    #[test]
    fn devanagari_and_other_scripts_are_matched_as_written() {
        let found = hits("आज परीक्षा है। कल छुट्टी है।", &w(&["परीक्षा"]));
        assert_eq!(found.len(), 1);
    }
}
