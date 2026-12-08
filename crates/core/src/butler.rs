//! What Ward says, and when it may (ADR-0138).
//!
//! Queries over the day plan (ADR-0103) and the `Butler` fold: the greeting,
//! the morning brief, the evening look-back, You's one line, and the limit
//! that decides which nudges are sent. Each takes the clock as an argument
//! (I-4); nothing here is kept.
//!
//! # What this will not do
//!
//! Count what was done, keep a streak of mornings, average a mood, or send a
//! nudge of a kind the reader stopped answering. Every number below is named
//! in ADR-0138, to be measured against real readers rather than defended.

use crate::day::{Block, BlockKind, Nudge, Plan};
use crate::ids::TaskId;
use crate::op::{NudgeKind, Tone, Weekday};
use crate::projection::butler::Butler;
use crate::time::{Now, Timestamp};

const MINUTE: i64 = 60_000;
const DAY_MS: i64 = 86_400_000;

/// A kind is paused after this many of it in a row went unopened.
pub const PAUSE_AFTER: usize = 5;

/// The helpful nudges counted when deciding how many a day may hold.
pub const HELPFUL_WINDOW: usize = 5;

/// Helpful nudges a day, to start with, and while few are opened.
pub const HELPFUL_START: usize = 1;

/// Opened, of the last [`HELPFUL_WINDOW`], for a second helpful nudge a day.
pub const OPENED_FOR_TWO: usize = 3;

/// Opened, of the last [`HELPFUL_WINDOW`], for a third.
pub const OPENED_FOR_THREE: usize = 4;

/// When a fading nudge is sent, local minutes past midnight: early evening,
/// the hour a day with nothing reviewed in it is still worth saving.
pub const FADING_AT: i64 = 18 * 60;

/// Lines in a morning brief, at most. A brief is read on a lock screen.
pub const BRIEF_LINES: usize = 4;

/// A dated thing this many days ahead is still worth the brief.
pub const SOON_DAYS: i64 = 7;

/// What a look-back names by title, at most, before it says "and others".
const NAMED: usize = 3;

/// What the week names of each kind, at most, before it says "and others"
/// (ADR-0131).
pub const WEEK_NAMED: usize = 5;

/// Days of use before the week is offered, once: two weeks is enough to
/// have a week worth looking back on twice.
pub const WEEK_OFFER_DAYS: usize = 14;

/// When the week speaks with neither Ward's evening nor a routine to say
/// when: early evening, as [`FADING_AT`].
pub const WEEK_AT: i64 = 18 * 60;

const WEEKDAYS: [&str; 7] =
    ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];

pub(crate) const MONTHS: [&str; 12] = [
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December",
];

/// The local day number of an instant.
pub fn local_day(instant: Timestamp, utc_offset_minutes: i16) -> i64 {
    (instant.as_millis() + i64::from(utc_offset_minutes) * MINUTE).div_euclid(DAY_MS)
}

/// The instant a local minute of a local day begins.
pub fn local_instant(day: i64, minute: i64, utc_offset_minutes: i16) -> Timestamp {
    Timestamp::from_millis(
        day * DAY_MS + minute * MINUTE - i64::from(utc_offset_minutes) * MINUTE,
    )
}

/// The local minute past midnight of an instant.
fn local_minute(instant: Timestamp, utc_offset_minutes: i16) -> i64 {
    (instant.as_millis() + i64::from(utc_offset_minutes) * MINUTE).rem_euclid(DAY_MS) / MINUTE
}

/// A day in words: `Saturday 25 October`. No year: a reader knows which.
pub fn date_words(day: i64) -> String {
    let (_, month, date) = crate::dates::civil_of(day);
    // 1 Jan 1970 was a Thursday.
    let weekday = WEEKDAYS[(day + 3).rem_euclid(7) as usize];
    format!("{weekday} {date} {}", MONTHS[(month - 1) as usize])
}

/// The top of You and of the brief.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Greeting {
    /// `morning`, `afternoon` or `evening`: which part of the day it is on the
    /// reader's clock, so a surface can offer the look-back in the evening
    /// without reading a clock of its own.
    pub part: &'static str,
    /// `Good morning`, `Good afternoon` or `Good evening`.
    pub hello: String,
    /// `Saturday 25 October`.
    pub date: String,
}

