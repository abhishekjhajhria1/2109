//! The next three months, arriving by themselves (ADR-0146, plan step M38).
//!
//! Anyone's quarter is already written down somewhere: the calendar file a
//! college portal or a work calendar exports (Moodle, Canvas, Outlook or
//! Google: the reader's own iCal, never scraped), a group's chat exported
//! from WhatsApp (a class group, a team, a coaching batch), or a timetable
//! typed, pasted or read from a photo on the phone: a college's, a school's,
//! a shift rota. This reads any of them and answers a [`Draft`]: what happens
//! every week, and the dated things in the next three months.
//!
//! **What happens every week is a class or not.** A class keeps attendance
//! and asks *were you there?* when it ends; anything else done every week - a
//! shift, a standup, coaching, team practice - is only planned around. The
//! draft guesses which from the words and where they came from
//! ([`WeeklyDraft::kind`]); the reader changes it before keeping.
//!
//! **A draft, never the log.** Nothing here is written: the reader sees the
//! draft, takes out what is wrong, and only *Keep* writes the ordinary
//! `CourseSet` and `TaskSet` ops. A chat's senders are never kept - only what
//! a message said and when (a fact about somebody else does not belong in a
//! log that lasts forever; ADR-0100 §7's reason).
//!
//! # Rules, not a model
//!
//! Like `crate::dates`, it reads English and the forms below, and prefers
//! missing a weekly thing to inventing one: the reader can add a missing one
//! in two taps, and an invented one costs them a correction every week.

use std::collections::BTreeMap;

use crate::butler::{local_day, local_instant};
use crate::dates::civil_day;
use crate::op::{ClassSlot, CourseKind, Weekday};
use crate::time::{Now, Timestamp};

const DAY_MS: i64 = 86_400_000;
const MINUTE_MS: i64 = 60_000;

/// How far ahead a date is still worth bringing in, in days: a quarter,
/// thirteen weeks and a day.
pub const AHEAD_DAYS: i64 = 92;

/// At most this many dated things from one file.
pub const MOST_TASKS: usize = 60;

/// At most this many weekly things from one file.
pub const MOST_WEEKLY: usize = 20;

/// The same event at the same weekday and time this many times is a class,
/// even when the file spelled out every week instead of saying *weekly*.
pub const REPEATS_FOR_CLASS: usize = 3;

/// A class shorter than this, or longer, is a misreading, in minutes.
const SHORTEST_CLASS: u16 = 15;
const LONGEST_CLASS: u16 = 300;

/// The longest name kept.
const LONGEST: usize = 60;

/// What the text was.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Source {
    /// A calendar file (`.ics`).
    Calendar,
    /// A chat exported from WhatsApp.
    Chat,
    /// A timetable or a rota, typed, pasted or read from a photo.
    Timetable,
}

/// What was found, for the reader to look over before anything is kept.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Draft {
    /// What the text was.
    pub source: Source,
    /// What happens every week, each with its times.
    pub weekly: Vec<WeeklyDraft>,
    /// Dated things to do, soonest first.
    pub tasks: Vec<TaskDraft>,
    /// One line about what was found, or how to type it when nothing was.
    pub said: String,
}

/// One thing found that happens every week.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct WeeklyDraft {
    /// Its name, as written.
    pub name: String,
    /// When it is in a week.
    pub slots: Vec<ClassSlot>,
    /// The guess: a class, whose attendance is kept, or something else done
    /// every week. The reader has the last word.
    pub kind: CourseKind,
}

/// One dated thing found.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct TaskDraft {
    /// What it is.
    pub title: String,
    /// When it is due or happens.
    pub due: Timestamp,
    /// Whether a time of day was given.
    pub timed: bool,
    /// The words that said it.
    pub said: String,
}

/// Reads a calendar file, a chat export or a timetable.
pub fn read(text: &str, now: Now, utc_offset_minutes: i16) -> Draft {
    let draft = if text.contains("BEGIN:VCALENDAR") || text.contains("BEGIN:VEVENT") {
        calendar(text, now, utc_offset_minutes)
    } else {
        let messages = chat(text, utc_offset_minutes);
        if messages.len() >= 2 {
            chat_draft(&messages, now, utc_offset_minutes)
        } else {
            timetable(text)
        }
    };
    finish(draft)
}

fn finish(mut draft: Draft) -> Draft {
    draft.weekly.truncate(MOST_WEEKLY);
    draft.tasks.sort_by(|a, b| a.due.cmp(&b.due).then_with(|| a.title.cmp(&b.title)));
    draft.tasks.dedup_by(|a, b| {
        a.title.to_lowercase() == b.title.to_lowercase()
            && a.due.as_millis().div_euclid(DAY_MS) == b.due.as_millis().div_euclid(DAY_MS)
    });
    draft.tasks.truncate(MOST_TASKS);
    let weekly = draft.weekly.len();
    let classes = draft.weekly.iter().filter(|w| w.kind.is_class()).count();
    let times: usize = draft.weekly.iter().map(|w| w.slots.len()).sum();
    let dates = draft.tasks.len();
    draft.said = match (weekly, dates) {
        (0, 0) => match draft.source {
            Source::Timetable => "Nothing here reads as a timetable yet. One thing a line \
                                  works every time: Mon 9:00-10:00 Physics."
                .to_owned(),
            Source::Chat => "No dates in the next three months in this chat.".to_owned(),
            Source::Calendar => {
                "Nothing weekly, and no dates in the next three months, in this file."
                    .to_owned()
            }
        },
        _ => {
            let mut parts = Vec::new();
            if weekly > 0 {
                let of = match classes {
                    0 => String::new(),
                    n if n == weekly && n == 1 => ", a class".to_owned(),
                    n if n == weekly => ", all classes".to_owned(),
                    n => format!(", {n} of them classes"),
                };
                parts.push(format!(
                    "{weekly} weekly {}{of}, {times} {} a week",
                    if weekly == 1 { "thing" } else { "things" },
                    if times == 1 { "time" } else { "times" }
                ));
            }
            if dates > 0 {
                parts.push(format!(
                    "{dates} {} in the next three months",
                    if dates == 1 { "date" } else { "dates" }
                ));
            }
            format!(
                "Found {}. Take out anything wrong, then keep the rest.",
                parts.join(" and ")
            )
        }
    };
    draft
}

