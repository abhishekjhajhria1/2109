//! Work hours read from what the reader says (ADR-0192, plan Part 6c):
//! *"I work 9 to 6"*, *"my office is 10 am to 7 pm, Monday to Saturday"*,
//! *"night shift 10 pm to 6 am, Sunday to Thursday"*, *"mera office 9 se 6"*.
//!
//! **Strict on purpose.** A reading is offered for a tap and written as the
//! same `WorkHoursSet` Settings writes, so a wrong reading costs a wrong
//! week. Every word must be one this reader knows - a time, a day, a word
//! about work, or a word that only joins them - so *"I work 9 to 6 at
//! Infosys"* reads as nothing rather than as a guess, and *"I work out at
//! 6"* is not work at all. A bare pair of hours is taken only when
//! [`crate::life::shift_said`] would say it back bare: an office day begun
//! between 7 and 10 in the morning and over by 7 in the evening. *"11 to
//! 7"* and *"8 to 8"* need their am and pm.
//!
//! Nothing is stored here: the session offers the slots, and the reader's tap
//! appends them (rule 4).

use crate::op::{Weekday, WorkSlot};

const DAY: i32 = 24 * 60;

/// The longest one stretch of work may be, in minutes - `WorkSlot`'s own
/// limit.
const LONGEST: i32 = 16 * 60;

const WEEK: [Weekday; 7] = [
    Weekday::Mon,
    Weekday::Tue,
    Weekday::Wed,
    Weekday::Thu,
    Weekday::Fri,
    Weekday::Sat,
    Weekday::Sun,
];

/// The working week when no day is said: Monday to Friday.
const OFFICE_WEEK: [usize; 5] = [0, 1, 2, 3, 4];

/// Words that say the sentence is about work. One must be there.
const WORK: &[&str] = &["work", "works", "working", "office", "shift", "shifts", "duty", "job"];

/// Words that join or frame the rest and say nothing of their own.
const FILLER: &[&str] = &[
    "i",
    "im",
    "i'm",
    "my",
    "our",
    "we",
    "me",
    "usually",
    "normally",
    "generally",
    "typically",
    "mostly",
    "only",
    "just",
    "hours",
    "hour",
    "hrs",
    "timings",
    "timing",
    "time",
    "times",
    "are",
    "is",
    "am",
    "be",
    "from",
    "at",
    "the",
    "a",
    "an",
    "per",
    "each",
    "week",
    "on",
    "in",
    "of",
    "and",
    "starts",
    "start",
    "starting",
    "ends",
    "end",
    "ending",
    "it",
    "its",
    "it's",
    "between",
    "mera",
    "meri",
    "mere",
    "hai",
    "hain",
    "ka",
    "ki",
    "ke",
    "tak",
    "roz",
    "night",
    "day",
    "morning",
    "evening",
    "general",
];

/// Words that join two times, or two days: *9 to 6*, *Mon-Fri*, *9 se 6*.
const JOIN: &[&str] = &["to", "till", "until", "upto", "through", "thru", "se", "-", "and"];

/// Words after which the days said are the days *not* worked.
const EXCEPT: &[&str] = &["except", "excluding", "but", "not"];

#[derive(Clone, Debug, PartialEq, Eq)]
enum Token {
    Word(String),
    /// A clock number: the hour, the minutes, and whether it was written
    /// the 24-hour way (`09:00`, `18:30`, `0`).
    Clock {
        hour: u32,
        minute: u32,
        h24: bool,
    },
}

/// A time as said: minutes past midnight when known, or a bare hour that
/// may be either half of the day.
#[derive(Clone, Copy, Debug)]
enum Said {
    Known(i32),
    Bare { hour: u32, minute: u32 },
}

