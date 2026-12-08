//! Told to do something to the day (ADR-0165): "gym done", "I attended
//! Physics", "done with the fee", "30 minutes of guitar" - read into the one
//! change it asks for, **offered for a tap and never written without one**.
//!
//! ADR-0163 let Ask answer about the day. This lets it act on the day, for
//! the handful of things a student says most: a task is done or dropped, a
//! class was attended or missed, the session happened or will not, a skill
//! was practised.
//!
//! Three rules hold it in:
//!
//! - **It proposes; the reader's tap writes** (rule 4, ADR-0030). What comes
//!   out of here is an op kind and the sentence that says what it will do.
//!   The surface shows the sentence with one button; the op is appended only
//!   when that button is tapped.
//! - **No new op.** Every deed is an op the log already had: `TaskDone`,
//!   `TaskDropped`, `ClassMarked`, `ExerciseLogged`, `ExerciseSkipped`,
//!   `Practised`.
//! - **A question is never a deed.** "Can I miss Physics?" is asked
//!   (`about.rs`); "I missed Physics" is said. Words that end in a question
//!   mark or open with a question word are left alone.
//!
//! [`read`] knows no facts: it says what kind of thing was said and which
//! words name its subject. [`Session::deed`](crate::session::Session::deed)
//! finds the task, the course or the skill those words name, and words the
//! offer.

use crate::about::words_of;

/// What was said to have happened, before anything is looked up.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Heard {
    /// A task is done. The words that name it.
    Done(Vec<String>),
    /// A task should come off the list.
    Drop(Vec<String>),
    /// A task should move to another time: the words that name it. When it
    /// moves to is read from the whole sentence by `intentions::read`.
    Move(Vec<String>),
    /// A class was attended, or missed.
    Class {
        /// Whether they were there.
        attended: bool,
        /// The words that name the course.
        words: Vec<String>,
    },
    /// Today's exercise session happened.
    Exercised,
    /// Today's exercise session will not happen.
    SkipExercise,
    /// A skill was practised.
    Practised {
        /// For how long, when the words say.
        minutes: Option<u16>,
        /// The words that name the skill.
        words: Vec<String>,
    },
}

/// Words that open a question, which is never a deed.
const ASKING: &[&str] = &[
    "can", "could", "should", "shall", "do", "does", "did", "what", "whats", "how", "hows",
    "when", "where", "why", "which", "who", "is", "am", "are", "will", "would", "may", "have",
];

/// Words that carry no part of a subject's name.
const FILLER: &[&str] = &[
    "a", "an", "the", "my", "i", "ive", "im", "it", "its", "to", "of", "for", "with", "in",
    "on", "at", "as", "from", "off", "is", "was", "and", "today", "todays", "now", "just",
    "please", "class", "classes", "lecture", "session", "list", "task", "that", "this",
];

/// The most words a deed has: anything longer is prose.
const MOST_WORDS: usize = 12;

