//! Ready for your go-ahead (ADR-0157).
//!
//! Everything Saekhi has prepared and is waiting on one tap for, in one list:
//! a line in a note or a recording that says the reader means to do
//! something; a class that has just ended and is not marked; a task put off
//! three times; a skill falling behind its week; the sleeping hours the
//! nights suggest. Raven's phone shows the same shape - "Ready for your
//! go-ahead", an action item with *Go ahead* - and it is this project's
//! rule 4 already: **nothing is written until the reader taps**.
//!
//! Each offer is said by a **helper**, a role rather than a name (the owner
//! turned down names for the assistant): the Planner (the day), the Keeper
//! (what was written and recorded), the Coach (habits and hours). The
//! fourth, the Writer, signs what a job drafts ([`crate::jobs`]).
//!
//! An offer has a stable key; *Not now* writes `OfferDeclined` with it and
//! the offer never comes back. *Go ahead* writes the op the offer stands for
//! - [`Offer::go`] - and nothing else.
//!
//! A reading, not state: every offer is worked out again from the log, the
//! notes and the clock, so one that no longer holds simply goes.

use crate::butler::{local_day, local_instant, weekday_of};
use crate::ids::{CourseId, NoteId, SkillId, TaskId};
use crate::intentions::{self, Standing};
use crate::op::{OpKind, TaskSource, Weekday};
use crate::projection::life::Life;
use crate::projection::{Notes, Tasks};
use crate::rest::{Hours, HoursFrom};
use crate::time::{Now, Timestamp};

/// At most this many offers at once: a list longer than a glance is a chore.
pub const MOST: usize = 5;

/// A class is asked about until this many hours after it ended.
pub const CLASS_WINDOW_HOURS: i64 = 12;

/// Who prepared an offer: a role, never a name.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Helper {
    /// The day: classes, the plan.
    Planner,
    /// What the reader wrote, recorded and kept.
    Keeper,
    /// Habits and hours: practice, sleep, what is in the way.
    Coach,
    /// What is written for the reader to send: a job's draft.
    Writer,
}

impl Helper {
    /// The role's word.
    pub fn word(self) -> &'static str {
        match self {
            Helper::Planner => "Planner",
            Helper::Keeper => "Keeper",
            Helper::Coach => "Coach",
            Helper::Writer => "Writer",
        }
    }
}

/// What an offer would do.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Kind {
    /// A line of a note that says the reader will do something: on the list.
    NoteLine {
        /// The note.
        note: NoteId,
        /// The line, as a task's source carries it.
        line: String,
        /// The task's title.
        title: String,
        /// When it is due, if a deadline was said.
        due: Option<Timestamp>,
        /// When to do it, if a time was said.
        planned: Option<Timestamp>,
    },
    /// A class that ended and is not marked: attended or missed.
    Class {
        /// Which course.
        course: CourseId,
    },
    /// A task put off three times: asked once what is in the way. The
    /// surface opens the question; nothing is written by the offer itself.
    InTheWay {
        /// Which task.
        task: TaskId,
    },
    /// A skill behind its week: a session on today's list.
    Practise {
        /// Which skill.
        skill: SkillId,
        /// Its name.
        name: String,
        /// The session's length.
        minutes: u16,
        /// Where it fits today, local minutes past midnight, when the day
        /// has room (ADR-0159): the task is planned there.
        at: Option<i64>,
    },
    /// The sleeping hours the nights suggest, to keep as the reader's own.
    Sleep {
        /// Bed, local minutes (past 1440 after midnight).
        bed: i64,
        /// Waking, local minutes.
        wake: i64,
    },
}

/// One thing ready for the reader's go-ahead.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Offer {
    /// Stable: what *Not now* remembers.
    pub key: String,
    /// Who prepared it.
    pub helper: Helper,
    /// Its line.
    pub title: String,
    /// Where it came from and why now, in a line.
    pub said: String,
    /// The word on the main button.
    pub go: &'static str,
    /// The word on a second answer, for an offer with two (a class: *Missed
    /// it*). `None` for the rest.
    pub other: Option<&'static str>,
    /// What it would do.
    pub kind: Kind,
}

