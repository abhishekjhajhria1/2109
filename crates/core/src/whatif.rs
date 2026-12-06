//! What if (ADR-0173, plan step M52): "what if I take the internship,
//! weekdays 10 to 6, from 1 Dec?" - the planner run twice over a typical
//! week, once as things are and once with the new commitment as fixed time,
//! and what changes said in the core's sentences. **Nothing is written.**
//!
//! The crunch radar (ADR-0145) says when a week ahead holds more than the
//! reader can. This answers the question that comes before a commitment:
//! does it still fit? A student weighing an internship, a part-time job or
//! coaching wants to know what it costs before saying yes - the study a week,
//! the gym, the classes it clashes with and what attendance can absorb, the
//! hours left before the exam - and the planner already knows each of those.
//!
//! Two halves, kept apart as `about.rs` keeps them:
//!
//! - [`read`] turns the words into a [`Proposal`]: what, which days, from
//!   when to when, between which dates. It knows no facts.
//! - [`read_plan`] reads one planned day, and [`weigh`] words the answer
//!   from the days `Session::what_if` planned twice. `Session` is the only
//!   place that plans.
//!
//! # The room a day has for study
//!
//! The smaller of what the day is sized for (the routine, the reader's own
//! record, the light day, the exam - [`crate::day::Plan::minutes`]) and the
//! free time between waking and bed once classes, the gym, busy times and
//! the commitment are placed, less a break every fifty minutes. A
//! commitment that leaves a day's size untouched costs only free time, and
//! the answer says how much is left: a day with under [`TIGHT_MINUTES`]
//! free after study is called tight, because meals, travel and rest have to
//! come from somewhere.
//!
//! Every word here is the core's (I-9). No model is asked and no number is
//! guessed: an hour the words did not say is assumed in the open
//! ([`ASSUMED_START`]) and the answer says so.

use crate::butler::{local_instant, weekday_name, weekday_of};
use crate::day::{BlockKind, Plan, BREAK_MINUTES, WORK_BEFORE_BREAK};
use crate::life::{clock, local_minute_of};
use crate::time::Timestamp;

/// A day with less free time than this after study and the commitment, in
/// minutes, is tight: an hour is what meals, travel and a pause need.
pub const TIGHT_MINUTES: u32 = 60;

/// Where a commitment whose hours were not said is assumed to start, in
/// local minutes: 10 am, a working day's usual start. Said in the answer.
pub const ASSUMED_START: i64 = 10 * 60;

/// The most words a what-if is read from. A commitment takes more words
/// than a question about the day ([`crate::about`] stops at fourteen).
const MOST_WORDS: usize = 32;

/// The words that make "what if I ..." a commitment being weighed.
const VERBS: &[&str] = &[
    "take", "took", "join", "joined", "start", "started", "do", "did", "accept", "accepted",
    "get", "got", "begin", "began", "work", "pick", "add", "sign",
];

/// Words that end a commitment's name.
const STOPS: &[&str] = &[
    "on", "from", "for", "every", "each", "at", "in", "until", "till", "to", "starting",
    "start", "does", "do", "will", "would", "is", "can", "could", "and", "with", "while",
    "during", "of", "still", "fit", "fits", "how", "what", "if", "then", "daily", "weekdays",
    "weekday", "weekends", "weekend", "hours", "hour", "hrs", "hr", "h", "days", "week",
    "weeks", "month", "months", "a", "an", "per", "am", "pm", "through", "thru", "ends",
    "ending", "should", "i", "me", "my", "it",
];

const MONTHS: &[&str] = &[
    "january",
    "february",
    "march",
    "april",
    "may",
    "june",
    "july",
    "august",
    "september",
    "october",
    "november",
    "december",
];

const MONTH_SHORT: &[&str] =
    &["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

const WEEKDAYS: &[(&str, usize)] = &[
    ("monday", 0),
    ("mon", 0),
    ("mondays", 0),
    ("tuesday", 1),
    ("tue", 1),
    ("tues", 1),
    ("tuesdays", 1),
    ("wednesday", 2),
    ("wed", 2),
    ("wednesdays", 2),
    ("thursday", 3),
    ("thu", 3),
    ("thurs", 3),
    ("thursdays", 3),
    ("friday", 4),
    ("fri", 4),
    ("fridays", 4),
    ("saturday", 5),
    ("sat", 5),
    ("saturdays", 5),
    ("sunday", 6),
    ("sun", 6),
    ("sundays", 6),
];

// ---------------------------------------------------------------------------
// Reading the words

/// A commitment being weighed, read from what was said.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Proposal {
    /// What it is, as said: "the internship", "the part time job", "it".
    pub title: String,
    /// The weekdays it takes, Monday as 0, in order.
    pub days: Vec<usize>,
    /// When it starts on those days, in local minutes past midnight.
    pub start: i64,
    /// How long it takes on each of those days, when the words said; an
    /// answer without it asks for the hours.
    pub minutes: Option<u32>,
    /// Whether [`Proposal::start`] was assumed, not said.
    pub assumed: bool,
    /// The local day it begins, when said.
    pub from: Option<i64>,
    /// The local day it ends on, included, when said.
    pub until: Option<i64>,
}

impl Proposal {
    /// The time it takes on local day `day`, when it takes any.
    pub fn on(&self, day: i64, offset: i16) -> Option<(Timestamp, Timestamp)> {
        let minutes = self.minutes?;
        let began = self.from.map_or(true, |from| day >= from);
        let running = self.until.map_or(true, |until| day <= until);
        (began && running && self.days.contains(&weekday_of(day))).then(|| {
            (
                local_instant(day, self.start, offset),
                local_instant(day, self.start + i64::from(minutes), offset),
            )
        })
    }

