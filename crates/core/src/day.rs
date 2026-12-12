//! A day the core plans (ADR-0103).
//!
//! The reader asked for the core to decide *what* to suggest and *when*, from
//! how they actually live. This is that decision: given the moment, the
//! routine, what they mean to do, what is due, what is slipping and what is
//! next - and, **as arguments only**, last night's sleep and today's screen
//! time - it answers blocks of time and the instants worth a nudge.
//!
//! A Query, not a projection: it needs the clock and the reader's offset, and
//! neither may reach `apply` (I-4). Sleep and screen time arrive the way the
//! clock does and leave no trace - the log is permanent and travels, and both
//! are refetchable (ADR-0073).
//!
//! # The numbers are judgements
//!
//! Every constant below is named, and ADR-0103 is its reason. They are to be
//! measured against real days rather than defended.
//!
//! # What this will not do
//!
//! Count what was done, keep a streak of days planned, give the day a
//! percentage, or speak in quiet hours (ADR-0103 section 5).

use crate::ids::{ConceptId, TaskId};
use crate::op::{NudgeKind, Tone};
use crate::projection::companion::{weekday_of, Routine};
use crate::projection::tasks::Task;
use crate::rest::{Night, SHORT_NIGHT};
use crate::time::{Now, Timestamp};

const MINUTE: i64 = 60_000;
const DAY_MS: i64 = 86_400_000;

/// The day's study, in minutes, for a reader who never set a routine.
pub const NO_ROUTINE_MINUTES: u32 = 30;

/// After a short night the day keeps this share of itself, in percent.
pub const AFTER_SHORT_NIGHT: u32 = 60;

/// Inside this many days of the exam, the day grows ...
pub const EXAM_CLOSE_DAYS: i64 = 14;

/// ... to this share of itself, in percent.
pub const EXAM_CLOSE: u32 = 130;

/// Reviews take at most this long in one day's plan. The rest of the queue
/// waits for tomorrow, which FSRS expects and forgives.
pub const MOST_REVIEW_MINUTES: u32 = 25;

/// How long the next concept gets.
pub const LEARN_MINUTES: u32 = 15;

/// What a task with no estimate is assumed to take.
pub const TASK_MINUTES: u32 = 15;

/// After this much work in a row, a break.
pub const WORK_BEFORE_BREAK: u32 = 50;

/// How long the break is.
pub const BREAK_MINUTES: u32 = 10;

/// After an evening the reader said felt low, the next day keeps this share
/// of itself, in percent (ADR-0138).
pub const AFTER_LOW_EVENING: u32 = 80;

/// Screen time today past this puts a rest away from the screen first.
pub const LONG_SCREEN_DAY: u32 = 4 * 60;

/// How long that rest is.
pub const REST_MINUTES: u32 = 10;

/// Quiet hours begin at this local minute past midnight: 23:00 ...
pub const QUIET_FROM: i64 = 23 * 60;

/// ... or at 22:30 after a short night ...
pub const QUIET_FROM_AFTER_SHORT: i64 = 22 * 60 + 30;

/// ... and end at 07:00.
pub const QUIET_UNTIL: i64 = 7 * 60;

/// Blocks start on a five-minute mark. "19:05" is a time a person keeps;
/// "19:07" is a time a computer made up.
const MARK_MINUTES: i64 = 5;

/// A block cut shorter than this by quiet hours is not worth placing.
const SHORTEST: u32 = 5;

/// How many days after today a time the reader gave a task is handed to the
/// phone to ring (ADR-0189): the six the week ahead shows (ADR-0159). The
/// phone rings what it was last handed, so without these a reminder for
/// Wednesday rang only if the app was opened on Wednesday.
pub const AHEAD_DAYS: i64 = 6;

/// What a block of time is for.
///
/// Declared in no particular order: a plan is ordered by time, not kind.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum BlockKind {
    /// Away from the screen, after a long day on one.
    Rest,
    /// Something the reader means to do.
    Task,
    /// Cards due.
    Review,
    /// The next concept on the path.
    Learn,
    /// A pause after fifty minutes of work.
    Break,
    /// A class from the reader's timetable (ADR-0146). Fixed: the day is
    /// built around it.
    Class,
    /// Today's exercise session, from the reader's plan (ADR-0146). Fixed.
    Exercise,
    /// A busy time in the phone's calendar, when the reader allowed it to
    /// be read (ADR-0146). Fixed, and never titled: the core is told only
    /// that the time is taken.
    Busy,
    /// A session of a skill the reader practises, placed on a day its week
    /// needs one (ADR-0172). It flows like study, at the time they usually
    /// practise when the record shows one.
    Practice,
    /// Revision for a course's exam, on each day of its window (ADR-0201):
    /// practice questions in the last week. Study, so Study mode offers
    /// itself and the reader's limits on study apply.
    Revise,
}

/// One block of the day.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Block {
    /// What it is for.
    pub kind: BlockKind,
    /// When it starts. A surface formats it; the core holds no locale.
    pub starts: Timestamp,
    /// How long it is.
    pub minutes: u32,
    /// Its first line: a task's title, a concept's name, or what the block is.
    pub title: String,
    /// Why it is here and why now, already worded in the reader's tone.
    pub why: String,
    /// The task, for [`BlockKind::Task`].
    pub task: Option<TaskId>,
    /// The concept, for [`BlockKind::Learn`] and a task about one.
    pub concept: Option<ConceptId>,
    /// Whether the reader chose this time. A planned task is placed where
    /// they put it; everything else flows around it.
    pub chosen: bool,
    /// The skill, for [`BlockKind::Practice`] (ADR-0172): what its *Start*
    /// starts.
    pub skill: Option<crate::ids::SkillId>,
    /// The course whose attendance a [`BlockKind::Class`] counts toward, so
    /// its tick can mark it (ADR-0191). `None` for a weekly thing nobody
    /// marks - a shift, a standup - and for every other kind.
    pub course: Option<crate::ids::CourseId>,
}

impl Block {
    /// Whether this is a block of study - a review or something to learn -
    /// which is what Study mode is for (ADR-0128). Rest, tasks and breaks are
    /// not.
    pub fn studies(&self) -> bool {
        matches!(self.kind, BlockKind::Review | BlockKind::Learn | BlockKind::Revise)
    }

    /// Whether the reader's life put this block here - a class, the gym, a
    /// busy time - rather than the plan (ADR-0146). It is not work the day
    /// was sized for, and nothing moves it.
    pub fn is_fixed_life(&self) -> bool {
        matches!(self.kind, BlockKind::Class | BlockKind::Exercise | BlockKind::Busy)
    }

    /// Where this block came from, in a few words (ADR-0157): the reader's
    /// timetable, gym plan, calendar, path or list - the way Raven's day
    /// says "Promised in Slack". `from_note` says a task came from a note.
    pub fn source(&self, from_note: bool) -> Option<&'static str> {
        match self.kind {
            BlockKind::Class => Some("Timetable"),
            BlockKind::Exercise => Some("Timetable"),
            BlockKind::Busy => Some("Your calendar"),
            BlockKind::Review => Some("Cards due"),
            BlockKind::Learn => Some("Your path"),
            BlockKind::Task if self.chosen => Some("At the time you set"),
            BlockKind::Task if from_note => Some("From a note"),
            BlockKind::Task => Some("To do"),
            BlockKind::Practice => Some("Your practice plan"),
            BlockKind::Revise => Some("Your exam dates"),
            BlockKind::Rest | BlockKind::Break => None,
        }
    }

    /// When it ends.
    pub fn ends(&self) -> Timestamp {
        Timestamp::from_millis(self.starts.as_millis() + i64::from(self.minutes) * MINUTE)
    }

    /// Whether this block has something to press: the review, a topic to
    /// learn, a task to open, a practice to start. A class, the gym, a rest,
    /// a break and a busy hour are gone to, not pressed (ADR-0177, M21).
    pub fn acts(&self) -> bool {
        match self.kind {
            BlockKind::Review => true,
            BlockKind::Learn => self.concept.is_some(),
            BlockKind::Task => self.task.is_some(),
            BlockKind::Practice => self.skill.is_some(),
            // Nothing to press yet: a session done is not recorded (ADR-0201).
            BlockKind::Revise
            | BlockKind::Rest
            | BlockKind::Break
            | BlockKind::Class
            | BlockKind::Exercise
            | BlockKind::Busy => false,
        }
    }
}

/// An instant the reader asked to hear from the app: today, or - for a time
/// they gave a task - any of the [`AHEAD_DAYS`] after it (ADR-0189).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Nudge {
    /// What it is for, which is what the learning limit counts (ADR-0138).
    pub kind: NudgeKind,
    /// When.
    pub at: Timestamp,
    /// The notification's first line.
    pub title: String,
    /// Its second.
    pub said: String,
    /// The task, when it is about one.
    pub task: Option<TaskId>,
    /// Whether it should ring at exactly [`Nudge::at`] (ADR-0122): only a time
    /// the reader gave a task. Everything the app chose may arrive within its
    /// window.
    pub exact: bool,
    /// When *Later* on the notification moves it to (ADR-0124), for a task
    /// nudge; `None` for every other kind, which carries no actions.
    pub later: Option<Timestamp>,
    /// The course, for a [`NudgeKind::Class`] nudge after a class:
    /// *Attended* and *Missed* on it mark this course (ADR-0146). `None` on
    /// the line before a class (ADR-0210), which has nothing to mark, and
    /// that absence is what keeps its buttons off.
    pub course: Option<crate::ids::CourseId>,
    /// The session's minutes, for a [`NudgeKind::Exercise`] nudge: *Done* on
    /// it logs this many (ADR-0146).
    pub minutes: Option<u16>,
}

/// How far *Later* moves a reminder, in minutes (ADR-0124).
pub const LATER_MINUTES: i64 = 60;

/// When *Later* moves a reminder that rang at `at`: an hour on, or - when
/// that would be in quiet hours - an hour after they end the next morning.
pub fn later_than(at: Timestamp, utc_offset_minutes: i16) -> Timestamp {
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let then = at.as_millis() + LATER_MINUTES * MINUTE;
    let day = (at.as_millis() + offset).div_euclid(DAY_MS);
    let midnight = day * DAY_MS - offset;
    let quiet = midnight + QUIET_FROM * MINUTE;
    let wakes = midnight + QUIET_UNTIL * MINUTE;
    if then < wakes {
        return Timestamp::from_millis(wakes + LATER_MINUTES * MINUTE);
    }
    if then >= quiet {
        return Timestamp::from_millis(wakes + DAY_MS + LATER_MINUTES * MINUTE);
    }
    Timestamp::from_millis(then)
}

/// The day, planned.
#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Plan {
    /// Blocks, in time order.
    pub blocks: Vec<Block>,
    /// One sentence for the day, or `None` when there is nothing to say.
    pub said: Option<String>,
    /// The instants worth a nudge, in time order. Empty is the common case.
    pub nudges: Vec<Nudge>,
    /// The minutes of study the day was sized for, after sleep and the exam.
    pub minutes: u32,
    /// Whether it is quiet hours now, and nothing more is planned tonight.
    pub quiet: bool,
    /// Whether the reader allowed Study mode (ADR-0128), so a study block may
    /// offer it. Set by `Session` from the log; the plan itself never starts it.
    pub focus: bool,
    /// When quiet hours begin tonight, from the reader's own bedtime
    /// (ADR-0156). Nothing rings after it.
    pub quiet_from: Option<Timestamp>,
    /// Tasks in the plan that came from a line of a note (ADR-0157), so a
    /// block can say where it came from.
    pub from_notes: Vec<TaskId>,
    /// The reader's own waking, local minutes past midnight (ADR-0159), so
    /// Today can draw the day as an arc from waking to bed.
    pub wake: i64,
    /// Their bed, local minutes after the midnight before the day it ends:
    /// past 1440 when it falls after midnight.
    pub bed: i64,
    /// What can wait (ADR-0169, plan step M36): tasks left out of a day
    /// that is fuller than it holds, each with why, most waitable first.
    /// Nothing due today or overdue is ever here.
    pub can_wait: Vec<Waiting>,
    /// Why study was left out or cut short, when one of the reader's own
    /// rules is why (ADR-0183): *"Study stops at 11:00 pm, as you asked."*
    pub rule_said: Option<String>,
    /// What is on now and what comes next, from each instant it changes
    /// until bed (ADR-0191): *"Review now, then Physics at 11."* A surface
    /// shows the last one whose instant has come. Empty when nothing is left
    /// to say; the day's [`Plan::said`] stands then.
    pub said_from: Vec<(Timestamp, String)>,
    /// The block the home-screen widget leads with, from each instant it
    /// changes: an index into [`Plan::blocks`] - the first block that
    /// [acts](Block::acts) and has not ended - or `None` once none is left.
    /// A surface shows the last one whose instant has come, as it does
    /// [`Plan::said_from`]. Set by `Session`.
    pub next_from: Vec<(Timestamp, Option<usize>)>,
    /// Stretches of at least [`FREE_MINUTES`] with nothing planned, before
    /// the next thing: *"Free until 4:00"* (ADR-0191).
    pub free: Vec<Free>,
    /// What today already held: tasks done, classes and the session that
    /// ended, in time order (ADR-0191). Set by `Session`, which can see the
    /// done tasks and the marks; the plan itself starts from now.
    pub earlier: Vec<Earlier>,
    /// Tasks in the plan due today or overdue, so a surface can read them as
    /// deadlines (ADR-0191). Set by `Session`.
    pub due_today: Vec<TaskId>,
    /// What is due in the next week that the plan does not hold as a row,
    /// anything past due first, and the exam when it falls in that week
    /// (feat-deadlines): Today's due list. Set by `Session`.
    pub due_soon: Vec<crate::life::DueSoon>,
    /// The reader's work hours that fall in the day (ADR-0192), in time
    /// order: drawn as a line, never a row.
    pub work_hours: Vec<WorkStretch>,
    /// Whether the reader said this day is off (ADR-0203): its own work
    /// hours and classes are gone, and the week does not say them.
    pub off: bool,
    /// The people to get back to (ADR-0194), the one who has waited longest
    /// first: Today's *Get back to* group, worded.
    pub get_back_to: Vec<crate::get_back::Row>,
    /// Today's sections, in the reader's order (ADR-0195): only the wanted
    /// ones, and only those with something to draw. Set by `Session`.
    pub sections: Vec<crate::today::Section>,
}

/// One stretch of the reader's work hours that falls in the planned day
/// (ADR-0192): today's hours, or a night shift begun yesterday.
///
/// **A stretch, never a block.** A block would hide every meeting inside it
/// (the `covered` check), show *Work* over the meeting actually on, and
/// become a busy stretch messages are read in, which ADR-0182 does not
/// allow. It keeps out only what Saekhi picks the time of - study, practice
/// and the gym - and never a time the reader chose.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct WorkStretch {
    /// When it starts: before the day's midnight for a night shift begun
    /// yesterday.
    pub starts: Timestamp,
    /// When it ends: after the next midnight for one that runs on.
    pub ends: Timestamp,
    /// *"At work until 6:00"*, the line Today draws at its start.
    pub said: String,
}

/// A task the day has no room for today, and why (ADR-0169).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Waiting {
    /// Which task.
    pub task: TaskId,
    /// Its title.
    pub title: String,
    /// Why it can wait, in a sentence the log proves.
    pub why: String,
    /// The free time today it would go to if brought back, when there is
    /// one before bed; `None` when today has no room left at all.
    pub back: Option<Timestamp>,
}

impl Plan {
    /// What can wait, in one sentence, or `None` when nothing does.
    pub fn can_wait_said(&self) -> Option<String> {
        match self.can_wait.len() {
            0 => None,
            1 => Some("One thing can wait, so today fits.".to_owned()),
            n => Some(format!("{n} things can wait, so today fits.")),
        }
    }
}

/// Everything the plan is built from that the log knows.
///
/// Gathered by `Session::day`, the only place that can see all of it at once.
pub struct Known<'a> {
    /// The standing routine, if one was set.
    pub routine: Option<&'a Routine>,
    /// Tasks not yet done, people to get back to left out.
    pub tasks: &'a [&'a Task],
    /// The people to get back to not yet done (ADR-0194): never placed,
    /// rung by their own rule.
    pub replies: &'a [&'a Task],
    /// What someone owes the reader, not yet come (ADR-0202): never placed,
    /// rung once on its day.
    pub owed: &'a [&'a Task],
    /// Whether the reader said today is a day off (ADR-0203): nothing is
    /// sized into it and no study is placed, as on a weekly day off. Work
    /// hours and classes are already gone from `work_hours` and `fixed`.
    pub off_today: bool,
    /// Cards due, counted as Today counts them.
    pub due_cards: usize,
    /// Roughly how long they take.
    pub review_minutes: u32,
    /// The concept closest to gone, by name, when something is slipping.
    pub slipping: Option<String>,
    /// The next concept to learn, and its name.
    pub next: Option<(ConceptId, String)>,
    /// Whole days to the exam, when there is one.
    pub days_to_exam: Option<i64>,
    /// How the reader asked to be spoken to.
    pub tone: Tone,
    /// Whether the reader said yesterday evening felt low (ADR-0138).
    pub low_evening: bool,
    /// What the record says about how big the day should be (ADR-0145).
    pub sizing: crate::life::Sizing,
    /// Blocks the reader's own week puts in today, already timed: classes
    /// from the timetable and today's exercise session (ADR-0146). Placed as
    /// they are; everything the plan suggests flows around them.
    pub fixed: Vec<Block>,
    /// When the reader sleeps (ADR-0156): what they said, or what their
    /// nights say, or 23:00 to 07:00. Quiet hours run from bed to waking.
    pub sleep: crate::rest::Hours,
    /// Skills whose week needs a session today (ADR-0172), most behind
    /// first.
    pub practice: Vec<crate::practice::Due>,
    /// Courses whose exam needs a revision session today (ADR-0201),
    /// nearest exam first.
    pub revision: Vec<crate::revision::Due>,
    /// The reader's own limits on study (ADR-0183): none after a time, none
    /// before one, none on certain days. Classes, the gym and what the
    /// reader timed themselves are not study, and stand.
    pub limits: Limits,
    /// The reader's work hours that fall in today (ADR-0192). Study and
    /// practice are placed around them; tasks owed today, and every time the
    /// reader chose, are not.
    pub work_hours: Vec<WorkStretch>,
}

/// The reader's own limits on study (ADR-0183), from their rules.
#[derive(Clone, Default, PartialEq, Eq, Debug)]
pub struct Limits {
    /// No study block runs past this local minute.
    pub until: Option<u16>,
    /// No study block starts before this local minute.
    pub from: Option<u16>,
    /// No study on these days.
    pub off: Vec<crate::op::Weekday>,
}

impl Limits {
    /// The limits the reader's rules set: the earliest *after* and the latest
    /// *before* win when there are two.
    pub fn of<'a>(rules: impl Iterator<Item = &'a crate::op::Rule>) -> Limits {
        let mut limits = Limits::default();
        for rule in rules {
            match rule {
                crate::op::Rule::NoStudyAfter { minute } => {
                    limits.until = Some(limits.until.map_or(*minute, |m| m.min(*minute)));
                }
                crate::op::Rule::NoStudyBefore { minute } => {
                    limits.from = Some(limits.from.map_or(*minute, |m| m.max(*minute)));
                }
                crate::op::Rule::DayOff { day } => {
                    if !limits.off.contains(day) {
                        limits.off.push(*day);
                    }
                }
                crate::op::Rule::Watch { .. } => {}
            }
        }
        limits
    }
}

/// What the phone knows that the log never holds (ADR-0073).
#[derive(Clone, Default, Debug)]
pub struct Signals {
    /// How long the reader slept last night, in minutes, when known.
    pub slept: Option<u32>,
    /// Their screen time so far today, in minutes, when they allowed it to be
    /// read.
    pub screen: Option<u32>,
    /// Which apps it went to, the top few, when they allowed that too
    /// (ADR-0141).
    pub apps: Vec<AppUse>,
    /// Their steps so far today, when they allowed them to be read.
    pub steps: Option<u32>,
    /// When the phone's calendar says they are busy, when they allowed it
    /// to be read (ADR-0146): start and end, and the event's title only
    /// when they allowed meeting names too (ADR-0192).
    pub busy: Vec<BusyTime>,
}

