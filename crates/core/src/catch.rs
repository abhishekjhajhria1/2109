//! What a notification says that belongs on the reader's day (plan
//! 2026-12-11 section 1, ADR-0212).
//!
//! *"CS group: DBMS lab moved to Thursday 2 pm"*, *"Accounts: Semester fee
//! due 20 Dec"*, *"Riya: can you send me your DBMS notes?"*. A notification
//! often carries something the reader has to act on, and it is gone from the
//! shade by the evening. This reads one notification, as the phone hands it
//! over, and says what it holds:
//!
//! - a **date**: a fee due, an interview, a drive closing;
//! - a **change**: a class cancelled, moved or postponed, a holiday;
//! - an **ask**: *can you send*, *please submit*, *kal tak bhej dena*.
//!
//! Each is matched against the reader's own courses and open tasks, so a
//! change to *DBMS* names the reader's DBMS and the class it touches, and a
//! deadline for *Assignment 3* names the task already on To do.
//!
//! # What is never caught
//!
//! Login codes, promotions, forwards and bank alerts read as nothing,
//! whatever dates they carry: *50% off till Sunday* is not a deadline.
//!
//! # Nothing is done here
//!
//! This is a query. It writes nothing, sends nothing and remembers nothing:
//! the words come in as arguments and the answer goes out. Every catch is an
//! *offer* - add it, move it, clear it - and only the reader's tap writes the
//! op that already exists for it. An ask in particular never answers
//! anyone: *send me your notes* is offered as a task for the reader, never as
//! a reply (AGENTS.md rule 4: a message's words never drive an action).
//!
//! Which notifications reach this is the phone's to decide, behind its own
//! consent (ADR-0182 today; the widening to every app is its own ADR, with
//! the drawing). Nothing on the phone calls it yet.

use crate::dates;
use crate::ids::{CourseId, TaskId};
use crate::intentions::when_words;
use crate::projection::{Life, Tasks};
use crate::time::Timestamp;

const DAY_MS: i64 = 86_400_000;
const MINUTE_MS: i64 = 60_000;
/// The longest the words of a catch are kept, in characters: one line.
const LONGEST: usize = 90;
/// The evening a *tonight* with no time is put at.
const TONIGHT: u32 = 20 * 60;

/// One notification, as the phone hands it over.
#[derive(Clone, Copy, Debug)]
pub struct Notification<'a> {
    /// The app it came from: *WhatsApp*, *Gmail*.
    pub app: &'a str,
    /// Its title: a person, a group, a sender, a subject.
    pub title: &'a str,
    /// Its text.
    pub text: &'a str,
    /// When it was posted. *Tomorrow* is the day after this.
    pub at: Timestamp,
}

/// What a notification holds.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Kind {
    /// A day, and perhaps a time, for something: a fee due, an interview.
    Date,
    /// Something already planned is changed.
    Change(Change),
    /// Someone asks the reader to do something.
    Ask,
}

/// How something planned changed.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Change {
    /// It is not happening: *cancelled*, *no class*, *nahi hogi*.
    Cancelled,
    /// It is at another time: *moved to*, *shifted to*, *rescheduled*.
    Moved,
    /// It is later: *postponed*, *extended*, *deferred*.
    Postponed,
    /// The whole day is off: *holiday*, *college closed*, *chutti*.
    Holiday,
}

impl Change {
    /// The wire's word for it.
    pub fn word(self) -> &'static str {
        match self {
            Change::Cancelled => "cancelled",
            Change::Moved => "moved",
            Change::Postponed => "postponed",
            Change::Holiday => "holiday",
        }
    }
}

/// What the reader is offered for a catch.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Offer {
    /// Make a task of it.
    Add,
    /// Move the task or the class it names to the new time.
    Move,
    /// Clear the class it names, or the day.
    Clear,
}

impl Offer {
    /// The wire's word for it.
    pub fn word(self) -> &'static str {
        match self {
            Offer::Add => "add",
            Offer::Move => "move",
            Offer::Clear => "clear",
        }
    }

    /// The question asked: *Add it?*
    pub fn asked(self) -> &'static str {
        match self {
            Offer::Add => "Add it?",
            Offer::Move => "Move it?",
            Offer::Clear => "Clear it?",
        }
    }
}

/// What was caught in one notification.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Catch {
    /// What it holds.
    pub kind: Kind,
    /// Who it is from, as the shade showed it: the notification's title (a
    /// person, a group, a sender), else the app.
    pub from: String,
    /// The notification's own words that hold it, cut to a line: *DBMS lab
    /// moved to Thursday 2 pm*.
    pub words: String,
    /// The local day it is on, when one was said.
    pub day: Option<i64>,
    /// Minutes after local midnight, when a time was said.
    pub minutes: Option<u32>,
    /// Whether it is a deadline - *due*, *by*, *closes* - rather than a time
    /// something happens.
    pub deadline: bool,
    /// When, in the core's words: *Thursday, 2:00 pm*, *By Sunday 20
    /// December*. None when no day was said.
    pub when: Option<String>,
    /// The reader's course it names.
    pub course: Option<CourseId>,
    /// The class of that course it touches, on the day said: what a cancel
    /// clears.
    pub class_at: Option<Timestamp>,
    /// The reader's open task it names.
    pub task: Option<TaskId>,
    /// What a task made from it is called: *Semester fee*, *Send your DBMS
    /// notes to Riya*.
    pub title: String,
    /// What the reader is offered.
    pub offer: Offer,
    /// The one line the reader sees: *CS group: DBMS lab moved to Thursday
    /// 2 pm - move it?*
    pub said: String,
    offset_ms: i64,
}

