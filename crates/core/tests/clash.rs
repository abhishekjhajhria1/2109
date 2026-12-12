//! A clash caught (ADR-0213): something in the calendar over a class, a lab
//! or an exam in the week ahead, said with what missing it costs.
//!
//! Through the public session, as the phone asks it: the calendar's grant
//! decides whether anything is looked at (rule 4), the meeting names' grant
//! whether the event is named, and a plan the reader is only weighing is
//! never taken for a clash.

use brain_core::day::BusyTime;
use brain_core::ids::{CourseId, OpId};
use brain_core::op::{ClassSlot, CourseKind, OpKind, PendingOp, Signal, Weekday};
use brain_core::session::{Phone, Session};
use brain_core::time::{Now, Timestamp};

/// India: a half-hour offset is where local-day arithmetic goes wrong.
const IST: i16 = 330;
const DAY: i64 = 86_400_000;
const MINUTE: i64 = 60_000;

/// Monday 2 November 2026, as days since the epoch.
const MONDAY: i64 = 20_759;

fn at(day: i64, hour: i64, minute: i64) -> Timestamp {
    Timestamp::from_millis(day * DAY + (hour * 60 + minute) * MINUTE - i64::from(IST) * MINUTE)
}

struct Week {
    session: Session,
    next: u64,
}

impl Week {
    /// Physics on Mondays at 9 and Tuesdays at 11, DBMS on Mondays at 2,
    /// Maths on Thursdays at 10, an hour each; the gym every Monday at 6.
    fn new() -> Self {
        let week = Self { session: Session::new(), next: 0 };
        week.on(course("phy", "Physics", &[(Weekday::Mon, 540), (Weekday::Tue, 660)]))
            .on(course("dbms", "DBMS", &[(Weekday::Mon, 840)]))
            .on(course("maths", "Maths", &[(Weekday::Thu, 600)]))
            .on(course_of("gym", "Gym", &[(Weekday::Mon, 1080)], CourseKind::Weekly))
    }

    fn on(mut self, kind: OpKind) -> Self {
        self.on_at(at(MONDAY, 7, 0), kind);
        self
    }

    fn on_at(&mut self, when: Timestamp, kind: OpKind) {
        self.next += 1;
        let when = Timestamp::from_millis(when.as_millis() + self.next as i64);
        self.session
            .record(PendingOp::new(OpId::new(format!("op-{}", self.next)), when, kind))
            .expect("records");
    }

    fn allow(self, signal: Signal) -> Self {
        self.on(OpKind::SignalAllowed { signal, allowed: true })
    }

    /// Both grants: the calendar, and the names of what is in it.
    fn calendar() -> Self {
        Self::new().allow(Signal::Calendar).allow(Signal::MeetingTitles)
    }

    fn marked(self, course: &str, attended: &[bool]) -> Self {
        attended.iter().fold(self, |week, &attended| {
            week.on(OpKind::ClassMarked { course: CourseId::new(course), attended })
        })
    }

    /// What Needs you would say at `now`, given what the phone read.
    fn said(&self, now: Timestamp, busy: Vec<BusyTime>) -> Vec<String> {
        let phone = Phone { busy, ..Phone::default() };
        self.session
            .life_today(Now::at(now), IST, &phone)
            .clashes
            .into_iter()
            .map(|c| c.said)
            .collect()
    }
}

fn course(id: &str, name: &str, slots: &[(Weekday, u16)]) -> OpKind {
    course_of(id, name, slots, CourseKind::Class)
}

fn course_of(id: &str, name: &str, slots: &[(Weekday, u16)], kind: CourseKind) -> OpKind {
    OpKind::CourseSet {
        course: CourseId::new(id),
        name: name.to_owned(),
        credits: 3,
        min_attendance: 75,
        target: None,
        points: None,
        dropped: false,
        slots: slots
            .iter()
            .map(|&(day, start)| ClassSlot { day, start, minutes: 60 })
            .collect(),
        kind,
    }
}