/// The greeting for this moment, on the reader's clock.
pub fn greeting(now: Now, utc_offset_minutes: i16) -> Greeting {
    let minute = local_minute(now.instant(), utc_offset_minutes);
    let (part, hello) = match minute {
        m if (5 * 60..12 * 60).contains(&m) => ("morning", "Good morning"),
        m if (12 * 60..17 * 60).contains(&m) => ("afternoon", "Good afternoon"),
        _ => ("evening", "Good evening"),
    };
    Greeting {
        part,
        hello: hello.to_owned(),
        date: date_words(local_day(now.instant(), utc_offset_minutes)),
    }
}

/// One line of a brief, and why it is there. The reason is the core's: every
/// suggestion can say why (the owner, 21 Oct 2026).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Line {
    /// What to do or know.
    pub said: String,
    /// Why.
    pub why: String,
}

/// The soonest dated thing, as the brief and You name it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Soon {
    /// What it is: `GMAT info session`.
    pub title: String,
    /// When, in the words it was written in: `Fri 24 Oct, 6 pm`.
    pub said: String,
    /// The title of the note it was found in, when it has one.
    pub note: Option<String>,
}

/// The morning brief.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Morning {
    /// The greeting and the date.
    pub greeting: Greeting,
    /// The day's sentence, leading with why the day changed when it did.
    pub said: Option<String>,
    /// Up to [`BRIEF_LINES`] lines, each with its reason.
    pub lines: Vec<Line>,
}

impl Morning {
    /// Whether there is nothing to say. An empty brief is not sent.
    pub fn is_empty(&self) -> bool {
        self.said.is_none() && self.lines.is_empty()
    }

    /// The notification's body: the greeting, the day's sentence, and the
    /// soonest dated thing when there is one.
    pub fn body(&self) -> String {
        let mut parts: Vec<String> = vec![format!("{}.", self.greeting.hello)];
        if let Some(said) = &self.said {
            parts.push(said.clone());
        } else if let Some(first) = self.lines.first() {
            parts.push(format!("{}.", first.said));
        }
        parts.join(" ")
    }
}

/// The brief for a planned day.
pub fn morning(plan: &Plan, soon: Option<&Soon>, greeting: Greeting) -> Morning {
    let mut lines: Vec<Line> = plan
        .blocks
        .iter()
        .filter_map(line_of)
        .take(BRIEF_LINES - usize::from(soon.is_some()))
        .collect();
    if let Some(soon) = soon {
        lines.push(Line {
            said: format!("{}, {}", soon.title, soon.said),
            why: match &soon.note {
                Some(title) => format!("In your note \u{201c}{title}\u{201d}"),
                None => "In one of your notes".to_owned(),
            },
        });
    }
    Morning { greeting, said: plan.said.clone(), lines }
}

fn line_of(block: &Block) -> Option<Line> {
    let said = match block.kind {
        BlockKind::Review => format!("Review, about {} minutes", block.minutes),
        BlockKind::Learn => format!("Learn {}", block.title),
        BlockKind::Rest => "Away from the screen first".to_owned(),
        BlockKind::Task => block.title.clone(),
        BlockKind::Class | BlockKind::Exercise => block.title.clone(),
        BlockKind::Practice => format!("Practise {}", block.title),
        BlockKind::Revise => block.title.clone(),
        BlockKind::Break | BlockKind::Busy => return None,
    };
    Some(Line { said, why: block.why.clone() })
}

/// The evening look-back.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct LookBack {
    /// The greeting and the date.
    pub greeting: Greeting,
    /// What was ticked done today, by title.
    pub done: Vec<String>,
    /// The concepts reviewed today, by name, at most three.
    pub reviewed: Vec<String>,
    /// Whether more were reviewed than are named.
    pub reviewed_more: bool,
    /// What was meant for today and moves to tomorrow.
    pub moves: Vec<(TaskId, String)>,
    /// Whether to ask how the day felt: not when it was already answered.
    pub ask_mood: bool,
    /// One sentence for the top of the look-back.
    pub said: String,
}

