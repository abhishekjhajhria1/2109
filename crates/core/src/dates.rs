//! Dates, times and places found in what the reader kept (ADR-0111).
//!
//! A poster kept as a screenshot says *GMAT info session, Fri 24 Oct, 6 pm,
//! British Council*, and until this module it stayed words. This reads a
//! note's lines and answers each [`FoundDate`]: a day, perhaps a time, perhaps a
//! place, what it is, and the words that said it.
//!
//! # Rules, not a model
//!
//! Every surface asks this one function, so a note shows the same dates on the
//! phone and in the browser (I-9) and nothing leaves the device to find them.
//! The price is that it reads English and the forms below - and the forms were
//! chosen so that **a wrong date is rarer than a missed one**, because a missed
//! date costs nothing and a wrong one costs the reader a *Hide*:
//!
//! - A numeric date needs a four-digit year. `3/4` is a fraction and `24/10`
//!   is too, often enough.
//! - A time alone is not a date. `10:30` in a note about ratios is a ratio.
//! - A bare weekday needs *on*, *this*, *next*, *by*, *till* or *until* before
//!   it, or a time beside it. Robinson Crusoe's Friday is not an appointment.
//! - *May* and *March*, and the three-letter weekdays that are also words
//!   (*Sat*, *Sun*, *Wed*), count only with a capital.
//!
//! # Against when the line was written
//!
//! *Tomorrow* in a line written on Monday is Tuesday, whenever the note is
//! read. So relative words resolve against [`Held::written`], and a date with
//! no year is the first one from three months before that day. Neither ever looks at the clock:
//! this is a pure function of the note and the reader's offset, and *whether a
//! date is still ahead* is the only question that takes [`Now`].
//!
//! # Nothing is stored
//!
//! A found date is derived from the note and is wrong the moment it is edited, so
//! it is never an op (rule 2). What the reader *says* about one is not
//! derivable - *this is not a date* - and that is `DateHidden`, folded by
//! [`crate::projection::notes::Notes`].

use crate::ids::{BlockId, NoteId};
use crate::markdown;
use crate::projection::notes::{Held, Notes, Page};
use crate::time::{Now, Timestamp};

const DAY_MS: i64 = 86_400_000;
const MINUTE_MS: i64 = 60_000;

/// The longest a title or a place is kept, in characters.
const LONGEST: usize = 80;

/// How many lines after a dated line are looked at for its time and its
/// place, and how many before. A poster's *Date:*, *Time:* and *Venue:* lines
/// sit within this of each other.
const AFTER: usize = 3;
const BEFORE: usize = 2;

/// A date, perhaps a time, perhaps a place, found in one line of a note.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct FoundDate {
    /// The block the date was said in.
    pub block: BlockId,
    /// The words that said it, exactly as written: `Fri 24 Oct, 6 pm`.
    ///
    /// With the note and the block, this is what a hidden date is known
    /// by - so editing `6 pm` to `7 pm` offers it again, which is right: it is
    /// a different appointment.
    pub said: String,
    /// What it is, from the line: `GMAT info session`. When the line is only a
    /// date - a poster's `Date: 24 Oct` - the nearest line above it, or the
    /// note's title.
    pub title: String,
    /// The whole line, plain, with its spaces closed up. A task made from this
    /// carries it as its source, so the task still says what it was about
    /// after the note is edited (ADR-0104).
    pub line: String,
    /// The first day, as a local day number.
    pub day: i64,
    /// The last day: the same as [`Self::day`] unless a span of days was said.
    pub last_day: i64,
    /// Minutes after local midnight it starts, when a time was said.
    pub minutes: Option<u32>,
    /// Minutes after local midnight it ends, when a span of times was said.
    /// Earlier than [`Self::minutes`] means the next day.
    pub until: Option<u32>,
    /// Where, when the note said.
    pub place: Option<String>,
    /// Whether it is a deadline - said with *by*, *before*, *due*, *closes* -
    /// rather than a thing that happens.
    pub deadline: bool,
    /// The reader's offset from UTC when it was read, in milliseconds.
    offset_ms: i64,
}

/// A time to be reminded of a found date, worded: [`FoundDate::reminders`].
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Reminder {
    /// What the choice is called: `An hour before`.
    pub label: &'static str,
    /// When.
    pub at: Timestamp,
}

impl FoundDate {
    /// Whether nothing but a day was said.
    pub fn all_day(&self) -> bool {
        self.minutes.is_none()
    }

    /// When it begins: the time said, or local midnight of its first day.
    pub fn start(&self) -> Timestamp {
        self.local(self.day, self.minutes.unwrap_or(0))
    }

    /// When it is over: the end of a span of times, the moment itself when only
    /// a time was said, or the midnight after its last day.
    pub fn over(&self) -> Timestamp {
        match (self.minutes, self.until) {
            (Some(from), Some(to)) => {
                let day = if to <= from { self.day + 1 } else { self.day };
                self.local(day, to)
            }
            (Some(_), None) => self.start(),
            (None, _) => self.local(self.last_day + 1, 0),
        }
    }

    /// Whether it is still to come.
    pub fn ahead(&self, now: Now) -> bool {
        self.over() >= now.instant()
    }

    /// What a task made from this is due by: the time said, or the last
    /// minute of its last day - as the phone's own deadlines are.
    pub fn due(&self) -> Timestamp {
        match self.minutes {
            Some(_) => self.start(),
            None => Timestamp::from_millis(self.over().as_millis() - MINUTE_MS),
        }
    }

    /// Where a calendar entry for this begins and ends.
    ///
    /// A time alone gets an hour, which is what a calendar app gives an event
    /// it is handed without an end; the reader sees it before saving.
    pub fn calendar(&self) -> (Timestamp, Timestamp) {
        let start = self.start();
        let end = match (self.minutes, self.until) {
            (Some(_), None) => Timestamp::from_millis(start.as_millis() + 60 * MINUTE_MS),
            _ => self.over(),
        };
        (start, end)
    }

    /// When the reader might want to hear about it, latest first, and only the
    /// ones still ahead of `now`.
    ///
    /// An hour before something with a time; that morning at eight; the evening
    /// before at eight; and a week before a deadline, because a form is filled
    /// in days before it closes. When every one of those has passed and the
    /// thing has not, *when it starts*.
    pub fn reminders(&self, now: Now) -> Vec<Reminder> {
        let now = now.instant();
        let start = self.start();
        let mut out = Vec::new();
        if self.minutes.is_some() {
            out.push(Reminder {
                label: "An hour before",
                at: Timestamp::from_millis(start.as_millis() - 60 * MINUTE_MS),
            });
        }
        // "That morning" is no use for something at nine in the morning.
        if self.minutes.is_none_or_late() {
            out.push(Reminder { label: "That morning", at: self.local(self.day, 8 * 60) });
        }
        out.push(Reminder {
            label: "The evening before",
            at: self.local(self.day - 1, 20 * 60),
        });
        if self.deadline {
            out.push(Reminder { label: "A week before", at: self.local(self.day - 7, 8 * 60) });
        }
        out.retain(|reminder| reminder.at > now);
        if out.is_empty() && start > now {
            out.push(Reminder { label: "When it starts", at: start });
        }
        out
    }

    /// The instant `minutes` after local midnight on local day `day`.
    fn local(&self, day: i64, minutes: u32) -> Timestamp {
        Timestamp::from_millis(day * DAY_MS + i64::from(minutes) * MINUTE_MS - self.offset_ms)
    }
}

/// `Option<u32>` minutes: none, or late enough in the day for a morning
/// reminder to come first.
trait Morning {
    fn is_none_or_late(&self) -> bool;
}

impl Morning for Option<u32> {
    fn is_none_or_late(&self) -> bool {
        self.map_or(true, |minutes| minutes >= 10 * 60)
    }
}

