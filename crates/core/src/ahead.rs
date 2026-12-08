//! The week ahead (ADR-0159): seven days planned by the same planner as
//! Today, each day said in a line, and one sentence for the week.
//!
//! `Session::week_ahead` plans each day with `day::plan`, from that day's
//! own morning, and hands the plans here with what falls due each day. This
//! module only reads them: what each day holds, by kind, for a strip; what is
//! due; a line for the day; and a sentence that names the fullest day and
//! the first thing due - "A full Monday, then the Chemistry quiz on Friday."
//!
//! Every word is the core's (I-9). The screen draws the strip and prints the
//! lines.

use crate::butler::weekday_name;
use crate::day::{BlockKind, Plan};

/// One block of a day ahead, for its strip.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Stretch {
    /// What kind of block.
    pub kind: BlockKind,
    /// Local minutes past midnight it starts.
    pub start: i64,
    /// How long, in minutes.
    pub minutes: u32,
}

/// A stretch of work hours on a day ahead, for its strip (ADR-0192): cut
/// to the day, so a night shift shows on both days it touches.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct AtWork {
    /// Local minutes past midnight it starts on this day.
    pub start: i64,
    /// How long it runs this day, in minutes.
    pub minutes: u32,
}

/// One day of the week ahead.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct DayAhead {
    /// The local day number.
    pub day: i64,
    /// Monday as 0.
    pub weekday: usize,
    /// The day of the month.
    pub date: u32,
    /// Whether it is today.
    pub today: bool,
    /// Its blocks, in time order, rests and breaks left out.
    pub stretches: Vec<Stretch>,
    /// What falls due that day, by name.
    pub due: Vec<String>,
    /// One line for the day: "2 classes · study · the gym", and first
    /// "Work 9 to 6" on a day work starts (ADR-0192).
    pub line: String,
    /// Its work hours, cut to the day (ADR-0192). Never in its load: the
    /// load is what the plan placed.
    pub work: Vec<AtWork>,
    /// The minutes the day holds, rests and breaks left out.
    pub load: u32,
}

/// The week ahead.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct WeekAhead {
    /// One sentence for the week.
    pub said: String,
    /// Seven days, today first.
    pub days: Vec<DayAhead>,
}

/// The week, from each day's plan and what is due each day.
///
/// `plans` is today's plan and the six after it, in order; `due` is each
/// thing due this week with the local day it falls on and the local minute
/// it is due by - `None` for the end of the day; `slots` is the
/// reader's work hours as they set them (ADR-0192), empty for none.
pub fn read(
    plans: &[(i64, Plan)],
    due: &[(i64, String, Option<i64>)],
    today: i64,
    utc_offset_minutes: i16,
    slots: &[crate::op::WorkSlot],
) -> WeekAhead {
    let days: Vec<DayAhead> = plans
        .iter()
        .map(|(day, plan)| {
            let stretches: Vec<Stretch> = plan
                .blocks
                .iter()
                .filter(|b| !matches!(b.kind, BlockKind::Rest | BlockKind::Break))
                .map(|b| Stretch {
                    kind: b.kind,
                    // Minutes past the day's own local midnight.
                    start: (b.starts.as_millis().div_euclid(60_000)
                        + i64::from(utc_offset_minutes))
                    .rem_euclid(1440),
                    minutes: b.minutes,
                })
                .collect();
            let due_on: Vec<&(i64, String, Option<i64>)> =
                due.iter().filter(|(d, _, _)| d == day).collect();
            let due_today: Vec<String> = due_on.iter().map(|(_, t, _)| t.clone()).collect();
            // "Lab report due 5:00 pm": a deadline keeps the time it was
            // given in the day's line; one due by the end of the day is "due".
            let due_said: Vec<String> = due_on
                .iter()
                .map(|(_, t, m)| match m {
                    Some(m) => format!("{t} due {}", crate::life::clock(*m)),
                    None => format!("{t} due"),
                })
                .collect();
            // Two meetings at the same hour fill the hour once (ADR-0192).
            let spans: Vec<(i64, i64)> =
                stretches.iter().map(|s| (s.start, s.start + i64::from(s.minutes))).collect();
            let load = crate::day::merged(&spans)
                .iter()
                .map(|(from, to)| u32::try_from(to - from).unwrap_or(0))
                .sum();
            let midnight =
                crate::butler::local_instant(*day, 0, utc_offset_minutes).as_millis();
            let minute =
                |at: crate::time::Timestamp| (at.as_millis() - midnight).div_euclid(60_000);
            let work: Vec<AtWork> = plan
                .work_hours
                .iter()
                .map(|w| (minute(w.starts).max(0), minute(w.ends).min(24 * 60)))
                .filter(|(from, to)| to > from)
                .map(|(from, to)| AtWork { start: from, minutes: (to - from) as u32 })
                .collect();
            // Said on the day the shift starts, from the hours as the reader
            // set them: a night shift is Monday's work, though it runs into
            // Tuesday, and Tuesday's own shift is said on Tuesday even where
            // the plan joins the two into one stretch.
            // A day off (ADR-0203) has no shift of its own to say.
            let weekday = crate::butler::weekday_of(*day);
            let mut starting: Vec<&crate::op::WorkSlot> =
                slots.iter().filter(|s| s.day as usize == weekday && !plan.off).collect();
            starting.sort_by_key(|s| s.start);
            let shifts: Vec<String> =
                starting.iter().map(|s| crate::life::shift_said(s.start, s.minutes)).collect();
            // A Busy block carries an event's own name only while the reader
            // shows meeting names (ADR-0192); the line counts them and never
            // names one. Untitled, a busy time is "Busy", as before.
            let meetings = plan
                .blocks
                .iter()
                .filter(|b| b.kind == BlockKind::Busy && b.title != "Busy")
                .count();
            DayAhead {
                day: *day,
                weekday: crate::butler::weekday_of(*day),
                date: crate::dates::civil_of(*day).2,
                today: *day == today,
                line: line(&shifts, &stretches, &due_said, meetings),
                stretches,
                due: due_today,
                load,
                work,
            }
        })
        .collect();
    WeekAhead { said: said(&days), days }
}