/// One time the phone's calendar says is taken (ADR-0146), with the event's
/// title when the reader allowed meeting names (ADR-0192). Read, used,
/// dropped: never an op.
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub struct BusyTime {
    /// When it starts.
    pub from: Timestamp,
    /// When it ends.
    pub to: Timestamp,
    /// What the event is called, cleaned by [`clean_title`]. `None` for
    /// times read without names, which plan exactly as they did before
    /// names could be read.
    pub title: Option<String>,
}

impl BusyTime {
    /// A busy time with no name: what a calendar read without meeting names
    /// gives, and what a reader's own weighing is.
    pub fn untitled(from: Timestamp, to: Timestamp) -> BusyTime {
        BusyTime { from, to, title: None }
    }
}

/// The longest a meeting's title is kept, in characters (ADR-0192).
pub const LONGEST_TITLE: usize = 80;

/// A calendar event's title as the core keeps it for display (ADR-0192):
/// one line, at most [`LONGEST_TITLE`] characters, with control characters
/// and the characters that change text direction or hide in it dropped.
/// Anyone can send an invite, so a title is text a stranger chose: it is
/// shown, never parsed, never sent. `None` when nothing is left.
pub fn clean_title(raw: &str) -> Option<String> {
    let hidden = |c: char| {
        c.is_control()
            || matches!(
                c,
                '\u{200B}'..='\u{200F}'
                    | '\u{202A}'..='\u{202E}'
                    | '\u{2060}'..='\u{2069}'
                    | '\u{061C}'
                    | '\u{FEFF}'
            )
    };
    // A newline or a tab is a space; anything else hidden goes.
    let kept: String = raw.chars().filter(|c| c.is_whitespace() || !hidden(*c)).collect();
    let line = kept.split_whitespace().collect::<Vec<_>>().join(" ");
    let line: String = line.chars().take(LONGEST_TITLE).collect();
    let line = line.trim_end().to_owned();
    (!line.is_empty()).then_some(line)
}

/// One app's share of today's screen time (ADR-0141). Read, never kept.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct AppUse {
    /// What the phone calls it: `Instagram`.
    pub name: String,
    /// Minutes in it today.
    pub minutes: u32,
}

/// Before this local minute, steps say nothing: most of a day's walking has
/// not happened yet (ADR-0141).
pub const STEPS_BY: i64 = 15 * 60;

/// Fewer steps than this by [`STEPS_BY`] opens the day with a walk.
pub const STEPS_LOW: u32 = 2_000;

/// An app that took this share of the screen, or more, is named, in percent.
pub const APP_NAMED_SHARE: u32 = 33;

/// Last night, from the nights the health store reported: **the longest sleep
/// that ended today**, on the reader's clock, and not after `now`.
///
/// The longest rather than the sum, so an afternoon nap does not turn a short
/// night into a full one; and the longest rather than the latest, so a night
/// broken at four in the morning is not mistaken for the nap after it.
pub fn last_night(nights: &[Night], now: Now, utc_offset_minutes: i16) -> Option<u32> {
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let now_ms = now.instant().as_millis();
    let today = (now_ms + offset).div_euclid(DAY_MS);
    nights
        .iter()
        .filter(|night| {
            let woke = night.woke.as_millis();
            woke <= now_ms && (woke + offset).div_euclid(DAY_MS) == today
        })
        .map(|night| night.minutes)
        .max()
}

/// Plans the rest of today.
pub fn plan(known: &Known<'_>, signals: Signals, now: Now, utc_offset_minutes: i16) -> Plan {
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let now_ms = now.instant().as_millis();
    let today = (now_ms + offset).div_euclid(DAY_MS);
    let midnight = today * DAY_MS - offset;
    let local = |minutes: i64| midnight + minutes * MINUTE;
    let tomorrow_starts = local(24 * 60);

    let short = signals.slept.is_some_and(|slept| slept < SHORT_NIGHT);
    // The reader's own hours (ADR-0156); 23:00 to 07:00 when nothing is
    // known, which is what QUIET_FROM and QUIET_UNTIL were before.
    let quiet_from = local(known.sleep.quiet_from(short));
    let wakes = local(known.sleep.wake);
    let tone = known.tone;

    if now_ms >= quiet_from {
        return Plan {
            said: Some(late(tone)),
            quiet: true,
            off: known.off_today,
            // Tonight is over, and tomorrow's times still ring (ADR-0189),
            // with the reminders before a deadline (ADR-0193).
            nudges: {
                let mut nudges = ahead(known, today, offset, utc_offset_minutes);
                nudges.extend(deadline_reminders(
                    known,
                    &[],
                    now_ms,
                    quiet_from,
                    today,
                    offset,
                    utc_offset_minutes,
                ));
                nudges.extend(owed_reminders(
                    known,
                    now_ms,
                    quiet_from,
                    today,
                    offset,
                    utc_offset_minutes,
                ));
                // And the people to get back to (ADR-0194), in the morning.
                nudges.extend(crate::get_back::reminders(
                    known.replies,
                    &reply_hours(known, &[], quiet_from, today, offset),
                    now_ms,
                    AHEAD_DAYS,
                ));
                nudges.sort_by_key(|nudge| nudge.at);
                nudges
            },
            get_back_to: crate::get_back::rows(
                known.replies,
                &reply_hours(known, &[], quiet_from, today, offset),
                now,
            ),
            quiet_from: Some(Timestamp::from_millis(quiet_from)),
            wake: known.sleep.wake,
            bed: known.sleep.bed,
            work_hours: known.work_hours.clone(),
            ..Plan::default()
        };
    }

    // ---- how much the day holds ----
    let routine_today =
        known.routine.filter(|routine| routine.days.contains(&weekday_of(today)));
    let day_off = (known.routine.is_some() && routine_today.is_none()) || known.off_today;
    let mut capacity = match (known.routine, routine_today) {
        _ if known.off_today => 0,
        (_, Some(routine)) => u32::from(routine.minutes),
        (None, _) => NO_ROUTINE_MINUTES,
        (Some(_), None) => 0,
    };
    // Sized to the reader's own record, and halved on their light day
    // (ADR-0145): a day sized to hopes fails daily.
    capacity = crate::life::sized(capacity, &known.sizing);
    if short {
        capacity = capacity * AFTER_SHORT_NIGHT / 100;
    }
    // Not stacked on a short night: the lighter of the two reasons is enough,
    // and a day cut twice is a day not worth planning.
    let low = known.low_evening && !short;
    if low {
        capacity = capacity * AFTER_LOW_EVENING / 100;
    }
    let exam_close = known.days_to_exam.filter(|days| (0..=EXAM_CLOSE_DAYS).contains(days));
    // No near-exam push after a run of short nights (ADR-0145).
    if exam_close.is_some() && !known.sizing.sleep_debt {
        capacity = capacity * EXAM_CLOSE / 100;
    }
    let long_screen = signals.screen.filter(|minutes| *minutes > LONG_SCREEN_DAY);
    // The app that took a third of it or more, named in the rest's reason.
    let top_app = long_screen.and_then(|screen| {
        signals
            .apps
            .iter()
            .max_by(|a, b| a.minutes.cmp(&b.minutes).then_with(|| b.name.cmp(&a.name)))
            .filter(|app| app.minutes * 100 >= screen * APP_NAMED_SHARE)
    });
    // A walk, when the afternoon has come and the steps have not (ADR-0141).
    let few_steps = signals.steps.filter(|steps| {
        *steps < STEPS_LOW && (now_ms + offset).rem_euclid(DAY_MS) / MINUTE >= STEPS_BY
    });

    let starts = mark(now_ms).max(wakes);
    let mut day = Day {
        blocks: Vec::new(),
        quiet_from,
        worked: 0,
        last_end: None,
        // The reader's rules (ADR-0183): study placed only inside them.
        study_from: known.limits.from.map(|m| local(i64::from(m))),
        study_until: known.limits.until.map(|m| local(i64::from(m))),
        study_off: known.limits.off.contains(&weekday_of(today)) || known.off_today,
        held: None,
    };

    // ---- what the reader put at a time: placed first, where they put it ----
    let mut chosen: Vec<(&Task, i64)> = known
        .tasks
        .iter()
        .filter_map(|task| task.planned.map(|at| (*task, at.as_millis())))
        .filter(|(_, at)| *at >= starts && *at >= wakes && *at < quiet_from)
        .collect();
    chosen.sort_by(|a, b| a.1.cmp(&b.1).then_with(|| a.0.task.cmp(&b.0.task)));
    // **Kept exactly, even where two overlap.** A reader who asked to come
    // back to a line at 5:50 and planned an essay for 5:45 asked for both;
    // nudging the second at 6:00 because the first runs on would be the plan
    // overruling them. Everything else flows around the two.
    for (task, at) in &chosen {
        let at = *at;
        let minutes = task_minutes(task).min(minutes_between(at, quiet_from));
        if minutes < SHORTEST {
            continue;
        }
        day.blocks.push(Block {
            kind: BlockKind::Task,
            starts: Timestamp::from_millis(at),
            minutes,
            title: task.title.clone(),
            why: "At the time you chose".to_owned(),
            task: Some(task.task.clone()),
            concept: task.concept.clone(),
            chosen: true,
            skill: None,
            course: None,
        });
    }
    // ---- what the reader's week puts in today: classes, the gym, busy ----
    //
    // Placed as they are (ADR-0146). A class on now is shown, so the day reads
    // true, and nothing is planned over it. A busy time already covered by a
    // class or the session is not drawn twice.
    for block in &known.fixed {
        let (start, end) = span(block);
        if end > now_ms && start < quiet_from && start < tomorrow_starts {
            day.blocks.push(block.clone());
        }
    }
    let mut busy: Vec<(i64, i64, Option<&String>)> = signals
        .busy
        .iter()
        .map(|b| {
            (
                b.from.as_millis().max(midnight),
                b.to.as_millis().min(tomorrow_starts),
                b.title.as_ref(),
            )
        })
        .filter(|(from, to, _)| to > from && *to > now_ms && *from < quiet_from)
        .collect();
    busy.sort_unstable();
    // The same event found in two calendars - same start, end and name - is
    // drawn once (ADR-0192).
    busy.dedup();
    // Meetings with names first, so a time with no name inside one - the
    // same event in a calendar shared as free and busy only - is covered by
    // it, whichever sorts first. The sort is stable: each kind keeps its
    // order, and with names off nothing moves.
    busy.sort_by_key(|(_, _, title)| title.is_none());
    // The untitled Busy blocks, by index: an untitled time merges only into
    // one of these, never into a meeting with a name.
    let mut untitled: Vec<usize> = Vec::new();
    for (from, to, title) in busy {
        // ---- a meeting with a name (ADR-0192): its own row ----
        //
        // Only a class or the gym covers it; back-to-back meetings stay two.
        if let Some(title) = title {
            let covered = day.blocks.iter().any(|b| {
                matches!(b.kind, BlockKind::Class | BlockKind::Exercise)
                    && b.starts.as_millis() <= from
                    && b.ends().as_millis() >= to
            });
            if !covered {
                day.blocks.push(Block {
                    kind: BlockKind::Busy,
                    starts: Timestamp::from_millis(from),
                    minutes: minutes_between(from, to),
                    title: title.clone(),
                    why: "In your calendar".to_owned(),
                    task: None,
                    concept: None,
                    chosen: false,
                    skill: None,
                    course: None,
                });
            }
            continue;
        }
        // ---- a time with no name: exactly as before names could be read ----
        let covered = day.blocks.iter().any(|b| {
            b.is_fixed_life() && b.starts.as_millis() <= from && b.ends().as_millis() >= to
        });
        let merged =
            untitled.iter().rev().copied().find(|i| day.blocks[*i].ends().as_millis() >= from);
        if covered {
            continue;
        }
        if let Some(i) = merged {
            let last = &mut day.blocks[i];
            let end = to.max(last.ends().as_millis());
            last.minutes = minutes_between(last.starts.as_millis(), end);
            continue;
        }
        untitled.push(day.blocks.len());
        day.blocks.push(Block {
            kind: BlockKind::Busy,
            starts: Timestamp::from_millis(from),
            minutes: minutes_between(from, to),
            title: "Busy".to_owned(),
            why: "In your calendar".to_owned(),
            task: None,
            concept: None,
            chosen: false,
            skill: None,
            course: None,
        });
    }
    let fixed: Vec<(i64, i64)> = day.blocks.iter().map(span).collect();
    // ---- the reader's work hours (ADR-0192) ----
    //
    // What Saekhi picks the time of - review, learn, an early task,
    // practice - goes around them as it goes around a class. What is owed
    // today may go inside them: a working person's tasks are mostly work.
    let work: Vec<(i64, i64)> =
        known.work_hours.iter().map(|w| (w.starts.as_millis(), w.ends.as_millis())).collect();
    let mut around_work = fixed.clone();
    around_work.extend(work.iter().copied());
    around_work.sort_unstable();

    // ---- what is owed today: overdue, due today, or meant for earlier ----
    let placed: Vec<&TaskId> = chosen.iter().map(|(task, _)| &task.task).collect();
    let owed: Vec<&Task> = known
        .tasks
        .iter()
        .copied()
        .filter(|task| !placed.contains(&&task.task))
        .filter(|task| {
            let due_today = task.due.is_some_and(|due| due.as_millis() < tomorrow_starts);
            let meant_earlier = task.planned.is_some_and(|at| at.as_millis() < starts);
            due_today || meant_earlier
        })
        .collect();
    let tomorrow: Vec<&Task> = known
        .tasks
        .iter()
        .copied()
        .filter(|task| {
            !placed.contains(&&task.task) && !owed.iter().any(|o| o.task == task.task)
        })
        .filter(|task| {
            task.due.is_some_and(|due| {
                due.as_millis() >= tomorrow_starts && due.as_millis() < tomorrow_starts + DAY_MS
            })
        })
        .collect();

    // ---- what can wait (ADR-0169) ----
    //
    // When what is owed is more than the free time left before bed - after
    // classes, the gym and busy times, with a break each fifty minutes -
    // a task that is only
    // owed because its planned time passed - not due today, not overdue -
    // waits: no date first, then the latest date, then the biggest. A task
    // due today or overdue never waits, however full the day is: that is
    // the can't-miss list's (ADR-0145), and saying it can wait would be a
    // lie.
    let mut owed = owed;
    let mut waits: Vec<(&Task, String)> = Vec::new();
    let mut owed_minutes: u32 = owed.iter().map(|task| task_minutes(task)).sum();
    // Two things at the same time take the time once (ADR-0192).
    let taken: i64 = merged(&fixed)
        .iter()
        .map(|(from, to)| ((*to).min(quiet_from) - (*from).max(starts)).max(0))
        .sum();
    let free = u32::try_from(((quiet_from - starts - taken) / MINUTE).max(0)).unwrap_or(0);
    // The breaks the day will need between its blocks of work.
    let holds = |minutes: u32| minutes + minutes / WORK_BEFORE_BREAK * BREAK_MINUTES;
    if holds(owed_minutes) > free {
        let mut could: Vec<&Task> = owed
            .iter()
            .copied()
            .filter(|task| task.due.map_or(true, |due| due.as_millis() >= tomorrow_starts))
            .collect();
        could.sort_by(|a, b| {
            let late = |t: &Task| t.due.map_or(i64::MAX, |d| d.as_millis());
            late(b)
                .cmp(&late(a))
                .then(task_minutes(b).cmp(&task_minutes(a)))
                .then(a.task.cmp(&b.task))
        });
        for task in could {
            if holds(owed_minutes) <= free {
                break;
            }
            owed_minutes -= task_minutes(task);
            owed.retain(|o| o.task != task.task);
            waits.push((task, wait_why(task, today, offset)));
        }
    }

    // What study there is to place, sized to the day.
    let mut room = capacity;
    room = room.saturating_sub(owed_minutes);
    let review = known.review_minutes.min(MOST_REVIEW_MINUTES).min(room);
    let review = if known.due_cards > 0 { review } else { 0 };
    room -= review;
    let learn = known.next.as_ref().filter(|_| room >= LEARN_MINUTES);
    if learn.is_some() {
        room -= LEARN_MINUTES;
    }
    let mut early: Vec<&Task> = Vec::new();
    for task in tomorrow {
        let minutes = task_minutes(task);
        if room >= minutes {
            room -= minutes;
            early.push(task);
        }
    }
    let studies = review > 0 || learn.is_some() || !early.is_empty();

    // Owed tasks go from now; study waits for the routine's hour when that is
    // still ahead, because that is when the reader said they have the time.
    let routine_at = routine_today
        .map(|routine| local(i64::from(routine.hour) * 60))
        .filter(|at| *at > starts);
    // With no hour of its own, study goes after the day's work (ADR-0192):
    // from the end of the last stretch that ends before bed. A night shift
    // that runs past bed has no "after" today, and study goes around it.
    let after_work =
        work.iter().map(|(_, to)| *to).filter(|to| *to > starts && *to <= quiet_from).max();
    let study_from = routine_at.unwrap_or_else(|| after_work.unwrap_or(starts));
    // A routine hour the reader set inside work hours is a lunchtime they
    // chose, and stands (ADR-0192) - for the routine's own minutes. What
    // does not fit there waits for the end of work, as it would without the
    // hour: the window opens work for study, never the rest of the day.
    let lunch: Option<(i64, i64)> = routine_today
        .zip(routine_at)
        .map(|(routine, at)| (at, at + i64::from(routine.minutes) * MINUTE))
        .filter(|(at, _)| work.iter().any(|(from, to)| from <= at && at < to));
    let lunch_around: Vec<(i64, i64)> = match lunch {
        None => Vec::new(),
        Some((open, close)) => {
            let mut around = fixed.clone();
            for (from, to) in &work {
                if *from < open {
                    around.push((*from, (*to).min(open)));
                }
                if *to > close {
                    around.push(((*from).max(close), *to));
                }
            }
            around.sort_unstable();
            around
        }
    };
    let study_around: &[(i64, i64)] =
        if lunch.is_some() { &lunch_around } else { &around_work };

    // ---- a rest from the screen, or a walk, before the first thing ----
    let rest = match (long_screen, few_steps) {
        (Some(screen), _) => Some(("Away from the screen", rest_why(screen, top_app, tone))),
        (None, Some(steps)) => Some(("A walk", walk_why(steps, tone))),
        (None, None) => None,
    };
    if let Some((title, why)) = rest {
        // Before the first thing, and around what that thing goes around.
        let (first, around) = if !owed.is_empty() {
            (Some(starts), fixed.as_slice())
        } else if studies {
            (Some(study_from), study_around)
        } else {
            // The earliest: `fixed` is in the order things were added - a
            // chosen task, the week's classes, then the calendar - not by
            // time.
            (
                fixed
                    .iter()
                    .map(|(at, _)| *at)
                    .min()
                    .map(|at| at - i64::from(REST_MINUTES) * MINUTE)
                    .filter(|at| *at >= starts),
                fixed.as_slice(),
            )
        };
        if let Some(at) = first {
            day.place(
                at,
                around,
                Block {
                    kind: BlockKind::Rest,
                    starts: Timestamp::EPOCH,
                    minutes: REST_MINUTES,
                    title: title.to_owned(),
                    why,
                    task: None,
                    concept: None,
                    chosen: false,
                    skill: None,
                    course: None,
                },
            );
        }
    }

    for task in &owed {
        let from = day.last_end.unwrap_or(starts);
        day.place(
            from,
            &fixed,
            Block {
                kind: BlockKind::Task,
                starts: Timestamp::EPOCH,
                minutes: task_minutes(task),
                title: task.title.clone(),
                why: owed_why(task, now_ms, today, offset),
                task: Some(task.task.clone()),
                concept: task.concept.clone(),
                chosen: false,
                skill: None,
                course: None,
            },
        );
    }

    // An owed task quiet hours left no room for waits too, and says so.
    for task in &owed {
        if !day.blocks.iter().any(|b| b.task.as_ref() == Some(&task.task)) {
            let due_today = task.due.is_some_and(|due| due.as_millis() < tomorrow_starts);
            waits.push((
                task,
                if due_today {
                    "Due today, and there is no room before bed - do the part that matters"
                        .to_owned()
                } else {
                    "No room before bed tonight".to_owned()
                },
            ));
        }
    }

    let mut from = day.last_end.unwrap_or(study_from).max(study_from);
    if review > 0 {
        day.place(
            from,
            study_around,
            Block {
                kind: BlockKind::Review,
                starts: Timestamp::EPOCH,
                minutes: review,
                title: "Review".to_owned(),
                why: review_why(known, review, tone),
                task: None,
                concept: None,
                chosen: false,
                skill: None,
                course: None,
            },
        );
        from = day.last_end.unwrap_or(from);
    }
    if let Some((concept, name)) = learn {
        day.place(
            from,
            study_around,
            Block {
                kind: BlockKind::Learn,
                starts: Timestamp::EPOCH,
                minutes: LEARN_MINUTES,
                title: name.clone(),
                why: match exam_close {
                    Some(days) => {
                        format!("Next on your path, {} before the exam", days_said(days))
                    }
                    None => "Next on your path".to_owned(),
                },
                task: None,
                concept: Some(concept.clone()),
                chosen: false,
                skill: None,
                course: None,
            },
        );
        from = day.last_end.unwrap_or(from);
    }
    let early_tasks = early;
    for task in early_tasks {
        day.place(
            from,
            study_around,
            Block {
                kind: BlockKind::Task,
                starts: Timestamp::EPOCH,
                minutes: task_minutes(task),
                title: task.title.clone(),
                why: "Due tomorrow, and there is room for it today".to_owned(),
                task: Some(task.task.clone()),
                concept: task.concept.clone(),
                chosen: false,
                skill: None,
                course: None,
            },
        );
        from = day.last_end.unwrap_or(from);
    }

    // ---- revision, on each day of a course's window (ADR-0201) ----
    //
    // After the path and the list, with study's limits: the reader's rules,
    // work hours, bed. Not counted against the study the day was sized for,
    // as practice is not - an exam's date sets it, not the day's room.
    for due in &known.revision {
        let from = day.last_end.unwrap_or(study_from).max(study_from);
        day.place(
            from,
            study_around,
            Block {
                kind: BlockKind::Revise,
                starts: Timestamp::EPOCH,
                minutes: u32::from(due.minutes),
                title: due.title.clone(),
                why: due.why.clone(),
                task: None,
                concept: None,
                chosen: false,
                skill: None,
                course: Some(due.course.clone()),
            },
        );
    }

    // ---- practice, on the days a skill's week needs it (ADR-0172) ----
    //
    // After study and the list, at the time the reader usually practises
    // when that is still ahead; never past bed (`place` cuts at quiet
    // hours), and not counted against the study the day was sized for.
    for due in &known.practice {
        let after = day.last_end.unwrap_or(starts).max(starts);
        let at = due
            .usual
            .map(local)
            .filter(|at| *at > after)
            .unwrap_or_else(|| after.max(after_work.unwrap_or(after)));
        day.place(
            at,
            &around_work,
            Block {
                kind: BlockKind::Practice,
                starts: Timestamp::EPOCH,
                minutes: u32::from(due.minutes),
                title: due.name.clone(),
                why: due.why.clone(),
                task: None,
                concept: None,
                chosen: false,
                skill: Some(due.skill.clone()),
                course: None,
            },
        );
    }

    // Where a waiting task would go if brought back: the first clear time
    // after the day's last block that ends before bed.
    let after = day.last_end.unwrap_or(starts).max(starts);
    let can_wait: Vec<Waiting> = waits
        .into_iter()
        .map(|(task, why)| {
            let minutes = task_minutes(task);
            let at = clear(after, minutes, &fixed);
            let fits = at + i64::from(minutes) * MINUTE <= quiet_from;
            Waiting {
                task: task.task.clone(),
                title: task.title.clone(),
                why,
                back: fits.then(|| Timestamp::from_millis(at)),
            }
        })
        .collect();

    // A rule of the reader's own that held study back is said, so a thinner
    // day is never a mystery (ADR-0183).
    let rule_said = day.held.map(|held| match (held, known.limits.until) {
        (Held::After, Some(minute)) => {
            format!("Study stops at {}, as you asked.", crate::life::clock(i64::from(minute)))
        }
        _ => format!(
            "No study today: you keep {}s free.",
            crate::butler::weekday_name(crate::rules::weekday_index(weekday_of(today)))
        ),
    });
    let mut blocks = day.blocks;
    blocks.sort_by_key(|block| block.starts);

    // ---- who asked to hear from it, and when ----
    //
    // Every time the reader chose, and the start of the day's study when they
    // set a routine that includes today. **Nobody is nudged who never said
    // when**: a reader with no routine and no planned task hears nothing, as
    // the browser's companion never spoke without a routine.
    let mut nudges: Vec<Nudge> = Vec::new();
    if routine_today.is_some() {
        if let Some(first) = blocks.iter().find(|block| {
            block.starts.as_millis() > now_ms
                && matches!(block.kind, BlockKind::Rest | BlockKind::Review | BlockKind::Learn)
        }) {
            nudges.push(Nudge {
                kind: NudgeKind::Study,
                at: first.starts,
                title: first.title.clone(),
                said: first.why.clone(),
                task: None,
                exact: false,
                later: None,
                course: None,
                minutes: None,
            });
        }
    }
    for block in blocks.iter().filter(|block| block.chosen && block.starts.as_millis() > now_ms)
    {
        nudges.push(Nudge {
            kind: NudgeKind::Task,
            at: block.starts,
            title: block.title.clone(),
            said: block.why.clone(),
            task: block.task.clone(),
            // A time the reader gave is the one they meant (ADR-0122).
            exact: block.task.is_some(),
            later: block.task.as_ref().map(|_| later_than(block.starts, utc_offset_minutes)),
            course: None,
            minutes: None,
        });
    }
    // The times the reader gave tasks on the days after today (ADR-0189):
    // the phone rings what it was handed, whether or not the app is opened.
    nudges.extend(ahead(known, today, offset, utc_offset_minutes));
    // The evening before a deadline and the morning of (ADR-0193), the
    // evening one in today's free time: past every block and stretch of work.
    let mut taken: Vec<(i64, i64)> = blocks
        .iter()
        .map(|b| (b.starts.as_millis(), b.ends().as_millis()))
        .chain(known.work_hours.iter().map(|w| (w.starts.as_millis(), w.ends.as_millis())))
        .collect();
    taken.sort_unstable();
    nudges.extend(deadline_reminders(
        known,
        &taken,
        now_ms,
        quiet_from,
        today,
        offset,
        utc_offset_minutes,
    ));
    // What someone owes the reader (ADR-0202): once, on its day.
    nudges.extend(owed_reminders(known, now_ms, quiet_from, today, offset, utc_offset_minutes));
    // The people to get back to (ADR-0194): when the class, the gym or the
    // busy hour they were added in ends, else an hour on, never in sleep.
    //
    // **Every stretch of today, ended or not** - not `blocks`, which holds
    // only what is still ahead. A ring is worked out again on every plan, so
    // a class left out once it is over turns its 11:00 *Class is over* into
    // an 11:15 *Added an hour ago*, and the phone rings twice.
    let mut busy: Vec<(i64, i64, BlockKind)> = known
        .fixed
        .iter()
        .filter(|b| matches!(b.kind, BlockKind::Class | BlockKind::Exercise | BlockKind::Busy))
        .map(|b| {
            let (from, to) = span(b);
            (from, to, b.kind)
        })
        .chain(signals.busy.iter().map(|b| {
            (
                b.from.as_millis().max(midnight),
                b.to.as_millis().min(tomorrow_starts),
                BlockKind::Busy,
            )
        }))
        .filter(|(from, to, _)| to > from && *from < tomorrow_starts && *to > midnight)
        .collect();
    busy.sort_unstable_by_key(|(from, to, _)| (*from, *to));
    let replies = reply_hours(known, &busy, quiet_from, today, offset);
    nudges.extend(crate::get_back::reminders(known.replies, &replies, now_ms, AHEAD_DAYS));
    let get_back_to = crate::get_back::rows(known.replies, &replies, now);
    nudges.sort_by_key(|nudge| nudge.at);

    let said = day_said(&blocks, short, low, long_screen, exam_close, day_off, capacity, tone);

    Plan {
        off: known.off_today,
        blocks,
        said,
        nudges,
        minutes: capacity,
        quiet: false,
        focus: false,
        quiet_from: Some(Timestamp::from_millis(quiet_from)),
        from_notes: Vec::new(),
        wake: known.sleep.wake,
        bed: known.sleep.bed,
        can_wait,
        rule_said,
        said_from: Vec::new(),
        next_from: Vec::new(),
        free: Vec::new(),
        earlier: Vec::new(),
        due_today: Vec::new(),
        due_soon: Vec::new(),
        work_hours: known.work_hours.clone(),
        get_back_to,
        sections: Vec::new(),
    }
}