/// Reads `text` as the reader's working week, or `None` when it is not one.
/// `Some(vec![])` is *"no fixed hours"*, which is an answer too (ADR-0192).
pub fn heard(text: &str) -> Option<Vec<WorkSlot>> {
    if text.contains('?') {
        return None;
    }
    let tokens = tokens(text)?;
    if tokens.is_empty() || tokens.len() > 24 {
        return None;
    }
    if let Some(none) = no_fixed_hours(&tokens) {
        return none.then(Vec::new);
    }

    let mut times: Vec<(usize, Said)> = Vec::new();
    let mut joins: Vec<usize> = Vec::new();
    let mut days: Vec<usize> = Vec::new();
    let mut except: Vec<usize> = Vec::new();
    let mut excepting = false;
    let mut about_work = false;
    // "subah 9", "shaam 6": the half said before the hour.
    let mut half: Option<bool> = None;
    let mut i = 0;
    while i < tokens.len() {
        let word = |at: usize| match tokens.get(at) {
            Some(Token::Word(w)) => Some(w.as_str()),
            _ => None,
        };
        match &tokens[i] {
            Token::Clock { hour, minute, h24 } => {
                // "6 days a week", "5 din".
                if let Some("days" | "day" | "din") = word(i + 1) {
                    let count: &[usize] = match hour {
                        5 => &OFFICE_WEEK,
                        6 => &[0, 1, 2, 3, 4, 5],
                        7 => &[0, 1, 2, 3, 4, 5, 6],
                        _ => return None,
                    };
                    if *h24 || *minute != 0 {
                        return None;
                    }
                    push_days(if excepting { &mut except } else { &mut days }, count);
                    i += 2;
                    continue;
                }
                let pm = match word(i + 1) {
                    Some("am") => Some(false),
                    Some("pm") => Some(true),
                    _ => None,
                };
                let said = clock(*hour, *minute, *h24, pm.or(half.take()))?;
                times.push((i, said));
                i += if pm.is_some() { 2 } else { 1 };
                continue;
            }
            Token::Word(w) => {
                let w = w.as_str();
                if let Some(day) = weekday(w) {
                    let list = if excepting { &mut except } else { &mut days };
                    // "Monday to Saturday", "mon-fri", "Sunday through Thursday".
                    let to = word(i + 1).filter(|j| JOIN.contains(j) && *j != "and");
                    if let (Some(_), Some(last)) = (to, word(i + 2).and_then(weekday)) {
                        let mut d = day;
                        loop {
                            push_days(list, &[d]);
                            if d == last {
                                break;
                            }
                            d = (d + 1) % 7;
                        }
                        i += 3;
                    } else {
                        push_days(list, &[day]);
                        i += 1;
                    }
                    continue;
                }
                match w {
                    "weekdays" | "weekday" => {
                        push_days(set(&mut days, &mut except, excepting), &OFFICE_WEEK)
                    }
                    "weekends" | "weekend" => {
                        push_days(set(&mut days, &mut except, excepting), &[5, 6])
                    }
                    "daily" | "everyday" => push_days(
                        set(&mut days, &mut except, excepting),
                        &[0, 1, 2, 3, 4, 5, 6],
                    ),
                    "every" | "all" if matches!(word(i + 1), Some("day" | "days" | "week")) => {
                        push_days(
                            set(&mut days, &mut except, excepting),
                            &[0, 1, 2, 3, 4, 5, 6],
                        );
                        i += 2;
                        continue;
                    }
                    "noon" => times.push((i, Said::Known(12 * 60))),
                    "midnight" => times.push((i, Said::Known(0))),
                    "subah" => half = Some(false),
                    "shaam" | "raat" => half = Some(true),
                    _ if EXCEPT.contains(&w) => excepting = true,
                    _ if WORK.contains(&w) => about_work = true,
                    _ if JOIN.contains(&w) => joins.push(i),
                    _ if FILLER.contains(&w) => {}
                    _ => return None,
                }
            }
        }
        i += 1;
    }

    if !about_work {
        return None;
    }
    let [(from_at, from), (to_at, to)] = times[..] else {
        return None;
    };
    if !joins.iter().any(|j| (from_at..to_at).contains(j)) {
        return None;
    }
    let (start, minutes) = stretch(from, to)?;

    let mut week: Vec<usize> = if days.is_empty() {
        // "9 to 6 except Sunday" is a six-day week; "except Friday" takes a
        // day out of the office week.
        if except.iter().any(|d| *d >= 5) {
            (0..7).collect()
        } else {
            OFFICE_WEEK.to_vec()
        }
    } else {
        days
    };
    week.retain(|d| !except.contains(d));
    if week.is_empty() {
        return None;
    }
    week.sort_unstable();
    let (start, minutes) = (u16::try_from(start).ok()?, u16::try_from(minutes).ok()?);
    Some(week.into_iter().map(|d| WorkSlot { day: WEEK[d], start, minutes }).collect())
}

