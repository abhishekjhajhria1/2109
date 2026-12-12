//! Life around the studying, answered for this moment (ADR-0145).
//!
//! The queries over [`crate::projection::Life`]: where this week's exercise
//! sessions go and what happens to a missed one, how many classes each course
//! can still lose, what the rest of a course's marks need, what cannot be
//! missed this week, which tasks keep moving and what the reader said is in
//! the way, which weeks ahead hold more than the reader can, how big today
//! should be, and when to say stop.
//!
//! Every sentence a surface shows is written here (I-9). Nothing reads a clock:
//! `now` arrives as an argument, and the same log gives the same answer.

use std::collections::BTreeSet;

use crate::butler::{local_day, local_instant, weekday_name, weekday_of};
use crate::ids::{CourseId, TaskId};
use crate::op::{ClassSlot, CourseKind, ExerciseKind, Obstacle, Weekday, WorkSlot};
use crate::projection::life::{Course, ExercisePlan, Life};
use crate::projection::{Routine, Task};
use crate::rest::{Night, SHORT_NIGHT};
use crate::time::{Now, Timestamp};

const MINUTE: i64 = 60_000;
const DAY_MS: i64 = 86_400_000;

/// The window the reader's own record is read over, in days.
pub const RECORD_DAYS: i64 = 14;

/// Tasks done in [`RECORD_DAYS`] before the record is trusted to size a day.
pub const RECORD_EVIDENCE: usize = 5;

/// How far past the record a day may stretch, in percent.
pub const STRETCH: u32 = 115;

/// A task with no estimate counts as this many minutes.
pub const UNESTIMATED_MINUTES: u32 = 15;

/// A light day keeps this share of itself, in percent.
pub const LIGHT_DAY: u32 = 50;

/// Short nights in the last three before the near-exam push is withheld.
pub const SLEEP_DEBT_NIGHTS: usize = 2;

/// "Later"s on one task before the reader is asked what is in the way.
pub const LATERS_BEFORE_ASKING: u32 = 3;

/// How long an answer to "What's in the way?" stands before it may be asked
/// again, in days.
pub const OBSTACLE_DAYS: i64 = 7;

/// How far ahead the can't-miss list looks, in days.
pub const CANT_MISS_DAYS: i64 = 7;

/// From this local minute, a day that ran far past its size gets a stop sign.
pub const STOP_FROM: i64 = 21 * 60 + 30;

/// A day this much past its size, in percent, is overwork.
pub const OVERWORK: u32 = 150;

/// Near an exam, sessions shrink to this many minutes and this many a week.
pub const EXAM_SESSION_MINUTES: u16 = 30;
/// See [`EXAM_SESSION_MINUTES`].
pub const EXAM_SESSIONS: u8 = 2;

/// A hard session ends this long before quiet hours begin, in minutes.
pub const HARD_BEFORE_SLEEP: i64 = 60;

/// The walk offered instead of a hard session after a short night.
pub const WALK_MINUTES: u16 = 20;

/// The least a workout from the watch lasts to count as a session, in
/// minutes, however short the plan's sessions (ADR-0174).
pub const WORKOUT_LEAST_MINUTES: u32 = 15;

/// A workout the phone's health store recorded (ADR-0174): from a watch or a
/// fitness app, read with the reader's `SignalAllowed { workouts }` and never
/// kept - an argument, as the nights are (ADR-0073).
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Workout {
    /// When it ended.
    pub ended: Timestamp,
    /// How long it lasted.
    pub minutes: u32,
    /// What kind, in the plan's words, when Health Connect's kind maps to
    /// one; `None` for anything else (a dance class, a climb).
    pub kind: Option<ExerciseKind>,
}

/// Whether a workout of `kind` is a session of a plan of `plan` (ADR-0174).
///
/// Watches record walks on their own, so a walk to class must never tick a
/// gym plan: the kinds have to match. A run is a walk and more; a home
/// workout is whatever was done at home - strength, yoga, or a kind Health
/// Connect has no word for.
pub fn counts_for(plan: ExerciseKind, kind: Option<ExerciseKind>) -> bool {
    use ExerciseKind as K;
    match (plan, kind) {
        (K::Walk, Some(K::Walk | K::Run)) => true,
        (K::Home, Some(K::Gym | K::Yoga | K::Home) | None) => true,
        (plan, Some(kind)) => plan == kind,
        (_, None) => false,
    }
}

/// Sessions done before the reader's own best time is used.
pub const SESSIONS_FOR_BEST_TIME: usize = 3;

/// Weeks the crunch radar looks ahead, this one included.
pub const CRUNCH_WEEKS: i64 = 4;

/// A week holding more than this share of its room, in percent, is a crunch.
pub const CRUNCH_SHARE: u32 = 80;

/// A task with no estimate weighs this much in a crunch week, in minutes.
pub const CRUNCH_UNESTIMATED: u32 = 30;

// ---------------------------------------------------------------------------
// Sizing the day

/// What the record says about how big a day should be.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Default)]
pub struct Sizing {
    /// Minutes a day the reader actually got done lately, when the record is
    /// strong enough to say.
    pub proven: Option<u32>,
    /// Whether two of the last three nights were short.
    pub sleep_debt: bool,
    /// Whether today is the reader's light day.
    pub light_day: bool,
}

/// What the record says about how big today should be.
pub fn sizing(life: &Life, done: &[&Task], nights: &[Night], now: Now, offset: i16) -> Sizing {
    let today = local_day(now.instant(), offset);
    let since = local_instant(today - RECORD_DAYS, 0, offset);
    let recent: Vec<&&Task> =
        done.iter().filter(|t| t.done_at.is_some_and(|at| at >= since)).collect();
    let proven = (recent.len() >= RECORD_EVIDENCE).then(|| {
        let minutes: u32 =
            recent.iter().map(|t| t.minutes.map_or(UNESTIMATED_MINUTES, u32::from)).sum();
        minutes / RECORD_DAYS as u32
    });
    let short = nights
        .iter()
        .filter(|n| {
            let day = local_day(n.woke, offset);
            day > today - 3 && day <= today && n.minutes < SHORT_NIGHT
        })
        .count();
    Sizing {
        proven,
        sleep_debt: short >= SLEEP_DEBT_NIGHTS,
        light_day: life.light_day().is_some_and(|d| d as usize == weekday_of(today)),
    }
}

// ---------------------------------------------------------------------------
// The answer

/// Everything about life around the studying, for this moment.
#[derive(Clone, PartialEq, Debug, Default)]
pub struct Today {
    /// This week's exercise, when there is a plan.
    pub exercise: Option<ExerciseWeek>,
    /// The courses, with attendance and marks.
    pub courses: Vec<Standing>,
    /// The semester's grade point average, in tenths, when any grade is known.
    pub sgpa_tenths: Option<u32>,
    /// What cannot be missed this week, soonest first.
    pub cant_miss: Vec<CantMiss>,
    /// Tasks that keep moving, to ask what is in the way.
    pub ask: Vec<Ask>,
    /// What the core does about the answers given.
    pub fixes: Vec<Fix>,
    /// Weeks ahead that hold more than the reader can.
    pub crunch: Vec<Crunch>,
    /// How big today is, and why.
    pub size: Size,
    /// The stop sign, when the day ran far past its size.
    pub stop: Option<String>,
    /// The weekday the reader keeps light.
    pub light_day: Option<Weekday>,
    /// When the reader works, as they said it (ADR-0192), with the words
    /// Settings shows. `None` when never asked.
    pub work_hours: Option<WorkHours>,
    /// Something in the calendar over a class or an exam in the week ahead
    /// (ADR-0213), soonest first. Empty without the calendar's grant.
    pub clashes: Vec<Clash>,
}

/// The reader's work hours as they said them, and in words (ADR-0192).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct WorkHours {
    /// Each stretch of the working week, sorted; empty for "no fixed hours".
    pub slots: Vec<WorkSlot>,
    /// The week in a line: `Mon to Fri, 9 am to 6 pm`, or `No fixed hours`.
    pub said: String,
}

/// How big today is.
#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Size {
    /// The routine's minutes, or the default.
    pub routine: u32,
    /// What the record says, when it can.
    pub proven: Option<u32>,
    /// Minutes already done today.
    pub done_today: u32,
    /// Why it is the size it is, when that needs saying.
    pub said: Option<String>,
}

