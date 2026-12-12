//! People to get back to (ADR-0194).
//!
//! Someone wrote while the reader was in a class and they mean to answer
//! later; or they shared a message in, or told Ask *"reply to Aman
//! tonight"*. Each is a task with a [`TaskSource::Reply`]: who, and for the
//! screens which app and when they wrote. **Never what they wrote.**
//!
//! This module decides what the planner does with them, which is different
//! from homework:
//!
//! - **They are not placed** in the day's rows, the *Due soon* list or the
//!   two deadline rings. They are their own group on Today ([`rows`]), the
//!   person who has waited longest first.
//! - **One ring** ([`aim`]): when the class, the gym or the busy hour they
//!   were added in ends; otherwise an hour after they were added, moved past
//!   any of those; never in the sleep hours, where it moves to the next
//!   morning. A time the reader chose is the ring instead.
//! - **People on the same minute share a ring** ([`reminders`]): *"Get back
//!   to Aman and Mom"*.
//!
//! Every word a surface shows about them is here.

use crate::butler::{local_day, weekday_name, weekday_of};
use crate::day::{BlockKind, Nudge};
use crate::ids::TaskId;
use crate::life::{clock, column_clock, local_minute_of, DAYS};
use crate::op::{NudgeKind, ReplyVia, TaskSource};
use crate::projection::Task;
use crate::time::{Now, Timestamp};

const MINUTE: i64 = 60_000;
const DAY_MS: i64 = 24 * 60 * MINUTE;

/// How long after being added, when the reader was free, someone is
/// reminded: an hour.
pub const LATER_MINUTES: i64 = 60;

/// The morning a ring moved out of the sleep hours lands on: nine, as Ask's
/// own morning is, or the reader's waking if that is later.
pub const MORNING: i64 = crate::intentions::MORNING_MINUTES as i64;

/// Whether a task is someone to get back to.
pub fn is_reply(task: &Task) -> bool {
    matches!(task.source, Some(TaskSource::Reply { .. }))
}

/// Whether a task is something someone owes the reader (ADR-0202): the
/// mirror of [`is_reply`], kept beside it so the two are filtered alike.
pub fn is_owed(task: &Task) -> bool {
    matches!(task.source, Some(TaskSource::Owed { .. }))
}

/// The title for one or more people: *Get back to Aman*, *Get back to Aman
/// and Mom*, *Get back to Aman, Mom and Riya*, *Get back to Aman and 3
/// others*.
pub fn title(people: &[&str]) -> String {
    let names = match people {
        [] => return "Get back to them".to_owned(),
        [one] => (*one).to_owned(),
        [a, b] => format!("{a} and {b}"),
        [a, b, c] => format!("{a}, {b} and {c}"),
        [a, rest @ ..] => format!("{a} and {} others", rest.len()),
    };
    format!("Get back to {names}")
}

/// Why someone rings when they do.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Why {
    /// The class, the gym or the busy hour they were added in ends.
    Ends(BlockKind),
    /// An hour after they were added.
    Hour,
    /// The next morning: they would have rung in the sleep hours.
    Morning,
    /// The time the reader chose.
    Chosen,
}

/// The day around a ring: what the core knows of today and the reader's
/// hours.
pub struct Hours<'a> {
    /// Today's classes, gym and busy hours, `(starts, ends, kind)` in epoch
    /// milliseconds, in time order. Work hours are not busy (ADR-0192).
    pub busy: &'a [(i64, i64, BlockKind)],
    /// When tonight's quiet hours start.
    pub quiet_tonight: i64,
    /// The reader's waking and bed, local minutes past midnight.
    pub wake: i64,
    /// When the quiet hours start on a usual night, local minutes.
    pub quiet_from: i64,
    /// Today, as a local day number.
    pub today: i64,
    /// The local offset, in milliseconds.
    pub offset: i64,
}

