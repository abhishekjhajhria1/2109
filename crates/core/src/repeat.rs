//! How a repeating task comes round again (ADR-0211).
//!
//! A repeat is a rule on a task - rent on the 1st, a recharge every 28 days,
//! medicine three times a day for five days - and every time it falls on is
//! derived here from three things the log holds: the task's first time, the
//! rule, and the ticks so far. Nothing here reads a clock: the tasks
//! projection folds ticks with the ops' own `at`, and the local calendar is
//! the one the rule was written in (`Repeat::utc_offset_minutes`), so a
//! rebuild gives the same dates on every device (I-2).
//!
//! Two kinds of rhythm, because two kinds of thing repeat:
//!
//! - **Owed** (`from_done: false`): rent, a fee, an EMI. Each time is owed, so
//!   a tick moves on by exactly one time, however late it came: paying
//!   November's rent on 3 December leaves December's still due.
//! - **From when it was done** (`from_done: true`): a recharge, a habit, a
//!   dose. A missed time is not owed twice, so the next time is the first one
//!   after the tick - and for *every 28 days*, 28 days from the day it was
//!   done, as Todoist's `every!` counts.
//!
//! [`read`] finds the words that say a repeat in what the reader typed or
//! said - *every month*, *har mahine 5 ko*, *three times a day for five
//! days* - and leaves the rest for the intention reader.

use crate::butler::{date_words, local_day, local_instant};
use crate::dates::{civil_of, days_in};
use crate::life::clock;
use crate::op::{Ends, Every, Repeat};
use crate::time::Timestamp;

const MINUTE_MS: i64 = 60_000;
const DAY_MS: i64 = 86_400_000;

/// The last minute of a day: the time a task said with a day and no time is
/// due at (`Intention::due`). A repeat due then says no time in its words.
const LAST_MINUTE: i64 = 24 * 60 - 1;

/// How far ahead a calendar rhythm is searched for its next day: a yearly
/// repeat on the 29th of February is the longest wait there is.
const LOOK_AHEAD_DAYS: i64 = 366 * 4 + 31;

/// The weekday of a day number, Monday 0 to Sunday 6. 1 January 1970 was a
/// Thursday.
fn weekday(day: i64) -> u32 {
    (day + 3).rem_euclid(7) as u32
}

/// The local minute past midnight of an instant.
fn minute_of(instant: Timestamp, utc_offset_minutes: i16) -> i64 {
    (instant.as_millis() + i64::from(utc_offset_minutes) * MINUTE_MS).rem_euclid(DAY_MS)
        / MINUTE_MS
}

/// The times of day a repeat falls at, sorted and without repeats: the ones
/// it names, or the time of day its first time was at.
fn slots(rule: &Repeat, first: Timestamp) -> Vec<i64> {
    let mut at: Vec<i64> = match &rule.every {
        Every::Day { at } => {
            at.iter().map(|m| i64::from(*m)).filter(|m| *m < 24 * 60).collect()
        }
        _ => Vec::new(),
    };
    if at.is_empty() {
        at.push(minute_of(first, rule.utc_offset_minutes));
    }
    at.sort_unstable();
    at.dedup();
    at
}

/// The weekdays of a weekly rhythm as bits, Monday 1 to Sunday 64: the ones
/// it names, or the weekday of its first time.
fn week_bits(days: u8, first_day: i64) -> u8 {
    match days & 0x7f {
        0 => 1 << weekday(first_day),
        bits => bits,
    }
}

/// Whether a calendar rhythm falls on `day`. `Days` is not asked here: its
/// days are counted, not looked for.
fn falls_on(every: &Every, first_day: i64, day: i64) -> bool {
    match every {
        Every::Day { .. } | Every::Days { .. } => true,
        Every::Week { days } => week_bits(*days, first_day) & (1 << weekday(day)) != 0,
        Every::Month { day: date, months } => {
            let (year, month, of) = civil_of(day);
            let (first_year, first_month, first_of) = civil_of(first_day);
            let apart =
                (year * 12 + i64::from(month)) - (first_year * 12 + i64::from(first_month));
            let months = i64::from((*months).clamp(1, 12));
            if apart < 0 || apart % months != 0 {
                return false;
            }
            let wanted = if *date == 0 { first_of } else { u32::from(*date).min(31) };
            of == wanted.min(days_in(year, month))
        }
    }
}

/// The first time of `rule` after `t` - or at `t` when `inclusive` - never
/// before `first`, the series' first time. `None` only for a rule with no
/// time in the next four years, which none has.
fn next(rule: &Repeat, first: Timestamp, t: Timestamp, inclusive: bool) -> Option<Timestamp> {
    let offset = rule.utc_offset_minutes;
    let first_day = local_day(first, offset);
    let slots = slots(rule, first);
    let start = local_day(t, offset).max(first_day);
    let fits = |at: Timestamp| at >= first && (at > t || (inclusive && at == t));
    let on = |day: i64| slots.iter().map(move |slot| local_instant(day, *slot, offset));

    if let Every::Days { n } = rule.every {
        let n = i64::from(n.max(1));
        let k = (start - first_day + n - 1).div_euclid(n);
        return (k..k + 2).flat_map(|k| on(first_day + k * n)).find(|at| fits(*at));
    }
    (start..start + LOOK_AHEAD_DAYS)
        .filter(|day| falls_on(&rule.every, first_day, *day))
        .flat_map(on)
        .find(|at| fits(*at))
}