    /// Whether it runs on local day `day`.
    pub fn runs(&self, day: i64) -> bool {
        self.minutes.is_some()
            && self.from.map_or(true, |from| day >= from)
            && self.until.map_or(true, |until| day <= until)
            && self.days.contains(&weekday_of(day))
    }

    /// What was understood, in a line the reader can check: "The
    /// internship: weekdays, 10:00 am to 6:00 pm, 1 Dec to 31 Jan."
    pub fn said(&self) -> String {
        let mut out = capital(&self.title);
        out.push_str(": ");
        out.push_str(&days_words(&self.days));
        if let Some(minutes) = self.minutes {
            let end = self.start + i64::from(minutes);
            out.push_str(&format!(", {} to {}", clock(self.start), clock(end)));
        }
        match (self.from, self.until) {
            (Some(from), Some(until)) => {
                out.push_str(&format!(", {} to {}", short_date(from), short_date(until)))
            }
            (Some(from), None) => out.push_str(&format!(", from {}", short_date(from))),
            (None, Some(until)) => out.push_str(&format!(", until {}", short_date(until))),
            (None, None) => {}
        }
        out.push('.');
        if self.assumed {
            out.push_str(" The hours weren't said, so it is taken from 10 am.");
        }
        out
    }
}

/// Whether `words` (from [`crate::about::words_of`]) weigh a commitment:
/// "what if I take...", "if I join...", "should I start...", "can I do...
/// and still...". A question with no such verb - "what if I miss Physics?" -
/// is not one, and goes to the day's questions.
pub fn asks(words: &[String]) -> bool {
    if words.len() > MOST_WORDS {
        return false;
    }
    let w = |i: usize| words.get(i).map(String::as_str);
    let verb_at = |i: usize| w(i).is_some_and(|word| VERBS.contains(&word));
    match (w(0), w(1)) {
        (Some("what"), Some("if")) => w(2) == Some("i") && verb_at(3),
        (Some("if"), Some("i")) => verb_at(2),
        (Some("should" | "can" | "could"), Some("i")) => {
            verb_at(2)
                && (says_hours(words) || words.iter().any(|w| w == "fit" || w == "still"))
        }
        _ => false,
    }
}

fn says_hours(words: &[String]) -> bool {
    words.iter().any(|w| matches!(w.as_str(), "hours" | "hour" | "hrs" | "hr" | "h"))
        || time_range(words).is_some()
}

/// Reads a what-if into a [`Proposal`], or `None` when the words are not
/// one. `today` is the reader's local day, for placing dates in a year.
pub fn read(text: &str, today: i64) -> Option<Proposal> {
    // "10-6" and "mon-fri" are ranges: read the dash as "to" before the
    // words are split, which would otherwise drop it.
    let spaced = text.replace(['-', '\u{2013}', '\u{2014}'], " to ");
    let words = crate::about::words_of(&spaced);
    if !asks(&words) {
        return None;
    }
    let title = title_of(&words);
    let range = time_range(&words);
    let mut days = days_of(&words);
    let hours = hours_of(&words);
    if days.is_empty() {
        days = (0..5).collect();
    }
    let (start, minutes, assumed) = match (range, hours) {
        (Some((start, end)), _) => {
            (start, Some(u32::try_from(end - start).unwrap_or(0)), false)
        }
        (None, Some(Hours::Day(m))) => (ASSUMED_START, Some(m), true),
        (None, Some(Hours::Week(m))) => {
            let each = m / days.len().max(1) as u32;
            // Rounded to five minutes, as a person would say it.
            (ASSUMED_START, Some((each + 2) / 5 * 5), true)
        }
        (None, None) => (ASSUMED_START, None, false),
    };
    let minutes = minutes.filter(|m| *m > 0).map(|m| m.min(18 * 60));
    let from = date_after(&words, &["from", "starting", "start", "begins", "beginning"], today);
    let base = from.unwrap_or(today);
    let until = date_after(&words, &["until", "till", "through", "thru", "ends", "to"], base)
        .map(|day| if from.is_some_and(|f| day < f) { day + 365 } else { day })
        .or_else(|| span_of(&words, base));
    Some(Proposal { title, days, start, minutes, assumed, from, until })
}

fn title_of(words: &[String]) -> String {
    let Some(verb) = words.iter().position(|w| VERBS.contains(&w.as_str())) else {
        return "it".to_owned();
    };
    if words[verb] == "work" {
        return "the work".to_owned();
    }
    let mut name: Vec<&str> = Vec::new();
    for word in &words[verb + 1..] {
        let w = word.as_str();
        if name.is_empty() && matches!(w, "a" | "an" | "the" | "my" | "this" | "that" | "up") {
            continue;
        }
        let number = w.chars().next().is_some_and(|c| c.is_ascii_digit());
        let day = WEEKDAYS.iter().any(|(n, _)| *n == w);
        let month = month_of(w).is_some();
        if STOPS.contains(&w) || number || day || month || name.len() == 4 {
            break;
        }
        name.push(w);
    }
    if name.is_empty() {
        "it".to_owned()
    } else {
        format!("the {}", name.join(" "))
    }
}

/// Hours said for a commitment.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Hours {
    /// Minutes a day.
    Day(u32),
    /// Minutes a week.
    Week(u32),
}