impl Hours<'_> {
    fn midnight(&self, day: i64) -> i64 {
        day * DAY_MS - self.offset
    }

    fn morning(&self, day: i64) -> i64 {
        self.midnight(day) + MORNING.max(self.wake) * MINUTE
    }

    /// `at` moved on past every busy stretch covering it, and the kind of
    /// the last one it moved past.
    fn past_busy(&self, mut at: i64) -> (i64, Option<BlockKind>) {
        let mut moved = None;
        for (from, to, kind) in self.busy {
            if *from <= at && at < *to {
                at = *to;
                moved = Some(*kind);
            }
        }
        (at, moved)
    }
}

/// When someone to get back to rings, and why - or `None` for a task that is
/// not a reply. The time may be past: a ring already gone is not moved on.
pub fn aim(task: &Task, hours: &Hours<'_>) -> Option<(i64, Why)> {
    if !is_reply(task) {
        return None;
    }
    if let Some(planned) = task.planned {
        return Some((planned.as_millis(), Why::Chosen));
    }
    let added = task.made.as_millis();
    let day = (added + hours.offset).div_euclid(DAY_MS);
    let wakes = hours.midnight(day) + hours.wake * MINUTE;
    let bed = if day == hours.today {
        hours.quiet_tonight
    } else {
        hours.midnight(day) + hours.quiet_from * MINUTE
    };
    // Added in the night: the morning of that day, or after bed: the next.
    if added < wakes {
        return Some((hours.morning(day), Why::Morning));
    }
    if added >= bed {
        return Some((hours.morning(day + 1), Why::Morning));
    }
    // Only today's busy stretches are known; an earlier day's ring is long
    // gone or in its night.
    let (at, why) = if day == hours.today {
        match hours.past_busy(added) {
            (end, Some(kind)) => (end, Why::Ends(kind)),
            (_, None) => match hours.past_busy(added + LATER_MINUTES * MINUTE) {
                (end, Some(kind)) => (end, Why::Ends(kind)),
                (at, None) => (at, Why::Hour),
            },
        }
    } else {
        (added + LATER_MINUTES * MINUTE, Why::Hour)
    };
    if at >= bed {
        return Some((hours.morning(day + 1), Why::Morning));
    }
    Some((at, why))
}

/// The rings for everyone to get back to (ADR-0194), on today and the
/// `ahead` days after it: one per minute, shared by the people whose rings
/// fall on it. A ring for one person carries Done and Later; a shared one
/// opens Today. A time the reader chose rings exactly, alone.
pub fn reminders(replies: &[&Task], hours: &Hours<'_>, now_ms: i64, ahead: i64) -> Vec<Nudge> {
    let last = hours.midnight(hours.today + ahead + 1);
    let mut chosen: Vec<Nudge> = Vec::new();
    // (when, why, who, task), in time order.
    let mut aimed: Vec<(i64, Why, &str, &TaskId)> = Vec::new();
    for task in replies {
        let Some((at, why)) = aim(task, hours) else { continue };
        if at <= now_ms || at >= last {
            continue;
        }
        let Some(TaskSource::Reply { person, .. }) = &task.source else { continue };
        if why == Why::Chosen {
            let at = Timestamp::from_millis(at);
            let minutes = i16::try_from(hours.offset / MINUTE).unwrap_or(0);
            chosen.push(Nudge {
                kind: NudgeKind::Task,
                at,
                title: task.title.clone(),
                said: "At the time you chose".to_owned(),
                task: Some(task.task.clone()),
                exact: true,
                later: Some(crate::day::later_than(at, minutes)),
                course: None,
                minutes: None,
            });
        } else {
            aimed.push((at, why, person.as_str(), &task.task));
        }
    }
    aimed.sort_by(|a, b| a.0.cmp(&b.0).then_with(|| a.3.cmp(b.3)));

    let mut out = chosen;
    let mut i = 0;
    while i < aimed.len() {
        let at = aimed[i].0;
        let same: Vec<&(i64, Why, &str, &TaskId)> =
            aimed[i..].iter().take_while(|a| a.0 == at).collect();
        i += same.len();
        let people: Vec<&str> = same.iter().map(|a| a.2).collect();
        let one = same.len() == 1;
        let ring = Timestamp::from_millis(at);
        let minutes = i16::try_from(hours.offset / MINUTE).unwrap_or(0);
        out.push(Nudge {
            kind: NudgeKind::Task,
            at: ring,
            title: title(&people),
            said: ring_said(same[0].1).to_owned(),
            task: one.then(|| same[0].3.clone()),
            exact: false,
            later: one.then(|| crate::day::later_than(ring, minutes)),
            course: None,
            minutes: None,
        });
    }
    out.sort_by(|a, b| a.at.cmp(&b.at).then_with(|| a.task.cmp(&b.task)));
    out
}