/// One line for a day: what it holds, in the order a reader plans around -
/// work and its meetings, classes, then what is due, then study, the gym
/// and the rest. `meetings` is how many of the day's Busy blocks carry an
/// event's name: counted, never named.
fn line(shifts: &[String], stretches: &[Stretch], due: &[String], meetings: usize) -> String {
    let count = |kind: BlockKind| stretches.iter().filter(|s| s.kind == kind).count();
    let mut parts: Vec<String> = Vec::new();
    if !shifts.is_empty() {
        parts.push(format!("work {}", shifts.join(" and ")));
    }
    match meetings {
        0 => {}
        1 => parts.push("a meeting".to_owned()),
        n => parts.push(format!("{n} meetings")),
    }
    match count(BlockKind::Class) {
        0 => {}
        1 => parts.push("a class".to_owned()),
        n => parts.push(format!("{n} classes")),
    }
    for thing in due.iter().take(2) {
        parts.push(thing.clone());
    }
    if count(BlockKind::Learn) + count(BlockKind::Review) > 0 {
        parts.push("study".to_owned());
    }
    if count(BlockKind::Exercise) > 0 {
        parts.push("the gym".to_owned());
    }
    match count(BlockKind::Task) {
        0 => {}
        1 => parts.push("a task".to_owned()),
        n => parts.push(format!("{n} tasks")),
    }
    if count(BlockKind::Busy) > meetings {
        parts.push("busy in your calendar".to_owned());
    }
    if parts.is_empty() {
        return "Nothing planned".to_owned();
    }
    let mut out = parts.join(" · ");
    if let Some(first) = out.get(0..1) {
        out = first.to_uppercase() + &out[1..];
    }
    out
}

