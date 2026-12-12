//! What the reader said they would do, read into a task (ADR-0116).
//!
//! *Remind me to call Mum tomorrow at 6*, said to the phone, typed on the task
//! list or written in a note, is a task planned for six tomorrow evening and
//! titled *Call Mum*. This reads the words; [`crate::dates`] reads the time in
//! them, with three rules more that hold only here, because here the reader is
//! telling the app when:
//!
//! - a time alone is today, or tomorrow once it has gone;
//! - a bare weekday is a date;
//! - a bare hour after *at* is in the afternoon from 1 to 7, in the morning from
//!   8 to 11, and noon at 12 - nobody sets a reminder for three in the morning.
//!
//! # Which lines of a note
//!
//! A line that **opens with a marker** - *remind me*, *remember to*, *don't
//! forget to*, *need to*, *have to*, *must*, *todo*, *to do:* - and an **open
//! box that says a date or a time**. A box with neither is a list item, done by
//! ticking it (ADR-0110); a ticked box is done.
//!
//! # Nothing is stored
//!
//! An intention is the note's words read again, and wrong the moment they
//! change, so it is never an op (rule 2). Making one a task is the `TaskSet`
//! that already exists, with the line as its source (ADR-0104); a line whose
//! task was taken off the list is not offered again
//! ([`crate::projection::Tasks::let_go`]).

use crate::dates::{self, FILLER};
use crate::ids::{BlockId, NoteId, TaskId};
use crate::markdown;
use crate::op::{Ends, Repeat};
use crate::projection::notes::{Held, Notes, Page};
use crate::projection::tasks::{Tasks, LONGEST_TITLE};
use crate::repeat::{self, Lasting};
use crate::time::{Now, Timestamp};

const DAY_MS: i64 = 86_400_000;
const MINUTE_MS: i64 = 60_000;
/// The day's last minute, which a day said without a time is due at.
const LAST_MINUTE: u32 = 24 * 60 - 1;

/// When a day said without a time rings: nine in the morning.
pub const MORNING_MINUTES: u32 = 9 * 60;

/// When *tonight* said without a time rings: eight in the evening.
pub const TONIGHT_MINUTES: u32 = 20 * 60;

/// How far back the task list looks for intentions in notes, in days. A line
/// written a month ago and never acted on was a thought, not a plan, and a list
/// that keeps offering it is a nag.
pub const RECENT_DAYS: i64 = 14;

/// The words that open an intention, longest first so that *remind me to* is
/// taken whole before *remind me*. Each must end at a word's end: *must-read*
/// and *reminders* open nothing.
const MARKERS: [&str; 26] = [
    "don\u{2019}t forget to",
    "do not forget to",
    "i said i would",
    "i said i\u{2019}d",
    "don't forget to",
    "dont forget to",
    "i promised to",
    "remind me to",
    "remember to",
    "i agreed to",
    "promised to",
    "i said i'd",
    "agreed to",
    "i need to",
    "i have to",
    "remind me",
    "reminder:",
    "need to",
    "have to",
    "to-do:",
    "to do:",
    "i must",
    "todo:",
    "task:",
    "must",
    "todo",
];

/// Words that join a time to what it is about, dropped with the time:
/// *meet Raj at 5 pm* is *Meet Raj*.
const JOINERS: [&str; 11] =
    ["at", "on", "by", "before", "this", "next", "due", "till", "until", "from", "@"];

/// Words that make a time alone a deadline: *submit it by 5 pm*.
const DEADLINE: [&str; 5] = ["by", "before", "due", "till", "until"];

/// What the reader said they would do.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Intention {
    /// What it is, with the marker and the time taken out: *Call Mum*.
    pub title: String,
    /// The words that said when, as written: *tomorrow at 6*.
    pub said: Option<String>,
    /// The local day it is on, when a day or a time was said.
    pub day: Option<i64>,
    /// Minutes after local midnight, when a time was said.
    pub minutes: Option<u32>,
    /// Whether it is a deadline - said with *by*, *before*, *due* - rather than
    /// a time to do it.
    pub deadline: bool,
    /// Whether it opened with a marker. What is said aloud is offered as a
    /// reminder only when it did.
    pub marked: bool,
    /// Someone to get back to (ADR-0194), when the words say *reply to*,
    /// *get back to*, *respond to*, *call … back* or *text … back*: the
    /// title is then *Get back to Aman*, and the task's source names them.
    pub reply_to: Option<String>,
    /// Someone who owes the reader something (ADR-0202), when the words say
    /// *Arjun owes me the deck*, *waiting on Priya for the numbers*,
    /// *waiting for the report from Kabir* or *Arjun will send the deck*:
    /// the title is then the question its day asks, *Did Arjun send the
    /// deck?*, and the task's source names them. A day said with it is
    /// when it is due from them, so it is read as a deadline.
    pub owed_by: Option<String>,
    /// How it comes round again, when the words say (ADR-0211): *rent on
    /// the 1st every month*, *roz*, *3 times a day for 5 days*. `day` and
    /// `minutes` are then its first time, which the words name or the
    /// rhythm gives; *until Friday* is when it ends, not a deadline.
    pub repeat: Option<Repeat>,
    /// The reader's offset from UTC when it was read, in milliseconds.
    offset_ms: i64,
}

impl Intention {
    /// The instant `minutes` after local midnight on local day `day`.
    fn local(&self, day: i64, minutes: u32) -> Timestamp {
        Timestamp::from_millis(day * DAY_MS + i64::from(minutes) * MINUTE_MS - self.offset_ms)
    }

    /// When it must be done by: a deadline's time, or the last minute of a day
    /// said without one. None for a time to do it, which is not a deadline.
    pub fn due(&self) -> Option<Timestamp> {
        let day = self.day?;
        match (self.deadline, self.minutes) {
            (true, Some(minutes)) => Some(self.local(day, minutes)),
            (_, None) => {
                Some(Timestamp::from_millis(self.local(day + 1, 0).as_millis() - MINUTE_MS))
            }
            (false, Some(_)) => None,
        }
    }

    /// When the phone should ring, if that is still ahead of `now`: the time
    /// said, or nine in the morning of a day said without one - but never after
    /// it is due, and never in the past. A reminder for the past is no reminder.
    pub fn planned(&self, now: Now) -> Option<Timestamp> {
        let day = self.day?;
        let at = match (self.deadline, self.minutes) {
            (false, Some(minutes)) => self.local(day, minutes),
            _ => {
                let morning = self.local(day, MORNING_MINUTES);
                if self.due().is_some_and(|due| morning >= due) {
                    return None;
                }
                morning
            }
        };
        (at > now.instant()).then_some(at)
    }

    /// The reminder time a task made from these words is written with: the
    /// time [`Intention::planned`] gives for something to do, and none for a
    /// deadline. A deadline is reminded the evening before and the morning
    /// of by the day itself, derived from its due time (ADR-0193); a written
    /// `planned` is a time the reader set, and is then its one ring.
    pub fn reminder(&self, now: Now) -> Option<Timestamp> {
        if self.deadline {
            None
        } else {
            self.planned(now)
        }
    }