fn clean_name(name: &str) -> String {
    let name: String = name
        .trim()
        .trim_matches(|c: char| " -\u{2013}\u{2014}:|,;/\t".contains(c))
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ");
    name.chars().take(LONGEST).collect()
}

fn weekday_at(index: usize) -> Weekday {
    [
        Weekday::Mon,
        Weekday::Tue,
        Weekday::Wed,
        Weekday::Thu,
        Weekday::Fri,
        Weekday::Sat,
        Weekday::Sun,
    ][index % 7]
}

/// The weekday of a local day, Monday as 0. 1 Jan 1970 was a Thursday.
fn weekday_of(day: i64) -> usize {
    (day + 3).rem_euclid(7) as usize
}

/// Words that make a weekly thing a class wherever it came from.
const CLASS_WORDS: [&str; 10] = [
    "class",
    "lecture",
    "lec",
    "lab",
    "tutorial",
    "tut",
    "seminar",
    "practical",
    "course",
    "period",
];

/// Words that make a weekly thing plainly not a class.
const WEEKLY_WORDS: [&str; 8] =
    ["standup", "stand-up", "meeting", "sync", "shift", "practice", "gym", "1:1"];

/// Whether a weekly thing reads as a class: a class word, or a course code
/// such as `CS101` or `MA-102`. A timetable read from a photo or typed is a
/// class's unless its words say otherwise; a calendar's weekly event is not
/// unless they say it is - most of a work calendar is meetings.
fn kind_of(name: &str, source: Source) -> CourseKind {
    let words: Vec<String> = name
        .split(|c: char| !c.is_alphanumeric() && c != '-' && c != ':')
        .filter(|w| !w.is_empty())
        .map(str::to_lowercase)
        .collect();
    let coded = words.iter().any(|w| {
        let w = w.replace('-', "");
        let letters = w.chars().take_while(char::is_ascii_alphabetic).count();
        let digits = w.chars().skip(letters).take_while(char::is_ascii_digit).count();
        (2..=4).contains(&letters) && digits == 3 && letters + digits == w.len()
    });
    let named = words.iter().any(|w| CLASS_WORDS.contains(&w.as_str()));
    let plainly_not = words.iter().any(|w| WEEKLY_WORDS.contains(&w.as_str()));
    match source {
        _ if coded || named => CourseKind::Class,
        _ if plainly_not => CourseKind::Weekly,
        Source::Timetable => CourseKind::Class,
        Source::Calendar | Source::Chat => CourseKind::Weekly,
    }
}

/// Gathers slots into weekly things by name, case aside, keeping the first
/// spelling, each with its guessed kind.
fn weekly_of(slots: Vec<(String, ClassSlot)>, source: Source) -> Vec<WeeklyDraft> {
    let mut by: BTreeMap<String, WeeklyDraft> = BTreeMap::new();
    let mut order: Vec<String> = Vec::new();
    for (name, slot) in slots {
        let key = name.to_lowercase();
        if !by.contains_key(&key) {
            order.push(key.clone());
        }
        let course = by.entry(key).or_insert_with(|| WeeklyDraft {
            kind: kind_of(&name, source),
            name,
            slots: Vec::new(),
        });
        if !course.slots.iter().any(|s| s.day == slot.day && s.start == slot.start) {
            course.slots.push(slot);
        }
    }
    order
        .into_iter()
        .filter_map(|key| by.remove(&key))
        .map(|mut course| {
            course.slots.sort();
            course.slots.truncate(crate::projection::life::MOST_SLOTS);
            course
        })
        .collect()
}

// ---------------------------------------------------------------------------
// A calendar file

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum When {
    /// An instant.
    At(Timestamp),
    /// A whole local day.
    Day(i64),
}

impl When {
    fn instant(self, offset: i16) -> Timestamp {
        match self {
            When::At(at) => at,
            // A day with no time: the morning of it, when the reader would
            // want to know.
            When::Day(day) => local_instant(day, 9 * 60, offset),
        }
    }
}

#[derive(Default, Debug)]
struct Event {
    summary: String,
    start: Option<When>,
    end: Option<When>,
    due: Option<When>,
    /// Weekly, on these days (empty: the start's day), until when.
    weekly: Option<(Vec<Weekday>, Option<When>)>,
    cancelled: bool,
}

/// Lines with their folds undone: a line that begins with a space carries on
/// the one before (RFC 5545 section 3.1).
fn unfold(text: &str) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for raw in text.split('\n') {
        let raw = raw.strip_suffix('\r').unwrap_or(raw);
        if let Some(rest) = raw.strip_prefix([' ', '\t']) {
            if let Some(last) = out.last_mut() {
                last.push_str(rest);
                continue;
            }
        }
        out.push(raw.to_owned());
    }
    out
}

fn unescape(value: &str) -> String {
    let mut out = String::new();
    let mut chars = value.chars();
    while let Some(c) = chars.next() {
        if c == '\\' {
            match chars.next() {
                Some('n' | 'N') => out.push(' '),
                Some(other) => out.push(other),
                None => {}
            }
        } else {
            out.push(c);
        }
    }
    out
}

fn digits(s: &str) -> Option<u32> {
    (!s.is_empty() && s.bytes().all(|b| b.is_ascii_digit())).then(|| s.parse().ok()).flatten()
}

