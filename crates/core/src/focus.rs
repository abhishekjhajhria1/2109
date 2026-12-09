//! Focus time at work (plan `2026-12-08-goldmine` step 2).
//!
//! 68% of office workers say they lack uninterrupted time to focus, and the
//! average one is interrupted every two minutes (Microsoft Work Trend
//! Index 2023 and 2025, `docs/memory/research/2026-12-08-goldmine-needs.md`).
//! So *"Focus on the deck for 2 hours"*, said to + Ask, is offered as the
//! deck held in the longest free stretch left today inside the reader's
//! work hours - or, on a day without work, before bed.
//!
//! Two halves, as in `about.rs`: [`read`] decides whether the words ask for
//! focus time and for what, knowing no facts; [`hold`] finds the stretch in
//! a day's plan. `Session::focus` gathers the plan and writes the offer.
//!
//! **What never moves:** a meeting from the calendar, a class, the gym,
//! and anything the reader chose a time for. What the planner merely
//! suggested - review, a lesson, a task with no time of its own - gives
//! way, as it gives way to anything the reader chooses. Nothing is written
//! until the reader taps: the offer carries a task with a planned time, the
//! same op a time chosen on the task's sheet writes.

use crate::day::{BlockKind, Plan};
use crate::time::{Now, Timestamp};

const MINUTE: i64 = 60_000;
const DAY: i64 = 86_400_000;

/// The shortest stretch worth offering. Under half an hour the day has no
/// room to focus in, and saying so beats holding a scrap.
pub const SHORTEST: i64 = 30;

/// How long a focus block is when no length was said: two hours, or the
/// whole stretch when it is shorter.
pub const UNSAID: i64 = 120;

/// What was asked for.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Asked {
    /// What to focus on, as said, with a capital: *The deck*.
    pub what: String,
    /// How long, in minutes, when a length was said.
    pub minutes: Option<i64>,
}

/// Words that may come before the ask: *I need to focus on...*.
const BEFORE: &[&str] = &[
    "i need to ",
    "i want to ",
    "i have to ",
    "need to ",
    "want to ",
    "let me ",
    "help me ",
    "please ",
    "can you ",
    "time to ",
    "i'll ",
    "i will ",
];

/// Reads `text` as a request for focus time, or `None`. It opens with
/// *focus*, *deep work*, or *block* or *hold* with a length or the word
/// *time*. A day or a clock time said in it makes it a plain reminder for
/// that time instead (*focus on the deck at 3*), which Ask's reading takes.
pub fn read(text: &str) -> Option<Asked> {
    let text = text.split_whitespace().collect::<Vec<_>>().join(" ");
    if text.contains('?') {
        return None;
    }
    let lower = text.to_lowercase();
    // Byte offsets into `text` follow `lower`'s; anything whose length
    // lowercasing changes is left alone.
    if lower.len() != text.len() {
        return None;
    }
    let mut at = 0;
    while let Some(before) = BEFORE.iter().find(|b| lower[at..].starts_with(*b)) {
        at += before.len();
    }
    let (opener, needs_length) = [
        ("focus time", false),
        ("focus", false),
        ("deep work", false),
        ("block out", true),
        ("block", true),
        ("hold", true),
    ]
    .into_iter()
    .find(|(opener, _)| {
        lower[at..].starts_with(opener) && lower[at + opener.len()..].starts_with([' ', ':'])
    })?;
    at += opener.len();
    let dates = crate::dates::read_line(&text[at..]);
    if !dates.dates.is_empty() || !dates.times.is_empty() {
        return None;
    }
    let words: Vec<String> = lower[at..]
        .split(|c: char| c.is_whitespace() || c == ':')
        .filter(|w| !w.is_empty())
        .map(str::to_owned)
        .collect();
    // *Focus mode on* is a switch, not something to focus on.
    if words.first().is_some_and(|w| w == "mode") {
        return None;
    }
    let minutes = crate::deed::minutes_in(&words).map(i64::from);
    let said_time = words.iter().any(|w| w == "time");
    if needs_length && minutes.is_none() && !said_time {
        return None;
    }
    // The title: what is left once the length and the joining words go.
    let typed: Vec<&str> = text[at..]
        .split(|c: char| c.is_whitespace() || c == ':')
        .filter(|w| !w.is_empty())
        .collect();
    let mut keep = vec![true; typed.len()];
    for (i, word) in words.iter().enumerate() {
        let unit = |w: Option<&String>| {
            w.is_some_and(|w| {
                matches!(
                    w.as_str(),
                    "min"
                        | "mins"
                        | "minute"
                        | "minutes"
                        | "h"
                        | "hr"
                        | "hrs"
                        | "hour"
                        | "hours"
                )
            })
        };
        let number = word.parse::<u32>().is_ok() || matches!(word.as_str(), "a" | "an" | "one");
        if (number && unit(words.get(i + 1))) || crate::deed::duration_glued(word).is_some() {
            keep[i] = false;
            if number {
                keep[i + 1] = false;
            }
        }
        if word == "half"
            && words.get(i + 1).is_some_and(|w| w == "an")
            && unit(words.get(i + 2))
        {
            keep[i..i + 3].iter_mut().for_each(|k| *k = false);
        }
    }
    let mut left: Vec<&str> =
        typed.iter().zip(&keep).filter(|(_, keep)| **keep).map(|(w, _)| *w).collect();
    const JOINING: &[&str] = &["time", "out", "on", "for", "to", "some", "of", "-", "today"];
    while left.first().is_some_and(|w| JOINING.contains(&w.to_lowercase().as_str())) {
        left.remove(0);
    }
    while left.last().is_some_and(|w| JOINING.contains(&w.to_lowercase().as_str())) {
        left.pop();
    }
    let what = left.join(" ");
    let what = what.trim_matches(|c: char| c == '.' || c == ',' || c == '!');
    let mut chars = what.chars();
    let what: String = chars.next()?.to_uppercase().chain(chars).collect();
    Some(Asked { what, minutes })
}