fn hours_of(words: &[String]) -> Option<Hours> {
    for (i, word) in words.iter().enumerate() {
        // "20h" and "4hrs" are one word; "20 hours" two.
        let (number, unit_here) = match word.strip_suffix("hrs").or(word.strip_suffix("hr")) {
            Some(n) => (n, true),
            None => match word.strip_suffix('h') {
                Some(n) if !n.is_empty() => (n, true),
                _ => (word.as_str(), false),
            },
        };
        let Ok(n) = number.parse::<u32>() else { continue };
        let unit = unit_here
            || words
                .get(i + 1)
                .is_some_and(|w| matches!(w.as_str(), "hours" | "hour" | "hrs" | "hr" | "h"));
        if !unit || n == 0 || n > 80 {
            continue;
        }
        let rest = &words[i + 1..words.len().min(i + 5)];
        let per_week = rest.iter().any(|w| matches!(w.as_str(), "week" | "weekly" | "wk"));
        let per_day = rest.iter().any(|w| matches!(w.as_str(), "day" | "daily"));
        return Some(if per_week || (!per_day && n > 12) {
            Hours::Week(n * 60)
        } else {
            Hours::Day(n * 60)
        });
    }
    None
}

/// A clock time as one or two words: `10`, `10am`, `10:30`, `6 pm`.
/// Hours, minutes, and whether am or pm was said (`Some(true)` for pm).
fn clock_at(words: &[String], i: usize) -> Option<(i64, i64, Option<bool>, usize)> {
    let word = words.get(i)?;
    let (digits, mut half) = match word.strip_suffix("am") {
        Some(d) => (d, Some(false)),
        None => match word.strip_suffix("pm") {
            Some(d) => (d, Some(true)),
            None => (word.as_str(), None),
        },
    };
    let mut used = 1;
    if half.is_none() {
        match words.get(i + 1).map(String::as_str) {
            Some("am") => (half, used) = (Some(false), 2),
            Some("pm") => (half, used) = (Some(true), 2),
            _ => {}
        }
    }
    let (hour, minute) = match digits.split_once(':') {
        Some((h, m)) => (h.parse::<i64>().ok()?, m.parse::<i64>().ok()?),
        None => (digits.parse::<i64>().ok()?, 0),
    };
    let most = if half.is_some() { 12 } else { 24 };
    if !(0..=most).contains(&hour) || !(0..60).contains(&minute) || digits.is_empty() {
        return None;
    }
    Some((hour, minute, half, used))
}

/// "10 to 6", "9am to 5pm", "from 2 till 6": start and end in local
/// minutes. Without am or pm, an end at or before the start is the
/// afternoon ("9 to 5" is 9:00 to 17:00), and a start from 1 to 6 is too
/// ("2 to 6" is 14:00 to 18:00): nobody weighs a commitment at 2 am.
fn time_range(words: &[String]) -> Option<(i64, i64)> {
    for i in 0..words.len() {
        let Some((h1, m1, half1, used1)) = clock_at(words, i) else { continue };
        let joined = i + used1;
        if !words
            .get(joined)
            .is_some_and(|w| matches!(w.as_str(), "to" | "till" | "until" | "and"))
        {
            continue;
        }
        let Some((h2, m2, half2, _)) = clock_at(words, joined + 1) else { continue };
        // "until 31 jan" is a date, not an end time.
        if words.get(joined + 2).is_some_and(|w| month_of(w).is_some()) {
            continue;
        }
        let twelve = |h: i64, pm: bool| h % 12 + if pm { 12 } else { 0 };
        let end = match half2 {
            Some(pm) => twelve(h2, pm) * 60 + m2,
            None => h2 * 60 + m2,
        };
        let mut start = match half1 {
            Some(pm) => twelve(h1, pm) * 60 + m1,
            None => h1 * 60 + m1,
        };
        let mut end = end;
        let afternoon = (half2 == Some(true) && start + 12 * 60 < end)
            || (half2.is_none() && (1..=6).contains(&h1));
        if half1.is_none() && afternoon {
            start += 12 * 60;
        }
        if half2.is_none() && end <= start && end + 12 * 60 > start {
            end += 12 * 60;
        }
        if end <= start || end > 24 * 60 {
            continue;
        }
        return Some((start, end));
    }
    None
}

fn days_of(words: &[String]) -> Vec<usize> {
    let has = |w: &str| words.iter().any(|x| x == w);
    if has("daily")
        || has("everyday")
        || words.windows(2).any(|p| p[0] == "every" && p[1] == "day")
    {
        return (0..7).collect();
    }
    let mut days: Vec<usize> = Vec::new();
    if has("weekdays") || has("weekday") {
        days.extend(0..5);
    }
    if has("weekends") || has("weekend") {
        days.extend(5..7);
    }
    let day_at = |i: usize| {
        words.get(i).and_then(|w| WEEKDAYS.iter().find(|(n, _)| n == w).map(|(_, d)| *d))
    };
    let mut i = 0;
    while i < words.len() {
        if let Some(first) = day_at(i) {
            // "mon to fri": every day from one to the other.
            if words.get(i + 1).is_some_and(|w| w == "to" || w == "till") {
                if let Some(last) = day_at(i + 2) {
                    let mut d = first;
                    loop {
                        days.push(d);
                        if d == last {
                            break;
                        }
                        d = (d + 1) % 7;
                    }
                    i += 3;
                    continue;
                }
            }
            days.push(first);
        }
        i += 1;
    }
    if days.is_empty() {
        // "3 days a week": spread as a week is usually spread.
        if let Some(n) = words
            .windows(2)
            .find_map(|p| (p[1] == "days").then(|| p[0].parse::<usize>().ok()).flatten())
        {
            days = match n {
                1 => vec![2],
                2 => vec![1, 3],
                3 => vec![0, 2, 4],
                4 => vec![0, 1, 3, 4],
                5 => (0..5).collect(),
                6 => (0..6).collect(),
                n if n >= 7 => (0..7).collect(),
                _ => Vec::new(),
            };
        }
    }
    days.sort_unstable();
    days.dedup();
    days
}