impl Catch {
    fn local(&self, day: i64, minutes: u32) -> Timestamp {
        Timestamp::from_millis(day * DAY_MS + i64::from(minutes) * MINUTE_MS - self.offset_ms)
    }

    /// When a task made from it is due: a deadline's time, or the last
    /// minute of a day said without one. None for a time something happens.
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

    /// When a task made from it is planned: the time something happens.
    pub fn planned(&self) -> Option<Timestamp> {
        match (self.day, self.minutes, self.deadline) {
            (Some(day), Some(minutes), false) => Some(self.local(day, minutes)),
            _ => None,
        }
    }
}

/// Reads one notification against the reader's courses and open tasks.
/// `None` when it holds nothing for the day, or is something never caught
/// (see the module's header).
pub fn caught(
    notification: &Notification<'_>,
    life: &Life,
    tasks: &Tasks,
    utc_offset_minutes: i16,
) -> Option<Catch> {
    let offset_ms = i64::from(utc_offset_minutes) * MINUTE_MS;
    let text = notification.text.split_whitespace().collect::<Vec<_>>().join(" ");
    let title = notification.title.split_whitespace().collect::<Vec<_>>().join(" ");
    if never(notification.app, &title, &text) {
        return None;
    }
    // In a messaging app, a group's message is *Riya: DBMS lab moved*: the
    // person, then what they wrote. Elsewhere *TCS NQT: last date* is the
    // subject, not a sender.
    let messaging = MESSAGING.iter().any(|app| notification.app.to_lowercase().contains(app));
    let (who, body) = match text.split_once(": ") {
        Some((who, rest)) if messaging && is_a_name(who) => {
            (Some(who.trim().to_owned()), rest.trim())
        }
        _ => (None, text.as_str()),
    };
    // Who it is from, as the shade showed it: the group or the person.
    let from =
        if title.is_empty() { notification.app.trim().to_owned() } else { title.clone() };
    let reading = hinglish(body);
    let lower = format!(" {} ", plain(&reading));

    let local = notification.at.as_millis() + offset_ms;
    let today = local.div_euclid(DAY_MS);
    let now_minutes = u32::try_from(local.rem_euclid(DAY_MS) / MINUTE_MS).unwrap_or(0);

    // When: a date, or a time alone (today, or tomorrow once it has gone).
    let found = dates::find_in(&[(notification.at, reading.clone())], utc_offset_minutes);
    let change = change_in(&lower, !found.is_empty());
    // A move names the new time after its word: *moved from Monday to
    // Thursday 2 pm* is Thursday.
    let date = match change {
        Some(Change::Moved | Change::Postponed) => {
            let after = change_at(&lower).unwrap_or(0);
            found
                .iter()
                .find(|d| {
                    plain(&reading).find(&plain(&d.said)).is_some_and(|at| at + 1 >= after)
                })
                .or_else(|| found.first())
        }
        _ => found.first(),
    };
    let (mut day, mut minutes, mut deadline) = match date {
        Some(d) => (Some(d.day), d.minutes, d.deadline),
        None => (None, None, false),
    };
    if day.is_none() {
        if let Some(time) = dates::read_line(&reading).times.first() {
            minutes = Some(time.from);
            day = Some(if time.from > now_minutes { today } else { today + 1 });
            deadline = ["by", "before", "till", "until"]
                .iter()
                .any(|w| lower.contains(&format!(" {w} {}", plain(&time.said))));
        }
    }
    if lower.contains(" eod ")
        || lower.contains(" end of day ")
        || lower.contains(" end of the day ")
    {
        deadline = true;
        day = day.or(Some(today));
    }
    if minutes.is_none() && lower.contains(" tonight ") {
        minutes = Some(TONIGHT);
    }
    // Old news says nothing for the day.
    if day.is_some_and(|d| d < today) {
        return None;
    }

    let ask = if change.is_none() { ask_in(body) } else { None };
    let kind = match (change, &ask, day) {
        (Some(change), _, _) => Kind::Change(change),
        (None, Some(_), _) => Kind::Ask,
        (None, None, Some(_)) => Kind::Date,
        (None, None, None) => return None,
    };

    let course = course_in(life, &lower);
    let task = task_in(tasks, &lower);
    let class_at = match (course.as_ref(), day) {
        (Some(course), Some(day)) => crate::life::classes_on(life, day)
            .into_iter()
            .find(|(c, _)| &c.course == course)
            .map(|(_, slot)| {
                Timestamp::from_millis(
                    day * DAY_MS + i64::from(slot.start) * MINUTE_MS - offset_ms,
                )
            }),
        _ => None,
    };

    let offer = match kind {
        Kind::Change(Change::Cancelled) if class_at.is_some() => Offer::Clear,
        // A class that is not the reader's, cancelled, is not their news.
        Kind::Change(Change::Cancelled) => return None,
        Kind::Change(Change::Holiday) if day.is_some() => Offer::Clear,
        Kind::Change(Change::Holiday) => return None,
        Kind::Change(Change::Moved | Change::Postponed)
            if course.is_some() || task.is_some() =>
        {
            Offer::Move
        }
        _ if task.is_some() && day.is_some() => {
            // The task it names already says this: nothing new.
            let task = tasks.get(task.as_ref()?)?;
            let said_at = Timestamp::from_millis(
                day? * DAY_MS + i64::from(minutes.unwrap_or(24 * 60 - 1)) * MINUTE_MS
                    - offset_ms,
            );
            if task.due == Some(said_at) || task.planned == Some(said_at) {
                return None;
            }
            Offer::Move
        }
        _ => Offer::Add,
    };

    let words = cut(body);
    let title = match (&ask, kind) {
        (Some(asked), Kind::Ask) => asked_title(asked, who.as_deref().unwrap_or(&from)),
        _ => date
            .map(|d| subject(&d.title))
            .filter(|t| !t.is_empty())
            .unwrap_or_else(|| subject(&words)),
    };
    let said = format!("{from}: {words} - {}", offer.asked().to_lowercase());
    Some(Catch {
        kind,
        from,
        words,
        day,
        minutes,
        deadline,
        when: day.map(|d| when_words(d, minutes, deadline, today)),
        course,
        class_at,
        task,
        title,
        offer,
        said,
        offset_ms,
    })
}