/// `20261104`, `20261104T090000`, `20261104T033000Z`. A time with `Z` is
/// UTC; any other is taken as the reader's own clock, which is what a
/// student's own timetable means.
fn when_of(params: &str, value: &str, offset: i16) -> Option<When> {
    let value = value.trim();
    let date = value.get(0..8)?;
    let day = civil_day(
        i64::from(digits(date.get(0..4)?)?),
        digits(date.get(4..6)?)?,
        digits(date.get(6..8)?)?,
    )?;
    if params.contains("VALUE=DATE") && !params.contains("VALUE=DATE-TIME") || value.len() == 8
    {
        return Some(When::Day(day));
    }
    let time = value.get(9..15)?;
    let (h, m) = (digits(time.get(0..2)?)?, digits(time.get(2..4)?)?);
    if h > 23 || m > 59 {
        return None;
    }
    let minute = i64::from(h * 60 + m);
    Some(When::At(if value.ends_with('Z') {
        Timestamp::from_millis(day * DAY_MS + minute * MINUTE_MS)
    } else {
        local_instant(day, minute, offset)
    }))
}

fn weekday_code(code: &str) -> Option<Weekday> {
    // `BYDAY` may carry an ordinal (`1MO`), which a weekly rule does not use.
    let code = code.trim_start_matches(|c: char| c.is_ascii_digit() || c == '-' || c == '+');
    Some(match code {
        "MO" => Weekday::Mon,
        "TU" => Weekday::Tue,
        "WE" => Weekday::Wed,
        "TH" => Weekday::Thu,
        "FR" => Weekday::Fri,
        "SA" => Weekday::Sat,
        "SU" => Weekday::Sun,
        _ => return None,
    })
}

fn events(text: &str, offset: i16) -> Vec<Event> {
    let mut out = Vec::new();
    let mut current: Option<Event> = None;
    for line in unfold(text) {
        let Some((head, value)) = line.split_once(':') else { continue };
        let (name, params) = head.split_once(';').unwrap_or((head, ""));
        let name = name.trim().to_ascii_uppercase();
        match (name.as_str(), value.trim()) {
            ("BEGIN", "VEVENT" | "VTODO") => current = Some(Event::default()),
            ("END", "VEVENT" | "VTODO") => {
                if let Some(event) = current.take() {
                    out.push(event);
                }
            }
            _ => {}
        }
        let Some(event) = current.as_mut() else { continue };
        match name.as_str() {
            "SUMMARY" => event.summary = clean_name(&unescape(value)),
            "DTSTART" => event.start = when_of(params, value, offset),
            "DTEND" => event.end = when_of(params, value, offset),
            "DUE" => event.due = when_of(params, value, offset),
            "STATUS" => event.cancelled = value.trim().eq_ignore_ascii_case("CANCELLED"),
            "RRULE" => {
                let rule: BTreeMap<String, String> = value
                    .split(';')
                    .filter_map(|part| part.split_once('='))
                    .map(|(k, v)| (k.trim().to_ascii_uppercase(), v.trim().to_owned()))
                    .collect();
                if rule.get("FREQ").map(String::as_str) == Some("WEEKLY") {
                    let days = rule
                        .get("BYDAY")
                        .map(|d| d.split(',').filter_map(weekday_code).collect())
                        .unwrap_or_default();
                    let until = rule.get("UNTIL").and_then(|u| when_of("", u, offset));
                    event.weekly = Some((days, until));
                }
            }
            _ => {}
        }
    }
    out
}

fn calendar(text: &str, now: Now, offset: i16) -> Draft {
    let now_ms = now.instant().as_millis();
    let horizon = now_ms + AHEAD_DAYS * DAY_MS;
    let mut slots: Vec<(String, ClassSlot)> = Vec::new();
    // Occurrences that were not marked weekly, by name, weekday, start and
    // length - a file that spells out every week of a class.
    let mut repeats: BTreeMap<(String, usize, u16, u16), Vec<Timestamp>> = BTreeMap::new();
    let mut tasks: Vec<TaskDraft> = Vec::new();

    for event in events(text, offset) {
        if event.cancelled || event.summary.is_empty() {
            continue;
        }
        let timed_start = match event.start {
            Some(When::At(at)) => Some(at),
            _ => None,
        };
        if let (Some((days, until)), Some(start)) = (&event.weekly, timed_start) {
            if until.is_some_and(|u| u.instant(offset).as_millis() < now_ms) {
                continue;
            }
            let minute = (start.as_millis() + i64::from(offset) * MINUTE_MS).rem_euclid(DAY_MS)
                / MINUTE_MS;
            let minutes = match event.end {
                Some(When::At(end)) => (end.as_millis() - start.as_millis()) / MINUTE_MS,
                _ => 60,
            };
            let Ok(minutes) = u16::try_from(minutes) else { continue };
            if !(SHORTEST_CLASS..=LONGEST_CLASS).contains(&minutes) {
                continue;
            }
            let days = if days.is_empty() {
                vec![weekday_at(weekday_of(local_day(start, offset)))]
            } else {
                days.clone()
            };
            for day in days {
                slots.push((
                    event.summary.clone(),
                    ClassSlot { day, start: minute as u16, minutes },
                ));
            }
            continue;
        }
        if let Some(start) = timed_start {
            let minutes = match event.end {
                Some(When::At(end)) => (end.as_millis() - start.as_millis()) / MINUTE_MS,
                _ => 0,
            };
            if let Ok(minutes) = u16::try_from(minutes) {
                if (SHORTEST_CLASS..=LONGEST_CLASS).contains(&minutes) {
                    let minute = (start.as_millis() + i64::from(offset) * MINUTE_MS)
                        .rem_euclid(DAY_MS)
                        / MINUTE_MS;
                    repeats
                        .entry((
                            event.summary.clone(),
                            weekday_of(local_day(start, offset)),
                            minute as u16,
                            minutes,
                        ))
                        .or_default()
                        .push(start);
                    continue;
                }
            }
        }
        let Some(when) = event.due.or(event.start) else { continue };
        let at = when.instant(offset);
        if at.as_millis() >= now_ms && at.as_millis() <= horizon {
            tasks.push(TaskDraft {
                title: event.summary.clone(),
                due: at,
                timed: matches!(when, When::At(_)),
                said: "From your calendar file".to_owned(),
            });
        }
    }
    for ((name, weekday, start, minutes), times) in repeats {
        if times.len() >= REPEATS_FOR_CLASS {
            slots.push((name, ClassSlot { day: weekday_at(weekday), start, minutes }));
        } else {
            for at in times {
                if at.as_millis() >= now_ms && at.as_millis() <= horizon {
                    tasks.push(TaskDraft {
                        title: name.clone(),
                        due: at,
                        timed: true,
                        said: "From your calendar file".to_owned(),
                    });
                }
            }
        }
    }
    Draft {
        source: Source::Calendar,
        weekly: weekly_of(slots, Source::Calendar),
        tasks,
        said: String::new(),
    }
}

