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
}

impl Block {
    /// Whether this is a block of study - a review or something to learn -
    /// which is what Study mode is for (ADR-0128). Rest, tasks and breaks are
    /// not.
    pub fn studies(&self) -> bool {
        matches!(self.kind, BlockKind::Review | BlockKind::Learn)
    }

    /// When it ends.
    pub fn ends(&self) -> Timestamp {
        Timestamp::from_millis(self.starts.as_millis() + i64::from(self.minutes) * MINUTE)
    }
}

/// An instant the reader asked to hear from the app today.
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
}

/// Everything the plan is built from that the log knows.
///
/// Gathered by `Session::day`, the only place that can see all of it at once.
pub struct Known<'a> {
    /// The standing routine, if one was set.
    pub routine: Option<&'a Routine>,
    /// Tasks not yet done.
    pub tasks: &'a [&'a Task],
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
    let quiet_from = local(if short { QUIET_FROM_AFTER_SHORT } else { QUIET_FROM });
    let wakes = local(QUIET_UNTIL);
    let tone = known.tone;

    if now_ms >= quiet_from {
        return Plan { said: Some(late(tone)), quiet: true, ..Plan::default() };
    }

    // ---- how much the day holds ----
    let routine_today =
        known.routine.filter(|routine| routine.days.contains(&weekday_of(today)));
    let day_off = known.routine.is_some() && routine_today.is_none();
    let mut capacity = match (known.routine, routine_today) {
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
    let mut day = Day { blocks: Vec::new(), quiet_from, worked: 0, last_end: None };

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
        });
    }
    let fixed: Vec<(i64, i64)> = day.blocks.iter().map(span).collect();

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

    // What study there is to place, sized to the day.
    let mut room = capacity;
    let owed_minutes: u32 = owed.iter().map(|task| task_minutes(task)).sum();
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
    let study_from = routine_today
        .map(|routine| local(i64::from(routine.hour) * 60))
        .filter(|at| *at > starts)
        .unwrap_or(starts);

    // ---- a rest from the screen, or a walk, before the first thing ----
    let rest = match (long_screen, few_steps) {
        (Some(screen), _) => Some(("Away from the screen", rest_why(screen, top_app, tone))),
        (None, Some(steps)) => Some(("A walk", walk_why(steps, tone))),
        (None, None) => None,
    };
    if let Some((title, why)) = rest {
        let first = if !owed.is_empty() {
            Some(starts)
        } else if studies {
            Some(study_from)
        } else {
            fixed
                .first()
                .map(|(at, _)| at - i64::from(REST_MINUTES) * MINUTE)
                .filter(|at| *at >= starts)
        };
        if let Some(at) = first {
            day.place(
                at,
                &fixed,
                Block {
                    kind: BlockKind::Rest,
                    starts: Timestamp::EPOCH,
                    minutes: REST_MINUTES,
                    title: title.to_owned(),
                    why,
                    task: None,
                    concept: None,
                    chosen: false,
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
            },
        );
    }

    let mut from = day.last_end.unwrap_or(study_from).max(study_from);
    if review > 0 {
        day.place(
            from,
            &fixed,
            Block {
                kind: BlockKind::Review,
                starts: Timestamp::EPOCH,
                minutes: review,
                title: "Review".to_owned(),
                why: review_why(known, review, tone),
                task: None,
                concept: None,
                chosen: false,
            },
        );
        from = day.last_end.unwrap_or(from);
    }
    if let Some((concept, name)) = learn {
        day.place(
            from,
            &fixed,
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
            },
        );
        from = day.last_end.unwrap_or(from);
    }
    for task in early {
        day.place(
            from,
            &fixed,
            Block {
                kind: BlockKind::Task,
                starts: Timestamp::EPOCH,
                minutes: task_minutes(task),
                title: task.title.clone(),
                why: "Due tomorrow, and there is room for it today".to_owned(),
                task: Some(task.task.clone()),
                concept: task.concept.clone(),
                chosen: false,
            },
        );
        from = day.last_end.unwrap_or(from);
    }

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
        });
    }
    nudges.sort_by_key(|nudge| nudge.at);

    let said = day_said(&blocks, short, low, long_screen, exam_close, day_off, capacity, tone);

    Plan { blocks, said, nudges, minutes: capacity, quiet: false, focus: false }
}

/// The timeline as it is built.
struct Day {
    blocks: Vec<Block>,
    quiet_from: i64,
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
        if self.last_end.is_some_and(|end| from >= end + i64::from(BREAK_MINUTES) * MINUTE) {
            // A gap as long as a break is one.
            self.worked = 0;
        }
        let pause = (self.worked >= WORK_BEFORE_BREAK && block.kind != BlockKind::Rest)
            .then(|| clear(from, BREAK_MINUTES, fixed));
        let at = pause.map_or(from, |pause| pause + i64::from(BREAK_MINUTES) * MINUTE);
        let start = clear(at, block.minutes, fixed);
        let minutes = block.minutes.min(minutes_between(start, self.quiet_from));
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

/// The next five-minute mark at or after `millis`. Every offset in use is a
/// whole number of quarter hours, so a mark in UTC is a mark locally too.
fn mark(millis: i64) -> i64 {
    let step = MARK_MINUTES * MINUTE;
    (millis + step - 1).div_euclid(step) * step
}

fn minutes_between(from: i64, to: i64) -> u32 {
    u32::try_from(((to - from) / MINUTE).max(0)).unwrap_or(u32::MAX)
}

fn task_minutes(task: &Task) -> u32 {
    task.minutes.map_or(TASK_MINUTES, u32::from)
}

/// Why an owed task is first: how late it is, in the list's own words.
fn owed_why(task: &Task, now_ms: i64, today: i64, offset: i64) -> String {
    let days_ago = |at: Timestamp| today - (at.as_millis() + offset).div_euclid(DAY_MS);
    match task.due {
        Some(due) if due.as_millis() > now_ms => "Due today".to_owned(),
        Some(due) => match days_ago(due) {
            d if d <= 0 => "Was due earlier today".to_owned(),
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
            made: Timestamp::from_millis(0),
        }
    }

    fn known<'a>(routine: Option<&'a Routine>, tasks: &'a [&'a Task]) -> Known<'a> {
        Known {
            routine,
            tasks,
            due_cards: 20,
            review_minutes: 10,
            slipping: None,
            next: Some((ConceptId::new("gmat/ratio"), "Ratios".to_owned())),
            days_to_exam: None,
            tone: Tone::Plain,
            low_evening: false,
            sizing: crate::life::Sizing::default(),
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
        assert_eq!(essay.why, "Due today");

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
}