/// What a look-back is made from.
pub struct Evening {
    /// Titles of what was ticked done today.
    pub done: Vec<String>,
    /// Names of the concepts reviewed today, in order, each once.
    pub reviewed: Vec<String>,
    /// What was meant for today and is still open.
    pub moves: Vec<(TaskId, String)>,
    /// Whether the mood was noted today already.
    pub mood_noted: bool,
    /// The reader's tone.
    pub tone: Tone,
    /// The greeting.
    pub greeting: Greeting,
}

/// The look-back, from what today held.
pub fn look_back(day: Evening) -> LookBack {
    let reviewed_more = day.reviewed.len() > NAMED;
    let reviewed: Vec<String> = day.reviewed.into_iter().take(NAMED).collect();
    let did_something = !day.done.is_empty() || !reviewed.is_empty();
    let said = match (did_something, day.moves.is_empty(), day.tone) {
        (false, true, _) => "A quiet day. Nothing was due.".to_owned(),
        (false, false, Tone::Warm) => {
            "Today got away from you. It happens - tomorrow has room.".to_owned()
        }
        (false, false, Tone::Roast) => "Today was a write-off. Tomorrow isn't yet.".to_owned(),
        (false, false, Tone::Plain) => {
            "Nothing was done today. It moves to tomorrow.".to_owned()
        }
        (true, true, Tone::Warm) => "A good day's work, and nothing left over.".to_owned(),
        (true, true, _) => "Everything meant for today is done.".to_owned(),
        (true, false, _) => "Here is today, and what moves to tomorrow.".to_owned(),
    };
    LookBack {
        greeting: day.greeting,
        done: day.done,
        reviewed,
        reviewed_more,
        moves: day.moves,
        ask_mood: !day.mood_noted,
        said,
    }
}

/// What the evening notification says. **No counts**: it opens the
/// look-back, which names things; a tally on a lock screen is a score.
pub fn evening_body(tone: Tone) -> String {
    match tone {
        Tone::Plain => "A look back at today, and how it felt.".to_owned(),
        Tone::Warm => "Before you rest: a look back at today, and how it felt.".to_owned(),
        Tone::Roast => "Day's over. See what you got done.".to_owned(),
    }
}

/// What a fading nudge says, about the concept closest to gone.
pub fn fading_body(tone: Tone) -> String {
    match tone {
        Tone::Plain => "Closest to gone. A few minutes now keeps it.".to_owned(),
        Tone::Warm => "This one is slipping. A few minutes now, and it stays.".to_owned(),
        Tone::Roast => {
            "About to forget this. Five minutes, then back to your scrolling.".to_owned()
        }
    }
}

/// You's one line: the soonest dated thing, then what is waiting, in counts
/// that are never zero. **Empty on day one**: the Desk under it already says
/// what gathers there, and a second sentence saying the same is noise.
pub fn you_brief(soon: Option<&Soon>, to_read: usize, to_do: usize) -> String {
    let mut parts: Vec<String> = Vec::new();
    if let Some(soon) = soon {
        parts.push(format!("{}, {}.", soon.title, soon.said));
    }
    let mut waiting: Vec<String> = Vec::new();
    if to_read > 0 {
        waiting.push(if to_read == 1 {
            "1 page to read".to_owned()
        } else {
            format!("{to_read} pages to read")
        });
    }
    if to_do > 0 {
        waiting.push(if to_do == 1 {
            "1 thing to do".to_owned()
        } else {
            format!("{to_do} things to do")
        });
    }
    if !waiting.is_empty() {
        let joined = waiting.join(" and ");
        let mut chars = joined.chars();
        let first =
            chars.next().map(|c| c.to_uppercase().collect::<String>()).unwrap_or_default();
        parts.push(format!("{first}{}.", chars.as_str()));
    }
    parts.join(" ")
}

/// The weekday of a local day, Monday as 0.
pub fn weekday_of(day: i64) -> usize {
    // 1 Jan 1970 was a Thursday.
    (day + 3).rem_euclid(7) as usize
}

/// Which weekday the week is looked back on, Monday as 0 (ADR-0131 section
/// 2): the day after the routine's last day, or Sunday when there is no
/// routine or its last day is Sunday.
pub fn review_weekday(days: &[Weekday]) -> usize {
    match days.iter().max() {
        Some(last) if *last != Weekday::Sun => *last as usize + 1,
        _ => 6,
    }
}