/// A ring's second line.
fn ring_said(why: Why) -> &'static str {
    match why {
        Why::Ends(BlockKind::Class) => "Class is over.",
        Why::Ends(BlockKind::Exercise) => "Your workout is over.",
        Why::Ends(_) => "Your calendar is free now.",
        Why::Hour => "Added an hour ago.",
        Why::Morning => "From last night.",
        Why::Chosen => "At the time you chose",
    }
}

/// One person in the *Get back to* group on Today, worded.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Row {
    /// The task.
    pub task: TaskId,
    /// Who.
    pub person: String,
    /// The task's title, *Get back to Aman* unless the reader changed it.
    pub title: String,
    /// The title, when it says more than *Get back to Aman*: *Get back to
    /// Aman about the match*. The sheet shows it; `None` otherwise.
    pub own: Option<String>,
    /// When they wrote, or when the reader added them: what the time column
    /// shows, and what the group is ordered by.
    pub at: Timestamp,
    /// The time column: `10:12`, `Yesterday`, `Mon`.
    pub when: String,
    /// The line under the name: `WhatsApp, while you were busy`, `A message
    /// you shared`.
    pub said: String,
    /// The sheet's first line: `Wrote on WhatsApp at 10:12, while you were
    /// busy`.
    pub wrote: String,
    /// The sheet's second: `Reminder at 11:00 am, when class ends`, or that
    /// nothing is left to ring.
    pub reminds: String,
    /// When the phone will ring for them, if it still will.
    pub ring: Option<Timestamp>,
    /// The app they wrote on, when Saekhi saw it.
    pub app: Option<String>,
    /// `Open WhatsApp`, when the chat itself can be opened for one of the
    /// reader's picked people; `None` for any other app.
    pub open: Option<String>,
    /// Where the reader added them from.
    pub via: ReplyVia,
}