/// Reads `text` as something said to be done, or `None`.
pub fn read(text: &str) -> Option<Heard> {
    if text.trim_end().ends_with('?') {
        return None;
    }
    let words = words_of(text);
    if words.is_empty() || words.len() > MOST_WORDS || ASKING.contains(&words[0].as_str()) {
        return None;
    }
    let has = |word: &str| words.iter().any(|w| w == word);
    let any = |list: &[&str]| list.iter().any(|word| has(word));
    let joined = words.join(" ");
    let says = |phrase: &str| format!(" {joined} ").contains(&format!(" {phrase} "));
    // The subject: every word that is not filler and not one of `verbs`.
    let subject = |verbs: &[&str]| -> Vec<String> {
        words
            .iter()
            .filter(|w| !FILLER.contains(&w.as_str()) && !verbs.contains(&w.as_str()))
            .cloned()
            .collect()
    };

    // Exercise first: "gym done" is the session, not a task called gym.
    let moving = any(&["gym", "workout", "exercise", "exercised", "run", "yoga"]);
    if moving && (any(&["skip", "skipping", "skipped"]) || says("no gym") || says("not going"))
    {
        return Some(Heard::SkipExercise);
    }
    if says("worked out")
        || says("went to the gym")
        || has("exercised")
        || (moving && any(&["done", "did", "finished", "completed"]))
    {
        return Some(Heard::Exercised);
    }

    // Practice: "I practised guitar for 30 minutes", "30 minutes of guitar",
    // "spent 45 min on guitar" (money spent is ADR-0168's, read before this).
    let practising = words.iter().any(|w| w.starts_with("practi"));
    let minutes = minutes_in(&words);
    if practising || (minutes.is_some() && (has("of") || has("spent"))) {
        let words: Vec<String> =
            subject(&["log", "logged", "did", "done", "half", "hour", "spent"])
                .into_iter()
                .filter(|w| !w.starts_with("practi") && !is_duration_word(w))
                .collect();
        if !words.is_empty() {
            return Some(Heard::Practised { minutes, words });
        }
    }

    // A class attended or missed.
    const MISSED: &[&str] = &["missed", "bunked", "absent", "skipped"];
    const ATTENDED: &[&str] = &["attended", "present"];
    if any(MISSED) || any(ATTENDED) || says("was at") || says("went to") {
        let attended = !any(MISSED);
        let words = subject(&[
            "missed", "bunked", "absent", "skipped", "attended", "present", "mark", "marked",
            "went", "was",
        ]);
        if !words.is_empty() {
            return Some(Heard::Class { attended, words });
        }
    }

    // A task moved in time: "move the lab report to tomorrow", "push
    // revision to 7 pm", "reschedule call home for Friday". The subject is
    // what comes between the verb and the first word of the time.
    const MOVING: &[&str] = &["move", "push", "shift", "reschedule", "postpone", "delay"];
    if let Some(at) = words.iter().position(|w| MOVING.contains(&w.as_str())) {
        const WHEN: &[&str] = &[
            "to", "till", "until", "at", "on", "for", "tomorrow", "tonight", "next", "by",
            "later", "after",
        ];
        let named: Vec<String> = words[at + 1..]
            .iter()
            .take_while(|w| !WHEN.contains(&w.as_str()))
            .filter(|w| !FILLER.contains(&w.as_str()))
            .cloned()
            .collect();
        if !named.is_empty() {
            return Some(Heard::Move(named));
        }
    }

    // A task off the list.
    if any(&["remove", "drop", "delete", "cancel"]) || (says("take") && has("off")) {
        let words = subject(&["remove", "drop", "delete", "cancel", "take"]);
        if !words.is_empty() {
            return Some(Heard::Drop(words));
        }
    }

    // A task done.
    if any(&["done", "finished", "completed", "did"]) || says("tick off") || says("check off") {
        let words = subject(&[
            "done",
            "finished",
            "completed",
            "did",
            "mark",
            "marked",
            "tick",
            "check",
            "have",
        ]);
        if !words.is_empty() {
            return Some(Heard::Done(words));
        }
    }
    None
}

fn is_duration_word(word: &str) -> bool {
    matches!(
        word,
        "min" | "mins" | "minute" | "minutes" | "h" | "hr" | "hrs" | "hour" | "hours" | "half"
    ) || word.parse::<u32>().is_ok()
        || duration_glued(word).is_some()
}

/// `30min`, `2h`, `45m`: a number and its unit written together.
pub(crate) fn duration_glued(word: &str) -> Option<u16> {
    let split = word.find(|c: char| !c.is_ascii_digit())?;
    let (digits, unit) = word.split_at(split);
    let n: u16 = digits.parse().ok()?;
    match unit {
        "m" | "min" | "mins" => Some(n),
        "h" | "hr" | "hrs" => n.checked_mul(60),
        _ => None,
    }
}

/// The length of time the words say: `30 minutes`, `an hour`, `2 hours`,
/// `half an hour`, `45min`. At most sixteen hours, as a session is.
pub(crate) fn minutes_in(words: &[String]) -> Option<u16> {
    let joined = words.join(" ");
    if format!(" {joined} ").contains(" half an hour ") {
        return Some(30);
    }
    for (i, word) in words.iter().enumerate() {
        if let Some(minutes) = duration_glued(word) {
            return Some(minutes.min(960));
        }
        let unit = words.get(i + 1).map(String::as_str);
        let n: Option<u16> = match word.as_str() {
            "a" | "an" | "one" => Some(1),
            digits => digits.parse().ok(),
        };
        let Some(n) = n else { continue };
        let minutes = match unit {
            Some("min" | "mins" | "minute" | "minutes") => n,
            Some("h" | "hr" | "hrs" | "hour" | "hours") => n.checked_mul(60)?,
            _ => continue,
        };
        if minutes > 0 {
            return Some(minutes.min(960));
        }
    }
    None
}