// ---------------------------------------------------------------------------
// A chat exported from WhatsApp

/// One message's start, read from a line: the numbers of its date, its local
/// minute, and where the message's words begin. The sender is skipped.
struct Head {
    a: u32,
    b: u32,
    year: i64,
    minute: i64,
    words: String,
}

/// Reads the head of one exported line, in either app's form:
/// `12/10/2026, 9:41 pm - Name: words` (Android) or
/// `[12/10/26, 9:41:02 PM] Name: words` (iPhone). `None` for a line that
/// carries on the message before it.
fn head(line: &str) -> Option<Head> {
    let line = line.trim_start_matches(['\u{200e}', '\u{feff}', ' ']);
    let (bracketed, line) = match line.strip_prefix('[') {
        Some(rest) => (true, rest),
        None => (false, line),
    };
    let (date, rest) = line.split_once(", ")?;
    let mut parts = date.split(['/', '.', '-']);
    let a = digits(parts.next()?)?;
    let b = digits(parts.next()?)?;
    let y = parts.next()?;
    let year = i64::from(digits(y)?);
    let year = if y.len() == 2 { 2000 + year } else { year };
    if parts.next().is_some() || a == 0 || b == 0 || a > 31 || b > 31 {
        return None;
    }
    // The time runs to the separator: ` - ` on Android, `] ` on iPhone.
    let (time, after) =
        if bracketed { rest.split_once("] ")? } else { rest.split_once(" - ")? };
    let time = time.replace(['\u{202f}', '\u{a0}'], " ").to_lowercase();
    let pm = time.contains("pm") || time.contains("p.m.");
    let am = time.contains("am") || time.contains("a.m.");
    let clock = time.split(' ').next()?;
    let mut hm = clock.split(':');
    let mut hour = digits(hm.next()?)?;
    let minute = digits(hm.next()?)?;
    if hour > 23 || minute > 59 {
        return None;
    }
    if pm && hour < 12 {
        hour += 12;
    }
    if am && hour == 12 {
        hour = 0;
    }
    // A system line ("Messages are end-to-end encrypted") has no sender.
    let (_, words) = after.split_once(": ")?;
    Some(Head { a, b, year, minute: i64::from(hour * 60 + minute), words: words.to_owned() })
}

/// The messages of a chat export, each with when it was written. Senders
/// are dropped as they are read.
fn chat(text: &str, offset: i16) -> Vec<(Timestamp, String)> {
    let mut heads: Vec<Option<Head>> = Vec::new();
    let mut lines: Vec<&str> = Vec::new();
    for line in text.lines() {
        heads.push(head(line));
        lines.push(line);
    }
    // Day first unless the file proves otherwise: `13/10` can only be the
    // 13th, and `10/13` only October.
    let found = heads.iter().flatten();
    let month_first = !found.clone().any(|h| h.a > 12) && found.clone().any(|h| h.b > 12);
    let mut out: Vec<(Timestamp, String)> = Vec::new();
    for (index, h) in heads.into_iter().enumerate() {
        match h {
            Some(h) => {
                let (month, day) = if month_first { (h.a, h.b) } else { (h.b, h.a) };
                let Some(local) = civil_day(h.year, month, day) else { continue };
                if h.words.contains("<Media omitted>") || h.words.contains("omitted>") {
                    continue;
                }
                out.push((local_instant(local, h.minute, offset), h.words));
            }
            None => {
                if let Some(last) = out.last_mut() {
                    last.1.push('\n');
                    last.1.push_str(lines[index]);
                }
            }
        }
    }
    out
}

fn chat_draft(messages: &[(Timestamp, String)], now: Now, offset: i16) -> Draft {
    let horizon = now.instant().as_millis() + AHEAD_DAYS * DAY_MS;
    let tasks = crate::dates::find_in(messages, offset)
        .into_iter()
        .filter(|found| found.ahead(now) && found.start().as_millis() <= horizon)
        .map(|found| TaskDraft {
            title: found.title.clone(),
            due: found.due(),
            timed: found.minutes.is_some(),
            said: found.said.clone(),
        })
        .collect();
    Draft { source: Source::Chat, weekly: Vec::new(), tasks, said: String::new() }
}

// ---------------------------------------------------------------------------
// A timetable