fn busy(from: Timestamp, to: Timestamp, title: &str) -> BusyTime {
    BusyTime { from, to, title: Some(title.to_owned()) }
}

/// Monday 8 in the morning, before any class.
fn morning() -> Timestamp {
    at(MONDAY, 8, 0)
}

#[test]
fn a_meeting_over_a_class_says_what_missing_it_costs() {
    // Five minutes over the end of Physics is over it.
    let call = || vec![busy(at(MONDAY, 9, 55), at(MONDAY, 10, 30), "Team call")];
    let week = Week::calendar();
    assert_eq!(
        week.said(morning(), call()),
        vec!["Today: Team call at 9:55 am is over Physics."],
        "no classes marked yet: no standing to give"
    );

    let week = week.marked("phy", &[true, true, true]);
    assert_eq!(
        week.said(morning(), call()),
        vec!["Today: Team call at 9:55 am is over Physics. You have 1 miss to spare."]
    );
    let week = week.marked("phy", &[true, true, true, true, true]);
    assert_eq!(
        week.said(morning(), call()),
        vec!["Today: Team call at 9:55 am is over Physics. You have 2 misses to spare."]
    );

    let tight = Week::calendar().marked("phy", &[true, true, true, false]);
    assert_eq!(
        tight.said(morning(), call()),
        vec!["Today: Team call at 9:55 am is over Physics. Miss it and you drop under 75%."]
    );
    let under = Week::calendar().marked("phy", &[true, false, false]);
    assert_eq!(
        under.said(morning(), call()),
        vec![
            "Today: Team call at 9:55 am is over Physics. Attendance 33%, under 75%: you need \
             this one."
        ]
    );
}

#[test]
fn the_week_is_said_soonest_first_with_its_days() {
    let week = Week::calendar();
    let said = week.said(
        morning(),
        vec![
            busy(at(MONDAY + 3, 9, 30), at(MONDAY + 3, 10, 15), "Dentist"),
            busy(at(MONDAY + 1, 10, 30), at(MONDAY + 1, 11, 30), "Interview"),
            busy(at(MONDAY, 14, 30), at(MONDAY, 15, 30), "Bank"),
        ],
    );
    assert_eq!(
        said,
        vec![
            "Today: Bank at 2:30 pm is over DBMS.",
            "Tomorrow: Interview at 10:30 am is over Physics.",
            "Thursday: Dentist at 9:30 am is over Maths.",
        ]
    );
    // A week on is past what is looked at.
    let later =
        week.said(morning(), vec![busy(at(MONDAY + 7, 9, 0), at(MONDAY + 7, 11, 0), "Trip")]);
    assert!(later.is_empty(), "{later:?}");
}

#[test]
fn an_event_that_ends_as_the_class_starts_is_not_over_it() {
    let week = Week::calendar();
    let before = week.said(morning(), vec![busy(at(MONDAY, 8, 0), at(MONDAY, 9, 0), "Run")]);
    assert!(before.is_empty(), "{before:?}");
    let after = week.said(morning(), vec![busy(at(MONDAY, 10, 0), at(MONDAY, 11, 0), "Run")]);
    assert!(after.is_empty(), "{after:?}");
}

#[test]
fn the_class_itself_in_the_calendar_is_not_a_clash() {
    let week = Week::calendar();
    let same = week.said(morning(), vec![busy(at(MONDAY, 9, 0), at(MONDAY, 10, 0), "Physics")]);
    assert!(same.is_empty(), "{same:?}");
    // Written a few minutes off is still the class.
    let near = week.said(morning(), vec![busy(at(MONDAY, 9, 5), at(MONDAY, 9, 55), "PHY101")]);
    assert!(near.is_empty(), "{near:?}");
}

#[test]
fn a_whole_day_marked_in_the_calendar_says_nothing_about_one_class() {
    let week = Week::calendar();
    let said =
        week.said(morning(), vec![busy(at(MONDAY, 0, 0), at(MONDAY + 1, 0, 0), "Diwali")]);
    assert!(said.is_empty(), "{said:?}");
}

