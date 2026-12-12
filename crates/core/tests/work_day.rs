//! A working day (ADR-0192): when the reader works, kept as said.
//!
//! The record - what a `WorkHoursSet` leaves behind, and what the fold
//! refuses - and the day planned around it: the gym after work, a night
//! shift read at two in the morning, a split shift, the week's line, and
//! work never a stretch messages are read in. Through the public session, as
//! a surface would: ops in, answers out. Where study lands is tested beside
//! the planner, in `day.rs`, which can hand it a day with study in it.

use brain_core::ids::OpId;
use brain_core::op::{ExerciseKind, Op, OpKind, PendingOp, Weekday, WorkSlot};
use brain_core::session::{Phone, Session};
use brain_core::time::{Now, Timestamp};
use brain_core::SCHEMA_VERSION;

/// India: a half-hour offset is where local-day arithmetic goes wrong.
const IST: i16 = 330;
const DAY: i64 = 86_400_000;
const MINUTE: i64 = 60_000;

/// Monday 2 November 2026, as days since the epoch.
const MONDAY: i64 = 20_759;

fn at(day: i64, hour: i64, minute: i64) -> Timestamp {
    Timestamp::from_millis(day * DAY + (hour * 60 + minute) * MINUTE - i64::from(IST) * MINUTE)
}

fn now(day: i64, hour: i64, minute: i64) -> Now {
    Now::at(at(day, hour, minute))
}

struct Week {
    session: Session,
    next: u64,
}

impl Week {
    fn new() -> Self {
        Self { session: Session::new(), next: 0 }
    }

    fn on(mut self, when: Timestamp, kind: OpKind) -> Self {
        self.next += 1;
        self.session
            .record(PendingOp::new(OpId::new(format!("op-{}", self.next)), when, kind))
            .expect("records");
        self
    }

    /// The work hours as the day reads them: the slots kept, and the words.
    fn work(&self) -> Option<(Vec<WorkSlot>, String)> {
        self.session
            .life_today(now(MONDAY, 8, 0), IST, &Phone::default())
            .work_hours
            .map(|w| (w.slots, w.said))
    }
}

fn slot(day: Weekday, hour: u16, minute: u16, minutes: u16) -> WorkSlot {
    WorkSlot { day, start: hour * 60 + minute, minutes }
}

fn work(slots: Vec<WorkSlot>) -> OpKind {
    OpKind::WorkHoursSet { slots }
}

fn weekdays(hour: u16, minutes: u16) -> Vec<WorkSlot> {
    [Weekday::Mon, Weekday::Tue, Weekday::Wed, Weekday::Thu, Weekday::Fri]
        .into_iter()
        .map(|d| slot(d, hour, 0, minutes))
        .collect()
}

#[test]
fn the_fold_is_the_same_when_the_log_is_rebuilt_twice() {
    let week = Week::new()
        .on(at(MONDAY - 7, 9, 0), work(weekdays(9, 540)))
        .on(at(MONDAY - 3, 9, 0), work(vec![slot(Weekday::Sat, 22, 0, 480)]));

    let ops: Vec<&Op> = week.session.log().iter().collect();
    let json = serde_json::to_string(&ops).expect("ops encode");
    let rebuild = || {
        let mut fresh = Session::new();
        fresh.load_stored_json(SCHEMA_VERSION, &json).expect("loads");
        fresh
    };
    let (once, twice) = (rebuild(), rebuild());
    assert_eq!(once.life(), week.session.life());
    assert_eq!(twice.life(), once.life());
    let phone = Phone::default();
    assert_eq!(
        once.life_today(now(MONDAY, 8, 0), IST, &phone),
        week.session.life_today(now(MONDAY, 8, 0), IST, &phone),
    );
}

#[test]
fn work_hours_replace_the_last_answer_whole() {
    let week = Week::new()
        .on(at(MONDAY - 7, 9, 0), work(weekdays(9, 540)))
        .on(at(MONDAY - 1, 9, 0), work(vec![slot(Weekday::Sat, 10, 0, 240)]));
    let (slots, said) = week.work().expect("an answer");
    // Not merged with the weekdays: the sheet sends the whole week each time.
    assert_eq!(slots, vec![slot(Weekday::Sat, 10, 0, 240)]);
    assert_eq!(said, "Sat, 10 to 2");
}