/// Where a series stands, from its first time and its ticks.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Standing {
    /// The time that is current: the next to do, or the last one when the
    /// series has ended.
    pub at: Timestamp,
    /// Whether the series is over: its `ends` has been reached.
    pub ended: bool,
}

/// Where a series stands after `ticks`, the times done so far in log order
/// (when each was done), with `before` ticks from before its last edit
/// counted towards `Ends::After`.
///
/// `None` only for a rule that never falls, which [`next`] says none does.
pub fn standing(
    rule: &Repeat,
    first: Timestamp,
    ticks: &[Timestamp],
    before: u32,
) -> Option<Standing> {
    let offset = rule.utc_offset_minutes;
    let mut at = next(rule, first, first, true)?;
    let mut last = at;
    for done in ticks {
        last = at;
        at = match (rule.from_done, &rule.every) {
            (true, Every::Days { n }) => {
                // Counted from the day it was done, at the series' time of
                // day: a recharge done on the 3rd for 28 days is due the 31st.
                let day = local_day(*done, offset) + i64::from((*n).max(1));
                let slot = slots(rule, first)[0];
                local_instant(day, slot, offset)
            }
            (true, _) => next(rule, first, at.max(*done), false)?,
            (false, _) => next(rule, first, at, false)?,
        };
    }
    let count = before.saturating_add(u32::try_from(ticks.len()).unwrap_or(u32::MAX));
    let ended = match &rule.ends {
        Some(Ends::After { times }) => count >= u32::from((*times).max(1)),
        Some(Ends::On { at: end }) => at > *end,
        None => false,
    };
    Some(Standing { at: if ended && !ticks.is_empty() { last } else { at }, ended })
}

/// An ordinal day of the month: *1st*, *22nd*, *13th*.
fn ordinal(day: u32) -> String {
    let suffix = match (day % 10, day % 100) {
        (_, 11..=13) => "th",
        (1, _) => "st",
        (2, _) => "nd",
        (3, _) => "rd",
        _ => "th",
    };
    format!("{day}{suffix}")
}

/// A list in words: *Monday*, *Monday and Thursday*, *8:00 am, 2:00 pm and
/// 8:00 pm*.
fn listed(items: &[String]) -> String {
    match items.split_last() {
        None => String::new(),
        Some((last, [])) => last.clone(),
        Some((last, rest)) => format!("{} and {last}", rest.join(", ")),
    }
}

/// The weekday names, Monday first.
const WEEKDAYS: [&str; 7] =
    ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];

/// How a repeat reads under a task's title: *Every month on the 1st*, *Every
/// Monday and Thursday*, *3 times a day: 8:00 am, 2:00 pm and 8:00 pm, until
/// Friday 19 December*, *Every 28 days after it's done*. `done` is how many
/// times have been done, for *2 more times*.
pub fn words(rule: &Repeat, first: Timestamp, done: u32) -> String {
    let offset = rule.utc_offset_minutes;
    let first_day = local_day(first, offset);
    let times = slots(rule, first);
    let timed = |minute: i64| (minute != LAST_MINUTE).then(|| clock(minute));
    let at_time = || match times.as_slice() {
        [one] => timed(*one).map(|t| format!(" at {t}")).unwrap_or_default(),
        _ => String::new(),
    };
    let mut said = match &rule.every {
        Every::Day { .. } if times.len() > 1 => {
            let clocks: Vec<String> = times.iter().map(|m| clock(*m)).collect();
            format!("{} times a day: {}", times.len(), listed(&clocks))
        }
        Every::Day { .. } | Every::Days { n: 1 } => format!("Every day{}", at_time()),
        Every::Week { days } => {
            let bits = week_bits(*days, first_day);
            let named = match bits {
                0x7f => "day".to_owned(),
                0x1f => "weekday".to_owned(),
                0x60 => "weekend".to_owned(),
                _ => {
                    let names: Vec<String> = (0..7)
                        .filter(|d| bits & (1 << d) != 0)
                        .map(|d| WEEKDAYS[d].to_owned())
                        .collect();
                    listed(&names)
                }
            };
            format!("Every {named}{}", at_time())
        }
        Every::Month { day, months } => {
            let (_, month, of) = civil_of(first_day);
            let date = if *day == 0 { of } else { u32::from(*day) };
            match (*months).clamp(1, 12) {
                1 => format!("Every month on the {}{}", ordinal(date), at_time()),
                12 => {
                    let name = date_words(first_day);
                    let month_name = name.rsplit(' ').next().unwrap_or_default();
                    let _ = month;
                    format!("Every year on {date} {month_name}{}", at_time())
                }
                n => format!("Every {n} months on the {}{}", ordinal(date), at_time()),
            }
        }
        Every::Days { n: 2 } => format!("Every other day{}", at_time()),
        // A recharge is *every 28 days*, a lab is *every 2 weeks*: counted
        // from when it was done, a rhythm reads in days.
        Every::Days { n } if n % 7 == 0 && *n > 7 && !rule.from_done => {
            format!("Every {} weeks{}", n / 7, at_time())
        }
        Every::Days { n: 7 } if !rule.from_done => format!("Every week{}", at_time()),
        Every::Days { n } => format!("Every {n} days{}", at_time()),
    };
    if rule.from_done && matches!(rule.every, Every::Days { n } if n > 2) {
        said.push_str(" after it's done");
    }
    match &rule.ends {
        Some(Ends::On { at }) => {
            said.push_str(&format!(", until {}", date_words(local_day(*at, offset))));
        }
        Some(Ends::After { times }) => match u32::from((*times).max(1)).saturating_sub(done) {
            0 => {}
            1 => said.push_str(", once more"),
            left => said.push_str(&format!(", {left} more times")),
        },
        None => {}
    }
    said
}