#[test]
fn an_exam_clash_names_the_exam_and_lasts_three_hours() {
    let week = Week::calendar().on(OpKind::CourseExamSet {
        course: CourseId::new("maths"),
        at: Some(at(MONDAY + 2, 10, 0)),
    });
    // Two hours in is still the paper.
    let said = week
        .said(morning(), vec![busy(at(MONDAY + 2, 12, 0), at(MONDAY + 2, 12, 30), "Dentist")]);
    assert_eq!(said, vec!["Wednesday: Dentist at 12:00 pm is over your Maths exam."]);
    let after =
        week.said(morning(), vec![busy(at(MONDAY + 2, 13, 0), at(MONDAY + 2, 14, 0), "Lunch")]);
    assert!(after.is_empty(), "{after:?}");
}

#[test]
fn nothing_is_looked_at_without_the_calendars_yes() {
    let call = || vec![busy(at(MONDAY, 9, 30), at(MONDAY, 10, 30), "Team call")];
    let none = Week::new();
    assert!(
        none.said(morning(), call()).is_empty(),
        "no grant: nothing said, whatever was sent"
    );
    let names_alone = Week::new().allow(Signal::MeetingTitles);
    assert!(names_alone.said(morning(), call()).is_empty(), "names mean nothing without it");

    // The calendar without its names: a clash, and the event unnamed.
    let unnamed = Week::new().allow(Signal::Calendar);
    assert_eq!(
        unnamed.said(morning(), call()),
        vec!["Today: Something in your calendar at 9:30 am is over Physics."]
    );
}

#[test]
fn a_plan_being_weighed_is_not_a_clash() {
    let week = Week::calendar();
    let phone =
        Phone { weighing: vec![(at(MONDAY, 9, 0), at(MONDAY, 12, 0))], ..Phone::default() };
    let today = week.session.life_today(Now::at(morning()), IST, &phone);
    assert!(today.clashes.is_empty(), "{:?}", today.clashes);
}

#[test]
fn a_class_gone_marked_on_a_day_off_or_not_a_class_says_nothing() {
    let over = || vec![busy(at(MONDAY, 9, 30), at(MONDAY, 10, 30), "Team call")];
    let week = Week::calendar();
    // Gone.
    assert!(week.said(at(MONDAY, 10, 5), over()).is_empty());
    // Still on, not yet marked.
    assert_eq!(week.said(at(MONDAY, 9, 45), over()).len(), 1);

    // Marked at the class: there is nothing left to decide.
    let mut marked = Week::calendar();
    marked.on_at(
        at(MONDAY, 9, 50),
        OpKind::ClassMarked { course: CourseId::new("phy"), attended: false },
    );
    assert!(marked.said(at(MONDAY, 9, 55), over()).is_empty());

    // A day off: college is not on (ADR-0203).
    let off = Week::calendar().on(OpKind::DayOffSet {
        date: MONDAY,
        off: true,
        utc_offset_minutes: Some(IST),
    });
    assert!(off.said(morning(), over()).is_empty());

    // The gym is planned around, never marked: nothing over it is a clash.
    let gym = week.said(morning(), vec![busy(at(MONDAY, 18, 0), at(MONDAY, 19, 0), "Dinner")]);
    assert!(gym.is_empty(), "{gym:?}");
}

#[test]
fn the_same_week_says_the_same_clashes_every_time() {
    let week = Week::calendar().marked("phy", &[true, true, true]);
    let busy = || {
        vec![
            busy(at(MONDAY + 1, 10, 30), at(MONDAY + 1, 11, 30), "Interview"),
            busy(at(MONDAY, 9, 55), at(MONDAY, 10, 30), "Team call"),
        ]
    };
    let first = week.session.life_today(
        Now::at(morning()),
        IST,
        &Phone { busy: busy(), ..Phone::default() },
    );
    let again = week.session.life_today(
        Now::at(morning()),
        IST,
        &Phone { busy: busy(), ..Phone::default() },
    );
    assert_eq!(first.clashes, again.clashes);
    assert_eq!(first.clashes.len(), 2);
}
