//! Replies that fit the moment (ADR-0157).
//!
//! Raven puts reply choices "right where you type": the reader picks one,
//! and Undo stays while it goes. Saekhi cannot sit inside another app's chat,
//! but a message shared into it - from WhatsApp, Gmail, anywhere - can be
//! answered from it: the core reads what kind of message it is and offers
//! two or three replies; a tap copies the chosen one and opens the share
//! sheet to send it back. Nothing is sent by Saekhi itself, and the message
//! is read, never kept, unless the reader keeps it.
//!
//! The words are the core's (I-9), plain and short. A message that asks to
//! meet at a time also offers *Add to calendar*; one that asks for something
//! to be done offers *Add to my list* - both through what already exists.

use crate::intentions;
use crate::time::{Now, Timestamp};

/// What kind of message it is.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Kind {
    /// Asks to meet or talk, often at a time.
    Meeting,
    /// Asks for something to be done.
    Request,
    /// Asks a question.
    Question,
    /// Says thank you.
    Thanks,
    /// Anything else.
    Note,
}

/// The replies for a message, and what else it offers.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Replies {
    /// What kind of message it is.
    pub kind: Kind,
    /// Two or three replies, the likeliest first.
    pub choices: Vec<String>,
    /// The time the message names, when it names one, as written.
    pub when: Option<String>,
    /// Whether it asks for something the reader might put on their list.
    pub to_do: bool,
    /// What it asks for, as a line for the list - *Send the lab report* out
    /// of *Can you send me the lab report by Friday?* - when it asks.
    pub task: Option<String>,
    /// When it is wanted by, when it says.
    pub due: Option<Timestamp>,
    /// When a meeting it asks for would start, when it says a time: what
    /// *Add to calendar* opens the calendar's new event at.
    pub starts: Option<Timestamp>,
}

/// The words that open a request, longest first, dropped from its line.
const ASKING: [&str; 10] = [
    "i need you to",
    "need you to",
    "could you please",
    "can you please",
    "would you",
    "could you",
    "can you",
    "please",
    "pls",
    "kindly",
];

fn has(text: &str, words: &[&str]) -> bool {
    words.iter().any(|w| text.contains(w))
}

/// The replies that fit `message`, or `None` for one too short to read.
pub fn read(message: &str, now: Now, utc_offset_minutes: i16) -> Option<Replies> {
    let text = message.trim();
    if text.chars().count() < 2 {
        return None;
    }
    let lower = text.to_lowercase();
    let reading = intentions::read(text, now.instant(), utc_offset_minutes);
    let planned = reading.as_ref().and_then(|i| i.planned(now));
    let when = reading.and_then(|i| i.said).filter(|s| !s.is_empty());
    let asks = lower.contains('?');
    let kind = if has(
        &lower,
        &["meet", "call", "free ", "free?", "catch up", "coffee", "available", "lunch", "talk"],
    ) {
        Kind::Meeting
    } else if has(
        &lower,
        &[
            "can you",
            "could you",
            "please",
            "pls",
            "would you",
            "send me",
            "share the",
            "need you to",
        ],
    ) {
        Kind::Request
    } else if has(&lower, &["thank", "thanks", "thx"]) {
        Kind::Thanks
    } else if asks {
        Kind::Question
    } else {
        Kind::Note
    };
    let choices: Vec<String> = match kind {
        Kind::Meeting => vec![
            match &when {
                Some(w) => format!("{} works for me.", capital(w)),
                None => "Sounds good. When works for you?".to_owned(),
            },
            "Can we do another day?".to_owned(),
            "Sorry, I can't make it.".to_owned(),
        ],
        Kind::Request => vec![
            "On it.".to_owned(),
            match &when {
                Some(w) => format!("I'll have it done by {w}."),
                None => "I'll get it to you by tomorrow.".to_owned(),
            },
            "Sorry, I can't this time.".to_owned(),
        ],
        Kind::Question => vec![
            "Yes.".to_owned(),
            "No.".to_owned(),
            "Let me check and get back to you.".to_owned(),
        ],
        Kind::Thanks => vec!["You're welcome!".to_owned(), "Anytime.".to_owned()],
        Kind::Note => {
            vec!["Got it, thanks.".to_owned(), "Okay.".to_owned(), "Will do.".to_owned()]
        }
    };
    let (task, due) = if kind == Kind::Request {
        asked_for(text, now, utc_offset_minutes)
    } else {
        (None, None)
    };
    let starts = if kind == Kind::Meeting { planned } else { None };
    Some(Replies { kind, choices, when, to_do: kind == Kind::Request, task, due, starts })
}