    /// When it is, in the words Ask's reading says under the title
    /// (ADR-0191): *Today, 6:00 pm*, *Tomorrow*, *By Friday, 5:00 pm*,
    /// *Saturday 25 October*. None when no day or time was said: it goes on
    /// the list with no time, and a reading says nothing it does not know.
    pub fn when_said(&self, now: Now) -> Option<String> {
        let day = self.day?;
        let today = (now.instant().as_millis() + self.offset_ms).div_euclid(DAY_MS);
        // A repeat says its rhythm, then when it starts: *Every month on the
        // 1st, from Friday 1 January*.
        if let Some(rule) = &self.repeat {
            let first = self.local(day, self.minutes.unwrap_or(LAST_MINUTE));
            let from = match day - today {
                0 => "today".to_owned(),
                1 => "tomorrow".to_owned(),
                _ => crate::butler::date_words(day),
            };
            return Some(format!("{}, from {from}", repeat::words(rule, first, 0)));
        }
        Some(when_words(day, self.minutes, self.deadline, today))
    }
}

/// A day and perhaps a time in the words a reading says them (ADR-0191):
/// *Today, 6:00 pm*, *Tomorrow*, *By Friday, 5:00 pm*, *Saturday 25
/// October*. `today` is the reader's local day; a day in the coming week is
/// its weekday alone. Ask's reading and a caught notification
/// ([`crate::catch`]) say a time this one way.
pub(crate) fn when_words(day: i64, minutes: Option<u32>, deadline: bool, today: i64) -> String {
    let named = match day - today {
        0 => "Today".to_owned(),
        1 => "Tomorrow".to_owned(),
        2..=6 => {
            crate::butler::date_words(day).split(' ').next().unwrap_or_default().to_owned()
        }
        _ => crate::butler::date_words(day),
    };
    let named = if deadline {
        match day - today {
            0 | 1 => format!("By {}", named.to_lowercase()),
            _ => format!("By {named}"),
        }
    } else {
        named
    };
    match minutes {
        Some(minutes) => format!("{named}, {}", crate::life::clock(i64::from(minutes))),
        None => named,
    }
}

/// Reads typed or spoken words as an intention, relative words against
/// `written`. `None` when nothing is left once the marker and the time are
/// taken out: *remind me tomorrow* says when, and not what.
pub fn read(text: &str, written: Timestamp, utc_offset_minutes: i16) -> Option<Intention> {
    read_as(text, written, utc_offset_minutes, true)
}

/// [`read`], naming a person to get back to only when `people` is set. A
/// line in a note keeps the reader's own words and stays homework: its task
/// carries the note as its source, and a task has one source (ADR-0194).
fn read_as(
    text: &str,
    written: Timestamp,
    utc_offset_minutes: i16,
    people: bool,
) -> Option<Intention> {
    let offset_ms = i64::from(utc_offset_minutes) * MINUTE_MS;
    let text = text.split_whitespace().collect::<Vec<_>>().join(" ");
    // After a call or a meeting, what came of it (plan 2026-12-08-goldmine
    // step 1): the lead-in names who it was with, and the rest is read as
    // any intention is. Said, so it is offered with or without a time.
    let call = after_a_call(&text).map(|(who, rest)| (who, rest.to_owned()));
    let body = call.as_ref().map_or(text.as_str(), |(_, rest)| rest.as_str());
    let (marked, rest) = strip_marker(body);
    let marked = marked || call.is_some();
    // A repeat said in the words (ADR-0211), taken out first: what is left
    // says its first time or its end, and what it is.
    let rhythm = repeat::read(rest);
    let rest = rhythm.as_ref().map_or(rest, |found| found.left.as_str());
    let local = written.as_millis() + offset_ms;
    let today = local.div_euclid(DAY_MS);
    let now_minutes = u32::try_from(local.rem_euclid(DAY_MS) / MINUTE_MS).unwrap_or(0);

    let read = dates::read_line(rest);
    let mut removed: Vec<String> = Vec::new();
    let (mut day, mut minutes, mut said, mut deadline) = (None, None, None, false);

    if let Some(hit) = read.dates.first() {
        day = hit.when.resolve(today).map(|(first, _)| first);
        minutes = hit.time.as_ref().map(|time| time.from);
        deadline = hit.deadline;
        said = Some(hit.said.clone());
        match &hit.time {
            Some(time) if !rest.contains(&hit.said) => {
                removed.push(time.said.clone());
                let date = hit.said.strip_suffix(&format!(", {}", time.said));
                removed.push(date.unwrap_or(&hit.said).to_owned());
            }
            _ => removed.push(hit.said.clone()),
        }
    } else if let Some(time) = read.times.first() {
        minutes = Some(time.from);
        said = Some(time.said.clone());
        deadline = word_before(rest, &time.said)
            .is_some_and(|word| DEADLINE.iter().any(|d| word.eq_ignore_ascii_case(d)));
        removed.push(time.said.clone());
    } else if let Some((hour_said, at)) = bare_hour(rest) {
        minutes = Some(at);
        said = Some(hour_said.clone());
        removed.push(hour_said);
    }
    // *Daily until Friday*: with a repeat, a day said with *until* or *till*
    // is when it ends, not a deadline and not its first time.
    let mut until = None;
    if rhythm.is_some() {
        if let Some(hit) = read.dates.first() {
            let said_until = |word: &str| {
                ["until", "till", "tak"].iter().any(|u| word.eq_ignore_ascii_case(u))
            };
            let opens = hit.said.split_whitespace().next().is_some_and(said_until);
            if opens || word_before(rest, &hit.said).is_some_and(said_until) {
                until = day.take();
                if hit.time.is_some() {
                    minutes = None;
                }
                deadline = false;
                said = None;
                if let Some(time) =
                    read.times.first().filter(|time| !hit.said.contains(&time.said))
                {
                    minutes = Some(time.from);
                    said = Some(time.said.clone());
                    removed.push(time.said.clone());
                }
            }
        }
    }
    // A day said with a bare hour beside it - *tomorrow at 2* - is that hour
    // on that day (ADR-0157): the day reader takes the day and leaves the
    // hour, which used to stay in the title as "Coffee with Max at 2".
    if day.is_some() && minutes.is_none() {
        if let Some((hour_said, at)) = bare_hour(rest) {
            minutes = Some(at);
            said = said.map(|s| format!("{s} {hour_said}"));
            removed.push(hour_said);
        }
    }

    // A repeat with no first day said starts on the next day its rhythm
    // falls on, at the first of its times when it has times of its own.
    let repeat = rhythm.as_ref().map(|found| {
        let first = day.unwrap_or_else(|| {
            repeat::first_day(
                &found.every,
                today,
                i64::from(now_minutes),
                minutes.map(i64::from),
            )
        });
        day = Some(first);
        if minutes.is_none() {
            minutes = repeat::first_minute(&found.every, first, today, i64::from(now_minutes))
                .and_then(|m| u32::try_from(m).ok());
        }
        let ends = match (until, found.lasting) {
            (Some(last), _) => Some(Ends::On {
                at: Timestamp::from_millis(
                    (last + 1) * DAY_MS - MINUTE_MS - i64::from(utc_offset_minutes) * MINUTE_MS,
                ),
            }),
            (None, Some(Lasting::Days(days))) => {
                Some(Ends::On { at: repeat::last_instant(first, days, utc_offset_minutes) })
            }
            (None, Some(Lasting::Times(times))) => Some(Ends::After { times }),
            (None, None) => None,
        };
        if said.is_none() {
            said = Some(found.said.clone());
        }
        Repeat {
            every: found.every.clone(),
            from_done: found.from_done,
            ends,
            utc_offset_minutes,
        }
    });

    // A time with no day is the next one: today, or tomorrow once it has gone.
    if day.is_none() {
        if let Some(at) = minutes {
            day = Some(if at > now_minutes { today } else { today + 1 });
        }
    }
    if minutes.is_none() && said.as_deref().is_some_and(|s| s.eq_ignore_ascii_case("tonight")) {
        minutes = Some(TONIGHT_MINUTES);
    }

    let title = title_of(rest, &removed)?;
    let (title, reply_to, owed_by) = match reply_of(&title).filter(|_| people) {
        Some((person, tail)) => (format!("Get back to {person}{tail}"), Some(person), None),
        // The title has lost a leading *the*; the words have not, and *the
        // client owes me* names no one.
        None => match owed_of(&title).filter(|_| people && !opens_unnamed(rest)) {
            Some((person, asked)) => (asked, None, Some(person)),
            None => (title, None, None),
        },
    };
    // What someone owes is due from them on the day said, at the time said
    // (ADR-0202): *Arjun will send the deck at 5 on Monday* is due then.
    let deadline = deadline || owed_by.is_some();
    // The question already names who; the call it came from adds nothing.
    let title = match &call {
        Some((who, _)) if owed_by.is_none() => format!("{title} ({who})"),
        _ => title,
    };
    Some(Intention {
        title,
        said,
        day,
        minutes,
        deadline,
        marked,
        reply_to,
        owed_by,
        repeat,
        offset_ms,
    })
}