// ---------------------------------------------------------------------------
// Reading a repeat out of words

/// How long a repeat said in words runs: *for five days*, *2 hafte tak*.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Lasting {
    /// This many days, counted from the first one.
    Days(u16),
    /// This many times.
    Times(u16),
}

/// A repeat found in words.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Read {
    /// The rhythm.
    pub every: Every,
    /// Whether it counts from when it was done (see the module's header).
    pub from_done: bool,
    /// How long, when the words said.
    pub lasting: Option<Lasting>,
    /// The words that said it, as written: *every month on the 1st*.
    pub said: String,
    /// The words with those taken out, for the rest of the reading.
    pub left: String,
}

/// One word of the text: as written, and lower-cased without the commas and
/// full stops around it, for matching.
struct Word<'a> {
    written: &'a str,
    plain: String,
}

fn words_of(text: &str) -> Vec<Word<'_>> {
    text.split_whitespace()
        .map(|written| Word {
            written,
            plain: written
                .trim_matches(|c: char| matches!(c, ',' | '.' | ';' | '!' | '?' | '(' | ')'))
                .to_lowercase(),
        })
        .collect()
}

/// A small number in figures or in words, English or Hindi: *3*, *three*,
/// *teen*.
fn number(word: &str) -> Option<u16> {
    if let Ok(n) = word.parse::<u16>() {
        return Some(n);
    }
    Some(match word {
        "one" | "a" | "an" | "ek" => 1,
        "two" | "do" => 2,
        "three" | "teen" => 3,
        "four" | "char" | "chaar" => 4,
        "five" | "paanch" | "panch" => 5,
        "six" | "chhe" | "che" => 6,
        "seven" | "saat" => 7,
        "eight" | "aath" => 8,
        "nine" | "nau" => 9,
        "ten" | "das" => 10,
        "fourteen" => 14,
        "fifteen" => 15,
        "twenty" => 20,
        "thirty" => 30,
        _ => return None,
    })
}

/// A day of the month: *1st*, *22nd*, *5*, *the 5th*.
fn day_of_month(word: &str) -> Option<u8> {
    let digits = word.trim_end_matches(|c: char| c.is_ascii_alphabetic());
    let suffix = &word[digits.len()..];
    if !matches!(suffix, "" | "st" | "nd" | "rd" | "th") {
        return None;
    }
    digits.parse::<u8>().ok().filter(|d| (1..=31).contains(d))
}

/// A weekday name, English or Hindi, singular or plural: Monday 0.
fn weekday_named(word: &str) -> Option<u32> {
    let word = word.strip_suffix('s').filter(|w| w.len() >= 3).unwrap_or(word);
    Some(match word {
        "monday" | "mon" | "somvar" | "somwar" => 0,
        "tuesday" | "tue" | "tues" | "mangalvar" | "mangalwar" => 1,
        "wednesday" | "wed" | "budhvar" | "budhwar" => 2,
        "thursday" | "thu" | "thur" | "thurs" | "guruvar" | "guruwar" | "brihaspativar" => 3,
        "friday" | "fri" | "shukravar" | "shukrawar" => 4,
        "saturday" | "sat" | "shanivar" | "shaniwar" => 5,
        "sunday" | "sun" | "ravivar" | "raviwar" | "itwar" => 6,
        _ => return None,
    })
}

/// The default times for a dose said as *N times a day*: breakfast, lunch and
/// dinner for three, the reader's to change.
fn doses(n: u16) -> Vec<u16> {
    match n {
        0 | 1 => Vec::new(),
        2 => vec![9 * 60, 21 * 60],
        3 => vec![8 * 60, 14 * 60, 20 * 60],
        4 => vec![8 * 60, 12 * 60, 16 * 60, 20 * 60],
        _ => vec![8 * 60, 11 * 60, 14 * 60, 17 * 60, 20 * 60],
    }
}