/// The weekday a word names, if it names one: `Mon`, `Monday`, `Tues`.
fn day_word(word: &str) -> Option<Weekday> {
    let word = word.trim_matches(|c: char| !c.is_alphabetic()).to_lowercase();
    Some(match word.as_str() {
        "mon" | "monday" => Weekday::Mon,
        "tue" | "tues" | "tuesday" => Weekday::Tue,
        "wed" | "weds" | "wednesday" => Weekday::Wed,
        "thu" | "thur" | "thurs" | "thursday" => Weekday::Thu,
        "fri" | "friday" => Weekday::Fri,
        "sat" | "saturday" => Weekday::Sat,
        "sun" | "sunday" => Weekday::Sun,
        _ => return None,
    })
}

/// One clock time read at the start of `s`: hour, minute, whether am or pm
/// was said, and how many bytes it took.
fn clock_at(s: &str) -> Option<(u32, u32, Option<bool>, usize)> {
    let bytes = s.as_bytes();
    let mut i = 0;
    while i < bytes.len() && i < 2 && bytes[i].is_ascii_digit() {
        i += 1;
    }
    if i == 0 {
        return None;
    }
    let hour: u32 = s[..i].parse().ok()?;
    let mut minute = 0;
    if matches!(bytes.get(i), Some(b':' | b'.'))
        && bytes.get(i + 1).is_some_and(u8::is_ascii_digit)
        && bytes.get(i + 2).is_some_and(u8::is_ascii_digit)
    {
        minute = s[i + 1..i + 3].parse().ok()?;
        i += 3;
    }
    if bytes.get(i).is_some_and(u8::is_ascii_digit) {
        return None;
    }
    let mut j = i;
    while bytes.get(j) == Some(&b' ') {
        j += 1;
    }
    let rest = s[j..].to_lowercase();
    let half = if rest.starts_with("am") || rest.starts_with("a.m.") {
        Some(false)
    } else if rest.starts_with("pm") || rest.starts_with("p.m.") {
        Some(true)
    } else {
        None
    };
    if half.is_some() {
        i = j + if rest.starts_with("a.m.") || rest.starts_with("p.m.") { 4 } else { 2 };
    }
    if hour > 23 || minute > 59 || (half.is_some() && (hour == 0 || hour > 12)) {
        return None;
    }
    Some((hour, minute, half, i))
}

fn to_24(hour: u32, half: Option<bool>) -> u32 {
    match half {
        Some(true) if hour < 12 => hour + 12,
        Some(false) if hour == 12 => 0,
        _ => hour,
    }
}

/// A class's time range somewhere in `line`: where it is, and its start and
/// end in local minutes. `9:00-10:00`, `9-10`, `2:30 pm - 3:30 pm`,
/// `9am to 10am`. With no am or pm, an hour from 1 to 7 is the afternoon:
/// nobody has a class at three in the morning.
fn time_range(line: &str) -> Option<(usize, usize, u16, u16)> {
    let bytes = line.as_bytes();
    for start in 0..bytes.len() {
        if !bytes[start].is_ascii_digit()
            || (start > 0 && bytes[start - 1].is_ascii_alphanumeric())
        {
            continue;
        }
        let Some((h1, m1, half1, used1)) = clock_at(&line[start..]) else { continue };
        let mut k = start + used1;
        while bytes.get(k) == Some(&b' ') {
            k += 1;
        }
        let rest = &line[k..];
        let dash = ["-", "\u{2013}", "\u{2014}", "to "]
            .iter()
            .find(|d| rest.starts_with(**d))
            .map(|d| d.len());
        let Some(dash) = dash else { continue };
        k += dash;
        while bytes.get(k) == Some(&b' ') {
            k += 1;
        }
        if k >= line.len() {
            continue;
        }
        let Some((h2, m2, half2, used2)) = clock_at(&line[k..]) else { continue };
        let end_at = k + used2;
        let half1 = half1.or(half2);
        let mut from = to_24(h1, half1);
        let mut to = to_24(h2, half2.or(half1));
        if half1.is_none() && half2.is_none() {
            if (1..=7).contains(&from) {
                from += 12;
            }
            if (1..=7).contains(&to) || to < from {
                to += 12;
            }
        }
        if to * 60 + m2 <= from * 60 + m1 && half2.is_none() && to < 12 {
            to += 12;
        }
        let (from, to) = (from * 60 + m1, to * 60 + m2);
        if to <= from || to > 24 * 60 {
            continue;
        }
        let length = (to - from) as u16;
        if !(SHORTEST_CLASS..=LONGEST_CLASS).contains(&length) {
            continue;
        }
        return Some((start, end_at, from as u16, to as u16));
    }
    None
}

/// Words that name a gap, not a class.
const NOT_CLASSES: [&str; 5] = ["break", "lunch", "recess", "free", "tea"];

fn timetable(text: &str) -> Draft {
    let mut slots: Vec<(String, ClassSlot)> = Vec::new();
    let mut heading: Vec<Weekday> = Vec::new();
    for raw in text.lines() {
        let line = raw.trim();
        if line.is_empty() {
            continue;
        }
        let days: Vec<Weekday> =
            line.split(|c: char| !c.is_alphanumeric()).filter_map(day_word).collect();
        let Some((from, to, start, end)) = time_range(line) else {
            // A line that is only days is a heading for the lines under it.
            let words = line.split_whitespace().count();
            if !days.is_empty() && words <= days.len() + 1 {
                heading = days;
            }
            continue;
        };
        let days = if days.is_empty() { heading.clone() } else { days };
        if days.is_empty() {
            continue;
        }
        let rest = format!("{} {}", &line[..from], &line[to..]);
        let name = clean_name(
            &rest
                .split_whitespace()
                .filter(|word| {
                    day_word(word).is_none()
                        && !word.chars().all(|c| " -\u{2013}\u{2014}:|,;/&".contains(c))
                })
                .collect::<Vec<_>>()
                .join(" "),
        );
        if !is_class(&name) {
            continue;
        }
        for day in days {
            slots.push((name.clone(), ClassSlot { day, start, minutes: end - start }));
        }
    }
    Draft {
        source: Source::Timetable,
        weekly: weekly_of(slots, Source::Timetable),
        tasks: Vec::new(),
        said: String::new(),
    }
}