/// Words before the kind of call in a lead-in: *just had a call with*.
const LEAD_IN: &[&str] = &[
    "just", "had", "have", "finished", "done", "with", "got", "off", "after", "from", "a",
    "an", "the", "my", "our",
];

/// The kinds of talk a lead-in names: *call*, *meeting*, *1:1*.
const CALLS: &[&str] = &[
    "call",
    "meeting",
    "chat",
    "sync",
    "1:1",
    "standup",
    "stand-up",
    "catchup",
    "catch-up",
    "review",
    "interview",
    "discussion",
    "talk",
];

/// A call or a meeting said before what came of it: *just had a call with
/// Priya: deck by Friday*, *meeting with the design team - share the mocks
/// by Thursday*. Who it was with, as typed (a lone lower-case name gets its
/// capital), and the words after the break; `None` when the words before
/// the break are anything else. Most work calls have no calendar invite
/// (research 2026-12-08), so this is said, never read from a calendar, and
/// a meeting's title is never parsed (ADR-0192).
fn after_a_call(text: &str) -> Option<(String, &str)> {
    let lower = text.to_lowercase();
    // Byte offsets are shared below; a lead-in is ASCII, so anything whose
    // length lowercasing changes is left as it is.
    if lower.len() != text.len() {
        return None;
    }
    let (at, gap) = [": ", " - ", " \u{2013} ", ", "]
        .iter()
        .filter_map(|gap| lower.find(gap).map(|at| (at, gap.len())))
        .min()?;
    let rest = text.get(at + gap..)?.trim();
    let head: Vec<&str> = lower[..at].split_whitespace().collect();
    let typed: Vec<&str> = text[..at].split_whitespace().collect();
    let mut i = head.iter().take_while(|w| LEAD_IN.contains(w)).count();
    if head.get(i..i + 2) == Some(&["catch", "up"][..]) {
        i += 2;
    } else if head.get(i).is_some_and(|w| CALLS.contains(w)) {
        i += 1;
    } else {
        return None;
    }
    if head.get(i) != Some(&"with") {
        return None;
    }
    i += 1;
    if head.get(i) == Some(&"the") {
        i += 1;
    }
    let who = typed.get(i..).filter(|who| (1..=4).contains(&who.len()))?;
    // *A call with someone I met* names nobody; nor does *with him*.
    if NOT_A_PERSON.contains(&head[i]) {
        return None;
    }
    let who = who.join(" ");
    let who =
        if who.chars().all(|c| c.is_lowercase() || !c.is_alphabetic()) && !who.contains(' ') {
            let mut chars = who.chars();
            chars.next().map(|first| first.to_uppercase().chain(chars).collect()).unwrap_or(who)
        } else {
            who
        };
    (!rest.is_empty()).then_some((who, rest))
}

/// What opens a reply: *reply to Aman*, *get back to Mom*. Longest first.
const REPLY_OPENERS: [&str; 4] = ["get back to", "write back to", "respond to", "reply to"];

/// What closes one around the name: *call Aman back*, *text Mom back*.
const BACK_VERBS: [&str; 5] = ["call", "text", "message", "ring", "phone"];

/// Words that start no person's name: *reply to the email* is homework, and
/// so is *get back to work*. Typed names are often lower case on a phone
/// (*reply to aman*), so a capital cannot tell a name from a word; this list
/// and [`reply_of`]'s *-ing* rule do. A pronoun is no name to keep either:
/// *reply to him* is homework titled as said.
const NOT_A_PERSON: &[&str] = &[
    // Determiners and possessives.
    "the",
    "a",
    "an",
    "all",
    "every",
    "that",
    "this",
    "these",
    "those",
    "some",
    "any",
    "your",
    "his",
    "her",
    "their",
    "its",
    "our",
    // Pronouns and nobody in particular.
    "him",
    "them",
    "you",
    "me",
    "us",
    "it",
    "everyone",
    "everybody",
    "someone",
    "somebody",
    "anyone",
    "anybody",
    "people",
    "what",
    "where",
    "how",
    "when",
    "which",
    // What one gets back to that is not a person.
    "work",
    "study",
    "studies",
    "school",
    "college",
    "class",
    "classes",
    "office",
    "bed",
    "sleep",
    "normal",
    "practice",
    "revision",
    "basics",
    "homework",
    "assignment",
    "project",
    "notes",
    "gym",
    "home",
    "routine",
    // What one replies to.
    "email",
    "emails",
    "mail",
    "messages",
    "comments",
    "comment",
    "texts",
    "chats",
    "dms",
    "post",
    "posts",
    "feedback",
    "review",
    "reviews",
    "request",
    "requests",
    "invite",
    "invites",
    "invitation",
    "question",
    "questions",
    "query",
    "queries",
    "letter",
    "letters",
    "thread",
    "ticket",
    "tickets",
    "form",
    "survey",
    "calls",
];

/// Words that end a name and begin what it is about: *reply to Aman about
/// the match*.
const AFTER_NAME: [&str; 6] = ["about", "regarding", "re", "on", "for", "with"];

/// The person a title is a reply to, and what follows their name - or
/// `None` when it is not a reply to a person. At most three words of name,
/// each given a capital: *reply to aman* is *Aman*.
fn reply_of(title: &str) -> Option<(String, String)> {
    let lower = title.to_lowercase();
    let words: Vec<&str> = title.split_whitespace().collect();
    let low: Vec<&str> = lower.split_whitespace().collect();
    // (where the name starts, where it may end at the latest)
    let opens = |opener: &str| {
        let n = opener.split(' ').count();
        low.len() > n && low[..n].join(" ") == opener
    };
    let (from, to) = if let Some(opener) = REPLY_OPENERS.iter().find(|o| opens(o)) {
        (opener.split(' ').count(), low.len())
    } else if low.len() >= 3 && BACK_VERBS.contains(&low[0]) {
        let back = low.iter().position(|w| w.trim_end_matches([',', '.', '!']) == "back")?;
        if back < 2 {
            return None;
        }
        (1, back)
    } else {
        return None;
    };
    let from = if low.get(from) == Some(&"my") { from + 1 } else { from };
    let first = low.get(from)?.trim_matches(|c: char| !c.is_alphanumeric());
    // *Get back to studying*: a word in -ing names a doing, not a person.
    if NOT_A_PERSON.contains(&first) || (first.len() >= 6 && first.ends_with("ing")) {
        return None;
    }
    let mut end = from;
    while end < to && end - from < 3 {
        let w = low[end].trim_end_matches([',', '.', '!', '?']);
        if AFTER_NAME.contains(&w) && end > from {
            break;
        }
        end += 1;
        if low[end - 1].ends_with([',', '.', '!', '?']) {
            break;
        }
    }
    // A name of more than three words is not one: *reply to every one of
    // the comments on the post* is homework.
    if end == from + 3 && end < to && !AFTER_NAME.contains(&low[end]) {
        return None;
    }
    let name: Vec<String> = words[from..end]
        .iter()
        .map(|w| w.trim_matches(|c: char| !c.is_alphanumeric() && c != '\'' && c != '-'))
        .filter(|w| !w.is_empty())
        .map(|w| {
            let mut c = w.chars();
            c.next().map_or(String::new(), |f| f.to_uppercase().chain(c).collect())
        })
        .collect();
    if name.is_empty() || name.iter().any(|w| w.chars().any(|c| c.is_ascii_digit() || c == '@'))
    {
        return None;
    }
    // What follows: after the name, past a closing *back*.
    let rest_from = if to < low.len() && low[to].trim_end_matches([',', '.', '!']) == "back" {
        to + 1
    } else {
        end
    };
    let tail: Vec<&str> =
        if rest_from == to + 1 { words[rest_from..].to_vec() } else { words[end..].to_vec() };
    let tail = tail.join(" ");
    let tail = if tail.is_empty() { tail } else { format!(" {tail}") };
    Some((name.join(" "), tail))
}