/// Which of `titles` the words name, by position: the one sharing the most
/// words with them, when it shares at least half of the words said. The
/// first wins a tie, so a list in soonest-first order answers with the
/// soonest. `None` when nothing is close enough to offer.
pub fn best_match(words: &[String], titles: &[&str]) -> Option<usize> {
    if words.is_empty() {
        return None;
    }
    let mut best: Option<(usize, usize)> = None;
    for (i, title) in titles.iter().enumerate() {
        let in_title = words_of(title);
        let shared = words.iter().filter(|w| in_title.contains(w)).count();
        if shared == 0 || shared * 2 < words.len() {
            continue;
        }
        if best.map_or(true, |(_, most)| shared > most) {
            best = Some((i, shared));
        }
    }
    best.map(|(i, _)| i)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn w(words: &[&str]) -> Vec<String> {
        words.iter().map(|s| (*s).to_owned()).collect()
    }

    #[test]
    fn what_was_said_is_told_apart() {
        assert_eq!(read("gym done"), Some(Heard::Exercised));
        assert_eq!(read("I did my workout"), Some(Heard::Exercised));
        assert_eq!(read("went to the gym"), Some(Heard::Exercised));
        assert_eq!(read("skip gym today"), Some(Heard::SkipExercise));
        assert_eq!(read("no gym today"), Some(Heard::SkipExercise));

        assert_eq!(
            read("I attended Physics"),
            Some(Heard::Class { attended: true, words: w(&["physics"]) })
        );
        assert_eq!(
            read("I attended physics class today"),
            Some(Heard::Class { attended: true, words: w(&["physics"]) })
        );
        assert_eq!(
            read("bunked chemistry"),
            Some(Heard::Class { attended: false, words: w(&["chemistry"]) })
        );
        assert_eq!(
            read("I missed the Chemistry lecture"),
            Some(Heard::Class { attended: false, words: w(&["chemistry"]) })
        );

        assert_eq!(
            read("done with the fee payment"),
            Some(Heard::Done(w(&["fee", "payment"])))
        );
        assert_eq!(read("I finished the lab report"), Some(Heard::Done(w(&["lab", "report"]))));
        assert_eq!(read("mark lab report as done"), Some(Heard::Done(w(&["lab", "report"]))));
        assert_eq!(
            read("remove lab report from my list"),
            Some(Heard::Drop(w(&["lab", "report"])))
        );
        assert_eq!(read("take milk off my list"), Some(Heard::Drop(w(&["milk"]))));
        assert_eq!(
            read("move the lab report to tomorrow"),
            Some(Heard::Move(w(&["lab", "report"])))
        );
        assert_eq!(read("push revision to 7 pm"), Some(Heard::Move(w(&["revision"]))));
        assert_eq!(
            read("reschedule call home for Friday"),
            Some(Heard::Move(w(&["call", "home"])))
        );
        assert_eq!(read("move it to tomorrow"), None, "nothing named");

        assert_eq!(
            read("I practised guitar for 30 minutes"),
            Some(Heard::Practised { minutes: Some(30), words: w(&["guitar"]) })
        );
        assert_eq!(
            read("an hour of guitar"),
            Some(Heard::Practised { minutes: Some(60), words: w(&["guitar"]) })
        );
        assert_eq!(
            read("45min of coding"),
            Some(Heard::Practised { minutes: Some(45), words: w(&["coding"]) })
        );
        assert_eq!(
            read("practised guitar"),
            Some(Heard::Practised { minutes: None, words: w(&["guitar"]) })
        );
    }

    #[test]
    fn a_question_or_plain_words_are_never_a_deed() {
        for text in [
            "Can I miss Physics?",
            "did I finish the lab report",
            "Should I skip gym today",
            "what's next",
            "I missed physics?",
            "Remind me to revise for an hour at 7 pm",
            "ratios",
            "",
            "done",
            "I am done with everything on my list and I want to rest for the whole evening now",
        ] {
            assert_eq!(read(text), None, "{text}");
        }
    }

    #[test]
    fn a_length_of_time_is_read_as_minutes() {
        assert_eq!(minutes_in(&w(&["30", "minutes"])), Some(30));
        assert_eq!(minutes_in(&w(&["2", "hours"])), Some(120));
        assert_eq!(minutes_in(&w(&["an", "hour"])), Some(60));
        assert_eq!(minutes_in(&w(&["half", "an", "hour"])), Some(30));
        assert_eq!(minutes_in(&w(&["90min"])), Some(90));
        assert_eq!(minutes_in(&w(&["2h"])), Some(120));
        // Never more than a session can be.
        assert_eq!(minutes_in(&w(&["40", "hours"])), Some(960));
        assert_eq!(minutes_in(&w(&["guitar"])), None);
        assert_eq!(minutes_in(&w(&["0", "minutes"])), None);
    }

    #[test]
    fn the_closest_title_is_offered_and_a_far_one_is_not() {
        let titles = ["Pay the fee", "Lab report for Chemistry", "Call home"];
        assert_eq!(best_match(&w(&["fee"]), &titles), Some(0));
        assert_eq!(best_match(&w(&["lab", "report"]), &titles), Some(1));
        assert_eq!(best_match(&w(&["fee", "payment"]), &titles), Some(0));
        // Fewer than half the words said are in any title.
        assert_eq!(best_match(&w(&["maths", "homework", "fee"]), &titles), None);
        assert_eq!(best_match(&w(&["groceries"]), &titles), None);
        assert_eq!(best_match(&[], &titles), None);
        // A tie goes to the first, which is the soonest.
        assert_eq!(best_match(&w(&["report"]), &["Report A", "Report B"]), Some(0));
    }
}
