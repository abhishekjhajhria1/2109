//! The reader's own rules for their days (ADR-0183, plan M54).
//!
//! *"Never study after 11"*, *"no study before 9"*, *"keep Sundays free"*,
//! *"bring anything about the Infosys drive to Today"* - said once, in Ask,
//! and followed every day after, offline, until the reader takes them away.
//!
//! This module reads the words into a [`Rule`] and says the rule back in
//! plain words. It knows no facts: the planner applies a rule to the day
//! (`crate::day`), and the session finds what a watch rule brings to Today.
//! A rule is offered for a tap and written as `RuleSet` only on it (rule 4).

use crate::about::words_of;
use crate::op::{Rule, Weekday};

/// The longest a watch rule's words may be: a name, not a paragraph.
const WATCH_WORDS: usize = 60;

/// Words that say the rule is about studying.
const STUDY: &[&str] = &[
    "study", "studying", "studies", "revise", "revising", "revision", "padhai", "padhna",
    "padhunga", "work", "working",
];

/// Words that say "not" or "never".
const NOT: &[&str] = &["never", "no", "dont", "don't", "not", "stop", "nahi", "mat"];

const DAYS: &[(&str, Weekday)] = &[
    ("monday", Weekday::Mon),
    ("mondays", Weekday::Mon),
    ("tuesday", Weekday::Tue),
    ("tuesdays", Weekday::Tue),
    ("wednesday", Weekday::Wed),
    ("wednesdays", Weekday::Wed),
    ("thursday", Weekday::Thu),
    ("thursdays", Weekday::Thu),
    ("friday", Weekday::Fri),
    ("fridays", Weekday::Fri),
    ("saturday", Weekday::Sat),
    ("saturdays", Weekday::Sat),
    ("sunday", Weekday::Sun),
    ("sundays", Weekday::Sun),
];

/// Reads `text` as a rule for the reader's days, or `None`.
pub fn read(text: &str) -> Option<Rule> {
    if text.trim_end().ends_with('?') {
        return None;
    }
    let words = words_of(text);
    if words.is_empty() || words.len() > 16 {
        return None;
    }
    let has = |w: &str| words.iter().any(|x| x == w);
    let any = |list: &[&str]| words.iter().any(|x| list.contains(&x.as_str()));

    // A watch list: "bring anything about X to Today", "watch for X",
    // "keep an eye on X".
    if let Some(watch) = watch(text) {
        return clean(&Rule::Watch { words: watch });
    }

    let studying = any(STUDY);
    let negated = any(NOT);

    // A day kept free: "keep Sundays free", "Sundays off", "no study on
    // Saturday", "sunday ko chhutti".
    //
    // Only what is said weekly (ADR-0203): a plural weekday, *every* or
    // *keep*, a study rule, or *"sunday ko chhutti"*. *"Holiday on Friday"*
    // is one Friday, which `off::heard` offers as a day off on that date.
    if let Some((name, day)) = DAYS.iter().find(|(name, _)| has(name)).map(|(n, d)| (*n, *d)) {
        let study_rule = negated && studying;
        let free = any(&["free", "off", "chhutti", "rest", "holiday"]) || study_rule;
        let weekly = name.ends_with('s')
            || any(&["every", "each", "weekly", "always", "keep", "ko"])
            || study_rule;
        if free && weekly {
            return Some(Rule::DayOff { day });
        }
    }

    // A time: "never study after 11", "no studying before 9 am",
    // "11 baje ke baad padhai nahi".
    if studying && negated {
        let after = any(&["after", "past", "baad"]);
        let before = any(&["before", "pehle"]);
        if after != before {
            let minute = time_in(&words, after)?;
            return Some(if after {
                Rule::NoStudyAfter { minute }
            } else {
                Rule::NoStudyBefore { minute }
            });
        }
    }
    None
}