/// Words that are never the name of someone who owes the reader: a
/// question (*who owes me*), the reader, or a pronoun. [`NOT_A_PERSON`]
/// holds the rest.
const NOT_OWING: &[&str] = &[
    // Questions, the reader, pronouns.
    "who",
    "whom",
    "whos",
    "i",
    "im",
    "ive",
    "id",
    "my",
    "he",
    "she",
    "they",
    "we",
    "nobody",
    "no",
    "one",
    // What one waits on that is not a person: *waiting on approval*.
    "approval",
    "results",
    "result",
    "reply",
    "response",
    "feedback",
    "confirmation",
    "payment",
    "delivery",
    "update",
    "updates",
    "news",
    "marks",
    "grades",
    "offer",
    "visa",
    "refund",
    "order",
    "package",
    "parcel",
    "money",
    "rain",
];

/// Whether the words open with a word that starts no name: *the client
/// owes me the payment*.
fn opens_unnamed(text: &str) -> bool {
    text.split_whitespace().next().is_some_and(|first| {
        let first = first.trim_matches(|c: char| !c.is_alphanumeric()).to_lowercase();
        NOT_A_PERSON.contains(&first.as_str())
    })
}

/// Verbs that say what someone will hand the reader: *Arjun will send the
/// deck*. `pay` makes it money.
const HAND_VERBS: &[&str] =
    &["send", "share", "give", "get", "forward", "return", "mail", "email", "bring", "pay"];

/// Someone who owes the reader something (ADR-0202), and the question the
/// day it is due asks - or `None` when the words say nothing owed. The
/// title has had its time and marker taken out already:
///
/// - *Arjun owes me the deck* - *Did Arjun send the deck?*
/// - *waiting on Priya for the numbers* - *Did Priya send the numbers?*
/// - *waiting for the report from Kabir* - *Did Kabir send the report?*
/// - *Arjun will send the deck* - *Did Arjun send the deck?*
/// - *Priya owes me 500* - *Did Priya pay 500?*
/// - *waiting on Priya* - *Did Priya get back to you?*
///
/// A name is one to three words, each given a capital, as [`reply_of`]
/// gives them. A pronoun, a question word or a determiner is no name, so
/// *who owes me* and *the client owes me* are not read: the first is a
/// question for Ask, the second stays a to-do in the reader's own words.
pub(crate) fn owed_of(title: &str) -> Option<(String, String)> {
    let words: Vec<&str> = title
        .split_whitespace()
        .map(|w| w.trim_end_matches([',', '.', '!', '?', ':', ';']))
        .filter(|w| !w.is_empty())
        .collect();
    let low: Vec<String> =
        words.iter().map(|w| w.to_lowercase().replace('\u{2019}', "'")).collect();
    let at = |i: usize| low.get(i).map(String::as_str);
    let name = |from: usize, to: usize| -> Option<String> {
        if to <= from || to - from > 3 {
            return None;
        }
        let first = low[from].trim_matches(|c: char| !c.is_alphanumeric());
        if NOT_A_PERSON.contains(&first)
            || NOT_OWING.contains(&first.replace('\'', "").as_str())
        {
            return None;
        }
        let mut out: Vec<String> = Vec::new();
        for w in &words[from..to] {
            let w = w.trim_matches(|c: char| !c.is_alphanumeric() && c != '\'' && c != '-');
            if w.is_empty() || !w.chars().all(|c| c.is_alphabetic() || c == '\'' || c == '-') {
                return None;
            }
            let mut c = w.chars();
            out.push(c.next().map_or(String::new(), |f| f.to_uppercase().chain(c).collect()));
        }
        Some(out.join(" "))
    };
    let thing = |from: usize, to: usize| -> Option<String> {
        let mut from = from;
        while matches!(at(from), Some("me" | "us")) {
            from += 1;
        }
        (from < to).then(|| {
            let said: Vec<&str> = words[from..to].to_vec();
            let said = said.join(" ");
            match said.split_once(' ') {
                Some((first, rest)) if first.eq_ignore_ascii_case("my") => {
                    format!("your {rest}")
                }
                _ => said,
            }
        })
    };
    let money = |thing: &str| {
        let low = thing.to_lowercase();
        low.starts_with(|c: char| c.is_ascii_digit() || c == '\u{20b9}' || c == '$')
            || low.split_whitespace().any(|w| {
                matches!(
                    w,
                    "rs" | "rs."
                        | "inr"
                        | "rupees"
                        | "bucks"
                        | "money"
                        | "payment"
                        | "dues"
                        | "rent"
                ) || w.starts_with("rs.") && w.len() > 3
            })
    };
    // The verb they were said to hand it over with: *share*, *return*,
    // *bring you*; *send* when none was, or an email was.
    let asked = |person: &str, thing: Option<String>, verb: &str| match thing {
        Some(thing) if verb == "pay" || money(&thing) => format!("Did {person} pay {thing}?"),
        Some(thing) => match verb {
            "share" | "forward" | "return" => format!("Did {person} {verb} {thing}?"),
            "get" | "give" | "bring" => format!("Did {person} {verb} you {thing}?"),
            _ => format!("Did {person} send {thing}?"),
        },
        None if verb == "pay" => format!("Did {person} pay you back?"),
        None => format!("Did {person} get back to you?"),
    };

    // *Waiting on / for ...*, after *I'm*, *I am* or *still*.
    let mut i = 0;
    while matches!(at(i), Some("i'm" | "im" | "i" | "am" | "still" | "are" | "we're")) {
        i += 1;
    }
    if at(i) == Some("waiting") {
        let i = i + 1;
        // *waiting to hear (back) from Priya*.
        if at(i) == Some("to") && at(i + 1) == Some("hear") {
            let from = low.iter().position(|w| w == "from")?;
            let person = name(from + 1, low.len())?;
            return Some((person.clone(), asked(&person, None, "send")));
        }
        if !matches!(at(i), Some("on" | "for")) {
            return None;
        }
        let i = i + 1;
        // *waiting for the report from Kabir*: a thing, then who.
        if let Some(from) = low.iter().rposition(|w| w == "from").filter(|f| *f > i) {
            let person = name(from + 1, low.len())?;
            let thing = thing(i, from);
            return Some((person.clone(), asked(&person, thing, "send")));
        }
        // *waiting on Priya (for the numbers / to send the numbers)*. A name
        // alone must be typed with its capital: *waiting for results* is
        // no one.
        let end =
            (i..low.len()).find(|&j| matches!(at(j), Some("for" | "to"))).unwrap_or(low.len());
        if end == low.len() && !words.get(i).is_some_and(|w| w.starts_with(char::is_uppercase))
        {
            return None;
        }
        let person = name(i, end)?;
        let (from, verb) = match (at(end), at(end + 1)) {
            (Some("to"), Some(verb)) if HAND_VERBS.contains(&verb) => (end + 2, verb),
            (Some("for"), _) => (end + 1, "send"),
            (None, _) => (end, "send"),
            _ => return None,
        };
        let thing = thing(from, low.len());
        return Some((person.clone(), asked(&person, thing, verb)));
    }

    // *Arjun owes me the deck*.
    if let Some(owes) = low.iter().position(|w| w == "owes") {
        if !matches!(at(owes + 1), Some("me" | "us")) {
            return None;
        }
        let person = name(0, owes)?;
        let thing = thing(owes + 1, low.len());
        let verb = if thing.is_none() { "pay" } else { "send" };
        return Some((person.clone(), asked(&person, thing, verb)));
    }

    // *Arjun will send (me) the deck*.
    let will = low.iter().position(|w| w == "will" || w == "is")?;
    let verb_at = if at(will) == Some("is") {
        (at(will + 1) == Some("going") && at(will + 2) == Some("to")).then_some(will + 3)?
    } else {
        will + 1
    };
    let verb = at(verb_at)?;
    // *Mom will get groceries* hands the reader nothing; *Mom will get me
    // the charger* does.
    let to_me = matches!(at(verb_at + 1), Some("me" | "us"));
    if !HAND_VERBS.contains(&verb) || (matches!(verb, "get" | "give" | "bring") && !to_me) {
        return None;
    }
    let person = name(0, will)?;
    let thing = thing(verb_at + 1, low.len());
    if thing.is_none() && verb != "pay" {
        return None;
    }
    Some((person.clone(), asked(&person, thing, verb)))
}