/// Every date said in a note, in reading order.
///
/// `utc_offset_minutes` is the reader's own offset, which places a written
/// day and a said time in their day rather than Greenwich's.
pub fn find(page: &Page, utc_offset_minutes: i16) -> Vec<FoundDate> {
    find_lines(&lines_of(page), page.title.as_deref(), utc_offset_minutes)
}

/// Every date said in a note, read once and remembered until the note's
/// words change (ADR-0160). The same answer as [`find`], which it calls.
///
/// A refresh asks what is coming up half a dozen times, and tokenising every
/// line of every note each time was most of what a refresh cost on a year of
/// notes. Nearly every note is unchanged from one refresh to the next.
pub fn found_in(notes: &Notes, page: &Page, utc_offset_minutes: i16) -> Vec<FoundDate> {
    notes.dates_memo().get((page.note.clone(), utc_offset_minutes), page.fingerprint(), || {
        find(page, utc_offset_minutes)
    })
}

/// Every date said in plain lines, each written at its own instant - a chat
/// exported from WhatsApp, where *tomorrow* means the day after the message
/// (ADR-0146). The lines are read exactly as a note's are, and each is named
/// `line-N` in [`FoundDate::block`].
pub fn find_in(lines: &[(Timestamp, String)], utc_offset_minutes: i16) -> Vec<FoundDate> {
    let lines: Vec<Line> = lines
        .iter()
        .enumerate()
        .flat_map(|(n, (written, text))| {
            text.lines().map(move |raw| Line {
                block: BlockId::new(format!("line-{n}")),
                text: markdown::shown(raw.trim())
                    .split_whitespace()
                    .collect::<Vec<_>>()
                    .join(" "),
                written: *written,
            })
        })
        .filter(|line| !line.text.is_empty())
        .collect();
    find_lines(&lines, None, utc_offset_minutes)
}

fn find_lines(
    lines: &[Line],
    page_title: Option<&str>,
    utc_offset_minutes: i16,
) -> Vec<FoundDate> {
    let offset_ms = i64::from(utc_offset_minutes) * MINUTE_MS;
    let read: Vec<Read> = lines.iter().map(|line| read_line(&line.text)).collect();

    let mut out = Vec::new();
    for (index, line) in lines.iter().enumerate() {
        let here = &read[index];
        if here.dates.is_empty() {
            continue;
        }
        let written = (line.written.as_millis() + offset_ms).div_euclid(DAY_MS);

        // A poster's lines: a time or a place on a line near a dated one, with
        // no date of its own, belongs to it. Never across another date.
        let near = |range: Vec<usize>| -> Vec<usize> {
            range.into_iter().take_while(|&other| read[other].dates.is_empty()).collect()
        };
        let after = near((index + 1..lines.len().min(index + 1 + AFTER)).collect());
        let before = near((index.saturating_sub(BEFORE)..index).rev().collect());

        let only = here.dates.len() == 1;
        for date in &here.dates {
            let Some((day, last_day)) = date.when.resolve(written) else { continue };

            let mut time = date.time.clone();
            let mut said = date.said.clone();
            if time.is_none() && only {
                if let Some(found) = after
                    .iter()
                    .chain(&before)
                    .find_map(|&other| read[other].times.first().cloned())
                {
                    said = format!("{said}, {}", found.said);
                    time = Some(found);
                }
            }
            // A bare weekday is a date only with a time beside it.
            if date.when.needs_a_time() && time.is_none() {
                continue;
            }

            let place = here.place.clone().or_else(|| {
                if !only {
                    return None;
                }
                after
                    .iter()
                    .chain(&before)
                    .find_map(|&other| read[other].labelled_place.clone())
            });

            let title = date
                .title
                .clone()
                .or_else(|| {
                    before
                        .iter()
                        .find(|&&other| read[other].is_a_heading_line())
                        .map(|&other| cut(&lines[other].text))
                })
                .or_else(|| page_title.map(cut).filter(|title| !title.is_empty()))
                .unwrap_or_else(|| cut(&line.text));

            out.push(FoundDate {
                block: line.block.clone(),
                said,
                title,
                line: line.text.clone(),
                day,
                last_day,
                minutes: time.as_ref().map(|time| time.from),
                until: time.as_ref().and_then(|time| time.to),
                place,
                deadline: date.deadline,
                offset_ms,
            });
        }
    }
    out
}

/// Every date still ahead in the reader's notes, soonest first, with the note
/// it was found in.
///
/// **What is offered, and what is not.** Not a date the reader hid. Not one
/// from a note put away, unless `only` names that note - a note's own sheet
/// shows its own dates wherever it lives. Not one from a blank note, of which
/// there are none with a date anyway. Ties break on note, block and words, so
/// the list is the same on every device.
pub fn coming<'a>(
    notes: &'a Notes,
    now: Now,
    utc_offset_minutes: i16,
    only: Option<&NoteId>,
) -> Vec<(&'a Page, FoundDate)> {
    let pages: Vec<&Page> = match only {
        Some(note) => notes.page(note).into_iter().collect(),
        None => notes.pages().into_iter().filter(|page| !page.archived).collect(),
    };
    let mut out: Vec<(&Page, FoundDate)> = pages
        .into_iter()
        .flat_map(|page| {
            found_in(notes, page, utc_offset_minutes)
                .into_iter()
                .map(move |found| (page, found))
        })
        .filter(|(page, found)| {
            found.ahead(now) && !notes.is_hidden(&page.note, &found.block, &found.said)
        })
        .collect();
    out.sort_by(|(a, x), (b, y)| {
        (x.start(), &a.note, &x.block, &x.said).cmp(&(y.start(), &b.note, &y.block, &y.said))
    });
    out
}

// ---- Lines ----

/// One line of a note, plain, with the block it is in and when it was written.
struct Line {
    block: BlockId,
    text: String,
    written: Timestamp,
}

/// Every non-blank line, in reading order. A block holding several lines - a
/// pasted poster, a screenshot's paragraph - is read line by line, because a
/// poster's *Date:* and *Venue:* are lines, not sentences.
fn lines_of(page: &Page) -> Vec<Line> {
    let mut out = Vec::new();
    for held in page.in_order() {
        let Held { block, text, written, .. } = held;
        for raw in text.lines() {
            // A list's marker and a box's are not words: `- [x] call the bank`
            // is about calling the bank.
            let raw = raw.trim_start();
            let raw = ["- ", "* ", "+ "]
                .iter()
                .find_map(|marker| raw.strip_prefix(marker))
                .unwrap_or(raw);
            let raw = ["[ ]", "[x]", "[X]"]
                .iter()
                .find_map(|marker| raw.strip_prefix(marker))
                .unwrap_or(raw);
            let text = markdown::shown(raw).split_whitespace().collect::<Vec<_>>().join(" ");
            if !text.is_empty() {
                out.push(Line { block: block.clone(), text, written });
            }
        }
    }
    out
}

/// What one line holds.
pub(crate) struct Read {
    pub(crate) dates: Vec<DateHit>,
    /// Times on the line that no date on it took.
    pub(crate) times: Vec<TimeHit>,
    /// A place said on this line, labelled or after *at*.
    place: Option<String>,
    /// A place on a labelled line - `Venue: ...` - for a dated line nearby.
    labelled_place: Option<String>,
    /// Whether the line is words that could name what a date below it is:
    /// not a date, not a time, not a labelled line.
    heading: bool,
}

impl Read {
    fn is_a_heading_line(&self) -> bool {
        self.heading
    }
}

/// A date found on a line.
pub(crate) struct DateHit {
    pub(crate) when: When,
    pub(crate) said: String,
    pub(crate) time: Option<TimeHit>,
    pub(crate) deadline: bool,
    /// What the line says it is, when the line says more than the date.
    title: Option<String>,
}

/// A time found on a line.
#[derive(Clone)]
pub(crate) struct TimeHit {
    pub(crate) from: u32,
    to: Option<u32>,
    pub(crate) said: String,
    first: usize,
    last: usize,
}