// ---------------------------------------------------------------------------
// What is never caught

/// Words that make a notification a login code, a promotion, a forward or a
/// bank alert, wherever they are in it.
const NEVER: &[&str] = &[
    // Login codes. Android 15 hides most from a listener already.
    " otp ",
    "one time password",
    "one-time password",
    "verification code",
    "security code",
    "login code",
    "is your code",
    "your code is",
    "passcode",
    // Promotions.
    "% off",
    " flat rs",
    " flat ₹",
    "cashback",
    "coupon",
    "promo code",
    "use code",
    " sale ",
    "discount",
    "shop now",
    "order now",
    "buy now",
    "limited time",
    "offer ends",
    "offer valid",
    "special offer",
    "free delivery",
    "unsubscribe",
    "your order",
    // Forwards.
    "forwarded many times",
    "forwarded message",
    " fwd ",
    " fw ",
    // Money moving.
    "debited",
    "credited",
    " a/c ",
    "avl bal",
    "available balance",
    "received rs",
    "received ₹",
    " upi ref",
    " txn ",
];

/// Whether a notification is something never caught: see [`NEVER`].
fn never(app: &str, title: &str, text: &str) -> bool {
    let all = format!(" {} ", plain(&format!("{app} {title} {text}")));
    NEVER.iter().any(|word| all.contains(word))
}

// ---------------------------------------------------------------------------
// Changes

/// Words that say something planned is off, and the change they say.
const CHANGES: &[(&str, Change)] = &[
    (" cancelled", Change::Cancelled),
    (" canceled", Change::Cancelled),
    (" cancel hai", Change::Cancelled),
    (" called off", Change::Cancelled),
    (" will not be held", Change::Cancelled),
    (" won't be held", Change::Cancelled),
    (" not be held", Change::Cancelled),
    (" nahi hogi", Change::Cancelled),
    (" nahi hoga", Change::Cancelled),
    (" nhi hogi", Change::Cancelled),
    (" nhi hoga", Change::Cancelled),
    (" no class ", Change::Cancelled),
    (" no classes ", Change::Cancelled),
    (" no lecture", Change::Cancelled),
    (" moved to", Change::Moved),
    (" shifted to", Change::Moved),
    (" rescheduled", Change::Moved),
    (" preponed", Change::Moved),
    (" changed to", Change::Moved),
    (" will now be", Change::Moved),
    (" postponed", Change::Postponed),
    (" deferred", Change::Postponed),
    (" pushed to", Change::Postponed),
    (" extended", Change::Postponed),
    (" holiday", Change::Holiday),
    (" chutti", Change::Holiday),
    (" chhutti", Change::Holiday),
    (" college closed", Change::Holiday),
    (" college will remain closed", Change::Holiday),
    (" office closed", Change::Holiday),
    (" office will remain closed", Change::Holiday),
    (" campus closed", Change::Holiday),
];

/// The change a notification says, if any. *Ab* - *DBMS lab ab Thursday
/// ko* - is a move only beside a day.
fn change_in(lower: &str, dated: bool) -> Option<Change> {
    CHANGES
        .iter()
        .filter_map(|(word, change)| lower.find(word).map(|at| (at, *change)))
        .min_by_key(|(at, _)| *at)
        .map(|(_, change)| change)
        .or_else(|| (dated && lower.contains(" ab ")).then_some(Change::Moved))
}

/// Where the first change word is, in the plain words.
fn change_at(lower: &str) -> Option<usize> {
    CHANGES.iter().filter_map(|(word, _)| lower.find(word)).min()
}

// ---------------------------------------------------------------------------
// Asks

/// Words that open a request, before the thing asked.
const ASKS: &[&str] = &[
    "can you please",
    "could you please",
    "can you",
    "could you",
    "can u",
    "would you",
    "please",
    "pls",
    "plz",
    "kindly",
    "make sure to",
    "make sure you",
    "don't forget to",
    "dont forget to",
    "remember to",
    "need you to",
    "you need to",
    "you have to",
];

/// Apps whose notifications put the writer's name before a group message.
const MESSAGING: &[&str] =
    &["whatsapp", "telegram", "signal", "messages", "slack", "teams", "discord", "instagram"];

/// Verbs that ask on their own at the start of a message: *send me your
/// notes*, *call me when you're free*.
const IMPERATIVES: &[&str] = &[
    "send", "share", "submit", "bring", "call", "text", "ping", "pay", "fill", "complete",
    "register", "upload", "email", "mail", "review", "sign", "check", "forward", "book",
];

/// Requests that ask nothing of the reader: *please note*, *please ignore*.
const NOT_ASKS: &[&str] =
    &["note", "find", "ignore", "do not reply", "don't reply", "be informed"];

/// Hinglish asks, the verb at the end: *notes bhej do*.
const ASKS_AFTER: &[&str] =
    &["bhej do", "bhej dena", "bhejna", "kar dena", "kar do", "de dena"];