/// Whether the words open with a marker - the test for offering what was said
/// aloud as a reminder rather than keeping it as a note.
pub fn is_marked(text: &str) -> bool {
    strip_marker(text.trim()).0
}

/// One intention found in a note.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Found {
    /// The block it is in.
    pub block: BlockId,
    /// The line, plain, with its spaces closed up and its list marker and box
    /// taken off - what a task made from it carries as its source.
    pub line: String,
    /// When the line's words were last written.
    pub written: Timestamp,
    /// Whether it is an open box.
    pub boxed: bool,
    /// What it says the reader will do.
    pub intention: Intention,
}

/// Every intention in a note, in reading order.
pub fn in_page(page: &Page, utc_offset_minutes: i16) -> Vec<Found> {
    let mut out = Vec::new();
    for held in page.in_order() {
        let Held { block, text, written, .. } = held;
        for raw in text.lines() {
            let raw = raw.trim_start();
            let raw =
                ["- ", "* ", "+ "].iter().find_map(|m| raw.strip_prefix(m)).unwrap_or(raw);
            let (boxed, raw) = if let Some(rest) = raw.strip_prefix("[ ]") {
                (true, rest)
            } else if raw.starts_with("[x]") || raw.starts_with("[X]") {
                // Ticked: done.
                continue;
            } else {
                (false, raw)
            };
            let line = markdown::shown(raw).split_whitespace().collect::<Vec<_>>().join(" ");
            if line.is_empty() {
                continue;
            }
            let Some(intention) = read_as(&line, written, utc_offset_minutes, false) else {
                continue;
            };
            let counts = if boxed { intention.day.is_some() } else { intention.marked };
            if counts {
                out.push(Found { block: block.clone(), line, written, boxed, intention });
            }
        }
    }
    out
}

/// Where a found intention stands with the reader's list.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Standing {
    /// Not on the list: offered.
    Offered,
    /// A task, open or done, was made from this line.
    OnList(TaskId),
}

/// The intentions in the reader's notes, with where each stands.
///
/// With `only`, every one in that note - archived or not - in reading order.
/// Without, only those **offered**: not on the list, written within
/// [`RECENT_DAYS`] of `now`, in notes on the shelf, the newest written first.
/// Neither ever offers a line whose task the reader took off the list. Ties
/// break on note, block and line, so every device lists them alike.
pub fn in_notes<'a>(
    notes: &'a Notes,
    tasks: &Tasks,
    now: Now,
    utc_offset_minutes: i16,
    only: Option<&NoteId>,
) -> Vec<(&'a Page, Found, Standing)> {
    let since = now.instant().as_millis() - RECENT_DAYS * DAY_MS;
    let pages: Vec<&Page> = match only {
        Some(note) => notes.page(note).into_iter().collect(),
        // Only lines written since `since` are offered, and no line of a
        // note was written after the note was last edited - so a note not
        // touched since then has nothing to offer and is not read at all
        // (ADR-0160). On a year of notes that is nearly every one of them.
        None => notes
            .pages()
            .into_iter()
            .filter(|page| !page.archived && page.edited.as_millis() >= since)
            .collect(),
    };
    let mut out: Vec<(&Page, Found, Standing)> = pages
        .into_iter()
        .flat_map(|page| {
            in_page(page, utc_offset_minutes).into_iter().map(move |found| (page, found))
        })
        .filter(|(page, found)| !tasks.let_go(&page.note, &found.line))
        .map(|(page, found)| {
            let standing = tasks
                .from_line(&page.note, &found.line)
                .map_or(Standing::Offered, |task| Standing::OnList(task.task.clone()));
            (page, found, standing)
        })
        .filter(|(_, found, standing)| {
            only.is_some()
                || (*standing == Standing::Offered && found.written.as_millis() >= since)
        })
        .collect();
    if only.is_none() {
        out.sort_by(|(a, x, _), (b, y, _)| {
            (y.written, &a.note, &x.block, &x.line)
                .cmp(&(x.written, &b.note, &y.block, &y.line))
        });
    }
    out
}

/// The marker the words open with, taken off: whether there was one, and the
/// rest.
fn strip_marker(text: &str) -> (bool, &str) {
    let lower = text.to_lowercase();
    for marker in MARKERS {
        if !lower.starts_with(marker) {
            continue;
        }
        // Lowercasing can change byte lengths outside ASCII; the markers are
        // ASCII but for one apostrophe, and `get` refuses a split mid-char.
        let Some(rest) = text.get(marker.len()..) else { continue };
        let at_a_boundary = marker.ends_with(':')
            || rest.is_empty()
            || rest.starts_with(|c: char| c.is_whitespace() || c == ':' || c == ',');
        if at_a_boundary {
            let rest = rest.trim_start_matches([':', ',']).trim_start();
            return (true, rest);
        }
    }
    (false, text)
}

/// The word just before `said` in `text`, if any.
fn word_before<'a>(text: &'a str, said: &str) -> Option<&'a str> {
    let at = text.find(said)?;
    text[..at].split_whitespace().last()
}