// ---------------------------------------------------------------------------
// A photo of a timetable

/// One line the phone's text recognition read from a photo, with its box in
/// pixels.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Seen {
    /// Its words.
    pub text: String,
    /// Its box.
    pub left: i32,
    /// Its box.
    pub top: i32,
    /// Its box.
    pub right: i32,
    /// Its box.
    pub bottom: i32,
}

impl Seen {
    fn middle_x(&self) -> i32 {
        (self.left + self.right) / 2
    }

    fn middle_y(&self) -> i32 {
        (self.top + self.bottom) / 2
    }
}

/// A photo of a timetable, from the lines read off it (ADR-0146).
///
/// A printed timetable is usually a grid: the days down one side and the
/// periods' times across the top, or the other way round. The lines are put
/// back into rows by where they sit; a row of two or more times, or of three
/// or more days, is the grid's header, and each cell under it is a class at
/// that column's time on that row's day. Anything that is not a grid is read
/// as lines, the way a typed timetable is.
pub fn read_photo(seen: &[Seen]) -> Draft {
    let rows = rows_of(seen);
    let draft = grid(&rows).unwrap_or_else(|| {
        let text: Vec<String> = rows
            .iter()
            .map(|row| row.iter().map(|cell| cell.text.as_str()).collect::<Vec<_>>().join(" "))
            .collect();
        timetable(&text.join("\n"))
    });
    finish(draft)
}

/// The lines put back into rows: each joins the row whose middle it shares,
/// within half a line's height, and each row reads left to right.
fn rows_of(seen: &[Seen]) -> Vec<Vec<&Seen>> {
    let mut lines: Vec<&Seen> = seen.iter().filter(|s| !s.text.trim().is_empty()).collect();
    lines.sort_by_key(|s| (s.middle_y(), s.left));
    let mut heights: Vec<i32> = lines.iter().map(|s| (s.bottom - s.top).max(1)).collect();
    heights.sort_unstable();
    let tall = heights.get(heights.len() / 2).copied().unwrap_or(20);
    let mut rows: Vec<Vec<&Seen>> = Vec::new();
    for line in lines {
        match rows.last_mut() {
            Some(row) if (line.middle_y() - row[0].middle_y()).abs() * 2 <= tall => {
                row.push(line)
            }
            _ => rows.push(vec![line]),
        }
    }
    for row in &mut rows {
        row.sort_by_key(|s| s.left);
    }
    rows
}

/// Reads rows as a grid, if they are one.
fn grid(rows: &[Vec<&Seen>]) -> Option<Draft> {
    let nearest = |columns: &[(i32, usize)], x: i32| -> Option<usize> {
        columns.iter().min_by_key(|(cx, _)| (cx - x).abs()).map(|(_, i)| *i)
    };
    // Times across the top, days down the side.
    for (h, header) in rows.iter().enumerate() {
        let times: Vec<(i32, (u16, u16))> = header
            .iter()
            .filter_map(|cell| {
                time_range(&cell.text).map(|(_, _, a, b)| (cell.middle_x(), (a, b)))
            })
            .collect();
        if times.len() < 2 {
            continue;
        }
        let columns: Vec<(i32, usize)> =
            times.iter().enumerate().map(|(i, (x, _))| (*x, i)).collect();
        let mut slots: Vec<(String, ClassSlot)> = Vec::new();
        for row in &rows[h + 1..] {
            let Some(day) = row.first().and_then(|cell| {
                cell.text.split(|c: char| !c.is_alphanumeric()).find_map(day_word)
            }) else {
                continue;
            };
            for cell in row.iter().skip(1) {
                let name = clean_name(&cell.text);
                if !is_class(&name) {
                    continue;
                }
                let Some(i) = nearest(&columns, cell.middle_x()) else { continue };
                let (start, end) = times[i].1;
                slots.push((name, ClassSlot { day, start, minutes: end - start }));
            }
        }
        if !slots.is_empty() {
            return Some(Draft {
                source: Source::Timetable,
                weekly: weekly_of(slots, Source::Timetable),
                tasks: Vec::new(),
                said: String::new(),
            });
        }
    }
    // Days across the top, times down the side.
    for (h, header) in rows.iter().enumerate() {
        let days: Vec<(i32, Weekday)> = header
            .iter()
            .filter_map(|cell| day_word(&cell.text).map(|d| (cell.middle_x(), d)))
            .collect();
        if days.len() < 3 {
            continue;
        }
        let columns: Vec<(i32, usize)> =
            days.iter().enumerate().map(|(i, (x, _))| (*x, i)).collect();
        let mut slots: Vec<(String, ClassSlot)> = Vec::new();
        for row in &rows[h + 1..] {
            let Some((start, end)) =
                row.first().and_then(|cell| time_range(&cell.text)).map(|(_, _, a, b)| (a, b))
            else {
                continue;
            };
            for cell in row.iter().skip(1) {
                let name = clean_name(&cell.text);
                if !is_class(&name) {
                    continue;
                }
                let Some(i) = nearest(&columns, cell.middle_x()) else { continue };
                slots.push((name, ClassSlot { day: days[i].1, start, minutes: end - start }));
            }
        }
        if !slots.is_empty() {
            return Some(Draft {
                source: Source::Timetable,
                weekly: weekly_of(slots, Source::Timetable),
                tasks: Vec::new(),
                said: String::new(),
            });
        }
    }
    None
}