/// A rhythm found at word `i`: what it is, whether it counts from done, and
/// the index after it.
fn rhythm_at(w: &[Word<'_>], i: usize) -> Option<(Every, bool, usize)> {
    let at = |j: usize| w.get(j).map(|word| word.plain.as_str());
    let is = |j: usize, any: &[&str]| at(j).is_some_and(|word| any.contains(&word));
    let day = || Every::Day { at: Vec::new() };
    let month = |months: u8| Every::Month { day: 0, months };

    // N times a day: *three times a day*, *twice daily*, *din mein 3 baar*.
    if is(i, &["din"]) && is(i + 1, &["mein", "me", "main"]) {
        if let Some(n) = at(i + 2).and_then(number) {
            if is(i + 3, &["baar", "bar", "times"]) {
                return Some((Every::Day { at: doses(n) }, true, i + 4));
            }
        }
    }
    let times = match at(i) {
        Some("once") => Some((1, i + 1)),
        Some("twice") => Some((2, i + 1)),
        Some("thrice") => Some((3, i + 1)),
        Some(word) => number(word)
            .filter(|_| is(i + 1, &["times", "time", "baar", "bar"]))
            .map(|n| (n, i + 2)),
        None => None,
    };
    if let Some((n, after)) = times {
        if is(after, &["a", "per", "every"]) && is(after + 1, &["day"]) {
            return Some((Every::Day { at: doses(n) }, true, after + 2));
        }
        if is(after, &["daily"]) {
            return Some((Every::Day { at: doses(n) }, true, after + 1));
        }
        if n == 1 && is(after, &["a", "per", "every"]) {
            match at(after + 1) {
                Some("week") => return Some((Every::Week { days: 0 }, false, after + 2)),
                Some("month") => return Some((month(1), false, after + 2)),
                Some("year") => return Some((month(12), false, after + 2)),
                _ => {}
            }
        }
    }

    match at(i)? {
        "daily" | "everyday" | "roz" | "rozana" | "roj" | "rojana" => {
            return Some((day(), true, i + 1))
        }
        "weekly" => return Some((Every::Week { days: 0 }, false, i + 1)),
        "monthly" => return Some((month(1), false, i + 1)),
        "quarterly" => return Some((month(3), false, i + 1)),
        "yearly" | "annually" => return Some((month(12), false, i + 1)),
        "fortnightly" => return Some((Every::Days { n: 14 }, false, i + 1)),
        "har" => {
            return match at(i + 1)? {
                "din" | "roz" | "day" => Some((day(), true, i + 2)),
                "hafte" | "hafta" | "week" => Some((Every::Week { days: 0 }, false, i + 2)),
                "mahine" | "mahina" | "month" => Some((month(1), false, i + 2)),
                "saal" | "year" => Some((month(12), false, i + 2)),
                other => {
                    weekday_named(other).map(|d| (Every::Week { days: 1 << d }, false, i + 2))
                }
            }
        }
        "every" | "each" => {}
        "alternate" if is(i + 1, &["day", "days"]) => {
            return Some((Every::Days { n: 2 }, true, i + 2))
        }
        // *mondays and thursdays*, *on fridays*: a weekday said in the plural.
        plural if plural.ends_with('s') && plural.len() > 4 => {
            let first = weekday_named(plural)?;
            let mut bits = 1u8 << first;
            let mut j = i + 1;
            while is(j, &["and", "&"]) || at(j).is_some_and(|word| word.ends_with('s')) {
                let k = if is(j, &["and", "&"]) { j + 1 } else { j };
                match at(k).filter(|word| word.ends_with('s')).and_then(weekday_named) {
                    Some(d) => {
                        bits |= 1 << d;
                        j = k + 1;
                    }
                    None => break,
                }
            }
            return Some((Every::Week { days: bits }, false, j));
        }
        _ => return None,
    }

    // After *every* or *each*.
    let next = i + 1;
    if is(next, &["single"]) && is(next + 1, &["day"]) {
        return Some((day(), true, next + 2));
    }
    match at(next)? {
        "day" | "morning" | "evening" | "night" => return Some((day(), true, next + 1)),
        "week" => return Some((Every::Week { days: 0 }, false, next + 1)),
        "month" => return Some((month(1), false, next + 1)),
        "year" => return Some((month(12), false, next + 1)),
        "fortnight" => return Some((Every::Days { n: 14 }, false, next + 1)),
        "weekday" => return Some((Every::Week { days: 0x1f }, false, next + 1)),
        "weekend" => return Some((Every::Week { days: 0x60 }, false, next + 1)),
        "other" | "alternate" | "second" if is(next + 1, &["day"]) => {
            return Some((Every::Days { n: 2 }, true, next + 2))
        }
        _ => {}
    }
    if let Some(n) = at(next).and_then(number).filter(|n| *n >= 1) {
        return match at(next + 1)? {
            "days" | "day" => Some((Every::Days { n }, true, next + 2)),
            "weeks" | "week" => Some((Every::Days { n: n.saturating_mul(7) }, false, next + 2)),
            "months" | "month" => {
                let months = u8::try_from(n.min(12)).unwrap_or(12);
                Some((month(months), false, next + 2))
            }
            "years" | "year" if n == 1 => Some((month(12), false, next + 2)),
            _ => None,
        };
    }
    // *every monday*, *every mon, wed and fri*.
    let first = weekday_named(at(next)?)?;
    let mut bits = 1u8 << first;
    let mut j = next + 1;
    loop {
        let k = if is(j, &["and", "&", ","]) { j + 1 } else { j };
        match at(k).and_then(weekday_named) {
            Some(d) => {
                bits |= 1 << d;
                j = k + 1;
            }
            None => break,
        }
    }
    Some((Every::Week { days: bits }, false, j))
}

/// Finds the words that say a repeat. `None` when none do.
pub fn read(text: &str) -> Option<Read> {
    let w = words_of(text);
    let at = |j: usize| w.get(j).map(|word| word.plain.as_str());
    let is = |j: usize, any: &[&str]| at(j).is_some_and(|word| any.contains(&word));

    let (start, mut every, from_done, mut end) =
        (0..w.len()).find_map(|i| rhythm_at(&w, i).map(|(e, f, end)| (i, e, f, end)))?;
    let mut start = start;

    // A day of the month, after the rhythm or before it: *every month on the
    // 1st*, *har mahine 5 ko*, *on the 5th of every month*, *1st of each
    // month*.
    // A yearly rhythm takes its day from the date said with it (*every year
    // on 14 March*), which the date reader finds in what is left.
    if let Every::Month { day, months: 0..=11 } = &mut every {
        let mut j = end;
        if is(j, &["on"]) {
            j += 1;
        }
        if is(j, &["the"]) {
            j += 1;
        }
        if let Some(d) = at(j).and_then(day_of_month) {
            *day = d;
            end = j + 1;
            if is(end, &["ko"]) {
                end += 1;
            }
        } else if start >= 1 && w[start - 1].plain.ends_with(char::is_alphabetic) {
            // *Pay rent on the 1st every month*: the day said just before
            // the rhythm. Only an ordinal (*1st*, *5th*) or *the 5*, so the
            // amount in *pay 500 every month* is never read as a date.
            if let Some(d) = day_of_month(&w[start - 1].plain) {
                *day = d;
                start -= 1;
                if start >= 1 && is(start - 1, &["the"]) {
                    start -= 1;
                }
                if start >= 1 && is(start - 1, &["on"]) {
                    start -= 1;
                }
            }
        } else if start >= 2 && is(start - 2, &["the"]) {
            if let Some(d) = day_of_month(&w[start - 1].plain) {
                *day = d;
                start -= 2;
                if start >= 1 && is(start - 1, &["on"]) {
                    start -= 1;
                }
            }
        }
        if start >= 2 && is(start - 1, &["of"]) && *day == 0 {
            if let Some(d) = at(start - 2).and_then(day_of_month) {
                *day = d;
                start -= 2;
                if start >= 1 && is(start - 1, &["the"]) {
                    start -= 1;
                }
                if start >= 1 && is(start - 1, &["on"]) {
                    start -= 1;
                }
            }
        }
    }
    // *on every monday*: the *on* goes with it.
    if start >= 1 && is(start - 1, &["on"]) {
        start -= 1;
    }

    // How long: *for five days*, *for 2 weeks*, *5 din tak*, *10 times*.
    let mut lasting = None;
    let mut cut = vec![(start, end)];
    for i in end.saturating_sub(1)..w.len() {
        let for_n = is(i, &["for"]).then(|| at(i + 1).and_then(number)).flatten();
        let (n, unit_at, from) = match for_n {
            Some(n) => (n, i + 2, i),
            None => match at(i).and_then(number) {
                Some(n) if i >= end => (n, i + 1, i),
                _ => continue,
            },
        };
        let (found, to) = match at(unit_at) {
            Some("day" | "days" | "din") => (Lasting::Days(n), unit_at + 1),
            Some("week" | "weeks" | "hafte" | "hafta") => {
                (Lasting::Days(n.saturating_mul(7)), unit_at + 1)
            }
            Some("month" | "months" | "mahine" | "mahina") => {
                (Lasting::Days(n.saturating_mul(30)), unit_at + 1)
            }
            Some("times") if for_n.is_some() || !is(unit_at + 1, &["a", "per", "daily"]) => {
                (Lasting::Times(n), unit_at + 1)
            }
            _ => continue,
        };
        let to = if is(to, &["tak"]) { to + 1 } else { to };
        lasting = Some(found);
        cut.push((from, to));
        break;
    }

    let said = w[start..end].iter().map(|word| word.written).collect::<Vec<_>>().join(" ");
    let left = w
        .iter()
        .enumerate()
        .filter(|(i, _)| !cut.iter().any(|(from, to)| (*from..*to).contains(i)))
        .map(|(_, word)| word.written)
        .collect::<Vec<_>>()
        .join(" ");
    Some(Read {
        every,
        from_done,
        lasting,
        said: said.trim_matches(|c: char| matches!(c, ',' | '.')).to_owned(),
        left,
    })
}

/// The first day a rhythm falls on at or after `today`, for words that said
/// a repeat and no date: the next Monday for *every Monday*, the coming 1st
/// for *rent on the 1st every month*, today for *every day*. `minute`, when
/// a time was said, moves a day whose time has passed to the next.
pub fn first_day(every: &Every, today: i64, now_minute: i64, minute: Option<i64>) -> i64 {
    let passed = |day: i64| day == today && minute.is_some_and(|m| m <= now_minute);
    match every {
        Every::Day { at } if minute.is_none() && !at.is_empty() => {
            if at.iter().any(|m| i64::from(*m) > now_minute) {
                today
            } else {
                today + 1
            }
        }
        Every::Day { .. } | Every::Days { .. } => {
            if passed(today) {
                today + 1
            } else {
                today
            }
        }
        Every::Week { days } => (today..today + 8)
            .find(|day| week_bits(*days, today) & (1 << weekday(*day)) != 0 && !passed(*day))
            .unwrap_or(today),
        Every::Month { day, .. } => (today..today + 63)
            .find(|d| {
                let (year, month, of) = civil_of(*d);
                let wanted = if *day == 0 { of } else { u32::from(*day) };
                of == wanted.min(days_in(year, month)) && !passed(*d)
            })
            .unwrap_or(today),
    }
}

/// The minute a dose rhythm's first time is at, when no time was said: the
/// first of its times still ahead today, or its first time tomorrow.
pub fn first_minute(every: &Every, first: i64, today: i64, now_minute: i64) -> Option<i64> {
    let Every::Day { at } = every else { return None };
    let mut at: Vec<i64> = at.iter().map(|m| i64::from(*m)).collect();
    at.sort_unstable();
    if first == today {
        at.iter().copied().find(|m| *m > now_minute).or_else(|| at.first().copied())
    } else {
        at.first().copied()
    }
}

/// The instant a lasting of days ends: the last minute of its last day.
pub fn last_instant(first_day: i64, days: u16, utc_offset_minutes: i16) -> Timestamp {
    let end = first_day + i64::from(days.max(1));
    Timestamp::from_millis(local_instant(end, 0, utc_offset_minutes).as_millis() - MINUTE_MS)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::dates::civil_day;

    const IST: i16 = 330;

    fn at(year: i64, month: u32, day: u32, hour: i64, minute: i64) -> Timestamp {
        local_instant(civil_day(year, month, day).expect("a day"), hour * 60 + minute, IST)
    }

    fn rule(every: Every, from_done: bool, ends: Option<Ends>) -> Repeat {
        Repeat { every, from_done, ends, utc_offset_minutes: IST }
    }

    fn after(rule: &Repeat, first: Timestamp, ticks: &[Timestamp]) -> Timestamp {
        standing(rule, first, ticks, 0).expect("falls").at
    }

    #[test]
    fn rent_on_the_1st_moves_one_month_per_tick_however_late_it_was_paid() {
        let rent = rule(Every::Month { day: 1, months: 1 }, false, None);
        let first = at(2026, 11, 1, 23, 59);
        assert_eq!(after(&rent, first, &[]), first);
        assert_eq!(after(&rent, first, &[at(2026, 11, 3, 10, 0)]), at(2026, 12, 1, 23, 59));
        // November's rent paid on 3 December leaves December's still due.
        assert_eq!(after(&rent, first, &[at(2026, 12, 3, 10, 0)]), at(2026, 12, 1, 23, 59));
    }

    #[test]
    fn the_31st_falls_on_the_last_day_of_a_shorter_month() {
        let fee = rule(Every::Month { day: 31, months: 1 }, false, None);
        let first = at(2027, 1, 31, 9, 0);
        let ticks = [at(2027, 1, 31, 9, 0)];
        assert_eq!(after(&fee, first, &ticks), at(2027, 2, 28, 9, 0));
        let ticks = [at(2027, 1, 31, 9, 0), at(2027, 2, 28, 9, 0)];
        assert_eq!(after(&fee, first, &ticks), at(2027, 3, 31, 9, 0), "and back to the 31st");
        // A leap year's February ends on the 29th.
        let first = at(2028, 1, 31, 9, 0);
        assert_eq!(after(&fee, first, &[first]), at(2028, 2, 29, 9, 0));
    }

    #[test]
    fn every_28_days_counts_from_a_late_recharge() {
        let recharge = rule(Every::Days { n: 28 }, true, None);
        let first = at(2026, 12, 1, 10, 0);
        // Recharged five days late, on the 6th: the next is 28 days on from
        // the 6th, not from the 1st.
        assert_eq!(after(&recharge, first, &[at(2026, 12, 6, 18, 0)]), at(2027, 1, 3, 10, 0));
    }

    #[test]
    fn a_dose_missed_is_not_owed_twice() {
        let doses = rule(Every::Day { at: vec![8 * 60, 14 * 60, 20 * 60] }, true, None);
        let first = at(2026, 12, 12, 8, 0);
        // The 8 am dose taken at 8:10: next is 2 pm.
        assert_eq!(after(&doses, first, &[at(2026, 12, 12, 8, 10)]), at(2026, 12, 12, 14, 0));
        // Taken late at 3 pm: 2 pm has passed, so the next is 8 pm, not 2 pm.
        assert_eq!(after(&doses, first, &[at(2026, 12, 12, 15, 0)]), at(2026, 12, 12, 20, 0));
        // The 8 pm dose rolls to 8 am tomorrow.
        let ticks = [at(2026, 12, 12, 8, 5), at(2026, 12, 12, 14, 5), at(2026, 12, 12, 20, 5)];
        assert_eq!(after(&doses, first, &ticks), at(2026, 12, 13, 8, 0));
    }

    #[test]
    fn a_course_for_five_days_ends_after_its_last_day() {
        let first_day = civil_day(2026, 12, 12).expect("a day");
        let end = last_instant(first_day, 5, IST);
        assert_eq!(end, at(2026, 12, 16, 23, 59));
        let doses =
            rule(Every::Day { at: vec![9 * 60, 21 * 60] }, true, Some(Ends::On { at: end }));
        let first = at(2026, 12, 12, 9, 0);
        let mut ticks = Vec::new();
        let mut moment = first;
        for _ in 0..10 {
            let now = standing(&doses, first, &ticks, 0).expect("falls");
            assert!(!now.ended, "ten doses over five days: {} so far", ticks.len());
            moment = now.at.max(moment);
            ticks.push(moment);
        }
        let over = standing(&doses, first, &ticks, 0).expect("falls");
        assert!(over.ended, "the eleventh would be on the sixth day");
        assert_eq!(over.at, at(2026, 12, 16, 21, 0), "an ended series stays on its last time");
    }

    #[test]
    fn a_series_ends_after_so_many_times() {
        let emi =
            rule(Every::Month { day: 5, months: 1 }, false, Some(Ends::After { times: 3 }));
        let first = at(2026, 12, 5, 23, 59);
        let two = [first, at(2027, 1, 5, 9, 0)];
        assert!(!standing(&emi, first, &two, 0).expect("falls").ended);
        assert!(
            standing(&emi, first, &two, 1).expect("falls").ended,
            "a tick before an edit counts"
        );
    }

    #[test]
    fn weekly_falls_on_its_named_days_and_a_first_time_off_the_rhythm_waits_for_it() {
        let gym = rule(Every::Week { days: 0b000_1001 }, false, None); // Monday and Thursday
        let first = at(2026, 12, 12, 18, 0); // a Saturday
        assert_eq!(after(&gym, first, &[]), at(2026, 12, 14, 18, 0), "the Monday after");
        assert_eq!(after(&gym, first, &[at(2026, 12, 14, 19, 0)]), at(2026, 12, 17, 18, 0));
    }

    #[test]
    fn a_birthday_comes_round_once_a_year() {
        let birthday = rule(Every::Month { day: 0, months: 12 }, false, None);
        let first = at(2027, 3, 14, 9, 0);
        assert_eq!(after(&birthday, first, &[first]), at(2028, 3, 14, 9, 0));
    }

    #[test]
    fn the_same_ticks_give_the_same_dates_every_time() {
        let rent = rule(Every::Month { day: 1, months: 1 }, false, None);
        let first = at(2026, 11, 1, 23, 59);
        let ticks = [at(2026, 11, 2, 9, 0), at(2026, 12, 2, 9, 0)];
        let once = standing(&rent, first, &ticks, 0);
        for _ in 0..3 {
            assert_eq!(standing(&rent, first, &ticks, 0), once);
        }
    }

    #[test]
    fn a_repeat_reads_as_a_person_would_say_it() {
        let first = at(2026, 12, 1, 23, 59);
        let say = |every: Every, from_done: bool, ends: Option<Ends>| {
            words(&rule(every, from_done, ends), first, 0)
        };
        assert_eq!(
            say(Every::Month { day: 1, months: 1 }, false, None),
            "Every month on the 1st"
        );
        assert_eq!(
            say(Every::Month { day: 22, months: 3 }, false, None),
            "Every 3 months on the 22nd"
        );
        assert_eq!(
            say(Every::Month { day: 0, months: 12 }, false, None),
            "Every year on 1 December"
        );
        assert_eq!(say(Every::Day { at: Vec::new() }, true, None), "Every day");
        assert_eq!(
            say(Every::Week { days: 0b000_1001 }, false, None),
            "Every Monday and Thursday"
        );
        assert_eq!(say(Every::Week { days: 0x1f }, false, None), "Every weekday");
        assert_eq!(say(Every::Days { n: 28 }, true, None), "Every 28 days after it's done");
        assert_eq!(say(Every::Days { n: 14 }, false, None), "Every 2 weeks");
        assert_eq!(
            say(
                Every::Day { at: vec![8 * 60, 14 * 60, 20 * 60] },
                true,
                Some(Ends::On { at: at(2026, 12, 16, 23, 59) })
            ),
            "3 times a day: 8:00 am, 2:00 pm and 8:00 pm, until Wednesday 16 December"
        );
        assert_eq!(
            words(
                &rule(
                    Every::Month { day: 5, months: 1 },
                    false,
                    Some(Ends::After { times: 3 })
                ),
                first,
                1
            ),
            "Every month on the 5th, 2 more times"
        );
        let timed = at(2026, 12, 13, 18, 0);
        assert_eq!(
            words(&rule(Every::Week { days: 0 }, false, None), timed, 0),
            "Every Sunday at 6:00 pm"
        );
    }

    fn read_of(text: &str) -> Read {
        read(text).unwrap_or_else(|| panic!("no repeat read in {text:?}"))
    }

    #[test]
    fn the_ways_a_repeat_is_said_are_read() {
        let month1 = Every::Month { day: 1, months: 1 };
        for (text, every, left) in [
            ("Pay rent on the 1st every month", month1.clone(), "Pay rent"),
            ("Pay 500 every month", Every::Month { day: 0, months: 1 }, "Pay 500"),
            ("Pay rent every month on the 1st", month1.clone(), "Pay rent"),
            ("pay rent on the 1st of every month", month1.clone(), "pay rent"),
            ("har mahine 5 ko mess fee", Every::Month { day: 5, months: 1 }, "mess fee"),
            ("Gym fees every 3 months", Every::Month { day: 0, months: 3 }, "Gym fees"),
            ("Recharge every 28 days", Every::Days { n: 28 }, "Recharge"),
            ("water the plants every other day", Every::Days { n: 2 }, "water the plants"),
            ("call Mum every Sunday at 6", Every::Week { days: 64 }, "call Mum at 6"),
            ("gym every mon, wed and fri", Every::Week { days: 0b001_0101 }, "gym"),
            (
                "lab record on mondays and thursdays",
                Every::Week { days: 0b000_1001 },
                "lab record",
            ),
            ("vitamin D daily", Every::Day { at: Vec::new() }, "vitamin D"),
            ("Call grandma every weekend", Every::Week { days: 0x60 }, "Call grandma"),
            (
                "Mom's birthday every year on 14 March",
                Every::Month { day: 0, months: 12 },
                "Mom's birthday on 14 March",
            ),
            ("roz 20 pushups", Every::Day { at: Vec::new() }, "20 pushups"),
        ] {
            let read = read_of(text);
            assert_eq!(read.every, every, "{text}");
            assert_eq!(read.left, left, "{text}");
        }
    }

    #[test]
    fn a_dose_and_how_long_it_lasts_are_read() {
        let read = read_of("antibiotic three times a day for five days");
        assert_eq!(read.every, Every::Day { at: vec![8 * 60, 14 * 60, 20 * 60] });
        assert!(read.from_done);
        assert_eq!(read.lasting, Some(Lasting::Days(5)));
        assert_eq!(read.left, "antibiotic");

        let read = read_of("cough syrup twice daily for a week");
        assert_eq!(read.every, Every::Day { at: vec![9 * 60, 21 * 60] });
        assert_eq!(read.lasting, Some(Lasting::Days(7)));
        assert_eq!(read.left, "cough syrup");

        let read = read_of("dawai din mein 3 baar 5 din tak");
        assert_eq!(read.every, Every::Day { at: vec![8 * 60, 14 * 60, 20 * 60] });
        assert_eq!(read.lasting, Some(Lasting::Days(5)));
        assert_eq!(read.left, "dawai");

        let read = read_of("EMI every month on the 5th for 12 times");
        assert_eq!(read.lasting, Some(Lasting::Times(12)));
        assert_eq!(read.left, "EMI");
    }

    #[test]
    fn words_that_only_look_like_a_repeat_are_not_one() {
        for text in [
            "Read chapter 5",
            "Revise the 3 times table",
            "Everyone submits the form",
            "Call Mom",
            "Buy 2 notebooks",
            "Submit by Friday",
        ] {
            assert_eq!(read(text), None, "{text}");
        }
    }

    #[test]
    fn the_first_day_is_the_next_one_the_rhythm_falls_on() {
        let saturday = civil_day(2026, 12, 12).expect("a day");
        let noon = 12 * 60;
        assert_eq!(first_day(&Every::Week { days: 1 }, saturday, noon, None), saturday + 2);
        assert_eq!(
            first_day(&Every::Month { day: 1, months: 1 }, saturday, noon, None),
            civil_day(2027, 1, 1).expect("a day")
        );
        assert_eq!(
            first_day(&Every::Day { at: Vec::new() }, saturday, noon, Some(9 * 60)),
            saturday + 1
        );
        assert_eq!(
            first_day(&Every::Day { at: Vec::new() }, saturday, noon, Some(18 * 60)),
            saturday
        );
        let doses = Every::Day { at: vec![8 * 60, 14 * 60, 20 * 60] };
        assert_eq!(first_day(&doses, saturday, 21 * 60, None), saturday + 1);
        assert_eq!(first_minute(&doses, saturday, saturday, noon), Some(14 * 60));
        assert_eq!(first_minute(&doses, saturday + 1, saturday, 21 * 60), Some(8 * 60));
    }
}