/// The weekday's name: `Sunday`.
pub fn weekday_name(weekday: usize) -> &'static str {
    WEEKDAYS[weekday % 7]
}

/// The week, looked back on (ADR-0131). Every item is a name; nothing here is
/// a number, and nothing is measured against another week.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Week {
    /// One sentence for the top, in the reader's tone.
    pub said: String,
    /// What was saved and the notes begun, by title.
    pub kept: Vec<String>,
    /// Whether more were kept than are named.
    pub kept_more: bool,
    /// Tasks ticked done, by title.
    pub done: Vec<String>,
    /// Whether more were done than are named.
    pub done_more: bool,
    /// Tasks meant for the week that are still open.
    pub open: Vec<(TaskId, String)>,
    /// Whether more are open than are named.
    pub open_more: bool,
    /// The concepts reviewed, by name.
    pub practised: Vec<String>,
    /// Whether more were reviewed than are named.
    pub practised_more: bool,
}

/// What a week is made from, every list oldest first and each name once.
pub struct WeekHeld {
    /// Titles of what was saved and of the notes begun.
    pub kept: Vec<String>,
    /// Titles of the tasks ticked.
    pub done: Vec<String>,
    /// Tasks meant for the week and still open.
    pub open: Vec<(TaskId, String)>,
    /// Names of the concepts reviewed.
    pub practised: Vec<String>,
    /// The reader's tone.
    pub tone: Tone,
}

fn named<T>(mut all: Vec<T>) -> (Vec<T>, bool) {
    let more = all.len() > WEEK_NAMED;
    all.truncate(WEEK_NAMED);
    (all, more)
}

/// The week, from what it held.
pub fn week(held: WeekHeld) -> Week {
    let did_something =
        !held.kept.is_empty() || !held.done.is_empty() || !held.practised.is_empty();
    let said = match (did_something, held.open.is_empty(), held.tone) {
        (false, true, Tone::Warm) => "A quiet week. The next one is yours.".to_owned(),
        (false, true, Tone::Roast) => "A week off, apparently.".to_owned(),
        (false, true, Tone::Plain) => "A quiet week.".to_owned(),
        (false, false, Tone::Warm) => {
            "This week got away from you. What's open is still here.".to_owned()
        }
        (false, false, Tone::Roast) => "This week was a write-off. To do remembers.".to_owned(),
        (false, false, Tone::Plain) => {
            "Nothing was done this week. Here is what is still open.".to_owned()
        }
        (true, true, Tone::Warm) => "A good week, and nothing left over.".to_owned(),
        (true, true, Tone::Roast) => "Not bad. Nothing left hanging.".to_owned(),
        (true, true, Tone::Plain) => "Here is your week.".to_owned(),
        (true, false, Tone::Roast) => {
            "Here's your week. Some of it is still waiting.".to_owned()
        }
        (true, false, _) => "Here is your week, and what is still open.".to_owned(),
    };
    let (kept, kept_more) = named(held.kept);
    let (done, done_more) = named(held.done);
    let (open, open_more) = named(held.open);
    let (practised, practised_more) = named(held.practised);
    Week { said, kept, kept_more, done, done_more, open, open_more, practised, practised_more }
}

/// What the week's notification says. No counts, as the evening's.
pub fn week_body(tone: Tone) -> String {
    match tone {
        Tone::Plain => "A look back at your week.".to_owned(),
        Tone::Warm => "Your week, looked back on. A quiet minute is enough.".to_owned(),
        Tone::Roast => "The week's over. Come and see what happened.".to_owned(),
    }
}

/// The local minute the week speaks at (ADR-0131 section 3): Ward's evening,
/// else the routine's hour, else [`WEEK_AT`] - moved out of quiet hours.
pub fn week_minute(evening: Option<u16>, routine_hour: Option<u8>) -> i64 {
    let minute = evening
        .map(i64::from)
        .or(routine_hour.map(|hour| i64::from(hour) * 60))
        .unwrap_or(WEEK_AT);
    minute.clamp(crate::day::QUIET_UNTIL, crate::day::QUIET_FROM - 1)
}