impl Offer {
    /// The op the go-ahead writes, or the other answer when `other` is true.
    /// `id` names a new task where one is made. `None` where the surface
    /// does the rest (what is in the way opens its question).
    pub fn go(
        &self,
        other: bool,
        id: &str,
        now: Now,
        utc_offset_minutes: i16,
    ) -> Option<OpKind> {
        match &self.kind {
            Kind::NoteLine { note, line, title, due, planned } => Some(OpKind::TaskSet {
                task: TaskId::new(id),
                title: title.clone(),
                due: *due,
                planned: *planned,
                minutes: None,
                concept: None,
                source: Some(TaskSource::Note { note: note.clone(), line: line.clone() }),
                repeat: None,
            }),
            Kind::Class { course } => {
                Some(OpKind::ClassMarked { course: course.clone(), attended: !other })
            }
            Kind::InTheWay { .. } => None,
            Kind::Practise { name, minutes, at, .. } => {
                let today = local_day(now.instant(), utc_offset_minutes);
                Some(OpKind::TaskSet {
                    task: TaskId::new(id),
                    title: format!("Practise {name}"),
                    // Due today, so the plan finds it a place this evening;
                    // planned at the free time the offer named, when it
                    // named one (ADR-0159).
                    due: Some(local_instant(today, 24 * 60 - 1, utc_offset_minutes)),
                    planned: at.map(|minute| local_instant(today, minute, utc_offset_minutes)),
                    minutes: Some(*minutes),
                    concept: None,
                    source: None,
                    repeat: None,
                })
            }
            Kind::Sleep { bed, wake } => Some(OpKind::SleepSet {
                fixed: true,
                bed: u16::try_from(bed.rem_euclid(24 * 60)).unwrap_or(0),
                wake: u16::try_from(wake.rem_euclid(24 * 60)).unwrap_or(0),
            }),
        }
    }
}

/// What the offers are read from.
pub struct Inputs<'a> {
    /// The reader's notes and recordings.
    pub notes: &'a Notes,
    /// Every task, open and done.
    pub tasks: &'a Tasks,
    /// Life around the studying: courses, skills, sleep, what was declined.
    pub life: &'a Life,
    /// Tasks put off three times, from `crate::life::ask`: (task, title).
    pub in_the_way: Vec<(TaskId, String)>,
    /// Skills with how far along the week is: (skill, name, per_week,
    /// days practised this week, session minutes, last practised).
    pub skills: Vec<(SkillId, String, u8, u32, u16, Option<Timestamp>)>,
    /// When the reader sleeps, as the core uses it.
    pub hours: Hours,
    /// Today's plan as stretches of local minutes, with a word for each -
    /// `(start, end, "the gym")` - so a session can be fitted into a gap
    /// and the gap named by what it follows (ADR-0159).
    pub day: Vec<(i64, i64, String)>,
}

/// The first gap in today's plan that holds `minutes`, from now (rounded up
/// to the next quarter hour) until half an hour before bed, with the word for
/// what it comes straight after. `None` when the day has no such room.
pub fn fit(
    day: &[(i64, i64, String)],
    minutes: i64,
    now_minute: i64,
    hours: &Hours,
) -> Option<(i64, Option<String>)> {
    let first = ((now_minute.max(hours.wake) + 14) / 15) * 15;
    let last_end = hours.bed - 30;
    let mut starts: Vec<i64> = vec![first];
    starts.extend(day.iter().map(|(_, end, _)| *end).filter(|end| *end >= first));
    starts.sort_unstable();
    starts.dedup();
    for start in starts {
        let end = start + minutes;
        if end > last_end {
            break;
        }
        let clear = day.iter().all(|(s, e, _)| end <= *s || start >= *e);
        if clear {
            let after = day
                .iter()
                .find(|(_, e, _)| *e <= start && start - *e <= 15)
                .map(|(_, _, word)| word.clone());
            return Some((start, after));
        }
    }
    None
}

/// A time of day as a reader says it: `7:30 pm`, `9 am`.
pub fn said_time(minute: i64) -> String {
    let m = minute.rem_euclid(24 * 60);
    let (h, min) = (m / 60, m % 60);
    let half = if h < 12 { "am" } else { "pm" };
    let h12 = match h % 12 {
        0 => 12,
        h => h,
    };
    if min == 0 {
        format!("{h12} {half}")
    } else {
        format!("{h12}:{min:02} {half}")
    }
}

fn weekday_index(day: Weekday) -> usize {
    match day {
        Weekday::Mon => 0,
        Weekday::Tue => 1,
        Weekday::Wed => 2,
        Weekday::Thu => 3,
        Weekday::Fri => 4,
        Weekday::Sat => 5,
        Weekday::Sun => 6,
    }
}