fn month_of(word: &str) -> Option<u32> {
    if word.len() < 3 {
        return None;
    }
    MONTHS
        .iter()
        .position(|m| m.starts_with(word) || (word.len() > 3 && word.starts_with(&m[..3])))
        .and_then(|m| u32::try_from(m + 1).ok())
}

/// A date after one of `markers`: "from 1 dec", "until jan 31". In the year
/// that puts it on or after `after`.
fn date_after(words: &[String], markers: &[&str], after: i64) -> Option<i64> {
    for (i, word) in words.iter().enumerate() {
        if !markers.contains(&word.as_str()) {
            continue;
        }
        let a = words.get(i + 1).map(String::as_str)?;
        let b = words.get(i + 2).map(String::as_str);
        let parsed =
            match (a.trim_end_matches(['s', 't', 'n', 'd', 'r', 'h']).parse::<u32>(), b) {
                (Ok(day), Some(month)) => month_of(month).map(|m| (m, day)),
                (Err(_), Some(day)) => month_of(a).and_then(|m| {
                    day.trim_end_matches(['s', 't', 'n', 'd', 'r', 'h'])
                        .parse::<u32>()
                        .ok()
                        .map(|d| (m, d))
                }),
                _ => None,
            };
        let Some((month, day)) = parsed else { continue };
        let (year, _, _) = crate::dates::civil_of(after);
        let this = crate::dates::civil_day(year, month, day)?;
        return Some(if this < after {
            crate::dates::civil_day(year + 1, month, day)?
        } else {
            this
        });
    }
    None
}

/// "for 8 weeks", "for 2 months", "for a month": the last day it runs, from
/// `from`.
fn span_of(words: &[String], from: i64) -> Option<i64> {
    for (i, word) in words.iter().enumerate() {
        if word != "for" {
            continue;
        }
        let n = match words.get(i + 1).map(String::as_str) {
            Some("a" | "an" | "one") => 1,
            Some(n) => match n.parse::<i64>() {
                Ok(n) if (1..=104).contains(&n) => n,
                _ => continue,
            },
            None => continue,
        };
        match words.get(i + 2).map(String::as_str) {
            Some("week" | "weeks") => return Some(from + 7 * n - 1),
            Some("month" | "months") => {
                let (y, m, d) = crate::dates::civil_of(from);
                let months = i64::from(m) - 1 + n;
                let (year, month) =
                    (y + months.div_euclid(12), (months.rem_euclid(12) + 1) as u32);
                let last =
                    (1..=d).rev().find_map(|d| crate::dates::civil_day(year, month, d))?;
                return Some(last - 1);
            }
            _ => continue,
        }
    }
    None
}

// ---------------------------------------------------------------------------
// Reading a planned day

/// What one planned day holds, for weighing.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Default)]
pub struct DayRead {
    /// Minutes the day has room to study: its size, or its free time less
    /// breaks, whichever is smaller.
    pub room: u32,
    /// Minutes free between waking and bed once fixed things and study are
    /// placed.
    pub spare: u32,
    /// When quiet hours begin, in local minutes past the day's midnight.
    pub bed: i64,
}

/// Reads a day planned from its own early morning (so all of it is ahead).
///
/// `gym` is the session the week places that day, in local minutes, from
/// [`crate::life::exercise_week`] read once from the week's Monday. The
/// day's own exercise block is left out: a future day planned alone
/// believes nothing was done earlier in its week, so every day of it would
/// hold a session.
///
/// Work hours are taken too (ADR-0192): `day` is the local day the plan is
/// for, so a night shift begun the evening before is counted on the morning
/// it ends.
pub fn read_plan(plan: &Plan, day: i64, offset: i16, gym: Option<(i64, i64)>) -> DayRead {
    let wake = plan.wake;
    let bed = plan.quiet_from.map_or(plan.bed, |at| {
        let minute = local_minute_of(at, offset);
        // Past midnight is the same night, not the morning before.
        if minute < wake {
            minute + 24 * 60
        } else {
            minute
        }
    });
    let mut fixed: Vec<(i64, i64)> = plan
        .blocks
        .iter()
        .filter(|b| matches!(b.kind, BlockKind::Class | BlockKind::Busy))
        .map(|b| {
            let start = local_minute_of(b.starts, offset);
            (start, start + i64::from(b.minutes))
        })
        .chain(gym)
        .chain(plan.work_hours.iter().map(|w| {
            let midnight = crate::butler::local_instant(day, 0, offset).as_millis();
            let minute = |at: Timestamp| (at.as_millis() - midnight).div_euclid(60_000);
            (minute(w.starts), minute(w.ends))
        }))
        .map(|(from, to)| (from.max(wake), to.min(bed)))
        .filter(|(from, to)| to > from)
        .collect();
    fixed.sort_unstable();
    let mut taken = 0;
    let mut reach = wake;
    for (from, to) in fixed {
        let from = from.max(reach);
        if to > from {
            taken += to - from;
            reach = to;
        }
    }
    let free = u32::try_from((bed - wake - taken).max(0)).unwrap_or(0);
    let usable = free * WORK_BEFORE_BREAK / (WORK_BEFORE_BREAK + BREAK_MINUTES);
    let room = plan.minutes.min(usable);
    DayRead {
        room,
        spare: free.saturating_sub(room + room / WORK_BEFORE_BREAK * BREAK_MINUTES),
        bed,
    }
}