/// The thing asked, in the notification's words: *send me your DBMS notes*.
fn ask_in(text: &str) -> Option<String> {
    let lower = text.to_lowercase();
    // Lower-casing keeps every position in plain ASCII; where it would not,
    // the lower-cased words are read instead.
    let source = if lower.len() == text.len() { text } else { lower.as_str() };
    for opener in ASKS {
        let Some(at) = find_phrase(&lower, opener) else { continue };
        let rest = source[at + opener.len()..].trim_start();
        let rest_lower = rest.to_lowercase();
        if rest.is_empty() || NOT_ASKS.iter().any(|n| rest_lower.starts_with(n)) {
            continue;
        }
        let asked = sentence(rest);
        if asked.split_whitespace().count() >= 2 {
            return Some(asked);
        }
    }
    let first = lower.split_whitespace().next().unwrap_or_default();
    if IMPERATIVES.contains(&first) {
        let asked = sentence(source);
        if asked.split_whitespace().count() >= 2 {
            return Some(asked);
        }
    }
    ASKS_AFTER.iter().find(|verb| find_phrase(&lower, verb).is_some()).map(|_| sentence(source))
}

/// Where a phrase starts in lower-cased text, as whole words.
fn find_phrase(lower: &str, phrase: &str) -> Option<usize> {
    lower.match_indices(phrase).map(|(at, _)| at).find(|&at| {
        let before = lower[..at].chars().next_back();
        let after = lower[at + phrase.len()..].chars().next();
        before.map_or(true, |c| !c.is_alphanumeric())
            && after.map_or(true, |c| !c.is_alphanumeric())
    })
}

/// A task title for what was asked: *send me your DBMS notes* is *Send your
/// DBMS notes to Riya*.
fn asked_title(asked: &str, who: &str) -> String {
    let bare = |w: &str| w.trim_matches(|c: char| !c.is_alphanumeric()).to_lowercase();
    let mut words: Vec<&str> = asked.split_whitespace().collect();
    // A date said before or after the thing asked is the task's time, not
    // its title: *kal tak notes bhej dena*, *submit it by Friday 5 pm*.
    let dated = |w: &str| {
        let w = bare(w);
        DATE_TAIL.contains(&w.as_str()) || w.chars().any(|c| c.is_ascii_digit())
    };
    while words.first().is_some_and(|w| dated(w)) {
        words.remove(0);
    }
    while words.last().is_some_and(|w| dated(w)) {
        words.pop();
    }
    let me = words.len() >= 2 && matches!(bare(words[1]).as_str(), "me" | "us");
    // *Call me* is *Call Mom*; *send me your notes* is *Send your notes to
    // Riya*.
    let reach = me
        && ["call", "text", "ping", "message", "msg", "phone"]
            .contains(&bare(words[0]).as_str());
    let to_them = me && !reach;
    if me {
        words.remove(1);
    }
    if reach {
        words.insert(1, who);
    }
    let title = words.join(" ").trim_end_matches(|c: char| ",.!?:;-".contains(c)).to_owned();
    let title = if to_them { format!("{title} to {who}") } else { title };
    capitalised(&title)
}

/// Words a trailing date leaves behind in a title.
const DATE_TAIL: &[&str] = &[
    "by",
    "before",
    "till",
    "until",
    "on",
    "at",
    "today",
    "tomorrow",
    "tonight",
    "eod",
    "pm",
    "am",
    "monday",
    "tuesday",
    "wednesday",
    "thursday",
    "friday",
    "saturday",
    "sunday",
    "jan",
    "feb",
    "mar",
    "apr",
    "may",
    "jun",
    "jul",
    "aug",
    "sep",
    "oct",
    "nov",
    "dec",
    "tak",
    "kal",
];

// ---------------------------------------------------------------------------
// Matching the reader's own

/// Words too common in course names to name one alone.
const GENERIC: &[&str] = &[
    "introduction",
    "intro",
    "advanced",
    "applied",
    "basic",
    "basics",
    "principles",
    "fundamentals",
    "theory",
    "practical",
    "laboratory",
    "engineering",
    "studies",
    "class",
    "lecture",
    "course",
    "paper",
    "general",
    "elective",
    "workshop",
    "seminar",
    "project",
];

/// The reader's course a notification names: its whole name, or a word of
/// it no other course shares.
fn course_in(life: &Life, lower: &str) -> Option<CourseId> {
    let named: Vec<&crate::projection::life::Course> =
        life.courses().filter(|c| c.kind.is_class()).collect();
    if let Some(course) = named.iter().find(|c| {
        let name = plain(&c.name);
        !name.is_empty() && lower.contains(&format!(" {name} "))
    }) {
        return Some(course.course.clone());
    }
    let by_word: Vec<&&crate::projection::life::Course> = named
        .iter()
        .filter(|c| {
            plain(&c.name).split_whitespace().any(|w| {
                w.chars().count() >= 3
                    && !GENERIC.contains(&w)
                    && lower.contains(&format!(" {w} "))
            })
        })
        .collect();
    match by_word.as_slice() {
        [one] => Some(one.course.clone()),
        _ => None,
    }
}

/// Words that say nothing about which task: *the*, *your*, *please*, and
/// the verbs every task opens with - *Pay hostel fee* and *Pay via the
/// portal* share *pay* and nothing else.
const FILLER: &[&str] = &[
    "the", "a", "an", "to", "for", "of", "on", "in", "by", "at", "is", "my", "your", "our",
    "and", "with", "please", "pls", "kindly", "me", "us", "it", "this", "that", "submit",
    "pay", "send", "call", "buy", "get", "do", "finish", "complete", "read", "write",
    "prepare", "review", "check", "book", "attend", "make", "fill", "share", "go",
];