/// A stretch held for focus.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Held {
    /// When it starts.
    pub starts: Timestamp,
    /// How long, in minutes.
    pub minutes: i64,
    /// Whether it is inside work hours.
    pub at_work: bool,
    /// Whether the length asked for did not fit, so the stretch is shorter.
    pub shorter: bool,
}

/// The longest free stretch left today for focus, in `plan`: inside its
/// work hours when the day has any, else from now until bed. Starts on a
/// five-minute mark. `None` when nothing of at least [`SHORTEST`] minutes
/// is left.
pub fn hold(plan: &Plan, asked: &Asked, now: Now, utc_offset_minutes: i16) -> Option<Held> {
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let now_ms = now.instant().as_millis();
    let midnight = (now_ms + offset).div_euclid(DAY) * DAY - offset;
    let at_work = !plan.work_hours.is_empty();
    let windows: Vec<(i64, i64)> = if at_work {
        plan.work_hours
            .iter()
            .map(|w| (w.starts.as_millis().max(now_ms), w.ends.as_millis()))
            .collect()
    } else {
        vec![(now_ms, midnight + plan.bed * MINUTE)]
    };
    let mut taken: Vec<(i64, i64)> = plan
        .blocks
        .iter()
        .filter(|b| {
            b.chosen
                || matches!(b.kind, BlockKind::Busy | BlockKind::Class | BlockKind::Exercise)
        })
        .map(|b| (b.starts.as_millis(), b.ends().as_millis()))
        .collect();
    taken.sort_unstable();
    let mut best: Option<(i64, i64)> = None;
    for (from, until) in windows {
        // Start on the next five-minute mark, so a block reads 2:35, not 2:33.
        let mut cursor =
            (from + offset + 5 * MINUTE - 1).div_euclid(5 * MINUTE) * 5 * MINUTE - offset;
        let mut gaps: Vec<(i64, i64)> = Vec::new();
        for &(starts, ends) in &taken {
            if ends <= cursor || starts >= until {
                continue;
            }
            if starts > cursor {
                gaps.push((cursor, starts));
            }
            cursor = cursor.max(ends);
        }
        if until > cursor {
            gaps.push((cursor, until));
        }
        for gap in gaps {
            if best.map_or(true, |b| gap.1 - gap.0 > b.1 - b.0) {
                best = Some(gap);
            }
        }
    }
    let (starts, until) = best?;
    let room = (until - starts) / MINUTE;
    if room < SHORTEST {
        return None;
    }
    let wanted = asked.minutes.unwrap_or(UNSAID);
    Some(Held {
        starts: Timestamp::from_millis(starts),
        minutes: wanted.min(room),
        at_work,
        shorter: asked.minutes.is_some_and(|m| m > room),
    })
}