fn set<'a>(
    days: &'a mut Vec<usize>,
    except: &'a mut Vec<usize>,
    excepting: bool,
) -> &'a mut Vec<usize> {
    if excepting {
        except
    } else {
        days
    }
}

fn push_days(list: &mut Vec<usize>, these: &[usize]) {
    for d in these {
        if !list.contains(d) {
            list.push(*d);
        }
    }
}

/// `Some(true)` for *"no fixed hours"*, *"my hours are flexible"*, *"I don't
/// have fixed work hours"*; `Some(false)` when it says *fixed* or *flexible*
/// with anything else; `None` when it says neither.
fn no_fixed_hours(tokens: &[Token]) -> Option<bool> {
    let words: Vec<&str> = tokens
        .iter()
        .map(|t| match t {
            Token::Word(w) => w.as_str(),
            Token::Clock { .. } => "",
        })
        .collect();
    let has = |w: &str| words.contains(&w);
    let flexible = has("flexible")
        || (has("fixed") && ["no", "dont", "don't", "not"].iter().any(|n| has(n)));
    if !flexible {
        return None;
    }
    let about = WORK.iter().any(|w| has(w)) || has("hours") || has("timings");
    let only = words.iter().all(|w| {
        matches!(
            *w,
            "flexible" | "fixed" | "no" | "dont" | "don't" | "not" | "have" | "do" | "set"
        ) || WORK.contains(w)
            || FILLER.contains(w)
    });
    Some(about && only)
}

fn weekday(word: &str) -> Option<usize> {
    let word = word.strip_suffix('s').filter(|w| w.len() > 2).unwrap_or(word);
    Some(match word {
        "mon" | "monday" => 0,
        "tue" | "tues" | "tuesday" => 1,
        "wed" | "wednesday" => 2,
        "thu" | "thur" | "thurs" | "thursday" => 3,
        "fri" | "friday" => 4,
        "sat" | "saturday" => 5,
        "sun" | "sunday" => 6,
        _ => return None,
    })
}

/// One clock number as said, with its half when one was said.
fn clock(hour: u32, minute: u32, h24: bool, pm: Option<bool>) -> Option<Said> {
    if minute > 59 {
        return None;
    }
    let minute_i = i32::try_from(minute).ok()?;
    if h24 {
        if hour > 23 || pm.is_some() {
            return None;
        }
        return Some(Said::Known(i32::try_from(hour).ok()? * 60 + minute_i));
    }
    if !(1..=12).contains(&hour) {
        return None;
    }
    Some(match pm {
        Some(pm) => {
            let h = i32::try_from(hour % 12).ok()? + if pm { 12 } else { 0 };
            Said::Known(h * 60 + minute_i)
        }
        None => Said::Bare { hour, minute },
    })
}