/// The words a watch rule watches for, in the reader's own spelling.
fn watch(text: &str) -> Option<String> {
    let lower = text.to_lowercase();
    const OPENERS: &[&str] = &[
        "bring anything about ",
        "bring everything about ",
        "show me anything about ",
        "show anything about ",
        "watch for ",
        "keep an eye on ",
        "keep an eye out for ",
        "tell me about anything on ",
        "track anything about ",
    ];
    let start = OPENERS.iter().find_map(|o| lower.find(o).map(|at| at + o.len()))?;
    let mut rest = &text[start..];
    for end in [" to today", " on today", " to my today", " in today", " for me"] {
        if let Some(at) = rest.to_lowercase().find(end) {
            rest = &rest[..at];
        }
    }
    let rest = rest.trim().trim_end_matches(['.', '!']).trim();
    let rest = rest.strip_prefix("the ").unwrap_or(rest);
    (!rest.is_empty()).then(|| rest.to_owned())
}

/// The clock time in `words`: `11`, `11 pm`, `10:30`, `9am`. A bare hour
/// after *after* is in the evening up to 11 - nobody means "never study
/// after 11 in the morning" - and a bare hour after *before* is the morning.
fn time_in(words: &[String], after: bool) -> Option<u16> {
    for (i, w) in words.iter().enumerate() {
        let (clock, glued) = split_clock(w)?;
        let Some((h, m)) = clock else { continue };
        let half = glued.or_else(|| {
            words.get(i + 1).and_then(|n| match n.as_str() {
                "am" | "subah" => Some(false),
                "pm" | "raat" | "shaam" => Some(true),
                _ => None,
            })
        });
        // "raat 11 baje" says the half before the hour.
        let half = half.or_else(|| {
            i.checked_sub(1).and_then(|p| match words[p].as_str() {
                "raat" | "shaam" => Some(true),
                "subah" => Some(false),
                _ => None,
            })
        });
        let h = match (h, half) {
            (12, Some(false)) => 0,
            (h, Some(true)) if h < 12 => h + 12,
            (h, None) if after && (1..=11).contains(&h) => h + 12,
            (h, _) => h,
        };
        if h < 24 && m < 60 {
            return Some(h * 60 + m);
        }
    }
    None
}

/// `11` -> (11, 0), `10:30` -> (10, 30), `9am` -> (9, 0) with the half
/// said. `(None, _)` for a word that is not a clock time.
#[allow(clippy::type_complexity)]
fn split_clock(word: &str) -> Option<(Option<(u16, u16)>, Option<bool>)> {
    let (body, half) = if let Some(b) = word.strip_suffix("am") {
        (b, Some(false))
    } else if let Some(b) = word.strip_suffix("pm") {
        (b, Some(true))
    } else {
        (word, None)
    };
    if body.is_empty() || !body.chars().all(|c| c.is_ascii_digit() || c == ':') {
        return Some((None, None));
    }
    let mut parts = body.splitn(2, ':');
    let h: u16 = parts.next()?.parse().ok()?;
    let m: u16 = parts.next().map_or(Some(0), |m| m.parse().ok())?;
    Some((Some((h, m)), half))
}

/// A rule as the core keeps it, or `None` for one that is not a rule: a
/// time past midnight, words for nothing. Applied when a rule is read and
/// again when one is folded from the log.
pub fn clean(rule: &Rule) -> Option<Rule> {
    match rule {
        Rule::NoStudyAfter { minute } | Rule::NoStudyBefore { minute }
            if *minute >= 24 * 60 =>
        {
            None
        }
        Rule::Watch { words } => {
            let line: String = words.split_whitespace().collect::<Vec<_>>().join(" ");
            let line: String = line.chars().take(WATCH_WORDS).collect();
            (!words_of(&line).is_empty()).then_some(Rule::Watch { words: line })
        }
        other => Some(other.clone()),
    }
}

/// The rule in plain words: *No study after 11:00 pm.*
pub fn said(rule: &Rule) -> String {
    let clock = |m: u16| crate::life::clock(i64::from(m));
    match rule {
        Rule::NoStudyAfter { minute } => format!("No study after {}.", clock(*minute)),
        Rule::NoStudyBefore { minute } => format!("No study before {}.", clock(*minute)),
        Rule::DayOff { day } => {
            format!("{}s kept free of study.", crate::butler::weekday_name(weekday_index(*day)))
        }
        Rule::Watch { words } => format!("Anything you keep about {words} comes to Today."),
    }
}

