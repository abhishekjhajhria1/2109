//! Asked about your own day (ADR-0163): "what's next?", "am I free at 5?",
//! "how many classes can I miss?" - answered in a sentence, from what the
//! core already knows, with **no model and no network**.
//!
//! Ask could find a note and add a reminder, but a question about the day
//! itself went to a search of what was kept and came back with nothing. An
//! assistant that plans the day has to be able to say what is in it.
//!
//! Two halves, kept apart:
//!
//! - [`read`] decides whether the words are a question about the day, and
//!   which one. It knows no facts. It is deliberately narrow: words about
//!   what was *kept* ("what did I save about interviews today?") are left for
//!   `ask.rs`, and words that ask for something to be done ("remind me...")
//!   for `intentions.rs` and `jobs.rs`.
//! - The sayers ([`next`], [`free`], [`attendance`] and the rest) each take
//!   the facts they need - a plan, the week, the standings - and word the
//!   answer. `Session::about` is the only place that gathers the facts.
//!
//! Every word here is the core's (I-9). Nothing is written, nothing is
//! guessed: a question the facts cannot answer says so ("No classes are set
//! up yet") and never fills the gap.

use crate::ahead::{DayAhead, WeekAhead};
use crate::butler::weekday_name;
use crate::day::{Block, BlockKind, Plan};
use crate::life::{clock, local_minute_of, Standing};
use crate::practice::Practice;
use crate::time::{Now, Timestamp};

/// What a question about the day is asking for.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Topic {
    /// What is happening now and what comes after it.
    Next,
    /// The whole of today.
    Today,
    /// One other day this week: tomorrow, or a weekday by name.
    Day,
    /// The seven days ahead.
    Week,
    /// What falls due.
    Due,
    /// When there is free time, or whether a time is free.
    Free,
    /// Classes: the next one, or a day's.
    Classes,
    /// Attendance, and how many classes can be missed.
    Attendance,
    /// Marks: how a course stands, what the rest needs for its target, and
    /// the semester's SGPA.
    Marks,
    /// The exam: how many days are left, and what the forgetting curve says
    /// will still be held on the day.
    Exam,
    /// Who is waiting on a reply from the reader (ADR-0194).
    Replies,
    /// What the reader is waiting on from others (ADR-0202): *who owes
    /// me*, *what am I waiting on*.
    Owed,
    /// The to-do list.
    List,
    /// Practice toward a skill.
    Practice,
    /// Cards to review.
    Review,
    /// The reader's goals, this week (ADR-0167).
    Goals,
    /// What the reader spent this week (ADR-0168).
    Money,
    /// What can wait today, when the day is full (ADR-0169).
    Wait,
    /// Food and water, today and this week (ADR-0171).
    Health,
    /// How a month went: the letter's facts (ADR-0170). Last month unless
    /// the words say this one.
    Month,
    /// What a commitment being weighed would change (ADR-0173): "what if I
    /// take the internship, weekdays 10 to 6?"
    WhatIf,
}

impl Topic {
    /// The topic as one lower-case word, for the wire.
    pub fn word(self) -> &'static str {
        match self {
            Topic::Next => "next",
            Topic::Today => "today",
            Topic::Day => "day",
            Topic::Week => "week",
            Topic::Due => "due",
            Topic::Free => "free",
            Topic::Classes => "classes",
            Topic::Attendance => "attendance",
            Topic::Marks => "marks",
            Topic::Exam => "exam",
            Topic::Replies => "replies",
            Topic::Owed => "owed",
            Topic::List => "list",
            Topic::Practice => "practice",
            Topic::Review => "review",
            Topic::Goals => "goals",
            Topic::Money => "money",
            Topic::Wait => "wait",
            Topic::Health => "health",
            Topic::Month => "month",
            Topic::WhatIf => "what_if",
        }
    }

    /// Where the whole of it can be seen, as a place a surface knows how to
    /// open: `today`, `week`, `list`, `courses`, `practice`, `review`,
    /// `money`, `letter` or `health`.
    pub fn door(self) -> &'static str {
        match self {
            Topic::Next | Topic::Today | Topic::Free | Topic::Wait | Topic::Replies => "today",
            Topic::Day | Topic::Week | Topic::WhatIf => "week",
            Topic::Due | Topic::List | Topic::Owed => "list",
            Topic::Classes | Topic::Attendance | Topic::Marks => "courses",
            Topic::Practice | Topic::Goals => "practice",
            Topic::Exam => "path",
            Topic::Review => "review",
            Topic::Money => "money",
            Topic::Month => "letter",
            Topic::Health => "health",
        }
    }
}

/// Which day a question names.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Which {
    /// Today.
    Today,
    /// Tomorrow.
    Tomorrow,
    /// The next such weekday, Monday as 0. Today's own name means today.
    Weekday(usize),
}

/// A question about the day, read.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Asked {
    /// What it asks for.
    pub topic: Topic,
    /// The day it names, when it names one.
    pub which: Option<Which>,
    /// The clock time it names, in local minutes past midnight, with whether
    /// the words said morning or evening. "at 5" is `(300, false)`: the
    /// answer decides which five o'clock is meant.
    pub time: Option<(i64, bool)>,
    /// Its words, lower-cased and stripped, for matching a course or a
    /// skill by name.
    pub words: Vec<String>,
}

/// An answer about the day.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Told {
    /// What was asked.
    pub topic: Topic,
    /// The answer, in a sentence or two.
    pub said: String,
    /// A few lines under it, when there is more than a sentence holds.
    pub lines: Vec<String>,
}

/// The most lines under an answer: enough to be useful, short enough to
/// read at a glance or hear read aloud.
pub const MOST_LINES: usize = 5;

/// The most words a question about the day has. Anything longer is prose,
/// and prose is searched, not guessed at.
const MOST_WORDS: usize = 14;

/// Words that mean the question is about what was kept, not about the day.
const KEPT: &[&str] = &[
    "keep",
    "kept",
    "save",
    "saved",
    "note",
    "notes",
    "wrote",
    "written",
    "screenshot",
    "screenshots",
    "pdf",
    "pdfs",
    "link",
    "links",
    "bookmark",
    "bookmarks",
];