/// Which nudges the reader's answers allow (ADR-0138 section 4).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Allowance {
    /// Helpful nudges (study, fading) a day may hold.
    pub helpful: usize,
    /// Kinds paused because they went unopened, in kind order.
    pub paused: Vec<NudgeKind>,
}

impl Allowance {
    /// Whether this kind may be sent at all.
    pub fn allows(&self, kind: NudgeKind) -> bool {
        kind == NudgeKind::Task || !self.paused.contains(&kind)
    }
}

/// The allowance, counted from what was heard.
pub fn allowance(butler: &Butler) -> Allowance {
    let paused: Vec<NudgeKind> = [
        NudgeKind::Morning,
        NudgeKind::Evening,
        NudgeKind::Study,
        NudgeKind::Fading,
        NudgeKind::Week,
    ]
    .into_iter()
    .filter(|kind| {
        let heard = butler.heard_of(*kind);
        heard.len() >= PAUSE_AFTER && heard.iter().rev().take(PAUSE_AFTER).all(|h| !h.opened)
    })
    .collect();

    let helpful = butler.heard_helpful();
    let recent: Vec<_> = helpful.iter().rev().take(HELPFUL_WINDOW).collect();
    let opened = recent.iter().filter(|h| h.opened).count();
    let helpful = if recent.len() < HELPFUL_WINDOW {
        HELPFUL_START
    } else if opened >= OPENED_FOR_THREE {
        3
    } else if opened >= OPENED_FOR_TWO {
        2
    } else {
        HELPFUL_START
    };
    Allowance { helpful, paused }
}

/// The nudges the allowance lets through, in time order: paused kinds go,
/// and each local day keeps only its first `helpful` helpful ones. A time the
/// reader chose is never cut.
pub fn limit(
    mut nudges: Vec<Nudge>,
    allowance: &Allowance,
    utc_offset_minutes: i16,
) -> Vec<Nudge> {
    nudges.sort_by_key(|nudge| nudge.at);
    let mut kept: Vec<Nudge> = Vec::new();
    for nudge in nudges {
        if !allowance.allows(nudge.kind) {
            continue;
        }
        if matches!(nudge.kind, NudgeKind::Study | NudgeKind::Fading) {
            let day = local_day(nudge.at, utc_offset_minutes);
            let that_day = kept
                .iter()
                .filter(|n| matches!(n.kind, NudgeKind::Study | NudgeKind::Fading))
                .filter(|n| local_day(n.at, utc_offset_minutes) == day)
                .count();
            if that_day >= allowance.helpful {
                continue;
            }
        }
        kept.push(nudge);
    }
    kept
}