/// A day, as said.
#[derive(Clone, Copy, Debug)]
pub(crate) enum When {
    /// A day of a month, with a year or not, and perhaps a last day.
    On { year: Option<i64>, month: u32, day: u32, to: Option<(u32, u32)> },
    /// So many days after the line was written: *today*, *tomorrow*.
    After(i64),
    /// A weekday, 0 for Monday. `next` is the one in the week after;
    /// `qualified` is whether a word before it made it a date by itself.
    Weekday { which: i64, next: bool, qualified: bool },
}

impl When {
    fn needs_a_time(self) -> bool {
        matches!(self, When::Weekday { qualified: false, .. })
    }

    /// The first and last local day, against the day the line was written.
    pub(crate) fn resolve(self, written: i64) -> Option<(i64, i64)> {
        match self {
            When::After(days) => Some((written + days, written + days)),
            When::Weekday { which, next, .. } => {
                let today = (written + 3).rem_euclid(7);
                let day = if next {
                    written - today + 7 + which
                } else {
                    written + (which - today).rem_euclid(7)
                };
                Some((day, day))
            }
            When::On { year, month, day, to } => {
                let first = match year {
                    Some(year) => civil_day(year, month, day)?,
                    None => next_from(written - LOOKS_BACK_DAYS, month, day)?,
                };
                let last = match to {
                    None => first,
                    Some((to_month, to_day)) => {
                        let (year, _, _) = civil_of(first);
                        let last = civil_day(year, to_month, to_day)
                            .filter(|&last| last >= first)
                            .or_else(|| civil_day(year + 1, to_month, to_day))?;
                        if last - first > 62 {
                            return None;
                        }
                        last
                    }
                };
                Some((first, last))
            }
        }
    }
}

/// How far back a date with no year may be. *Results came 2 Oct*, written on
/// the 19th, is this October's; *Exam 15 May*, written in October, is next
/// May's - nobody writes down a May that has gone without saying which.
const LOOKS_BACK_DAYS: i64 = 92;

/// The first `month`/`day` on or after local day `from`. A 29 February is the
/// next one there is.
fn next_from(from: i64, month: u32, day: u32) -> Option<i64> {
    let (year, _, _) = civil_of(from);
    (year..=year + 8)
        .filter_map(|year| civil_day(year, month, day))
        .find(|&candidate| candidate >= from)
}

// ---- Reading a line ----

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Kind {
    Word,
    Number,
    Mark,
}

/// A word, a run of digits, or one other character, with where it sits.
#[derive(Clone, Debug)]
struct Token<'a> {
    kind: Kind,
    text: &'a str,
    lower: String,
    start: usize,
    end: usize,
}

impl Token<'_> {
    fn is(&self, word: &str) -> bool {
        self.kind == Kind::Word && self.lower == word
    }

    fn is_mark(&self, mark: char) -> bool {
        self.kind == Kind::Mark && self.text.starts_with(mark)
    }

    fn number(&self) -> Option<u32> {
        (self.kind == Kind::Number && self.text.len() <= 4).then(|| self.text.parse().ok())?
    }

    fn capitalised(&self) -> bool {
        self.text.chars().next().is_some_and(char::is_uppercase)
    }
}

fn tokens(text: &str) -> Vec<Token<'_>> {
    let mut out = Vec::new();
    let mut chars = text.char_indices().peekable();
    while let Some((start, c)) = chars.next() {
        if c.is_whitespace() {
            continue;
        }
        let kind = if c.is_alphabetic() {
            Kind::Word
        } else if c.is_ascii_digit() {
            Kind::Number
        } else {
            Kind::Mark
        };
        let mut end = start + c.len_utf8();
        if kind != Kind::Mark {
            while let Some(&(at, next)) = chars.peek() {
                let same = match kind {
                    Kind::Word => next.is_alphabetic(),
                    _ => next.is_ascii_digit(),
                };
                if !same {
                    break;
                }
                end = at + next.len_utf8();
                chars.next();
            }
        }
        let piece = &text[start..end];
        out.push(Token { kind, text: piece, lower: piece.to_lowercase(), start, end });
    }
    out
}

/// Whether `b` begins exactly where `a` ends: `24/10`, `6pm`, `24th`.
fn touching(a: &Token<'_>, b: &Token<'_>) -> bool {
    a.end == b.start
}

fn month_of(token: &Token<'_>) -> Option<u32> {
    if token.kind != Kind::Word {
        return None;
    }
    let month = match token.lower.as_str() {
        "jan" | "january" => 1,
        "feb" | "february" => 2,
        "mar" | "march" => 3,
        "apr" | "april" => 4,
        "may" => 5,
        "jun" | "june" => 6,
        "jul" | "july" => 7,
        "aug" | "august" => 8,
        "sep" | "sept" | "september" => 9,
        "oct" | "october" => 10,
        "nov" | "november" => 11,
        "dec" | "december" => 12,
        _ => return None,
    };
    // "You may", "the march": words first, months only with a capital.
    let a_word_too = matches!(token.lower.as_str(), "may" | "mar" | "march");
    (!a_word_too || token.capitalised()).then_some(month)
}

fn weekday_of(token: &Token<'_>) -> Option<i64> {
    if token.kind != Kind::Word {
        return None;
    }
    let which = match token.lower.as_str() {
        "mon" | "monday" => 0,
        "tue" | "tues" | "tuesday" => 1,
        "wed" | "weds" | "wednesday" => 2,
        "thu" | "thur" | "thurs" | "thursday" => 3,
        "fri" | "friday" => 4,
        "sat" | "saturday" => 5,
        "sun" | "sunday" => 6,
        _ => return None,
    };
    let a_word_too = matches!(token.lower.as_str(), "wed" | "sat" | "sun");
    (!a_word_too || token.capitalised()).then_some(which)
}