/// Words that open something to be done rather than asked.
const MONTH_NAMES: &[&str] = &[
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

/// Words that ask about marks, grades or the semester's grade point. Not
/// `pointer`, though campuses say it for the CGPA: "what is a pointer" is a
/// C question. `score` counts only with `i` or `my` (see [`read`]), since
/// "what is a z score" is a statistics one.
const MARKS: &[&str] = &[
    "marks",
    "grade",
    "grades",
    "sgpa",
    "cgpa",
    "gpa",
    "endsem",
    "endsems",
    "midsem",
    "midsems",
    "internals",
];

/// Exams said by name. Alone, a name is a search ("gmat"); with a word of
/// time or readiness ("when is my GMAT", "am I ready for CAT") it asks
/// about the exam.
const EXAMS: &[&str] =
    &["gmat", "gre", "cat", "gate", "jee", "neet", "upsc", "ielts", "toefl", "sat"];

const DOING: &[&str] = &["remind", "remember", "add", "email", "message", "draft", "schedule"];

const WEEKDAYS: &[(&str, usize)] = &[
    ("monday", 0),
    ("mon", 0),
    ("tuesday", 1),
    ("tue", 1),
    ("tues", 1),
    ("wednesday", 2),
    ("wed", 2),
    ("thursday", 3),
    ("thu", 3),
    ("thurs", 3),
    ("friday", 4),
    ("fri", 4),
    ("saturday", 5),
    ("sat", 5),
    ("sunday", 6),
    ("sun", 6),
];

/// Reads `question` as a question about the day, or `None` when it is not
/// one.
pub fn read(question: &str) -> Option<Asked> {
    let words = words_of(question);
    // A commitment being weighed, first (ADR-0173): it takes more words than
    // a question about the day, and "what if I join a class..." names a
    // class without asking about one.
    if crate::whatif::asks(&words) {
        return Some(Asked { topic: Topic::WhatIf, which: None, time: None, words });
    }
    if words.is_empty() || words.len() > MOST_WORDS {
        return None;
    }
    let has = |word: &str| words.iter().any(|w| w == word);
    let any = |list: &[&str]| list.iter().any(|word| has(word));
    // Something to do, opened as a to-do is ("I need to review the PR",
    // "promised to send the deck"), is for the reminders, not a question
    // about the day: "review" there is not the cards.
    if any(KEPT) || DOING.contains(&words[0].as_str()) || crate::intentions::is_marked(question)
    {
        return None;
    }
    // Someone said to owe the reader (ADR-0202) is something to keep:
    // *waiting on Priya for the numbers by Friday* names a day without
    // asking about it.
    if crate::intentions::owed_of(question).is_some() {
        return None;
    }
    let text = words.join(" ");
    let says = |phrase: &str| contains_phrase(&text, phrase);

    let which = if has("tomorrow") {
        Some(Which::Tomorrow)
    } else if has("today") || has("tonight") {
        Some(Which::Today)
    } else {
        words.iter().find_map(|w| {
            WEEKDAYS.iter().find(|(name, _)| name == w).map(|(_, day)| Which::Weekday(*day))
        })
    };
    let time = time_in(&words);

    // Who is waiting on the reader, asked as a question: "get back to Aman"
    // alone is something to do, and Ask's reminders take it.
    let replies = says("get back to")
        || says("reply to")
        || says("waiting on me")
        || says("waiting for me")
        || any(&["reply", "replies", "owe"]);
    let asking = any(&["who", "whom", "anyone", "anybody", "whos"]) || says("how many");
    // What the reader is waiting on from others (ADR-0202), asked: *who
    // owes me*, *what am I waiting on*. Not *who is waiting on me*, the
    // replies the reader owes.
    let owed = (says("waiting on") || says("waiting for") || has("owes") || has("owed"))
        && !says("waiting on me")
        && !says("waiting for me");
    let asks = matches!(
        words[0].as_str(),
        "what"
            | "whats"
            | "who"
            | "whos"
            | "whom"
            | "anything"
            | "anyone"
            | "anybody"
            | "is"
            | "am"
            | "how"
            | "show"
            | "list"
    ) || matches!(text.as_str(), "waiting on" | "waiting for" | "owed to me");
    let topic = if owed && asks {
        Topic::Owed
    } else if replies && asking || matches!(text.as_str(), "replies" | "my replies") {
        Topic::Replies
    } else if has("attendance") || has("bunk") || says("can i miss") || says("can i skip") {
        Topic::Attendance
    } else if any(MARKS)
        || says("end sem")
        || says("mid sem")
        || (any(&["score", "scored"]) && any(&["i", "my"]))
    {
        // Before goals: "what do I need for my target in Physics" asks
        // about a course's marks, not a goal.
        Topic::Marks
    } else if has("free") && (words.len() <= 2 || any(&["am", "when", "time", "is", "are"])) {
        Topic::Free
    } else if has("timetable") {
        // The timetable holds the gym, shifts and coaching as well as
        // classes (ADR-0197), so a day it names is that day whole, and the
        // timetable alone is the week.
        match which {
            Some(Which::Today) => Topic::Today,
            Some(_) => Topic::Day,
            None => Topic::Week,
        }
    } else if any(&["class", "classes", "lecture", "lectures"]) {
        Topic::Classes
    } else if any(&["due", "deadline", "deadlines"]) {
        Topic::Due
    } else if any(&["exam", "exams"])
        || (any(EXAMS)
            && any(&["when", "days", "long", "left", "ready", "until", "till", "far"]))
    {
        Topic::Exam
    } else if any(&["goal", "goals", "target", "targets"]) {
        Topic::Goals
    } else if any(&[
        "spend", "spent", "spending", "money", "budget", "expense", "expenses", "spends",
    ]) {
        Topic::Money
    } else if words.iter().any(|w| w.starts_with("practi")) {
        Topic::Practice
    } else if has("cards") || (has("review") && any(&["anything", "many", "what", "to"])) {
        Topic::Review
    } else if any(&[
        "water",
        "drank",
        "drink",
        "hydrated",
        "meal",
        "meals",
        "breakfast",
        "lunch",
        "dinner",
        "ate",
        "eaten",
        "eat",
    ]) {
        Topic::Health
    } else if says("last month")
        || says("this month")
        || says("my month")
        || says("my letter")
        || says("monthly letter")
        || MONTH_NAMES.iter().any(|m| says(&format!("how was {m}")))
    {
        Topic::Month
    } else if says("can wait") || says("what can i skip") || says("too much") {
        Topic::Wait
    } else if says("my list")
        || says("your list")
        || says("to do list")
        || says("my to do")
        // At the end only: "work on to do well" is not about the list.
        || text.ends_with(" in to do")
        || text.ends_with(" on to do")
        || text == "to do"
        || says("todo")
        || has("tasks")
        || says("on my plate")
        || says("left to do")
    {
        Topic::List
    } else if says("this week") || says("my week") || says("week ahead") || says("the week") {
        Topic::Week
    } else if matches!(which, Some(Which::Tomorrow | Which::Weekday(_)))
        && (words.len() <= 2
            || any(&["what", "whats", "have", "plan", "schedule", "on", "look"]))
    {
        Topic::Day
    } else if says("whats next")
        || says("what next")
        || says("what is next")
        || says("what now")
        || says("up next")
        || says("what should i do")
        || says("what do i do")
        || says("what am i doing")
        || text == "next"
        || text == "now"
    {
        Topic::Next
    } else if says("my day")
        || text == "today"
        || (has("today")
            && any(&["what", "whats", "plan", "schedule", "have", "look", "hows", "how"]))
    {
        Topic::Today
    } else {
        return None;
    };

    Some(Asked { topic, which, time, words })
}

/// The words of a question, lower-cased, apostrophes dropped ("what's" is
/// `whats`), everything else that is not a letter, a digit or a colon turned
/// into a break.
pub(crate) fn words_of(question: &str) -> Vec<String> {
    let cleaned: String = question
        .chars()
        .filter(|c| !matches!(c, '\'' | '\u{2019}' | '\u{2018}'))
        .map(|c| if c.is_alphanumeric() || c == ':' { c.to_ascii_lowercase() } else { ' ' })
        .collect();
    cleaned.split_whitespace().map(str::to_owned).collect()
}

/// Whether `phrase` is in `text` as whole words.
fn contains_phrase(text: &str, phrase: &str) -> bool {
    format!(" {text} ").contains(&format!(" {phrase} "))
}

/// A clock time after the word `at`, or with am/pm anywhere: `at 5`,
/// `at 5:30 pm`, `5pm`, `17:30`. Local minutes past midnight, and whether the
/// half of the day was said.
fn time_in(words: &[String]) -> Option<(i64, bool)> {
    for (i, word) in words.iter().enumerate() {
        let after_at = i > 0 && words[i - 1] == "at";
        let (digits, mut half) = match word.strip_suffix("am") {
            Some(d) => (d, Some(false)),
            None => match word.strip_suffix("pm") {
                Some(d) => (d, Some(true)),
                None => (word.as_str(), None),
            },
        };
        if half.is_none() {
            half = match words.get(i + 1).map(String::as_str) {
                Some("am") => Some(false),
                Some("pm") => Some(true),
                _ => None,
            };
        }
        let (hour, minute) = match digits.split_once(':') {
            Some((h, m)) => (h.parse::<i64>().ok()?, m.parse::<i64>().ok()?),
            None => match digits.parse::<i64>() {
                Ok(h) => (h, 0),
                Err(_) => continue,
            },
        };
        let colon = digits.contains(':');
        if !(after_at || half.is_some() || colon) || hour > 23 || minute > 59 {
            continue;
        }
        return Some(match half {
            Some(pm) => {
                let hour = hour % 12 + if pm { 12 } else { 0 };
                (hour * 60 + minute, true)
            }
            // 13 and up, or a time written with a colon past noon, is said.
            None => (hour * 60 + minute, hour > 12),
        });
    }
    None
}

// ---------------------------------------------------------------------------
// The sayers

/// A stretch of minutes as it is said: `45 min`, `1 h`, `1 h 30 min`.
pub fn span(minutes: u64) -> String {
    match (minutes / 60, minutes % 60) {
        (0, m) => format!("{m} min"),
        (h, 0) => format!("{h} h"),
        (h, m) => format!("{h} h {m} min"),
    }
}

/// A block's start and end, in local minutes past the midnight of the day
/// it starts on.
fn span_of(block: &Block, offset: i16) -> (i64, i64) {
    let start = local_minute_of(block.starts, offset);
    (start, start + i64::from(block.minutes))
}

/// Whether a block is something to do or be at, not a pause.
fn counts(block: &Block) -> bool {
    !matches!(block.kind, BlockKind::Rest | BlockKind::Break)
}

/// What a block is called in a sentence. A calendar time read without its
/// name is *something in your calendar*; one the reader let Saekhi name
/// says its name (ADR-0192), here on their own screen.
fn called(block: &Block) -> String {
    let unnamed = block.kind == BlockKind::Busy && block.title == "Busy";
    if unnamed || block.title.trim().is_empty() {
        "Something in your calendar".to_owned()
    } else {
        block.title.clone()
    }
}

fn line_of(block: &Block, offset: i16) -> String {
    let (start, _) = span_of(block, offset);
    format!("{} · {} · {}", clock(start), called(block), span(u64::from(block.minutes)))
}

/// The reader's work hours today, in local minutes past today's midnight
/// (ADR-0192): a night shift begun yesterday starts below zero.
fn work_of(plan: &Plan, now: Now, offset: i16) -> Vec<(i64, i64)> {
    let today = crate::butler::local_day(now.instant(), offset);
    let midnight = crate::butler::local_instant(today, 0, offset).as_millis();
    let minute = |at: Timestamp| (at.as_millis() - midnight).div_euclid(60_000);
    plan.work_hours.iter().map(|w| (minute(w.starts), minute(w.ends))).collect()
}

/// What is happening now and what comes next.
pub fn next(plan: &Plan, now: Now, offset: i16) -> Told {
    let at = now.instant();
    let ends = |b: &Block| {
        Timestamp::from_millis(b.starts.as_millis() + i64::from(b.minutes) * 60_000)
    };
    let current = plan.blocks.iter().find(|b| counts(b) && b.starts <= at && at < ends(b));
    let ahead: Vec<&Block> =
        plan.blocks.iter().filter(|b| counts(b) && b.starts > at).collect();
    let now_minute = local_minute_of(at, offset);
    // At work with nothing on (ADR-0192): said first, with the next thing
    // after work, or the next meeting inside it.
    let at_work = work_of(plan, now, offset)
        .into_iter()
        .find(|(start, end)| *start <= now_minute && now_minute < *end);
    if let (None, Some((_, end))) = (current, at_work) {
        let said = match ahead.first() {
            Some(then) if span_of(then, offset).0 < end => format!(
                "At work until {}. Next is {} at {}.",
                clock(end),
                called(then),
                clock(span_of(then, offset).0),
            ),
            Some(then) => format!(
                "At work until {}, then {} at {}.",
                clock(end),
                called(then),
                clock(span_of(then, offset).0),
            ),
            None => format!("At work until {}. Nothing after that today.", clock(end)),
        };
        let lines = ahead.iter().take(MOST_LINES).map(|b| line_of(b, offset)).collect();
        return Told { topic: Topic::Next, said, lines };
    }
    let said = match (current, ahead.first()) {
        (Some(now_block), Some(then)) => format!(
            "{} until {}, then {} at {}.",
            called(now_block),
            clock(span_of(now_block, offset).1),
            called(then),
            clock(span_of(then, offset).0),
        ),
        (Some(now_block), None) => format!(
            "{} until {}. Nothing after that today.",
            called(now_block),
            clock(span_of(now_block, offset).1),
        ),
        (None, Some(then)) => format!(
            "Next is {} at {}, for {}.",
            called(then),
            clock(span_of(then, offset).0),
            span(u64::from(then.minutes)),
        ),
        (None, None) if plan.quiet => "Nothing more today. Rest well.".to_owned(),
        (None, None) => "Nothing is planned for the rest of today.".to_owned(),
    };
    let lines = ahead.iter().take(MOST_LINES).map(|b| line_of(b, offset)).collect();
    Told { topic: Topic::Next, said, lines }
}

/// The whole of today: the day's line, and what is still ahead in it.
pub fn today(plan: &Plan, day: Option<&DayAhead>, now: Now, offset: i16) -> Told {
    let at = now.instant();
    let left: Vec<&Block> = plan.blocks.iter().filter(|b| counts(b) && b.starts > at).collect();
    let holds = day.map(|d| d.line.trim()).filter(|line| !line.is_empty());
    let mut said = match (holds, plan.blocks.iter().any(counts)) {
        (Some(line), _) => format!("Today: {line}."),
        (None, true) => "Today has a few things in it.".to_owned(),
        (None, false) => "Nothing is planned today.".to_owned(),
    };
    if let Some(due) = day.map(|d| d.due.as_slice()).filter(|due| !due.is_empty()) {
        said.push_str(&format!(" Due today: {}.", listed(due)));
    }
    if left.is_empty() && plan.blocks.iter().any(counts) {
        said.push_str(" The rest of it is clear.");
    }
    let lines = left.iter().take(MOST_LINES).map(|b| line_of(b, offset)).collect();
    Told { topic: Topic::Today, said, lines }
}

/// One other day of the week ahead. `classes` is that day's classes, by
/// name and local start minute.
pub fn day(ahead: Option<&DayAhead>, name: &str, classes: &[(String, i64)]) -> Told {
    let Some(ahead) = ahead else {
        return Told {
            topic: Topic::Day,
            said: format!("{name} is further off than the week I plan ahead."),
            lines: Vec::new(),
        };
    };
    let mut said = if ahead.line.trim().is_empty() {
        format!("{name} is clear so far.")
    } else {
        format!("{name}: {}.", ahead.line.trim())
    };
    if !ahead.due.is_empty() {
        said.push_str(&format!(" Due: {}.", listed(&ahead.due)));
    }
    let lines = classes
        .iter()
        .take(MOST_LINES)
        .map(|(class, start)| format!("{} · {class}", clock(*start)))
        .collect();
    Told { topic: Topic::Day, said, lines }
}

/// The seven days ahead: the week's sentence, and a line a day.
pub fn week(week: &WeekAhead) -> Told {
    let lines = week
        .days
        .iter()
        .filter(|d| !d.line.trim().is_empty() || !d.due.is_empty())
        .map(|d| {
            let name = if d.today { "Today" } else { short_day(d.weekday) };
            let mut line = format!("{name} · {}", d.line.trim());
            if d.line.trim().is_empty() {
                line = format!("{name} · due: {}", listed(&d.due));
            } else if !d.due.is_empty() {
                line.push_str(&format!(" · due: {}", listed(&d.due)));
            }
            line
        })
        .collect::<Vec<_>>();
    let said = if lines.is_empty() {
        "The week ahead is clear so far.".to_owned()
    } else {
        week.said.clone()
    };
    Told { topic: Topic::Week, said, lines }
}

/// What falls due: what is overdue, then the week ahead's dated things.
pub fn due(overdue: &[String], week: &WeekAhead) -> Told {
    let ahead: Vec<(&DayAhead, &String)> =
        week.days.iter().flat_map(|d| d.due.iter().map(move |name| (d, name))).collect();
    let when = |d: &DayAhead| {
        if d.today {
            "today".to_owned()
        } else {
            format!("on {}", weekday_name(d.weekday))
        }
    };
    let said = match (overdue.len(), ahead.first()) {
        (0, None) => "Nothing is due in the next seven days.".to_owned(),
        (0, Some((d, name))) => {
            let rest = ahead.len() - 1;
            let more = match rest {
                0 => String::new(),
                1 => " One more this week.".to_owned(),
                n => format!(" {n} more this week."),
            };
            format!("Next due: {name}, {}.{more}", when(d))
        }
        (n, first) => {
            let late = if n == 1 {
                format!("{} is overdue.", overdue[0])
            } else {
                format!("{n} things are overdue.")
            };
            match first {
                Some((d, name)) => format!("{late} Next due: {name}, {}.", when(d)),
                None => late,
            }
        }
    };
    let lines = overdue
        .iter()
        .map(|name| format!("Overdue · {name}"))
        .chain(ahead.iter().map(|(d, name)| {
            let day = if d.today { "Today" } else { short_day(d.weekday) };
            format!("{day} · {name}")
        }))
        .take(MOST_LINES)
        .collect();
    Told { topic: Topic::Due, said, lines }
}

/// The shortest stretch worth calling free.
const FREE_AT_LEAST: i64 = 30;

/// When there is free time today, or whether the time asked about is free.
pub fn free(plan: &Plan, now: Now, offset: i16, asked: Option<(i64, bool)>) -> Told {
    let now_minute = local_minute_of(now.instant(), offset);
    let (wake, bed) = (plan.wake, plan.bed.max(plan.wake + 60));
    let mut busy: Vec<(i64, i64, String)> = plan
        .blocks
        .iter()
        .filter(|b| counts(b))
        .map(|b| {
            let (start, end) = span_of(b, offset);
            (start, end, called(b))
        })
        .collect();
    busy.sort_by_key(|b| b.0);
    // Work hours are never free (ADR-0192). A meeting inside them is still
    // what is said when asked about its time.
    let work = work_of(plan, now, offset);
    let mut taken = busy.clone();
    taken.extend(work.iter().map(|(start, end)| (*start, *end, "Work".to_owned())));
    taken.sort_by_key(|b| b.0);

    if let Some((minute, said_half)) = asked {
        // "at 5" with no half said: the next five o'clock still ahead in
        // the waking day, and the evening one if both have gone.
        let minute = if said_half || minute >= 12 * 60 {
            minute
        } else {
            let evening = minute + 12 * 60;
            if minute >= now_minute && minute >= wake {
                minute
            } else {
                evening
            }
        };
        let on = busy.iter().find(|(start, end, _)| *start <= minute && minute < *end);
        let at_work = work.iter().find(|(start, end)| *start <= minute && minute < *end);
        let said = match (on, at_work) {
            (Some((_, end, title)), _) => {
                format!("No. {title} runs until {}.", clock(*end))
            }
            (None, Some((_, end))) => format!("No, you're at work until {}.", clock(*end)),
            (None, None) => match taken.iter().find(|(start, _, _)| *start > minute) {
                Some((start, _, title)) => format!(
                    "Yes, {} is free. {title} starts at {}.",
                    clock(minute),
                    clock(*start)
                ),
                None => {
                    format!("Yes, {} is free, and so is the rest of the day.", clock(minute))
                }
            },
        };
        return Told { topic: Topic::Free, said, lines: Vec::new() };
    }

    // The gaps between now (or waking, before it) and bed.
    let mut gaps: Vec<(i64, i64)> = Vec::new();
    let mut from = now_minute.max(wake);
    for (start, end, _) in &taken {
        if *end <= from {
            continue;
        }
        if *start - from >= FREE_AT_LEAST {
            gaps.push((from, *start));
        }
        from = from.max(*end);
    }
    if bed - from >= FREE_AT_LEAST {
        gaps.push((from, bed));
    }
    let said = match gaps.first() {
        None => "No free half hour is left today.".to_owned(),
        Some((start, end)) if *start <= now_minute => {
            format!(
                "You're free now until {}: {}.",
                clock(*end),
                span((end - start).unsigned_abs())
            )
        }
        Some((start, end)) => format!(
            "You're free from {} to {}: {}.",
            clock(*start),
            clock(*end),
            span((end - start).unsigned_abs())
        ),
    };
    let lines = gaps
        .iter()
        .skip(1)
        .take(MOST_LINES)
        .map(|(start, end)| {
            format!(
                "{} to {} · {}",
                clock(*start),
                clock(*end),
                span((end - start).unsigned_abs())
            )
        })
        .collect();
    Told { topic: Topic::Free, said, lines }
}

/// One class in the days ahead.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Class {
    /// Days from today: 0 is today.
    pub in_days: i64,
    /// Monday as 0.
    pub weekday: usize,
    /// Local minutes past midnight it starts.
    pub start: i64,
    /// What the course is called.
    pub name: String,
}