/// Today's *Get back to* group: every open reply, the person who has waited
/// longest first.
pub fn rows(replies: &[&Task], hours: &Hours<'_>, now: Now) -> Vec<Row> {
    let offset = i16::try_from(hours.offset / MINUTE).unwrap_or(0);
    let now_ms = now.instant().as_millis();
    let mut out: Vec<Row> = replies
        .iter()
        .filter_map(|task| {
            let Some(TaskSource::Reply { person, app, wrote, via }) = &task.source else {
                return None;
            };
            let at = wrote.unwrap_or(task.made);
            let ring = aim(task, hours).filter(|(at, _)| *at > now_ms);
            let on_app = app.as_deref().unwrap_or("");
            let said = match via {
                ReplyVia::Busy if !on_app.is_empty() => {
                    format!("{on_app}, while you were busy")
                }
                ReplyVia::Busy => "While you were busy".to_owned(),
                ReplyVia::Told if !on_app.is_empty() => {
                    format!("{on_app}, told you'd reply later")
                }
                ReplyVia::Told => "Told you'd reply later".to_owned(),
                ReplyVia::Shared => "A message you shared".to_owned(),
                ReplyVia::Said => "You said you would".to_owned(),
            };
            let at_words = at_said(at, hours.today, offset);
            let wrote_line = match via {
                ReplyVia::Busy | ReplyVia::Told => {
                    let on =
                        if on_app.is_empty() { String::new() } else { format!(" on {on_app}") };
                    let tail = if *via == ReplyVia::Told {
                        ". Told you'd reply later"
                    } else {
                        ", while you were busy"
                    };
                    format!("Wrote{on} {at_words}{tail}")
                }
                ReplyVia::Shared => format!("From a message you shared {at_words}"),
                ReplyVia::Said => format!("You said it {at_words}"),
            };
            let reminds = match ring {
                None => "Nothing left to ring. It stays here until you tick it".to_owned(),
                Some((ring, why)) => {
                    let when = at_said(Timestamp::from_millis(ring), hours.today, offset);
                    match why {
                        Why::Ends(BlockKind::Class) => {
                            format!("Reminder {when}, when class ends")
                        }
                        Why::Ends(BlockKind::Exercise) => {
                            format!("Reminder {when}, when your workout ends")
                        }
                        Why::Ends(_) => format!("Reminder {when}, when your calendar is free"),
                        Why::Hour => format!("Reminder {when}, an hour after you added it"),
                        Why::Morning => format!("Reminder {when}"),
                        Why::Chosen => format!("Reminder {when}, the time you chose"),
                    }
                }
            };
            let whatsapp =
                app.as_deref().is_some_and(|a| a.to_lowercase().contains("whatsapp"));
            Some(Row {
                task: task.task.clone(),
                person: person.clone(),
                title: task.title.clone(),
                own: (task.title != title(&[person.as_str()])).then(|| task.title.clone()),
                at,
                when: column_when(at, hours.today, offset),
                said,
                wrote: wrote_line,
                reminds,
                ring: ring.map(|(at, _)| Timestamp::from_millis(at)),
                app: app.clone(),
                open: whatsapp.then(|| "Open WhatsApp".to_owned()),
                via: *via,
            })
        })
        .collect();
    out.sort_by(|a, b| a.at.cmp(&b.at).then_with(|| a.task.cmp(&b.task)));
    out
}

/// An instant in a sentence: `at 10:12 am`, `tonight at 8:00 pm`,
/// `yesterday at 6:40 pm`, `tomorrow at 9:00 am`, `Friday at 9:00 am` ahead,
/// and `on Friday at 6:40 pm` back - a bare weekday reads as one to come -
/// or `on Tuesday 24 November at 6:40 pm` more than a week back.
fn at_said(at: Timestamp, today: i64, offset: i16) -> String {
    let (day, minute) = (local_day(at, offset), local_minute_of(at, offset));
    let on = match day - today {
        0 if minute >= 17 * 60 => "tonight ",
        0 => "",
        -1 => "yesterday ",
        1 => "tomorrow ",
        back if back < 0 => {
            let on = if back >= -6 {
                weekday_name(weekday_of(day)).to_owned()
            } else {
                crate::butler::date_words(day)
            };
            return format!("on {on} at {}", clock(minute));
        }
        _ => {
            return format!("{} at {}", weekday_name(weekday_of(day)), clock(minute));
        }
    };
    format!("{on}at {}", clock(minute))
}