/// Everything the core needs to answer, gathered by the session.
pub struct Inputs<'a> {
    /// The fold.
    pub life: &'a Life,
    /// Tasks not done.
    pub open: &'a [&'a Task],
    /// Tasks done.
    pub done: &'a [&'a Task],
    /// The standing routine.
    pub routine: Option<&'a Routine>,
    /// Whole days to the exam.
    pub days_to_exam: Option<i64>,
    /// The nights the phone reported.
    pub nights: &'a [Night],
    /// When the phone's calendar says the reader is busy, when they allowed
    /// it to be read (ADR-0146). Never kept.
    pub busy: &'a [(Timestamp, Timestamp)],
    /// The workouts the phone's health store recorded, when the reader
    /// allowed them to be read (ADR-0174). Never kept.
    pub workouts: &'a [Workout],
}

/// Everything, for this moment.
pub fn today(inputs: &Inputs<'_>, now: Now, offset: i16) -> Today {
    let life = inputs.life;
    let sizing = sizing(life, inputs.done, inputs.nights, now, offset);
    let short = crate::day::last_night(inputs.nights, now, offset)
        .is_some_and(|slept| slept < SHORT_NIGHT);
    let exam_close = inputs
        .days_to_exam
        .is_some_and(|days| (0..=crate::day::EXAM_CLOSE_DAYS).contains(&days));
    let routine =
        inputs.routine.map_or(crate::day::NO_ROUTINE_MINUTES, |r| u32::from(r.minutes));
    let size = size(inputs, &sizing, routine, now, offset);
    let capacity = sized(routine, &sizing);
    let courses: Vec<Standing> = life.courses().map(standing).collect();
    Today {
        exercise: life.exercise().map(|plan| {
            // Classes, the calendar, and work hours: the gym goes after work
            // (ADR-0192).
            let mut busy = taken(life, inputs.busy, now, offset);
            busy.extend(work_around_gym(life, plan, now, offset));
            busy.sort_unstable();
            // The reader's own bedtime (ADR-0156), half an hour earlier
            // after a short night: a hard session ends an hour before it.
            let quiet =
                crate::rest::hours(life.sleep(), inputs.nights, offset).quiet_from(short);
            exercise_week(
                plan,
                life,
                &busy,
                inputs.workouts,
                sizing.light_day,
                short,
                quiet,
                exam_close,
                now,
                offset,
            )
        }),
        sgpa_tenths: sgpa(&courses),
        courses,
        cant_miss: cant_miss(inputs.open, now, offset),
        ask: ask(life, inputs.open, now),
        fixes: fixes(life, inputs.open, now),
        crunch: crunch(inputs.open, inputs.routine, capacity, now, offset),
        stop: stop(size.done_today, capacity, short, now, offset),
        size,
        light_day: life.light_day(),
        work_hours: life
            .work_hours()
            .map(|slots| WorkHours { slots: slots.to_vec(), said: work_said(slots) }),
        clashes: Vec::new(),
    }
}

const WEEKDAY_SHORT: [&str; 7] = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

/// The working week in one line (ADR-0192): days with the same hours run
/// together - `Mon to Fri, 9 am to 6 pm; Sat, 10 am to 2 pm` - and a split
/// day names both stretches - `Mon, 11 am to 3 pm and 6 pm to 11 pm`.
pub fn work_said(slots: &[WorkSlot]) -> String {
    if slots.is_empty() {
        return "No fixed hours".to_owned();
    }
    let hours = |day: usize| -> Vec<(u16, u16)> {
        let mut h: Vec<(u16, u16)> = slots
            .iter()
            .filter(|s| s.day as usize == day)
            .map(|s| (s.start, s.minutes))
            .collect();
        h.sort_unstable();
        h
    };
    let mut runs: Vec<String> = Vec::new();
    let mut day = 0;
    while day < 7 {
        let these = hours(day);
        if these.is_empty() {
            day += 1;
            continue;
        }
        let mut last = day;
        while last + 1 < 7 && hours(last + 1) == these {
            last += 1;
        }
        let days = match last - day {
            0 => WEEKDAY_SHORT[day].to_owned(),
            1 => format!("{} and {}", WEEKDAY_SHORT[day], WEEKDAY_SHORT[last]),
            _ => format!("{} to {}", WEEKDAY_SHORT[day], WEEKDAY_SHORT[last]),
        };
        let shifts: Vec<String> =
            these.iter().map(|(start, minutes)| shift_said(*start, *minutes)).collect();
        runs.push(format!("{days}, {}", shifts.join(" and ")));
        day = last + 1;
    }
    runs.join("; ")
}

/// One stretch of work in words, as the drawing says it (ADR-0192): *"9 to
/// 6"* for an office day - begun between 7 and 10 in the morning, over by 7
/// in the evening, and ending on a smaller hour than it began - which
/// nobody reads any other way. Every other shift keeps its halves: *"10 pm
/// to 6 am"*, *"8 am to 8 pm"* (a bare *"8 to 8"* reads as nothing),
/// *"11 am to 7 pm"* (a bare *"11 to 7"* is also a night shift), *"9 am to
/// 12 pm"*.
pub fn shift_said(start: u16, minutes: u16) -> String {
    let (from, to) = (i64::from(start), i64::from(start) + i64::from(minutes));
    if (7 * 60..=10 * 60).contains(&from)
        && to > 12 * 60
        && to <= 19 * 60
        && to - 12 * 60 < from
    {
        let bare = |minute: i64| {
            let (h, m) = ((minute / 60 + 11) % 12 + 1, minute % 60);
            if m == 0 {
                format!("{h}")
            } else {
                format!("{h}:{m:02}")
            }
        };
        format!("{} to {}", bare(from), bare(to))
    } else {
        format!("{} to {}", crate::ready::said_time(from), crate::ready::said_time(to))
    }
}

/// The stretches of the reader's work hours that fall in local day `day`
/// (ADR-0192): yesterday's slots that run past midnight, and today's. Each
/// keeps its real start and end, so a night shift begun yesterday still
/// reads *"At work until 6:00"* at two in the morning. Stretches that touch
/// are one. Empty when the reader has no fixed hours, or was never asked.
pub fn work_stretches(life: &Life, day: i64, offset: i16) -> Vec<crate::day::WorkStretch> {
    let Some(slots) = life.work_hours() else {
        return Vec::new();
    };
    let midnight = local_instant(day, 0, offset).as_millis();
    let next = local_instant(day + 1, 0, offset).as_millis();
    // A day off (ADR-0203) has no work of its own; a night shift from the
    // evening before still runs into its morning.
    let mut spans: Vec<(i64, i64)> = (day - 1..=day)
        .filter(|d| !life.is_off(*d))
        .flat_map(|d| {
            let weekday = weekday_of(d);
            slots.iter().filter(move |s| s.day as usize == weekday).map(move |s| {
                let start = local_instant(d, i64::from(s.start), offset).as_millis();
                (start, start + i64::from(s.minutes) * MINUTE)
            })
        })
        .filter(|(from, to)| *to > midnight && *from < next)
        .collect();
    spans.sort_unstable();
    let mut joined: Vec<(i64, i64)> = Vec::new();
    for (from, to) in spans {
        match joined.last_mut() {
            Some(last) if from <= last.1 => last.1 = last.1.max(to),
            _ => joined.push((from, to)),
        }
    }
    joined
        .into_iter()
        .map(|(from, to)| crate::day::WorkStretch {
            starts: Timestamp::from_millis(from),
            ends: Timestamp::from_millis(to),
            said: format!("At work until {}", crate::day::free_clock_at(to, offset)),
        })
        .collect()
}

/// The work hours a gym session must clear, from a week back to a week
/// ahead (ADR-0192): every stretch of work, except on a day whose exercise
/// window lies inside one. That window is a lunchtime the reader chose, and
/// it stands.
fn work_around_gym(
    life: &Life,
    plan: &ExercisePlan,
    now: Now,
    offset: i16,
) -> Vec<(Timestamp, Timestamp)> {
    let today = local_day(now.instant(), offset);
    let mut out: Vec<(Timestamp, Timestamp)> = Vec::new();
    for day in today - 7..=today + 7 {
        let stretches = work_stretches(life, day, offset);
        let window = (
            local_instant(day, i64::from(plan.from), offset),
            local_instant(day, i64::from(plan.until), offset),
        );
        let chosen = stretches.iter().any(|w| w.starts <= window.0 && window.1 <= w.ends);
        if !chosen {
            out.extend(stretches.iter().map(|w| (w.starts, w.ends)));
        }
    }
    out
}

/// Today's size in minutes, from the routine and the record (ADR-0145).
pub fn sized(routine: u32, sizing: &Sizing) -> u32 {
    let mut minutes = routine;
    if let Some(proven) = sizing.proven {
        minutes = minutes.min((proven * STRETCH / 100).max(crate::day::NO_ROUTINE_MINUTES));
    }
    if sizing.light_day {
        minutes = minutes * LIGHT_DAY / 100;
    }
    minutes
}

