//! A working day (ADR-0192): when the reader works, kept as said.
//!
//! The record first - what a `WorkHoursSet` leaves behind, and what the fold
//! refuses - through the public session, as a surface would: ops in, answers
//! out. The planner's half arrives with work hours in the planner.

use brain_core::ids::OpId;
use brain_core::op::{Op, OpKind, PendingOp, Weekday, WorkSlot};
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
    assert_eq!(said, "Sat, 10 am to 2 pm");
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