/// The week in a sentence: the fullest day, and the first thing due after
/// it. Said only from what the plans hold; never a count of hours.
fn said(days: &[DayAhead]) -> String {
    let fullest = days.iter().filter(|d| d.load > 0).max_by(|a, b| {
        // The earlier day wins a tie, so the sentence reads forward.
        a.load.cmp(&b.load).then(b.day.cmp(&a.day))
    });
    let first_due = days.iter().find_map(|d| d.due.first().map(|t| (d, t.clone())));
    let name = |d: &DayAhead| {
        if d.today {
            "today".to_owned()
        } else {
            weekday_name(d.weekday).to_owned()
        }
    };
    match (fullest, first_due) {
        (None, None) => "A clear week.".to_owned(),
        (Some(full), None) => {
            if full.today {
                "Today is the fullest day; the rest of the week is lighter.".to_owned()
            } else {
                format!("A full {}, and nothing falls due.", name(full))
            }
        }
        (None, Some((day, thing))) => format!("A quiet week, with {thing} due {}.", on(day)),
        (Some(full), Some((day, thing))) if full.day == day.day => {
            format!("{} is the one to watch: {thing} is due.", capital(&name(full)))
        }
        (Some(full), Some((day, thing))) if full.day < day.day => {
            if full.today {
                format!("A full day today, then {thing} {}.", on(day))
            } else {
                format!("A full {}, then {thing} {}.", name(full), on(day))
            }
        }
        (Some(full), Some((day, thing))) => {
            format!("{} {}, and a full {} after it.", capital(&thing), on(day), name(full))
        }
    }
}

/// "on Friday", or "today" / "tomorrow".
fn on(day: &DayAhead) -> String {
    if day.today {
        "today".to_owned()
    } else {
        format!("on {}", weekday_name(day.weekday))
    }
}