/// The time column: `10:12` today, `Yesterday`, a weekday within the week,
/// or the date further back.
fn column_when(at: Timestamp, today: i64, offset: i16) -> String {
    let day = local_day(at, offset);
    match today - day {
        0 => column_clock(local_minute_of(at, offset)),
        1 => "Yesterday".to_owned(),
        2..=6 => DAYS[weekday_of(day)].to_owned(),
        _ => crate::butler::date_words(day),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::TaskId;

    const OFFSET: i64 = 330 * MINUTE; // India
    const TUESDAY: i64 = 20_431; // a Tuesday, as a local day number

    fn local(day: i64, minute: i64) -> i64 {
        day * DAY_MS - OFFSET + minute * MINUTE
    }

    fn reply(id: &str, person: &str, made: i64, planned: Option<i64>) -> Task {
        Task {
            task: TaskId::new(id),
            title: title(&[person]),
            due: None,
            planned: planned.map(Timestamp::from_millis),
            minutes: None,
            concept: None,
            source: Some(TaskSource::Reply {
                person: person.to_owned(),
                app: Some("WhatsApp".to_owned()),
                wrote: Some(Timestamp::from_millis(made - 30 * MINUTE)),
                via: ReplyVia::Busy,
            }),
            done: false,
            done_at: None,
            repeat: None,
            times_done: 0,
            first: None,
            made: Timestamp::from_millis(made),
        }
    }

    /// Tuesday: a class 9 to 11, the gym 6:30 to 7:30 pm, bed at 11 pm.
    fn hours(busy: &[(i64, i64, BlockKind)]) -> Hours<'_> {
        Hours {
            busy,
            quiet_tonight: local(TUESDAY, 23 * 60),
            wake: 7 * 60,
            quiet_from: 23 * 60,
            today: TUESDAY,
            offset: OFFSET,
        }
    }

    fn day() -> Vec<(i64, i64, BlockKind)> {
        vec![
            (local(TUESDAY, 9 * 60), local(TUESDAY, 11 * 60), BlockKind::Class),
            (local(TUESDAY, 18 * 60 + 30), local(TUESDAY, 19 * 60 + 30), BlockKind::Exercise),
        ]
    }

    #[test]
    fn someone_added_in_class_is_reminded_when_class_ends() {
        let busy = day();
        let aman = reply("a", "Aman", local(TUESDAY, 10 * 60 + 15), None);
        assert_eq!(
            aim(&aman, &hours(&busy)),
            Some((local(TUESDAY, 11 * 60), Why::Ends(BlockKind::Class)))
        );
    }

    #[test]
    fn someone_added_when_free_is_reminded_an_hour_later() {
        let busy = day();
        let aman = reply("a", "Aman", local(TUESDAY, 11 * 60 + 2), None);
        assert_eq!(aim(&aman, &hours(&busy)), Some((local(TUESDAY, 12 * 60 + 2), Why::Hour)));
    }

    #[test]
    fn an_hour_that_lands_at_the_gym_waits_for_the_gym_to_end() {
        let busy = day();
        let mom = reply("m", "Mom", local(TUESDAY, 18 * 60), None);
        assert_eq!(
            aim(&mom, &hours(&busy)),
            Some((local(TUESDAY, 19 * 60 + 30), Why::Ends(BlockKind::Exercise)))
        );
    }

    #[test]
    fn a_ring_never_falls_in_the_sleep_hours() {
        let busy = day();
        let late = reply("l", "Riya", local(TUESDAY, 22 * 60 + 30), None);
        assert_eq!(aim(&late, &hours(&busy)), Some((local(TUESDAY + 1, 9 * 60), Why::Morning)));
        let night = reply("n", "Riya", local(TUESDAY, 2 * 60), None);
        assert_eq!(aim(&night, &hours(&busy)), Some((local(TUESDAY, 9 * 60), Why::Morning)));
    }

    #[test]
    fn a_time_the_reader_chose_is_the_one_ring() {
        let busy = day();
        let chosen = reply("c", "Aman", local(TUESDAY, 10 * 60), Some(local(TUESDAY, 20 * 60)));
        let now = local(TUESDAY, 10 * 60 + 30);
        let rings = reminders(&[&chosen], &hours(&busy), now, 6);
        assert_eq!(rings.len(), 1);
        assert_eq!(rings[0].at.as_millis(), local(TUESDAY, 20 * 60));
        assert!(rings[0].exact, "a time the reader gave rings exactly");
        assert_eq!(rings[0].said, "At the time you chose");
    }

    #[test]
    fn people_on_the_same_minute_share_one_ring_that_opens_today() {
        let busy = day();
        let aman = reply("a", "Aman", local(TUESDAY, 10 * 60 + 15), None);
        let mom = reply("m", "Mom", local(TUESDAY, 10 * 60 + 40), None);
        let now = local(TUESDAY, 10 * 60 + 45);
        let rings = reminders(&[&aman, &mom], &hours(&busy), now, 6);
        assert_eq!(rings.len(), 1, "one ring for both: {rings:?}");
        assert_eq!(rings[0].title, "Get back to Aman and Mom");
        assert_eq!(rings[0].said, "Class is over.");
        assert_eq!(rings[0].task, None, "a shared ring has no Done or Later");
        assert_eq!(rings[0].later, None);
        let alone = reminders(&[&aman], &hours(&busy), now, 6);
        assert_eq!(alone[0].task, Some(TaskId::new("a")), "one person's ring has Done");
        assert!(alone[0].later.is_some());
    }

    #[test]
    fn a_ring_already_gone_is_not_moved_on() {
        let busy = day();
        let aman = reply("a", "Aman", local(TUESDAY, 10 * 60 + 15), None);
        let now = local(TUESDAY, 15 * 60);
        assert!(reminders(&[&aman], &hours(&busy), now, 6).is_empty());
        let rows = rows(&[&aman], &hours(&busy), Now::at(Timestamp::from_millis(now)));
        assert_eq!(rows[0].ring, None);
        assert_eq!(rows[0].reminds, "Nothing left to ring. It stays here until you tick it");
    }

    #[test]
    fn the_group_is_worded_by_the_core_longest_waiting_first() {
        let busy = day();
        let mut riya = reply("r", "Riya", local(TUESDAY, 13 * 60 + 5), None);
        riya.source = Some(TaskSource::Reply {
            person: "Riya".to_owned(),
            app: None,
            wrote: None,
            via: ReplyVia::Shared,
        });
        let aman = reply("a", "Aman", local(TUESDAY, 10 * 60 + 42), None);
        let now = Now::at(Timestamp::from_millis(local(TUESDAY, 10 * 60 + 50)));
        let rows = rows(&[&riya, &aman], &hours(&busy), now);
        assert_eq!(rows[0].person, "Aman", "who wrote first is first");
        assert_eq!(rows[0].when, "10:12");
        assert_eq!(rows[0].said, "WhatsApp, while you were busy");
        assert_eq!(rows[0].wrote, "Wrote on WhatsApp at 10:12 am, while you were busy");
        assert_eq!(rows[0].reminds, "Reminder at 11:00 am, when class ends");
        assert_eq!(rows[0].open.as_deref(), Some("Open WhatsApp"));
        assert_eq!(rows[1].said, "A message you shared");
        assert_eq!(rows[1].open, None, "no app, nothing to open");
    }

    #[test]
    fn titles_name_up_to_three_people() {
        assert_eq!(title(&["Aman"]), "Get back to Aman");
        assert_eq!(title(&["Aman", "Mom", "Riya"]), "Get back to Aman, Mom and Riya");
        assert_eq!(title(&["Aman", "Mom", "Riya", "Dev"]), "Get back to Aman and 3 others");
    }

    #[test]
    fn a_day_gone_by_is_said_as_gone() {
        let at = |day: i64| Timestamp::from_millis(local(day, 18 * 60 + 40));
        let ist = 330;
        assert_eq!(at_said(at(TUESDAY - 1), TUESDAY, ist), "yesterday at 6:40 pm");
        let friday = at_said(at(TUESDAY - 4), TUESDAY, ist);
        assert!(friday.starts_with("on ") && friday.ends_with(" at 6:40 pm"), "{friday}");
        let long_ago = at_said(at(TUESDAY - 9), TUESDAY, ist);
        assert_eq!(
            long_ago,
            format!("on {} at 6:40 pm", crate::butler::date_words(TUESDAY - 9)),
            "past a week, the date"
        );
        let ahead = at_said(at(TUESDAY + 3), TUESDAY, ist);
        assert!(!ahead.starts_with("on "), "a day to come keeps its weekday: {ahead}");
    }

    #[test]
    fn homework_is_not_a_reply() {
        let mut essay = reply("e", "Aman", local(TUESDAY, 10 * 60), None);
        essay.source = None;
        assert!(!is_reply(&essay));
        assert_eq!(aim(&essay, &hours(&[])), None);
    }
}