#[test]
fn no_fixed_hours_is_an_answer() {
    assert_eq!(Week::new().work(), None, "never asked is not the same as no hours");
    let week = Week::new()
        .on(at(MONDAY - 7, 9, 0), work(weekdays(9, 540)))
        .on(at(MONDAY - 1, 9, 0), work(Vec::new()));
    assert_eq!(week.work(), Some((Vec::new(), "No fixed hours".to_owned())));
}

#[test]
fn a_night_shift_may_run_past_midnight() {
    let week = Week::new().on(at(MONDAY - 1, 9, 0), work(weekdays(22, 480)));
    let (slots, said) = week.work().expect("an answer");
    // One slot each night, kept whole: not cut at midnight into two.
    assert_eq!(slots.len(), 5);
    assert!(slots.iter().all(|s| s.start == 22 * 60 && s.minutes == 480));
    assert_eq!(said, "Mon to Fri, 10 pm to 6 am");
}

#[test]
fn a_shift_longer_than_sixteen_hours_is_refused() {
    // The wire refuses these before they are built; the fold refuses them
    // again, so a log from anywhere else cannot plan a day around them.
    let week = Week::new().on(
        at(MONDAY - 1, 9, 0),
        work(vec![
            slot(Weekday::Mon, 9, 0, 961),
            slot(Weekday::Tue, 9, 0, 0),
            WorkSlot { day: Weekday::Wed, start: 24 * 60, minutes: 60 },
            slot(Weekday::Thu, 6, 0, 960),
        ]),
    );
    let (slots, _) = week.work().expect("an answer");
    assert_eq!(slots, vec![slot(Weekday::Thu, 6, 0, 960)], "sixteen hours is the longest kept");
}

#[test]
fn a_split_shift_and_repeats_are_kept_once_each_in_order() {
    let week = Week::new().on(
        at(MONDAY - 1, 9, 0),
        work(vec![
            slot(Weekday::Tue, 14, 0, 240),
            slot(Weekday::Mon, 9, 0, 180),
            slot(Weekday::Tue, 9, 0, 180),
            slot(Weekday::Mon, 9, 0, 180),
        ]),
    );
    let (slots, _) = week.work().expect("an answer");
    assert_eq!(
        slots,
        vec![
            slot(Weekday::Mon, 9, 0, 180),
            slot(Weekday::Tue, 9, 0, 180),
            slot(Weekday::Tue, 14, 0, 240),
        ]
    );
}

// ---------------------------------------------------------------------------
// The day around it

fn gym(from: (u16, u16), until: (u16, u16)) -> OpKind {
    OpKind::ExercisePlanSet {
        kind: ExerciseKind::Gym,
        per_week: 3,
        minutes: 45,
        from: from.0 * 60 + from.1,
        until: until.0 * 60 + until.1,
        hard: false,
    }
}

fn gym_today(week: &Week, when: Now) -> Option<u16> {
    week.session
        .life_today(when, IST, &Phone::default())
        .exercise
        .and_then(|e| e.today)
        .map(|s| s.start)
}

fn said_from(week: &Week, when: Now) -> Vec<String> {
    week.session
        .day_with(when, IST, &Phone::default())
        .said_from
        .into_iter()
        .map(|(_, s)| s)
        .collect()
}

#[test]
fn the_gym_is_never_placed_in_work_hours() {
    let evenings = Week::new().on(at(MONDAY - 7, 9, 0), gym((17, 0), (21, 30)));
    assert_eq!(gym_today(&evenings, now(MONDAY, 8, 0)), Some(17 * 60), "five, with no job");
    let working = evenings.on(at(MONDAY - 1, 9, 0), work(weekdays(9, 540)));
    assert_eq!(gym_today(&working, now(MONDAY, 8, 0)), Some(18 * 60), "after work ends at six");
    // Every day the week plans it, not just today.
    let week = working.session.life_today(now(MONDAY, 8, 0), IST, &Phone::default());
    for day in week.exercise.expect("a plan").days {
        if let Some(start) = day.start {
            assert!(day.weekday > 4 || start >= 18 * 60, "{day:?}");
        }
    }
}

#[test]
fn a_lunchtime_gym_window_inside_work_hours_is_kept() {
    let week = Week::new()
        .on(at(MONDAY - 7, 9, 0), gym((12, 30), (14, 0)))
        .on(at(MONDAY - 1, 9, 0), work(weekdays(9, 540)));
    assert_eq!(gym_today(&week, now(MONDAY, 8, 0)), Some(12 * 60 + 30), "the time they chose");
}