/// The start and the length of a stretch from its two ends as said.
fn stretch(from: Said, to: Said) -> Option<(i32, i32)> {
    let length = |a: i32, b: i32| (b - a).rem_euclid(DAY);
    let fits = |a: i32, b: i32| (1..=LONGEST).contains(&length(a, b));
    let halves = |hour: u32, minute: u32| -> Option<[i32; 2]> {
        let am = i32::try_from(hour % 12).ok()? * 60 + i32::try_from(minute).ok()?;
        Some([am, am + 12 * 60])
    };
    let (a, b) = match (from, to) {
        (Said::Known(a), Said::Known(b)) => (a, b),
        // One half said: the other is whichever makes a working stretch,
        // the shorter when both do. "9 to 6 pm" is 9 am; "2 to 10 pm" is 2 pm.
        (Said::Bare { hour, minute }, Said::Known(b)) => {
            let a = halves(hour, minute)?
                .into_iter()
                .filter(|a| fits(*a, b))
                .min_by_key(|a| length(*a, b))?;
            (a, b)
        }
        (Said::Known(a), Said::Bare { hour, minute }) => {
            let b = halves(hour, minute)?
                .into_iter()
                .filter(|b| fits(a, *b))
                .min_by_key(|b| length(a, *b))?;
            (a, b)
        }
        // Neither half said: an office day, exactly as `shift_said` says one
        // back bare, or nothing.
        (Said::Bare { hour: h1, minute: m1 }, Said::Bare { hour: h2, minute: m2 }) => {
            let a = i32::try_from(h1 % 12).ok()? * 60 + i32::try_from(m1).ok()?;
            let b = i32::try_from(h2 % 12).ok()? * 60 + 12 * 60 + i32::try_from(m2).ok()?;
            let office = (7 * 60..=10 * 60).contains(&a)
                && b > 12 * 60
                && b <= 19 * 60
                && b - 12 * 60 < a;
            if !office {
                return None;
            }
            (a, b)
        }
    };
    fits(a, b).then(|| (a, length(a, b)))
}

