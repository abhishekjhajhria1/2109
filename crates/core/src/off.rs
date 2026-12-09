//! A day off on one date (ADR-0203): a holiday, a day of leave, a college
//! closed for a festival. Said to Ask - *"I'm off tomorrow"*, *"holiday on
//! Friday"*, *"kal chhutti hai"* - and offered for a tap as `DayOffSet`.
//! On that date the timetable's readers skip work hours and classes, and
//! no study is placed (`life::work_stretches`, `life::classes_on`).
//!
//! The words are read against a closed list: every word left once the date
//! is taken out must be one a day off is said with, so *"apply for leave on
//! Monday"* and *"Priya is off tomorrow"* stay with the rest of Ask.

use crate::butler::local_day;
use crate::time::Now;

/// Words that say the day is off. One must be there.
const OFF: &[&str] = &["off", "holiday", "leave", "chhutti", "closed", "vacation", "offday"];

/// Words a day off is said around, besides the date and [`OFF`]: who, the
/// place that is closed, and the small words between. A festival's name may
/// stand beside *holiday*.
const AROUND: &[&str] = &[
    "i",
    "im",
    "i'm",
    "am",
    "we",
    "were",
    "we're",
    "are",
    "will",
    "be",
    "is",
    "its",
    "it's",
    "it",
    "on",
    "a",
    "an",
    "the",
    "day",
    "full",
    "whole",
    "taking",
    "take",
    "took",
    "have",
    "got",
    "hai",
    "h",
    "kal",
    "aaj",
    "my",
    "our",
    "college",
    "office",
    "school",
    "work",
    "uni",
    "university",
    "class",
    "classes",
    "lectures",
    "no",
    "public",
    "national",
    "festival",
    "bank",
    "diwali",
    "holi",
    "christmas",
    "eid",
    "pongal",
    "onam",
    "dussehra",
    "navratri",
    "ganesh",
    "chaturthi",
    "republic",
    "independence",
    "gandhi",
    "jayanti",
    "new",
    "year",
    "years",
    "year's",
    "today",
    "tomorrow",
    "for",
    "me",
    "too",
];

/// Words that make it weekly, which the reader's rules hold (ADR-0183):
/// *"Saturdays off"*, *"every Friday off"*, *"keep Sunday free"*.
const WEEKLY: &[&str] = &[
    "every",
    "each",
    "weekly",
    "always",
    "keep",
    "mondays",
    "tuesdays",
    "wednesdays",
    "thursdays",
    "fridays",
    "saturdays",
    "sundays",
];

/// The local day a day off is said for, or `None` when the words are not
/// one. Today or later only: a day off in the past changes nothing.
pub fn heard(text: &str, now: Now, utc_offset_minutes: i16) -> Option<i64> {
    if text.contains('?') || crate::intentions::is_marked(text) {
        return None;
    }
    let lower = text.to_lowercase().replace('\u{2019}', "'");
    let all: Vec<&str> = lower
        .split(|c: char| c.is_whitespace() || matches!(c, ',' | '.' | '!' | ':'))
        .filter(|w| !w.is_empty())
        .collect();
    if all.iter().any(|w| WEEKLY.contains(w)) {
        return None;
    }
    let today = local_day(now.instant(), utc_offset_minutes);
    let read = crate::intentions::read(text, now.instant(), utc_offset_minutes);
    let day = match read.as_ref().and_then(|read| read.day) {
        // A time said with it is no whole day off: *"off at 6"*.
        Some(_) if read.as_ref().is_some_and(|read| read.minutes.is_some()) => return None,
        Some(day) => day,
        None if all.contains(&"kal") => today + 1,
        None if all.contains(&"aaj") => today,
        None => return None,
    };
    if day < today {
        return None;
    }
    let title = read.map(|read| read.title.to_lowercase()).unwrap_or(lower.clone());
    let left: Vec<&str> = title
        .split(|c: char| c.is_whitespace() || matches!(c, ',' | '.' | '!' | ':'))
        .filter(|w| !w.is_empty())
        .collect();
    let off = left.iter().any(|w| OFF.contains(w))
        || (left.contains(&"no")
            && left
                .iter()
                .any(|w| matches!(*w, "college" | "office" | "school" | "work" | "classes")));
    (off && left.iter().all(|w| OFF.contains(w) || AROUND.contains(w))).then_some(day)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::time::Timestamp;

    const IST: i16 = 330;
    /// Friday 6 November 2026, about 10:00 IST.
    const NOW: i64 = 1_793_939_400_000;

    fn days_on(text: &str) -> Option<i64> {
        let now = Now::at(Timestamp::from_millis(NOW));
        heard(text, now, IST).map(|day| day - local_day(now.instant(), IST))
    }

    #[test]
    fn a_day_off_said_once_is_that_one_date() {
        for (text, days) in [
            ("I'm off tomorrow", 1),
            ("off today", 0),
            ("holiday on Monday", 3),
            ("Diwali holiday on Monday", 3),
            ("taking leave on 12 Nov", 6),
            ("I'm on leave tomorrow", 1),
            ("college is closed on Monday", 3),
            ("no college tomorrow", 1),
            ("no classes on Monday", 3),
            ("kal chhutti hai", 1),
            ("office closed tomorrow", 1),
        ] {
            assert_eq!(days_on(text), Some(days), "{text:?}");
        }
    }

    #[test]
    fn what_is_not_the_reader_off_on_a_date_is_left_alone() {
        for text in [
            "Saturdays off",
            "every Friday off",
            "keep Sunday free",
            "apply for leave on Monday",
            "remind me to ask for leave tomorrow",
            "Priya is off tomorrow",
            "is college closed tomorrow?",
            "the shop is closed on Monday",
            "off at 6 tomorrow",
            "I'm off",
            "holiday on 2 Nov",
            "send the leave form tomorrow",
        ] {
            assert_eq!(days_on(text), None, "{text:?}");
        }
    }
}