/// The next class, or a named day's classes. `classes` is every class from
/// today for a week, in time order; `any_set` is whether the reader has a
/// timetable at all.
pub fn classes(
    classes: &[Class],
    any_set: bool,
    which: Option<Which>,
    today_weekday: usize,
    now_minute: i64,
) -> Told {
    if !any_set {
        return Told {
            topic: Topic::Classes,
            said: "No classes are set up yet. Add your timetable and they go into your day."
                .to_owned(),
            lines: Vec::new(),
        };
    }
    let in_days = which.map(|w| match w {
        Which::Today => 0,
        Which::Tomorrow => 1,
        Which::Weekday(day) => (day as i64 - today_weekday as i64).rem_euclid(7),
    });
    if let Some(days) = in_days {
        let on: Vec<&Class> = classes.iter().filter(|c| c.in_days == days).collect();
        let name = match days {
            0 => "today".to_owned(),
            1 => "tomorrow".to_owned(),
            _ => format!("on {}", weekday_name((today_weekday + days as usize) % 7)),
        };
        let said = match on.len() {
            0 => format!("No classes {name}."),
            1 => format!("One class {name}: {} at {}.", on[0].name, clock(on[0].start)),
            n => format!(
                "{n} classes {name}. The first is {} at {}.",
                on[0].name,
                clock(on[0].start)
            ),
        };
        let lines = on
            .iter()
            .take(MOST_LINES)
            .map(|c| format!("{} · {}", clock(c.start), c.name))
            .collect();
        return Told { topic: Topic::Classes, said, lines };
    }
    let upcoming: Vec<&Class> =
        classes.iter().filter(|c| c.in_days > 0 || c.start > now_minute).collect();
    let said = match upcoming.first() {
        None => "No more classes in the next seven days.".to_owned(),
        Some(c) => {
            let when = match c.in_days {
                0 => "today".to_owned(),
                1 => "tomorrow".to_owned(),
                _ => format!("on {}", weekday_name(c.weekday)),
            };
            format!("Your next class is {} at {} {when}.", c.name, clock(c.start))
        }
    };
    let lines = upcoming
        .iter()
        .skip(1)
        .take(MOST_LINES)
        .map(|c| {
            let day = if c.in_days == 0 { "Today" } else { short_day(c.weekday) };
            format!("{day} {} · {}", clock(c.start), c.name)
        })
        .collect();
    Told { topic: Topic::Classes, said, lines }
}