fn size(inputs: &Inputs<'_>, sizing: &Sizing, routine: u32, now: Now, offset: i16) -> Size {
    let today = local_day(now.instant(), offset);
    let done_today = inputs
        .done
        .iter()
        .filter(|t| t.done_at.is_some_and(|at| local_day(at, offset) == today))
        .map(|t| t.minutes.map_or(UNESTIMATED_MINUTES, u32::from))
        .sum();
    let sized = sized(routine, sizing);
    let said = if sizing.light_day {
        Some("Your light day: half the usual, and nothing new.".to_owned())
    } else if sized < routine {
        Some(format!(
            "Sized to about {} minutes: what you've really been doing lately, plus a little.",
            sized
        ))
    } else if sizing.sleep_debt {
        Some("A few short nights: no extra push today, even near an exam.".to_owned())
    } else {
        None
    };
    Size { routine, proven: sizing.proven, done_today, said }
}

// ---------------------------------------------------------------------------
// Exercise

/// This week's exercise.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct ExerciseWeek {
    /// What kind.
    pub kind: ExerciseKind,
    /// Sessions this week, after any near-exam shrink.
    pub target: u8,
    /// Sessions done this week.
    pub done: u8,
    /// Minutes a session this week.
    pub minutes: u16,
    /// Monday to Sunday.
    pub days: Vec<ExerciseDay>,
    /// Today's session, when there is one.
    pub today: Option<Session>,
    /// What to say about the week, in a line.
    pub said: String,
}

/// One day of the week's exercise.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct ExerciseDay {
    /// Monday as 0.
    pub weekday: usize,
    /// What the day holds.
    pub state: DayState,
    /// When a planned session starts, in local minutes.
    pub start: Option<u16>,
    /// Whether it is today.
    pub today: bool,
}

/// What a day of the exercise week holds.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum DayState {
    /// A session was done.
    Done,
    /// A session is planned.
    Planned,
    /// The reader said it would not happen.
    Skipped,
    /// Nothing.
    Rest,
}

/// Today's session.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Session {
    /// When it starts, in local minutes.
    pub start: u16,
    /// How long it is.
    pub minutes: u16,
    /// Whether a walk is offered instead, after a short night.
    pub walk_instead: bool,
}

/// The local minute past midnight of an instant, on the reader's clock.
pub fn local_minute_of(at: Timestamp, offset: i16) -> i64 {
    local_minute(at, offset)
}

fn local_minute(at: Timestamp, offset: i16) -> i64 {
    (at.as_millis() + i64::from(offset) * MINUTE).rem_euclid(DAY_MS) / MINUTE
}

/// Where this week's sessions go (ADR-0145).
///
/// A weekly target, never a daily streak. Sessions go in the plan's window,
/// a hard one ending an hour before the reader's bedtime (`quiet`, local
/// minutes, past 1440 when bed is after midnight); hard sessions keep a day
/// between them. A missed or skipped day is re-placed on the next day that
/// fits; never two in one day; and when the week cannot fit them all, it says
/// so instead of piling them up.
#[allow(clippy::too_many_arguments)]
pub fn exercise_week(
    plan: &ExercisePlan,
    life: &Life,
    busy: &[(Timestamp, Timestamp)],
    workouts: &[Workout],
    light_day: bool,
    short: bool,
    quiet: i64,
    exam_close: bool,
    now: Now,
    offset: i16,
) -> ExerciseWeek {
    let today = local_day(now.instant(), offset);
    let monday = today - weekday_of(today) as i64;
    let sunday = monday + 6;
    let in_week = |at: &Timestamp| {
        let d = local_day(*at, offset);
        (monday..=sunday).contains(&d).then_some(d)
    };
    let target = if exam_close { plan.per_week.min(EXAM_SESSIONS) } else { plan.per_week };
    let minutes =
        if exam_close { plan.minutes.min(EXAM_SESSION_MINUTES) } else { plan.minutes };
    // A session the reader logged, or a workout the watch recorded that is
    // this plan's kind and at least half a session long (ADR-0174).
    let least = (u32::from(minutes) / 2).max(WORKOUT_LEAST_MINUTES);
    let done_days: BTreeSet<i64> = life
        .sessions()
        .iter()
        .filter_map(|(at, _)| in_week(at))
        .chain(
            workouts
                .iter()
                .filter(|w| w.minutes >= least && counts_for(plan.kind, w.kind))
                .filter_map(|w| in_week(&w.ended)),
        )
        .collect();
    let skipped_days: BTreeSet<i64> = life.skipped().iter().filter_map(in_week).collect();
    let latest_end =
        i64::from(plan.until).min(if plan.hard { quiet - HARD_BEFORE_SLEEP } else { quiet });
    let latest_start = latest_end - i64::from(minutes);

    // The reader's own best time, once there is a record of it: the middle
    // of when their sessions actually began.
    let mut starts: Vec<i64> = life
        .sessions()
        .iter()
        .map(|(at, m)| local_minute(*at, offset) - i64::from(*m))
        .filter(|start| *start >= 0)
        .collect();
    starts.sort_unstable();
    let preferred = if starts.len() >= SESSIONS_FOR_BEST_TIME {
        starts[starts.len() / 2]
            .clamp(i64::from(plan.from), latest_start.max(i64::from(plan.from)))
    } else {
        i64::from(plan.from)
    };
    let now_minute = local_minute(now.instant(), offset);
    let today_start = {
        let earliest = ((now_minute + 5 + 14) / 15) * 15;
        preferred.max(earliest)
    };

    // Where a session can go on day `d`: the first quarter hour from the
    // preferred time that is clear of every class and busy time (ADR-0146),
    // else the first from the window's start; none when the day is full.
    let slot_on = |d: i64| -> Option<i64> {
        let taken = minutes_on(busy, d, offset);
        let clear_from = |mut at: i64, until: i64| -> Option<i64> {
            while at <= until {
                match taken
                    .iter()
                    .find(|(start, end)| at < *end && at + i64::from(minutes) > *start)
                {
                    Some((_, end)) => at = ((end + 14) / 15) * 15,
                    None => return Some(at),
                }
            }
            None
        };
        if d == today {
            return clear_from(today_start, latest_start);
        }
        clear_from(preferred, latest_start)
            .or_else(|| clear_from(i64::from(plan.from), preferred.min(latest_start)))
    };
    let remaining = usize::from(target).saturating_sub(done_days.len());
    let fits = |d: i64| -> bool {
        if done_days.contains(&d) || skipped_days.contains(&d) {
            return false;
        }
        slot_on(d).is_some()
    };
    let mut placed: Vec<i64> = Vec::new();
    let place = |gap: i64, placed: &mut Vec<i64>| {
        for d in today..=sunday {
            if placed.len() >= remaining {
                break;
            }
            if placed.contains(&d) || !fits(d) {
                continue;
            }
            if light_day && d == today && plan.hard {
                continue;
            }
            let near = done_days.iter().chain(placed.iter()).any(|a| (a - d).abs() < gap);
            if near {
                continue;
            }
            placed.push(d);
        }
    };
    place(2, &mut placed);
    if !plan.hard && placed.len() < remaining {
        place(1, &mut placed);
    }
    placed.sort_unstable();
    let short_by = remaining - placed.len();

    let days = (monday..=sunday)
        .map(|d| {
            let state = if done_days.contains(&d) {
                DayState::Done
            } else if placed.contains(&d) {
                DayState::Planned
            } else if skipped_days.contains(&d) {
                DayState::Skipped
            } else {
                DayState::Rest
            };
            let start = (state == DayState::Planned)
                .then(|| slot_on(d).and_then(|at| u16::try_from(at).ok()))
                .flatten();
            ExerciseDay { weekday: (d - monday) as usize, state, start, today: d == today }
        })
        .collect::<Vec<_>>();

    let todays = placed.contains(&today).then(|| Session {
        start: slot_on(today).and_then(|at| u16::try_from(at).ok()).unwrap_or(plan.from),
        minutes,
        walk_instead: short && plan.hard,
    });
    let done = u8::try_from(done_days.len()).unwrap_or(u8::MAX);
    let said = exercise_said(
        plan.kind,
        &todays,
        done_days.contains(&today),
        skipped_days.contains(&today),
        placed.iter().find(|d| **d > today).map(|d| (*d, slot_on(*d).unwrap_or(preferred))),
        monday,
        target,
        done,
        short_by,
        exam_close,
    );
    ExerciseWeek { kind: plan.kind, target, done, minutes, days, today: todays, said }
}