/// What a request asks for, as a line for the list, and when by: the
/// asking words, the time and the question mark taken out, *send me* turned
/// into *send*. `(None, None)` when nothing is left.
fn asked_for(
    text: &str,
    now: Now,
    utc_offset_minutes: i16,
) -> (Option<String>, Option<Timestamp>) {
    // The first sentence that asks, not the greeting before it.
    let sentence = text
        .split(['.', '!', '\n'])
        .map(str::trim)
        .find(|s| {
            let lower = s.to_lowercase();
            ASKING.iter().any(|a| lower.contains(a))
        })
        .unwrap_or(text);
    let mut rest = sentence.trim().trim_end_matches(['?', '.', '!']).trim().to_owned();
    let lower = rest.to_lowercase();
    if let Some((at, len)) = ASKING.iter().find_map(|a| lower.find(a).map(|i| (i, a.len()))) {
        rest = rest[at + len..].trim().trim_start_matches(',').trim().to_owned();
    }
    let lower = rest.to_lowercase();
    for tail in [" for me", " please", " pls"] {
        if lower.ends_with(tail) {
            rest.truncate(rest.len() - tail.len());
        }
    }
    if rest.to_lowercase().starts_with("send me ") {
        rest = format!("send {}", &rest["send me ".len()..]);
    }
    let read = intentions::read(&rest, now.instant(), utc_offset_minutes);
    let due = read.as_ref().and_then(intentions::Intention::due);
    let title = read.map_or(rest, |i| i.title);
    let title = title.trim();
    if title.chars().count() < 3 {
        return (None, due);
    }
    (Some(capital(title)), due)
}

fn capital(s: &str) -> String {
    let mut c = s.chars();
    match c.next() {
        Some(first) => first.to_uppercase().collect::<String>() + c.as_str(),
        None => String::new(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::time::Timestamp;

    fn noon() -> Now {
        Now::at(Timestamp::from_millis(1_793_775_600_000))
    }

    #[test]
    fn a_meeting_at_a_time_is_answered_with_that_time() {
        let r = read("Free for coffee tomorrow at 4?", noon(), 330).unwrap();
        assert_eq!(r.kind, Kind::Meeting);
        assert_eq!(r.choices[0], "Tomorrow at 4 works for me.");
        assert_eq!(r.when.as_deref(), Some("tomorrow at 4"));
        assert_eq!(r.choices.len(), 3);
        // Tomorrow, Thursday 5 November, at 4 pm IST.
        assert_eq!(r.starts.map(|t| t.as_millis()), Some(1_793_874_600_000));
    }

    #[test]
    fn a_request_offers_the_list_and_a_question_offers_yes_and_no() {
        let r = read("Can you send me the lab report by Friday?", noon(), 330).unwrap();
        assert_eq!(r.kind, Kind::Request);
        assert!(r.to_do);
        assert_eq!(r.choices[1], "I'll have it done by Friday.");
        assert_eq!(r.task.as_deref(), Some("Send the lab report"));
        assert!(r.due.is_some(), "Friday is when it is wanted by");
        let polite =
            read("Hi! Could you please share the slides for me?", noon(), 330).unwrap();
        assert_eq!(polite.task.as_deref(), Some("Share the slides"));
        assert_eq!(polite.due, None);
        let q = read("Did the class get moved?", noon(), 330).unwrap();
        assert_eq!(q.kind, Kind::Question);
        assert_eq!(q.choices[..2], ["Yes.".to_owned(), "No.".to_owned()]);
        assert!(read(" ", noon(), 330).is_none());
    }
}