/// Attendance: one course when the words name it, or every class, the one
/// nearest its line first.
pub fn attendance(standings: &[Standing], words: &[String]) -> Told {
    let classes: Vec<&Standing> = standings.iter().filter(|s| s.kind.is_class()).collect();
    if classes.is_empty() {
        return Told {
            topic: Topic::Attendance,
            said: "No classes are set up yet. Add your timetable and attendance is kept from \
                   then on."
                .to_owned(),
            lines: Vec::new(),
        };
    }
    if let Some(one) = classes.iter().find(|s| named(&s.name, words)) {
        return Told {
            topic: Topic::Attendance,
            said: format!("{}: {}", one.name, one.attendance_said),
            lines: Vec::new(),
        };
    }
    let mut marked: Vec<&Standing> = classes.iter().copied().filter(|s| s.held > 0).collect();
    if marked.is_empty() {
        return Told {
            topic: Topic::Attendance,
            said: "No class has been marked yet. Mark one from its reminder and attendance is \
                   kept from then on."
                .to_owned(),
            lines: Vec::new(),
        };
    }
    // Under the line first, then by how few classes are left to miss.
    marked.sort_by_key(|s| {
        (s.to_recover.is_none(), s.safe_misses.unwrap_or(u32::MAX), s.name.clone())
    });
    let under: Vec<&&Standing> = marked.iter().filter(|s| s.to_recover.is_some()).collect();
    let said = match (under.len(), marked.first()) {
        (1, Some(s)) => format!("{} is under its line. {}", s.name, s.attendance_said),
        (n, Some(_)) if n > 1 => {
            format!("{n} courses are under their line. {} first.", under[0].name)
        }
        (_, Some(s)) => format!(
            "Every class is over its line. {} is the closest: {}",
            s.name, s.attendance_said
        ),
        (_, None) => String::new(),
    };
    let lines = marked
        .iter()
        .take(MOST_LINES)
        .map(|s| match s.percent {
            Some(percent) => format!("{} · {percent}% · {}", s.name, s.attendance_said),
            None => format!("{} · {}", s.name, s.attendance_said),
        })
        .collect();
    Told { topic: Topic::Attendance, said, lines }
}