#[test]
fn a_split_shift_is_two_stretches() {
    let week = Week::new().on(
        at(MONDAY - 1, 9, 0),
        work(vec![slot(Weekday::Mon, 9, 0, 240), slot(Weekday::Mon, 14, 0, 240)]),
    );
    let plan = week.session.day_with(now(MONDAY, 10, 0), IST, &Phone::default());
    let lines: Vec<&str> = plan.work_hours.iter().map(|w| w.said.as_str()).collect();
    assert_eq!(lines, vec!["At work until 1:00", "At work until 6:00"]);
    assert_eq!(
        said_from(&week, now(MONDAY, 10, 0)),
        vec!["At work until 1:00, then work again at 2.", "Work at 2.", "At work until 6:00."]
    );
    assert!(plan.free.is_empty(), "an hour for lunch is not a free stretch: {:?}", plan.free);
}

#[test]
fn after_midnight_a_night_shift_still_reads_at_work() {
    let week = Week::new().on(at(MONDAY - 1, 9, 0), work(vec![slot(Weekday::Sun, 22, 0, 480)]));
    let plan = week.session.day_with(now(MONDAY, 2, 0), IST, &Phone::default());
    assert_eq!(plan.work_hours.len(), 1, "Sunday's shift, on Monday's day");
    assert_eq!(plan.work_hours[0].said, "At work until 6:00");
    assert_eq!(said_from(&week, now(MONDAY, 2, 0))[0], "At work until 6:00.");
    // Monday has no shift of its own, so Tuesday's day holds none.
    let tuesday = week.session.day_with(now(MONDAY + 1, 2, 0), IST, &Phone::default());
    assert!(tuesday.work_hours.is_empty());
}

#[test]
fn work_hours_are_not_a_busy_stretch_for_messages() {
    let week = Week::new().on(at(MONDAY - 1, 9, 0), work(weekdays(9, 540)));
    let busy = week.session.busy_replies(now(MONDAY, 10, 0), IST, &Phone::default(), "");
    assert!(
        busy.windows.is_empty(),
        "nine hours of reading needs its own ADR: {:?}",
        busy.windows
    );
}

#[test]
fn the_week_says_work_on_a_working_day() {
    let week = Week::new().on(at(MONDAY - 1, 9, 0), work(weekdays(9, 540)));
    let ahead = week.session.week_ahead(now(MONDAY, 8, 0), IST, &Phone::default());
    let lines: Vec<&str> = ahead.days.iter().map(|d| d.line.as_str()).collect();
    assert_eq!(lines[0], "Work 9 to 6");
    assert_eq!(lines[4], "Work 9 to 6", "Friday");
    assert_eq!(lines[5], "Nothing planned", "Saturday");
    assert_eq!(ahead.days[0].work.len(), 1);
    assert_eq!((ahead.days[0].work[0].start, ahead.days[0].work[0].minutes), (540, 540));
    // A night shift is said on the day it starts, and drawn on both.
    let nights =
        Week::new().on(at(MONDAY - 1, 9, 0), work(vec![slot(Weekday::Mon, 22, 0, 480)]));
    let ahead = nights.session.week_ahead(now(MONDAY, 8, 0), IST, &Phone::default());
    assert_eq!(ahead.days[0].line, "Work 10 pm to 6 am");
    assert_eq!(ahead.days[1].line, "Nothing planned");
    assert_eq!((ahead.days[1].work[0].start, ahead.days[1].work[0].minutes), (0, 360));
}

#[test]
fn a_day_with_no_work_hours_is_planned_as_before() {
    let base = || {
        Week::new()
            .on(at(MONDAY - 7, 9, 0), gym((17, 0), (21, 30)))
            .on(at(MONDAY - 2, 9, 0), task_due("t1", at(MONDAY, 17, 0)))
    };
    let never = base();
    let none = base().on(at(MONDAY - 1, 9, 0), work(Vec::new()));
    let weekend = base().on(at(MONDAY - 1, 9, 0), work(vec![slot(Weekday::Sat, 10, 0, 240)]));
    let day = |week: &Week| week.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert_eq!(day(&none), day(&never), "no fixed hours plans as never asked");
    assert_eq!(day(&weekend), day(&never), "Saturday's hours do not touch a Monday");
}

fn task_due(id: &str, due: Timestamp) -> OpKind {
    OpKind::TaskSet {
        task: brain_core::ids::TaskId::new(id),
        title: format!("Task {id}"),
        due: Some(due),
        planned: None,
        minutes: Some(30),
        concept: None,
        source: None,
        repeat: None,
    }
}