// ---------------------------------------------------------------------------
// Weighing

/// One day of the typical week, planned twice.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Day {
    /// The local day.
    pub day: i64,
    /// As things are.
    pub before: DayRead,
    /// With the commitment.
    pub after: DayRead,
    /// Whether the commitment runs that day.
    pub runs: bool,
}

/// A course the commitment clashes with.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Clash {
    /// Its name.
    pub name: String,
    /// The weekdays it clashes on, Monday as 0.
    pub days: Vec<usize>,
    /// Classes lost over the commitment's dates, when it has an end; a
    /// week's worth otherwise.
    pub lost: u32,
    /// Whether [`Clash::lost`] is over the whole commitment (it has an end).
    pub whole: bool,
    /// Classes it can still miss and stay over its line, when marked.
    pub safe: Option<u32>,
    /// Its line, in percent.
    pub line: u8,
    /// Whether it is a class, which keeps attendance, or another weekly
    /// thing, which is only planned around (ADR-0146).
    pub class: bool,
}

/// Everything [`weigh`] needs, gathered by `Session::what_if`.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Facts {
    /// What is being weighed.
    pub proposal: Proposal,
    /// The typical week, seven days.
    pub days: Vec<Day>,
    /// The courses it clashes with.
    pub clashes: Vec<Clash>,
    /// The exam's name and its local day, when one is set and still ahead.
    pub exam: Option<(String, i64)>,
    /// Study minutes before the exam as things are, and with the commitment,
    /// when there is an exam.
    pub exam_minutes: Option<(u32, u32)>,
    /// The gym's week, when there is an exercise plan: sessions it asks
    /// for, sessions that fit as things are, and with the commitment.
    pub gym: Option<(u32, u32, u32)>,
}

/// The answer.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Weighed {
    /// The verdict, in a sentence.
    pub said: String,
    /// What changes, a line each; the first says what was understood.
    pub lines: Vec<String>,
}

/// What to say when the hours were not said: nothing can be weighed yet.
pub fn incomplete(proposal: &Proposal) -> Weighed {
    Weighed {
        said: format!(
            "Say how long {} takes and it can be weighed against your week.",
            proposal.title
        ),
        lines: vec![
            "For example: \u{201c}what if I take the internship, weekdays 10 to 6\u{201d}, or \u{201c}20 hours a week\u{201d}.".to_owned(),
        ],
    }
}