/// Marks (plan Part 6, ADR-0145): one course by name - what is earned and
/// what the rest needs for its target - or every course with marks, the
/// hardest need first, or the semester's SGPA when the words ask for a
/// grade point. `sgpa` is in tenths, from [`crate::life::sgpa`]. Only the
/// semester is known, so a CGPA question is answered with this semester's
/// SGPA, and says so.
pub fn marks(standings: &[Standing], sgpa: Option<u32>, words: &[String]) -> Told {
    let told = |said: String, lines: Vec<String>| Told { topic: Topic::Marks, said, lines };
    let courses: Vec<&Standing> =
        standings.iter().filter(|s| s.kind.is_class() || s.marks > 0).collect();
    if courses.is_empty() {
        return told(
            "No courses are set up yet. Add your courses and their marks are kept from then on."
                .to_owned(),
            Vec::new(),
        );
    }
    if ["sgpa", "cgpa", "gpa"].iter().any(|w| words.iter().any(|x| x == w)) {
        let graded = courses.iter().filter(|s| s.points.is_some() && s.credits > 0).count();
        let said = match sgpa {
            Some(tenths) => format!(
                "This semester's SGPA is {}.{}, from {} with a grade point.",
                tenths / 10,
                tenths % 10,
                if graded == 1 { "1 course".to_owned() } else { format!("{graded} courses") }
            ),
            None => "No grade points yet. Add each course's grade point when results are out \
                     and the SGPA is worked out."
                .to_owned(),
        };
        return told(said, Vec::new());
    }
    if let Some(one) = courses.iter().find(|s| named(&s.name, words)) {
        let said = match &one.marks_said {
            Some(said) => format!("{}: {said}", one.name),
            None => format!(
                "{}: no marks recorded yet. Add a test's marks and what the rest needs is \
                 worked out.",
                one.name
            ),
        };
        return told(said, Vec::new());
    }
    let mut marked: Vec<&Standing> = courses.iter().copied().filter(|s| s.marks > 0).collect();
    if marked.is_empty() {
        return told(
            "No marks recorded yet. Add a test's marks to a course and what the rest needs is \
             worked out."
                .to_owned(),
            Vec::new(),
        );
    }
    // A course with a target first, the hardest need first; then by name.
    marked.sort_by_key(|s| {
        (s.needed.is_none(), std::cmp::Reverse(s.needed.unwrap_or(0)), s.name.clone())
    });
    let first = marked[0];
    let first_said = first.marks_said.clone().unwrap_or_default();
    if marked.len() == 1 {
        return told(format!("{}: {first_said}", first.name), Vec::new());
    }
    let said = if first.needed.is_some() {
        format!("{} needs the most. {first_said}", first.name)
    } else {
        format!("Marks are kept for {} courses.", marked.len())
    };
    let lines = marked
        .iter()
        .take(MOST_LINES)
        .map(|s| format!("{} · {}", s.name, s.marks_said.clone().unwrap_or_default()))
        .collect();
    told(said, lines)
}

/// The exam (ADR-0163 for the asking; `Session::outlook` for the numbers):
/// how many days are left, and what is held now that the forgetting curve
/// says goes cold by then. `name` is the exam with that date in capitals,
/// or empty; `chosen` whether any exam or path is chosen; `days` the local
/// days from today to the exam, negative once it has passed. Every number is
/// the outlook's floor - what holds **if nothing more is done** - never a
/// forecast of the reader.
pub fn exam(
    name: &str,
    chosen: bool,
    days: Option<i64>,
    outlook: &crate::session::Outlook,
) -> Told {
    let told = |said: String, lines: Vec<String>| Told { topic: Topic::Exam, said, lines };
    let the = if name.is_empty() { "your exam".to_owned() } else { format!("the {name}") };
    let Some(days) = days else {
        return told(
            if chosen {
                format!(
                    "No date is set for {the}. Set when you sit it on Path and the days left are \
                     counted."
                )
            } else {
                "No exam chosen yet. Choose one on Path and set when you sit it.".to_owned()
            },
            Vec::new(),
        );
    };
    if days < 0 {
        return told(
            format!("The date set for {the} has passed. Set the next one on Path."),
            Vec::new(),
        );
    }
    let when = match days {
        0 => format!("{} is today.", sentence(&the).trim_end_matches('.')),
        1 => format!("{} is tomorrow.", sentence(&the).trim_end_matches('.')),
        n => format!("{} is in {n} days.", sentence(&the).trim_end_matches('.')),
    };
    let then = match (outlook.at_risk, outlook.holding) {
        (1, _) => {
            " Without another review, 1 concept you hold now goes cold by then.".to_owned()
        }
        (n, _) if n > 1 => {
            format!(" Without another review, {n} concepts you hold now go cold by then.")
        }
        (_, held) if held > 0 => " Everything you hold now still holds on the day.".to_owned(),
        _ => " Nothing is held yet: what you learn on Path counts toward it.".to_owned(),
    };
    let lines = [
        ("Held on the day", outlook.holding),
        ("Cold by then without review", outlook.at_risk),
        ("Cold already", outlook.cold),
        ("Not started", outlook.untouched),
    ]
    .into_iter()
    .filter(|(_, n)| *n > 0)
    .map(|(what, n)| format!("{what}: {n}"))
    .collect();
    told(format!("{when}{then}"), lines)
}

/// The courses' exams ahead (ADR-0201): `exams` are each course's name and
/// local day, soonest first, none past.
pub fn course_exams(exams: &[(String, i64)], today: i64) -> Told {
    let told = |said: String, lines: Vec<String>| Told { topic: Topic::Exam, said, lines };
    let in_days = |days: i64| match days {
        0 => "today".to_owned(),
        1 => "tomorrow".to_owned(),
        n => format!("in {n} days"),
    };
    match exams {
        [] => told("No exam dates set yet.".to_owned(), Vec::new()),
        [(name, day)] => told(
            format!(
                "The {name} exam is {}, on {}.",
                in_days(day - today),
                crate::butler::date_words(*day)
            ),
            Vec::new(),
        ),
        [(name, day), ..] => told(
            format!("{} exams ahead. {name} is first, {}.", exams.len(), in_days(day - today)),
            course_exam_lines(exams, today),
        ),
    }
}

/// One line for each course's exam ahead: *Physics: Monday 12 January, in
/// 12 days*.
pub fn course_exam_lines(exams: &[(String, i64)], today: i64) -> Vec<String> {
    exams
        .iter()
        .map(|(name, day)| {
            let when = match day - today {
                0 => "today".to_owned(),
                1 => "tomorrow".to_owned(),
                n => format!("in {n} days"),
            };
            format!("{name}: {}, {when}", crate::butler::date_words(*day))
        })
        .collect()
}

/// Who is waiting on a reply (ADR-0194): `rows` are Today's *Get back to*
/// group, the longest waiting first.
pub fn replies(rows: &[crate::get_back::Row]) -> Told {
    let told = |said: String, lines: Vec<String>| Told { topic: Topic::Replies, said, lines };
    match rows {
        [] => told("Nobody is waiting on a reply from you.".to_owned(), Vec::new()),
        [one] => {
            told(format!("{} is waiting on a reply. {}.", one.person, one.wrote), Vec::new())
        }
        [first, ..] => told(
            format!(
                "{} people are waiting on a reply. {} has waited longest.",
                rows.len(),
                first.person
            ),
            rows.iter()
                .take(MOST_LINES)
                .map(|r| format!("{} · {} · {}", r.person, r.when, r.said))
                .collect(),
        ),
    }
}

/// One thing someone owes the reader, as Ask lists it (ADR-0202).
pub struct Owed {
    /// Who owes it.
    pub person: String,
    /// The task's title: the question its day asks.
    pub title: String,
    /// When it is due from them, if a day was said.
    pub due: Option<Timestamp>,
}