// ---------------------------------------------------------------------------
// What moved (ADR-0146, plan step M35)

/// The parts of a day the plan is compared in: morning until noon, midday
/// until five, then evening. What moved is said against the plan as it stood
/// when the part began, so the day is re-told at most three times.
pub const MOMENTS: [i64; 2] = [12 * 60, 17 * 60];

/// A fixed thing moving less than this, in minutes, has not moved.
pub const MOVED_FIXED: i64 = 15;

/// A suggested block moving less than this, in minutes, is not worth saying.
pub const MOVED_FLOWING: i64 = 30;

/// Which part of which local day `now` is in: the day, and 0, 1 or 2.
pub fn moment(now: Now, utc_offset_minutes: i16) -> (i64, u8) {
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let local = now.instant().as_millis() + offset;
    let day = local.div_euclid(DAY_MS);
    let minute = local.rem_euclid(DAY_MS) / MINUTE;
    let part = MOMENTS.iter().filter(|m| minute >= **m).count() as u8;
    (day, part)
}

/// One block as a surface showed it: enough to say later that it moved.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Shown {
    /// What it is, across plans: its task, its course, `review`, `learn:` and
    /// the concept, `exercise`, `rest`, or `busy`.
    pub key: String,
    /// Its first line.
    pub title: String,
    /// When it started.
    pub starts: Timestamp,
    /// Whether the reader's life put it there: a time they chose, a class,
    /// the session, a busy time. Only these moving is a reason to re-tell
    /// the day; the rest flows.
    pub fixed: bool,
}

/// The blocks of a plan as a surface would keep them.
pub fn shown(plan: &Plan) -> Vec<Shown> {
    plan.blocks
        .iter()
        .filter(|block| block.kind != BlockKind::Break)
        .map(|block| Shown {
            key: key_of(block),
            // A surface keeps what it was shown: a meeting's name is never
            // in it (ADR-0192, I-87).
            title: if block.kind == BlockKind::Busy {
                "Busy".to_owned()
            } else {
                block.title.clone()
            },
            starts: block.starts,
            fixed: block.chosen || block.is_fixed_life(),
        })
        .collect()
}

fn key_of(block: &Block) -> String {
    match (block.kind, &block.task, &block.concept) {
        (BlockKind::Task, Some(task), _) => format!("task:{}", task.as_str()),
        (BlockKind::Learn, _, Some(concept)) => format!("learn:{}", concept.as_str()),
        (BlockKind::Class, _, _) => format!("class:{}", block.title),
        (BlockKind::Exercise, _, _) => "exercise".to_owned(),
        (BlockKind::Review, _, _) => "review".to_owned(),
        (BlockKind::Rest, _, _) => "rest".to_owned(),
        (BlockKind::Busy, _, _) => "busy".to_owned(),
        _ => format!("{:?}:{}", block.kind, block.title),
    }
}

/// What moved since `before` was shown, in one line, or `None` when nothing
/// the reader's life put in the day moved (ADR-0146).
///
/// A suggested block sliding because time passed is not news; a time the
/// reader chose moving, a class or the session arriving or moving, or the
/// calendar filling up, is - and what it pushed, when that moved half an
/// hour or more, is said after it: *"Essay moved to 6:00 pm, so Review goes
/// to 7:30 pm."*
pub fn moved(
    before: &[Shown],
    plan: &Plan,
    now: Now,
    utc_offset_minutes: i16,
) -> Option<String> {
    if before.is_empty() {
        return None;
    }
    let now_ms = now.instant().as_millis();
    let after = shown(plan);
    let find = |list: &[Shown], key: &str| list.iter().find(|s| s.key == key).cloned();
    let clock_of = |at: Timestamp| {
        crate::life::clock(crate::life::local_minute_of(at, utc_offset_minutes))
    };

    let mut changes: Vec<String> = Vec::new();
    for block in after.iter().filter(|s| s.fixed && s.key != "busy") {
        match find(before, &block.key) {
            Some(was) => {
                let by = (block.starts.as_millis() - was.starts.as_millis()).abs() / MINUTE;
                if by >= MOVED_FIXED {
                    changes.push(format!(
                        "{} moved to {}",
                        block.title,
                        clock_of(block.starts)
                    ));
                }
            }
            None if block.starts.as_millis() > now_ms => {
                changes.push(format!("{} is now at {}", block.title, clock_of(block.starts)));
            }
            None => {}
        }
    }
    let busy_then: Vec<i64> = before
        .iter()
        .filter(|s| s.key == "busy" && s.starts.as_millis() > now_ms)
        .map(|s| s.starts.as_millis())
        .collect();
    if let Some(new) = after.iter().find(|s| {
        s.key == "busy"
            && s.starts.as_millis() > now_ms
            && !busy_then.contains(&s.starts.as_millis())
    }) {
        changes.push(format!("Your calendar is busy from {}", clock_of(new.starts)));
    }
    let first = changes.first()?.clone();

    let pushed = after.iter().filter(|s| !s.fixed).find_map(|block| {
        let was = find(before, &block.key)?;
        let by = (block.starts.as_millis() - was.starts.as_millis()).abs() / MINUTE;
        (was.starts.as_millis() >= now_ms && by >= MOVED_FLOWING)
            .then(|| format!("{} goes to {}", block.title, clock_of(block.starts)))
    });
    let mut said = match pushed {
        Some(pushed) => format!("{first}, so {pushed}."),
        None => format!("{first}. The rest of the day fits around it."),
    };
    match changes.len() {
        1 => {}
        2 => said.push_str(" One more thing moved too."),
        n => said.push_str(&format!(" {} more things moved too.", n - 1)),
    }
    Some(said)
}

/// Which of the reader's rules held study back today (ADR-0183).
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Held {
    /// The day is kept free.
    Off,
    /// Study ran into the time it stops.
    After,
}

/// The timeline as it is built.
struct Day {
    blocks: Vec<Block>,
    quiet_from: i64,
    /// No study block starts before this (ADR-0183).
    study_from: Option<i64>,
    /// No study block runs past this (ADR-0183).
    study_until: Option<i64>,
    /// No study today at all (ADR-0183).
    study_off: bool,
    /// The rule that kept study out or cut it short, if one did.
    held: Option<Held>,
    /// Minutes of work since the last break or gap.
    worked: u32,
    /// Where the last flowing block ended.
    last_end: Option<i64>,
}

impl Day {
    /// Places `block` at the first moment from `from` that is clear of every
    /// block the reader chose, with a break first when fifty minutes of work
    /// have run together, and cut at quiet hours.
    fn place(&mut self, from: i64, fixed: &[(i64, i64)], mut block: Block) {
        // The reader's own limits bind study, and only study (ADR-0183).
        let studies = block.studies();
        if studies && self.study_off {
            self.held = Some(Held::Off);
            return;
        }
        let from = match self.study_from {
            Some(earliest) if studies => from.max(earliest),
            _ => from,
        };
        let until = match self.study_until {
            Some(latest) if studies => self.quiet_from.min(latest),
            _ => self.quiet_from,
        };
        if self.last_end.is_some_and(|end| from >= end + i64::from(BREAK_MINUTES) * MINUTE) {
            // A gap as long as a break is one.
            self.worked = 0;
        }
        let pause = (self.worked >= WORK_BEFORE_BREAK && block.kind != BlockKind::Rest)
            .then(|| clear(from, BREAK_MINUTES, fixed));
        let at = pause.map_or(from, |pause| pause + i64::from(BREAK_MINUTES) * MINUTE);
        let start = clear(at, block.minutes, fixed);
        let minutes = block.minutes.min(minutes_between(start, until));
        // Said only when the rule, not quiet hours, is what cut it.
        if studies
            && minutes < block.minutes
            && until < self.quiet_from
            && minutes_between(start, self.quiet_from) > minutes
        {
            self.held.get_or_insert(Held::After);
        }
        // Nothing is placed that quiet hours would cut to nothing - and so no
        // break is left standing at the end of the evening with nothing after
        // it.
        if minutes < SHORTEST.min(block.minutes) {
            return;
        }
        if let Some(pause) = pause {
            self.blocks.push(Block {
                kind: BlockKind::Break,
                starts: Timestamp::from_millis(pause),
                minutes: BREAK_MINUTES,
                title: "A break".to_owned(),
                why: format!("{BREAK_MINUTES} minutes, after {WORK_BEFORE_BREAK} of work"),
                task: None,
                concept: None,
                chosen: false,
                skill: None,
                course: None,
            });
            self.worked = 0;
        }
        block.starts = Timestamp::from_millis(start);
        block.minutes = minutes;
        let end = start + i64::from(minutes) * MINUTE;
        if block.kind != BlockKind::Rest {
            self.worked += minutes;
        }
        self.last_end = Some(end);
        self.blocks.push(block);
    }
}

/// The first start at or after `at` for `minutes` that overlaps no chosen
/// block.
fn clear(mut at: i64, minutes: u32, fixed: &[(i64, i64)]) -> i64 {
    let length = i64::from(minutes) * MINUTE;
    while let Some((_, end)) =
        fixed.iter().find(|(start, end)| at < *end && at + length > *start)
    {
        at = *end;
    }
    at
}

fn span(block: &Block) -> (i64, i64) {
    let start = block.starts.as_millis();
    (start, start + i64::from(block.minutes) * MINUTE)
}

/// `spans` with every overlap made one, in order: two meetings booked at the
/// same hour take the hour once.
pub(crate) fn merged(spans: &[(i64, i64)]) -> Vec<(i64, i64)> {
    let mut sorted = spans.to_vec();
    sorted.sort_unstable();
    let mut out: Vec<(i64, i64)> = Vec::new();
    for (from, to) in sorted {
        match out.last_mut() {
            Some(last) if from <= last.1 => last.1 = last.1.max(to),
            _ => out.push((from, to)),
        }
    }
    out
}

/// The next five-minute mark at or after `millis`. Every offset in use is a
/// whole number of quarter hours, so a mark in UTC is a mark locally too.
fn mark(millis: i64) -> i64 {
    let step = MARK_MINUTES * MINUTE;
    (millis + step - 1).div_euclid(step) * step
}

/// The day around the people to get back to (ADR-0194).
fn reply_hours<'a>(
    known: &Known<'_>,
    busy: &'a [(i64, i64, BlockKind)],
    quiet_tonight: i64,
    today: i64,
    offset: i64,
) -> crate::get_back::Hours<'a> {
    crate::get_back::Hours {
        busy,
        quiet_tonight,
        wake: known.sleep.wake,
        quiet_from: known.sleep.quiet_from(false),
        today,
        offset,
    }
}

/// A nudge for every time the reader gave a task on the [`AHEAD_DAYS`] after
/// `today` (ADR-0189), by the rule today's chosen blocks follow: inside that
/// day's waking hours, and not cut below [`SHORTEST`] by its bed. Each rings
/// exactly, as today's do (ADR-0122), and carries its own *Later*.
///
/// The reader's usual hours are used for every later day: a short night
/// cannot be known until it has been slept.
fn ahead(known: &Known<'_>, today: i64, offset: i64, utc_offset_minutes: i16) -> Vec<Nudge> {
    let mut out: Vec<Nudge> = known
        .tasks
        .iter()
        .filter_map(|task| task.planned.map(|at| (*task, at)))
        .filter(|(task, at)| {
            let at = at.as_millis();
            (1..=AHEAD_DAYS).any(|day| {
                let midnight = (today + day) * DAY_MS - offset;
                let wakes = midnight + known.sleep.wake * MINUTE;
                let bed = midnight + known.sleep.quiet_from(false) * MINUTE;
                at >= wakes
                    && at < bed
                    && task_minutes(task).min(minutes_between(at, bed)) >= SHORTEST
            })
        })
        .map(|(task, at)| Nudge {
            kind: NudgeKind::Task,
            at,
            title: task.title.clone(),
            said: "At the time you chose".to_owned(),
            task: Some(task.task.clone()),
            exact: true,
            later: Some(later_than(at, utc_offset_minutes)),
            course: None,
            minutes: None,
        })
        .collect();
    out.sort_by(|a, b| a.at.cmp(&b.at).then_with(|| a.task.cmp(&b.task)));
    out
}