/// A local minute on a 24-hour clock: `23:00`, `07:30`.
pub(crate) fn clock(minutes: i64) -> String {
    let m = minutes.rem_euclid(24 * 60);
    format!("{:02}:{:02}", m / 60, m % 60)
}

/// Everything ready for the reader's go-ahead now, the most pressing first:
/// classes just ended, then what was written, then habits. Declined offers
/// are left out; at most [`MOST`].
pub fn offers(inputs: &Inputs<'_>, now: Now, utc_offset_minutes: i16) -> Vec<Offer> {
    let life = inputs.life;
    let today = local_day(now.instant(), utc_offset_minutes);
    let weekday = weekday_of(today);
    let now_ms = now.instant().as_millis();
    let mut out: Vec<Offer> = Vec::new();

    // ---- the Planner: classes that ended and are not marked ----
    // Not on a day off (ADR-0203): college was not on.
    for course in life.courses().filter(|c| c.kind.is_class() && !life.is_off(today)) {
        let marked_today =
            course.last_marked.is_some_and(|at| local_day(at, utc_offset_minutes) == today);
        if marked_today {
            continue;
        }
        let ended =
            course.slots.iter().filter(|s| weekday_index(s.day) == weekday).find_map(|s| {
                let end = local_instant(
                    today,
                    i64::from(s.start) + i64::from(s.minutes),
                    utc_offset_minutes,
                )
                .as_millis();
                (end <= now_ms && now_ms - end <= CLASS_WINDOW_HOURS * 3_600_000)
                    .then_some(i64::from(s.start))
            });
        if let Some(start) = ended {
            out.push(Offer {
                key: format!("class:{}:{today}", course.course.as_str()),
                helper: Helper::Planner,
                title: format!("Were you at {}?", course.name),
                said: format!("Your timetable had it at {} today.", clock(start)),
                go: "I was there",
                other: Some("Missed it"),
                kind: Kind::Class { course: course.course.clone() },
            });
        }
    }

    // ---- the Keeper: lines in notes and recordings that say "I will" ----
    for (page, found, standing) in
        intentions::in_notes(inputs.notes, inputs.tasks, now, utc_offset_minutes, None)
    {
        if standing != Standing::Offered {
            continue;
        }
        let intention = &found.intention;
        let from = page.title.clone().unwrap_or_else(|| "a note".to_owned());
        out.push(Offer {
            key: format!("note:{}:{}", page.note.as_str(), found.line),
            helper: Helper::Keeper,
            title: intention.title.clone(),
            said: match &intention.said {
                Some(when) => format!("From {from}: {when}."),
                None => format!("From {from}."),
            },
            go: "Add to To do",
            other: None,
            kind: Kind::NoteLine {
                note: page.note.clone(),
                line: found.line.clone(),
                title: intention.title.clone(),
                due: intention.due(),
                planned: intention.reminder(now),
            },
        });
    }

    // ---- the Coach: what is in the way, skills behind, sleep ----
    for (task, title) in &inputs.in_the_way {
        out.push(Offer {
            key: format!("way:{}", task.as_str()),
            helper: Helper::Coach,
            title: format!("What's in the way of {title}?"),
            said: "It has moved three times. One tap says why, and the plan fits it."
                .to_owned(),
            go: "Tell Saekhi",
            other: None,
            kind: Kind::InTheWay { task: task.clone() },
        });
    }
    let monday = today - weekday as i64;
    let days_left = 7 - weekday as u32; // today included
    for (skill, name, per_week, done, minutes, last) in &inputs.skills {
        let behind = u32::from(*per_week).saturating_sub(*done);
        let today_done = last.is_some_and(|at| local_day(at, utc_offset_minutes) == today);
        // Only when the week can no longer be caught without today - and
        // not when the plan already placed today's session (ADR-0172).
        let placed = format!("{name} practice");
        if behind == 0
            || today_done
            || behind < days_left
            || inputs.day.iter().any(|(_, _, word)| *word == placed)
        {
            continue;
        }
        let now_minute =
            (now_ms.div_euclid(60_000) + i64::from(utc_offset_minutes)).rem_euclid(24 * 60);
        let slot = fit(&inputs.day, i64::from(*minutes), now_minute, &inputs.hours);
        let fits = match &slot {
            Some((at, Some(after))) => {
                format!(" {minutes} minutes fit at {}, after {after}.", said_time(*at))
            }
            Some((at, None)) => format!(" {minutes} minutes fit at {}.", said_time(*at)),
            None => String::new(),
        };
        out.push(Offer {
            key: format!("practise:{}:{monday}", skill.as_str()),
            helper: Helper::Coach,
            title: format!("{} min of {name} today?", minutes),
            said: format!("{done} of {per_week} sessions this week.{fits}"),
            go: "Add to today",
            other: None,
            kind: Kind::Practise {
                skill: skill.clone(),
                name: name.clone(),
                minutes: *minutes,
                at: slot.map(|(at, _)| at),
            },
        });
    }
    let said_fixed = life.sleep().is_some_and(|s| s.fixed);
    if inputs.hours.from == HoursFrom::Nights && !said_fixed {
        let (bed, wake) = (inputs.hours.bed, inputs.hours.wake);
        out.push(Offer {
            key: format!("sleep:{bed}:{wake}"),
            helper: Helper::Coach,
            title: format!("You usually sleep {} to {}.", clock(bed), clock(wake)),
            said: "From your last two weeks of nights. Keep these as your hours?".to_owned(),
            go: "Keep these hours",
            other: None,
            kind: Kind::Sleep { bed, wake },
        });
    }

    out.retain(|o| !life.declined(&o.key));
    out.truncate(MOST);
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{ClassSlot, CourseKind, Op, PendingOp};
    use crate::projection::Projection;

    const IST: i16 = 330;
    // Wednesday 4 November 2026, 12:30 IST.
    const NOON: i64 = 1_793_775_600_000;

    fn op(n: u64, at: i64, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), Timestamp::from_millis(at), kind)
            .commit(Seq::new(n + 1))
    }

    fn life_with(ops: &[Op]) -> Life {
        let mut life = Life::default();
        for o in ops {
            life.apply(o);
        }
        life
    }

    fn inputs<'a>(life: &'a Life, notes: &'a Notes, tasks: &'a Tasks) -> Inputs<'a> {
        Inputs {
            notes,
            tasks,
            life,
            in_the_way: Vec::new(),
            skills: Vec::new(),
            hours: Hours::USUAL,
            day: Vec::new(),
        }
    }

    fn physics(start: u16) -> OpKind {
        OpKind::CourseSet {
            course: CourseId::new("phy"),
            name: "Physics".to_owned(),
            credits: 3,
            min_attendance: 75,
            target: None,
            points: None,
            dropped: false,
            slots: vec![ClassSlot { day: Weekday::Wed, start, minutes: 60 }],
            kind: CourseKind::Class,
        }
    }

    #[test]
    fn a_class_that_ended_is_asked_about_until_marked_or_declined() {
        let (notes, tasks) = (Notes::default(), Tasks::default());
        // Physics 09:00-10:00 on Wednesdays; it is noon on a Wednesday.
        let life = life_with(&[op(1, NOON - 86_400_000, physics(9 * 60))]);
        let got =
            offers(&inputs(&life, &notes, &tasks), Now::at(Timestamp::from_millis(NOON)), IST);
        let class = got.first().expect("the class is offered");
        assert_eq!(class.title, "Were you at Physics?");
        assert_eq!(class.helper, Helper::Planner);
        assert_eq!(class.other, Some("Missed it"));
        assert_eq!(
            class.go(true, "x", Now::at(Timestamp::from_millis(NOON)), IST),
            Some(OpKind::ClassMarked { course: CourseId::new("phy"), attended: false })
        );

        // Marked: gone. Declined: gone.
        let marked = life_with(&[
            op(1, NOON - 86_400_000, physics(9 * 60)),
            op(
                2,
                NOON - 60_000,
                OpKind::ClassMarked { course: CourseId::new("phy"), attended: true },
            ),
        ]);
        assert!(offers(
            &inputs(&marked, &notes, &tasks),
            Now::at(Timestamp::from_millis(NOON)),
            IST
        )
        .is_empty());
        let declined = life_with(&[
            op(1, NOON - 86_400_000, physics(9 * 60)),
            op(2, NOON - 60_000, OpKind::OfferDeclined { offer: class.key.clone() }),
        ]);
        assert!(offers(
            &inputs(&declined, &notes, &tasks),
            Now::at(Timestamp::from_millis(NOON)),
            IST
        )
        .is_empty());

        // A class still to come is not asked about.
        let later = life_with(&[op(1, NOON - 86_400_000, physics(15 * 60))]);
        assert!(offers(
            &inputs(&later, &notes, &tasks),
            Now::at(Timestamp::from_millis(NOON)),
            IST
        )
        .is_empty());
    }

    #[test]
    fn a_skill_is_offered_only_when_the_week_cannot_be_caught_without_today() {
        let (notes, tasks) = (Notes::default(), Tasks::default());
        let life = Life::default();
        let now = Now::at(Timestamp::from_millis(NOON)); // a Wednesday: 5 days left
        let mut i = inputs(&life, &notes, &tasks);
        i.skills = vec![(SkillId::new("g"), "Guitar".to_owned(), 5, 0, 30, None)];
        let got = offers(&i, now, IST);
        assert_eq!(got.len(), 1);
        assert_eq!(got[0].title, "30 min of Guitar today?");
        assert!(got[0].said.starts_with("0 of 5 sessions this week."), "{}", got[0].said);
        match got[0].go(false, "t1", now, IST) {
            Some(OpKind::TaskSet { title, minutes, due, .. }) => {
                assert_eq!(title, "Practise Guitar");
                assert_eq!(minutes, Some(30));
                assert!(due.is_some());
            }
            other => panic!("{other:?}"),
        }
        // Three of four done with five days left: no nag.
        i.skills = vec![(SkillId::new("g"), "Guitar".to_owned(), 4, 3, 30, None)];
        assert!(offers(&i, now, IST).is_empty());
    }

    #[test]
    fn a_session_is_fitted_into_the_days_first_gap_and_named_by_what_it_follows() {
        let (notes, tasks) = (Notes::default(), Tasks::default());
        let life = Life::default();
        let now = Now::at(Timestamp::from_millis(NOON));
        let mut i = inputs(&life, &notes, &tasks);
        i.skills = vec![(SkillId::new("g"), "Guitar".to_owned(), 5, 0, 45, None)];
        // From noon: a class until 13:00, then the afternoon is clear.
        i.day = vec![(11 * 60, 13 * 60, "Physics".to_owned())];
        let got = offers(&i, now, IST);
        assert!(
            got[0].said.ends_with("45 minutes fit at 1 pm, after Physics."),
            "{}",
            got[0].said
        );
        match got[0].go(false, "t1", now, IST) {
            Some(OpKind::TaskSet { planned: Some(at), .. }) => {
                let minute =
                    (at.as_millis().div_euclid(60_000) + i64::from(IST)).rem_euclid(1440);
                assert_eq!(minute, 13 * 60, "planned where the offer said");
            }
            other => panic!("{other:?}"),
        }
    }

    #[test]
    fn fit_skips_what_is_planned_and_stops_before_bed() {
        let day = vec![
            (14 * 60, 16 * 60, "Chemistry lab".to_owned()),
            (18 * 60, 19 * 60, "the gym".to_owned()),
        ];
        let usual = Hours::USUAL;
        // 17:30 and 45 minutes would run into the gym: after it instead.
        assert_eq!(
            fit(&day, 45, 17 * 60 + 30, &usual),
            Some((19 * 60, Some("the gym".to_owned())))
        );
        // Rounded up to the quarter hour, in a clear morning.
        assert_eq!(fit(&day, 30, 9 * 60 + 2, &usual), Some((9 * 60 + 15, None)));
        // Too late: nothing fits before half an hour ahead of bed.
        assert_eq!(fit(&day, 60, 22 * 60, &usual), None);
        assert_eq!(said_time(19 * 60 + 30), "7:30 pm");
        assert_eq!(said_time(9 * 60), "9 am");
        assert_eq!(said_time(0), "12 am");
    }

    #[test]
    fn hours_from_the_nights_are_offered_to_keep_and_never_after_a_fixed_answer() {
        let (notes, tasks) = (Notes::default(), Tasks::default());
        let now = Now::at(Timestamp::from_millis(NOON));
        let life = Life::default();
        let mut i = inputs(&life, &notes, &tasks);
        i.hours = Hours::of(30, 7 * 60 + 30, HoursFrom::Nights);
        let got = offers(&i, now, IST);
        assert_eq!(got[0].title, "You usually sleep 00:30 to 07:30.");
        assert_eq!(
            got[0].go(false, "x", now, IST),
            Some(OpKind::SleepSet { fixed: true, bed: 30, wake: 450 })
        );
        let fixed =
            life_with(&[op(1, NOON, OpKind::SleepSet { fixed: true, bed: 1380, wake: 420 })]);
        let mut j = inputs(&fixed, &notes, &tasks);
        j.hours = Hours::of(30, 7 * 60 + 30, HoursFrom::Nights);
        assert!(offers(&j, now, IST).is_empty());
    }
}