/// What the reader is waiting on from others (ADR-0202): `owed` soonest
/// due first, those with no day last.
pub fn owed(owed: &[Owed], now: Now, utc_offset_minutes: i16) -> Told {
    let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
    let when = |due: Option<Timestamp>| -> String {
        let Some(due) = due else { return "No day said".to_owned() };
        let day = crate::butler::local_day(due, utc_offset_minutes);
        let at = crate::life::due_minute(due, utc_offset_minutes).map(clock);
        let named = match day - today {
            0 => "today".to_owned(),
            1 => "tomorrow".to_owned(),
            _ => crate::butler::date_words(day),
        };
        match (day < today, at) {
            (true, _) => format!("Was due {named}"),
            (false, Some(at)) => format!("Due {named}, {at}"),
            (false, None) => format!("Due {named}"),
        }
    };
    let told = |said: String, lines: Vec<String>| Told { topic: Topic::Owed, said, lines };
    match owed {
        [] => told(
            "You're not waiting on anyone. Say \u{201c}Arjun owes me the deck by \
             Thursday\u{201d} and I'll ask you on the day."
                .to_owned(),
            Vec::new(),
        ),
        [one] => told(
            format!("You're waiting on {}. {}.", one.person, when(one.due)),
            vec![one.title.clone()],
        ),
        [first, ..] => {
            let mut people: Vec<&str> = Vec::new();
            for o in owed {
                if !people.contains(&o.person.as_str()) {
                    people.push(&o.person);
                }
            }
            let from = match people.as_slice() {
                [one] => (*one).to_owned(),
                [a, b] => format!("{a} and {b}"),
                [a, b, c] => format!("{a}, {b} and {c}"),
                [a, rest @ ..] => format!("{a} and {} others", rest.len()),
                [] => String::new(),
            };
            let soonest = match first.due {
                Some(_) => {
                    format!(" {}'s is first: {}.", first.person, when(first.due).to_lowercase())
                }
                None => String::new(),
            };
            told(
                format!("You're waiting on {} things, from {from}.{soonest}", owed.len()),
                owed.iter()
                    .take(MOST_LINES)
                    .map(|o| format!("{} · {}", o.title, when(o.due)))
                    .collect(),
            )
        }
    }
}

/// The to-do list: how many things, and the first few. `open` is the open
/// tasks' titles, soonest first.
pub fn list(open: &[String]) -> Told {
    let said = match open {
        [] => "Nothing in To do.".to_owned(),
        [one] => format!("One thing in To do: {one}."),
        [first, ..] => format!("{} things in To do. First: {first}.", open.len()),
    };
    let lines = if open.len() > 1 {
        open.iter().take(MOST_LINES).cloned().collect()
    } else {
        Vec::new()
    };
    Told { topic: Topic::List, said, lines }
}

/// Practice this week: one skill when the words name it, or all of them.
pub fn practice(practice: &Practice, words: &[String]) -> Told {
    if practice.skills.is_empty() {
        return Told {
            topic: Topic::Practice,
            said: "No skill is set up yet. Add one on Path and its hours are counted."
                .to_owned(),
            lines: Vec::new(),
        };
    }
    if let Some(skill) = practice.skills.iter().find(|s| named(&s.name, words)) {
        let said = if skill.week_minutes == 0 {
            format!("No {} yet this week. {} in all.", skill.name, span(skill.minutes))
        } else {
            format!(
                "{}: {} this week over {}, {} in all.",
                skill.name,
                span(skill.week_minutes),
                days(skill.week_days),
                span(skill.minutes),
            )
        };
        return Told { topic: Topic::Practice, said, lines: Vec::new() };
    }
    let said = if practice.week_minutes == 0 {
        "No practice yet this week.".to_owned()
    } else {
        format!("{} of practice this week.", span(practice.week_minutes))
    };
    let lines = practice
        .skills
        .iter()
        .take(MOST_LINES)
        .map(|s| format!("{} · {} this week", s.name, span(s.week_minutes)))
        .collect();
    Told { topic: Topic::Practice, said, lines }
}

/// The reader's goals this week (ADR-0167): how many, and each in its own
/// sentence, with the check-in when a different size fits.
pub fn goals(goals: &[crate::goals::Standing]) -> Told {
    let said = match goals {
        [] => "No goals yet. Set one on Path and each week is counted for you.".to_owned(),
        [one] => one.said.clone(),
        many => {
            let met = many.iter().filter(|g| g.done >= g.per_week).count();
            match met {
                0 => format!("{} goals this week. None met yet.", many.len()),
                n if n == many.len() => format!("{} goals this week, all met.", many.len()),
                n => format!("{} goals this week, {n} met.", many.len()),
            }
        }
    };
    let mut lines: Vec<String> = Vec::new();
    for goal in goals {
        if goals.len() > 1 {
            lines.push(goal.said.clone());
        }
        if let Some(check) = &goal.check_in {
            lines.push(check.clone());
        }
    }
    lines.truncate(MOST_LINES);
    Told { topic: Topic::Goals, said, lines }
}

/// Food and water (ADR-0171): today in a sentence, the week under it.
pub fn health(today: &crate::health::Today, week: &crate::health::Week) -> Told {
    let mut lines = week.lines.clone();
    lines.truncate(MOST_LINES);
    Told { topic: Topic::Health, said: today.said.clone(), lines }
}

/// How a month went (ADR-0170): the letter's opening and its facts.
pub fn month(letter: &crate::letter::Letter) -> Told {
    let mut lines = letter.lines.clone();
    lines.truncate(MOST_LINES);
    Told { topic: Topic::Month, said: letter.opening.clone(), lines }
}

/// What can wait today (ADR-0169), from the plan's own list.
pub fn wait(plan: &Plan) -> Told {
    let said =
        plan.can_wait_said().unwrap_or_else(|| "Nothing needs to wait. Today fits.".to_owned());
    let mut lines: Vec<String> =
        plan.can_wait.iter().map(|w| format!("{}: {}.", w.title, w.why)).collect();
    lines.truncate(MOST_LINES);
    Told { topic: Topic::Wait, said, lines }
}

/// What the reader spent this week (ADR-0168).
pub fn money(week: &crate::money::Week) -> Told {
    let mut lines = week.lines.clone();
    lines.truncate(MOST_LINES);
    Told { topic: Topic::Money, said: week.said.clone(), lines }
}

/// Cards to review, from the plan's own review block.
pub fn review(plan: &Plan) -> Told {
    let said = match plan.blocks.iter().find(|b| b.kind == BlockKind::Review) {
        Some(block) => {
            let why = block.why.trim();
            if why.is_empty() {
                format!("There are cards to review: about {}.", span(u64::from(block.minutes)))
            } else {
                format!("{} About {}.", sentence(why), span(u64::from(block.minutes)))
            }
        }
        None => "Nothing to review right now.".to_owned(),
    };
    Told { topic: Topic::Review, said, lines: Vec::new() }
}

/// Whether a question's words name `name`: any word of the name of three
/// letters or more is among them.
pub(crate) fn named(name: &str, words: &[String]) -> bool {
    words_of(name).iter().any(|part| part.len() >= 3 && words.contains(part))
}

/// Names in a row, as they are said: `A`, `A and B`, `A, B and C`.
pub(crate) fn listed(names: &[String]) -> String {
    match names {
        [] => String::new(),
        [one] => one.clone(),
        [init @ .., last] => format!("{} and {last}", init.join(", ")),
    }
}

fn days(count: u32) -> String {
    if count == 1 {
        "1 day".to_owned()
    } else {
        format!("{count} days")
    }
}

/// A line with a capital at the front and a full stop at the end.
fn sentence(line: &str) -> String {
    let mut chars = line.chars();
    let mut out: String = match chars.next() {
        Some(first) => first.to_uppercase().chain(chars).collect(),
        None => String::new(),
    };
    if !out.ends_with(['.', '!', '?']) {
        out.push('.');
    }
    out
}

fn short_day(weekday: usize) -> &'static str {
    ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][weekday % 7]
}

#[cfg(test)]
mod tests {
    use super::*;

    fn topic(question: &str) -> Option<Topic> {
        read(question).map(|asked| asked.topic)
    }