/// Where the evening reminder before a deadline aims (ADR-0193): eight in
/// the evening, moved on past anything the day holds then.
pub const DEADLINE_EVENING: i64 = 20 * 60;

/// The morning reminder on a deadline's day (ADR-0193): nine, as + Ask's
/// own morning is, or the reader's waking if that is later.
pub const DEADLINE_MORNING: i64 = crate::intentions::MORNING_MINUTES as i64;

/// The two reminders a deadline gets (ADR-0193): the evening before, in the
/// reader's free time, and the morning of - for every open task with a due
/// time and no reminder time of its own, on today and the [`AHEAD_DAYS`]
/// after it. A task with a `planned` time keeps that one ring and gets none
/// of these; a done task is not open, so nothing is left to ring.
///
/// Free time is read from what the core knows of the day: on today, the
/// evening ring moves past every block the plan holds and every stretch of
/// work; on a later day it keeps eight o'clock, as later days keep the
/// reader's usual hours (ADR-0189), and is moved when that day is planned.
/// Neither ever rings in the reader's sleep hours, nor after the deadline.
/// An evening ring whose time has already gone is not moved on to now: a
/// deadline added at half past nine for tomorrow was just said, and the
/// morning ring is its reminder.
fn deadline_reminders(
    known: &Known<'_>,
    taken: &[(i64, i64)],
    now_ms: i64,
    quiet_tonight: i64,
    today: i64,
    offset: i64,
    utc_offset_minutes: i16,
) -> Vec<Nudge> {
    let mut out: Vec<Nudge> = Vec::new();
    for task in known.tasks.iter().filter(|t| t.planned.is_none()) {
        let Some(due) = task.due else { continue };
        let due_ms = due.as_millis();
        let due_day = (due_ms + offset).div_euclid(DAY_MS);
        let by = match crate::life::due_minute(due, utc_offset_minutes) {
            Some(minute) => format!("At {}.", crate::life::clock(minute)),
            None => "By the end of the day.".to_owned(),
        };
        let in_reach = |day: i64| (today..=today + AHEAD_DAYS).contains(&day);
        let mut ring = |at: i64, title: String| {
            if at > now_ms && at < due_ms {
                let at = Timestamp::from_millis(at);
                out.push(Nudge {
                    kind: NudgeKind::Task,
                    at,
                    title,
                    said: by.clone(),
                    task: Some(task.task.clone()),
                    exact: false,
                    later: Some(later_than(at, utc_offset_minutes)),
                    course: None,
                    minutes: None,
                });
            }
        };

        // The evening before, at the first free moment from eight.
        let eve = due_day - 1;
        if in_reach(eve) {
            let midnight = eve * DAY_MS - offset;
            let bed = if eve == today {
                quiet_tonight
            } else {
                midnight + known.sleep.quiet_from(false) * MINUTE
            };
            let mut at = midnight + DEADLINE_EVENING * MINUTE;
            if eve == today {
                // Spans in time order: one that covers the aim moves it on to
                // its end, and the next may cover that.
                for (from, to) in taken {
                    if *from <= at && at < *to {
                        at = *to;
                    }
                }
            }
            if at < bed {
                ring(at, format!("{} is due tomorrow", task.title));
            }
        }

        // The morning of, never before the reader wakes.
        if in_reach(due_day) {
            let midnight = due_day * DAY_MS - offset;
            let at = midnight + DEADLINE_MORNING.max(known.sleep.wake) * MINUTE;
            ring(at, format!("{} is due today", task.title));
        }
    }
    out.sort_by(|a, b| a.at.cmp(&b.at).then_with(|| a.task.cmp(&b.task)));
    out
}

/// The one ring for each thing someone owes the reader (ADR-0202), in the
/// next [`AHEAD_DAYS`]: the question its title asks, *Did Arjun send the
/// deck?*, at the time it is due from them when one was said and that time
/// is awake, else on the morning of its day as a deadline's morning ring
/// is. A time the reader gave it themselves (*Later*) is its ring instead.
/// Never the evening before: it is not the reader's work to finish.
fn owed_reminders(
    known: &Known<'_>,
    now_ms: i64,
    quiet_tonight: i64,
    today: i64,
    offset: i64,
    utc_offset_minutes: i16,
) -> Vec<Nudge> {
    let mut out: Vec<Nudge> = Vec::new();
    let in_reach =
        |at: i64| (today..=today + AHEAD_DAYS).contains(&(at + offset).div_euclid(DAY_MS));
    for task in known.owed {
        let (at, said) = if let Some(planned) = task.planned {
            if !in_reach(planned.as_millis()) {
                continue;
            }
            (planned.as_millis(), "Tick it if it came.".to_owned())
        } else {
            let Some(due) = task.due else { continue };
            let due_ms = due.as_millis();
            if !in_reach(due_ms) {
                continue;
            }
            let due_day = (due_ms + offset).div_euclid(DAY_MS);
            let midnight = due_day * DAY_MS - offset;
            let morning = midnight + DEADLINE_MORNING.max(known.sleep.wake) * MINUTE;
            let bed = if due_day == today {
                quiet_tonight
            } else {
                midnight + known.sleep.quiet_from(false) * MINUTE
            };
            match crate::life::due_minute(due, utc_offset_minutes) {
                Some(minute) if (morning..bed).contains(&due_ms) => (
                    due_ms,
                    format!("Due at {}. Tick it if it came.", crate::life::clock(minute)),
                ),
                _ => (morning, "Due today. Tick it if it came.".to_owned()),
            }
        };
        if at <= now_ms {
            continue;
        }
        let at = Timestamp::from_millis(at);
        out.push(Nudge {
            kind: NudgeKind::Task,
            at,
            title: task.title.clone(),
            said,
            task: Some(task.task.clone()),
            exact: false,
            later: Some(later_than(at, utc_offset_minutes)),
            course: None,
            minutes: None,
        });
    }
    out.sort_by(|a, b| a.at.cmp(&b.at).then_with(|| a.task.cmp(&b.task)));
    out
}

fn minutes_between(from: i64, to: i64) -> u32 {
    u32::try_from(((to - from) / MINUTE).max(0)).unwrap_or(u32::MAX)
}

pub(crate) fn task_minutes(task: &Task) -> u32 {
    task.minutes.map_or(TASK_MINUTES, u32::from)
}

/// Why a task can wait (ADR-0169): when it is due, and that today is full.
fn wait_why(task: &Task, today: i64, offset: i64) -> String {
    match task.due {
        None => "No date on it, and today is full".to_owned(),
        Some(due) => {
            let day = (due.as_millis() + offset).div_euclid(DAY_MS);
            match day - today {
                1 => "Due tomorrow, and today is full".to_owned(),
                n if n < 7 => format!(
                    "Due {}, and today is full",
                    crate::butler::weekday_name(crate::butler::weekday_of(day))
                ),
                _ => format!("Due {}, and today is full", crate::butler::date_words(day)),
            }
        }
    }
}

/// Why an owed task is first: how late it is, in the list's own words.
fn owed_why(task: &Task, now_ms: i64, today: i64, offset: i64) -> String {
    let days_ago = |at: Timestamp| today - (at.as_millis() + offset).div_euclid(DAY_MS);
    let minutes = i16::try_from(offset / MINUTE).unwrap_or(0);
    let minute = |at: Timestamp| crate::life::due_minute(at, minutes);
    match task.due {
        // The time it is due by, when one was said: "Due 5:00 pm". A task
        // owed because its own time has passed can be due on a later day,
        // and then says which: "Due Friday at 5:00 pm".
        Some(due) if due.as_millis() > now_ms => {
            let ahead = -days_ago(due);
            let on = match ahead {
                0 => None,
                1 => Some("tomorrow".to_owned()),
                2..=6 => Some(
                    crate::butler::weekday_name(crate::butler::weekday_of(today + ahead))
                        .to_owned(),
                ),
                _ => Some(crate::butler::date_words(today + ahead)),
            };
            match (on, minute(due)) {
                (None, Some(m)) => format!("Due {}", crate::life::clock(m)),
                (None, None) => "Due today".to_owned(),
                (Some(on), Some(m)) => format!("Due {on} at {}", crate::life::clock(m)),
                (Some(on), None) => format!("Due {on}"),
            }
        }
        Some(due) => match days_ago(due) {
            d if d <= 0 => match minute(due) {
                Some(m) => format!("Was due at {}", crate::life::clock(m)),
                None => "Was due earlier today".to_owned(),
            },
            1 => "Was due yesterday".to_owned(),
            d => format!("Was due {d} days ago"),
        },
        None => match task.planned.map(days_ago) {
            Some(1) => "You meant to do this yesterday".to_owned(),
            Some(d) if d > 1 => format!("You meant to do this {d} days ago"),
            _ => "You meant to do this earlier today".to_owned(),
        },
    }
}

fn review_why(known: &Known<'_>, minutes: u32, tone: Tone) -> String {
    let cards = if known.due_cards == 1 {
        "1 card due".to_owned()
    } else {
        format!("{} cards due", known.due_cards)
    };
    let capped = minutes < known.review_minutes;
    let amount = if capped {
        format!("{cards}; {minutes} minutes of them is enough for today")
    } else {
        format!("{cards}, about {minutes} minutes")
    };
    match (&known.slipping, tone) {
        (Some(name), Tone::Plain) => format!("{name} is slipping. {amount}"),
        (Some(name), Tone::Warm) => format!("This is what holds {name}. {amount}"),
        (Some(name), Tone::Roast) => format!("{name} is leaving. {amount}"),
        (None, _) => amount,
    }
}

fn rest_why(screen: u32, top: Option<&AppUse>, tone: Tone) -> String {
    let time = spoken(screen);
    if let Some(app) = top {
        let part = spoken(app.minutes).to_lowercase();
        return match tone {
            Tone::Plain => format!(
                "{time} on screens today, {part} of it in {}. Ten minutes away from them first.",
                app.name
            ),
            Tone::Warm => format!(
                "{time} on screens already, {part} in {} - ten minutes away first.",
                app.name
            ),
            Tone::Roast => {
                format!("{time} of screen, {part} in {}. Go and look at something far away.", app.name)
            }
        };
    }
    match tone {
        Tone::Plain => format!("{time} on screens today. Ten minutes away from them first."),
        Tone::Warm => {
            format!("{time} on screens already today - ten minutes away from them first.")
        }
        Tone::Roast => format!("{time} of screen today. Go and look at something far away."),
    }
}

fn walk_why(steps: u32, tone: Tone) -> String {
    let steps = if steps == 1 { "1 step".to_owned() } else { format!("{steps} steps") };
    match tone {
        Tone::Plain => format!("{steps} so far today. Ten minutes on your feet first."),
        Tone::Warm => format!("{steps} so far today - a short walk first, then the rest."),
        Tone::Roast => format!("{steps} today. Your chair has done more work than you."),
    }
}

fn late(tone: Tone) -> String {
    match tone {
        Tone::Plain => "It is late. Nothing more is planned tonight.".to_owned(),
        Tone::Warm => {
            "It is late - nothing more tonight. Sleep is part of this too.".to_owned()
        }
        Tone::Roast => "It is late. Whatever it is, it can wait for daylight.".to_owned(),
    }
}

/// One sentence for the day. **The reason the day changed leads**, when it
/// changed: a reader handed a lighter plan should be told why, or they will
/// think the app has lost track.
#[allow(clippy::too_many_arguments)]
fn day_said(
    blocks: &[Block],
    short: bool,
    low: bool,
    long_screen: Option<u32>,
    exam_close: Option<i64>,
    day_off: bool,
    capacity: u32,
    tone: Tone,
) -> Option<String> {
    let work: Vec<&Block> = blocks
        .iter()
        .filter(|block| !matches!(block.kind, BlockKind::Break | BlockKind::Rest))
        .filter(|block| !block.is_fixed_life())
        .collect();
    let minutes: u32 = work.iter().map(|block| block.minutes).sum();

    if work.is_empty() {
        return day_off.then(|| match tone {
            Tone::Plain => "Not one of your days. Nothing is planned.".to_owned(),
            Tone::Warm => {
                "Not one of your days - nothing is planned, and that is the plan.".to_owned()
            }
            Tone::Roast => "Day off. The app has nothing for you, on purpose.".to_owned(),
        });
    }

    let things =
        if work.len() == 1 { "One thing".to_owned() } else { format!("{} things", work.len()) };
    Some(if short {
        match tone {
            Tone::Plain => {
                format!("A short night, so a lighter day: {capacity} minutes of study.")
            }
            Tone::Warm => {
                format!("You slept badly, so today is lighter - {capacity} minutes, and that is enough.")
            }
            Tone::Roast => format!("Short night. Lighter day: {capacity} minutes, no heroics."),
        }
    } else if low {
        match tone {
            Tone::Plain => {
                format!("Yesterday felt low, so a lighter day: {capacity} minutes of study.")
            }
            Tone::Warm => {
                format!(
                    "Yesterday was hard, so today is lighter - {capacity} minutes is plenty."
                )
            }
            Tone::Roast => format!("Rough yesterday. Lighter today: {capacity} minutes."),
        }
    } else if let Some(screen) = long_screen {
        let time = spoken(screen);
        match tone {
            Tone::Plain => format!("{time} on screens already, so a rest comes first."),
            Tone::Warm => format!("{time} on screens already - a rest first, then the rest."),
            Tone::Roast => format!("{time} of screen already. Rest first, then work."),
        }
    } else if let Some(days) = exam_close {
        let left = days_said(days);
        match tone {
            Tone::Plain => {
                format!("{left} to the exam, so a little more today: {capacity} minutes.")
            }
            Tone::Warm => format!("{left} to go, so a little more today - {capacity} minutes."),
            Tone::Roast => {
                format!("{left} to the exam. {capacity} minutes today, then you may rest.")
            }
        }
    } else if day_off {
        format!("Not one of your days, so only what is due: {things}, about {minutes} minutes.")
    } else {
        match tone {
            Tone::Plain => format!("{things} planned, about {minutes} minutes."),
            Tone::Warm => format!("{things} today, about {minutes} minutes - one at a time."),
            Tone::Roast => format!("{things}, {minutes} minutes. You have done harder."),
        }
    })
}

fn days_said(days: i64) -> String {
    match days {
        0 => "Hours".to_owned(),
        1 => "A day".to_owned(),
        d => format!("{d} days"),
    }
}

/// "45 minutes", "An hour", "4 hours and 20 minutes" - as `drift::say` says
/// time, so the browser and the plan speak alike.
fn spoken(minutes: u32) -> String {
    if minutes < 60 {
        return format!("{minutes} minutes");
    }
    match (minutes / 60, minutes % 60) {
        (1, 0) => "An hour".to_owned(),
        (1, rest) => format!("An hour and {rest} minutes"),
        (hours, 0) => format!("{hours} hours"),
        (hours, rest) => format!("{hours} hours and {rest} minutes"),
    }
}

// ---------------------------------------------------------------------------
// Now and next, free stretches, and what today already held (ADR-0191)

/// A stretch with nothing planned this long or longer, before the next
/// thing, is said: *"Free until 4:00"* (the redo's Today, ADR-0191). Shorter
/// gaps are the ordinary space between things and are not worth a line.
pub const FREE_MINUTES: i64 = 75;

/// A stretch of today with nothing planned in it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Free {
    /// When it starts: now, or the end of the thing before it.
    pub from: Timestamp,
    /// When the next thing starts.
    pub until: Timestamp,
    /// *"Free until 4:00"*.
    pub said: String,
}

/// How a row today already held reads.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Mark {
    /// Ticked: a task done, a session logged.
    Done,
    /// A class the reader marked, attended or missed.
    Marked,
    /// A class or session that ended unmarked: *"Did you go?"*
    Asked,
    /// A weekly thing nobody marks, which has simply passed.
    Passed,
}

impl Mark {
    /// The mark's name on the wire.
    pub fn name(self) -> &'static str {
        match self {
            Mark::Done => "done",
            Mark::Marked => "marked",
            Mark::Asked => "asked",
            Mark::Passed => "passed",
        }
    }
}

/// A row today already held.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Earlier {
    /// The row, as it stood or as it was done.
    pub block: Block,
    /// How it reads now.
    pub mark: Mark,
}

/// What a tick on a row writes. Only these three kinds can be ticked, each
/// with an op that already exists; review, learn, practice, busy, rest and
/// breaks have nothing to mark.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Tick {
    /// `TaskDone { done: true }`, which `done: false` undoes.
    TaskDone,
    /// `ClassMarked { attended: true }`: the reader was there.
    ClassMarked,
    /// `ExerciseLogged` with the block's minutes.
    ExerciseLogged,
}

impl Tick {
    /// The tick's name on the wire.
    pub fn name(self) -> &'static str {
        match self {
            Tick::TaskDone => "task_done",
            Tick::ClassMarked => "class_marked",
            Tick::ExerciseLogged => "exercise_logged",
        }
    }
}

impl Block {
    /// What ticking this row writes, or `None` when it cannot be ticked.
    ///
    /// A class is marked only once it has begun: a mark made before it is
    /// not attendance, and `earlier` would not count it for the class - which
    /// would then ask *"Did you go?"* and take a second mark for one class.
    pub fn tick(&self, now: Now) -> Option<Tick> {
        match self.kind {
            BlockKind::Task if self.task.is_some() => Some(Tick::TaskDone),
            BlockKind::Class if self.course.is_some() && self.starts <= now.instant() => {
                Some(Tick::ClassMarked)
            }
            BlockKind::Exercise => Some(Tick::ExerciseLogged),
            _ => None,
        }
    }
}

fn local_minute(at: i64, offset: i64) -> i64 {
    (at + offset).rem_euclid(DAY_MS) / MINUTE
}

fn hour12(minute: i64) -> (i64, i64) {
    let (h, m) = (minute / 60, minute % 60);
    let h12 = match h % 12 {
        0 => 12,
        h => h,
    };
    (h12, m)
}

/// A time in a sentence: *"11"*, *"4:30"*. Always later today, beside a
/// timeline that shows the full times, so no am or pm.
fn said_clock(at: i64, offset: i64) -> String {
    let (h, m) = hour12(local_minute(at, offset));
    if m == 0 {
        format!("{h}")
    } else {
        format!("{h}:{m:02}")
    }
}

/// A time on a free line: *"4:00"*.
fn free_clock(at: i64, offset: i64) -> String {
    let (h, m) = hour12(local_minute(at, offset));
    format!("{h}:{m:02}")
}

/// [`free_clock`] for a caller holding the offset in minutes: the end of a
/// work stretch, *"At work until 6:00"* (ADR-0192).
pub(crate) fn free_clock_at(at: i64, utc_offset_minutes: i16) -> String {
    free_clock(at, i64::from(utc_offset_minutes) * MINUTE)
}

fn capitalised(said: String) -> String {
    let mut chars = said.chars();
    match chars.next() {
        Some(first) => first.to_uppercase().chain(chars).collect(),
        None => said,
    }
}

/// The block to lead with from each instant it changes, starting at `now`:
/// the first block in the day's order that [acts](Block::acts) and has not
/// ended, or `None` once none is left. It changes only when that block ends,
/// so the instants are `now` and the ends of the blocks that act.
///
/// One answer for every surface that shows "next" - the home-screen widget
/// first (ADR-0177, M21) - so none of them picks it in its own language.
pub fn next_from(blocks: &[Block], now: Now) -> Vec<(Timestamp, Option<usize>)> {
    let now_ms = now.instant().as_millis();
    let next_at = |at: i64| blocks.iter().position(|b| b.acts() && b.ends().as_millis() > at);
    let mut instants: Vec<i64> = blocks
        .iter()
        .filter(|b| b.acts())
        .map(|b| b.ends().as_millis())
        .filter(|at| *at > now_ms)
        .collect();
    instants.push(now_ms);
    instants.sort_unstable();
    instants.dedup();
    let mut out: Vec<(Timestamp, Option<usize>)> = Vec::new();
    for at in instants {
        let next = next_at(at);
        if out.last().is_some_and(|(_, last)| *last == next) {
            continue;
        }
        out.push((Timestamp::from_millis(at), next));
    }
    out
}