/// The reader's open task a notification names: two or more of its words
/// that say which task, and most of them.
fn task_in(tasks: &Tasks, lower: &str) -> Option<TaskId> {
    tasks
        .open()
        .into_iter()
        .filter_map(|task| {
            let words: Vec<String> = plain(&task.title)
                .split_whitespace()
                .filter(|w| !FILLER.contains(w))
                .map(str::to_owned)
                .collect();
            let shared = words.iter().filter(|w| lower.contains(&format!(" {w} "))).count();
            (shared >= 2 && shared * 3 >= words.len() * 2).then_some((shared, task))
        })
        .max_by_key(|(shared, task)| (*shared, std::cmp::Reverse(task.task.clone())))
        .map(|(_, task)| task.task.clone())
}

// ---------------------------------------------------------------------------
// Words

/// Hinglish days and hours read as English, for the date reader: *kal 5
/// baje* is *tomorrow 5 pm*. *Kal* in a notification about a plan is
/// tomorrow.
fn hinglish(text: &str) -> String {
    let words: Vec<&str> = text.split_whitespace().collect();
    let mut out: Vec<String> = Vec::with_capacity(words.len());
    let mut i = 0;
    while i < words.len() {
        let word = words[i];
        let bare = word.trim_end_matches(|c: char| ",.!?".contains(c)).to_lowercase();
        let next = words.get(i + 1).map(|w| w.trim_end_matches(|c: char| ",.!?".contains(c)));
        if let (Ok(hour), Some("baje" | "bje" | "baj")) = (bare.parse::<u32>(), next) {
            let said = match hour {
                1..=7 => format!("{hour} pm"),
                8..=11 => format!("{hour} am"),
                12 => "12 pm".to_owned(),
                _ => word.to_owned(),
            };
            out.push(said);
            i += 2;
            continue;
        }
        out.push(match bare.as_str() {
            "aaj" => "today".to_owned(),
            "kal" => "tomorrow".to_owned(),
            "parso" | "parson" => "day after tomorrow".to_owned(),
            _ => word.to_owned(),
        });
        i += 1;
    }
    out.join(" ")
}

/// Lower-cased words with the marks around them taken off, joined by single
/// spaces: what matching compares.
fn plain(text: &str) -> String {
    text.split_whitespace()
        .map(|w| {
            w.trim_matches(|c: char| !(c.is_alphanumeric() || c == '%' || c == '₹' || c == '/'))
                .to_lowercase()
        })
        .filter(|w| !w.is_empty())
        .collect::<Vec<_>>()
        .join(" ")
}

/// Up to the end of the sentence.
fn sentence(text: &str) -> String {
    text.split(['.', '?', '!', '\n']).next().unwrap_or(text).trim().to_owned()
}

/// What something is, from the words around its date: *Reminder: Semester
/// fee due* is *Semester fee*.
fn subject(text: &str) -> String {
    let text = match text.split_once(": ") {
        Some((head, rest)) if LABELS.contains(&head.trim().to_lowercase().as_str()) => rest,
        _ => text,
    };
    let mut words: Vec<&str> = text.split_whitespace().collect();
    while words
        .first()
        .is_some_and(|w| ["your", "the", "a", "an"].contains(&w.to_lowercase().as_str()))
    {
        words.remove(0);
    }
    while words.last().is_some_and(|w| {
        let w = w.trim_end_matches(|c: char| ",.!?:;-@".contains(c)).to_lowercase();
        w.is_empty() || SUBJECT_TAIL.contains(&w.as_str())
    }) {
        words.pop();
    }
    capitalised(words.join(" ").trim_end_matches(|c: char| ",.!?:;-@ ".contains(c)))
}

/// Words after a subject that say what happens to it, not what it is.
const SUBJECT_TAIL: &[&str] = &[
    "due",
    "closes",
    "close",
    "closing",
    "is",
    "are",
    "scheduled",
    "deadline",
    "extended",
    "moved",
    "shifted",
    "postponed",
    "cancelled",
    "canceled",
    "rescheduled",
    "on",
    "at",
    "by",
    "for",
    "will",
    "be",
    "held",
    "starts",
    "begins",
    "from",
    "to",
    "opens",
    "open",
    "tomorrow",
    "today",
    "tonight",
];

/// The words of a catch, cut to one line.
fn cut(text: &str) -> String {
    let text = text.trim();
    if text.chars().count() <= LONGEST {
        return text.to_owned();
    }
    let head: String = text.chars().take(LONGEST).collect();
    let head = head.rsplit_once(' ').map_or(head.as_str(), |(head, _)| head);
    format!("{}…", head.trim_end())
}

fn capitalised(text: &str) -> String {
    let mut chars = text.chars();
    chars.next().map_or_else(String::new, |c| c.to_uppercase().chain(chars).collect())
}

/// Whether the words before a colon are a person's name: one to three
/// words, no digits, not a label like *Reminder* or *Update*.
fn is_a_name(words: &str) -> bool {
    let words = words.trim();
    let count = words.split_whitespace().count();
    (1..=3).contains(&count)
        && !words.chars().any(|c| c.is_ascii_digit())
        && !LABELS.contains(&words.to_lowercase().as_str())
}