/// `st`, `nd`, `rd`, `th` touching the number before it.
fn ordinal_at(tokens: &[Token<'_>], at: usize) -> bool {
    at > 0
        && tokens.get(at).is_some_and(|token| {
            matches!(token.lower.as_str(), "st" | "nd" | "rd" | "th")
                && touching(&tokens[at - 1], token)
        })
}

/// A four-digit year at `at`.
fn year_at(tokens: &[Token<'_>], at: usize) -> Option<i64> {
    let token = tokens.get(at)?;
    (token.kind == Kind::Number && token.text.len() == 4)
        .then(|| token.number())
        .flatten()
        .filter(|year| (1900..=2200).contains(year))
        .map(i64::from)
}

/// A day of the month at `at`, with its ordinal: the day and the next index.
fn day_at(tokens: &[Token<'_>], at: usize) -> Option<(u32, usize)> {
    let token = tokens.get(at)?;
    if token.kind != Kind::Number || token.text.len() > 2 {
        return None;
    }
    let day = token.number().filter(|day| (1..=31).contains(day))?;
    // A number that is the start of a time is not a day.
    if looks_like_a_time(tokens, at) {
        return None;
    }
    let next = if ordinal_at(tokens, at + 1) { at + 2 } else { at + 1 };
    Some((day, next))
}

/// Whether a number at `at` is followed by `:mm` or by am/pm.
fn looks_like_a_time(tokens: &[Token<'_>], at: usize) -> bool {
    let (Some(number), Some(next)) = (tokens.get(at), tokens.get(at + 1)) else {
        return false;
    };
    (next.is_mark(':') && touching(number, next))
        || meridiem_at(tokens, at + 1).is_some()
        || (next.is_mark('.')
            && touching(number, next)
            && tokens
                .get(at + 2)
                .is_some_and(|mm| mm.kind == Kind::Number && mm.text.len() == 2)
            && meridiem_at(tokens, at + 3).is_some())
}

/// `am` or `pm` at `at`, in any of the ways it is written: whether it is pm,
/// and the next index.
fn meridiem_at(tokens: &[Token<'_>], at: usize) -> Option<(bool, usize)> {
    let token = tokens.get(at)?;
    match token.lower.as_str() {
        "am" => Some((false, at + 1)),
        "pm" => Some((true, at + 1)),
        // a.m. and p.m.
        "a" | "p" if token.kind == Kind::Word => {
            let dot = tokens.get(at + 1)?;
            let m = tokens.get(at + 2)?;
            if !(dot.is_mark('.') && m.is("m")) {
                return None;
            }
            let after = if tokens.get(at + 3).is_some_and(|dot| dot.is_mark('.')) {
                at + 4
            } else {
                at + 3
            };
            Some((token.lower == "p", after))
        }
        _ => None,
    }
}

/// A separator a date's parts may have between them.
fn separator_at(tokens: &[Token<'_>], at: usize) -> usize {
    match tokens.get(at) {
        Some(token) if token.is_mark(',') || token.is_mark('-') || token.is_mark('.') => at + 1,
        _ => at,
    }
}

/// A word or mark that joins the two ends of a span: `24-26`, `6 to 8`.
fn span_at(tokens: &[Token<'_>], at: usize) -> Option<usize> {
    let token = tokens.get(at)?;
    let joins = token.is_mark('-')
        || token.is_mark('–')
        || token.is_mark('—')
        || token.is("to")
        || token.is("till")
        || token.is("until");
    joins.then_some(at + 1)
}

/// A date starting at `at`: what it is and the index after it.
fn date_at(tokens: &[Token<'_>], at: usize) -> Option<(When, usize)> {
    let token = tokens.get(at)?;

    // ISO: 2026-10-24.
    if let Some(year) = year_at(tokens, at) {
        let parts =
            (tokens.get(at + 1), tokens.get(at + 2), tokens.get(at + 3), tokens.get(at + 4));
        if let (Some(a), Some(m), Some(b), Some(d)) = parts {
            if a.is_mark('-') && b.is_mark('-') && touching(token, a) && touching(b, d) {
                let (month, day) = (m.number()?, d.number()?);
                civil_day(year, month, day)?;
                return Some((When::On { year: Some(year), month, day, to: None }, at + 5));
            }
        }
        return None;
    }

    if token.kind == Kind::Number {
        // Numeric, day first: 24/10/2026, 24-10-2026, 24.10.2026.
        if let (Some(a), Some(m), Some(b), Some(y)) =
            (tokens.get(at + 1), tokens.get(at + 2), tokens.get(at + 3), tokens.get(at + 4))
        {
            let same = a.kind == Kind::Mark && a.text == b.text && "/-.".contains(a.text);
            let numbers = m.kind == Kind::Number && y.kind == Kind::Number;
            if same
                && numbers
                && touching(token, a)
                && touching(a, m)
                && touching(m, b)
                && touching(b, y)
            {
                let year = year_at(tokens, at + 4)?;
                let (first, second) = (token.number()?, m.number()?);
                // Day first, unless only the other order is a date.
                let (day, month) =
                    if first <= 12 && second > 12 { (second, first) } else { (first, second) };
                civil_day(year, month, day)?;
                return Some((When::On { year: Some(year), month, day, to: None }, at + 5));
            }
        }

        // Day first, in words: 24 Oct, 24th of October 2026, 24-26 Oct.
        let (day, mut next) = day_at(tokens, at)?;
        let mut to_day = None;
        if let Some(after) = span_at(tokens, next) {
            if let Some((last, after)) = day_at(tokens, after) {
                to_day = Some(last);
                next = after;
            }
        }
        next = separator_at(tokens, next);
        if tokens.get(next).is_some_and(|token| token.is("of")) {
            next += 1;
        }
        let month = tokens.get(next).and_then(month_of)?;
        next = separator_at(tokens, next + 1);
        let (year, next) = match year_at(tokens, next) {
            Some(year) => (Some(year), next + 1),
            None => (None, next),
        };
        let to = to_day.filter(|&last| last > day).map(|last| (month, last));
        return Some((When::On { year, month, day, to }, next));
    }

    // Month first: Oct 24, October 24th, 2026, Oct 24-26.
    if let Some(month) = month_of(token) {
        let mut next = at + 1;
        if tokens.get(next).is_some_and(|dot| dot.is_mark('.')) {
            next += 1;
        }
        let (day, mut next) = day_at(tokens, next)?;
        let mut to = None;
        if let Some(after) = span_at(tokens, next) {
            if let Some((last, after)) = day_at(tokens, after) {
                if last > day {
                    to = Some((month, last));
                    next = after;
                }
            }
        }
        let after_comma = separator_at(tokens, next);
        let (year, next) = match year_at(tokens, after_comma) {
            Some(year) => (Some(year), after_comma + 1),
            None => (None, next),
        };
        return Some((When::On { year, month, day, to }, next));
    }

    // The day after tomorrow, tomorrow, today, tonight.
    if token.is("day")
        && tokens.get(at + 1).is_some_and(|after| after.is("after"))
        && tokens.get(at + 2).is_some_and(|word| word.is("tomorrow"))
    {
        return Some((When::After(2), at + 3));
    }
    match token.lower.as_str() {
        "today" | "tonight" if token.kind == Kind::Word => {
            return Some((When::After(0), at + 1))
        }
        "tomorrow" | "tmrw" if token.kind == Kind::Word => {
            return Some((When::After(1), at + 1))
        }
        _ => {}
    }

    // A weekday on its own.
    let which = weekday_of(token)?;
    let before = at.checked_sub(1).and_then(|before| tokens.get(before));
    if before.is_some_and(|word| word.is("every")) {
        return None;
    }
    let next = before.is_some_and(|word| word.is("next"));
    let qualified = before.is_some_and(|word| {
        ["on", "this", "next", "by", "till", "until", "coming", "before"]
            .iter()
            .any(|qualifier| word.is(qualifier))
    });
    Some((When::Weekday { which, next, qualified }, at + 1))
}

/// A time starting at `at`: minutes after midnight, perhaps an end, and the
/// index after it.
fn time_at(tokens: &[Token<'_>], at: usize) -> Option<(u32, Option<u32>, usize)> {
    let (from, from_meridiem, next) = clock_at(tokens, at)?;
    if let Some(after) = span_at(tokens, next) {
        if let Some((to, to_meridiem, end)) = clock_at(tokens, after) {
            // The end's am or pm is the start's when only the end says it:
            // 6-8 pm is six to eight in the evening, 11-1 pm is eleven to one.
            let to = to.with(to_meridiem)?;
            let from = match from_meridiem {
                Some(_) => from.with(from_meridiem)?,
                None => match from.with(to_meridiem.or(Some(false))) {
                    Some(from) if from <= to || to_meridiem.is_none() => from,
                    _ => from.with(Some(false))?,
                },
            };
            return Some((from, Some(to), end));
        }
    }
    let from = from.with(from_meridiem)?;
    // A bare `18:30` was `Clock::Day`; a bare `6` was never a time.
    Some((from, None, next))
}

/// An hour and minute as read, before am/pm is applied.
#[derive(Clone, Copy)]
enum Clock {
    /// Twelve-hour: hour 1 to 12, minutes.
    Half(u32, u32),
    /// Twenty-four hour, or noon or midnight: minutes after midnight.
    Day(u32),
    /// A bare hour, which is a time only beside one that has am or pm.
    Bare(u32),
}

impl Clock {
    fn with(self, meridiem: Option<bool>) -> Option<u32> {
        match (self, meridiem) {
            (Clock::Day(minutes), _) => Some(minutes),
            (Clock::Half(hour, minutes), Some(pm)) => Some(half(hour, minutes, pm)),
            (Clock::Bare(hour), Some(pm)) => Some(half(hour, 0, pm)),
            (Clock::Bare(_) | Clock::Half(..), None) => None,
        }
    }
}

/// A twelve-hour reading as minutes after midnight: 12 am is midnight, 12 pm
/// is noon.
fn half(hour: u32, minutes: u32, pm: bool) -> u32 {
    (hour % 12 + if pm { 12 } else { 0 }) * 60 + minutes
}

/// One clock reading at `at`, its am/pm if it said one, and the index after.
fn clock_at(tokens: &[Token<'_>], at: usize) -> Option<(Clock, Option<bool>, usize)> {
    let token = tokens.get(at)?;
    match token.lower.as_str() {
        "noon" | "midday" if token.kind == Kind::Word => {
            return Some((Clock::Day(12 * 60), None, at + 1))
        }
        // The last minute of the day: "by midnight on Friday" is Friday's.
        "midnight" if token.kind == Kind::Word => {
            return Some((Clock::Day(24 * 60 - 1), None, at + 1))
        }
        _ => {}
    }
    if token.kind != Kind::Number || token.text.len() > 2 {
        return None;
    }
    let hour = token.number()?;
    let mut next = at + 1;
    let mut minutes = None;
    if let (Some(mark), Some(mm)) = (tokens.get(at + 1), tokens.get(at + 2)) {
        let sits = (mark.is_mark(':') || mark.is_mark('.')) && touching(token, mark);
        if sits && touching(mark, mm) && mm.kind == Kind::Number && mm.text.len() == 2 {
            minutes = Some((mark.is_mark(':'), mm.number().filter(|&mm| mm < 60)?));
            next = at + 3;
        }
    }
    let meridiem = meridiem_at(tokens, next);
    match (minutes, meridiem) {
        (minutes, Some((pm, after))) => {
            (1..=12).contains(&hour).then_some(())?;
            Some((Clock::Half(hour, minutes.map_or(0, |(_, mm)| mm)), Some(pm), after))
        }
        // 18:30, and only with a colon: 18.30 is as often a price.
        (Some((true, mm)), None) => {
            (hour < 24).then_some((Clock::Day(hour * 60 + mm), None, next))
        }
        (Some((false, _)), None) => None,
        (None, None) => (1..=12).contains(&hour).then_some((Clock::Bare(hour), None, next)),
    }
}

/// Words that say a date is a deadline, in the stretch of the line before it.
const DEADLINE: [&str; 11] = [
    "by", "before", "due", "deadline", "closes", "close", "closing", "until", "till", "last",
    "ends",
];

/// Words that are about the date rather than the thing, taken off a title's ends.
pub(crate) const FILLER: [&str; 22] = [
    "on", "at", "from", "to", "by", "before", "till", "until", "the", "is", "are", "will",
    "be", "this", "next", "of", "in", "and", "for", "starts", "ist", "every",
];

/// Labels that mean the rest of the line is a place.
const PLACE_LABELS: [&str; 5] = ["venue", "location", "place", "where", "address"];

/// Labels that mean the line is a date or a time, and says nothing of what.
const DATE_LABELS: [&str; 7] = ["date", "dated", "day", "when", "time", "timing", "timings"];

/// Words after *at* that are never the start of a place.
const NOT_A_PLACE: [&str; 6] = ["noon", "midnight", "midday", "today", "tonight", "tomorrow"];

pub(crate) fn read_line(text: &str) -> Read {
    let tokens = tokens(text);
    let mut used = vec![false; tokens.len()];

    let label =
        tokens.first().filter(|_| tokens.get(1).is_some_and(|colon| colon.is_mark(':')));
    let place_label = label.is_some_and(|label| PLACE_LABELS.iter().any(|word| label.is(word)));
    let date_label = label.is_some_and(|label| DATE_LABELS.iter().any(|word| label.is(word)));
    let labelled_place =
        place_label.then(|| cut(text[tokens[1].end..].trim())).filter(|p| !p.is_empty());

    // Dates, left to right, joining "24 Oct to 26 Oct" into one.
    let mut found: Vec<(When, usize, usize)> = Vec::new();
    let mut at = 0;
    while at < tokens.len() {
        match date_at(&tokens, at) {
            Some((when, next)) => {
                found.push((when, at, next - 1));
                at = next;
            }
            None => at += 1,
        }
    }
    let mut dates: Vec<(When, usize, usize)> = Vec::new();
    for (when, first, last) in found {
        if let Some(previous) = dates.last_mut() {
            let joined = span_at(&tokens, previous.2 + 1) == Some(first);
            if let (
                true,
                When::On { year, month, day, to: None },
                When::On { month: m, day: d, .. },
            ) = (joined, previous.0, when)
            {
                *previous = (When::On { year, month, day, to: Some((m, d)) }, previous.1, last);
                continue;
            }
        }
        dates.push((when, first, last));
    }
    // A weekday written just before a date is part of it: "Fri, 24 Oct".
    for (when, first, _) in dates.iter_mut() {
        if !matches!(when, When::On { .. }) {
            continue;
        }
        let mut before = *first;
        if before > 0 && tokens[before - 1].is_mark(',') {
            before -= 1;
        }
        if before > 0 && weekday_of(&tokens[before - 1]).is_some() {
            *first = before - 1;
        }
    }
    let dates: Vec<(When, usize, usize)> = {
        // A weekday found alone that turned out to be the head of a date.
        let starts: Vec<usize> = dates.iter().map(|(_, first, _)| *first).collect();
        dates
            .into_iter()
            .enumerate()
            .filter(|(index, (when, first, last))| {
                !(matches!(when, When::Weekday { .. })
                    && starts.iter().enumerate().any(|(other, start)| {
                        other != *index
                            && *start <= *first
                            && *first < *last + 2
                            && *start == *first
                    }))
            })
            .map(|(_, date)| date)
            .collect()
    };
    for (_, first, last) in &dates {
        for flag in used.iter_mut().take(last + 1).skip(*first) {
            *flag = true;
        }
    }

    // Times, on what no date took.
    let mut times: Vec<TimeHit> = Vec::new();
    let mut at = 0;
    while at < tokens.len() {
        if used[at] {
            at += 1;
            continue;
        }
        match time_at(&tokens, at) {
            Some((from, to, next)) if !used[at..next].iter().any(|&flag| flag) => {
                let said = text[tokens[at].start..tokens[next - 1].end].to_owned();
                times.push(TimeHit { from, to, said, first: at, last: next - 1 });
                for flag in &mut used[at..next] {
                    *flag = true;
                }
                at = next;
            }
            _ => at += 1,
        }
    }

    // A place after "at": capitalised words, and the small words between them.
    let mut place = labelled_place.clone();
    if place.is_none() {
        for at in 0..tokens.len() {
            if used[at] || !tokens[at].is("at") {
                continue;
            }
            let start = at + 1;
            let mut end = start;
            while let Some(token) = tokens.get(end) {
                if used[end] {
                    break;
                }
                let capital = token.kind == Kind::Word
                    && token.capitalised()
                    && month_of(token).is_none()
                    && weekday_of(token).is_none()
                    && !NOT_A_PLACE.iter().any(|word| token.is(word));
                let small =
                    (token.is("of") || token.is("the") || token.is_mark('&')) && end > start;
                let number = token.kind == Kind::Number && end > start;
                if capital || small || number {
                    end += 1;
                } else {
                    break;
                }
            }
            // Never end on a small word: "British Council of" is not a place.
            while end > start
                && !tokens[end - 1].capitalised()
                && tokens[end - 1].kind != Kind::Number
            {
                end -= 1;
            }
            if end > start {
                place = Some(cut(&text[tokens[start].start..tokens[end - 1].end]));
                for flag in &mut used[at..end] {
                    *flag = true;
                }
                break;
            }
        }
    }

    // Give each date its time: the first one after it before the next date, or
    // failing that the last one before it after the previous date.
    let mut taken = vec![false; times.len()];
    let mut hits: Vec<DateHit> = Vec::new();
    for (index, (when, first, last)) in dates.iter().enumerate() {
        let floor = index.checked_sub(1).map_or(0, |previous| dates[previous].2 + 1);
        let ceiling = dates.get(index + 1).map_or(tokens.len(), |next| next.1);
        let pick = (0..times.len())
            .find(|&time| {
                !taken[time] && times[time].first > *last && times[time].last < ceiling
            })
            .or_else(|| {
                (0..times.len()).rev().find(|&time| {
                    !taken[time] && times[time].last < *first && times[time].first >= floor
                })
            });
        let time = pick.map(|time| {
            taken[time] = true;
            times[time].clone()
        });

        let date_said = &text[tokens[*first].start..tokens[*last].end];
        let said = match &time {
            None => date_said.to_owned(),
            Some(time) => {
                let (a, b) =
                    if time.first > *last { (*last, time.first) } else { (time.last, *first) };
                let only_joining = tokens[a + 1..b].iter().all(|token| {
                    token.is("at")
                        || token.is("from")
                        || token.is_mark(',')
                        || token.is_mark('@')
                        || token.is_mark('-')
                        || token.is_mark('|')
                        || token.is_mark('·')
                });
                if only_joining {
                    let start = tokens[(*first).min(time.first)].start;
                    let end = tokens[(*last).max(time.last)].end;
                    text[start..end].to_owned()
                } else {
                    format!("{date_said}, {}", time.said)
                }
            }
        };

        // The stretch of line this date governs, for its deadline words.
        let stretch = &tokens[floor..*first];
        let clause_start = stretch
            .iter()
            .rposition(|token| token.is_mark(';') || token.is_mark('.'))
            .map_or(0, |at| at + 1);
        let deadline = stretch[clause_start..]
            .iter()
            .any(|token| DEADLINE.iter().any(|word| token.is(word)));

        hits.push(DateHit { when: *when, said, time, deadline, title: None });
    }

    // What the line says it is: the first run of words no date, time or place
    // took, with the small words about dates taken off its ends.
    let title = if date_label || place_label {
        None
    } else {
        let mut runs: Vec<(usize, usize)> = Vec::new();
        let mut start = None;
        // One past the end closes the last run.
        for (at, free) in used.iter().map(|&taken| !taken).chain([false]).enumerate() {
            match (free, start) {
                (true, None) => start = Some(at),
                (false, Some(from)) => {
                    runs.push((from, at));
                    start = None;
                }
                _ => {}
            }
        }
        runs.into_iter().find_map(|(mut from, mut to)| {
            let filler = |token: &Token<'_>| {
                token.kind == Kind::Mark || FILLER.iter().any(|word| token.is(word))
            };
            while from < to && filler(&tokens[from]) {
                from += 1;
            }
            while to > from && filler(&tokens[to - 1]) {
                to -= 1;
            }
            let words =
                tokens[from..to].iter().filter(|token| token.kind == Kind::Word).count();
            let letters: usize = tokens[from..to]
                .iter()
                .filter(|token| token.kind == Kind::Word)
                .map(|token| token.text.chars().count())
                .sum();
            (words > 0 && letters >= 2)
                .then(|| cut(&text[tokens[from].start..tokens[to - 1].end]))
        })
    };
    for hit in &mut hits {
        hit.title = title.clone();
    }

    let untaken: Vec<TimeHit> = times
        .into_iter()
        .zip(taken)
        .filter(|(_, taken)| !taken)
        .map(|(time, _)| time)
        .collect();
    let heading = dates.is_empty() && untaken.is_empty() && label.is_none();

    Read { dates: hits, times: untaken, place, labelled_place, heading }
}

/// Plain words cut to [`LONGEST`] characters on a word.
fn cut(text: &str) -> String {
    let text = text.trim().trim_end_matches([',', ';', ':', '-', '|']).trim();
    if text.chars().count() <= LONGEST {
        return text.to_owned();
    }
    let head: String = text.chars().take(LONGEST).collect();
    let head = head.rsplit_once(' ').map_or(head.as_str(), |(head, _)| head);
    format!("{}…", head.trim_end())
}

// ---- The calendar ----

fn leap(year: i64) -> bool {
    (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

pub(crate) fn days_in(year: i64, month: u32) -> u32 {
    match month {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        2 if leap(year) => 29,
        2 => 28,
        _ => 0,
    }
}

/// Days since 1970-01-01 of a civil date, or `None` if there is no such day
/// (Howard Hinnant's algorithm, as `season` uses for the other direction).
pub(crate) fn civil_day(year: i64, month: u32, day: u32) -> Option<i64> {
    if !(1..=12).contains(&month) || day == 0 || day > days_in(year, month) {
        return None;
    }
    let year = if month <= 2 { year - 1 } else { year };
    let era = year.div_euclid(400);
    let yoe = year - era * 400;
    let month = i64::from(month);
    let doy =
        (153 * (if month > 2 { month - 3 } else { month + 9 }) + 2) / 5 + i64::from(day) - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    Some(era * 146_097 + doe - 719_468)
}

/// The civil date of a day number.
pub(crate) fn civil_of(days: i64) -> (i64, u32, u32) {
    let z = days + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let day = (doy - (153 * mp + 2) / 5 + 1) as u32;
    let month = (if mp < 10 { mp + 3 } else { mp - 9 }) as u32;
    (yoe + era * 400 + i64::from(month <= 2), month, day)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{OpKind, PendingOp};
    use crate::projection::Projection;

    /// India: the readers this was written for.
    const IST: i16 = 330;

    /// An instant in India.
    fn at(year: i64, month: u32, day: u32, hour: u32, minute: u32) -> Timestamp {
        let day = civil_day(year, month, day).expect("a real day");
        Timestamp::from_millis(
            day * DAY_MS + i64::from(hour * 60 + minute) * MINUTE_MS
                - i64::from(IST) * MINUTE_MS,
        )
    }

    /// The local day number of a date.
    fn day(year: i64, month: u32, day: u32) -> i64 {
        civil_day(year, month, day).expect("a real day")
    }

    /// Monday 19 October 2026, ten in the morning.
    fn monday() -> Timestamp {
        at(2026, 10, 19, 10, 0)
    }

    /// A note of these lines, each its own block, all written at `written`.
    struct Writing {
        notes: Notes,
        seq: u64,
    }

    impl Writing {
        fn new() -> Self {
            Self { notes: Notes::default(), seq: 0 }
        }

        fn op(&mut self, when: Timestamp, kind: OpKind) {
            self.seq += 1;
            let op = PendingOp::new(OpId::new(format!("op-{}", self.seq)), when, kind)
                .commit(Seq::new(self.seq));
            self.notes.apply(&op);
        }

        fn titled(mut self, title: &str) -> Self {
            let note = NoteId::new("n");
            self.op(monday(), OpKind::NoteTitled { note, title: title.into() });
            self
        }

        fn line(mut self, when: Timestamp, block: &str, order: u32, text: &str) -> Self {
            let kind = OpKind::BlockUpserted {
                note: NoteId::new("n"),
                block: BlockId::new(block),
                parent: None,
                order,
                text: text.into(),
            };
            self.op(when, kind);
            self
        }

        fn lines(mut self, when: Timestamp, lines: &[&str]) -> Self {
            for (order, text) in lines.iter().enumerate() {
                self = self.line(when, &format!("b{order}"), order as u32, text);
            }
            self
        }

        fn found(&self) -> Vec<FoundDate> {
            find(self.notes.page(&NoteId::new("n")).expect("the note"), IST)
        }
    }

    /// What one line, written on Monday, is read as.
    fn read(line: &str) -> Vec<FoundDate> {
        Writing::new().lines(monday(), &[line]).found()
    }

    fn one(line: &str) -> FoundDate {
        let found = read(line);
        assert_eq!(found.len(), 1, "{line}: {found:?}");
        found.into_iter().next().expect("one")
    }

    #[test]
    fn a_poster_kept_as_words_is_one_date_with_its_time_and_place() {
        let found = Writing::new()
            .lines(
                monday(),
                &[
                    "GMAT info session",
                    "Date: Fri 23 Oct 2026",
                    "Time: 6 pm - 8 pm",
                    "Venue: British Council, KG Marg",
                ],
            )
            .found();
        assert_eq!(found.len(), 1, "{found:?}");
        let poster = &found[0];
        assert_eq!(poster.title, "GMAT info session", "the line above names it");
        assert_eq!(poster.said, "Fri 23 Oct 2026, 6 pm - 8 pm");
        assert_eq!(poster.start(), at(2026, 10, 23, 18, 0));
        assert_eq!(poster.over(), at(2026, 10, 23, 20, 0));
        assert_eq!(poster.place.as_deref(), Some("British Council, KG Marg"));
        assert!(!poster.deadline && !poster.all_day());
        assert_eq!(poster.block, BlockId::new("b1"), "the date's own line");
    }

    #[test]
    fn one_line_can_say_what_when_and_where() {
        let found = one("Mock test on Sat 24 Oct at 10:30 am at Kota Coaching Centre");
        assert_eq!(found.title, "Mock test");
        assert_eq!(found.start(), at(2026, 10, 24, 10, 30));
        assert_eq!(found.place.as_deref(), Some("Kota Coaching Centre"));
        assert_eq!(found.said, "Sat 24 Oct at 10:30 am");
        assert_eq!(found.line, "Mock test on Sat 24 Oct at 10:30 am at Kota Coaching Centre");
    }

    #[test]
    fn a_day_and_a_month_are_read_in_every_order_they_are_written() {
        for line in [
            "Results on 24 Oct",
            "Results on 24th October 2026",
            "Results on 24th of October",
            "Results on Oct 24",
            "Results on October 24th, 2026",
            "Results on 24/10/2026",
            "Results on 24-10-2026",
            "Results on 24.10.2026",
            "Results on 2026-10-24",
            "Results on 24-Oct-2026",
            "Results on Sat, 24 Oct",
        ] {
            let found = one(line);
            assert_eq!(found.day, day(2026, 10, 24), "{line}");
            assert!(found.all_day(), "{line}");
            assert_eq!(found.title, "Results", "{line}");
        }
    }

    #[test]
    fn a_numeric_date_is_day_first_unless_only_the_other_order_is_a_date() {
        assert_eq!(one("Interview 10/12/2026").day, day(2026, 12, 10), "Indian order");
        assert_eq!(
            one("Interview 10/24/2026").day,
            day(2026, 10, 24),
            "only October 24 is a date"
        );
        assert!(read("Interview 31/02/2026").is_empty(), "no such day");
    }

    #[test]
    fn what_is_not_a_date_is_never_read_as_one() {
        for line in [
            "3/4 of the class passed",
            "x = 24/10 and y = 2/3",
            "the ratio is 10:30",
            "Robinson Crusoe met Friday on the island",
            "Revise every Friday",
            "Rs 18.30 a litre",
            "you may 2 or 3 times",
            "the march 4 miles long",
            "Chapter 5, page 24",
            "Oct 2026 was a hard month",
            "We sat 24 hours",
        ] {
            assert!(read(line).is_empty(), "{line}: {:?}", read(line));
        }
    }

    #[test]
    fn may_and_march_are_months_only_with_a_capital() {
        assert_eq!(one("Exam on May 24").day, day(2027, 5, 24), "next May");
        assert_eq!(one("Dandi march began 12 March 1930").day, day(1930, 3, 12));
    }

    #[test]
    fn relative_words_are_read_against_when_the_line_was_written() {
        // Written on Monday, read a week later: still Tuesday.
        let written = Writing::new().lines(monday(), &["Submit the essay tomorrow"]);
        assert_eq!(written.found()[0].day, day(2026, 10, 20));
        assert_eq!(written.found()[0].title, "Submit the essay");

        assert_eq!(one("Call the coaching centre today").day, day(2026, 10, 19));
        assert_eq!(one("Pay the fee tonight").day, day(2026, 10, 19));
        assert_eq!(one("Mock the day after tomorrow").day, day(2026, 10, 21));
    }

    #[test]
    fn ticking_a_box_is_not_writing_it_and_changing_its_words_is() {
        let wednesday = at(2026, 10, 21, 9, 0);
        let ticked = Writing::new()
            .line(monday(), "b", 0, "- [ ] call the bank tomorrow")
            .line(wednesday, "b", 0, "- [x] call the bank tomorrow");
        assert_eq!(
            ticked.found()[0].day,
            day(2026, 10, 20),
            "ticked on Wednesday, still Tuesday"
        );
        assert_eq!(ticked.found()[0].title, "call the bank", "the box is not words");

        let edited =
            ticked.line(wednesday, "b", 0, "- [x] call the bank and the college tomorrow");
        assert_eq!(edited.found()[0].day, day(2026, 10, 22), "new words, read from Wednesday");
    }

    #[test]
    fn a_weekday_is_a_date_with_a_word_before_it_or_a_time_beside_it() {
        // Monday 19 October.
        assert_eq!(one("Revision on Friday").day, day(2026, 10, 23));
        assert_eq!(one("Revision this Friday").day, day(2026, 10, 23));
        assert_eq!(
            one("Revision next Friday").day,
            day(2026, 10, 30),
            "the Friday of next week"
        );
        assert_eq!(one("Revision on Monday").day, day(2026, 10, 19), "today is a Monday");
        let timed = one("Friday 5 pm group call");
        assert_eq!(timed.start(), at(2026, 10, 23, 17, 0));
        assert_eq!(timed.title, "group call");
        assert!(read("Friday was a good day").is_empty());
        assert!(read("Sun and Sat are short words").is_empty(), "capitals or nothing");
    }

    #[test]
    fn a_date_without_a_year_is_the_next_one_from_three_months_back() {
        assert_eq!(one("Forms open 3 Jan").day, day(2027, 1, 3), "ahead, early next year");
        assert_eq!(one("Results came 2 Oct").day, day(2026, 10, 2), "a fortnight ago");
        assert_eq!(one("Exam 15 May").day, day(2027, 5, 15), "a May gone is not written so");
        assert_eq!(one("Classes began 2 Aug").day, day(2026, 8, 2), "within three months back");
        assert_eq!(one("Born 29 Feb").day, day(2028, 2, 29), "the next one there is");
    }

    #[test]
    fn a_deadline_is_said_with_by_before_due_or_closes() {
        let apply = one("Apply by 31 Oct");
        assert!(apply.deadline);
        assert_eq!(apply.title, "Apply");
        assert_eq!(apply.due(), at(2026, 10, 31, 23, 59), "the last minute of its day");

        let found = read("Registration closes 20 Oct; exam on 3 Nov");
        assert_eq!(found.len(), 2);
        assert!(found[0].deadline, "closes");
        assert!(!found[1].deadline, "a new clause after the semicolon");
        assert_eq!(found[1].day, day(2026, 11, 3));

        let timed = one("Fee due 25 Oct, 5 pm");
        assert!(timed.deadline);
        assert_eq!(timed.due(), at(2026, 10, 25, 17, 0));
    }

    #[test]
    fn a_span_of_days_or_of_times_is_one_date() {
        let fest = one("College fest 24-26 Oct");
        assert_eq!((fest.day, fest.last_day), (day(2026, 10, 24), day(2026, 10, 26)));
        assert_eq!(fest.over(), at(2026, 10, 27, 0, 0), "the midnight after its last day");

        let joined = one("Workshop from 30 Oct to 2 Nov");
        assert_eq!((joined.day, joined.last_day), (day(2026, 10, 30), day(2026, 11, 2)));

        let evening = one("Lecture 23 Oct 6-8 pm");
        assert_eq!(
            (evening.start(), evening.over()),
            (at(2026, 10, 23, 18, 0), at(2026, 10, 23, 20, 0))
        );

        let midday = one("Lab 23 Oct 11-1 pm");
        assert_eq!(
            (midday.start(), midday.over()),
            (at(2026, 10, 23, 11, 0), at(2026, 10, 23, 13, 0))
        );

        let late = one("Party 23 Oct 10 pm - 1 am");
        assert_eq!(late.over(), at(2026, 10, 24, 1, 0), "past midnight is the next day");
    }

    #[test]
    fn noon_midnight_and_the_ways_of_writing_am_and_pm() {
        assert_eq!(one("Lunch at noon on 24 Oct").start(), at(2026, 10, 24, 12, 0));
        let midnight = one("Submit by midnight on 24 Oct");
        assert!(midnight.deadline);
        assert_eq!(midnight.start(), at(2026, 10, 24, 23, 59), "the night of the 24th");
        assert_eq!(one("Talk 24 Oct 6.30 p.m.").start(), at(2026, 10, 24, 18, 30));
        assert_eq!(one("Talk 24 Oct 6:30pm").start(), at(2026, 10, 24, 18, 30));
        assert_eq!(one("Talk 24 Oct 18:30").start(), at(2026, 10, 24, 18, 30));
        assert_eq!(one("Talk 24 Oct 12 am").start(), at(2026, 10, 24, 0, 0));
    }

    #[test]
    fn a_time_alone_is_not_a_date() {
        assert!(read("Meet at 6 pm").is_empty());
        assert!(read("Time: 6 pm").is_empty());
    }

    #[test]
    fn two_dates_on_a_line_each_take_their_own_time() {
        let found = read("Prelims 24 Oct 9 am, mains 2 Nov 2 pm");
        assert_eq!(found.len(), 2);
        assert_eq!(found[0].start(), at(2026, 10, 24, 9, 0));
        assert_eq!(found[1].start(), at(2026, 11, 2, 14, 0));
        assert_eq!(found[0].title, "Prelims", "the first words the line says");
    }

    #[test]
    fn a_line_that_is_only_a_date_is_named_by_the_note() {
        let found =
            Writing::new().titled("Cousin's wedding").lines(monday(), &["28 Nov"]).found();
        assert_eq!(found[0].title, "Cousin's wedding");
        let untitled = read("28 Nov");
        assert_eq!(untitled[0].title, "28 Nov", "nothing else to call it");
    }

    #[test]
    fn a_found_date_is_ahead_until_it_is_over() {
        let talk = one("Talk 24 Oct 6 pm");
        assert!(talk.ahead(Now::at(at(2026, 10, 24, 17, 59))));
        assert!(talk.ahead(Now::at(at(2026, 10, 24, 18, 0))));
        assert!(!talk.ahead(Now::at(at(2026, 10, 24, 18, 1))), "begun is gone");
        let day_of = one("Holiday 24 Oct");
        assert!(day_of.ahead(Now::at(at(2026, 10, 24, 23, 0))), "all of its day");
        assert!(!day_of.ahead(Now::at(at(2026, 10, 25, 0, 1))));
    }

    #[test]
    fn a_calendar_entry_for_a_time_alone_is_given_an_hour() {
        let talk = one("Talk 24 Oct 6 pm");
        assert_eq!(talk.calendar(), (at(2026, 10, 24, 18, 0), at(2026, 10, 24, 19, 0)));
        let span = one("Talk 24 Oct 6-8 pm");
        assert_eq!(span.calendar(), (at(2026, 10, 24, 18, 0), at(2026, 10, 24, 20, 0)));
        let all_day = one("Holiday 24 Oct");
        assert_eq!(all_day.calendar(), (at(2026, 10, 24, 0, 0), at(2026, 10, 25, 0, 0)));
    }

    #[test]
    fn reminders_come_before_it_and_never_in_the_past() {
        let talk = one("Talk 24 Oct 6 pm");
        let offered = talk.reminders(Now::at(monday()));
        let labels: Vec<&str> = offered.iter().map(|reminder| reminder.label).collect();
        assert_eq!(labels, ["An hour before", "That morning", "The evening before"]);
        assert_eq!(offered[0].at, at(2026, 10, 24, 17, 0));
        assert_eq!(offered[1].at, at(2026, 10, 24, 8, 0));
        assert_eq!(offered[2].at, at(2026, 10, 23, 20, 0));

        let early = one("Mock 24 Oct 9 am");
        let labels: Vec<&str> =
            early.reminders(Now::at(monday())).iter().map(|r| r.label).collect();
        assert_eq!(
            labels,
            ["An hour before", "The evening before"],
            "no morning before a nine o'clock"
        );

        let form = one("Apply by 31 Oct");
        let labels: Vec<&str> =
            form.reminders(Now::at(monday())).iter().map(|r| r.label).collect();
        assert_eq!(labels, ["That morning", "The evening before", "A week before"]);

        let soon = talk.reminders(Now::at(at(2026, 10, 24, 17, 30)));
        assert_eq!(soon, [Reminder { label: "When it starts", at: at(2026, 10, 24, 18, 0) }]);
        assert!(
            talk.reminders(Now::at(at(2026, 10, 24, 19, 0))).is_empty(),
            "nothing once it is over"
        );
    }

    #[test]
    fn the_reading_is_the_same_on_every_reading() {
        let lines =
            ["GMAT info session", "Date: Fri 23 Oct 2026", "Time: 6 pm", "Venue: Hall B"];
        let first = Writing::new().lines(monday(), &lines).found();
        let second = Writing::new().lines(monday(), &lines).found();
        assert_eq!(first, second);
    }

    #[test]
    fn what_is_coming_is_soonest_first_and_leaves_out_the_hidden_and_the_put_away() {
        let mut writing = Writing::new().lines(
            monday(),
            &["Talk 30 Oct 6 pm", "Apply by 24 Oct", "Results came 2 Oct", "Lab 23 Oct 11 am"],
        );
        let now = Now::at(monday());
        let said = |writing: &Writing| -> Vec<String> {
            coming(&writing.notes, now, IST, None)
                .into_iter()
                .map(|(_, found)| found.said)
                .collect()
        };
        assert_eq!(
            said(&writing),
            ["23 Oct 11 am", "24 Oct", "30 Oct 6 pm"],
            "the past is not coming"
        );

        let hide = |hidden: bool| OpKind::DateHidden {
            note: NoteId::new("n"),
            block: BlockId::new("b1"),
            said: "24 Oct".into(),
            hidden,
        };
        writing.op(monday(), hide(true));
        assert_eq!(said(&writing), ["23 Oct 11 am", "30 Oct 6 pm"]);
        writing.op(monday(), hide(false));
        assert_eq!(said(&writing).len(), 3, "and offered again");

        writing.op(monday(), OpKind::NoteArchived { note: NoteId::new("n"), archived: true });
        assert!(said(&writing).is_empty(), "a note put away offers nothing");
        let own = coming(&writing.notes, now, IST, Some(&NoteId::new("n")));
        assert_eq!(own.len(), 3, "but its own sheet still shows its dates");
    }

    #[test]
    fn hiding_one_date_hides_only_those_words_in_that_block() {
        let mut writing = Writing::new().lines(monday(), &["Talk 30 Oct 6 pm"]);
        writing.op(
            monday(),
            OpKind::DateHidden {
                note: NoteId::new("n"),
                block: BlockId::new("b0"),
                said: "30 Oct 6 pm".into(),
                hidden: true,
            },
        );
        let now = Now::at(monday());
        assert!(coming(&writing.notes, now, IST, None).is_empty());
        let moved = writing.line(monday(), "b0", 0, "Talk 30 Oct 7 pm");
        assert_eq!(coming(&moved.notes, now, IST, None).len(), 1, "a new time is a new date");
    }

    #[test]
    fn the_calendar_arithmetic_walks_both_ways() {
        for days in [-800_000, -1, 0, 1, 59, 60, 365, 10_000, 20_744, 800_000] {
            let (year, month, day) = civil_of(days);
            assert_eq!(civil_day(year, month, day), Some(days), "{days}");
        }
        assert_eq!(civil_day(2026, 10, 19), Some(20_745));
        assert_eq!((civil_day(2026, 10, 19).unwrap() + 3).rem_euclid(7), 0, "a Monday");
        assert_eq!(civil_day(2024, 2, 29).map(civil_of), Some((2024, 2, 29)));
        assert_eq!(civil_day(2026, 2, 29), None);
    }
}