#[allow(clippy::too_many_arguments)]
fn exercise_said(
    kind: ExerciseKind,
    todays: &Option<Session>,
    done_today: bool,
    skipped_today: bool,
    next: Option<(i64, i64)>,
    monday: i64,
    target: u8,
    done: u8,
    short_by: usize,
    exam_close: bool,
) -> String {
    let what = kind_word(kind);
    let mut line = if let Some(s) = todays {
        if s.walk_instead {
            format!(
                "{what} at {}. After a short night, a {WALK_MINUTES}-minute walk instead is fine.",
                clock(i64::from(s.start))
            )
        } else {
            format!("{what} at {}, {} minutes.", clock(i64::from(s.start)), s.minutes)
        }
    } else if done_today {
        format!("{what} done today. {done} of {target} this week.")
    } else if let Some((next, start)) = next {
        let when = DAYS[((next - monday).rem_euclid(7)) as usize];
        if skipped_today {
            format!("Moved to {when} at {}. Nothing is owed.", clock(start))
        } else {
            format!("Next {}: {when} at {}.", what.to_lowercase(), clock(start))
        }
    } else if done >= target {
        format!("{done} of {target} this week. That's the week done.")
    } else {
        format!("{done} of {target} this week.")
    };
    if short_by > 0 {
        let fits = usize::from(target).saturating_sub(short_by);
        line.push_str(&format!(" This week fits {fits} of {target}, and that's fine."));
    }
    if exam_close {
        line.push_str(" Exams are close: shorter sessions this week.");
    }
    line
}

/// The days of the week, Monday first.
pub const DAYS: [&str; 7] = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

pub(crate) fn kind_word(kind: ExerciseKind) -> &'static str {
    match kind {
        ExerciseKind::Gym => "Gym",
        ExerciseKind::Run => "Run",
        ExerciseKind::Sport => "Sport",
        ExerciseKind::Yoga => "Yoga",
        ExerciseKind::Home => "Workout",
        ExerciseKind::Walk => "Walk",
    }
}

/// A local minute as a clock reads: `6:00 pm`.
pub fn clock(minute: i64) -> String {
    let minute = minute.rem_euclid(24 * 60);
    let (h, m) = (minute / 60, minute % 60);
    let (h12, half) = match h {
        0 => (12, "am"),
        1..=11 => (h, "am"),
        12 => (12, "pm"),
        _ => (h - 12, "pm"),
    };
    format!("{h12}:{m:02} {half}")
}

// ---------------------------------------------------------------------------
// The week's taken time (ADR-0146)

/// Every class in the timetable from yesterday to a week ahead, and every
/// busy time the calendar gave, as instants: what a session must not land on.
pub fn taken(
    life: &Life,
    busy: &[(Timestamp, Timestamp)],
    now: Now,
    offset: i16,
) -> Vec<(Timestamp, Timestamp)> {
    let today = local_day(now.instant(), offset);
    let mut out: Vec<(Timestamp, Timestamp)> = busy.to_vec();
    for day in today - 7..=today + 7 {
        for (_, slot) in classes_on(life, day) {
            out.push(slot_span(day, slot, offset));
        }
    }
    out.sort_unstable();
    out
}

/// The classes on local day `day`, by start: each course with its slot.
pub fn classes_on(life: &Life, day: i64) -> Vec<(&Course, ClassSlot)> {
    let weekday = weekday_of(day);
    // On a day off (ADR-0203) college is not on; a weekly slot still is.
    let off = life.is_off(day);
    let mut out: Vec<(&Course, ClassSlot)> = life
        .courses()
        .filter(|course| !(off && course.kind.is_class()))
        .flat_map(|course| {
            course
                .slots
                .iter()
                .filter(move |slot| slot.day as usize == weekday)
                .map(move |slot| (course, *slot))
        })
        .collect();
    out.sort_by(|a, b| a.1.start.cmp(&b.1.start).then_with(|| a.0.course.cmp(&b.0.course)));
    out
}

/// When one class on local day `day` starts and ends.
pub fn slot_span(day: i64, slot: ClassSlot, offset: i16) -> (Timestamp, Timestamp) {
    let start = local_instant(day, i64::from(slot.start), offset);
    let end = local_instant(day, i64::from(slot.start) + i64::from(slot.minutes), offset);
    (start, end)
}

/// The parts of `spans` that fall on local day `day`, in local minutes.
fn minutes_on(spans: &[(Timestamp, Timestamp)], day: i64, offset: i16) -> Vec<(i64, i64)> {
    let midnight = local_instant(day, 0, offset).as_millis();
    let next = midnight + DAY_MS;
    spans
        .iter()
        .map(|(from, to)| (from.as_millis().max(midnight), to.as_millis().min(next)))
        .filter(|(from, to)| to > from)
        .map(|(from, to)| ((from - midnight) / MINUTE, (to - midnight + MINUTE - 1) / MINUTE))
        .collect()
}

/// The blocks the reader's own week puts in today (ADR-0146): each class in
/// the timetable, and today's exercise session when one is planned. The day
/// planner places them as they are and flows everything else around them.
pub fn fixed_today(
    life: &Life,
    today: &Today,
    now: Now,
    offset: i16,
) -> Vec<crate::day::Block> {
    use crate::day::{Block, BlockKind};
    let day = local_day(now.instant(), offset);
    let mut out = Vec::new();
    for (course, slot) in classes_on(life, day) {
        let (start, _) = slot_span(day, slot, offset);
        let standing = today.courses.iter().find(|s| s.course == course.course);
        let why = match standing {
            _ if !course.kind.is_class() => "Every week, from your timetable".to_owned(),
            Some(s) if s.to_recover.is_some() || s.safe_misses == Some(0) => {
                format!("Class. {}", s.attendance_said)
            }
            _ => "Class, from your timetable".to_owned(),
        };
        out.push(Block {
            kind: BlockKind::Class,
            starts: start,
            minutes: u32::from(slot.minutes),
            title: course.name.clone(),
            why,
            task: None,
            concept: None,
            chosen: false,
            skill: None,
            // Only a class's attendance is kept; a shift or a standup is
            // planned around and nobody marks it (ADR-0146).
            course: course.kind.is_class().then(|| course.course.clone()),
        });
    }
    if let Some((week, session)) =
        today.exercise.as_ref().and_then(|w| w.today.as_ref().map(|s| (w, s)))
    {
        let minutes = if session.walk_instead { WALK_MINUTES } else { session.minutes };
        out.push(Block {
            kind: BlockKind::Exercise,
            starts: local_instant(day, i64::from(session.start), offset),
            minutes: u32::from(minutes),
            title: if session.walk_instead {
                "A walk".to_owned()
            } else {
                kind_word(week.kind).to_owned()
            },
            why: if session.walk_instead {
                format!(
                    "Instead of {}, after a short night",
                    kind_word(week.kind).to_lowercase()
                )
            } else {
                format!(
                    "From your exercise plan, {} of {} this week",
                    week.done + 1,
                    week.target
                )
            },
            task: None,
            concept: None,
            chosen: false,
            skill: None,
            course: None,
        });
    }
    out
}

// ---------------------------------------------------------------------------
// Courses

/// One course, standing.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Standing {
    /// Which course.
    pub course: CourseId,
    /// What it is called.
    pub name: String,
    /// Its credits.
    pub credits: u8,
    /// Classes attended and held.
    pub attended: u32,
    /// See [`Standing::attended`].
    pub held: u32,
    /// Attendance so far, in percent, when any class is marked.
    pub percent: Option<u32>,
    /// The attendance it needs.
    pub min_attendance: u8,
    /// Classes that can still be missed, when above the line.
    pub safe_misses: Option<u32>,
    /// Classes in a row it takes to get back over the line, when under it.
    pub to_recover: Option<u32>,
    /// What the attendance means, in a line.
    pub attendance_said: String,
    /// The weighted percent earned so far, in tenths.
    pub earned_tenths: u32,
    /// How much of the final percent has been assessed.
    pub assessed: u32,
    /// The percent the rest needs for the target, when there is one.
    pub needed: Option<u32>,
    /// What the marks mean, in a line, when there are any.
    pub marks_said: Option<String>,
    /// The final percent aimed for.
    pub target: Option<u8>,
    /// The grade point, once known.
    pub points: Option<u8>,
    /// How many marks are recorded.
    pub marks: usize,
    /// When its classes are in a week (ADR-0146).
    pub slots: Vec<ClassSlot>,
    /// A class, or something else done every week (ADR-0146).
    pub kind: CourseKind,
    /// When its next exam begins, once said (ADR-0201).
    pub exam: Option<Timestamp>,
}