fn capital(s: &str) -> String {
    let mut chars = s.chars();
    chars
        .next()
        .map_or_else(String::new, |c| c.to_uppercase().collect::<String>() + chars.as_str())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::butler::local_instant;
    use crate::day::Block;

    const MONDAY: i64 = 20_402; // a Monday: (20402 + 3) % 7 == 0

    fn block(day: i64, kind: BlockKind, minute: i64, minutes: u32) -> Block {
        Block {
            kind,
            starts: local_instant(day, minute, 330),
            minutes,
            title: String::new(),
            why: String::new(),
            task: None,
            concept: None,
            chosen: false,
            skill: None,
            course: None,
        }
    }

    fn plan(blocks: Vec<Block>) -> Plan {
        Plan { blocks, ..Plan::default() }
    }

    fn week(full_monday: bool) -> Vec<(i64, Plan)> {
        (0..7)
            .map(|d| {
                let day = MONDAY + d;
                let blocks = match d {
                    0 if full_monday => vec![
                        block(day, BlockKind::Class, 600, 60),
                        block(day, BlockKind::Learn, 675, 45),
                        block(day, BlockKind::Class, 840, 120),
                        block(day, BlockKind::Exercise, 1080, 60),
                    ],
                    2 => vec![block(day, BlockKind::Class, 600, 60)],
                    _ => Vec::new(),
                };
                (day, plan(blocks))
            })
            .collect()
    }

    #[test]
    fn a_week_names_its_fullest_day_then_the_first_thing_due() {
        let due = vec![(MONDAY + 4, "the Chemistry quiz".to_owned(), None)];
        let ahead = read(&week(true), &due, MONDAY + 1, 330, &[]);
        assert_eq!(ahead.days.len(), 7);
        assert_eq!(ahead.said, "A full Monday, then the Chemistry quiz on Friday.");
        assert_eq!(ahead.days[0].weekday, 0);
        assert!(ahead.days[1].today);
    }

    #[test]
    fn a_day_is_said_by_what_it_holds_and_its_strip_is_in_local_minutes() {
        let ahead = read(&week(true), &[], MONDAY, 330, &[]);
        let monday = &ahead.days[0];
        assert_eq!(monday.line, "2 classes · study · the gym");
        assert_eq!(monday.stretches[0].start, 600, "10:00, local");
        assert_eq!(monday.stretches[0].minutes, 60);
        assert_eq!(monday.load, 285);
        assert_eq!(ahead.days[1].line, "Nothing planned");
        assert_eq!(ahead.said, "Today is the fullest day; the rest of the week is lighter.");
    }

    #[test]
    fn two_meetings_at_the_same_hour_fill_the_day_once() {
        // Named meetings are drawn one row each (ADR-0192), so two can
        // overlap; the day is no fuller for it.
        let blocks = vec![
            block(MONDAY, BlockKind::Busy, 600, 60),
            block(MONDAY, BlockKind::Busy, 630, 60),
            block(MONDAY, BlockKind::Class, 840, 60),
        ];
        let plans: Vec<(i64, Plan)> = (0..7)
            .map(|d| (MONDAY + d, if d == 0 { plan(blocks.clone()) } else { Plan::default() }))
            .collect();
        let ahead = read(&plans, &[], MONDAY, 330, &[]);
        assert_eq!(ahead.days[0].load, 90 + 60);
        assert_eq!(ahead.days[0].stretches.len(), 3, "the strip still draws each one");
    }

    #[test]
    fn a_day_shift_after_a_night_shift_is_said_on_its_own_day() {
        // Mon 10 pm to 6 am, then Tue 6 am to 2 pm: the plan joins them
        // into one stretch, which began on Monday; Tuesday still says its
        // own shift (ADR-0192).
        use crate::op::{Weekday, WorkSlot};
        let slots = [
            WorkSlot { day: Weekday::Mon, start: 22 * 60, minutes: 480 },
            WorkSlot { day: Weekday::Tue, start: 6 * 60, minutes: 480 },
        ];
        let plans: Vec<(i64, Plan)> = (0..7).map(|d| (MONDAY + d, Plan::default())).collect();
        let ahead = read(&plans, &[], MONDAY, 330, &slots);
        assert_eq!(ahead.days[0].line, "Work 10 pm to 6 am");
        assert_eq!(ahead.days[1].line, "Work 6 am to 2 pm");
        assert_eq!(ahead.days[2].line, "Nothing planned");
    }

    #[test]
    fn the_week_counts_meetings_only_when_their_names_are_shown() {
        let titled = |minute: i64, title: &str| Block {
            title: title.to_owned(),
            ..block(MONDAY, BlockKind::Busy, minute, 30)
        };
        let week = |monday: Vec<Block>| -> Vec<(i64, Plan)> {
            (0..7)
                .map(|d| {
                    (MONDAY + d, if d == 0 { plan(monday.clone()) } else { Plan::default() })
                })
                .collect()
        };
        // Names off: every busy time is "Busy", as before.
        let off =
            read(&week(vec![titled(600, "Busy"), titled(840, "Busy")]), &[], MONDAY, 330, &[]);
        assert_eq!(off.days[0].line, "Busy in your calendar");
        // Names on: counted, never named.
        let on = read(
            &week(vec![
                titled(600, "Standup"),
                titled(690, "Client call"),
                titled(840, "Review"),
            ]),
            &[],
            MONDAY,
            330,
            &[],
        );
        assert_eq!(on.days[0].line, "3 meetings");
        assert!(!on.days[0].line.contains("Standup"));
        let one = read(&week(vec![titled(600, "Standup")]), &[], MONDAY, 330, &[]);
        assert_eq!(one.days[0].line, "A meeting");
        // A named one beside a time with no name left: both said.
        let both = read(
            &week(vec![titled(600, "Standup"), titled(840, "Busy")]),
            &[],
            MONDAY,
            330,
            &[],
        );
        assert_eq!(both.days[0].line, "A meeting · busy in your calendar");
    }

    #[test]
    fn what_is_due_rides_in_the_days_line() {
        let due = vec![(MONDAY + 2, "Lab report".to_owned(), None)];
        let ahead = read(&week(false), &due, MONDAY, 330, &[]);
        assert_eq!(ahead.days[2].line, "A class · Lab report due");
        assert_eq!(ahead.said, "Wednesday is the one to watch: Lab report is due.");
    }

    #[test]
    fn a_deadline_keeps_its_time_in_the_days_line() {
        let due = vec![(MONDAY + 2, "Lab report".to_owned(), Some(17 * 60))];
        let ahead = read(&week(false), &due, MONDAY, 330, &[]);
        assert_eq!(ahead.days[2].line, "A class · Lab report due 5:00 pm");
        assert_eq!(ahead.days[2].due, vec!["Lab report".to_owned()], "named alone");
        assert_eq!(ahead.said, "Wednesday is the one to watch: Lab report is due.");
    }

    #[test]
    fn an_empty_week_says_so_plainly() {
        let empty: Vec<(i64, Plan)> = (0..7).map(|d| (MONDAY + d, Plan::default())).collect();
        assert_eq!(read(&empty, &[], MONDAY, 330, &[]).said, "A clear week.");
        let due = vec![(MONDAY + 3, "the fee".to_owned(), None)];
        assert_eq!(
            read(&empty, &due, MONDAY, 330, &[]).said,
            "A quiet week, with the fee due on Thursday."
        );
    }
}