/// Words the answer, most telling first: what was understood, the classes
/// it costs, the study a week, the spare time on the days it runs, the exam,
/// the gym and practice; at most [`crate::about::MOST_LINES`] lines.
pub fn weigh(facts: &Facts) -> Weighed {
    let p = &facts.proposal;
    let sum = |f: fn(&DayRead) -> u32, after: bool| -> u32 {
        facts.days.iter().map(|d| f(if after { &d.after } else { &d.before })).sum()
    };
    let study_before = sum(|d| d.room, false);
    let study_after = sum(|d| d.room, true);
    let (gym_before, gym_after) =
        facts.gym.map_or((0, 0), |(_, before, after)| (before, after));
    let running: Vec<&Day> = facts.days.iter().filter(|d| d.runs).collect();
    let spare = |after: bool| {
        running.iter().map(|d| if after { d.after.spare } else { d.before.spare }).min()
    };
    let tight = spare(true).is_some_and(|s| s < TIGHT_MINUTES);
    let late = running
        .iter()
        .any(|d| p.minutes.is_some_and(|m| p.start + i64::from(m) > d.before.bed));

    let mut lines = vec![p.said()];
    // A class it costs more of than attendance can absorb: over its dates,
    // or - with no end said - at once, or after the weeks it can absorb.
    let mut over: Option<(&Clash, Option<u32>)> = None;
    for clash in &facts.clashes {
        let when = days_words(&clash.days);
        let name = &clash.name;
        let line = clash.line;
        let lost = plural(clash.lost, "class", "classes");
        let said = match (clash.class, clash.safe, clash.whole) {
            (false, _, _) => format!("It overlaps {name} on {when}."),
            (true, None, _) => format!(
                "It clashes with {name} on {when}: {lost} {}. Mark its attendance to see what it can absorb.",
                if clash.whole { "over its dates" } else { "a week" }
            ),
            (true, Some(safe), true) if clash.lost > safe => {
                over = over.or(Some((clash, None)));
                format!(
                    "It clashes with {name} on {when}: {lost} over its dates, and {name} can miss only {safe} to stay at {line}%."
                )
            }
            (true, Some(safe), true) => format!(
                "It clashes with {name} on {when}: {lost} over its dates, within the {safe} {name} can miss to stay at {line}%."
            ),
            (true, Some(safe), false) => {
                over = over.or(Some((clash, Some(safe / clash.lost.max(1)))));
                format!(
                    "It clashes with {name} on {when}: {lost} a week, and {name} can miss {} more to stay at {line}%.",
                    if safe == 0 { "no".to_owned() } else { safe.to_string() }
                )
            }
        };
        lines.push(said);
    }
    lines.push(if study_after < study_before {
        format!(
            "Study drops from about {} a week to about {}.",
            hours(study_before),
            hours(study_after)
        )
    } else {
        format!("Your study keeps its {} a week.", hours(study_before))
    });
    if let (Some(before), Some(after)) = (spare(false), spare(true)) {
        if after < before {
            let days: Vec<usize> = running.iter().map(|d| weekday_of(d.day)).collect();
            lines.push(format!(
                "{} would leave {} free after study, down from {}{}.",
                capital(&days_words_dedup(&days)),
                crate::about::span(u64::from(after)),
                crate::about::span(u64::from(before)),
                if tight { ": tight, before travel" } else { "" }
            ));
        }
    }
    if let (Some((name, day)), Some((before, after))) = (&facts.exam, facts.exam_minutes) {
        let date = short_date(*day);
        lines.push(if after < before {
            format!(
                "Before {name} on {date}: about {} of study as things are, about {} with {}.",
                hours(before),
                hours(after),
                p.title
            )
        } else if p.from.is_some_and(|from| from > *day) {
            format!("{name} on {date} comes before {} starts.", p.title)
        } else {
            format!("Before {name} on {date}: still about {} of study.", hours(before))
        });
    }
    if gym_before > 0 {
        lines.push(if gym_after < gym_before {
            format!(
                "Only {} of the gym's {} would fit that week.",
                gym_after,
                plural(gym_before, "session", "sessions")
            )
        } else {
            format!("The gym keeps its {}.", plural(gym_before, "session", "sessions"))
        });
    }
    if late {
        lines.push(format!("It runs past your bedtime on {}.", days_words(&p.days)));
    }
    lines.truncate(crate::about::MOST_LINES);

    let said = if let Some((clash, weeks)) = over {
        match weeks {
            Some(weeks) if weeks > 0 => format!(
                "Only for about {}: then {} would fall under {}%.",
                plural(weeks, "week", "weeks"),
                clash.name,
                clash.line
            ),
            _ => format!("Not as things are: {} would fall under {}%.", clash.name, clash.line),
        }
    } else if study_after < study_before {
        format!(
            "It fits, with less study: about {} a week instead of {}.",
            hours(study_after),
            hours(study_before)
        )
    } else if gym_after < gym_before {
        format!(
            "It fits, but the gym loses {}.",
            if gym_before - gym_after == 1 {
                "a session".to_owned()
            } else {
                format!("{} sessions", gym_before - gym_after)
            }
        )
    } else if tight || late {
        "It fits, but those days get tight.".to_owned()
    } else if running.is_empty() {
        format!("{} doesn't run in the week ahead, so nothing changes yet.", capital(&p.title))
    } else {
        "It fits around everything you have planned.".to_owned()
    };
    Weighed { said, lines }
}

// ---------------------------------------------------------------------------
// Words

fn capital(s: &str) -> String {
    let mut c = s.chars();
    c.next()
        .map_or_else(String::new, |first| first.to_uppercase().collect::<String>() + c.as_str())
}

fn plural(n: u32, one: &str, many: &str) -> String {
    format!("{n} {}", if n == 1 { one } else { many })
}

/// Minutes as rounded hours, the way a week is talked about: "45 min",
/// "3 h 30 min" to the quarter hour under ten hours, "12 h" above.
fn hours(minutes: u32) -> String {
    if minutes < 600 {
        // To the quarter hour.
        crate::about::span(u64::from((minutes + 7) / 15 * 15))
    } else {
        format!("{} h", (minutes + 30) / 60)
    }
}

fn short_date(day: i64) -> String {
    let (_, month, date) = crate::dates::civil_of(day);
    format!("{date} {}", MONTH_SHORT[(month as usize).saturating_sub(1) % 12])
}

/// Weekdays in words: "weekdays", "weekends", "every day", "Mondays",
/// "Mon, Wed and Fri".
pub fn days_words(days: &[usize]) -> String {
    match days {
        [] => "no days".to_owned(),
        [0, 1, 2, 3, 4] => "weekdays".to_owned(),
        [5, 6] => "weekends".to_owned(),
        [0, 1, 2, 3, 4, 5, 6] => "every day".to_owned(),
        [one] => format!("{}s", weekday_name(*one)),
        many => {
            let names: Vec<&str> = many.iter().map(|d| &weekday_name(*d)[..3]).collect();
            match names.split_last() {
                Some((last, rest)) => format!("{} and {last}", rest.join(", ")),
                None => String::new(),
            }
        }
    }
}