/// One course's attendance and marks (ADR-0145).
pub fn standing(course: &Course) -> Standing {
    let (attended, held, min) =
        (course.attended, course.held, u32::from(course.min_attendance));
    let percent = (held > 0 && course.kind.is_class()).then(|| attended * 100 / held);
    let (safe_misses, to_recover, attendance_said) = if !course.kind.is_class() {
        (None, None, "Every week. Your days are planned around it; nothing to mark.".to_owned())
    } else if held == 0 {
        (None, None, "No classes marked yet.".to_owned())
    } else if min == 0 {
        (None, None, format!("{attended} of {held} attended. No attendance rule set."))
    } else if attended * 100 >= min * held {
        let misses = attended * 100 / min - held;
        let said = match misses {
            0 => format!(
                "{attended} of {held} attended. Right on the line: don't miss the next one."
            ),
            1 => format!("{attended} of {held} attended. You can miss 1 more class."),
            n => format!("{attended} of {held} attended. You can miss {n} more classes."),
        };
        (Some(misses), None, said)
    } else if min >= 100 {
        (None, None, format!("{attended} of {held} attended. This course needs every class."))
    } else {
        let need = (min * held - 100 * attended).div_ceil(100 - min);
        (
            None,
            Some(need),
            format!(
                "{attended} of {held} attended, under {min}%. Attend the next {need} to get back over the line."
            ),
        )
    };

    let assessed: u32 = course.marks.iter().map(|m| u32::from(m.weight)).sum::<u32>().min(100);
    let earned_tenths: u32 = course
        .marks
        .iter()
        .map(|m| u32::from(m.got) * u32::from(m.weight) * 10 / u32::from(m.out_of.max(1)))
        .sum();
    let remaining = 100 - assessed;
    let needed = course.target.and_then(|target| {
        (remaining > 0).then(|| {
            let still = (u32::from(target) * 10).saturating_sub(earned_tenths);
            (still * 10).div_ceil(remaining)
        })
    });
    let marks_said = (!course.marks.is_empty()).then(|| {
        let earned = format!("{}.{}", earned_tenths / 10, earned_tenths % 10);
        match (course.target, needed) {
            (Some(target), Some(needed)) if needed > 100 => format!(
                "{earned}% earned of {assessed}% assessed. {target}% is out of reach now; the rest decides what is."
            ),
            (Some(target), Some(needed)) => format!(
                "{earned}% earned of {assessed}% assessed. {target}% needs {needed}% in the remaining {remaining}%."
            ),
            _ => format!("{earned}% earned of {assessed}% assessed so far."),
        }
    });

    Standing {
        slots: course.slots.clone(),
        kind: course.kind,
        exam: course.exam,
        course: course.course.clone(),
        name: course.name.clone(),
        credits: course.credits,
        attended,
        held,
        percent,
        min_attendance: course.min_attendance,
        safe_misses,
        to_recover,
        attendance_said,
        earned_tenths,
        assessed,
        needed,
        marks_said,
        target: course.target,
        points: course.points,
        marks: course.marks.len(),
    }
}

/// What is worth hearing just before a class of `course` that starts at
/// `starts` (ADR-0210): its attendance when it is under the line, one miss
/// from dropping under it, or one to spare; its exam when it falls inside the
/// course's revision window; and the time of today's revision for it, when
/// the plan has one (`revise_at`). `None` when there is nothing to say, which
/// is most classes: the line is sent only when it changes what the reader
/// does.
///
/// Every word is the core's (I-9), from the reader's own marks, timetable
/// and exam date; nothing is read from the phone and nothing is written.
pub fn before_class(
    course: &Course,
    starts: Timestamp,
    revise_at: Option<Timestamp>,
    utc_offset_minutes: i16,
) -> Option<String> {
    if !course.kind.is_class() {
        return None;
    }
    let s = standing(course);
    let min = s.min_attendance;
    let mut parts: Vec<String> = Vec::new();
    match (s.percent, s.to_recover, s.safe_misses) {
        (Some(p), Some(1), _) => {
            parts.push(format!("Attendance {p}%, under {min}%: this one gets you back over."));
        }
        (Some(p), Some(need), _) => parts.push(format!(
            "Attendance {p}%, under {min}%: attend the next {need} to get back over."
        )),
        (Some(p), None, Some(0)) => {
            parts.push(format!("Attendance {p}%: miss this one and you drop under {min}%."));
        }
        (Some(p), None, Some(1)) => {
            parts.push(format!("Attendance {p}%: you can miss 1 more class."));
        }
        _ => {}
    }
    if let Some(exam) = course.exam.filter(|exam| *exam > starts) {
        let days = local_day(exam, utc_offset_minutes) - local_day(starts, utc_offset_minutes);
        match days {
            0 => parts.push("Exam today.".to_owned()),
            1 => parts.push("Exam tomorrow.".to_owned()),
            n if n <= crate::revision::window_for(course) => {
                parts.push(format!("Exam in {n} days."));
            }
            _ => {}
        }
    }
    if let Some(at) = revise_at {
        parts.push(format!(
            "Revision at {} today.",
            clock(local_minute_of(at, utc_offset_minutes))
        ));
    }
    (!parts.is_empty()).then(|| parts.join(" "))
}

/// How long an exam is taken to last when something is over it: three
/// hours, the length of a university paper. The reader gives only when it
/// begins (ADR-0201).
const EXAM_MINUTES: i64 = 180;
/// A busy time this long or longer is a day marked in the calendar, not an
/// hour taken out of it, and says nothing about one class.
const ALL_DAY_MS: i64 = 12 * 3_600_000;
/// How near a busy time's ends must be to a class's for it to be that
/// class, written in the calendar too.
const SAME_MS: i64 = 10 * 60_000;
/// How many days ahead a clash is looked for: today and the six after it.
const CLASH_DAYS: i64 = 7;

/// Something in the reader's calendar over a class, a lab or an exam
/// (ADR-0213).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Clash {
    /// The course.
    pub course: CourseId,
    /// Whether it is the course's exam rather than a class.
    pub exam: bool,
    /// When the class or the exam begins.
    pub starts: Timestamp,
    /// The busy time over it.
    pub from: Timestamp,
    /// See [`Clash::from`].
    pub to: Timestamp,
    /// The line *Needs you* says: *Tomorrow: Team call at 9:00 am is over
    /// Physics. You have 1 miss to spare.*
    pub said: String,
}

/// What in the calendar is over a class or an exam, from now to the end of
/// the sixth day after today (ADR-0213). `busy` is what the reader allowed
/// the calendar to give - start and end, and a name only with the meeting
/// names' grant - so with no grant there is nothing here.
///
/// A busy time that ends as the class starts is not over it; one that is
/// the class itself, written in the calendar too, is not either; a whole
/// day marked in the calendar says nothing about one class; and a class on
/// a day off is not on (ADR-0203).
pub fn clashes(
    life: &Life,
    busy: &[crate::day::BusyTime],
    now: Now,
    offset: i16,
) -> Vec<Clash> {
    let today = local_day(now.instant(), offset);
    let horizon = local_instant(today + CLASH_DAYS, 0, offset);
    let busy: Vec<&crate::day::BusyTime> = busy
        .iter()
        .filter(|b| b.to.as_millis() - b.from.as_millis() < ALL_DAY_MS && b.to > now.instant())
        .collect();
    let over = |start: Timestamp, end: Timestamp| {
        busy.iter().copied().find(|b| {
            let itself = (b.from.as_millis() - start.as_millis()).abs() <= SAME_MS
                && (b.to.as_millis() - end.as_millis()).abs() <= SAME_MS;
            b.from < end && b.to > start && !itself
        })
    };
    let mut out = Vec::new();
    for day in today..today + CLASH_DAYS {
        for (course, slot) in classes_on(life, day) {
            if !course.kind.is_class() {
                continue;
            }
            let (start, end) = slot_span(day, slot, offset);
            // Gone, or already marked: nothing to decide.
            if end <= now.instant() || course.recent_marks.iter().any(|m| *m >= start) {
                continue;
            }
            if let Some(b) = over(start, end) {
                out.push(clash(course, false, start, b, today, offset));
            }
        }
    }
    for course in life.courses().filter(|c| c.kind.is_class()) {
        let Some(exam) = course.exam.filter(|exam| *exam < horizon) else { continue };
        let end = Timestamp::from_millis(exam.as_millis() + EXAM_MINUTES * 60_000);
        if end <= now.instant() {
            continue;
        }
        if let Some(b) = over(exam, end) {
            out.push(clash(course, true, exam, b, today, offset));
        }
    }
    out.sort_by(|a, b| a.starts.cmp(&b.starts).then_with(|| a.course.cmp(&b.course)));
    out
}

