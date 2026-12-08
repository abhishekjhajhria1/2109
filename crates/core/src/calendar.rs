//! The calendar widget's answer (ADR-0146, plan step M46): today's plan and
//! the dated things in the days ahead, as the home screen shows them.
//!
//! The widget draws a copy the app hands it while open (the `Glance` split
//! of ADR-0123's path): the launcher never asks the core anything. So this is
//! a query over the day plan, the tasks and the dates found in notes, and it
//! reads nothing new - no calendar permission is needed to show it, and the
//! busy times the planner was given stay titled `Busy`.
//!
//! Every line is the core's (I-9); the widget only lays them out.

use crate::butler::{date_words, local_day};
use crate::day::{BlockKind, Plan};
use crate::life::{clock, local_minute_of};
use crate::projection::Task;
use crate::time::{Now, Timestamp};

/// Rows of today the widget has room for.
pub const TODAY_ROWS: usize = 6;

/// Rows of the days ahead it has room for.
pub const AHEAD_ROWS: usize = 5;

/// How far ahead the widget looks, in days.
pub const AHEAD_DAYS: i64 = 7;

/// What the calendar widget shows.
#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Calendar {
    /// Today in words: `Monday 3 November`.
    pub date: String,
    /// What is left of today, in time order.
    pub today: Vec<Row>,
    /// Dated things in the days ahead, soonest first.
    pub ahead: Vec<Ahead>,
    /// One line when today holds nothing more.
    pub said: Option<String>,
}

/// One row of today.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Row {
    /// `class`, `exercise`, `busy`, `task`, `review`, `learn` or `rest`.
    pub kind: &'static str,
    /// When it starts and ends: the widget drops a row once it has ended.
    pub starts: Timestamp,
    /// When it ends.
    pub ends: Timestamp,
    /// The time as a clock reads: `6:00 pm`.
    pub time: String,
    /// What it is.
    pub title: String,
}

/// One dated thing ahead.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Ahead {
    /// When it is.
    pub at: Timestamp,
    /// The day, short: `Tue 4`, or `Tomorrow`.
    pub when: String,
    /// What it is.
    pub title: String,
    /// Whether it is something due, rather than something happening.
    pub due: bool,
}

/// The widget's answer for this moment.
///
/// `found` is the dates found in the reader's notes still ahead, each with
/// its title and start (`crate::dates::coming`, already filtered for what
/// the reader hid).
pub fn calendar(
    plan: &Plan,
    open: &[&Task],
    found: &[(String, Timestamp)],
    now: Now,
    utc_offset_minutes: i16,
) -> Calendar {
    let now_ms = now.instant().as_millis();
    let today = local_day(now.instant(), utc_offset_minutes);
    let rows: Vec<Row> = plan
        .blocks
        .iter()
        .filter(|block| block.kind != BlockKind::Break && block.ends().as_millis() > now_ms)
        .take(TODAY_ROWS)
        .map(|block| Row {
            kind: match block.kind {
                BlockKind::Class => "class",
                BlockKind::Exercise => "exercise",
                BlockKind::Busy => "busy",
                BlockKind::Task => "task",
                BlockKind::Review => "review",
                BlockKind::Learn => "learn",
                BlockKind::Practice => "practice",
                BlockKind::Revise => "revise",
                BlockKind::Rest | BlockKind::Break => "rest",
            },
            starts: block.starts,
            ends: block.ends(),
            time: clock(local_minute_of(block.starts, utc_offset_minutes)),
            title: block.title.clone(),
        })
        .collect();

    let when_of = |at: Timestamp| -> String {
        let day = local_day(at, utc_offset_minutes);
        if day == today + 1 {
            "Tomorrow".to_owned()
        } else {
            // `Tuesday 4 November` -> `Tue 4`.
            let words = date_words(day);
            let mut parts = words.split(' ');
            let weekday: String = parts.next().unwrap_or("").chars().take(3).collect();
            format!("{weekday} {}", parts.next().unwrap_or(""))
        }
    };
    let first_ahead = crate::butler::local_instant(today + 1, 0, utc_offset_minutes);
    let last_ahead =
        crate::butler::local_instant(today + 1 + AHEAD_DAYS, 0, utc_offset_minutes);
    let inside = |at: Timestamp| at >= first_ahead && at < last_ahead;
    let mut ahead: Vec<Ahead> = open
        .iter()
        .filter_map(|task| task.due.filter(|due| inside(*due)).map(|due| (task, due)))
        .map(|(task, due)| Ahead {
            at: due,
            when: when_of(due),
            title: task.title.clone(),
            due: true,
        })
        .chain(found.iter().filter(|(_, at)| inside(*at)).map(|(title, at)| Ahead {
            at: *at,
            when: when_of(*at),
            title: title.clone(),
            due: false,
        }))
        .collect();
    ahead.sort_by(|a, b| a.at.cmp(&b.at).then_with(|| a.title.cmp(&b.title)));
    ahead.dedup_by(|a, b| a.title == b.title && local_day(a.at, 0) == local_day(b.at, 0));
    ahead.truncate(AHEAD_ROWS);

    let said = rows.is_empty().then(|| {
        if plan.quiet {
            "Nothing more today. Rest well.".to_owned()
        } else {
            "Nothing more planned today.".to_owned()
        }
    });
    Calendar { date: date_words(today), today: rows, ahead, said }
}