/// Where a fading nudge goes today: [`FADING_AT`], or the end of a block
/// that covers it; `None` when that is past, or in quiet hours.
pub fn fading_at(plan: &Plan, now: Now, utc_offset_minutes: i16) -> Option<Timestamp> {
    let day = local_day(now.instant(), utc_offset_minutes);
    let mut at = local_instant(day, FADING_AT, utc_offset_minutes).as_millis();
    for block in &plan.blocks {
        let starts = block.starts.as_millis();
        let ends = starts + i64::from(block.minutes) * MINUTE;
        if starts <= at && at < ends {
            at = ends;
        }
    }
    let quiet = local_instant(day, crate::day::QUIET_FROM, utc_offset_minutes).as_millis();
    (at > now.instant().as_millis() && at < quiet).then(|| Timestamp::from_millis(at))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{OpKind, PendingOp};
    use crate::projection::Projection;

    /// Wednesday 22 October 2026, midnight UTC.
    const WEDNESDAY: i64 = 20_383;

    fn nudge(kind: NudgeKind, at_minute: i64) -> Nudge {
        Nudge {
            kind,
            at: local_instant(WEDNESDAY, at_minute, 0),
            title: String::new(),
            said: String::new(),
            task: None,
            exact: false,
            later: None,
            course: None,
            minutes: None,
        }
    }

    fn heard(butler: &mut Butler, n: u64, kind: NudgeKind, opened: bool) {
        let at = Timestamp::from_millis(1_000 + n as i64);
        butler.apply(
            &PendingOp::new(
                OpId::new(format!("op-{n}")),
                at,
                OpKind::NudgeHeard { kind, sent: at, opened },
            )
            .commit(Seq::new(n)),
        );
    }

    #[test]
    fn the_day_reads_as_a_person_says_it() {
        assert_eq!(date_words(WEDNESDAY), "Wednesday 22 October");
        assert_eq!(date_words(0), "Thursday 1 January");
    }

    #[test]
    fn the_greeting_follows_the_readers_clock_not_the_servers() {
        let at = |minute: i64, offset: i16| {
            greeting(Now::at(local_instant(WEDNESDAY, minute, offset)), offset).hello
        };
        assert_eq!(at(7 * 60, 330), "Good morning");
        assert_eq!(at(13 * 60, 330), "Good afternoon");
        assert_eq!(at(20 * 60, 330), "Good evening");
        assert_eq!(at(2 * 60, 330), "Good evening", "past midnight is still the evening");
        // 23:30 UTC on Wednesday is Thursday morning in India.
        let late = greeting(Now::at(local_instant(WEDNESDAY, 23 * 60 + 30, 0)), 330);
        assert_eq!(late.date, "Thursday 23 October");
        assert_eq!(late.hello, "Good morning");
    }

    #[test]
    fn day_one_says_what_gathers_here_and_never_a_zero() {
        assert_eq!(you_brief(None, 0, 0), "", "absent, not zero");
        let soon = Soon {
            title: "Mock test".to_owned(),
            said: "Sat 25 Oct".to_owned(),
            note: Some("GMAT plan".to_owned()),
        };
        assert_eq!(
            you_brief(Some(&soon), 2, 1),
            "Mock test, Sat 25 Oct. 2 pages to read and 1 thing to do."
        );
        assert_eq!(you_brief(None, 0, 3), "3 things to do.");
    }

    #[test]
    fn a_new_reader_gets_one_helpful_nudge_a_day_and_every_chosen_time() {
        let allowance = allowance(&Butler::default());
        assert_eq!(allowance, Allowance { helpful: 1, paused: Vec::new() });
        let kept = limit(
            vec![
                nudge(NudgeKind::Fading, 18 * 60),
                nudge(NudgeKind::Study, 19 * 60),
                nudge(NudgeKind::Task, 19 * 60 + 5),
                nudge(NudgeKind::Task, 20 * 60),
            ],
            &allowance,
            0,
        );
        let kinds: Vec<NudgeKind> = kept.iter().map(|n| n.kind).collect();
        assert_eq!(kinds, vec![NudgeKind::Fading, NudgeKind::Task, NudgeKind::Task]);
    }

    #[test]
    fn more_are_allowed_only_once_they_are_opened() {
        let mut butler = Butler::default();
        for n in 1..=5 {
            heard(&mut butler, n, NudgeKind::Study, n <= 3);
        }
        assert_eq!(allowance(&butler).helpful, 2);
        for n in 6..=9 {
            heard(&mut butler, n, NudgeKind::Fading, true);
        }
        assert_eq!(allowance(&butler).helpful, 3, "4 of the last 5 opened");
        for n in 10..=12 {
            heard(&mut butler, n, NudgeKind::Fading, false);
        }
        assert_eq!(allowance(&butler).helpful, 1, "it falls back the way it rose");
    }

    #[test]
    fn a_kind_ignored_five_times_in_a_row_stops_and_a_new_setting_resumes_it() {
        let mut butler = Butler::default();
        heard(&mut butler, 1, NudgeKind::Morning, true);
        for n in 2..=6 {
            heard(&mut butler, n, NudgeKind::Morning, false);
        }
        let allowance = allowance(&butler);
        assert_eq!(allowance.paused, vec![NudgeKind::Morning]);
        assert!(!allowance.allows(NudgeKind::Morning));
        assert!(allowance.allows(NudgeKind::Task), "a chosen time is never paused");

        butler.apply(
            &PendingOp::new(
                OpId::new("op-set"),
                Timestamp::from_millis(10_000),
                OpKind::ButlerSet {
                    name: "Ward".to_owned(),
                    speaks: true,
                    morning: Some(450),
                    evening: None,
                },
            )
            .commit(Seq::new(7)),
        );
        assert!(super::allowance(&butler).paused.is_empty());
    }

    #[test]
    fn the_look_back_names_and_never_tallies() {
        let back = look_back(Evening {
            done: vec!["Submit the form".to_owned()],
            reviewed: vec!["Ratios".into(), "Bayes".into(), "Fractions".into(), "Rates".into()],
            moves: vec![(TaskId::new("t"), "Call Mum".to_owned())],
            mood_noted: false,
            tone: Tone::Plain,
            greeting: greeting(Now::at(local_instant(WEDNESDAY, 21 * 60, 0)), 0),
        });
        assert_eq!(back.reviewed.len(), 3);
        assert!(back.reviewed_more);
        assert!(back.ask_mood);
        assert!(!back.said.chars().any(|c| c.is_ascii_digit()), "{}", back.said);
        assert!(!evening_body(Tone::Plain).chars().any(|c| c.is_ascii_digit()));
    }

    #[test]
    fn a_fading_nudge_waits_for_a_block_to_end_and_never_in_quiet_hours() {
        let plan = Plan {
            blocks: vec![Block {
                kind: BlockKind::Review,
                starts: local_instant(WEDNESDAY, 17 * 60 + 50, 0),
                minutes: 20,
                title: "Review".to_owned(),
                why: String::new(),
                task: None,
                concept: None,
                chosen: false,
                skill: None,
                course: None,
            }],
            ..Plan::default()
        };
        let morning = Now::at(local_instant(WEDNESDAY, 9 * 60, 0));
        assert_eq!(
            fading_at(&plan, morning, 0),
            Some(local_instant(WEDNESDAY, 18 * 60 + 10, 0))
        );
        let late = Now::at(local_instant(WEDNESDAY, 19 * 60, 0));
        assert_eq!(fading_at(&plan, late, 0), None);
    }

    #[test]
    fn the_week_falls_the_day_after_the_routine_and_on_sunday_otherwise() {
        use Weekday::*;
        assert_eq!(review_weekday(&[]), 6, "no routine: Sunday");
        assert_eq!(review_weekday(&[Mon, Tue, Wed, Thu, Fri]), 5, "Saturday");
        assert_eq!(review_weekday(&[Mon, Sat]), 6, "Sunday");
        assert_eq!(review_weekday(&[Sat, Sun]), 6, "a week does not end on a Monday");
        assert_eq!(weekday_name(review_weekday(&[])), "Sunday");
        assert_eq!(weekday_of(WEDNESDAY), 2);
    }

    #[test]
    fn the_week_never_speaks_in_quiet_hours() {
        assert_eq!(week_minute(Some(21 * 60), Some(6)), 21 * 60, "Ward's evening first");
        assert_eq!(week_minute(None, Some(6)), crate::day::QUIET_UNTIL, "not at six");
        assert_eq!(week_minute(Some(23 * 60 + 30), None), crate::day::QUIET_FROM - 1);
        assert_eq!(week_minute(None, None), WEEK_AT);
    }

    #[test]
    fn the_week_names_a_few_and_never_keeps_score() {
        let names = |n: usize| (0..n).map(|i| format!("Thing {i}")).collect::<Vec<_>>();
        for tone in [Tone::Plain, Tone::Warm, Tone::Roast] {
            for (kept, open) in [(0, 0), (0, 1), (8, 0), (8, 1)] {
                let held = WeekHeld {
                    kept: names(kept),
                    done: Vec::new(),
                    open: (0..open)
                        .map(|i| (TaskId::new(format!("t{i}")), "Open".into()))
                        .collect(),
                    practised: Vec::new(),
                    tone,
                };
                let week = week(held);
                assert_eq!(week.kept.len(), kept.min(WEEK_NAMED));
                assert_eq!(week.kept_more, kept > WEEK_NAMED);
                for said in [week.said.as_str(), week_body(tone).as_str()] {
                    let lower = said.to_lowercase();
                    assert!(!said.chars().any(|c| c.is_ascii_digit()), "{said}");
                    for refused in ["streak", "best", "last week", "record", "%"] {
                        assert!(!lower.contains(refused), "{said}");
                    }
                }
            }
        }
    }

    #[test]
    fn a_brief_with_nothing_in_it_is_empty_and_is_not_sent() {
        let brief = morning(&Plan::default(), None, greeting(Now::at(Timestamp::EPOCH), 0));
        assert!(brief.is_empty());
    }
}