/// One clash, worded with the course's standing: the same numbers as the
/// line before a class (ADR-0210).
fn clash(
    course: &Course,
    exam: bool,
    starts: Timestamp,
    busy: &crate::day::BusyTime,
    today: i64,
    offset: i16,
) -> Clash {
    let day = local_day(starts, offset);
    let when = match day - today {
        0 => "Today",
        1 => "Tomorrow",
        _ => weekday_name(weekday_of(day)),
    };
    let what = busy.title.as_deref().unwrap_or("Something in your calendar");
    let at = clock(local_minute_of(busy.from, offset));
    let over = if exam { format!("your {} exam", course.name) } else { course.name.clone() };
    let mut said = format!("{when}: {what} at {at} is over {over}.");
    if !exam {
        let s = standing(course);
        let min = s.min_attendance;
        let more = match (s.percent, s.to_recover, s.safe_misses) {
            (Some(p), Some(_), _) => {
                Some(format!("Attendance {p}%, under {min}%: you need this one."))
            }
            (Some(_), None, Some(0)) => Some(format!("Miss it and you drop under {min}%.")),
            (Some(_), None, Some(1)) => Some("You have 1 miss to spare.".to_owned()),
            (Some(_), None, Some(n)) => Some(format!("You have {n} misses to spare.")),
            _ => None,
        };
        if let Some(more) = more {
            said = format!("{said} {more}");
        }
    }
    Clash { course: course.course.clone(), exam, starts, from: busy.from, to: busy.to, said }
}

/// The semester's grade point average, in tenths, from the courses whose
/// grade points are known.
pub fn sgpa(courses: &[Standing]) -> Option<u32> {
    let graded: Vec<&Standing> =
        courses.iter().filter(|c| c.points.is_some() && c.credits > 0).collect();
    let credits: u32 = graded.iter().map(|c| u32::from(c.credits)).sum();
    (credits > 0).then(|| {
        let weighted: u32 = graded
            .iter()
            .map(|c| u32::from(c.credits) * u32::from(c.points.unwrap_or(0)))
            .sum();
        weighted * 10 / credits
    })
}

// ---------------------------------------------------------------------------
// Can't miss, what's in the way, crunch, stop

/// Something with a fixed date this week.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct CantMiss {
    /// Which task.
    pub task: TaskId,
    /// What it is.
    pub title: String,
    /// When it is due.
    pub due: Timestamp,
    /// When, in a word: `Today`, `Tomorrow`, `Fri`, `Overdue`.
    pub when: String,
    /// Whether it is past due.
    pub overdue: bool,
}

/// Tasks with a fixed date in the next week, and any past due, soonest first.
/// The engine never drops these (ADR-0145).
pub fn cant_miss(open: &[&Task], now: Now, offset: i16) -> Vec<CantMiss> {
    let today = local_day(now.instant(), offset);
    let until = local_instant(today + CANT_MISS_DAYS + 1, 0, offset);
    let mut items: Vec<CantMiss> = open
        .iter()
        .filter_map(|t| {
            let due = t.due?;
            (due < until).then(|| {
                let day = local_day(due, offset);
                let overdue = due < now.instant() && day < today;
                let when = if overdue {
                    "Overdue".to_owned()
                } else if day == today {
                    "Today".to_owned()
                } else if day == today + 1 {
                    "Tomorrow".to_owned()
                } else {
                    DAYS[weekday_of(day)].to_owned()
                };
                CantMiss { task: t.task.clone(), title: t.title.clone(), due, when, overdue }
            })
        })
        .collect();
    items.sort_by(|a, b| a.due.cmp(&b.due).then_with(|| a.task.cmp(&b.task)));
    items
}

/// The local minute a deadline falls on, or `None` for the last minute of a
/// day - what a deadline said without a time is due by (`Intention::due`,
/// `FoundDate::due`), and so reads as the day alone.
pub fn due_minute(due: Timestamp, offset: i16) -> Option<i64> {
    let minute = local_minute(due, offset);
    (minute != 24 * 60 - 1).then_some(minute)
}

/// A local minute as the day's time column reads: `5:00`, `10:30`.
pub(crate) fn column_clock(minute: i64) -> String {
    let (h, m) = (minute / 60, minute % 60);
    let h12 = match h % 12 {
        0 => 12,
        h => h,
    };
    format!("{h12}:{m:02}")
}

/// Something due soon, worded for Today's due list (feat-deadlines): a task
/// with a fixed date, or the exam.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct DueSoon {
    /// Which task; `None` for the exam, which has no tick.
    pub task: Option<TaskId>,
    /// What it is.
    pub title: String,
    /// When it is due; the exam's day begins it.
    pub due: Timestamp,
    /// The time column: `Today`, `Yesterday`, `Fri`, `Sat 9:00`.
    pub when: String,
    /// The line under it: `Due 5:00 pm`, `By the end of the day`,
    /// `Was due yesterday at 5:00 pm`, `Your exam`.
    pub said: String,
    /// Whether it is past due.
    pub overdue: bool,
    /// Its sheet's first line: `Due Friday, by the end of the day`, `Due
    /// tomorrow at 5:00 pm`, `Was due yesterday`, `Your exam is on Saturday`.
    pub long: String,
    /// Where it came from: `To do` or `From a note`, as a day row says
    /// it; `None` for the exam.
    pub from: Option<&'static str>,
    /// When the phone will ring for it (ADR-0193): `Reminders tonight at
    /// 8:00 pm and Friday at 9:00 am`. Filled in from the day's nudges by
    /// whoever planned the day ([`reminds_said`]); `None` when nothing ahead
    /// is set to ring.
    pub reminds: Option<String>,
}

/// When a deadline will ring, for its sheet (ADR-0193): `Reminder tomorrow at
/// 9:00 am`, `Reminders tonight at 8:00 pm and Friday at 9:00 am`. Only what
/// is still ahead; `None` when nothing is.
pub fn reminds_said(rings: &[Timestamp], now: Now, offset: i16) -> Option<String> {
    let today = local_day(now.instant(), offset);
    let mut ahead: Vec<Timestamp> =
        rings.iter().copied().filter(|at| *at > now.instant()).collect();
    ahead.sort();
    ahead.dedup();
    let said: Vec<String> = ahead
        .iter()
        .map(|at| {
            let (day, minute) = (local_day(*at, offset), local_minute(*at, offset));
            let on = match day - today {
                0 if minute >= 17 * 60 => "tonight".to_owned(),
                0 => "today".to_owned(),
                // An evening ring moved past midnight by a late shift.
                1 if minute < 5 * 60 => "tonight".to_owned(),
                1 => "tomorrow".to_owned(),
                _ => weekday_name(weekday_of(day)).to_owned(),
            };
            format!("{on} at {}", clock(minute))
        })
        .collect();
    match said.as_slice() {
        [] => None,
        [one] => Some(format!("Reminder {one}")),
        [rest @ .., last] => Some(format!("Reminders {} and {last}", rest.join(", "))),
    }
}