/// *at 6*: a bare hour after *at*, read as the hour a reminder is meant for.
fn bare_hour(text: &str) -> Option<(String, u32)> {
    let words: Vec<&str> = text.split_whitespace().collect();
    for (at, pair) in words.windows(2).enumerate() {
        if !pair[0].eq_ignore_ascii_case("at") {
            continue;
        }
        let digits = pair[1].trim_end_matches(|c: char| ",.;!?".contains(c));
        let Ok(hour) = digits.parse::<u32>() else { continue };
        if !(1..=12).contains(&hour) {
            continue;
        }
        let oclock = words.get(at + 2).is_some_and(|w| {
            w.trim_end_matches(|c: char| ",.;!?".contains(c)).eq_ignore_ascii_case("o'clock")
        });
        let said = if oclock {
            format!("{} {} {}", pair[0], pair[1], words[at + 2])
        } else {
            format!("{} {}", pair[0], pair[1])
        };
        let said = said.trim_end_matches(|c: char| ",.;!?".contains(c)).to_owned();
        let afternoon = (1..=7).contains(&hour);
        let minutes = match hour {
            12 => 12 * 60,
            _ if afternoon => (hour + 12) * 60,
            _ => hour * 60,
        };
        return Some((said, minutes));
    }
    None
}

/// What it is: the words with the time and its joining words taken out, the
/// small words about dates off its ends, its first letter capitalised. `None`
/// when no word with two letters is left.
fn title_of(text: &str, removed: &[String]) -> Option<String> {
    const GAP: &str = "\u{1}";
    let mut marked = text.to_owned();
    for said in removed {
        if let Some(at) = marked.find(said.as_str()) {
            marked.replace_range(at..at + said.len(), &format!(" {GAP} "));
        }
    }
    let mut words: Vec<&str> = Vec::new();
    for word in marked.split_whitespace() {
        if word == GAP {
            let joins = words.last().is_some_and(|last| {
                let last = last.trim_end_matches(',');
                JOINERS.iter().any(|joiner| last.eq_ignore_ascii_case(joiner))
            });
            if joins {
                words.pop();
            }
            continue;
        }
        words.push(word);
    }
    let filler = |word: &str| {
        let bare = word.trim_matches(|c: char| !c.is_alphanumeric());
        bare.is_empty() || FILLER.iter().any(|f| bare.eq_ignore_ascii_case(f))
    };
    while words.first().is_some_and(|w| filler(w)) {
        words.remove(0);
    }
    while words.last().is_some_and(|w| filler(w)) {
        words.pop();
    }
    let joined = words.join(" ");
    let joined = joined.trim_end_matches(|c: char| ",.;:-\u{2013}\u{2014}".contains(c)).trim();
    let letters = joined.chars().filter(|c| c.is_alphabetic()).count();
    if letters < 2 {
        return None;
    }
    let mut chars = joined.chars();
    let first = chars.next()?;
    let title: String = first.to_uppercase().chain(chars).collect();
    Some(title.chars().take(LONGEST_TITLE).collect())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{BlockId, NoteId, OpId, Seq, TaskId};
    use crate::op::{Op, OpKind, PendingOp, TaskSource};
    use crate::projection::Projection;

    /// Monday 12 Oct 2026, 10:00 in India (UTC+5:30).
    const IST: i16 = 330;
    fn monday_ten() -> Timestamp {
        at(2026, 10, 12, 10, 0)
    }

    /// Local wall time in India as an instant.
    fn at(year: i64, month: u32, day: u32, hour: u32, minute: u32) -> Timestamp {
        let days = civil(year, month, day);
        Timestamp::from_millis(
            days * DAY_MS + i64::from(hour * 60 + minute) * MINUTE_MS
                - i64::from(IST) * MINUTE_MS,
        )
    }

    fn civil(year: i64, month: u32, day: u32) -> i64 {
        // Howard Hinnant's days_from_civil.
        let y = if month <= 2 { year - 1 } else { year };
        let era = y.div_euclid(400);
        let yoe = y - era * 400;
        let m = i64::from(month);
        let doy = (153 * (if m > 2 { m - 3 } else { m + 9 }) + 2) / 5 + i64::from(day) - 1;
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
        era * 146_097 + doe - 719_468
    }

    fn said(text: &str) -> Intention {
        read(text, monday_ten(), IST).unwrap_or_else(|| panic!("{text:?} says nothing"))
    }

    fn now() -> Now {
        Now::at(monday_ten())
    }

    #[test]
    fn the_reading_says_when_in_a_few_plain_words() {
        assert_eq!(
            said("remind me to call Asha at 6").when_said(now()).as_deref(),
            Some("Today, 6:00 pm")
        );
        assert_eq!(
            said("remind me to call Mum tomorrow at 6 pm").when_said(now()).as_deref(),
            Some("Tomorrow, 6:00 pm")
        );
        assert_eq!(
            said("submit the essay by friday 5 pm").when_said(now()).as_deref(),
            Some("By Friday, 5:00 pm")
        );
        assert_eq!(
            said("submit the essay by tomorrow").when_said(now()).as_deref(),
            Some("By tomorrow")
        );
        // Further than a week names the date, never a bare weekday that
        // could be this week's.
        assert_eq!(
            said("dentist on 25 october").when_said(now()).as_deref(),
            Some("Sunday 25 October")
        );
    }

    #[test]
    fn what_came_of_a_call_is_kept_with_who_it_was_with() {
        // Monday 12 Oct: Friday is the 16th, Thursday the 15th.
        let deck = said("just had a call with Priya: deck by Friday");
        assert_eq!(deck.title, "Deck (Priya)");
        assert!(deck.marked && deck.deadline);
        assert_eq!(deck.day, Some(civil(2026, 10, 16)));
        let mocks = said("Meeting with the design team - share the mocks by Thursday 5 pm");
        assert_eq!(mocks.title, "Share the mocks (design team)");
        assert_eq!(mocks.minutes, Some(17 * 60));
        // A lone name typed in lower case gets its capital.
        assert_eq!(
            said("1:1 with riya: thank her for the demo").title,
            "Thank her for the demo (Riya)"
        );
        assert_eq!(
            said("after the call with Arjun, send the numbers").title,
            "Send the numbers (Arjun)"
        );
        // Said, so offered with no time: what was agreed is the point.
        assert!(said("standup with the team: update the tracker").marked);

        // What was agreed or promised is something to do.
        for (words, title) in [
            ("I agreed to send the numbers by Thursday", "Send the numbers"),
            ("promised to review Kabir's PR tomorrow", "Review Kabir's PR"),
            ("I said I'd share the notes tonight", "Share the notes"),
        ] {
            let read = said(words);
            assert_eq!(read.title, title, "{words:?}");
            assert!(read.marked, "{words:?}");
        }

        // Not a call before a break: read as ever, nobody added.
        assert_eq!(said("call with priya at 5").title, "Call with priya");
        assert_eq!(said("Groceries: milk and eggs tomorrow").title, "Groceries: milk and eggs");
        assert!(!said("a call with someone I met, maybe a whole crowd of people: fine")
            .title
            .contains('('));
    }

    #[test]
    fn what_someone_owes_the_reader_is_asked_about_on_its_day() {
        // (words, who, the question its day asks)
        for (words, who, asked) in [
            ("Arjun owes me the deck by Thursday", "Arjun", "Did Arjun send the deck?"),
            ("arjun owes me the deck", "Arjun", "Did Arjun send the deck?"),
            (
                "waiting on Priya for the numbers by Friday",
                "Priya",
                "Did Priya send the numbers?",
            ),
            ("I'm waiting on priya for the numbers", "Priya", "Did Priya send the numbers?"),
            ("waiting for the report from Kabir", "Kabir", "Did Kabir send the report?"),
            ("still waiting for my notes from riya", "Riya", "Did Riya send your notes?"),
            ("Arjun will send the deck on Monday", "Arjun", "Did Arjun send the deck?"),
            ("Arjun will send me the deck tomorrow", "Arjun", "Did Arjun send the deck?"),
            ("Mom will bring me the charger", "Mom", "Did Mom bring you the charger?"),
            ("Kabir will return my book", "Kabir", "Did Kabir return your book?"),
            ("Kabir is going to share the mocks", "Kabir", "Did Kabir share the mocks?"),
            ("Priya owes me 500", "Priya", "Did Priya pay 500?"),
            ("Rahul owes me", "Rahul", "Did Rahul pay you back?"),
            ("waiting on Priya", "Priya", "Did Priya get back to you?"),
            (
                "waiting to hear back from Neha Singh",
                "Neha Singh",
                "Did Neha Singh get back to you?",
            ),
            ("waiting on Priya to send the numbers", "Priya", "Did Priya send the numbers?"),
        ] {
            let read = said(words);
            assert_eq!(read.owed_by.as_deref(), Some(who), "{words:?}");
            assert_eq!(read.reply_to, None, "{words:?}");
            assert_eq!(read.title, asked, "{words:?}");
        }
        // The question replaces the call it came from.
        let call = said("call with Priya: Arjun will send the deck by Friday");
        assert_eq!(call.title, "Did Arjun send the deck?");
    }

    #[test]
    fn a_day_said_with_what_is_owed_is_when_it_is_due_from_them() {
        let thursday = said("Arjun owes me the deck by Thursday");
        assert!(thursday.deadline);
        assert_eq!(thursday.due(), Some(at(2026, 10, 15, 23, 59)));
        // A time to do it, said of them, is when it is due: there is no
        // reminder of the reader's own.
        let five = said("Arjun will send the deck at 5 pm on Wednesday");
        assert!(five.deadline);
        assert_eq!(five.due(), Some(at(2026, 10, 14, 17, 0)));
        assert_eq!(five.reminder(now()), None);
        // Nothing said, nothing due: it goes on the list.
        assert_eq!(said("Arjun owes me the deck").due(), None);
    }

    #[test]
    fn nobody_owes_the_reader_in_words_that_name_no_one() {
        for words in [
            "who owes me money",
            "I owe Arjun the deck",
            "the client owes me the payment",
            "he owes me 500",
            "waiting for results",
            "waiting on approval for the budget",
            "waiting for the bus",
            "Mom will get groceries",
            "I will send the deck",
            "Arjun will call",
            "send the deck to Arjun by Thursday",
            "what am I waiting on",
        ] {
            let owed = read(words, monday_ten(), IST).and_then(|read| read.owed_by);
            assert_eq!(owed, None, "{words:?}");
        }
    }

    #[test]
    fn words_that_say_reply_to_are_someone_to_get_back_to() {
        let tonight = said("reply to aman tonight");
        assert_eq!(tonight.title, "Get back to Aman");
        assert_eq!(tonight.reply_to.as_deref(), Some("Aman"));
        assert_eq!(tonight.minutes, Some(TONIGHT_MINUTES));
        for (words, title, person) in [
            ("remind me to get back to Mom", "Get back to Mom", "Mom"),
            ("call Riya back", "Get back to Riya", "Riya"),
            ("text my mom back", "Get back to Mom", "Mom"),
            ("respond to professor sharma", "Get back to Professor Sharma", "Professor Sharma"),
            ("reply to Aman about the match", "Get back to Aman about the match", "Aman"),
        ] {
            let read = said(words);
            assert_eq!(read.title, title, "{words:?}");
            assert_eq!(read.reply_to.as_deref(), Some(person), "{words:?}");
        }
    }

    #[test]
    fn a_reply_to_a_thing_is_not_a_person() {
        for words in [
            "reply to the email from HR",
            "remind me to reply to all the comments",
            "call the bank back",
            "reply to every one of the comments on the post",
            "reply tomorrow",
            "remind me to get back to work at 3",
            "get back to studying after lunch",
            "reply to him tonight",
            "respond to the feedback",
            "get back to it",
        ] {
            assert_eq!(
                read(words, monday_ten(), IST).and_then(|r| r.reply_to),
                None,
                "{words:?}"
            );
        }
    }

    /// A line in a note keeps its own words and stays homework: its task's
    /// source is the note, and a task has one source (ADR-0194).
    #[test]
    fn a_reply_in_a_note_keeps_its_words() {
        let line =
            read_as("reply to Prof Sharma about the lab tomorrow", monday_ten(), IST, false)
                .expect("an intention");
        assert_eq!(line.title, "Reply to Prof Sharma about the lab");
        assert_eq!(line.reply_to, None);
    }

    #[test]
    fn words_with_no_day_or_time_say_no_when() {
        assert_eq!(said("remind me to buy milk").when_said(now()), None);
    }

    #[test]
    fn remind_me_to_is_a_task_planned_for_the_time_it_says() {
        let call = said("remind me to call Mum tomorrow at 6 pm");
        assert_eq!(call.title, "Call Mum");
        assert!(call.marked);
        assert_eq!(call.said.as_deref(), Some("tomorrow at 6 pm"));
        assert_eq!(call.planned(now()), Some(at(2026, 10, 13, 18, 0)));
        assert_eq!(call.due(), None, "a time to do it is not a deadline");
    }

    #[test]
    fn a_bare_hour_after_at_is_the_hour_a_person_means() {
        assert_eq!(
            said("remind me to call Mum at 6").planned(now()),
            Some(at(2026, 10, 12, 18, 0))
        );
        assert_eq!(said("gym at 7").planned(now()), Some(at(2026, 10, 12, 19, 0)));
        // Nine is gone at ten on Monday, so it is Tuesday's nine.
        assert_eq!(said("revise at 9").planned(now()), Some(at(2026, 10, 13, 9, 0)));
        assert_eq!(said("lunch with Asha at 12").planned(now()), Some(at(2026, 10, 12, 12, 0)));
        assert_eq!(said("lunch with Asha at 12").title, "Lunch with Asha");
    }

    #[test]
    fn a_time_alone_is_today_until_it_has_gone() {
        assert_eq!(
            said("take the medicine at 4 pm").planned(now()),
            Some(at(2026, 10, 12, 16, 0))
        );
        assert_eq!(
            said("take the medicine at 8 am").planned(now()),
            Some(at(2026, 10, 13, 8, 0))
        );
    }

    #[test]
    fn a_deadline_is_due_and_rings_the_morning_of() {
        let form = said("submit the form by Friday");
        assert_eq!(form.title, "Submit the form");
        assert!(form.deadline);
        // The last minute of Friday 16 Oct, and nine that morning to say so.
        assert_eq!(form.due(), Some(at(2026, 10, 16, 23, 59)));
        assert_eq!(form.planned(now()), Some(at(2026, 10, 16, 9, 0)));

        let fee = said("pay the exam fee by 5 pm");
        assert!(fee.deadline);
        assert_eq!(fee.due(), Some(at(2026, 10, 12, 17, 0)));
    }

    #[test]
    fn a_day_alone_is_due_that_day_and_rings_that_morning() {
        let bank = said("call the bank on Wednesday");
        assert_eq!(bank.title, "Call the bank");
        assert_eq!(bank.due(), Some(at(2026, 10, 14, 23, 59)));
        assert_eq!(bank.planned(now()), Some(at(2026, 10, 14, 9, 0)));
        // Today's nine has gone: due tonight, no ring in the past.
        let today = said("call the bank today");
        assert_eq!(today.planned(now()), None);
        assert_eq!(today.due(), Some(at(2026, 10, 12, 23, 59)));
        assert_eq!(
            said("remind me to call Asha tonight").planned(now()),
            Some(at(2026, 10, 12, 20, 0))
        );
    }

    #[test]
    fn the_title_keeps_the_thing_and_the_place_and_drops_the_when() {
        assert_eq!(
            said("meet Raj at 5 pm at British Council").title,
            "Meet Raj at British Council"
        );
        assert_eq!(said("Remind me tomorrow to book the tickets").title, "Book the tickets");
        assert_eq!(said("don't forget to buy milk").title, "Buy milk");
        assert_eq!(said("todo: email Prof. Rao").title, "Email Prof. Rao");
        assert_eq!(said("need to finish chapter 4, tomorrow").title, "Finish chapter 4");
    }

    #[test]
    fn a_marker_must_end_where_a_word_does() {
        assert!(!said("must-read books for the GRE").marked);
        assert!(!said("reminders are useful").marked);
        assert!(is_marked("Remind me to call Mum"));
        assert!(!is_marked("Call Mum"));
    }

    #[test]
    fn words_that_say_only_when_are_not_an_intention() {
        assert!(read("remind me tomorrow at 6", monday_ten(), IST).is_none());
        assert!(read("todo:", monday_ten(), IST).is_none());
    }

    fn op(seq: u64, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{seq}")), monday_ten(), kind).commit(Seq::new(seq))
    }

    fn note(text: &str) -> Notes {
        let mut notes = Notes::default();
        notes.apply(&op(1, OpKind::NoteCreated { note: NoteId::new("n") }));
        for (i, line) in text.split("\n\n").enumerate() {
            notes.apply(&op(
                2 + i as u64,
                OpKind::BlockUpserted {
                    note: NoteId::new("n"),
                    block: BlockId::new(format!("b{i}")),
                    parent: None,
                    order: i as u32,
                    text: line.to_owned(),
                },
            ));
        }
        notes
    }

    #[test]
    fn a_note_offers_what_it_says_to_do_and_not_its_shopping_list() {
        let notes = note(
            "Remember to email Prof. Rao by Friday\n\n- [ ] passport\n\n- [ ] submit the form \
             by 24 Oct\n\n- [x] book the hall on Monday\n\nRead the chapter on Bayes",
        );
        let page = notes.page(&NoteId::new("n")).expect("note");
        let found = in_page(page, IST);
        let lines: Vec<&str> = found.iter().map(|f| f.line.as_str()).collect();
        assert_eq!(
            lines,
            ["Remember to email Prof. Rao by Friday", "submit the form by 24 Oct"]
        );
        assert!(found[1].boxed);
        assert_eq!(found[1].intention.title, "Submit the form");
    }

    #[test]
    fn a_line_on_the_list_says_so_and_one_let_go_is_not_offered_again() {
        let notes =
            note("Remember to email Prof. Rao by Friday\n\nneed to renew the library card");
        let mut tasks = Tasks::default();
        let from = |line: &str| {
            Some(TaskSource::Note { note: NoteId::new("n"), line: line.to_owned() })
        };
        let set = |task: &str, line: &str| OpKind::TaskSet {
            task: TaskId::new(task),
            title: "x".to_owned(),
            due: None,
            planned: None,
            minutes: None,
            concept: None,
            source: from(line),
            repeat: None,
        };
        let n = NoteId::new("n");

        let offered = in_notes(&notes, &tasks, now(), IST, None);
        assert_eq!(offered.len(), 2);

        tasks.apply(&op(1, set("t1", "Remember to email Prof. Rao by Friday")));
        let in_note = in_notes(&notes, &tasks, now(), IST, Some(&n));
        assert_eq!(in_note[0].2, Standing::OnList(TaskId::new("t1")));
        assert_eq!(in_notes(&notes, &tasks, now(), IST, None).len(), 1);

        tasks.apply(&op(2, set("t2", "need to renew the library card")));
        tasks.apply(&op(3, OpKind::TaskDropped { task: TaskId::new("t2") }));
        assert!(tasks.let_go(&n, "need to renew the library card"));
        assert!(in_notes(&notes, &tasks, now(), IST, None).is_empty());
        assert_eq!(in_notes(&notes, &tasks, now(), IST, Some(&n)).len(), 1, "let go is gone");
    }

    #[test]
    fn the_task_list_offers_only_what_was_written_lately() {
        let notes = note("need to renew the library card");
        let later = Now::at(at(2026, 10, 30, 10, 0));
        assert!(in_notes(&notes, &Tasks::default(), later, IST, None).is_empty());
        assert_eq!(
            in_notes(&notes, &Tasks::default(), later, IST, Some(&NoteId::new("n"))).len(),
            1
        );
    }

    // -- Repeats said in the words (ADR-0211) --------------------------------

    #[test]
    fn rent_on_the_1st_every_month_starts_on_the_coming_1st() {
        let rent = said("Pay rent on the 1st every month");
        assert_eq!(rent.title, "Pay rent");
        let rule = rent.repeat.clone().expect("a repeat");
        assert_eq!(rule.every, crate::op::Every::Month { day: 1, months: 1 });
        assert_eq!(rule.ends, None);
        assert_eq!(rent.due(), Some(at(2026, 11, 1, 23, 59)));
        assert_eq!(
            rent.when_said(now()).as_deref(),
            Some("Every month on the 1st, from Sunday 1 November")
        );
    }

    #[test]
    fn until_friday_ends_a_repeat_and_is_not_its_deadline() {
        let vitamin = said("remind me to take vitamin D daily until Friday");
        assert_eq!(vitamin.title, "Take vitamin D");
        assert!(!vitamin.deadline);
        let rule = vitamin.repeat.clone().expect("a repeat");
        assert_eq!(rule.every, crate::op::Every::Day { at: Vec::new() });
        assert_eq!(rule.ends, Some(crate::op::Ends::On { at: at(2026, 10, 16, 23, 59) }));
        assert_eq!(vitamin.due(), Some(at(2026, 10, 12, 23, 59)), "from today");
    }

    #[test]
    fn a_course_of_medicine_takes_its_doses_and_its_days() {
        let course = said("Antibiotic 3 times a day for 5 days");
        assert_eq!(course.title, "Antibiotic");
        let rule = course.repeat.clone().expect("a repeat");
        assert_eq!(rule.every, crate::op::Every::Day { at: vec![480, 840, 1200] });
        assert_eq!(rule.ends, Some(crate::op::Ends::On { at: at(2026, 10, 16, 23, 59) }));
        assert_eq!(course.planned(now()), Some(at(2026, 10, 12, 14, 0)), "the next dose");
        assert_eq!(course.due(), None, "a dose is a time to take it, not a deadline");
    }

    #[test]
    fn every_sunday_at_6_starts_on_the_next_sunday_at_six_in_the_evening() {
        let call = said("call Mum every Sunday at 6");
        assert_eq!(call.title, "Call Mum");
        assert_eq!(
            call.repeat.as_ref().map(|r| r.every.clone()),
            Some(crate::op::Every::Week { days: 64 })
        );
        assert_eq!(call.planned(now()), Some(at(2026, 10, 18, 18, 0)));
        assert_eq!(
            call.when_said(now()).as_deref(),
            Some("Every Sunday at 6:00 pm, from Sunday 18 October")
        );
    }

    #[test]
    fn words_with_no_rhythm_in_them_are_read_as_before() {
        for text in ["call Mum tomorrow at 6", "Submit the form by Friday", "Read chapter 5"] {
            assert_eq!(read(text, monday_ten(), IST).and_then(|i| i.repeat), None, "{text}");
        }
    }
}