/// The sentence for each stretch of what is left of today (ADR-0191): what
/// is on now and what comes next, said again at every instant either
/// changes, until bed.
///
/// - Something on now, something after: *"Review now, then Physics at 11."*
/// - Something on now, nothing after it: *"Review now."*
/// - Nothing on, the next thing at least [`FREE_MINUTES`] away: *"Free until
///   4:00, then Gym."*; nearer: *"Gym at 4."*
/// - At work with nothing on (ADR-0192): *"At work until 6:00, then Gym at
///   6:30."*, or the next meeting inside work, *"Busy at 11."* **Never
///   "Free until" inside work hours.** Work about to start is next like any
///   other thing: *"Free until 9:00, then work."*
///
/// A break is never "next": the thing after it is what the reader is waiting
/// for. Nothing at all left says nothing, and the day's sentence stands.
pub fn now_and_next(
    blocks: &[Block],
    work: &[WorkStretch],
    now: Now,
    quiet_from: Timestamp,
    utc_offset_minutes: i16,
) -> Vec<(Timestamp, String)> {
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let now_ms = now.instant().as_millis();
    let quiet = quiet_from.as_millis();
    let mut instants: Vec<i64> = vec![now_ms];
    let edges = blocks
        .iter()
        .flat_map(|b| [b.starts.as_millis(), b.ends().as_millis()])
        .chain(work.iter().flat_map(|w| [w.starts.as_millis(), w.ends.as_millis()]));
    for at in edges {
        if at > now_ms && at < quiet {
            instants.push(at);
        }
    }
    instants.sort_unstable();
    instants.dedup();
    let mut out: Vec<(Timestamp, String)> = Vec::new();
    for at in instants {
        let on =
            blocks.iter().find(|b| b.starts.as_millis() <= at && b.ends().as_millis() > at);
        let at_work =
            work.iter().find(|w| w.starts.as_millis() <= at && at < w.ends.as_millis());
        let next_block = blocks.iter().find(|b| {
            let starts = b.starts.as_millis();
            starts > at && starts < quiet && b.kind != BlockKind::Break
        });
        let next_work =
            work.iter().map(|w| w.starts.as_millis()).filter(|s| *s > at && *s < quiet).min();
        // What comes next: a block, or work when it starts first.
        let work_word = if at_work.is_some() { "work again" } else { "work" };
        let next: Option<(&str, i64)> = match (next_block, next_work) {
            (Some(b), Some(w)) if w < b.starts.as_millis() => Some((work_word, w)),
            (Some(b), _) => Some((b.title.as_str(), b.starts.as_millis())),
            (None, Some(w)) => Some((work_word, w)),
            (None, None) => None,
        };
        let said = if let Some(on) = on {
            match next {
                Some((title, starts)) => {
                    format!("{} now, then {title} at {}.", on.title, said_clock(starts, offset))
                }
                None => format!("{} now.", on.title),
            }
        } else if let Some(stretch) = at_work {
            let ends = stretch.ends.as_millis();
            let until = free_clock(ends, offset);
            match next {
                Some((title, starts)) if starts < ends => {
                    format!("{title} at {}.", said_clock(starts, offset))
                }
                Some((title, starts)) => {
                    format!(
                        "At work until {until}, then {title} at {}.",
                        said_clock(starts, offset)
                    )
                }
                None => format!("At work until {until}."),
            }
        } else {
            match next {
                Some((title, starts)) if starts - at >= FREE_MINUTES * MINUTE => {
                    format!("Free until {}, then {title}.", free_clock(starts, offset))
                }
                Some((title, starts)) => format!("{title} at {}.", said_clock(starts, offset)),
                None => continue,
            }
        };
        let said = capitalised(said);
        if out.last().is_some_and(|(_, last)| *last == said) {
            continue;
        }
        out.push((Timestamp::from_millis(at), said));
    }
    out
}

/// The stretches of at least [`FREE_MINUTES`] with nothing planned, from now
/// to the last thing before bed (ADR-0191). The evening after the last thing
/// is not a gap: nothing is waiting at its end. Work hours are never free
/// (ADR-0192): a stretch ends where work begins.
pub fn free_stretches(
    blocks: &[Block],
    work: &[WorkStretch],
    now: Now,
    quiet_from: Timestamp,
    utc_offset_minutes: i16,
) -> Vec<Free> {
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let quiet = quiet_from.as_millis();
    let mut cursor = now.instant().as_millis();
    let mut taken: Vec<(i64, i64)> = blocks
        .iter()
        .map(|b| (b.starts.as_millis(), b.ends().as_millis()))
        .chain(work.iter().map(|w| (w.starts.as_millis(), w.ends.as_millis())))
        .collect();
    taken.sort_unstable();
    let mut out = Vec::new();
    for (starts, ends) in taken {
        if starts >= quiet {
            break;
        }
        if starts - cursor >= FREE_MINUTES * MINUTE {
            out.push(Free {
                from: Timestamp::from_millis(cursor),
                until: Timestamp::from_millis(starts),
                said: format!("Free until {}", free_clock(starts, offset)),
            });
        }
        cursor = cursor.max(ends);
    }
    out
}

/// What today already held, gathered by `Session` (ADR-0191).
pub struct Past<'a> {
    /// Tasks done, any day; only today's are kept.
    pub done: &'a [&'a Task],
    /// Everything the reader's week puts in today, ended or not: classes and
    /// the session not yet logged ([`Known::fixed`]).
    pub fixed: &'a [Block],
    /// When each course's recent classes were marked, a pair per mark.
    pub marked: Vec<(crate::ids::CourseId, Timestamp)>,
    /// Sessions logged, with their minutes.
    pub sessions: &'a [(Timestamp, u16)],
    /// What a logged session is called: *"Gym"*.
    pub exercise: &'a str,
}