    #[test]
    fn questions_about_the_day_are_told_apart() {
        for (question, expected) in [
            ("What's next?", Topic::Next),
            ("what should I do now", Topic::Next),
            ("next", Topic::Next),
            ("What do I have today?", Topic::Today),
            ("how's my day", Topic::Today),
            ("What's on tomorrow?", Topic::Day),
            ("friday", Topic::Day),
            ("What does this week look like?", Topic::Week),
            ("What is due today?", Topic::Due),
            ("any deadlines?", Topic::Due),
            ("Am I free at 5?", Topic::Free),
            ("when am I free", Topic::Free),
            ("When is my next class?", Topic::Classes),
            ("do I have class tomorrow", Topic::Classes),
            ("How is my attendance?", Topic::Attendance),
            ("how many classes can I miss in physics", Topic::Attendance),
            ("can I bunk chemistry", Topic::Attendance),
            ("how are my marks", Topic::Marks),
            ("what do I need in the end sem for physics", Topic::Marks),
            ("what did I score in the physics midsem", Topic::Marks),
            ("whats my sgpa", Topic::Marks),
            ("cgpa", Topic::Marks),
            ("what marks do I need for my target in physics", Topic::Marks),
            ("how much did i score in maths", Topic::Marks),
            ("how many days to my exam", Topic::Exam),
            ("when is my gmat", Topic::Exam),
            ("am I ready for CAT", Topic::Exam),
            ("exam", Topic::Exam),
            ("who do I need to get back to", Topic::Replies),
            ("anyone waiting on me", Topic::Replies),
            ("who do I owe a reply", Topic::Replies),
            ("how many replies do I owe", Topic::Replies),
            ("replies", Topic::Replies),
            ("What's on my list?", Topic::List),
            ("what's on my timetable tomorrow", Topic::Day),
            ("what's on my timetable today", Topic::Today),
            ("timetable", Topic::Week),
            ("what's in to do", Topic::List),
            ("whats on to do?", Topic::List),
            ("what should I work on to do well tomorrow", Topic::Day),
            ("to do", Topic::List),
            ("what is on your list", Topic::List),
            ("what do I have to do today", Topic::Today),
            ("how much did I practise guitar", Topic::Practice),
            ("how are my goals going", Topic::Goals),
            ("goals", Topic::Goals),
            ("how much did i spend this week", Topic::Money),
            ("whats my budget", Topic::Money),
            ("spending", Topic::Money),
            ("what can wait", Topic::Wait),
            ("how was last month", Topic::Month),
            ("how is this month going", Topic::Month),
            ("my letter", Topic::Month),
            ("how much water did i drink today", Topic::Health),
            ("did i eat breakfast", Topic::Health),
            ("i have too much to do today", Topic::Wait),
            ("anything to review?", Topic::Review),
            ("how many cards", Topic::Review),
        ] {
            assert_eq!(topic(question), Some(expected), "{question}");
        }
    }

    #[test]
    fn the_exam_says_what_goes_cold_without_review_and_never_forecasts() {
        let outlook = crate::session::Outlook {
            holding: 120,
            at_risk: 18,
            cold: 4,
            untouched: 300,
            ..crate::session::Outlook::default()
        };
        let told = exam("CAT", true, Some(42), &outlook);
        assert_eq!(
            told.said,
            "The CAT is in 42 days. Without another review, 18 concepts you hold now go cold by \
             then."
        );
        assert_eq!(
            told.lines,
            vec![
                "Held on the day: 120",
                "Cold by then without review: 18",
                "Cold already: 4",
                "Not started: 300",
            ]
        );
        let safe =
            crate::session::Outlook { holding: 40, ..crate::session::Outlook::default() };
        assert_eq!(
            exam("", true, Some(0), &safe).said,
            "Your exam is today. Everything you hold now still holds on the day."
        );
        // No percent, no "you will be ready": only what is held already.
        assert!(!told.said.contains('%') && !told.said.contains("ready"));
    }

    #[test]
    fn what_the_reader_waits_on_from_others_is_asked_apart_from_replies() {
        for question in [
            "What am I waiting on?",
            "what am i waiting for",
            "who owes me",
            "Who owes me money?",
            "anything I'm waiting on",
            "who am I waiting on",
            "what's owed to me",
            "waiting on",
        ] {
            assert_eq!(topic(question), Some(Topic::Owed), "{question}");
        }
        for (question, asked) in [
            ("who is waiting on me", Some(Topic::Replies)),
            ("anyone waiting for me", Some(Topic::Replies)),
            ("who do I owe a reply", Some(Topic::Replies)),
            ("waiting on Priya for the numbers by Friday", None),
            ("Arjun will send the deck on Monday", None),
            ("Arjun owes me the deck by Thursday", None),
        ] {
            assert_eq!(topic(question), asked, "{question}");
        }
        assert_eq!(Topic::Owed.word(), "owed");
        assert_eq!(Topic::Owed.door(), "list");
    }

    #[test]
    fn what_is_owed_is_said_soonest_first_with_who_owes_it() {
        let offset = 330;
        let today = 20_000;
        let instant = |day: i64, minute: i64| {
            Timestamp::from_millis((day * 1_440 + minute - i64::from(offset)) * 60_000)
        };
        let now = Now::at(instant(today, 10 * 60));
        let none = owed(&[], now, offset);
        assert!(none.said.starts_with("You're not waiting on anyone."));
        let deck = Owed {
            person: "Arjun".into(),
            title: "Did Arjun send the deck?".into(),
            due: Some(instant(today + 1, 1_439)),
        };
        let one = owed(std::slice::from_ref(&deck), now, offset);
        assert_eq!(one.said, "You're waiting on Arjun. Due tomorrow.");
        assert_eq!(one.lines, vec!["Did Arjun send the deck?"]);
        let numbers = Owed {
            person: "Priya".into(),
            title: "Did Priya send the numbers?".into(),
            due: Some(instant(today, 17 * 60)),
        };
        let fee =
            Owed { person: "Rahul".into(), title: "Did Rahul pay you back?".into(), due: None };
        let many = owed(&[numbers, deck, fee], now, offset);
        assert_eq!(
            many.said,
            "You're waiting on 3 things, from Priya, Arjun and Rahul. Priya's is first: due \
             today, 5:00 pm."
        );
        assert_eq!(
            many.lines,
            vec![
                "Did Priya send the numbers? · Due today, 5:00 pm",
                "Did Arjun send the deck? · Due tomorrow",
                "Did Rahul pay you back? · No day said",
            ]
        );
        assert_eq!(many.topic, Topic::Owed);
    }

    #[test]
    fn what_was_kept_and_what_is_to_be_done_are_left_alone() {
        for question in [
            "What did I keep about interviews?",
            "what did I save today",
            "show my notes on ratios",
            "Remind me to revise for an hour at 7 pm",
            "Email my professor that I'll miss class tomorrow",
            "add milk to my list",
            "Explain compound interest",
            "what is a pointer",
            "what is a z score",
            "gmat",
            "get back to Aman tomorrow",
            "I need to review the PR tomorrow",
            "promised to review Kabir's PR tomorrow",
            "help me write a cover letter",
            "ratios",
            "",
            "what is the difference between a mean and a median and when should I use each of them in an exam",
        ] {
            assert_eq!(topic(question), None, "{question}");
        }
    }

    #[test]
    fn the_day_and_the_time_a_question_names_are_read() {
        assert_eq!(read("do I have class tomorrow").unwrap().which, Some(Which::Tomorrow));
        assert_eq!(read("what's on friday").unwrap().which, Some(Which::Weekday(4)));
        assert_eq!(read("classes today?").unwrap().which, Some(Which::Today));
        assert_eq!(read("am I free at 5").unwrap().time, Some((300, false)));
        assert_eq!(read("am I free at 5:30 pm").unwrap().time, Some((17 * 60 + 30, true)));
        assert_eq!(read("am I free at 7am").unwrap().time, Some((420, true)));
        assert_eq!(read("is 17:15 free").unwrap().time, Some((17 * 60 + 15, true)));
        assert_eq!(read("when am I free").unwrap().time, None);
        // A number that is not a time is not one.
        assert_eq!(read("how many classes can I miss in physics 2").unwrap().time, None);
    }

    const DAY: i64 = 20_000;

    fn at(minute: i64) -> Timestamp {
        Timestamp::from_millis(DAY * 86_400_000 + minute * 60_000)
    }

    fn block(kind: BlockKind, start: i64, minutes: u32, title: &str) -> Block {
        Block {
            kind,
            starts: at(start),
            minutes,
            title: title.to_owned(),
            why: String::new(),
            task: None,
            concept: None,
            chosen: false,
            skill: None,
            course: None,
        }
    }