/// Whether a cell's words name a class: letters, and not a break.
fn is_class(name: &str) -> bool {
    if name.is_empty() || !name.chars().any(char::is_alphabetic) || time_range(name).is_some() {
        return false;
    }
    let lower = name.to_lowercase();
    !NOT_CLASSES.iter().any(|w| lower == *w || lower.starts_with(&format!("{w} ")))
}

#[cfg(test)]
mod tests {
    use super::*;

    const IST: i16 = 330;

    /// Monday 2 November 2026, 10:00 in India.
    fn now() -> Now {
        let day = civil_day(2026, 11, 2).expect("day");
        Now::at(local_instant(day, 10 * 60, IST))
    }

    fn slot(day: Weekday, h: u16, m: u16, minutes: u16) -> ClassSlot {
        ClassSlot { day, start: h * 60 + m, minutes }
    }

    #[test]
    fn a_typed_timetable_becomes_weekly_classes_with_their_times() {
        let draft = read(
            "Mon 9:00-10:00 Physics\n\
             Monday 10:15 - 11:15 Data Structures (LH-2)\n\
             Wed, Fri 9-10 Physics\n\
             Tue 2-3 pm Economics\n\
             Mon 11:15-11:30 Break\n",
            now(),
            IST,
        );
        assert_eq!(draft.source, Source::Timetable);
        let names: Vec<&str> = draft.weekly.iter().map(|c| c.name.as_str()).collect();
        assert_eq!(names, vec!["Physics", "Data Structures (LH-2)", "Economics"]);
        assert_eq!(
            draft.weekly[0].slots,
            vec![
                slot(Weekday::Mon, 9, 0, 60),
                slot(Weekday::Wed, 9, 0, 60),
                slot(Weekday::Fri, 9, 0, 60)
            ]
        );
        assert_eq!(draft.weekly[2].slots, vec![slot(Weekday::Tue, 14, 0, 60)]);
        assert!(
            draft.said.starts_with("Found 3 weekly things, all classes, 5 times a week"),
            "{}",
            draft.said
        );
    }

    #[test]
    fn a_day_on_its_own_line_heads_the_classes_under_it() {
        let draft = read(
            "Monday\n9:00 - 10:00 Maths\n1:30-2:30 Chemistry lab\nTuesday\n9am to 10am Maths\n",
            now(),
            IST,
        );
        assert_eq!(draft.weekly.len(), 2);
        assert_eq!(
            draft.weekly[0].slots,
            vec![slot(Weekday::Mon, 9, 0, 60), slot(Weekday::Tue, 9, 0, 60)]
        );
        // No am or pm, and half past one: the afternoon.
        assert_eq!(draft.weekly[1].slots, vec![slot(Weekday::Mon, 13, 30, 60)]);
    }

    #[test]
    fn text_that_is_not_a_timetable_finds_nothing_and_says_how_to_type_it() {
        let draft = read("Ratios are 3:4 and the bus is at 10", now(), IST);
        assert!(draft.weekly.is_empty() && draft.tasks.is_empty());
        assert!(draft.said.contains("Mon 9:00-10:00 Physics"));
    }

    #[test]
    fn a_calendar_file_gives_weekly_classes_and_the_dates_ahead() {
        let ics = "BEGIN:VCALENDAR\r\n\
BEGIN:VEVENT\r\nSUMMARY:Thermodynamics\r\nDTSTART;TZID=Asia/Kolkata:20260907T110000\r\n\
DTEND;TZID=Asia/Kolkata:20260907T120000\r\nRRULE:FREQ=WEEKLY;BYDAY=MO,TH;UNTIL=20261205T000000Z\r\nEND:VEVENT\r\n\
BEGIN:VEVENT\r\nSUMMARY:Assignment 3 is due\\, Thermo\r\nDTSTART:20261110T183000Z\r\n\
DTEND:20261110T183000Z\r\nEND:VEVENT\r\n\
BEGIN:VEVENT\r\nSUMMARY:Old quiz\r\nDTSTART:20261001T050000Z\r\nEND:VEVENT\r\n\
BEGIN:VEVENT\r\nSUMMARY:Mid-sem exams\r\nDTSTART;VALUE=DATE:20261123\r\nEND:VEVENT\r\n\
END:VCALENDAR\r\n";
        let draft = read(ics, now(), IST);
        assert_eq!(draft.source, Source::Calendar);
        assert_eq!(draft.weekly.len(), 1);
        assert_eq!(
            draft.weekly[0].slots,
            vec![slot(Weekday::Mon, 11, 0, 60), slot(Weekday::Thu, 11, 0, 60)]
        );
        let titles: Vec<&str> = draft.tasks.iter().map(|t| t.title.as_str()).collect();
        // The past quiz is gone; the escaped comma is a comma.
        assert_eq!(titles, vec!["Assignment 3 is due, Thermo", "Mid-sem exams"]);
        // 18:30 UTC is midnight in India: the due instant is kept exactly.
        let day = civil_day(2026, 11, 11).expect("day");
        assert_eq!(draft.tasks[0].due, local_instant(day, 0, IST));
        assert!(!draft.tasks[1].timed);
    }

    #[test]
    fn a_class_spelled_out_week_by_week_is_still_a_class() {
        let mut ics = String::from("BEGIN:VCALENDAR\n");
        for date in ["20261102", "20261109", "20261116"] {
            ics.push_str(&format!(
                "BEGIN:VEVENT\nSUMMARY:Signals\nDTSTART:{date}T140000\nDTEND:{date}T153000\nEND:VEVENT\n"
            ));
        }
        ics.push_str("END:VCALENDAR\n");
        let draft = read(&ics, now(), IST);
        assert_eq!(draft.weekly.len(), 1);
        assert_eq!(draft.weekly[0].slots, vec![slot(Weekday::Mon, 14, 0, 90)]);
        assert!(draft.tasks.is_empty());
    }