/// The rows today already held, in time order (ADR-0191): tasks done today,
/// sessions logged today, a class the reader marked once it began, and
/// classes and a session that ended unmarked - asked about, never assumed.
pub fn earlier(past: &Past<'_>, now: Now, utc_offset_minutes: i16) -> Vec<Earlier> {
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let now_ms = now.instant().as_millis();
    let midnight = (now_ms + offset).div_euclid(DAY_MS) * DAY_MS - offset;
    let today = |at: i64| at >= midnight && at <= now_ms;
    let mut out: Vec<Earlier> = Vec::new();
    for task in past.done {
        let Some(at) = task.done_at.map(|t| t.as_millis()).filter(|at| today(*at)) else {
            continue;
        };
        out.push(Earlier {
            block: Block {
                kind: BlockKind::Task,
                starts: Timestamp::from_millis(at),
                minutes: task_minutes(task),
                title: task.title.clone(),
                why: "Done".to_owned(),
                task: Some(task.task.clone()),
                concept: task.concept.clone(),
                chosen: task.planned.is_some(),
                skill: None,
                course: None,
            },
            mark: Mark::Done,
        });
    }
    for (at, minutes) in past.sessions {
        let at = at.as_millis();
        if !today(at) {
            continue;
        }
        out.push(Earlier {
            block: Block {
                kind: BlockKind::Exercise,
                starts: Timestamp::from_millis(
                    (at - i64::from(*minutes) * MINUTE).max(midnight),
                ),
                minutes: u32::from(*minutes),
                title: past.exercise.to_owned(),
                why: "Done".to_owned(),
                task: None,
                concept: None,
                chosen: false,
                skill: None,
                course: None,
            },
            mark: Mark::Done,
        });
    }
    for block in past.fixed {
        let starts = block.starts.as_millis();
        // A mark belongs to the class it follows: from this class's start to
        // the next class of the same course today. A course that meets at 9
        // and at 3 keeps the morning's question when only the afternoon is
        // marked, and its answer when both are.
        let next = block.course.as_ref().and_then(|course| {
            past.fixed
                .iter()
                .filter(|b| b.course.as_ref() == Some(course) && b.starts.as_millis() > starts)
                .map(|b| b.starts.as_millis())
                .min()
        });
        let marked = block.course.as_ref().is_some_and(|course| {
            past.marked.iter().any(|(c, at)| {
                let at = at.as_millis();
                c == course && at >= starts && next.map_or(true, |n| at < n) && today(at)
            })
        });
        let ended = block.ends().as_millis() <= now_ms;
        let mark = match block.kind {
            BlockKind::Class if marked => Mark::Marked,
            BlockKind::Class if ended && block.course.is_some() => Mark::Asked,
            BlockKind::Exercise if ended => Mark::Asked,
            _ if ended => Mark::Passed,
            _ => continue,
        };
        out.push(Earlier { block: block.clone(), mark });
    }
    out.sort_by(|a, b| {
        a.block.starts.cmp(&b.block.starts).then_with(|| a.block.title.cmp(&b.block.title))
    });
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::op::Weekday;

    const HOUR: i64 = 3_600_000;

    /// India, for the reason `todo.rs` uses it: a half-hour offset is where
    /// midnight arithmetic quietly goes wrong.
    const IST: i16 = 330;

    /// Day 20 of the epoch was a Wednesday.
    const WEDNESDAY: i64 = 20;

    fn local(day: i64, hour: i64, minute: i64) -> i64 {
        day * DAY_MS + hour * HOUR + minute * MINUTE - i64::from(IST) * MINUTE
    }

    fn now(day: i64, hour: i64, minute: i64) -> Now {
        Now::at(Timestamp::from_millis(local(day, hour, minute)))
    }

    fn task(id: &str, due: Option<i64>, planned: Option<i64>, minutes: Option<u16>) -> Task {
        Task {
            task: TaskId::new(id),
            title: format!("Task {id}"),
            due: due.map(Timestamp::from_millis),
            planned: planned.map(Timestamp::from_millis),
            minutes,
            concept: None,
            source: None,
            done: false,
            done_at: None,
            repeat: None,
            times_done: 0,
            first: None,
            made: Timestamp::from_millis(0),
        }
    }

    fn known<'a>(routine: Option<&'a Routine>, tasks: &'a [&'a Task]) -> Known<'a> {
        Known {
            routine,
            tasks,
            replies: &[],
            owed: &[],
            off_today: false,
            due_cards: 20,
            review_minutes: 10,
            slipping: None,
            next: Some((ConceptId::new("gmat/ratio"), "Ratios".to_owned())),
            days_to_exam: None,
            tone: Tone::Plain,
            low_evening: false,
            sizing: crate::life::Sizing::default(),
            fixed: Vec::new(),
            sleep: crate::rest::Hours::USUAL,
            practice: Vec::new(),
            revision: Vec::new(),
            limits: Limits::default(),
            work_hours: Vec::new(),
        }
    }

    fn evenings() -> Routine {
        Routine { days: vec![Weekday::Wed], hour: 19, minutes: 60 }
    }

    fn kinds(plan: &Plan) -> Vec<BlockKind> {
        plan.blocks.iter().map(|block| block.kind).collect()
    }

    fn at(block: &Block) -> i64 {
        block.starts.as_millis()
    }

    #[test]
    fn study_waits_for_the_routines_hour_and_is_nudged_there() {
        assert_eq!(weekday_of(WEDNESDAY), Weekday::Wed);
        let routine = evenings();
        let plan =
            plan(&known(Some(&routine), &[]), Signals::default(), now(WEDNESDAY, 10, 2), IST);

        assert_eq!(kinds(&plan), vec![BlockKind::Review, BlockKind::Learn]);
        assert_eq!(at(&plan.blocks[0]), local(WEDNESDAY, 19, 0));
        assert_eq!(plan.blocks[0].why, "20 cards due, about 10 minutes");
        assert_eq!(at(&plan.blocks[1]), local(WEDNESDAY, 19, 10));
        assert_eq!(plan.blocks[1].title, "Ratios");
        assert_eq!(plan.minutes, 60);
        assert_eq!(plan.nudges.len(), 1);
        assert_eq!(plan.nudges[0].at.as_millis(), local(WEDNESDAY, 19, 0));
        assert_eq!(plan.said.as_deref(), Some("2 things planned, about 25 minutes."));
    }

    #[test]
    fn a_full_evening_says_what_can_wait_and_never_what_is_due_today() {
        // 20:00 with bed at 23:00: three free hours. Owed: a task due today
        // (90 min), and three meant for yesterday - no date, due Friday,
        // due tomorrow. With breaks, four hours of work will not fit.
        let today = local(WEDNESDAY, 21, 0);
        let yesterday = local(WEDNESDAY - 1, 18, 0);
        let a = task("a", Some(today), None, Some(90));
        let b = task("b", None, Some(yesterday), Some(60));
        let c = task("c", Some(local(WEDNESDAY + 2, 17, 0)), Some(yesterday), Some(60));
        let d = task("d", Some(local(WEDNESDAY + 1, 17, 0)), Some(yesterday), Some(30));
        let tasks = [&a, &b, &c, &d];
        let plan = plan(&known(None, &tasks), Signals::default(), now(WEDNESDAY, 20, 0), IST);

        let waiting: Vec<(&str, &str)> =
            plan.can_wait.iter().map(|w| (w.task.as_str(), w.why.as_str())).collect();
        assert_eq!(
            waiting,
            vec![
                ("b", "No date on it, and today is full"),
                ("c", "Due Friday, and today is full"),
            ],
            "no date first, then the latest date - until the rest fits"
        );
        let placed: Vec<&str> =
            plan.blocks.iter().filter_map(|b| b.task.as_ref()).map(TaskId::as_str).collect();
        assert_eq!(placed, vec!["a", "d"], "due today and due tomorrow stay");
        assert!(
            plan.can_wait.iter().all(|w| w.back.is_none()),
            "and nothing more fits before bed, so nothing offers to come back"
        );
        assert_eq!(plan.can_wait_said().as_deref(), Some("2 things can wait, so today fits."));
    }

    #[test]
    fn a_waiting_task_has_a_time_to_come_back_to_and_due_today_never_waits() {
        // Ten hours due today and an hour meant for yesterday, from 10:00
        // with thirteen hours before bed: the hour waits, and could come back
        // at 20:00, after the day's work.
        let big = task("big", Some(local(WEDNESDAY, 22, 0)), None, Some(600));
        let late = task("late", None, Some(local(WEDNESDAY - 1, 9, 0)), Some(60));
        let tasks = [&big, &late];
        let full = plan(&known(None, &tasks), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert_eq!(full.can_wait.len(), 1);
        assert_eq!(full.can_wait[0].task.as_str(), "late");
        assert_eq!(
            full.can_wait[0].back.map(Timestamp::as_millis),
            Some(local(WEDNESDAY, 20, 0))
        );
        assert!(full
            .blocks
            .iter()
            .any(|b| b.task.as_ref().is_some_and(|t| t.as_str() == "big")));

        // A day with room: nothing waits.
        let small = task("small", None, Some(local(WEDNESDAY - 1, 9, 0)), Some(30));
        let tasks = [&small];
        let roomy = plan(&known(None, &tasks), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert!(roomy.can_wait.is_empty());
        assert_eq!(roomy.can_wait_said(), None);
    }

    #[test]
    fn a_skill_due_today_is_placed_at_its_usual_time_with_its_skill() {
        let mut k = known(None, &[]);
        k.practice = vec![crate::practice::Due {
            skill: crate::ids::SkillId::new("g"),
            name: "Guitar".to_owned(),
            minutes: 30,
            why: "2 of 3 this week, from your plan for it".to_owned(),
            usual: Some(18 * 60),
        }];
        let day = plan(&k, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        let block =
            day.blocks.iter().find(|b| b.kind == BlockKind::Practice).expect("practice placed");
        assert_eq!(at(block), local(WEDNESDAY, 18, 0), "at the usual time, still ahead");
        assert_eq!(block.minutes, 30);
        assert_eq!(block.skill.as_ref().map(crate::ids::SkillId::as_str), Some("g"));
        assert_eq!(block.source(false), Some("Your practice plan"));

        // In the evening, past the usual time: straight after what is there.
        let late = plan(&k, Signals::default(), now(WEDNESDAY, 21, 0), IST);
        let block = late.blocks.iter().find(|b| b.kind == BlockKind::Practice).expect("placed");
        assert!(at(block) >= local(WEDNESDAY, 21, 0));
        // At 22:50, half an hour does not fit before bed: nothing is placed.
        let bed = plan(&k, Signals::default(), now(WEDNESDAY, 22, 50), IST);
        assert!(bed.blocks.iter().all(|b| b.kind != BlockKind::Practice));
    }

    #[test]
    fn a_course_exam_ahead_puts_its_revision_on_the_day_as_study() {
        let mut k = known(None, &[]);
        k.revision = vec![crate::revision::Due {
            course: crate::ids::CourseId::new("phy"),
            title: "Physics: practice questions".to_owned(),
            minutes: 45,
            why:
                "5 days to the Physics exam. Answering questions sticks better than rereading."
                    .to_owned(),
            days: 5,
        }];
        let day = plan(&k, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        let block = day.blocks.iter().find(|b| b.kind == BlockKind::Revise).expect("placed");
        assert_eq!(block.title, "Physics: practice questions");
        assert_eq!(block.minutes, 45);
        assert_eq!(block.course.as_ref().map(crate::ids::CourseId::as_str), Some("phy"));
        assert!(block.studies(), "Study mode offers itself, and study's limits apply");
        assert!(!block.acts(), "nothing to press: a session done is not recorded");
        assert_eq!(block.source(false), Some("Your exam dates"));
        assert!(at(block) >= local(WEDNESDAY, 10, 0));

        // A rule of no study after 9 pm keeps it off a late evening.
        k.limits.until = Some(21 * 60);
        let late = plan(&k, Signals::default(), now(WEDNESDAY, 20, 50), IST);
        assert!(late.blocks.iter().all(|b| b.kind != BlockKind::Revise));
        // And nothing goes past bed.
        k.limits.until = None;
        let bed = plan(&k, Signals::default(), now(WEDNESDAY, 22, 40), IST);
        assert!(bed.blocks.iter().all(|b| b.kind != BlockKind::Revise));
    }

    #[test]
    fn nobody_is_nudged_who_never_said_when() {
        let plan = plan(&known(None, &[]), Signals::default(), now(WEDNESDAY, 10, 2), IST);
        assert!(!plan.blocks.is_empty(), "the plan is there to read");
        assert!(
            plan.nudges.is_empty(),
            "but with no routine and no chosen time, nothing speaks"
        );
        assert_eq!(
            at(&plan.blocks[0]),
            local(WEDNESDAY, 10, 5),
            "on the next five-minute mark"
        );
        assert_eq!(plan.minutes, NO_ROUTINE_MINUTES);
    }

    /// The nudges about one task.
    fn about<'a>(plan: &'a Plan, id: &str) -> Vec<&'a Nudge> {
        plan.nudges.iter().filter(|n| n.task == Some(TaskId::new(id))).collect()
    }

    #[test]
    fn a_time_given_for_a_later_day_rings_without_the_app_being_opened() {
        // Set on Monday for Wednesday at six (ADR-0189). The phone rings what
        // it was last handed, so Monday's list must already hold it.
        let monday = WEDNESDAY - 2;
        let wednesday_six = local(WEDNESDAY, 18, 0);
        let tasks = [task("call", None, Some(wednesday_six), Some(10))];
        let open: Vec<&Task> = tasks.iter().collect();
        let plan = plan(&known(None, &open), Signals::default(), now(monday, 9, 0), IST);

        let found = about(&plan, "call");
        assert_eq!(found.len(), 1, "{:?}", plan.nudges);
        let nudge = found[0];
        assert_eq!(nudge.at.as_millis(), wednesday_six);
        assert_eq!(nudge.kind, NudgeKind::Task);
        assert!(nudge.exact, "a time the reader gave rings on it (ADR-0122)");
        assert_eq!(nudge.later, Some(later_than(nudge.at, IST)));
        assert_eq!(nudge.title, "Task call");
        assert!(
            !plan.blocks.iter().any(|b| b.task == Some(TaskId::new("call"))),
            "Wednesday's task is rung, not planned into Monday"
        );
    }

    #[test]
    fn later_days_reach_six_ahead_and_no_further() {
        let tasks = [
            task("sixth", None, Some(local(WEDNESDAY + 6, 18, 0)), None),
            task("seventh", None, Some(local(WEDNESDAY + 7, 18, 0)), None),
        ];
        let open: Vec<&Task> = tasks.iter().collect();
        let plan = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 9, 0), IST);
        assert_eq!(about(&plan, "sixth").len(), 1);
        assert!(about(&plan, "seventh").is_empty(), "the next open hands it over");
    }

    #[test]
    fn a_later_day_keeps_its_quiet_hours() {
        let thursday = WEDNESDAY + 1;
        let tasks = [
            task("late", None, Some(local(thursday, 23, 30)), None),
            task("early", None, Some(local(thursday, 6, 30)), None),
            task("edge", None, Some(local(thursday, 22, 58)), None),
            task("morning", None, Some(local(thursday, 7, 0)), None),
        ];
        let open: Vec<&Task> = tasks.iter().collect();
        let plan = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 9, 0), IST);
        assert!(about(&plan, "late").is_empty(), "after bed, as today");
        assert!(about(&plan, "early").is_empty(), "before waking, as today");
        assert!(about(&plan, "edge").is_empty(), "cut below five minutes by bed, as today");
        assert_eq!(about(&plan, "morning").len(), 1);
    }

    #[test]
    fn after_bed_tonight_tomorrows_times_still_ring() {
        let tasks = [task("tomorrow", None, Some(local(WEDNESDAY + 1, 8, 0)), None)];
        let open: Vec<&Task> = tasks.iter().collect();
        let tonight =
            plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 23, 30), IST);
        assert!(tonight.quiet && tonight.blocks.is_empty());
        assert_eq!(about(&tonight, "tomorrow").len(), 1);
    }

    #[test]
    fn a_time_today_is_nudged_once() {
        let tasks = [task("today", None, Some(local(WEDNESDAY, 18, 0)), None)];
        let open: Vec<&Task> = tasks.iter().collect();
        let plan = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 9, 0), IST);
        assert_eq!(about(&plan, "today").len(), 1, "{:?}", plan.nudges);
    }

    #[test]
    fn a_bed_after_midnight_still_counts_as_that_days_evening() {
        // Bed at half past midnight: Thursday's 00:15 belongs to Wednesday's
        // waking hours, so a time there on a later day rings.
        let tasks = [task("night", None, Some(local(WEDNESDAY + 2, 0, 15)), None)];
        let open: Vec<&Task> = tasks.iter().collect();
        let mut late = known(None, &open);
        late.sleep = crate::rest::Hours::of(30, 8 * 60, crate::rest::HoursFrom::Said);
        let plan = plan(&late, Signals::default(), now(WEDNESDAY, 9, 0), IST);
        assert_eq!(about(&plan, "night").len(), 1);
    }

    #[test]
    fn reviews_are_capped_and_the_rest_waits_for_tomorrow() {
        let mut k = known(None, &[]);
        k.review_minutes = 90;
        k.due_cards = 180;
        let routine = Routine { days: vec![Weekday::Wed], hour: 9, minutes: 120 };
        k.routine = Some(&routine);
        let plan = plan(&k, Signals::default(), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(plan.blocks[0].minutes, MOST_REVIEW_MINUTES);
        assert_eq!(plan.blocks[0].why, "180 cards due; 25 minutes of them is enough for today");
    }

    #[test]
    fn a_short_night_makes_a_lighter_day_and_an_earlier_quiet() {
        let routine = evenings();
        let rested =
            plan(&known(Some(&routine), &[]), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        let tired = plan(
            &known(Some(&routine), &[]),
            Signals { slept: Some(5 * 60), screen: None, ..Signals::default() },
            now(WEDNESDAY, 10, 0),
            IST,
        );
        assert_eq!(rested.minutes, 60);
        assert_eq!(tired.minutes, 36);
        assert_eq!(
            tired.said.as_deref(),
            Some("A short night, so a lighter day: 36 minutes of study.")
        );

        // 22:40 is quiet after a short night and not after a full one.
        let late = plan(
            &known(None, &[]),
            Signals { slept: Some(5 * 60), screen: None, ..Signals::default() },
            now(WEDNESDAY, 22, 40),
            IST,
        );
        assert!(late.quiet && late.blocks.is_empty() && late.nudges.is_empty());
        let not_yet = plan(&known(None, &[]), Signals::default(), now(WEDNESDAY, 22, 40), IST);
        assert!(!not_yet.quiet);
    }

    #[test]
    fn the_readers_rules_bind_study_and_only_study() {
        // ADR-0183. Wednesday 20:00: with no rules, study is placed tonight.
        // A task the reader timed for 9 pm: theirs, not study.
        let open_task = task("t-call", None, Some(local(WEDNESDAY, 21, 0)), Some(20));
        let tasks = [&open_task];
        let free = plan(&known(None, &tasks), Signals::default(), now(WEDNESDAY, 20, 0), IST);
        assert!(free.blocks.iter().any(Block::studies), "{:?}", kinds(&free));
        assert_eq!(free.rule_said, None, "no rule, nothing to say");

        // "Never study after 8:30": study stops there; the task still stands.
        let mut ruled = known(None, &tasks);
        ruled.limits =
            Limits::of([crate::op::Rule::NoStudyAfter { minute: 20 * 60 + 30 }].iter());
        let cut = plan(&ruled, Signals::default(), now(WEDNESDAY, 20, 0), IST);
        let bound = local(WEDNESDAY, 20, 30);
        for block in cut.blocks.iter().filter(|b| b.studies()) {
            assert!(
                block.starts.as_millis() + i64::from(block.minutes) * MINUTE <= bound,
                "{block:?} runs past the rule"
            );
        }
        assert!(cut.blocks.iter().any(|b| b.kind == BlockKind::Task), "{:?}", kinds(&cut));
        // Said only when the rule is what cut study short.
        let mut tight = known(None, &tasks);
        tight.limits =
            Limits::of([crate::op::Rule::NoStudyAfter { minute: 20 * 60 + 5 }].iter());
        let short = plan(&tight, Signals::default(), now(WEDNESDAY, 20, 0), IST);
        assert_eq!(
            short.rule_said.as_deref(),
            Some("Study stops at 8:05 pm, as you asked."),
            "{:?} / {:?}",
            kinds(&cut),
            kinds(&short)
        );

        // "No study before 9" at 8 in the morning: none starts before nine.
        let mut early = known(None, &tasks);
        early.limits = Limits::of([crate::op::Rule::NoStudyBefore { minute: 9 * 60 }].iter());
        let morning = plan(&early, Signals::default(), now(WEDNESDAY, 8, 0), IST);
        assert!(morning
            .blocks
            .iter()
            .filter(|b| b.studies())
            .all(|b| b.starts.as_millis() >= local(WEDNESDAY, 9, 0)));

        // "Keep Wednesdays free": no study today, and the task still stands.
        let mut off = known(None, &tasks);
        off.limits = Limits::of([crate::op::Rule::DayOff { day: Weekday::Wed }].iter());
        let rest = plan(&off, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert!(!rest.blocks.iter().any(Block::studies), "{:?}", kinds(&rest));
        assert!(rest.blocks.iter().any(|b| b.kind == BlockKind::Task));
        assert_eq!(
            rest.rule_said.as_deref(),
            Some("No study today: you keep Wednesdays free.")
        );
    }

    #[test]
    fn two_rules_of_a_kind_keep_the_stricter() {
        let limits = Limits::of(
            [
                crate::op::Rule::NoStudyAfter { minute: 23 * 60 },
                crate::op::Rule::NoStudyAfter { minute: 22 * 60 },
                crate::op::Rule::NoStudyBefore { minute: 8 * 60 },
                crate::op::Rule::NoStudyBefore { minute: 9 * 60 },
                crate::op::Rule::DayOff { day: Weekday::Sun },
                crate::op::Rule::DayOff { day: Weekday::Sun },
            ]
            .iter(),
        );
        assert_eq!(limits.until, Some(22 * 60));
        assert_eq!(limits.from, Some(9 * 60));
        assert_eq!(limits.off, vec![Weekday::Sun]);
    }

    #[test]
    fn nothing_is_planned_or_nudged_in_quiet_hours() {
        // A long evening that would run past eleven.
        let tasks = [
            task("a", Some(local(WEDNESDAY, 23, 59)), None, Some(40)),
            task("b", Some(local(WEDNESDAY, 23, 59)), None, Some(40)),
            task("chosen-late", None, Some(local(WEDNESDAY, 23, 30)), Some(20)),
        ];
        let open: Vec<&Task> = tasks.iter().collect();
        let evening =
            plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 21, 50), IST);

        let quiet = local(WEDNESDAY, 23, 0);
        for block in &evening.blocks {
            assert!(
                at(block) + i64::from(block.minutes) * MINUTE <= quiet,
                "{block:?} runs into quiet hours"
            );
        }
        assert!(evening.nudges.iter().all(|nudge| nudge.at.as_millis() < quiet));
        assert!(
            !evening.blocks.iter().any(|block| block.task == Some(TaskId::new("chosen-late"))),
            "a time chosen inside quiet hours is not kept tonight; the list still holds it"
        );

        // And before seven, the day starts at seven.
        let early = plan(&known(None, &[]), Signals::default(), now(WEDNESDAY, 5, 30), IST);
        assert_eq!(at(&early.blocks[0]), local(WEDNESDAY, 7, 0));
    }

    #[test]
    fn the_readers_own_hours_move_quiet_hours_both_ways() {
        let tasks = [
            task("a", Some(local(WEDNESDAY, 23, 59)), None, Some(40)),
            task("b", Some(local(WEDNESDAY, 23, 59)), None, Some(40)),
        ];
        let open: Vec<&Task> = tasks.iter().collect();
        // Bed at 21:30 (ADR-0156): nothing runs past it, nothing rings after it.
        let mut early = known(None, &open);
        early.sleep =
            crate::rest::Hours::of(21 * 60 + 30, 6 * 60, crate::rest::HoursFrom::Said);
        let evening = plan(&early, Signals::default(), now(WEDNESDAY, 20, 0), IST);
        let bed = local(WEDNESDAY, 21, 30);
        assert!(!evening.blocks.is_empty());
        for block in &evening.blocks {
            assert!(at(block) + i64::from(block.minutes) * MINUTE <= bed, "{block:?}");
        }
        assert_eq!(evening.quiet_from, Some(Timestamp::from_millis(bed)));
        assert!(plan(&early, Signals::default(), now(WEDNESDAY, 21, 45), IST).quiet);

        // Bed at one in the morning: half past eleven is still the day.
        let mut late = known(None, &open);
        late.sleep = crate::rest::Hours::of(60, 9 * 60, crate::rest::HoursFrom::Said);
        let night = plan(&late, Signals::default(), now(WEDNESDAY, 23, 30), IST);
        assert!(!night.quiet, "a student up till one is not in quiet hours at 23:30");
        // And their morning starts when they wake, not at seven.
        let morning = plan(&late, Signals::default(), now(WEDNESDAY, 7, 0), IST);
        assert!(morning.blocks.iter().all(|b| at(b) >= local(WEDNESDAY, 9, 0)));
    }

    /// "Submit the report by 5 pm": the row says the time, not just the day
    /// (feat-deadlines).
    #[test]
    fn a_deadline_keeps_its_time_on_today() {
        let tasks = [task("report", Some(local(WEDNESDAY, 17, 0)), None, Some(30))];
        let open: Vec<&Task> = tasks.iter().collect();
        let day = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        let report = day.blocks.iter().find(|b| b.task.is_some()).expect("placed");
        assert_eq!(report.why, "Due 5:00 pm");

        // Past it, the row says when it was due.
        let late = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 18, 0), IST);
        let report = late.blocks.iter().find(|b| b.task.is_some()).expect("still owed");
        assert_eq!(report.why, "Was due at 5:00 pm");
    }

    /// "By Friday" is due by the last minute of Friday, and on Friday reads as
    /// the day, with no time it was never given.
    #[test]
    fn an_end_of_day_deadline_says_due_today() {
        let tasks = [task("essay", Some(local(WEDNESDAY, 23, 59)), None, Some(30))];
        let open: Vec<&Task> = tasks.iter().collect();
        let day = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        let essay = day.blocks.iter().find(|b| b.task.is_some()).expect("placed");
        assert_eq!(essay.why, "Due today");
    }

    #[test]
    fn a_chosen_time_is_kept_and_everything_else_flows_around_it() {
        let tasks = [
            task("lecture-line", None, Some(local(WEDNESDAY, 19, 5)), Some(15)),
            task("essay", Some(local(WEDNESDAY, 17, 0)), None, Some(30)),
        ];
        let open: Vec<&Task> = tasks.iter().collect();
        let routine = evenings();
        let plan =
            plan(&known(Some(&routine), &open), Signals::default(), now(WEDNESDAY, 16, 0), IST);

        let essay = &plan.blocks[0];
        assert_eq!(essay.task, Some(TaskId::new("essay")));
        assert_eq!(at(essay), local(WEDNESDAY, 16, 0), "owed now, not at the routine's hour");
        assert_eq!(essay.why, "Due 5:00 pm", "the time it is due by");

        let line = plan.blocks.iter().find(|b| b.chosen).expect("kept");
        assert_eq!(at(line), local(WEDNESDAY, 19, 5));
        let review = plan.blocks.iter().find(|b| b.kind == BlockKind::Review).expect("planned");
        assert_eq!(
            at(review),
            local(WEDNESDAY, 19, 20),
            "after the chosen block, not across it"
        );

        let nudged: Vec<i64> = plan.nudges.iter().map(|n| n.at.as_millis()).collect();
        assert_eq!(nudged, vec![local(WEDNESDAY, 19, 5), local(WEDNESDAY, 19, 20)]);
        assert_eq!(plan.nudges[0].task, Some(TaskId::new("lecture-line")));
    }

    #[test]
    fn two_times_the_reader_chose_are_both_kept_even_where_they_overlap() {
        // Found on the emulator: an essay planned for 5:45 and a line to come
        // back to at 5:50 nudged the line at 6:00.
        let tasks = [
            task("essay", None, Some(local(WEDNESDAY, 17, 45)), Some(15)),
            task("line", None, Some(local(WEDNESDAY, 17, 50)), None),
        ];
        let open: Vec<&Task> = tasks.iter().collect();
        let plan = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 16, 0), IST);
        let nudged: Vec<i64> = plan.nudges.iter().map(|n| n.at.as_millis()).collect();
        assert_eq!(nudged, vec![local(WEDNESDAY, 17, 45), local(WEDNESDAY, 17, 50)]);
        assert!(
            plan.blocks.iter().filter(|b| !b.chosen).all(|b| {
                let end = at(b) + i64::from(b.minutes) * MINUTE;
                end <= local(WEDNESDAY, 17, 45) || at(b) >= local(WEDNESDAY, 18, 5)
            }),
            "everything else flows around both"
        );
    }

    #[test]
    fn fifty_minutes_of_work_earns_a_break() {
        let tasks = [
            task("a", Some(local(WEDNESDAY, 20, 0)), None, Some(30)),
            task("b", Some(local(WEDNESDAY, 20, 0)), None, Some(30)),
            task("c", Some(local(WEDNESDAY, 20, 0)), None, Some(30)),
        ];
        let open: Vec<&Task> = tasks.iter().collect();
        let plan = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 9, 0), IST);
        assert_eq!(
            kinds(&plan),
            vec![BlockKind::Task, BlockKind::Task, BlockKind::Break, BlockKind::Task],
            "owed tasks are placed past the day's size; study is not"
        );
        assert_eq!(at(&plan.blocks[2]), local(WEDNESDAY, 10, 0));
        assert_eq!(at(&plan.blocks[3]), local(WEDNESDAY, 10, 10));
    }

    #[test]
    fn a_long_day_on_screens_puts_a_rest_first_and_says_why() {
        let routine = evenings();
        let plan = plan(
            &known(Some(&routine), &[]),
            Signals { slept: None, screen: Some(4 * 60 + 20), ..Signals::default() },
            now(WEDNESDAY, 10, 0),
            IST,
        );
        assert_eq!(kinds(&plan)[..2], [BlockKind::Rest, BlockKind::Review]);
        assert_eq!(
            at(&plan.blocks[0]),
            local(WEDNESDAY, 19, 0),
            "before the first block, at its hour"
        );
        assert_eq!(at(&plan.blocks[1]), local(WEDNESDAY, 19, 10));
        assert_eq!(
            plan.blocks[0].why,
            "4 hours and 20 minutes on screens today. Ten minutes away from them first."
        );
        assert_eq!(plan.nudges[0].title, "Away from the screen");

        let under = plan_with_screen(4 * 60);
        assert!(
            !kinds(&under).contains(&BlockKind::Rest),
            "four hours exactly is not over four"
        );
    }

    fn plan_with_screen(screen: u32) -> Plan {
        plan(
            &known(None, &[]),
            Signals { slept: None, screen: Some(screen), ..Signals::default() },
            now(WEDNESDAY, 10, 0),
            IST,
        )
    }

    #[test]
    fn a_day_the_routine_leaves_out_plans_only_what_is_owed() {
        let routine = Routine { days: vec![Weekday::Mon], hour: 19, minutes: 60 };
        let quiet =
            plan(&known(Some(&routine), &[]), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert!(quiet.blocks.is_empty() && quiet.nudges.is_empty());
        assert_eq!(quiet.said.as_deref(), Some("Not one of your days. Nothing is planned."));

        let tasks = [task("form", Some(local(WEDNESDAY, 18, 0)), None, None)];
        let open: Vec<&Task> = tasks.iter().collect();
        let owed =
            plan(&known(Some(&routine), &open), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert_eq!(kinds(&owed), vec![BlockKind::Task]);
        assert_eq!(owed.blocks[0].minutes, TASK_MINUTES);
    }

    #[test]
    fn the_exam_fortnight_grows_the_day() {
        let routine = evenings();
        let mut k = known(Some(&routine), &[]);
        k.days_to_exam = Some(9);
        let plan = plan(&k, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert_eq!(plan.minutes, 78);
        assert_eq!(
            plan.said.as_deref(),
            Some("9 days to the exam, so a little more today: 78 minutes.")
        );
    }

    #[test]
    fn last_night_is_the_longest_sleep_that_ended_today() {
        let nights = [
            Night { woke: Timestamp::from_millis(local(WEDNESDAY - 1, 7, 0)), minutes: 480 },
            Night { woke: Timestamp::from_millis(local(WEDNESDAY, 4, 0)), minutes: 200 },
            Night { woke: Timestamp::from_millis(local(WEDNESDAY, 7, 30)), minutes: 150 },
            Night { woke: Timestamp::from_millis(local(WEDNESDAY, 15, 0)), minutes: 40 },
        ];
        assert_eq!(last_night(&nights, now(WEDNESDAY, 10, 0), IST), Some(200));
        assert_eq!(last_night(&nights[..1], now(WEDNESDAY, 10, 0), IST), None);
    }

    #[test]
    fn the_same_day_plans_the_same_twice() {
        let tasks = [task("a", Some(local(WEDNESDAY, 20, 0)), None, Some(30))];
        let open: Vec<&Task> = tasks.iter().collect();
        let routine = evenings();
        let k = known(Some(&routine), &open);
        let signals = Signals { slept: Some(400), screen: Some(300), ..Signals::default() };
        assert_eq!(
            plan(&k, signals.clone(), now(WEDNESDAY, 10, 0), IST),
            plan(&k, signals, now(WEDNESDAY, 10, 0), IST)
        );
    }

    #[test]
    fn later_is_an_hour_on_and_never_in_quiet_hours() {
        let at = |minute: i64| Timestamp::from_millis(WEDNESDAY * DAY_MS + minute * MINUTE);
        assert_eq!(later_than(at(18 * 60), 0), at(19 * 60));
        assert_eq!(
            later_than(at(22 * 60 + 30), 0),
            at(24 * 60 + 8 * 60),
            "next morning at eight"
        );
        assert_eq!(later_than(at(5 * 60), 0), at(8 * 60), "after quiet hours end");
    }

    #[test]
    fn only_a_time_the_reader_gave_rings_exactly() {
        let routine = evenings();
        let essay = Task {
            planned: Some(Timestamp::from_millis(WEDNESDAY * DAY_MS + 21 * 60 * MINUTE)),
            ..task("essay", None, None, Some(30))
        };
        let tasks = [&essay];
        let plan = plan(
            &known(Some(&routine), &tasks),
            Signals::default(),
            Now::at(Timestamp::from_millis(WEDNESDAY * DAY_MS + 9 * 60 * MINUTE)),
            0,
        );
        let study = plan.nudges.iter().find(|n| n.kind == NudgeKind::Study).expect("study");
        let chosen = plan.nudges.iter().find(|n| n.kind == NudgeKind::Task).expect("task");
        assert!(!study.exact && study.later.is_none(), "the app's own time may drift");
        assert!(chosen.exact && chosen.later.is_some());
    }

    #[test]
    fn a_long_screen_day_names_the_app_that_took_a_third_of_it() {
        let routine = evenings();
        let k = known(Some(&routine), &[]);
        let apps = |minutes: u32| {
            vec![
                AppUse { name: "Instagram".to_owned(), minutes },
                AppUse { name: "Maps".to_owned(), minutes: 20 },
            ]
        };
        let with = |minutes: u32| {
            plan(
                &k,
                Signals { screen: Some(5 * 60), apps: apps(minutes), ..Signals::default() },
                now(WEDNESDAY, 10, 0),
                IST,
            )
        };
        let rest = |plan: &Plan| {
            plan.blocks.iter().find(|b| b.kind == BlockKind::Rest).map(|b| b.why.clone())
        };
        let named = rest(&with(2 * 60)).expect("a rest");
        assert!(named.contains("2 hours of it in Instagram"), "{named}");
        let unnamed = rest(&with(40)).expect("a rest");
        assert!(!unnamed.contains("Instagram"), "a small share is not singled out: {unnamed}");
    }

    #[test]
    fn few_steps_by_the_afternoon_open_the_day_with_a_walk_and_not_before() {
        let routine = evenings();
        let k = known(Some(&routine), &[]);
        let at = |hour: i64| {
            plan(
                &k,
                Signals { steps: Some(800), ..Signals::default() },
                now(WEDNESDAY, hour, 0),
                IST,
            )
        };
        let walk = |plan: &Plan| plan.blocks.iter().any(|b| b.title == "A walk");
        assert!(!walk(&at(10)), "the morning has not had its chance");
        let afternoon = at(16);
        assert!(walk(&afternoon));
        let why = &afternoon.blocks.iter().find(|b| b.title == "A walk").expect("walk").why;
        assert!(why.starts_with("800 steps"), "{why}");
        let busy = plan(
            &k,
            Signals { steps: Some(9_000), ..Signals::default() },
            now(WEDNESDAY, 16, 0),
            IST,
        );
        assert!(!walk(&busy));
    }

    // ---- now and next, free stretches, what today held (ADR-0191) ----

    fn row(kind: BlockKind, title: &str, from: (i64, i64), minutes: u32) -> Block {
        Block {
            kind,
            starts: Timestamp::from_millis(local(WEDNESDAY, from.0, from.1)),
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

    fn bed() -> Timestamp {
        Timestamp::from_millis(local(WEDNESDAY, 23, 0))
    }

    fn sentences(said: &[(Timestamp, String)]) -> Vec<(i64, &str)> {
        said.iter()
            .map(|(at, s)| ((at.as_millis() - local(WEDNESDAY, 0, 0)) / MINUTE, s.as_str()))
            .collect()
    }

    #[test]
    fn the_sentence_says_what_is_on_now_and_what_comes_next_and_changes_with_the_day() {
        let blocks = vec![
            row(BlockKind::Review, "Ratios review", (10, 0), 30),
            row(BlockKind::Class, "Physics", (11, 0), 60),
            row(BlockKind::Exercise, "Gym", (16, 0), 45),
        ];
        let said = now_and_next(&blocks, &[], now(WEDNESDAY, 10, 5), bed(), IST);
        assert_eq!(
            sentences(&said),
            vec![
                (10 * 60 + 5, "Ratios review now, then Physics at 11."),
                (10 * 60 + 30, "Physics at 11."),
                (11 * 60, "Physics now, then Gym at 4."),
                (12 * 60, "Free until 4:00, then Gym."),
                (16 * 60, "Gym now."),
            ]
        );
    }

    #[test]
    fn nothing_left_today_says_nothing_so_the_days_own_sentence_stands() {
        let blocks = vec![row(BlockKind::Task, "Call home", (9, 0), 15)];
        assert!(now_and_next(&blocks, &[], now(WEDNESDAY, 10, 0), bed(), IST).is_empty());
        assert!(now_and_next(&[], &[], now(WEDNESDAY, 10, 0), bed(), IST).is_empty());
    }

    #[test]
    fn a_break_is_never_what_comes_next() {
        let blocks = vec![
            row(BlockKind::Task, "Essay", (14, 0), 50),
            row(BlockKind::Break, "A break", (14, 50), 10),
            row(BlockKind::Review, "Review", (15, 0), 20),
        ];
        let said = now_and_next(&blocks, &[], now(WEDNESDAY, 14, 10), bed(), IST);
        assert_eq!(said[0].1, "Essay now, then Review at 3.");
        assert_eq!(said[1].1, "A break now, then Review at 3.");
    }

    #[test]
    fn a_typed_title_starts_the_sentence_with_a_capital() {
        let blocks = vec![row(BlockKind::Task, "call home", (10, 0), 15)];
        let said = now_and_next(&blocks, &[], now(WEDNESDAY, 10, 0), bed(), IST);
        assert_eq!(said[0].1, "Call home now.");
    }

    #[test]
    fn a_stretch_of_seventy_five_minutes_is_free_and_seventy_four_is_not() {
        let at = |minutes: i64| {
            let start = 10 * 60 + minutes;
            let blocks = vec![row(BlockKind::Class, "Maths", (start / 60, start % 60), 60)];
            free_stretches(&blocks, &[], now(WEDNESDAY, 10, 0), bed(), IST)
        };
        let free = at(75);
        assert_eq!(free.len(), 1);
        assert_eq!(free[0].said, "Free until 11:15");
        assert_eq!(free[0].from.as_millis(), local(WEDNESDAY, 10, 0));
        assert_eq!(free[0].until.as_millis(), local(WEDNESDAY, 11, 15));
        assert!(at(74).is_empty());
    }

    #[test]
    fn the_evening_after_the_last_thing_is_not_a_free_stretch() {
        let blocks = vec![row(BlockKind::Exercise, "Gym", (10, 30), 30)];
        assert!(free_stretches(&blocks, &[], now(WEDNESDAY, 10, 0), bed(), IST).is_empty());
    }

    #[test]
    fn only_a_task_a_class_whose_attendance_is_kept_and_a_session_can_be_ticked() {
        let at = now(WEDNESDAY, 9, 30);
        let mut task = row(BlockKind::Task, "Essay", (9, 0), 30);
        assert_eq!(task.tick(at), None, "a task row with no task cannot be ticked");
        task.task = Some(TaskId::new("t1"));
        assert_eq!(task.tick(at), Some(Tick::TaskDone));
        let mut class = row(BlockKind::Class, "Physics", (9, 0), 60);
        assert_eq!(class.tick(at), None, "a shift or standup is not marked");
        class.course = Some(crate::ids::CourseId::new("phy"));
        assert_eq!(class.tick(at), Some(Tick::ClassMarked));
        assert_eq!(
            row(BlockKind::Exercise, "Gym", (9, 0), 45).tick(at),
            Some(Tick::ExerciseLogged)
        );
        for kind in [
            BlockKind::Review,
            BlockKind::Learn,
            BlockKind::Practice,
            BlockKind::Busy,
            BlockKind::Rest,
            BlockKind::Break,
        ] {
            assert_eq!(row(kind, "x", (9, 0), 10).tick(at), None, "{kind:?}");
        }
    }

    #[test]
    fn a_class_cannot_be_marked_before_it_begins() {
        let mut class = row(BlockKind::Class, "Physics", (15, 0), 60);
        class.course = Some(crate::ids::CourseId::new("phy"));
        assert_eq!(class.tick(now(WEDNESDAY, 10, 0)), None, "at ten, a class at three");
        assert_eq!(class.tick(now(WEDNESDAY, 14, 59)), None, "a minute before");
        assert_eq!(class.tick(now(WEDNESDAY, 15, 0)), Some(Tick::ClassMarked), "as it begins");
        assert_eq!(class.tick(now(WEDNESDAY, 16, 30)), Some(Tick::ClassMarked), "after it");
    }

    #[test]
    fn today_holds_what_was_done_and_asks_about_a_class_that_ended_unmarked() {
        let mut done = task("t1", None, None, Some(20));
        done.done = true;
        done.done_at = Some(Timestamp::from_millis(local(WEDNESDAY, 8, 30)));
        let mut yesterday = task("t2", None, None, None);
        yesterday.done = true;
        yesterday.done_at = Some(Timestamp::from_millis(local(WEDNESDAY - 1, 20, 0)));
        let tasks = [&done, &yesterday];
        let phy = crate::ids::CourseId::new("phy");
        let maths = crate::ids::CourseId::new("maths");
        let mut physics = row(BlockKind::Class, "Physics", (9, 0), 60);
        physics.course = Some(phy.clone());
        let mut maths_class = row(BlockKind::Class, "Maths", (11, 0), 60);
        maths_class.course = Some(maths.clone());
        let standup = row(BlockKind::Class, "Standup", (8, 0), 15);
        let later = {
            let mut b = row(BlockKind::Class, "Economics", (15, 0), 60);
            b.course = Some(crate::ids::CourseId::new("eco"));
            b
        };
        let fixed = vec![standup, physics, maths_class, later];
        let sessions = [(Timestamp::from_millis(local(WEDNESDAY, 7, 45)), 45)];
        let past = Past {
            done: &tasks,
            fixed: &fixed,
            // Maths was marked at 11:30, during the class.
            marked: vec![(maths, Timestamp::from_millis(local(WEDNESDAY, 11, 30)))],
            sessions: &sessions,
            exercise: "Gym",
        };
        let rows = earlier(&past, now(WEDNESDAY, 11, 40), IST);
        let read: Vec<(&str, Mark)> =
            rows.iter().map(|e| (e.block.title.as_str(), e.mark)).collect();
        assert_eq!(
            read,
            vec![
                ("Gym", Mark::Done),
                ("Standup", Mark::Passed),
                ("Task t1", Mark::Done),
                ("Physics", Mark::Asked),
                ("Maths", Mark::Marked),
            ]
        );
        assert_eq!(
            rows[0].block.starts.as_millis(),
            local(WEDNESDAY, 7, 0),
            "a session reads from when it began"
        );
    }

    #[test]
    fn a_mark_from_before_the_class_began_does_not_mark_it() {
        let phy = crate::ids::CourseId::new("phy");
        let mut physics = row(BlockKind::Class, "Physics", (9, 0), 60);
        physics.course = Some(phy.clone());
        let fixed = vec![physics];
        let past = Past {
            done: &[],
            fixed: &fixed,
            marked: vec![(phy, Timestamp::from_millis(local(WEDNESDAY - 1, 9, 30)))],
            sessions: &[],
            exercise: "Gym",
        };
        let rows = earlier(&past, now(WEDNESDAY, 10, 30), IST);
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0].mark, Mark::Asked);
    }

    #[test]
    fn a_course_that_meets_twice_in_a_day_keeps_each_classs_own_mark() {
        let phy = crate::ids::CourseId::new("phy");
        let class = |hour: i64| {
            let mut b = row(BlockKind::Class, "Physics", (hour, 0), 60);
            b.course = Some(phy.clone());
            b
        };
        let fixed = vec![class(9), class(15)];
        let at = |hour: i64, minute: i64| {
            (phy.clone(), Timestamp::from_millis(local(WEDNESDAY, hour, minute)))
        };
        let read = |marked: Vec<(crate::ids::CourseId, Timestamp)>| {
            let past =
                Past { done: &[], fixed: &fixed, marked, sessions: &[], exercise: "Gym" };
            earlier(&past, now(WEDNESDAY, 16, 30), IST)
                .iter()
                .map(|e| {
                    (
                        local_minute(e.block.starts.as_millis(), i64::from(IST) * MINUTE) / 60,
                        e.mark,
                    )
                })
                .collect::<Vec<(i64, Mark)>>()
        };
        assert_eq!(
            read(vec![at(15, 30)]),
            vec![(9, Mark::Asked), (15, Mark::Marked)],
            "the afternoon's mark leaves the morning asked"
        );
        assert_eq!(
            read(vec![at(9, 30), at(15, 30)]),
            vec![(9, Mark::Marked), (15, Mark::Marked)],
            "both marked, both say so"
        );
        assert_eq!(
            read(vec![at(9, 30)]),
            vec![(9, Mark::Marked), (15, Mark::Asked)],
            "the morning's mark does not mark the afternoon"
        );
    }

    // ---- work hours (ADR-0192) ----

    fn stretch(from: (i64, i64), to: (i64, i64)) -> WorkStretch {
        let ends = local(WEDNESDAY, to.0, to.1);
        WorkStretch {
            starts: Timestamp::from_millis(local(WEDNESDAY, from.0, from.1)),
            ends: Timestamp::from_millis(ends),
            said: format!("At work until {}", free_clock_at(ends, IST)),
        }
    }

    fn nine_to_six() -> Vec<WorkStretch> {
        vec![stretch((9, 0), (18, 0))]
    }

    fn fixed_block(kind: BlockKind, from: (i64, i64), minutes: u32, title: &str) -> Block {
        Block {
            kind,
            starts: Timestamp::from_millis(local(WEDNESDAY, from.0, from.1)),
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

    /// ADR-0194: the ring is worked out again on every plan, so the class a
    /// person was added in has to count after it is over - or the 11:00
    /// *Class is over* becomes an 11:15 *Added an hour ago* and rings twice.
    #[test]
    fn a_ring_for_someone_added_in_class_stays_put_once_class_is_over() {
        let mut aman = task("r", None, None, None);
        aman.title = "Get back to Aman".to_owned();
        aman.source = Some(crate::op::TaskSource::Reply {
            person: "Aman".to_owned(),
            app: Some("WhatsApp".to_owned()),
            wrote: None,
            via: crate::op::ReplyVia::Busy,
        });
        aman.made = Timestamp::from_millis(local(WEDNESDAY, 10, 15));
        let replies: [&Task; 1] = [&aman];
        let mut known = known(None, &[]);
        known.replies = &replies;
        known.fixed = vec![fixed_block(BlockKind::Class, (9, 0), 120, "Physics")];

        let during = plan(&known, Signals::default(), now(WEDNESDAY, 10, 30), IST);
        let rings: Vec<&Nudge> =
            during.nudges.iter().filter(|n| n.task == Some(TaskId::new("r"))).collect();
        assert_eq!(rings.len(), 1, "{rings:?}");
        assert_eq!(rings[0].at.as_millis(), local(WEDNESDAY, 11, 0));
        assert_eq!(rings[0].said, "Class is over.");

        let after = plan(&known, Signals::default(), now(WEDNESDAY, 11, 5), IST);
        assert!(
            after.nudges.iter().all(|n| n.task != Some(TaskId::new("r"))),
            "rung at 11:00 and not again: {:?}",
            after.nudges
        );
        assert_eq!(
            after.get_back_to[0].reminds,
            "Nothing left to ring. It stays here until you tick it",
            "the class's ring is gone, not moved to 11:15"
        );
    }

    fn starts_of(plan: &Plan, kind: BlockKind) -> Vec<i64> {
        plan.blocks
            .iter()
            .filter(|b| b.kind == kind)
            .map(|b| local_minute(at(b), i64::from(IST) * MINUTE))
            .collect()
    }

    #[test]
    fn study_waits_until_work_ends() {
        let free = plan(&known(None, &[]), Signals::default(), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(starts_of(&free, BlockKind::Review), vec![8 * 60], "from now, with no work");
        let working = Known { work_hours: nine_to_six(), ..known(None, &[]) };
        let day = plan(&working, Signals::default(), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(starts_of(&day, BlockKind::Review), vec![18 * 60]);
        assert!(starts_of(&day, BlockKind::Learn).iter().all(|m| *m >= 18 * 60));
        assert_eq!(day.work_hours, nine_to_six(), "the plan carries the stretch to draw");
        assert!(
            !day.blocks.iter().any(|b| b.title == "Work"),
            "work is a stretch on the plan, never a block"
        );
    }

    #[test]
    fn practice_is_not_placed_in_work_hours() {
        let practice = vec![crate::practice::Due {
            skill: crate::ids::SkillId::new("guitar"),
            name: "Guitar".to_owned(),
            minutes: 30,
            why: "Twice this week".to_owned(),
            // Usually at eleven: from before the job, and not a time chosen.
            usual: Some(11 * 60),
        }];
        let working = Known { work_hours: nine_to_six(), practice, ..known(None, &[]) };
        let day = plan(&working, Signals::default(), now(WEDNESDAY, 8, 0), IST);
        let at = starts_of(&day, BlockKind::Practice);
        assert_eq!(at.len(), 1);
        assert!(at[0] >= 18 * 60, "{at:?}");
    }

    #[test]
    fn a_task_due_today_may_be_placed_inside_work_hours() {
        let essay = task("essay", Some(local(WEDNESDAY, 17, 0)), None, Some(15));
        let tasks = [&essay];
        let working = Known { work_hours: nine_to_six(), ..known(None, &tasks) };
        let day = plan(&working, Signals::default(), now(WEDNESDAY, 9, 30), IST);
        assert_eq!(starts_of(&day, BlockKind::Task), vec![9 * 60 + 30]);
        // And the study after it still waits for six.
        assert_eq!(starts_of(&day, BlockKind::Review), vec![18 * 60]);
    }

    #[test]
    fn a_routine_hour_inside_work_hours_is_kept_for_lunchtime_study() {
        let lunch = Routine { days: vec![Weekday::Wed], hour: 13, minutes: 30 };
        let working = Known { work_hours: nine_to_six(), ..known(Some(&lunch), &[]) };
        let day = plan(&working, Signals::default(), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(starts_of(&day, BlockKind::Review), vec![13 * 60], "the hour they chose");
        // The hour opens work for its own minutes, never the rest of the
        // day: whatever study does not fit waits until work ends.
        for b in &day.blocks {
            if matches!(b.kind, BlockKind::Review | BlockKind::Learn | BlockKind::Task) {
                let from = local_minute(at(b), i64::from(IST) * MINUTE);
                let to = from + i64::from(b.minutes);
                assert!(
                    to <= 13 * 60 + 30 || from >= 18 * 60,
                    "{} at {from}-{to} runs into work",
                    b.title
                );
            }
        }
        // An exam close sizes study past the window the reader kept, and a
        // rest from the screen takes its first minutes: what does not fit
        // waits until work ends.
        let short = Routine { days: vec![Weekday::Wed], hour: 13, minutes: 30 };
        let close = Known {
            work_hours: nine_to_six(),
            days_to_exam: Some(3),
            review_minutes: 15,
            ..known(Some(&short), &[])
        };
        // And a long morning on the screen puts a rest first in the window.
        let screen = Signals { screen: Some(LONG_SCREEN_DAY + 60), ..Signals::default() };
        let day = plan(&close, screen, now(WEDNESDAY, 8, 0), IST);
        let study: Vec<(i64, i64)> = day
            .blocks
            .iter()
            .filter(|b| matches!(b.kind, BlockKind::Review | BlockKind::Learn))
            .map(|b| {
                let from = local_minute(at(b), i64::from(IST) * MINUTE);
                (from, from + i64::from(b.minutes))
            })
            .collect();
        assert_eq!(study.len(), 2, "the review and the topic: {study:?}");
        assert!(
            study.iter().all(|(from, to)| *to <= 13 * 60 + 30 || *from >= 18 * 60),
            "{study:?}"
        );
        // An evening routine is not moved: it is after work already.
        let evening = evenings();
        let working = Known { work_hours: nine_to_six(), ..known(Some(&evening), &[]) };
        let day = plan(&working, Signals::default(), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(starts_of(&day, BlockKind::Review), vec![19 * 60]);
    }

    #[test]
    fn a_time_the_reader_chose_inside_work_hours_stands() {
        let call = task("call", None, Some(local(WEDNESDAY, 11, 0)), Some(30));
        let tasks = [&call];
        let working = Known { work_hours: nine_to_six(), ..known(None, &tasks) };
        let day = plan(&working, Signals::default(), now(WEDNESDAY, 8, 0), IST);
        let chosen: Vec<&Block> = day.blocks.iter().filter(|b| b.chosen).collect();
        assert_eq!(chosen.len(), 1);
        assert_eq!(local_minute(at(chosen[0]), i64::from(IST) * MINUTE), 11 * 60);
    }

    #[test]
    fn the_next_is_the_first_block_still_ahead_with_something_to_press() {
        let mut essay = fixed_block(BlockKind::Task, (11, 0), 30, "Essay");
        essay.task = Some(TaskId::new("essay"));
        let blocks = vec![
            fixed_block(BlockKind::Class, (9, 0), 60, "Physics"),
            fixed_block(BlockKind::Review, (10, 0), 20, "Review"),
            fixed_block(BlockKind::Break, (10, 20), 10, "Break"),
            // A task row with no task behind it has nothing to open, and a
            // meeting - named, with names on - is gone to: never next, so its
            // name never reaches the widget (I-87).
            fixed_block(BlockKind::Task, (10, 30), 15, "Nothing to open"),
            fixed_block(BlockKind::Busy, (10, 45), 15, "Design review"),
            essay,
            fixed_block(BlockKind::Exercise, (18, 0), 60, "Gym"),
        ];
        let offset = i64::from(IST) * MINUTE;
        let read = |from: Now| -> Vec<(i64, Option<usize>)> {
            next_from(&blocks, from)
                .iter()
                .map(|(at, i)| (local_minute(at.as_millis(), offset), *i))
                .collect()
        };
        // In class the review leads, though class is on now: a class is gone
        // to, not pressed. Then the essay, once the review ends; then nothing,
        // whatever the gym does.
        assert_eq!(
            read(now(WEDNESDAY, 9, 15)),
            vec![(9 * 60 + 15, Some(1)), (10 * 60 + 20, Some(5)), (11 * 60 + 30, None)]
        );
        // A block on now and not yet ended is still next.
        assert_eq!(read(now(WEDNESDAY, 11, 10))[0], (11 * 60 + 10, Some(5)));
        // Past every block that acts there is one answer: none.
        assert_eq!(read(now(WEDNESDAY, 19, 0)), vec![(19 * 60, None)]);
    }

    #[test]
    fn free_time_is_never_said_inside_work_hours() {
        let blocks = vec![
            fixed_block(BlockKind::Busy, (14, 0), 30, "Busy"),
            fixed_block(BlockKind::Review, (18, 30), 25, "Review"),
        ];
        let work = nine_to_six();
        let free = free_stretches(&blocks, &work, now(WEDNESDAY, 7, 0), bed(), IST);
        let said: Vec<&str> = free.iter().map(|f| f.said.as_str()).collect();
        // Before work is free; ten to two, and half past two to six, are work.
        assert_eq!(said, vec!["Free until 9:00"]);
        let lines = now_and_next(&blocks, &work, now(WEDNESDAY, 7, 0), bed(), IST);
        for (when, line) in &lines {
            let minute = local_minute(when.as_millis(), i64::from(IST) * MINUTE);
            if (9 * 60..18 * 60).contains(&minute) {
                assert!(!line.contains("Free"), "{line} at {minute}");
            }
        }
    }

    #[test]
    fn now_and_next_says_at_work_until_it_ends() {
        let blocks = vec![
            fixed_block(BlockKind::Busy, (11, 0), 30, "Busy"),
            fixed_block(BlockKind::Exercise, (18, 30), 45, "Gym"),
        ];
        let said = now_and_next(&blocks, &nine_to_six(), now(WEDNESDAY, 7, 0), bed(), IST);
        let words: Vec<&str> = said.iter().map(|(_, s)| s.as_str()).collect();
        assert_eq!(
            words,
            vec![
                "Free until 9:00, then work.",
                "Busy at 11.",
                "Busy now, then Gym at 6:30.",
                "At work until 6:00, then Gym at 6:30.",
                "Gym at 6:30.",
                "Gym now.",
            ]
        );
        let with_nothing_after =
            now_and_next(&[], &nine_to_six(), now(WEDNESDAY, 16, 10), bed(), IST);
        assert_eq!(with_nothing_after[0].1, "At work until 6:00.");
        let soon = now_and_next(&[], &nine_to_six(), now(WEDNESDAY, 8, 30), bed(), IST);
        assert_eq!(soon[0].1, "Work at 9.");
    }

    #[test]
    fn overlapping_fixed_times_are_not_counted_twice_against_the_day() {
        // Two things booked over the same two hours, and a task whose time
        // passed this morning: four hours to bed hold the two hours once,
        // and the task with its break.
        let fixed = vec![
            fixed_block(BlockKind::Class, (19, 0), 120, "Physics"),
            fixed_block(BlockKind::Exercise, (19, 0), 120, "Gym"),
        ];
        let late = task("late", None, Some(local(WEDNESDAY, 8, 0)), Some(100));
        let tasks = [&late];
        let k = Known { fixed, ..known(None, &tasks) };
        let day = plan(&k, Signals::default(), now(WEDNESDAY, 19, 0), IST);
        assert!(day.can_wait.is_empty(), "{:?}", day.can_wait);
    }

    // ---- meetings with their names (ADR-0192) ----

    fn meeting(from: (i64, i64), minutes: i64, title: Option<&str>) -> BusyTime {
        let starts = local(WEDNESDAY, from.0, from.1);
        BusyTime {
            from: Timestamp::from_millis(starts),
            to: Timestamp::from_millis(starts + minutes * MINUTE),
            title: title.map(str::to_owned),
        }
    }

    fn busy_rows(plan: &Plan) -> Vec<(i64, u32, &str)> {
        plan.blocks
            .iter()
            .filter(|b| b.kind == BlockKind::Busy)
            .map(|b| ((at(b) - local(WEDNESDAY, 0, 0)) / MINUTE, b.minutes, b.title.as_str()))
            .collect()
    }

    fn with_busy(busy: Vec<BusyTime>) -> Signals {
        Signals { busy, ..Signals::default() }
    }

    #[test]
    fn back_to_back_meetings_are_separate_blocks() {
        let busy = vec![
            meeting((10, 0), 30, Some("Standup")),
            meeting((10, 30), 60, Some("Design review")),
        ];
        let day = plan(&known(None, &[]), with_busy(busy), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(busy_rows(&day), vec![(600, 30, "Standup"), (630, 60, "Design review")]);
        assert!(day
            .blocks
            .iter()
            .all(|b| b.kind != BlockKind::Busy || b.why == "In your calendar"));
    }

    #[test]
    fn the_same_event_in_two_calendars_is_one_block() {
        let busy =
            vec![meeting((10, 0), 30, Some("Standup")), meeting((10, 0), 30, Some("Standup"))];
        let day = plan(&known(None, &[]), with_busy(busy), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(busy_rows(&day), vec![(600, 30, "Standup")]);
    }

    #[test]
    fn the_rest_goes_before_the_earliest_thing_not_the_first_added() {
        // A class at 3 is in the week; a meeting at 10 comes from the
        // calendar after it. With nothing owed and nothing to study, a long
        // morning on the screen rests before the meeting.
        let fixed = vec![fixed_block(BlockKind::Class, (15, 0), 60, "Physics")];
        let idle = Known { fixed, due_cards: 0, next: None, ..known(None, &[]) };
        let signals = Signals {
            screen: Some(LONG_SCREEN_DAY + 60),
            ..with_busy(vec![meeting((10, 0), 30, Some("Design review"))])
        };
        let day = plan(&idle, signals, now(WEDNESDAY, 8, 0), IST);
        assert_eq!(starts_of(&day, BlockKind::Rest), vec![10 * 60 - i64::from(REST_MINUTES)]);
    }

    #[test]
    fn a_named_meeting_and_a_nameless_copy_of_it_are_one_row() {
        // One event, in the reader's calendar by name and in a calendar
        // shared as free and busy only without one.
        let busy =
            vec![meeting((11, 0), 30, None), meeting((11, 0), 30, Some("Design review"))];
        let day = plan(&known(None, &[]), with_busy(busy), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(busy_rows(&day), vec![(660, 30, "Design review")]);
        // A nameless time inside a named one, sorting before it, too.
        let busy =
            vec![meeting((11, 0), 15, None), meeting((11, 0), 30, Some("Design review"))];
        let day = plan(&known(None, &[]), with_busy(busy), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(busy_rows(&day), vec![(660, 30, "Design review")]);
    }

    #[test]
    fn a_meeting_inside_a_class_is_not_drawn_twice() {
        let fixed = vec![fixed_block(BlockKind::Class, (9, 0), 120, "Physics")];
        let busy = vec![
            meeting((9, 30), 30, Some("Physics lecture")),
            meeting((13, 0), 30, Some("Lunch with Riya")),
        ];
        let k = Known { fixed, ..known(None, &[]) };
        let day = plan(&k, with_busy(busy), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(busy_rows(&day), vec![(780, 30, "Lunch with Riya")]);
    }

    #[test]
    fn a_meeting_inside_work_hours_is_drawn() {
        // Work hours are a stretch, not a block (ADR-0192): nothing hides in
        // them.
        let busy = vec![meeting((11, 0), 30, Some("Design review"))];
        let k = Known { work_hours: nine_to_six(), ..known(None, &[]) };
        let day = plan(&k, with_busy(busy), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(busy_rows(&day), vec![(660, 30, "Design review")]);
    }

    #[test]
    fn untitled_busy_times_merge_as_before() {
        let busy = vec![
            meeting((10, 0), 30, None),
            meeting((10, 30), 30, None),
            meeting((10, 45), 60, None),
        ];
        let day = plan(&known(None, &[]), with_busy(busy), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(busy_rows(&day), vec![(600, 105, "Busy")]);

        // A time with no name never runs into one with a name, so the named
        // one keeps its own length.
        let busy =
            vec![meeting((14, 0), 60, Some("Design review")), meeting((14, 30), 60, None)];
        let day = plan(&known(None, &[]), with_busy(busy), now(WEDNESDAY, 8, 0), IST);
        assert_eq!(busy_rows(&day), vec![(840, 60, "Design review"), (870, 60, "Busy")]);
    }

    #[test]
    fn a_meeting_shown_without_its_name_is_busy() {
        let busy = vec![meeting((11, 0), 30, Some("Design review"))];
        let day = plan(&known(None, &[]), with_busy(busy), now(WEDNESDAY, 8, 0), IST);
        let kept: Vec<Shown> = shown(&day).into_iter().filter(|b| b.key == "busy").collect();
        assert_eq!(kept.len(), 1);
        assert_eq!(kept[0].title, "Busy");
    }

    #[test]
    fn now_and_next_names_the_meeting() {
        let busy = vec![meeting((11, 0), 30, Some("Design review"))];
        let day = plan(&known(None, &[]), with_busy(busy), now(WEDNESDAY, 10, 55), IST);
        let said = now_and_next(&day.blocks, &[], now(WEDNESDAY, 10, 55), bed(), IST);
        let lines: Vec<&str> = said.iter().map(|(_, s)| s.as_str()).collect();
        assert!(lines.iter().any(|s| s.starts_with("Design review now")), "{lines:?}");
        assert!(lines.iter().all(|s| !s.contains("Busy")), "{lines:?}");
    }

    #[test]
    fn a_meetings_title_is_kept_as_one_short_line_of_what_can_be_seen() {
        assert_eq!(clean_title("  Design \n review\t"), Some("Design review".to_owned()));
        // Text direction and zero-width characters hide what a title says.
        assert_eq!(
            clean_title("Pay\u{202E}fdp.exe\u{200B}\u{FEFF}"),
            Some("Payfdp.exe".to_owned())
        );
        assert_eq!(
            clean_title("1:1\u{0007} with Sam\u{2066}"),
            Some("1:1 with Sam".to_owned())
        );
        assert_eq!(clean_title("\u{200B}\u{2060} \n"), None);
        assert_eq!(clean_title(""), None);
        let long = "a".repeat(200);
        assert_eq!(clean_title(&long).map(|t| t.chars().count()), Some(LONGEST_TITLE));
        // Cut by characters, never inside one.
        let hindi = "बैठक ".repeat(40);
        let kept = clean_title(&hindi).expect("kept");
        assert!(kept.chars().count() <= LONGEST_TITLE);
        assert!(!kept.ends_with(' '));
    }

    /// The deadline reminders for one task (ADR-0193), as (days after
    /// Wednesday, local minute, title, line).
    fn reminded(plan: &Plan, task: &str) -> Vec<(i64, i64, String, String)> {
        let offset = i64::from(IST) * MINUTE;
        plan.nudges
            .iter()
            .filter(|n| n.task.as_ref().is_some_and(|t| t.as_str() == task))
            .map(|n| {
                let ms = n.at.as_millis();
                (
                    (ms + offset).div_euclid(DAY_MS) - WEDNESDAY,
                    local_minute(ms, offset),
                    n.title.clone(),
                    n.said.clone(),
                )
            })
            .collect()
    }

    #[test]
    fn a_deadline_tomorrow_is_reminded_the_evening_before() {
        let tasks = [task("essay", Some(local(WEDNESDAY + 1, 23, 59)), None, Some(30))];
        let open: Vec<&Task> = tasks.iter().collect();
        let day = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert_eq!(
            reminded(&day, "essay"),
            vec![
                (
                    0,
                    20 * 60,
                    "Task essay is due tomorrow".into(),
                    "By the end of the day.".into()
                ),
                (1, 9 * 60, "Task essay is due today".into(), "By the end of the day.".into()),
            ]
        );
        let nudge = day.nudges.iter().find(|n| n.task.is_some()).expect("a nudge");
        assert_eq!(nudge.kind, NudgeKind::Task, "Done and Later on it, as on any task");
        assert!(nudge.later.is_some());
        assert!(!nudge.exact, "a time the app chose, not one the reader gave");

        // Three days out: eight that evening and nine that morning, handed
        // over now so they ring with the app closed (ADR-0189).
        let far = [task("fee", Some(local(WEDNESDAY + 3, 10, 0)), None, None)];
        let open: Vec<&Task> = far.iter().collect();
        let day = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert_eq!(
            reminded(&day, "fee"),
            vec![
                (2, 20 * 60, "Task fee is due tomorrow".into(), "At 10:00 am.".into()),
                (3, 9 * 60, "Task fee is due today".into(), "At 10:00 am.".into()),
            ]
        );
    }

    #[test]
    fn what_someone_owes_is_never_placed_and_is_asked_about_once_on_its_day() {
        let mut deck = task("deck", Some(local(WEDNESDAY + 1, 23, 59)), None, Some(30));
        deck.title = "Did Arjun send the deck?".to_owned();
        deck.source = Some(crate::op::TaskSource::Owed { person: "Arjun".to_owned() });
        let mut numbers = task("numbers", Some(local(WEDNESDAY + 2, 17, 0)), None, None);
        numbers.title = "Did Priya send the numbers?".to_owned();
        numbers.source = Some(crate::op::TaskSource::Owed { person: "Priya".to_owned() });
        let owed: Vec<&Task> = vec![&deck, &numbers];
        let k = Known { owed: &owed, ..known(None, &[]) };
        let day = plan(&k, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        // Theirs to do, not the reader's: no block holds it.
        assert!(day.blocks.iter().all(|b| b.task.is_none()), "{:?}", kinds(&day));
        // No day said a time: the morning of, never the evening before.
        assert_eq!(
            reminded(&day, "deck"),
            vec![(
                1,
                9 * 60,
                "Did Arjun send the deck?".into(),
                "Due today. Tick it if it came.".into()
            )]
        );
        // A time said, while the reader is awake: at that time.
        assert_eq!(
            reminded(&day, "numbers"),
            vec![(
                2,
                17 * 60,
                "Did Priya send the numbers?".into(),
                "Due at 5:00 pm. Tick it if it came.".into()
            )]
        );
        // A time in the sleep hours moves to that morning.
        let mut late = task("late", Some(local(WEDNESDAY + 1, 23, 30)), None, None);
        late.source = Some(crate::op::TaskSource::Owed { person: "Kabir".to_owned() });
        let owed: Vec<&Task> = vec![&late];
        let k = Known { owed: &owed, ..known(None, &[]) };
        let day = plan(&k, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert_eq!(
            reminded(&day, "late").iter().map(|r| (r.0, r.1)).collect::<Vec<_>>(),
            vec![(1, 9 * 60)]
        );
        // A day already past rings nothing more.
        let day = plan(&k, Signals::default(), now(WEDNESDAY + 2, 10, 0), IST);
        assert!(reminded(&day, "late").is_empty());
    }

    #[test]
    fn a_deadline_with_its_own_reminder_is_not_reminded_twice() {
        let tasks = [task(
            "essay",
            Some(local(WEDNESDAY + 1, 17, 0)),
            Some(local(WEDNESDAY + 1, 15, 0)),
            Some(30),
        )];
        let open: Vec<&Task> = tasks.iter().collect();
        let day = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        let rings = reminded(&day, "essay");
        assert_eq!(rings.len(), 1, "only the time the reader set: {rings:?}");
        assert_eq!((rings[0].0, rings[0].1), (1, 15 * 60));
    }

    /// The owner, 7 Dec 2026: remind "as per users free time".
    #[test]
    fn the_evening_reminder_waits_for_free_time() {
        let tasks = [task("essay", Some(local(WEDNESDAY + 1, 23, 59)), None, Some(30))];
        let open: Vec<&Task> = tasks.iter().collect();
        let gym = Known {
            fixed: vec![fixed_block(BlockKind::Exercise, (19, 30), 90, "Gym")],
            ..known(None, &open)
        };
        let day = plan(&gym, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert_eq!(reminded(&day, "essay")[0].1, 21 * 60, "after the gym, not during it");

        let night_shift = Known {
            work_hours: vec![WorkStretch {
                starts: Timestamp::from_millis(local(WEDNESDAY, 18, 0)),
                ends: Timestamp::from_millis(local(WEDNESDAY, 22, 0)),
                said: String::new(),
            }],
            ..known(None, &open)
        };
        let day = plan(&night_shift, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        let at = reminded(&day, "essay")[0].1;
        let offset = i64::from(IST) * MINUTE;
        assert!(at >= 22 * 60, "after work, not during it: {at}");
        assert!(
            day.blocks.iter().all(|b| {
                let (from, to) = (
                    local_minute(b.starts.as_millis(), offset),
                    local_minute(b.ends().as_millis(), offset),
                );
                at < from || at >= to
            }),
            "nor in the study placed after it: {at}"
        );
    }

    #[test]
    fn a_deadline_reminder_never_rings_in_sleep_hours_or_after_it_is_due() {
        let tasks = [task("essay", Some(local(WEDNESDAY + 1, 23, 59)), None, Some(30))];
        let open: Vec<&Task> = tasks.iter().collect();

        // To bed at half past seven: no evening ring, only the morning.
        let mut early = known(None, &open);
        early.sleep =
            crate::rest::Hours::of(19 * 60 + 30, 5 * 60, crate::rest::HoursFrom::Said);
        let day = plan(&early, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        let rings = reminded(&day, "essay");
        assert_eq!(rings.len(), 1, "{rings:?}");
        assert_eq!((rings[0].0, rings[0].1), (1, 9 * 60));

        // Up at ten: the morning ring waits for them.
        let mut late = known(None, &open);
        late.sleep = crate::rest::Hours::of(60, 10 * 60, crate::rest::HoursFrom::Said);
        let day = plan(&late, Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert_eq!(reminded(&day, "essay")[1].1, 10 * 60);

        // Due at eight in the morning: the evening before, and no morning
        // ring after it is due.
        let early_due = [task("form", Some(local(WEDNESDAY + 1, 8, 0)), None, None)];
        let open: Vec<&Task> = early_due.iter().collect();
        let day = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        assert_eq!(
            reminded(&day, "form"),
            vec![(0, 20 * 60, "Task form is due tomorrow".into(), "At 8:00 am.".into())]
        );

        // Asked for after quiet hours began: no ring tonight, and tomorrow
        // morning's is still handed over.
        let tasks = [task("essay", Some(local(WEDNESDAY + 1, 23, 59)), None, Some(30))];
        let open: Vec<&Task> = tasks.iter().collect();
        let day = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 23, 30), IST);
        assert!(day.quiet);
        let rings: Vec<(i64, i64)> =
            reminded(&day, "essay").iter().map(|r| (r.0, r.1)).collect();
        assert_eq!(rings, vec![(1, 9 * 60)]);
    }

    #[test]
    fn a_task_owed_from_an_earlier_day_says_which_day_it_is_due() {
        let tasks = [task(
            "form",
            Some(local(WEDNESDAY + 2, 17, 0)),
            Some(local(WEDNESDAY - 1, 9, 0)),
            Some(30),
        )];
        let open: Vec<&Task> = tasks.iter().collect();
        let day = plan(&known(None, &open), Signals::default(), now(WEDNESDAY, 10, 0), IST);
        let row = day
            .blocks
            .iter()
            .find(|b| b.task.as_ref().is_some_and(|t| t.as_str() == "form"))
            .expect("meant for yesterday, so owed today");
        assert_eq!(row.why, "Due Friday at 5:00 pm", "not a time that reads as today");
    }
}