/// Words that open a line as a label, not a name.
const LABELS: &[&str] = &[
    "reminder",
    "update",
    "notice",
    "important",
    "alert",
    "urgent",
    "note",
    "fyi",
    "re",
    "subject",
    "announcement",
    "info",
    "new",
    "invitation",
    "updated invitation",
];

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{ClassSlot, CourseKind, Op, OpKind, PendingOp, Weekday};
    use crate::projection::Projection;

    const IST: i16 = 330;

    /// Monday 14 December 2026 in India.
    fn monday() -> i64 {
        crate::dates::civil_day(2026, 12, 14).expect("a day")
    }

    fn at(day: i64, minutes: i64) -> Timestamp {
        crate::butler::local_instant(day, minutes, IST)
    }

    fn op(n: u64, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), Timestamp::from_millis(n as i64), kind)
            .commit(Seq::new(n))
    }

    fn course(id: &str, name: &str, slots: &[(Weekday, u16)]) -> OpKind {
        OpKind::CourseSet {
            course: CourseId::new(id),
            name: name.to_owned(),
            credits: 3,
            min_attendance: 75,
            target: None,
            points: None,
            dropped: false,
            slots: slots
                .iter()
                .map(|&(day, start)| ClassSlot { day, start, minutes: 60 })
                .collect(),
            kind: CourseKind::Class,
        }
    }

    fn task(id: &str, title: &str, due: Option<Timestamp>) -> OpKind {
        OpKind::TaskSet {
            task: TaskId::new(id),
            title: title.to_owned(),
            due,
            planned: None,
            minutes: None,
            concept: None,
            source: None,
            repeat: None,
        }
    }

    /// A student with DBMS (Mondays at 11, the Thursday lab at 2), Physics
    /// (Mondays at noon, Tuesdays at 9), Maths (Tuesdays at 11), and two
    /// tasks: Assignment 3 due Friday night, and the hostel fee with no date.
    fn student() -> (Life, Tasks) {
        let mut life = Life::default();
        let mut tasks = Tasks::default();
        let ops = [
            op(1, course("dbms", "DBMS", &[(Weekday::Mon, 660), (Weekday::Thu, 840)])),
            op(2, course("phy", "Physics", &[(Weekday::Mon, 720), (Weekday::Tue, 540)])),
            op(3, course("maths", "Maths", &[(Weekday::Tue, 660)])),
            op(4, task("a3", "Submit assignment 3", Some(at(monday() + 4, 23 * 60 + 59)))),
            op(5, task("fee", "Pay hostel fee", None)),
        ];
        for op in &ops {
            life.apply(op);
            tasks.apply(op);
        }
        (life, tasks)
    }

    fn catch(app: &str, title: &str, text: &str) -> Option<Catch> {
        let (life, tasks) = student();
        let notification = Notification { app, title, text, at: at(monday(), 600) };
        caught(&notification, &life, &tasks, IST)
    }

    /// What a catch should hold: kind, days after Monday, minutes, deadline,
    /// offer, the course or task it names.
    struct Want {
        kind: Kind,
        day: Option<i64>,
        minutes: Option<u32>,
        offer: Offer,
        names: Option<&'static str>,
    }

    fn want(kind: Kind, day: Option<i64>, minutes: Option<u32>, offer: Offer) -> Want {
        Want { kind, day, minutes, offer, names: None }
    }

    fn naming(mut want: Want, id: &'static str) -> Want {
        want.names = Some(id);
        want
    }

    use Change::{Cancelled, Holiday, Moved, Postponed};
    use Offer::{Add, Clear, Move};

    #[test]
    fn fifty_real_shaped_notifications_are_read_as_a_reader_would() {
        let caught: Vec<(&str, &str, &str, Option<Want>)> = vec![
            // A college's mail and ERP.
            (
                "Gmail",
                "Accounts Office",
                "Reminder: Semester fee due 20 Dec. Pay via the ERP portal.",
                Some(want(Kind::Date, Some(6), None, Add)),
            ),
            (
                "Gmail",
                "Placement Cell",
                "Infosys drive registration closes 18 Dec 5 pm",
                Some(want(Kind::Date, Some(4), Some(1020), Add)),
            ),
            (
                "Gmail",
                "Library",
                "The book Operating Systems is due for return on 15 Dec",
                Some(want(Kind::Date, Some(1), None, Add)),
            ),
            (
                "ERP",
                "Exam Cell",
                "Mid-sem exam for Physics on 16 Dec at 10 am",
                Some(naming(want(Kind::Date, Some(2), Some(600), Add), "phy")),
            ),
            (
                "Gmail",
                "Exam Cell",
                "End-sem exams postponed to January",
                Some(want(Kind::Change(Postponed), None, None, Add)),
            ),
            (
                "Gmail",
                "Placement Cell",
                "TCS NQT: last date to apply is 19 Dec",
                Some(want(Kind::Date, Some(5), None, Add)),
            ),
            (
                "Gmail",
                "Unstop",
                "Hackathon registrations close on 20 Dec. Register now!",
                Some(want(Kind::Date, Some(6), None, Add)),
            ),
            (
                "Gmail",
                "HR",
                "Your interview is scheduled for 17 Dec at 11 am",
                Some(want(Kind::Date, Some(3), Some(660), Add)),
            ),
            (
                "Gmail",
                "Google Calendar",
                "Invitation: Project review @ Wed 16 Dec 3pm",
                Some(want(Kind::Date, Some(2), Some(900), Add)),
            ),
            (
                "Gmail",
                "Accounts",
                "Hostel fee: pay by 22 Dec to avoid a fine",
                Some(naming(want(Kind::Date, Some(8), None, Move), "fee")),
            ),
            (
                "Gmail",
                "Prof. Sharma",
                "Assignment 3 deadline extended to 21 Dec",
                Some(naming(want(Kind::Change(Postponed), Some(7), None, Move), "a3")),
            ),
            // The class group, in English and Hinglish.
            (
                "WhatsApp",
                "CS 3rd year",
                "Riya: DBMS lab moved to Thursday 2 pm",
                Some(naming(want(Kind::Change(Moved), Some(3), Some(840), Move), "dbms")),
            ),
            (
                "WhatsApp",
                "Physics class group",
                "Physics cancelled today",
                Some(naming(want(Kind::Change(Cancelled), Some(0), None, Clear), "phy")),
            ),
            (
                "WhatsApp",
                "CR",
                "aaj ki DBMS class cancel hai",
                Some(naming(want(Kind::Change(Cancelled), Some(0), None, Clear), "dbms")),
            ),
            (
                "WhatsApp",
                "CR",
                "kal physics ki class nahi hogi",
                Some(naming(want(Kind::Change(Cancelled), Some(1), None, Clear), "phy")),
            ),
            (
                "WhatsApp",
                "CR",
                "DBMS lab ab Thursday 2 baje hogi",
                Some(naming(want(Kind::Change(Moved), Some(3), Some(840), Move), "dbms")),
            ),
            (
                "WhatsApp",
                "CR",
                "Physics class shifted to 11 am tomorrow",
                Some(naming(want(Kind::Change(Moved), Some(1), Some(660), Move), "phy")),
            ),
            (
                "WhatsApp",
                "CR",
                "No class tomorrow for Maths",
                Some(naming(want(Kind::Change(Cancelled), Some(1), None, Clear), "maths")),
            ),
            (
                "WhatsApp",
                "CR",
                "Maths quiz preponed to tomorrow 11 am",
                Some(naming(want(Kind::Change(Moved), Some(1), Some(660), Move), "maths")),
            ),
            (
                "WhatsApp",
                "College",
                "Tomorrow is a holiday on account of Guru Nanak Jayanti",
                Some(want(Kind::Change(Holiday), Some(1), None, Clear)),
            ),
            (
                "WhatsApp",
                "CS 3rd year",
                "Rahul: Lab record submission tomorrow, don't forget",
                Some(want(Kind::Date, Some(1), None, Add)),
            ),
            (
                "WhatsApp",
                "Hostel group",
                "Warden: Room inspection tomorrow at 10 am",
                Some(want(Kind::Date, Some(1), Some(600), Add)),
            ),
            (
                "Telegram",
                "GATE prep",
                "Mock test 4 opens on Saturday 9 am",
                Some(want(Kind::Date, Some(5), Some(540), Add)),
            ),
            // People asking.
            (
                "WhatsApp",
                "Riya",
                "can you send me your DBMS notes?",
                Some(naming(want(Kind::Ask, None, None, Add), "dbms")),
            ),
            ("WhatsApp", "Riya", "send me your notes", Some(want(Kind::Ask, None, None, Add))),
            (
                "WhatsApp",
                "Mom",
                "Call me when you're free",
                Some(want(Kind::Ask, None, None, Add)),
            ),
            (
                "WhatsApp",
                "Riya",
                "Kal 5 baje library mein milte hain",
                Some(want(Kind::Date, Some(1), Some(1020), Add)),
            ),
            (
                "WhatsApp",
                "Aman",
                "Movie tonight?",
                Some(want(Kind::Date, Some(0), Some(1200), Add)),
            ),
            (
                "Slack",
                "#team",
                "Priya: please submit the report by Friday EOD",
                Some(want(Kind::Ask, Some(4), None, Add)),
            ),
            (
                "Teams",
                "Manager",
                "Can you share the deck before 3 pm?",
                Some(want(Kind::Ask, Some(0), Some(900), Add)),
            ),
            (
                "Teams",
                "Manager",
                "pls review the PR by tomorrow 11 am",
                Some(want(Kind::Ask, Some(1), Some(660), Add)),
            ),
            (
                "Teams",
                "Standup",
                "Meeting moved to 4 pm",
                Some(want(Kind::Change(Moved), Some(0), Some(960), Add)),
            ),
            (
                "Slack",
                "#general",
                "Office closed on 25 Dec for Christmas",
                Some(want(Kind::Change(Holiday), Some(11), None, Clear)),
            ),
            // Already on To do, as said: nothing new.
            ("Gmail", "Prof. Sharma", "Please submit Assignment 3 by Friday 11:59 pm", None),
            // Never caught, whatever dates they carry.
            ("Flipkart", "Big Billion Days", "50% off till Sunday!", None),
            (
                "Swiggy",
                "Hungry?",
                "Use code FEAST for flat ₹100 off on orders above ₹299 today only",
                None,
            ),
            ("Swiggy", "Order update", "Your order will arrive by 8 pm", None),
            (
                "HDFC Bank",
                "",
                "Rs 500 debited from A/c XX1234 on 12-Dec. Avl Bal Rs 2,300",
                None,
            ),
            (
                "Messages",
                "AD-HDFCBK",
                "123456 is your OTP for login. Do not share it with anyone.",
                None,
            ),
            (
                "Messages",
                "AX-AMAZON",
                "Your verification code is 482913. It expires in 10 minutes.",
                None,
            ),
            (
                "WhatsApp",
                "Family",
                "Forwarded many times: Schools closed tomorrow due to heavy rain",
                None,
            ),
            ("Google Pay", "Aman", "You received ₹250 from Aman", None),
            ("Gmail", "Myntra", "End of season sale ends tomorrow", None),
            // Nothing for the day.
            ("WhatsApp", "Mom", "Beta khana kha liya?", None),
            ("Instagram", "Instagram", "riya_23 liked your photo.", None),
            ("Gmail", "LinkedIn", "You appeared in 12 searches this week", None),
            ("Zoom", "Weekly sync", "Meeting starts in 10 minutes", None),
            ("WhatsApp", "Riya", "Happy birthday!!", None),
            ("Gmail", "Coursera", "Your course certificate is ready", None),
            // A class that is not the reader's, or none named.
            ("WhatsApp", "CR", "aaj ki class nahi hogi", None),
            ("WhatsApp", "Chem group", "Chemistry cancelled today", None),
            // Old news.
            ("Gmail", "Accounts", "Semester fee was due 10 Dec", None),
        ];
        assert!(caught.len() >= 50, "{} notifications", caught.len());
        let mut wrong = Vec::new();
        for (app, title, text, want) in &caught {
            let got = catch(app, title, text);
            let ok = match (&got, want) {
                (None, None) => true,
                (Some(got), Some(want)) => {
                    got.kind == want.kind
                        && got.day.map(|d| d - monday()) == want.day
                        && got.minutes == want.minutes
                        && got.offer == want.offer
                        && want.names.map_or(true, |id| {
                            got.course.as_ref().map(CourseId::as_str) == Some(id)
                                || got.task.as_ref().map(TaskId::as_str) == Some(id)
                        })
                }
                _ => false,
            };
            if !ok {
                wrong.push(format!(
                    "{app} / {title} / {text}\n    got {:?}",
                    got.map(|g| (
                        g.kind,
                        g.day.map(|d| d - monday()),
                        g.minutes,
                        g.offer,
                        g.course,
                        g.task,
                        g.title
                    ))
                ));
            }
        }
        assert!(wrong.is_empty(), "{} read wrong:\n{}", wrong.len(), wrong.join("\n"));
    }

    #[test]
    fn what_a_catch_is_called_is_what_a_reader_would_write_on_to_do() {
        for (app, title, text, called) in [
            (
                "Gmail",
                "Accounts Office",
                "Reminder: Semester fee due 20 Dec. Pay via the ERP portal.",
                "Semester fee",
            ),
            (
                "Gmail",
                "Placement Cell",
                "Infosys drive registration closes 18 Dec 5 pm",
                "Infosys drive registration",
            ),
            (
                "Gmail",
                "Placement Cell",
                "TCS NQT: last date to apply is 19 Dec",
                "TCS NQT: last date to apply",
            ),
            ("Gmail", "HR", "Your interview is scheduled for 17 Dec at 11 am", "Interview"),
            (
                "Gmail",
                "Google Calendar",
                "Invitation: Project review @ Wed 16 Dec 3pm",
                "Project review",
            ),
            ("Telegram", "GATE prep", "Mock test 4 opens on Saturday 9 am", "Mock test 4"),
            (
                "WhatsApp",
                "Hostel group",
                "Warden: Room inspection tomorrow at 10 am",
                "Room inspection",
            ),
            (
                "WhatsApp",
                "Riya",
                "can you send me your DBMS notes?",
                "Send your DBMS notes to Riya",
            ),
            ("WhatsApp", "Mom", "Call me when you're free", "Call Mom when you're free"),
            (
                "Slack",
                "#team",
                "Priya: please submit the report by Friday EOD",
                "Submit the report",
            ),
            ("Teams", "Manager", "Can you share the deck before 3 pm?", "Share the deck"),
            ("Teams", "Manager", "pls review the PR by tomorrow 11 am", "Review the PR"),
        ] {
            assert_eq!(
                catch(app, title, text).map(|c| c.title).as_deref(),
                Some(called),
                "{text}"
            );
        }
    }

    #[test]
    fn the_line_says_who_what_and_the_one_thing_offered() {
        let lab = catch("WhatsApp", "CS 3rd year", "Riya: DBMS lab moved to Thursday 2 pm")
            .expect("caught");
        assert_eq!(lab.said, "CS 3rd year: DBMS lab moved to Thursday 2 pm - move it?");
        assert_eq!(lab.when.as_deref(), Some("Thursday, 2:00 pm"));
        let fee = catch(
            "Gmail",
            "Accounts Office",
            "Reminder: Semester fee due 20 Dec. Pay via the ERP portal.",
        )
        .expect("caught");
        assert_eq!(fee.when.as_deref(), Some("By Sunday"));
        assert_eq!(fee.due(), Some(at(monday() + 6, 23 * 60 + 59)), "the day's last minute");
        assert_eq!(fee.planned(), None);
        let interview = catch("Gmail", "HR", "Your interview is scheduled for 17 Dec at 11 am")
            .expect("caught");
        assert_eq!(interview.planned(), Some(at(monday() + 3, 660)), "a time it happens");
        assert_eq!(interview.due(), None);
    }

    #[test]
    fn a_cancelled_class_names_the_class_it_clears() {
        let physics = catch("WhatsApp", "Physics class group", "Physics cancelled today")
            .expect("caught");
        assert_eq!(physics.class_at, Some(at(monday(), 720)), "Monday's noon class");
        assert_eq!(physics.said, "Physics class group: Physics cancelled today - clear it?");
    }

    #[test]
    fn an_ask_is_offered_as_a_task_and_never_answered() {
        // There is nothing in a catch that could send: the reader's tap on
        // Add is the only thing that writes, and what it writes is a task.
        let notes = catch("WhatsApp", "Riya", "send me your notes").expect("caught");
        assert_eq!(notes.kind, Kind::Ask);
        assert_eq!(notes.offer, Offer::Add);
        assert_eq!(notes.title, "Send your notes to Riya");
        assert_eq!(notes.said, "Riya: send me your notes - add it?");
    }

    #[test]
    fn the_same_notification_is_read_the_same_every_time() {
        let read = || catch("WhatsApp", "CR", "DBMS lab ab Thursday 2 baje hogi");
        assert_eq!(read(), read());
    }
}