/// Today's due list: what can't be missed in the next week, anything past
/// due first, and the exam when it falls in that week - leaving out what
/// today's plan already holds as a row, which says its own due time.
pub fn due_soon(
    open: &[&Task],
    placed: &BTreeSet<TaskId>,
    exam: Option<(Timestamp, String)>,
    now: Now,
    offset: i16,
) -> Vec<DueSoon> {
    let today = local_day(now.instant(), offset);
    let day_word = |day: i64| match day - today {
        0 => "Today".to_owned(),
        1 => "Tomorrow".to_owned(),
        -1 => "Yesterday".to_owned(),
        d if (-6..0).contains(&d) || (2..CANT_MISS_DAYS).contains(&d) => {
            DAYS[weekday_of(day)].to_owned()
        }
        // A week out falls on today's weekday: never a bare `Thu` on a
        // Thursday.
        CANT_MISS_DAYS => format!("Next {}", DAYS[weekday_of(day)]),
        _ => "Overdue".to_owned(),
    };
    let long_day = |day: i64| match day - today {
        0 => "today".to_owned(),
        1 => "tomorrow".to_owned(),
        CANT_MISS_DAYS => format!("next {}", weekday_name(weekday_of(day))),
        _ => weekday_name(weekday_of(day)).to_owned(),
    };
    let mut items: Vec<DueSoon> = cant_miss(open, now, offset)
        .into_iter()
        .filter(|c| !placed.contains(&c.task))
        .map(|c| {
            let day = local_day(c.due, offset);
            let minute = due_minute(c.due, offset);
            let overdue = c.due < now.instant();
            let when = match minute {
                Some(m) if !overdue && day != today => {
                    format!("{} {}", day_word(day), column_clock(m))
                }
                _ => day_word(day),
            };
            let at = minute.map(|m| format!(" at {}", clock(m))).unwrap_or_default();
            let said = match (overdue, today - day) {
                (false, _) => match minute {
                    Some(m) => format!("Due {}", clock(m)),
                    None => "By the end of the day".to_owned(),
                },
                (true, 0) => format!("Was due{at}"),
                (true, 1) => format!("Was due yesterday{at}"),
                (true, d) => format!("Was due {d} days ago"),
            };
            let long = match (overdue, minute) {
                (true, _) => said.clone(),
                (false, Some(m)) => format!("Due {} at {}", long_day(day), clock(m)),
                (false, None) => format!("Due {}, by the end of the day", long_day(day)),
            };
            let from_note = open.iter().any(|t| t.task == c.task && t.source.is_some());
            DueSoon {
                from: Some(if from_note { "From a note" } else { "To do" }),
                task: Some(c.task),
                title: c.title,
                due: c.due,
                when,
                said,
                overdue,
                long,
                reminds: None,
            }
        })
        .collect();
    if let Some((on, name)) = exam {
        let day = local_day(on, offset);
        if (today..=today + CANT_MISS_DAYS).contains(&day) {
            let (title, said) = match name.as_str() {
                "" => ("Your exam".to_owned(), "The day you set".to_owned()),
                _ => (name, "Your exam".to_owned()),
            };
            let long = match day - today {
                0 | 1 | CANT_MISS_DAYS => format!("Your exam is {}", long_day(day)),
                _ => format!("Your exam is on {}", long_day(day)),
            };
            items.push(DueSoon {
                task: None,
                title,
                due: local_instant(day, 0, offset),
                when: day_word(day),
                said,
                overdue: false,
                long,
                from: None,
                reminds: None,
            });
        }
    }
    items.sort_by(|a, b| {
        b.overdue.cmp(&a.overdue).then(a.due.cmp(&b.due)).then_with(|| a.task.cmp(&b.task))
    });
    items
}

/// A task that keeps moving.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Ask {
    /// Which task.
    pub task: TaskId,
    /// What it is.
    pub title: String,
    /// How many times it was put off.
    pub laters: u32,
}

fn recent_answer(life: &Life, task: &TaskId, now: Now) -> Option<Obstacle> {
    let (at, obstacle) = life.putting(task)?.obstacle?;
    (at.days_until(now.instant()) < OBSTACLE_DAYS as f64).then_some(obstacle)
}

/// Tasks put off [`LATERS_BEFORE_ASKING`] times or more, with no answer this
/// week: ask once what is in the way.
pub fn ask(life: &Life, open: &[&Task], now: Now) -> Vec<Ask> {
    open.iter()
        .filter_map(|t| {
            let putting = life.putting(&t.task)?;
            (putting.laters >= LATERS_BEFORE_ASKING
                && recent_answer(life, &t.task, now).is_none())
            .then(|| Ask {
                task: t.task.clone(),
                title: t.title.clone(),
                laters: putting.laters,
            })
        })
        .collect()
}

/// What the core does about an answer.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Fix {
    /// Which task.
    pub task: TaskId,
    /// What it is.
    pub title: String,
    /// What was said.
    pub obstacle: Obstacle,
    /// What happens now, in a line.
    pub said: String,
}

/// The fix each answer gets (ADR-0145): the data cannot tell lazy from tired,
/// stuck or scared, so the reader's own answer decides it.
pub fn fixes(life: &Life, open: &[&Task], now: Now) -> Vec<Fix> {
    open.iter()
        .filter_map(|t| {
            let obstacle = recent_answer(life, &t.task, now)?;
            let said = match obstacle {
                Obstacle::TooBig => {
                    "Just 15 minutes on it, at your best hour. Stop there; that counts.".to_owned()
                }
                Obstacle::TooTired => {
                    "Moved to after a better night. Today gets only the light version.".to_owned()
                }
                Obstacle::NoStart => {
                    "First step: 10 minutes to find the very first page or problem. Nothing else."
                        .to_owned()
                }
                Obstacle::Other => return None,
            };
            Some(Fix { task: t.task.clone(), title: t.title.clone(), obstacle, said })
        })
        .collect()
}

/// A week ahead that holds more than the reader can.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Crunch {
    /// The Monday it starts on, as a local day.
    pub monday: i64,
    /// Minutes due that week.
    pub load: u32,
    /// Minutes the week has room for.
    pub room: u32,
    /// What to do about it, in a line.
    pub said: String,
}

/// Weeks ahead holding more than [`CRUNCH_SHARE`] of their room, from what is
/// due in them (ADR-0145).
pub fn crunch(
    open: &[&Task],
    routine: Option<&Routine>,
    capacity: u32,
    now: Now,
    offset: i16,
) -> Vec<Crunch> {
    let today = local_day(now.instant(), offset);
    let monday = today - weekday_of(today) as i64;
    let days = routine.map_or(7, |r| r.days.len().max(1)) as u32;
    let room = capacity * days;
    (0..CRUNCH_WEEKS)
        .filter_map(|k| {
            let start = monday + 7 * k;
            let end = start + 7;
            let due: Vec<&&Task> = open
                .iter()
                .filter(|t| {
                    t.due.is_some_and(|d| {
                        let day = local_day(d, offset);
                        day >= start.max(today) && day < end
                    })
                })
                .collect();
            let load: u32 =
                due.iter().map(|t| t.minutes.map_or(CRUNCH_UNESTIMATED, u32::from)).sum();
            if room == 0 || load * 100 <= room * CRUNCH_SHARE {
                return None;
            }
            let biggest = due.iter().max_by_key(|t| (t.minutes.unwrap_or(0), t.task.clone()))?;
            let hours = |m: u32| (m + 30) / 60;
            let date = crate::butler::date_words(start);
            let said = if k == 0 {
                format!(
                    "This week holds about {} hours due and room for {}. Start \u{201c}{}\u{201d} today.",
                    hours(load),
                    hours(room),
                    biggest.title
                )
            } else {
                format!(
                    "Week of {date}: about {} hours due, room for {}. Start \u{201c}{}\u{201d} this week.",
                    hours(load),
                    hours(room),
                    biggest.title
                )
            };
            Some(Crunch { monday: start, load, room, said })
        })
        .collect()
}

/// The stop sign (ADR-0145): late, and the day ran far past its size, or a
/// short night and the day already full. Saekhi watches for too much, not
/// only too little.
pub fn stop(
    done_today: u32,
    capacity: u32,
    short: bool,
    now: Now,
    offset: i16,
) -> Option<String> {
    let minute = local_minute(now.instant(), offset);
    let size = capacity.max(crate::day::NO_ROUTINE_MINUTES);
    let overwork = done_today * 100 >= size * OVERWORK;
    let full_on_little_sleep = short && done_today >= size;
    (minute >= STOP_FROM && (overwork || full_on_little_sleep))
        .then(|| "That's a full day. Tomorrow's ready. Call it a night?".to_owned())
}

#[cfg(test)]
mod tests {
    use super::*;
    use ExerciseKind as K;