    fn plan(blocks: Vec<Block>) -> Plan {
        Plan {
            blocks,
            said: None,
            nudges: Vec::new(),
            minutes: 0,
            quiet: false,
            focus: false,
            quiet_from: None,
            from_notes: Vec::new(),
            wake: 7 * 60,
            bed: 23 * 60,
            can_wait: Vec::new(),
            rule_said: None,
            said_from: Vec::new(),
            next_from: Vec::new(),
            free: Vec::new(),
            earlier: Vec::new(),
            due_today: Vec::new(),
            due_soon: Vec::new(),
            work_hours: Vec::new(),
            off: false,
            get_back_to: Vec::new(),
            sections: Vec::new(),
        }
    }

    fn a_day() -> Plan {
        plan(vec![
            block(BlockKind::Class, 10 * 60, 60, "Physics"),
            block(BlockKind::Break, 11 * 60, 15, "Break"),
            block(BlockKind::Review, 11 * 60 + 15, 5, "Review"),
            block(BlockKind::Class, 14 * 60, 60, "Chemistry"),
            block(BlockKind::Exercise, 17 * 60 + 30, 45, "Gym"),
        ])
    }

    #[test]
    fn next_says_what_is_on_now_and_what_follows() {
        let told = next(&a_day(), Now::at(at(10 * 60 + 20)), 0);
        assert_eq!(told.said, "Physics until 11:00 am, then Review at 11:15 am.");
        assert_eq!(told.lines.len(), 3);
        assert_eq!(told.lines[0], "11:15 am · Review · 5 min");

        // Between things: only what is next. A break is not a thing.
        let told = next(&a_day(), Now::at(at(11 * 60 + 5)), 0);
        assert_eq!(told.said, "Next is Review at 11:15 am, for 5 min.");

        let told = next(&a_day(), Now::at(at(17 * 60 + 40)), 0);
        assert_eq!(told.said, "Gym until 6:15 pm. Nothing after that today.");

        let told = next(&a_day(), Now::at(at(20 * 60)), 0);
        assert_eq!(told.said, "Nothing is planned for the rest of today.");
        assert!(told.lines.is_empty());
    }

    #[test]
    fn a_calendars_busy_time_is_never_given_a_name() {
        let day = plan(vec![block(BlockKind::Busy, 9 * 60, 60, "")]);
        let told = next(&day, Now::at(at(8 * 60)), 0);
        assert_eq!(told.said, "Next is Something in your calendar at 9:00 am, for 1 h.");
    }

    #[test]
    fn free_time_is_the_gaps_between_what_is_planned() {
        let told = free(&a_day(), Now::at(at(9 * 60)), 0, None);
        assert_eq!(told.said, "You're free now until 10:00 am: 1 h.");
        // 11:00-11:15 is under half an hour and is not offered.
        assert_eq!(told.lines[0], "11:20 am to 2:00 pm · 2 h 40 min");
        assert_eq!(told.lines[1], "3:00 pm to 5:30 pm · 2 h 30 min");
        assert_eq!(told.lines[2], "6:15 pm to 11:00 pm · 4 h 45 min");

        let told = free(&a_day(), Now::at(at(10 * 60 + 30)), 0, None);
        assert_eq!(told.said, "You're free from 11:20 am to 2:00 pm: 2 h 40 min.");
    }

    #[test]
    fn a_time_asked_about_is_free_or_names_what_is_in_it() {
        let now = Now::at(at(9 * 60));
        // "at 2": two in the morning has gone, so the afternoon is meant.
        let told = free(&a_day(), now, 0, Some((2 * 60, false)));
        assert_eq!(told.said, "No. Chemistry runs until 3:00 pm.");
        // "at 10": ten this morning is still ahead.
        let told = free(&a_day(), now, 0, Some((10 * 60, false)));
        assert_eq!(told.said, "No. Physics runs until 11:00 am.");
        let told = free(&a_day(), now, 0, Some((16 * 60, true)));
        assert_eq!(told.said, "Yes, 4:00 pm is free. Gym starts at 5:30 pm.");
        let told = free(&a_day(), now, 0, Some((21 * 60, true)));
        assert_eq!(told.said, "Yes, 9:00 pm is free, and so is the rest of the day.");
    }

    fn class(in_days: i64, weekday: usize, start: i64, name: &str) -> Class {
        Class { in_days, weekday, start, name: name.to_owned() }
    }

    #[test]
    fn the_next_class_is_the_first_still_ahead() {
        let week = vec![
            class(0, 2, 10 * 60, "Physics"),
            class(0, 2, 14 * 60, "Chemistry"),
            class(2, 4, 9 * 60, "Maths"),
        ];
        let told = classes(&week, true, None, 2, 11 * 60);
        assert_eq!(told.said, "Your next class is Chemistry at 2:00 pm today.");
        assert_eq!(told.lines, vec!["Fri 9:00 am · Maths".to_owned()]);

        let told = classes(&week, true, None, 2, 15 * 60);
        assert_eq!(told.said, "Your next class is Maths at 9:00 am on Friday.");

        let told = classes(&week, true, Some(Which::Today), 2, 15 * 60);
        assert_eq!(told.said, "2 classes today. The first is Physics at 10:00 am.");
        let told = classes(&week, true, Some(Which::Tomorrow), 2, 0);
        assert_eq!(told.said, "No classes tomorrow.");
        let told = classes(&week, true, Some(Which::Weekday(4)), 2, 0);
        assert_eq!(told.said, "One class on Friday: Maths at 9:00 am.");

        let told = classes(&[], false, None, 2, 0);
        assert!(told.said.starts_with("No classes are set up yet."));
    }

    #[test]
    fn the_list_is_counted_and_its_first_thing_named() {
        assert_eq!(list(&[]).said, "Nothing in To do.");
        assert_eq!(list(&["Pay the fee".to_owned()]).said, "One thing in To do: Pay the fee.");
        let told = list(&["Pay the fee".to_owned(), "Lab report".to_owned()]);
        assert_eq!(told.said, "2 things in To do. First: Pay the fee.");
        assert_eq!(told.lines.len(), 2);
    }

    #[test]
    fn spans_and_lists_read_as_they_are_said() {
        assert_eq!(span(45), "45 min");
        assert_eq!(span(60), "1 h");
        assert_eq!(span(95), "1 h 35 min");
        assert_eq!(listed(&["A".to_owned()]), "A");
        assert_eq!(listed(&["A".to_owned(), "B".to_owned()]), "A and B");
        assert_eq!(listed(&["A".to_owned(), "B".to_owned(), "C".to_owned()]), "A, B and C");
        assert_eq!(sentence("10 cards due"), "10 cards due.");
    }

    #[test]
    fn review_reads_the_plans_own_block() {
        assert_eq!(review(&plan(Vec::new())).said, "Nothing to review right now.");
        let mut with = a_day();
        with.blocks[2].why = "10 cards due".to_owned();
        assert_eq!(review(&with).said, "10 cards due. About 5 min.");
    }

    #[test]
    fn asked_if_free_during_work_says_at_work() {
        let mut day = a_day();
        day.work_hours = vec![crate::day::WorkStretch {
            starts: at(9 * 60),
            ends: at(13 * 60),
            said: String::new(),
        }];
        let now = Now::at(at(8 * 60));
        // A class inside work is still what is said about its time.
        let asked = |minute: i64| free(&day, now, 0, Some((minute, true))).said;
        assert_eq!(asked(10 * 60 + 30), "No. Physics runs until 11:00 am.");
        assert_eq!(asked(12 * 60), "No, you're at work until 1:00 pm.");
        assert_eq!(asked(8 * 60 + 30), "Yes, 8:30 am is free. Work starts at 9:00 am.");
        // No gap is ever offered inside work.
        let told = free(&day, now, 0, None);
        assert_eq!(told.said, "You're free now until 9:00 am: 1 h.");
        assert_eq!(told.lines[0], "1:00 pm to 2:00 pm · 1 h");
        assert_eq!(
            next(&day, Now::at(at(12 * 60)), 0).said,
            "At work until 1:00 pm, then Chemistry at 2:00 pm."
        );
        assert_eq!(
            next(&day, Now::at(at(9 * 60 + 30)), 0).said,
            "At work until 1:00 pm. Next is Physics at 10:00 am."
        );
    }
}