/// The words and clock numbers of `text`, lower-cased: `9am` is a clock
/// and a word, `9.30` and `18:00` are clocks, `mon-fri` is three tokens.
fn tokens(text: &str) -> Option<Vec<Token>> {
    let lower = text
        .to_lowercase()
        .replace("a.m.", "am")
        .replace("p.m.", "pm")
        .replace(['\u{2013}', '\u{2014}'], "-");
    let chars: Vec<char> = lower.chars().collect();
    let mut out = Vec::new();
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        if c.is_ascii_digit() {
            let start = i;
            while i < chars.len() && chars[i].is_ascii_digit() {
                i += 1;
            }
            let digits: String = chars[start..i].iter().collect();
            if digits.len() > 2 {
                return None;
            }
            let hour: u32 = digits.parse().ok()?;
            let mut minute = 0;
            let mut written_minutes = false;
            if matches!(chars.get(i), Some(':' | '.'))
                && chars.get(i + 1).is_some_and(char::is_ascii_digit)
                && chars.get(i + 2).is_some_and(char::is_ascii_digit)
                && !chars.get(i + 3).is_some_and(char::is_ascii_digit)
            {
                minute = chars[i + 1].to_digit(10)? * 10 + chars[i + 2].to_digit(10)?;
                written_minutes = true;
                i += 3;
            }
            let h24 = hour == 0
                || hour > 12
                || (digits.len() == 2 && digits.starts_with('0') && written_minutes);
            out.push(Token::Clock { hour, minute, h24 });
        } else if c.is_alphabetic() || c == '\'' {
            let start = i;
            while i < chars.len() && (chars[i].is_alphabetic() || chars[i] == '\'') {
                i += 1;
            }
            let word: String = chars[start..i].iter().collect();
            out.push(Token::Word(word.replace('\u{2019}', "'")));
        } else {
            if c == '-' {
                out.push(Token::Word("-".to_owned()));
            }
            i += 1;
        }
    }
    Some(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn week(text: &str) -> Option<Vec<(Weekday, u16, u16)>> {
        heard(text)
            .map(|slots| slots.into_iter().map(|s| (s.day, s.start, s.minutes)).collect())
    }

    fn office(start: u16, minutes: u16, days: &[Weekday]) -> Option<Vec<(Weekday, u16, u16)>> {
        Some(days.iter().map(|d| (*d, start, minutes)).collect())
    }

    use Weekday::{Fri, Mon, Sat, Sun, Thu, Tue, Wed};
    const MON_FRI: [Weekday; 5] = [Mon, Tue, Wed, Thu, Fri];
    const MON_SAT: [Weekday; 6] = [Mon, Tue, Wed, Thu, Fri, Sat];

    #[test]
    fn an_office_day_said_the_way_people_say_it_is_monday_to_friday() {
        let nine_to_six = office(540, 540, &MON_FRI);
        assert_eq!(week("I work 9 to 6"), nine_to_six);
        assert_eq!(week("i work 9-6"), nine_to_six);
        assert_eq!(week("I work from 9 am to 6 pm"), nine_to_six);
        assert_eq!(week("My work hours are 9 to 6 pm"), nine_to_six);
        assert_eq!(week("office 09:00 to 18:00"), nine_to_six);
        assert_eq!(week("I work 9:30 to 6:30 on weekdays"), office(570, 540, &MON_FRI));
        assert_eq!(week("I work 9.30 a.m. to 6.30 p.m."), office(570, 540, &MON_FRI));
    }

    #[test]
    fn the_days_said_are_the_days_worked() {
        assert_eq!(
            week("My working hours are 10 am to 7 pm, Monday to Saturday"),
            office(600, 540, &MON_SAT)
        );
        assert_eq!(week("I work 9 to 6, mon-sat"), office(540, 540, &MON_SAT));
        assert_eq!(week("office 9 to 6, 6 days a week"), office(540, 540, &MON_SAT));
        assert_eq!(week("I work 9 to 6 except Sunday"), office(540, 540, &MON_SAT));
        assert_eq!(
            week("I work 9 to 6 except Friday"),
            office(540, 540, &[Mon, Tue, Wed, Thu])
        );
        assert_eq!(
            week("I work 9 to 6 on Mon, Wed and Fri"),
            office(540, 540, &[Mon, Wed, Fri])
        );
        assert_eq!(week("I work every day except Sunday 10 to 7"), office(600, 540, &MON_SAT));
    }

    #[test]
    fn a_night_shift_starts_on_the_day_it_begins_and_runs_past_midnight() {
        assert_eq!(
            week("night shift 10 pm to 6 am, Sunday to Thursday"),
            office(1320, 480, &[Mon, Tue, Wed, Thu, Sun])
        );
        assert_eq!(week("I work 2 to 10 pm"), office(840, 480, &MON_FRI));
    }

    #[test]
    fn hinglish_reads_too() {
        assert_eq!(week("mera office 9 se 6 hai"), office(540, 540, &MON_FRI));
        assert_eq!(week("mera office subah 10 se shaam 7 tak hai"), office(600, 540, &MON_FRI));
    }

    #[test]
    fn no_fixed_hours_is_an_answer_too() {
        assert_eq!(week("I have no fixed work hours"), Some(vec![]));
        assert_eq!(week("my working hours are flexible"), Some(vec![]));
        assert_eq!(week("no fixed hours at my job"), Some(vec![]));
        assert_eq!(week("fixed the bug at work"), None);
    }

    #[test]
    fn a_bare_pair_that_shift_said_would_not_say_back_bare_needs_its_halves() {
        assert_eq!(week("I work 11 to 7"), None);
        assert_eq!(week("I work 8 to 8"), None);
        assert_eq!(week("I work 8 am to 8 pm"), office(480, 720, &MON_FRI));
        assert_eq!(week("I work 11 pm to 7 am"), office(1380, 480, &MON_FRI));
    }

    #[test]
    fn what_is_not_a_working_week_reads_as_nothing() {
        for text in [
            "I work out at 6",
            "homework 9 to 6",
            "I work 9 to 6 at Infosys",
            "what are my work hours?",
            "work on the essay from 5 to 7",
            "remind me to work 9 to 6",
            "9 to 6",
            "I work 9",
            "I work 9 to 6 and 10 to 2 on Saturday",
            "I work 9 am to 9 am",
            "I work 6 am to 11 pm",
            "I work 25 to 6",
            "I work 9 to 6 except Monday to Sunday",
        ] {
            assert_eq!(week(text), None, "{text}");
        }
    }

    #[test]
    fn what_it_reads_is_said_back_the_way_settings_says_it() {
        let said = |text: &str| crate::life::work_said(&heard(text).expect(text));
        assert_eq!(said("I work 9 to 6"), "Mon to Fri, 9 to 6");
        assert_eq!(said("I work 10 am to 7 pm Monday to Saturday"), "Mon to Sat, 10 to 7");
        assert_eq!(said("night shift 10 pm to 6 am"), "Mon to Fri, 10 pm to 6 am");
        assert_eq!(said("no fixed hours at work"), "No fixed hours");
    }
}