    fn due_task(title: &str, due: Timestamp) -> Task {
        Task {
            task: TaskId::new(title),
            title: title.to_owned(),
            due: Some(due),
            planned: None,
            minutes: None,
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

    /// A Thursday: (20405 + 3) % 7 == 3.
    const THURSDAY: i64 = 20_405;
    const IST: i16 = 330;
    const END_OF_DAY: i64 = 24 * 60 - 1;

    /// Today's due list (feat-deadlines): late first, then by when, each
    /// with its time when it has one, the exam among them with no tick, and
    /// nothing today's rows already hold.
    #[test]
    fn the_exam_is_among_what_cant_be_missed() {
        let at = |day, minute| local_instant(day, minute, IST);
        let tasks = [
            due_task("Essay draft", at(THURSDAY + 1, END_OF_DAY)),
            due_task("Hostel fee", at(THURSDAY + 4, 600)),
            due_task("Lab report", at(THURSDAY - 1, END_OF_DAY)),
            due_task("Send the deck", at(THURSDAY, 17 * 60)),
            due_task("Next month", at(THURSDAY + 20, 600)),
        ];
        let open: Vec<&Task> = tasks.iter().collect();
        let placed: BTreeSet<TaskId> = [TaskId::new("Send the deck")].into();
        let now = Now::at(at(THURSDAY, 600));
        let exam = Some((at(THURSDAY + 2, 0), "GMAT".to_owned()));
        let due = due_soon(&open, &placed, exam, now, IST);
        let rows: Vec<(&str, &str, &str)> =
            due.iter().map(|d| (d.title.as_str(), d.when.as_str(), d.said.as_str())).collect();
        assert_eq!(
            rows,
            vec![
                ("Lab report", "Yesterday", "Was due yesterday"),
                ("Essay draft", "Tomorrow", "By the end of the day"),
                ("GMAT", "Sat", "Your exam"),
                ("Hostel fee", "Mon 10:00", "Due 10:00 am"),
            ]
        );
        let longs: Vec<&str> = due.iter().map(|d| d.long.as_str()).collect();
        assert_eq!(
            longs,
            vec![
                "Was due yesterday",
                "Due tomorrow, by the end of the day",
                "Your exam is on Saturday",
                "Due Monday at 10:00 am",
            ]
        );
        assert_eq!(due[1].from, Some("To do"));
        assert_eq!(due[2].from, None, "the exam came from no list");
        assert!(due.iter().all(|d| d.reminds.is_none()), "the session fills it in");
        assert!(due[0].overdue && !due[1].overdue);
        assert_eq!(due[2].task, None, "the exam has no tick");
        assert_eq!(due[3].task, Some(TaskId::new("Hostel fee")));

        // The deck, not yet placed, says its time; past it, when it was due.
        let none = BTreeSet::new();
        let deck = |now| {
            due_soon(&open, &none, None, Now::at(now), IST)
                .into_iter()
                .find(|d| d.title == "Send the deck")
                .map(|d| (d.when, d.said))
        };
        assert_eq!(deck(at(THURSDAY, 600)), Some(("Today".into(), "Due 5:00 pm".into())));
        assert_eq!(
            deck(at(THURSDAY, 18 * 60)),
            Some(("Today".into(), "Was due at 5:00 pm".into()))
        );
    }

    #[test]
    fn the_exam_is_left_out_once_its_day_is_past_and_unnamed_it_is_your_exam() {
        let at = |day, minute| local_instant(day, minute, IST);
        let now = Now::at(at(THURSDAY, 600));
        let none = BTreeSet::new();
        let past = due_soon(&[], &none, Some((at(THURSDAY - 1, 0), "CAT".into())), now, IST);
        assert!(past.is_empty());
        let far = due_soon(&[], &none, Some((at(THURSDAY + 9, 0), "CAT".into())), now, IST);
        assert!(far.is_empty(), "only the week ahead");
        let today = due_soon(&[], &none, Some((at(THURSDAY, 0), String::new())), now, IST);
        assert_eq!(
            (today[0].title.as_str(), today[0].when.as_str(), today[0].said.as_str()),
            ("Your exam", "Today", "The day you set")
        );
        assert!(!today[0].overdue, "the exam is today, not late");
        assert_eq!(today[0].long, "Your exam is today");
        let week = due_soon(&[], &none, Some((at(THURSDAY + 7, 0), "CAT".into())), now, IST);
        assert_eq!(
            (week[0].when.as_str(), week[0].long.as_str()),
            ("Next Thu", "Your exam is next Thursday"),
            "a week out is not today's weekday said bare"
        );
    }

    #[test]
    fn a_deadlines_reminders_are_said_from_tonight_on() {
        let at = |day, minute| local_instant(day, minute, IST);
        let now = Now::at(at(THURSDAY, 600));
        assert_eq!(reminds_said(&[], now, IST), None);
        assert_eq!(
            reminds_said(&[at(THURSDAY, 9 * 60)], now, IST),
            None,
            "a ring already gone is not said"
        );
        assert_eq!(
            reminds_said(&[at(THURSDAY + 1, 9 * 60)], now, IST).as_deref(),
            Some("Reminder tomorrow at 9:00 am")
        );
        assert_eq!(
            reminds_said(&[at(THURSDAY + 1, 9 * 60), at(THURSDAY, 20 * 60)], now, IST)
                .as_deref(),
            Some("Reminders tonight at 8:00 pm and tomorrow at 9:00 am")
        );
        assert_eq!(
            reminds_said(
                &[at(THURSDAY, 15 * 60), at(THURSDAY + 2, 20 * 60), at(THURSDAY + 3, 9 * 60)],
                now,
                IST
            )
            .as_deref(),
            Some("Reminders today at 3:00 pm, Saturday at 8:00 pm and Sunday at 9:00 am")
        );
        assert_eq!(
            reminds_said(&[at(THURSDAY + 1, 30)], now, IST).as_deref(),
            Some("Reminder tonight at 12:30 am"),
            "an evening ring a late shift moved past midnight is still tonight"
        );
    }

    #[test]
    fn a_watch_workout_counts_only_for_a_plan_of_its_kind() {
        assert!(counts_for(K::Gym, Some(K::Gym)));
        assert!(!counts_for(K::Gym, Some(K::Walk)), "a walk to class is not the gym");
        assert!(!counts_for(K::Gym, None));
        assert!(counts_for(K::Walk, Some(K::Run)), "a run is a walk and more");
        assert!(!counts_for(K::Run, Some(K::Walk)));
        assert!(counts_for(K::Home, Some(K::Yoga)));
        assert!(counts_for(K::Home, None), "a home workout Health Connect has no word for");
        assert!(!counts_for(K::Home, Some(K::Walk)));
        assert!(counts_for(K::Sport, Some(K::Sport)));
    }

    #[test]
    fn work_hours_are_said_as_runs_of_days() {
        use Weekday as D;
        let slot = |day, start, minutes| WorkSlot { day, start, minutes };
        assert_eq!(work_said(&[]), "No fixed hours");
        let weekdays: Vec<WorkSlot> = [D::Mon, D::Tue, D::Wed, D::Thu, D::Fri]
            .into_iter()
            .map(|d| slot(d, 540, 540))
            .collect();
        assert_eq!(work_said(&weekdays), "Mon to Fri, 9 to 6");
        assert_eq!(
            work_said(&[slot(D::Sat, 600, 240), slot(D::Sun, 600, 240)]),
            "Sat and Sun, 10 to 2"
        );
        assert_eq!(work_said(&[slot(D::Mon, 570, 480)]), "Mon, 9:30 to 5:30");
        // A split shift is two stretches on one day.
        assert_eq!(
            work_said(&[slot(D::Tue, 840, 240), slot(D::Tue, 540, 180)]),
            "Tue, 9 am to 12 pm and 2 pm to 6 pm"
        );
        // A night shift ends the next morning.
        assert_eq!(work_said(&[slot(D::Fri, 22 * 60, 480)]), "Fri, 10 pm to 6 am");
        // A short Friday breaks the run, and a gap in the week breaks it too.
        let mut short_friday = weekdays.clone();
        short_friday[4] = slot(D::Fri, 540, 300);
        assert_eq!(work_said(&short_friday), "Mon to Thu, 9 to 6; Fri, 9 to 2");
        assert_eq!(
            work_said(&[slot(D::Mon, 540, 540), slot(D::Wed, 540, 540)]),
            "Mon, 9 to 6; Wed, 9 to 6"
        );
        // Only an office day goes bare: these could be read two ways, or
        // as nothing, without their halves.
        assert_eq!(work_said(&[slot(D::Sun, 360, 300)]), "Sun, 6 am to 11 am");
        assert_eq!(work_said(&[slot(D::Sun, 780, 300)]), "Sun, 1 pm to 6 pm");
        assert_eq!(work_said(&[slot(D::Sun, 540, 900)]), "Sun, 9 am to 12 am");
        assert_eq!(work_said(&[slot(D::Mon, 480, 720)]), "Mon, 8 am to 8 pm");
        assert_eq!(work_said(&[slot(D::Mon, 420, 960)]), "Mon, 7 am to 11 pm");
        assert_eq!(work_said(&[slot(D::Mon, 360, 780)]), "Mon, 6 am to 7 pm");
        assert_eq!(work_said(&[slot(D::Mon, 420, 720)]), "Mon, 7 am to 7 pm");
        assert_eq!(work_said(&[slot(D::Mon, 660, 480)]), "Mon, 11 am to 7 pm");
        assert_eq!(work_said(&[slot(D::Mon, 480, 540)]), "Mon, 8 to 5");
        assert_eq!(work_said(&[slot(D::Mon, 600, 540)]), "Mon, 10 to 7");
    }
}