    #[test]
    fn a_whatsapp_export_gives_the_dates_its_messages_said_and_never_who_said_them() {
        let chat =
            "02/11/2026, 9:41\u{202f}pm - Messages and calls are end-to-end encrypted.\n\
02/11/2026, 9:41\u{202f}pm - Riya CR: DBMS assignment due on 14 November 2026, 11:59 pm\n\
02/11/2026, 9:45\u{202f}pm - Aman: ok\n\
02/11/2026, 9:50\u{202f}pm - Riya CR: Also quiz tomorrow at 10 am\n\
in LH-3\n\
03/10/2026, 8:00\u{202f}am - Riya CR: Old: viva on 4 October 2026\n";
        let draft = read(chat, now(), IST);
        assert_eq!(draft.source, Source::Chat);
        assert_eq!(draft.tasks.len(), 2, "{:?}", draft.tasks);
        // "Tomorrow" is the day after the message.
        let tuesday = civil_day(2026, 11, 3).expect("day");
        assert_eq!(draft.tasks[0].due, local_instant(tuesday, 10 * 60, IST));
        assert!(draft
            .tasks
            .iter()
            .all(|t| !t.title.contains("Riya") && !t.said.contains("Riya")));
    }

    fn seen(text: &str, left: i32, top: i32) -> Seen {
        Seen { text: text.to_owned(), left, top, right: left + 90, bottom: top + 20 }
    }

    #[test]
    fn a_photo_of_a_grid_reads_each_cell_at_its_column_time() {
        let lines = vec![
            seen("Day", 0, 0),
            seen("9:00-10:00", 100, 2),
            seen("10:00-11:00", 200, 1),
            seen("11:15-12:15", 300, 0),
            seen("Mon", 0, 40),
            seen("Physics", 102, 41),
            seen("Maths", 205, 39),
            seen("Tue", 0, 80),
            seen("Maths", 98, 80),
            seen("Lunch", 210, 81),
            seen("DBMS Lab", 300, 79),
        ];
        let draft = read_photo(&lines);
        let names: Vec<&str> = draft.weekly.iter().map(|c| c.name.as_str()).collect();
        assert_eq!(names, vec!["Physics", "Maths", "DBMS Lab"]);
        assert_eq!(
            draft.weekly[1].slots,
            vec![slot(Weekday::Mon, 10, 0, 60), slot(Weekday::Tue, 9, 0, 60)]
        );
        assert_eq!(draft.weekly[2].slots, vec![slot(Weekday::Tue, 11, 15, 60)]);
    }

    #[test]
    fn a_photo_that_is_a_list_reads_as_lines() {
        let lines = vec![seen("Mon", 0, 0), seen("9:00-10:00", 60, 1), seen("Physics", 200, 0)];
        let draft = read_photo(&lines);
        assert_eq!(draft.weekly.len(), 1);
        assert_eq!(draft.weekly[0].slots, vec![slot(Weekday::Mon, 9, 0, 60)]);
    }

    #[test]
    fn an_iphone_export_reads_as_well() {
        let chat = "[02/11/26, 9:41:02 PM] Riya: Lab record submission on 20 November 2026\n\
[02/11/26, 9:42:10 PM] Aman: noted\n";
        let draft = read(chat, now(), IST);
        assert_eq!(draft.source, Source::Chat);
        assert_eq!(draft.tasks.len(), 1);
    }

    #[test]
    fn each_weekly_thing_is_guessed_a_class_or_not_from_its_words_and_source() {
        let ics = "BEGIN:VCALENDAR\n\
BEGIN:VEVENT\nSUMMARY:Team standup\nDTSTART:20261102T100000\nDTEND:20261102T101500\nRRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR\nEND:VEVENT\n\
BEGIN:VEVENT\nSUMMARY:CS101 Data Structures\nDTSTART:20261103T090000\nDTEND:20261103T100000\nRRULE:FREQ=WEEKLY\nEND:VEVENT\n\
BEGIN:VEVENT\nSUMMARY:Guitar\nDTSTART:20261104T180000\nDTEND:20261104T190000\nRRULE:FREQ=WEEKLY\nEND:VEVENT\n\
END:VCALENDAR\n";
        let draft = read(ics, now(), IST);
        let kinds: Vec<(&str, CourseKind)> =
            draft.weekly.iter().map(|w| (w.name.as_str(), w.kind)).collect();
        assert_eq!(
            kinds,
            vec![
                ("Team standup", CourseKind::Weekly),
                ("CS101 Data Structures", CourseKind::Class),
                ("Guitar", CourseKind::Weekly),
            ]
        );
        assert!(draft.said.contains("3 weekly things, 1 of them classes"), "{}", draft.said);

        let typed = read("Mon 9-10 Physics\nSat 7-9 am Football practice", now(), IST);
        let kinds: Vec<CourseKind> = typed.weekly.iter().map(|w| w.kind).collect();
        assert_eq!(kinds, vec![CourseKind::Class, CourseKind::Weekly]);
    }

    #[test]
    fn only_the_next_three_months_are_brought_in() {
        let ics = "BEGIN:VCALENDAR\n\
BEGIN:VEVENT\nSUMMARY:Quarter review\nDTSTART;VALUE=DATE:20270129\nEND:VEVENT\n\
BEGIN:VEVENT\nSUMMARY:Next quarter planning\nDTSTART;VALUE=DATE:20270310\nEND:VEVENT\n\
END:VCALENDAR\n";
        let draft = read(ics, now(), IST);
        let titles: Vec<&str> = draft.tasks.iter().map(|t| t.title.as_str()).collect();
        assert_eq!(titles, vec!["Quarter review"], "March is past the quarter");
        assert!(draft.said.contains("1 date in the next three months"), "{}", draft.said);
    }
}