/// The offer's question: *Hold 2:00 pm to 4:00 pm for the deck?*, and when
/// the length asked for does not fit, what does.
pub fn said(asked: &Asked, held: &Held, utc_offset_minutes: i16) -> String {
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let local = |at: i64| (at + offset).rem_euclid(DAY) / MINUTE;
    let from = held.starts.as_millis();
    let until = from + held.minutes * MINUTE;
    let what = lower_first(&asked.what);
    let span =
        format!("{} to {}", crate::life::clock(local(from)), crate::life::clock(local(until)));
    if held.shorter {
        let room = minutes_said(held.minutes);
        let place = if held.at_work { "in your work hours" } else { "before bed" };
        format!(
            "The longest free stretch left {place} today is {room}. Hold {span} for {what}?"
        )
    } else {
        format!("Hold {span} for {what}?")
    }
}

/// *1 hour 15 min*, *45 min*, *2 hours*.
fn minutes_said(minutes: i64) -> String {
    match (minutes / 60, minutes % 60) {
        (0, m) => format!("{m} min"),
        (1, 0) => "1 hour".to_owned(),
        (h, 0) => format!("{h} hours"),
        (1, m) => format!("1 hour {m} min"),
        (h, m) => format!("{h} hours {m} min"),
    }
}

/// The title as it sits in a sentence: *the deck*, but *Kabir's PR* and
/// *Q3 numbers* keep their capitals.
fn lower_first(what: &str) -> String {
    let first_word = what.split_whitespace().next().unwrap_or_default();
    let common = first_word.chars().skip(1).all(|c| c.is_lowercase() || !c.is_alphabetic())
        && !first_word.contains('\'')
        && first_word.chars().next().is_some_and(char::is_alphabetic)
        && matches!(
            first_word.to_lowercase().as_str(),
            "the" | "a" | "an" | "my" | "our" | "this" | "that" | "writing" | "reading"
        );
    if common {
        let mut chars = what.chars();
        chars.next().map(|c| c.to_lowercase().chain(chars).collect()).unwrap_or_default()
    } else {
        what.to_owned()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn asked(text: &str) -> Option<(String, Option<i64>)> {
        read(text).map(|a| (a.what, a.minutes))
    }

    #[test]
    fn focus_is_asked_for_in_the_ways_people_say_it() {
        for (text, what, minutes) in [
            ("Focus on the deck for 2 hours", "The deck", Some(120)),
            ("focus on the deck", "The deck", None),
            ("I need to focus on Kabir's PR for 90 min", "Kabir's PR", Some(90)),
            ("deep work: Q3 numbers", "Q3 numbers", None),
            ("block 2 hours for the report", "The report", Some(120)),
            ("block out time for writing", "Writing", None),
            ("hold an hour for the budget", "The budget", Some(60)),
            ("focus time for the pitch, half an hour", "The pitch", Some(30)),
            ("focus for 45min on slides", "Slides", Some(45)),
        ] {
            assert_eq!(asked(text), Some((what.to_owned(), minutes)), "{text}");
        }
    }

    #[test]
    fn what_is_not_a_request_for_focus_reads_as_nothing() {
        for text in [
            "block Rahul on WhatsApp",
            "hold the door",
            "focus",
            "focus on the deck at 3 pm",
            "focus on the deck tomorrow",
            "how do I focus on the deck?",
            "I can't focus",
            "focused all morning",
            "focus mode on",
            "turn on focus mode",
        ] {
            assert_eq!(asked(text), None, "{text}");
        }
    }

    #[test]
    fn the_title_sits_in_the_sentence_with_its_own_capitals() {
        assert_eq!(lower_first("The deck"), "the deck");
        assert_eq!(lower_first("Kabir's PR"), "Kabir's PR");
        assert_eq!(lower_first("Q3 numbers"), "Q3 numbers");
        assert_eq!(lower_first("Slides"), "Slides");
        assert_eq!(minutes_said(75), "1 hour 15 min");
        assert_eq!(minutes_said(45), "45 min");
        assert_eq!(minutes_said(120), "2 hours");
    }
}