fn days_words_dedup(days: &[usize]) -> String {
    let mut days = days.to_vec();
    days.sort_unstable();
    days.dedup();
    days_words(&days)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Thursday 12 Nov 2026, as a local day.
    fn today() -> i64 {
        crate::dates::civil_day(2026, 11, 12).unwrap()
    }

    fn read_it(text: &str) -> Proposal {
        read(text, today()).unwrap_or_else(|| panic!("not read as a what-if: {text}"))
    }

    #[test]
    fn an_internship_with_days_hours_and_dates_is_read_whole() {
        let p =
            read_it("What if I take the internship, Mon-Fri 10 to 6, from 1 Dec until 31 Jan?");
        assert_eq!(p.title, "the internship");
        assert_eq!(p.days, vec![0, 1, 2, 3, 4]);
        assert_eq!((p.start, p.minutes), (10 * 60, Some(8 * 60)));
        assert!(!p.assumed);
        assert_eq!(p.from, crate::dates::civil_day(2026, 12, 1));
        assert_eq!(p.until, crate::dates::civil_day(2027, 1, 31));
        assert_eq!(p.said(), "The internship: weekdays, 10:00 am to 6:00 pm, 1 Dec to 31 Jan.");
    }

    #[test]
    fn hours_a_week_are_spread_over_weekdays_from_an_assumed_ten_oclock() {
        let p = read_it("what if I take an internship 20 hours a week");
        assert_eq!(p.title, "the internship");
        assert_eq!(p.days, vec![0, 1, 2, 3, 4]);
        assert_eq!((p.start, p.minutes), (ASSUMED_START, Some(4 * 60)));
        assert!(p.assumed);
        assert!(p.said().ends_with("so it is taken from 10 am."), "{}", p.said());
    }

    #[test]
    fn evening_coaching_on_three_named_days_is_the_evening() {
        let p = read_it("if I join coaching mon wed fri 6 to 9");
        assert_eq!(p.title, "the coaching");
        assert_eq!(p.days, vec![0, 2, 4]);
        assert_eq!((p.start, p.minutes), (18 * 60, Some(3 * 60)));
    }

    #[test]
    fn a_weekend_job_with_am_and_pm_and_a_span_in_weeks() {
        let p = read_it("should I take a part time job on weekends 9am to 5pm for 8 weeks");
        assert_eq!(p.title, "the part time job");
        assert_eq!(p.days, vec![5, 6]);
        assert_eq!((p.start, p.minutes), (9 * 60, Some(8 * 60)));
        assert_eq!(p.from, None);
        assert_eq!(p.until, Some(today() + 55));
    }

    #[test]
    fn an_end_with_pm_decides_which_half_the_start_is() {
        assert_eq!(time_range(&crate::about::words_of("4 to 8pm")), Some((16 * 60, 20 * 60)));
        assert_eq!(time_range(&crate::about::words_of("10 to 6pm")), Some((10 * 60, 18 * 60)));
        assert_eq!(time_range(&crate::about::words_of("9 to 5")), Some((9 * 60, 17 * 60)));
        assert_eq!(
            time_range(&crate::about::words_of("10:30 to 1:30")),
            Some((10 * 60 + 30, 13 * 60 + 30))
        );
    }

    #[test]
    fn a_date_after_until_is_not_an_end_time() {
        let p = read_it("what if I start the job weekdays 2 hours a day until 31 jan");
        assert_eq!(p.minutes, Some(120));
        assert!(p.assumed);
        assert_eq!(p.until, crate::dates::civil_day(2027, 1, 31));
    }

    #[test]
    fn three_days_a_week_are_spread_monday_wednesday_friday() {
        let p = read_it("what if I do volunteering 3 days a week 4 hours a day");
        assert_eq!(p.title, "the volunteering");
        assert_eq!(p.days, vec![0, 2, 4]);
        assert_eq!(p.minutes, Some(240));
    }

    #[test]
    fn a_month_from_a_date_ends_the_day_before_the_same_date() {
        let p =
            read_it("what if I join the internship weekdays 10 to 5 from 15 dec for 2 months");
        assert_eq!(p.from, crate::dates::civil_day(2026, 12, 15));
        assert_eq!(p.until, crate::dates::civil_day(2027, 2, 14));
    }

    #[test]
    fn without_hours_nothing_is_weighed_and_the_answer_asks_for_them() {
        let p = read_it("what if I take the internship");
        assert_eq!(p.minutes, None);
        let told = incomplete(&p);
        assert!(told.said.contains("Say how long the internship takes"), "{}", told.said);
    }

    #[test]
    fn questions_without_a_commitment_are_not_what_ifs() {
        for text in [
            "what if I miss Physics tomorrow",
            "can I miss Physics",
            "if I skip the gym",
            "what's next",
            "should I take a break",
            "remind me to take the internship form tomorrow",
        ] {
            assert!(read(text, today()).is_none(), "read as a what-if: {text}");
        }
        assert!(read("can I take a job 20 hours a week", today()).is_some());
    }

    fn day(day: i64, runs: bool, before: (u32, u32, u32), after: (u32, u32, u32)) -> Day {
        let read = |(room, spare, _): (u32, u32, u32)| DayRead { room, spare, bed: 23 * 60 };
        Day { day, before: read(before), after: read(after), runs }
    }

    fn facts(days: Vec<Day>, clashes: Vec<Clash>) -> Facts {
        Facts {
            proposal: read_it("what if I take the internship weekdays 10 to 6"),
            days,
            clashes,
            exam: None,
            exam_minutes: None,
            gym: None,
        }
    }

    /// A Monday, as a local day.
    fn monday() -> i64 {
        crate::dates::civil_day(2026, 11, 16).unwrap()
    }

    #[test]
    fn a_commitment_that_costs_only_free_time_fits_and_says_what_is_left() {
        let days = (0..7)
            .map(|d| {
                let runs = d < 5;
                let after = if runs { (120, 150, 0) } else { (120, 600, 0) };
                day(monday() + d, runs, (120, 600, 0), after)
            })
            .collect();
        let w = weigh(&facts(days, Vec::new()));
        assert_eq!(w.said, "It fits around everything you have planned.");
        assert!(
            w.lines.contains(&"Your study keeps its 14 h a week.".to_owned()),
            "{:?}",
            w.lines
        );
        assert!(
            w.lines.contains(
                &"Weekdays would leave 2 h 30 min free after study, down from 10 h.".to_owned()
            ),
            "{:?}",
            w.lines
        );
        assert!(!w.lines.iter().any(|l| l.contains("gym")), "no gym line without sessions");
    }

    #[test]
    fn less_room_to_study_is_the_verdict_and_a_tight_day_is_named() {
        let days = (0..7)
            .map(|d| {
                let runs = d < 5;
                let after = if runs { (60, 30, 0) } else { (120, 600, 0) };
                day(monday() + d, runs, (120, 400, 0), after)
            })
            .collect();
        let w = weigh(&facts(days, Vec::new()));
        assert_eq!(w.said, "It fits, with less study: about 9 h a week instead of 14 h.");
        assert!(
            w.lines.iter().any(|l| l.ends_with(": tight, before travel.")),
            "{:?}",
            w.lines
        );
    }

    #[test]
    fn a_clash_beyond_what_attendance_can_absorb_does_not_fit() {
        let days =
            (0..7).map(|d| day(monday() + d, d < 5, (120, 400, 0), (120, 200, 0))).collect();
        let clash = Clash {
            name: "Physics".to_owned(),
            days: vec![1],
            lost: 8,
            whole: true,
            safe: Some(3),
            line: 75,
            class: true,
        };
        let w = weigh(&facts(days, vec![clash]));
        assert_eq!(w.said, "Not as things are: Physics would fall under 75%.");
        assert_eq!(
            w.lines[1],
            "It clashes with Physics on Tuesdays: 8 classes over its dates, and Physics can miss only 3 to stay at 75%."
        );
    }

    #[test]
    fn the_gym_losing_a_session_is_said_and_so_is_the_exam() {
        let days =
            (0..7).map(|d| day(monday() + d, d < 5, (120, 400, 0), (120, 200, 0))).collect();
        let mut f = facts(days, Vec::new());
        f.gym = Some((3, 3, 2));
        f.exam = Some(("CAT".to_owned(), crate::dates::civil_day(2026, 11, 29).unwrap()));
        f.exam_minutes = Some((40 * 60, 40 * 60));
        let w = weigh(&f);
        assert_eq!(w.said, "It fits, but the gym loses a session.");
        assert!(w
            .lines
            .contains(&"Only 2 of the gym's 3 sessions would fit that week.".to_owned()));
        assert!(w
            .lines
            .contains(&"Before CAT on 29 Nov: still about 40 h of study.".to_owned()));
    }

    #[test]
    fn an_open_ended_clash_says_how_many_weeks_attendance_can_absorb() {
        let days =
            (0..7).map(|d| day(monday() + d, d < 5, (120, 400, 0), (120, 200, 0))).collect();
        let clash = |safe| Clash {
            name: "Physics".to_owned(),
            days: vec![1],
            lost: 1,
            whole: false,
            safe: Some(safe),
            line: 75,
            class: true,
        };
        let w = weigh(&facts(days, vec![clash(3)]));
        assert_eq!(w.said, "Only for about 3 weeks: then Physics would fall under 75%.");
        assert_eq!(
            w.lines[1],
            "It clashes with Physics on Tuesdays: 1 class a week, and Physics can miss 3 more to stay at 75%."
        );
        let days =
            (0..7).map(|d| day(monday() + d, d < 5, (120, 400, 0), (120, 200, 0))).collect();
        assert_eq!(
            weigh(&facts(days, vec![clash(0)])).said,
            "Not as things are: Physics would fall under 75%."
        );
    }

    #[test]
    fn a_weekly_thing_that_is_not_a_class_is_only_overlapped() {
        let days =
            (0..7).map(|d| day(monday() + d, d < 5, (120, 400, 0), (120, 200, 0))).collect();
        let clash = Clash {
            name: "Choir".to_owned(),
            days: vec![2],
            lost: 1,
            whole: false,
            safe: None,
            line: 75,
            class: false,
        };
        let w = weigh(&facts(days, vec![clash]));
        assert_eq!(w.lines[1], "It overlaps Choir on Wednesdays.");
        assert_eq!(w.said, "It fits around everything you have planned.");
    }

    #[test]
    fn days_are_said_as_people_say_them() {
        assert_eq!(days_words(&[0, 1, 2, 3, 4]), "weekdays");
        assert_eq!(days_words(&[5, 6]), "weekends");
        assert_eq!(days_words(&[1]), "Tuesdays");
        assert_eq!(days_words(&[0, 2, 4]), "Mon, Wed and Fri");
    }

    #[test]
    fn what_if_counts_work_hours_as_taken() {
        let day = 20_000;
        let hour = 3_600_000;
        let midnight = day * 86_400_000;
        let stretch = |from: i64, to: i64| crate::day::WorkStretch {
            starts: Timestamp::from_millis(midnight + from * hour),
            ends: Timestamp::from_millis(midnight + to * hour),
            said: String::new(),
        };
        let free = Plan { wake: 7 * 60, bed: 23 * 60, ..Plan::default() };
        assert_eq!(read_plan(&free, day, 0, None).spare, 16 * 60);
        let nine_to_six = Plan { work_hours: vec![stretch(9, 18)], ..free.clone() };
        assert_eq!(read_plan(&nine_to_six, day, 0, None).spare, 7 * 60);
        // A night shift begun at ten the evening before takes only what it
        // still runs after waking: seven to eight.
        let night = Plan { work_hours: vec![stretch(-2, 8)], ..free };
        assert_eq!(read_plan(&night, day, 0, None).spare, 15 * 60);
    }
}