/// Monday as 0, as `crate::butler` counts.
pub fn weekday_index(day: Weekday) -> usize {
    match day {
        Weekday::Mon => 0,
        Weekday::Tue => 1,
        Weekday::Wed => 2,
        Weekday::Thu => 3,
        Weekday::Fri => 4,
        Weekday::Sat => 5,
        Weekday::Sun => 6,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_rule_is_read_from_the_way_a_student_says_it() {
        assert_eq!(read("never study after 11"), Some(Rule::NoStudyAfter { minute: 23 * 60 }));
        assert_eq!(
            read("No studying after 10:30 pm"),
            Some(Rule::NoStudyAfter { minute: 22 * 60 + 30 })
        );
        assert_eq!(
            read("don't let me study past 9"),
            Some(Rule::NoStudyAfter { minute: 21 * 60 })
        );
        assert_eq!(read("no study before 9 am"), Some(Rule::NoStudyBefore { minute: 9 * 60 }));
        assert_eq!(read("never revise before 7"), Some(Rule::NoStudyBefore { minute: 7 * 60 }));
        assert_eq!(read("keep Sundays free"), Some(Rule::DayOff { day: Weekday::Sun }));
        assert_eq!(read("Saturdays off"), Some(Rule::DayOff { day: Weekday::Sat }));
        assert_eq!(read("no study on friday"), Some(Rule::DayOff { day: Weekday::Fri }));
        assert_eq!(read("sunday ko chhutti"), Some(Rule::DayOff { day: Weekday::Sun }));
        assert_eq!(read("every Friday off"), Some(Rule::DayOff { day: Weekday::Fri }));
        assert_eq!(read("keep Sunday free"), Some(Rule::DayOff { day: Weekday::Sun }));
        // One Friday is a day off on that date (ADR-0203), not every Friday.
        assert_eq!(read("holiday on Friday"), None);
        assert_eq!(read("I'm off on Monday"), None);
        assert_eq!(
            read("raat 11 baje ke baad padhai nahi"),
            Some(Rule::NoStudyAfter { minute: 23 * 60 })
        );
        assert_eq!(
            read("bring anything about the Infosys drive to Today"),
            Some(Rule::Watch { words: "Infosys drive".to_owned() })
        );
        assert_eq!(
            read("watch for GATE results"),
            Some(Rule::Watch { words: "GATE results".to_owned() })
        );
        assert_eq!(
            read("keep an eye on the hostel fee."),
            Some(Rule::Watch { words: "hostel fee".to_owned() })
        );
    }

    #[test]
    fn a_question_a_plain_sentence_or_a_nonsense_time_is_no_rule() {
        for text in [
            "can I study after 11?",
            "studied after 11 yesterday",
            "I love Sundays",
            "never study after 25",
            "remind me to study at 9",
            "gym done",
            "",
            "watch for ",
        ] {
            assert_eq!(read(text), None, "{text}");
        }
    }

    #[test]
    fn a_rule_is_said_back_plainly() {
        assert_eq!(said(&Rule::NoStudyAfter { minute: 23 * 60 }), "No study after 11:00 pm.");
        assert_eq!(said(&Rule::NoStudyBefore { minute: 9 * 60 }), "No study before 9:00 am.");
        assert_eq!(said(&Rule::DayOff { day: Weekday::Sun }), "Sundays kept free of study.");
        assert_eq!(
            said(&Rule::Watch { words: "Infosys drive".to_owned() }),
            "Anything you keep about Infosys drive comes to Today."
        );
    }

    #[test]
    fn a_rule_from_the_log_is_cleaned_again() {
        assert_eq!(clean(&Rule::NoStudyAfter { minute: 2000 }), None);
        assert_eq!(clean(&Rule::Watch { words: "  ".to_owned() }), None);
        assert_eq!(
            clean(&Rule::Watch { words: format!("a {}", "b".repeat(100)) }).map(|r| match r {
                Rule::Watch { words } => words.chars().count(),
                _ => 0,
            }),
            Some(WATCH_WORDS)
        );
    }
}
