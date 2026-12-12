//! The week around the studying, kept up (ADR-0145, ADR-0146).
//!
//! The tests iteration 1 owed - the fold rebuilt twice, each placement rule,
//! and what the reader's own answers do - and the ones iteration 2 brings: a
//! timetable and the calendar's busy times shaping the day and the gym, the
//! reminders they ask for, what moved, and the calendar widget's answer.
//!
//! Everything goes through the public session, as a surface would: ops in,
//! answers out.

use brain_core::day::{BlockKind, BusyTime};
use brain_core::ids::{CourseId, ExamId, OpId, TaskId};
use brain_core::life::Workout;
use brain_core::op::{
    ClassSlot, CourseKind, ExerciseKind, NudgeKind, Op, OpKind, PendingOp, Signal, Weekday,
};
use brain_core::rest::Night;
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
}

fn plan(per_week: u8, minutes: u16, from: (u16, u16), until: (u16, u16), hard: bool) -> OpKind {
    OpKind::ExercisePlanSet {
        kind: ExerciseKind::Gym,
        per_week,
        minutes,
        from: from.0 * 60 + from.1,
        until: until.0 * 60 + until.1,
        hard,
    }
}

fn slot(day: Weekday, hour: u16, minute: u16, minutes: u16) -> ClassSlot {
    ClassSlot { day, start: hour * 60 + minute, minutes }
}

fn course(id: &str, name: &str, slots: Vec<ClassSlot>) -> OpKind {
    OpKind::CourseSet {
        course: CourseId::new(id),
        name: name.to_owned(),
        credits: 3,
        min_attendance: 75,
        target: None,
        points: None,
        dropped: false,
        slots,
        kind: CourseKind::Class,
    }
}

fn every_week(id: &str, name: &str, slots: Vec<ClassSlot>) -> OpKind {
    match course(id, name, slots) {
        OpKind::CourseSet { course, name, slots, .. } => OpKind::CourseSet {
            course,
            name,
            credits: 0,
            min_attendance: 0,
            target: None,
            points: None,
            dropped: false,
            slots,
            kind: CourseKind::Weekly,
        },
        _ => unreachable!(),
    }
}

fn task(id: &str, due: Option<Timestamp>, planned: Option<Timestamp>, minutes: u16) -> OpKind {
    OpKind::TaskSet {
        task: TaskId::new(id),
        title: format!("Task {id}"),
        due,
        planned,
        minutes: Some(minutes),
        concept: None,
        source: None,
        repeat: None,
    }
}

fn calendar(allowed: bool) -> OpKind {
    signal(Signal::Calendar, allowed)
}

fn signal(signal: Signal, allowed: bool) -> OpKind {
    OpKind::SignalAllowed { signal, allowed }
}

/// The days this week's sessions are planned on, Monday as 0.
fn planned(week: &Week, when: Now, phone: &Phone) -> Vec<usize> {
    let today = week.session.life_today(when, IST, phone);
    let exercise = today.exercise.expect("a plan");
    exercise
        .days
        .iter()
        .filter(|d| d.state == brain_core::life::DayState::Planned)
        .map(|d| d.weekday)
        .collect()
}

fn session_start(week: &Week, when: Now, phone: &Phone) -> Option<u16> {
    week.session.life_today(when, IST, phone).exercise.and_then(|e| e.today).map(|s| s.start)
}

// ---------------------------------------------------------------------------
// The fold

#[test]
fn the_fold_is_the_same_when_the_log_is_rebuilt_twice() {
    let week = Week::new()
        .on(at(MONDAY - 7, 9, 0), plan(3, 45, (17, 0), (21, 30), true))
        .on(at(MONDAY - 7, 9, 1), course("c1", "Physics", vec![slot(Weekday::Mon, 9, 0, 60)]))
        .on(
            at(MONDAY - 6, 10, 5),
            OpKind::ClassMarked { course: CourseId::new("c1"), attended: true },
        )
        .on(
            at(MONDAY - 5, 10, 5),
            OpKind::ClassMarked { course: CourseId::new("c1"), attended: false },
        )
        .on(at(MONDAY - 4, 18, 0), OpKind::ExerciseLogged { minutes: 45 })
        .on(at(MONDAY - 3, 18, 0), OpKind::ExerciseSkipped)
        .on(at(MONDAY - 2, 18, 0), OpKind::LightDaySet { day: Some(Weekday::Sun) })
        .on(at(MONDAY - 1, 8, 0), task("t1", None, Some(at(MONDAY, 10, 0)), 30))
        .on(at(MONDAY - 1, 9, 0), task("t1", None, Some(at(MONDAY, 12, 0)), 30));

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
fn a_course_is_written_whole_and_keeps_its_record_through_an_edit() {
    let week = Week::new()
        .on(at(MONDAY, 8, 0), course("c1", "Physics", vec![slot(Weekday::Mon, 9, 0, 60)]))
        .on(
            at(MONDAY, 10, 5),
            OpKind::ClassMarked { course: CourseId::new("c1"), attended: true },
        )
        .on(
            at(MONDAY, 11, 0),
            course(
                "c1",
                "Physics I",
                vec![
                    slot(Weekday::Wed, 9, 0, 60),
                    slot(Weekday::Mon, 9, 0, 60),
                    slot(Weekday::Mon, 9, 0, 45),
                    slot(Weekday::Fri, 23, 30, 60),
                ],
            ),
        );
    let c = week.session.life().course(&CourseId::new("c1")).expect("course");
    assert_eq!(c.name, "Physics I");
    assert_eq!((c.attended, c.held), (1, 1), "an edit keeps the classes marked");
    // Sorted, one class per day and start, none running past midnight.
    assert_eq!(c.slots, vec![slot(Weekday::Mon, 9, 0, 45), slot(Weekday::Wed, 9, 0, 60)]);
}

#[test]
fn a_later_is_counted_from_the_planned_time_moving_later() {
    let week = Week::new()
        .on(at(MONDAY, 8, 0), task("t1", None, Some(at(MONDAY, 10, 0)), 30))
        .on(at(MONDAY, 9, 0), task("t1", None, Some(at(MONDAY, 15, 0)), 30))
        .on(at(MONDAY, 9, 5), task("t1", None, Some(at(MONDAY, 14, 0)), 30))
        .on(at(MONDAY, 9, 10), task("t1", None, Some(at(MONDAY + 1, 10, 0)), 30));
    let putting = week.session.life().putting(&TaskId::new("t1")).expect("tracked");
    assert_eq!(putting.laters, 2, "earlier is not a Later");
}

// ---------------------------------------------------------------------------
// Placing the week's exercise (ADR-0145), one rule a test

#[test]
fn a_weekly_target_is_spread_out_and_never_two_in_a_day() {
    let week = Week::new().on(at(MONDAY, 7, 0), plan(3, 45, (17, 0), (21, 30), false));
    let days = planned(&week, now(MONDAY, 8, 0), &Phone::default());
    assert_eq!(days, vec![0, 2, 4]);
}

#[test]
fn hard_sessions_keep_a_day_between_them() {
    let week = Week::new().on(at(MONDAY, 7, 0), plan(4, 60, (17, 0), (21, 30), true));
    let days = planned(&week, now(MONDAY, 8, 0), &Phone::default());
    assert_eq!(days, vec![0, 2, 4, 6]);
    assert!(days.windows(2).all(|w| w[1] - w[0] >= 2));
}

#[test]
fn a_hard_session_ends_an_hour_before_quiet_hours() {
    let fits = Week::new().on(at(MONDAY, 7, 0), plan(1, 60, (21, 0), (23, 30), true));
    let start = session_start(&fits, now(MONDAY, 8, 0), &Phone::default()).expect("today");
    assert_eq!(start, 21 * 60);
    assert!(start + 60 <= 22 * 60, "ends by ten, an hour before quiet hours");

    let too_late = Week::new().on(at(MONDAY, 7, 0), plan(1, 90, (21, 0), (23, 30), true));
    let week = too_late.session.life_today(now(MONDAY, 8, 0), IST, &Phone::default());
    let exercise = week.exercise.expect("a plan");
    assert!(exercise.today.is_none());
    assert!(exercise.said.contains("This week fits 0 of 1"), "{}", exercise.said);
}

#[test]
fn a_skipped_session_moves_to_the_next_day_that_fits_and_nothing_is_owed() {
    let week = Week::new()
        .on(at(MONDAY, 7, 0), plan(2, 45, (17, 0), (21, 30), false))
        .on(at(MONDAY, 9, 0), OpKind::ExerciseSkipped);
    let days = planned(&week, now(MONDAY, 9, 5), &Phone::default());
    assert_eq!(days, vec![1, 3]);
    let said = week.session.life_today(now(MONDAY, 9, 5), IST, &Phone::default());
    assert_eq!(said.exercise.expect("plan").said, "Moved to Tue at 5:00 pm. Nothing is owed.");
}

#[test]
fn a_missed_day_is_never_made_up_twice_over() {
    // Wednesday, nothing done since Monday: the rest of the week gets what
    // fits with its spacing, and says so - no double sessions.
    let week = Week::new().on(at(MONDAY - 7, 7, 0), plan(4, 45, (17, 0), (21, 30), true));
    let days = planned(&week, now(MONDAY + 2, 8, 0), &Phone::default());
    assert_eq!(days, vec![2, 4, 6]);
    let said = week.session.life_today(now(MONDAY + 2, 8, 0), IST, &Phone::default());
    assert!(said.exercise.expect("plan").said.contains("This week fits 3 of 4"));
}

#[test]
fn after_a_short_night_a_walk_is_offered_instead_of_a_hard_session() {
    let week = Week::new()
        .on(at(MONDAY, 6, 59), signal(Signal::Sleep, true))
        .on(at(MONDAY, 7, 0), plan(3, 60, (17, 0), (21, 30), true));
    let phone = Phone {
        nights: vec![Night { woke: at(MONDAY, 6, 30), minutes: 4 * 60 }],
        ..Phone::default()
    };
    let today = week.session.life_today(now(MONDAY, 8, 0), IST, &phone);
    let session = today.exercise.expect("plan").today.expect("today");
    assert!(session.walk_instead);
}

#[test]
fn a_short_night_is_not_read_without_the_sleep_grant() {
    // ADR-0174: the same night, sent by the phone, changes nothing until the
    // reader turns sleep on.
    let week = Week::new().on(at(MONDAY, 7, 0), plan(3, 60, (17, 0), (21, 30), true));
    let phone = Phone {
        nights: vec![Night { woke: at(MONDAY, 6, 30), minutes: 4 * 60 }],
        ..Phone::default()
    };
    let today = week.session.life_today(now(MONDAY, 8, 0), IST, &phone);
    let session = today.exercise.expect("plan").today.expect("today");
    assert!(!session.walk_instead);
    assert!(week.session.slept(&phone.nights).is_empty());
}

fn workout(day: i64, hour: i64, minutes: u32, kind: Option<ExerciseKind>) -> Workout {
    Workout { ended: at(day, hour, 0), minutes, kind }
}

#[test]
fn a_gym_workout_from_the_watch_counts_as_that_days_session() {
    let week = Week::new()
        .on(at(MONDAY - 1, 9, 0), signal(Signal::Workouts, true))
        .on(at(MONDAY - 1, 9, 1), plan(3, 60, (17, 0), (21, 30), false));
    // Monday evening at the gym, recorded by the watch: 50 minutes.
    let phone = Phone {
        workouts: vec![workout(MONDAY, 18, 50, Some(ExerciseKind::Gym))],
        ..Phone::default()
    };
    let exercise =
        week.session.life_today(now(MONDAY, 21, 0), IST, &phone).exercise.expect("a plan");
    assert_eq!(exercise.done, 1);
    assert_eq!(exercise.days[0].state, brain_core::life::DayState::Done);
}

#[test]
fn a_walk_or_a_short_workout_never_ticks_a_gym_plan() {
    let week = Week::new()
        .on(at(MONDAY - 1, 9, 0), signal(Signal::Workouts, true))
        .on(at(MONDAY - 1, 9, 1), plan(3, 60, (17, 0), (21, 30), false));
    // A walk to class the watch recorded on its own, and ten minutes of
    // weights: neither is a session of an hour at the gym.
    let phone = Phone {
        workouts: vec![
            workout(MONDAY, 9, 40, Some(ExerciseKind::Walk)),
            workout(MONDAY, 18, 10, Some(ExerciseKind::Gym)),
        ],
        ..Phone::default()
    };
    let exercise =
        week.session.life_today(now(MONDAY, 21, 0), IST, &phone).exercise.expect("a plan");
    assert_eq!(exercise.done, 0);
}

#[test]
fn workouts_are_not_read_without_their_grant() {
    let week = Week::new().on(at(MONDAY - 1, 9, 1), plan(3, 60, (17, 0), (21, 30), false));
    let phone = Phone {
        workouts: vec![workout(MONDAY, 18, 50, Some(ExerciseKind::Gym))],
        ..Phone::default()
    };
    let exercise =
        week.session.life_today(now(MONDAY, 21, 0), IST, &phone).exercise.expect("a plan");
    assert_eq!(exercise.done, 0);
}

#[test]
fn near_an_exam_the_week_keeps_two_short_sessions() {
    let week = Week::new().on(at(MONDAY, 7, 0), plan(5, 75, (17, 0), (21, 30), false)).on(
        at(MONDAY, 7, 1),
        OpKind::GoalSet { exam: ExamId::new("cat"), target: at(MONDAY + 10, 9, 0) },
    );
    let exercise = week
        .session
        .life_today(now(MONDAY, 8, 0), IST, &Phone::default())
        .exercise
        .expect("plan");
    assert_eq!((exercise.target, exercise.minutes), (2, 30));
    assert!(exercise.said.contains("Exams are close"));
}

#[test]
fn the_readers_own_best_time_is_used_after_three_sessions() {
    // Last week, sessions that began at 7:00, 7:15 and 7:30.
    let week = Week::new()
        .on(at(MONDAY - 8, 6, 0), plan(3, 45, (6, 0), (9, 0), false))
        .on(at(MONDAY - 7, 7, 45), OpKind::ExerciseLogged { minutes: 45 })
        .on(at(MONDAY - 5, 8, 0), OpKind::ExerciseLogged { minutes: 45 })
        .on(at(MONDAY - 3, 8, 15), OpKind::ExerciseLogged { minutes: 45 });
    let start = session_start(&week, now(MONDAY, 5, 0), &Phone::default());
    assert_eq!(start, Some(7 * 60 + 15));
}

#[test]
fn a_light_day_holds_no_hard_session() {
    let week = Week::new()
        .on(at(MONDAY, 7, 0), plan(2, 60, (17, 0), (21, 30), true))
        .on(at(MONDAY, 7, 1), OpKind::LightDaySet { day: Some(Weekday::Mon) });
    let days = planned(&week, now(MONDAY, 8, 0), &Phone::default());
    assert!(!days.contains(&0));
}

// ---------------------------------------------------------------------------
// The timetable and the calendar shape the week (ADR-0146)

#[test]
fn a_class_pushes_the_session_to_after_it() {
    let week = Week::new()
        .on(at(MONDAY, 7, 0), plan(2, 60, (17, 0), (21, 30), false))
        .on(at(MONDAY, 7, 1), course("c1", "Lab", vec![slot(Weekday::Mon, 17, 0, 90)]));
    assert_eq!(session_start(&week, now(MONDAY, 8, 0), &Phone::default()), Some(18 * 60 + 30));
}

#[test]
fn busy_times_count_only_with_the_readers_yes() {
    let phone = Phone {
        busy: vec![BusyTime::untitled(at(MONDAY, 17, 0), at(MONDAY, 19, 0))],
        ..Phone::default()
    };
    let week = Week::new().on(at(MONDAY, 7, 0), plan(2, 60, (17, 0), (21, 30), false));
    assert_eq!(
        session_start(&week, now(MONDAY, 8, 0), &phone),
        Some(17 * 60),
        "not allowed: ignored"
    );

    let week = week.on(at(MONDAY, 7, 5), calendar(true));
    assert_eq!(session_start(&week, now(MONDAY, 8, 0), &phone), Some(19 * 60));

    let week = week.on(at(MONDAY, 7, 10), calendar(false));
    assert_eq!(session_start(&week, now(MONDAY, 8, 0), &phone), Some(17 * 60), "withdrawn");
}

#[test]
fn the_day_is_built_around_classes_and_busy_times() {
    let week = Week::new()
        .on(at(MONDAY, 7, 0), course("c1", "Physics", vec![slot(Weekday::Mon, 9, 0, 60)]))
        .on(at(MONDAY, 7, 1), task("t1", Some(at(MONDAY, 20, 0)), None, 60))
        .on(at(MONDAY, 7, 2), calendar(true));
    let phone = Phone {
        busy: vec![BusyTime::untitled(at(MONDAY, 10, 0), at(MONDAY, 10, 30))],
        ..Phone::default()
    };
    let plan = week.session.day_with(now(MONDAY, 8, 30), IST, &phone);

    let class = plan.blocks.iter().find(|b| b.kind == BlockKind::Class).expect("class");
    assert_eq!((class.starts, class.title.as_str()), (at(MONDAY, 9, 0), "Physics"));
    let busy = plan.blocks.iter().find(|b| b.kind == BlockKind::Busy).expect("busy");
    assert_eq!((busy.starts, busy.title.as_str()), (at(MONDAY, 10, 0), "Busy"));
    let work = plan.blocks.iter().find(|b| b.kind == BlockKind::Task).expect("task");
    // An hour from 8:30 runs into the class; after the class runs into the
    // busy half hour; so it goes after both.
    assert_eq!(work.starts, at(MONDAY, 10, 30));
    // Neither a class nor a busy time is work the day was sized for.
    let said = plan.said.unwrap_or_default();
    assert!(!said.contains("3 things") && !said.contains("2 things"), "{said}");
}

#[test]
fn the_week_asks_to_hear_about_the_session_and_each_class() {
    let week = Week::new()
        .on(at(MONDAY, 7, 0), plan(2, 45, (17, 0), (21, 30), false))
        .on(at(MONDAY, 7, 1), course("c1", "Physics", vec![slot(Weekday::Mon, 9, 0, 60)]));
    let plan = week.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());

    let class = plan.nudges.iter().find(|n| n.kind == NudgeKind::Class).expect("class nudge");
    assert_eq!(class.at, at(MONDAY, 10, 5));
    assert_eq!(class.course, Some(CourseId::new("c1")));
    let gym =
        plan.nudges.iter().find(|n| n.kind == NudgeKind::Exercise).expect("session nudge");
    assert_eq!(gym.at, at(MONDAY, 16, 50));
    assert_eq!(gym.minutes, Some(45));

    // Once the class is over and its nudge past, it is not set again.
    let later = week.session.day_with(now(MONDAY, 10, 30), IST, &Phone::default());
    assert!(later.nudges.iter().all(|n| n.kind != NudgeKind::Class));
}

/// Physics on Monday at 9, with `attended` of `held` classes marked over
/// the weeks before.
fn physics_marked(attended: u32, held: u32) -> Week {
    let mut week = Week::new()
        .on(at(MONDAY - 30, 9, 0), course("c1", "Physics", vec![slot(Weekday::Mon, 9, 0, 60)]));
    for i in 0..held {
        week = week.on(
            at(MONDAY - 28 + i64::from(i), 10, 5),
            OpKind::ClassMarked { course: CourseId::new("c1"), attended: i < attended },
        );
    }
    week
}

/// The line set before a class, if there is one: a class nudge with no
/// course (ADR-0210).
fn before_class(plan: &brain_core::day::Plan) -> Option<&brain_core::day::Nudge> {
    plan.nudges.iter().find(|n| n.kind == NudgeKind::Class && n.course.is_none())
}

// The line before a class (ADR-0210)

#[test]
fn a_class_with_nothing_to_say_gets_no_line_before_it() {
    // 10 of 10 at a 75% rule: three to spare, no exam, no revision.
    let week = physics_marked(10, 10);
    let plan = week.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert!(before_class(&plan).is_none(), "{:?}", plan.nudges);
    // The question after it is still asked.
    let after: Vec<_> = plan.nudges.iter().filter(|n| n.kind == NudgeKind::Class).collect();
    assert_eq!(after.len(), 1);
    assert_eq!(after[0].course, Some(CourseId::new("c1")));
}

#[test]
fn attendance_under_the_line_is_said_ten_minutes_before_the_class() {
    // 2 of 4 is 50%; four in a row bring it back to 75%.
    let week = physics_marked(2, 4);
    let plan = week.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    let line = before_class(&plan).expect("a line before the class");
    assert_eq!(line.at, at(MONDAY, 8, 50));
    assert_eq!(line.title, "Physics at 9:00 am");
    assert_eq!(line.said, "Attendance 50%, under 75%: attend the next 4 to get back over.");
    // Nothing to mark before a class, so nothing for a button to mark.
    assert_eq!((line.course.as_ref(), line.minutes, line.task.as_ref()), (None, None, None));
    assert!(!line.exact);
}

#[test]
fn a_class_one_miss_from_the_line_says_so_and_one_to_spare_says_that() {
    // 3 of 4 is 75%, right on the line.
    let on = physics_marked(3, 4);
    let plan = on.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert_eq!(
        before_class(&plan).expect("on the line").said,
        "Attendance 75%: miss this one and you drop under 75%."
    );
    // 4 of 5 is 80%, over the line, yet 4 of 6 would be under it.
    let over = physics_marked(4, 5);
    let plan = over.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert_eq!(
        before_class(&plan).expect("one miss from under").said,
        "Attendance 80%: miss this one and you drop under 75%."
    );
    // 7 of 8 is 87%: 7 of 9 holds, 7 of 10 does not, so one to spare.
    let spare = physics_marked(7, 8);
    let plan = spare.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert_eq!(
        before_class(&plan).expect("one to spare").said,
        "Attendance 87%: you can miss 1 more class."
    );
    // 2 of 3 is 66%: this class alone brings it back (3 of 4 is 75%).
    let one = physics_marked(2, 3);
    let plan = one.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert_eq!(
        before_class(&plan).expect("one to recover").said,
        "Attendance 66%, under 75%: this one gets you back over."
    );
    // 3 of 5 is 60%: one class does not bring it back, and it says how many do.
    let under = physics_marked(3, 5);
    let plan = under.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert_eq!(
        before_class(&plan).expect("under").said,
        "Attendance 60%, under 75%: attend the next 3 to get back over."
    );
}

#[test]
fn an_exam_inside_the_revision_window_is_named_with_todays_revision() {
    let week = physics_marked(10, 10).on(
        at(MONDAY - 1, 20, 0),
        OpKind::CourseExamSet { course: CourseId::new("c1"), at: Some(at(MONDAY + 5, 10, 0)) },
    );
    // At 8, the revision fits before the class, so it is not news by 8:50.
    let early = week.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    let revise = early.blocks.iter().find(|b| b.kind == BlockKind::Revise).expect("revision");
    assert_eq!(revise.starts, at(MONDAY, 8, 0));
    assert_eq!(before_class(&early).expect("a line").said, "Exam in 5 days.");
    // At 8:40 it no longer fits, goes after the class, and the line says when.
    let late = week.session.day_with(now(MONDAY, 8, 40), IST, &Phone::default());
    let revise = late.blocks.iter().find(|b| b.kind == BlockKind::Revise).expect("revision");
    assert_eq!(revise.starts, at(MONDAY, 10, 0));
    assert_eq!(
        before_class(&late).expect("a line").said,
        "Exam in 5 days. Revision at 10:00 am today."
    );
}

#[test]
fn an_exam_today_or_tomorrow_is_said_in_those_words() {
    let exam_at = |at| OpKind::CourseExamSet { course: CourseId::new("c1"), at: Some(at) };
    let today = physics_marked(10, 10).on(at(MONDAY - 1, 20, 0), exam_at(at(MONDAY, 14, 0)));
    let plan = today.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert_eq!(before_class(&plan).expect("a line").said, "Exam today.");
    let tomorrow =
        physics_marked(10, 10).on(at(MONDAY - 1, 20, 0), exam_at(at(MONDAY + 1, 10, 0)));
    let plan = tomorrow.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert_eq!(before_class(&plan).expect("a line").said, "Exam tomorrow.");
}

#[test]
fn an_exam_past_the_revision_window_is_left_for_later() {
    // Three weeks out is past a 3-credit course's two-week window.
    let week = physics_marked(10, 10).on(
        at(MONDAY - 1, 20, 0),
        OpKind::CourseExamSet { course: CourseId::new("c1"), at: Some(at(MONDAY + 21, 10, 0)) },
    );
    let plan = week.session.day_with(now(MONDAY, 8, 0), IST, &Phone::default());
    assert!(before_class(&plan).is_none(), "{:?}", plan.nudges);
}

#[test]
fn the_line_before_a_class_is_not_set_once_its_time_has_passed() {
    let week = physics_marked(2, 4);
    let plan = week.session.day_with(now(MONDAY, 8, 55), IST, &Phone::default());
    assert!(before_class(&plan).is_none(), "{:?}", plan.nudges);
    // The question after it is still to come.
    assert!(plan.nudges.iter().any(|n| n.course == Some(CourseId::new("c1"))));
}

#[test]
fn no_line_is_set_before_a_class_in_quiet_hours() {
    // A class at 11:30 at night: after the default 11 pm quiet hour.
    let mut week = Week::new().on(
        at(MONDAY - 30, 9, 0),
        course("c1", "Physics", vec![slot(Weekday::Mon, 23, 30, 60)]),
    );
    for i in 0..4 {
        week = week.on(
            at(MONDAY - 28 + i, 10, 5),
            OpKind::ClassMarked { course: CourseId::new("c1"), attended: i < 2 },
        );
    }
    let plan = week.session.day_with(now(MONDAY, 20, 0), IST, &Phone::default());
    assert!(before_class(&plan).is_none(), "{:?}", plan.nudges);
}

#[test]
fn something_done_every_week_is_planned_around_and_never_asked_about() {
    let week = Week::new()
        .on(
            at(MONDAY, 7, 0),
            every_week("w1", "Team standup", vec![slot(Weekday::Mon, 10, 0, 15)]),
        )
        .on(at(MONDAY, 7, 1), task("t1", Some(at(MONDAY, 20, 0)), None, 60));
    let plan = week.session.day_with(now(MONDAY, 9, 30), IST, &Phone::default());
    let standup = plan.blocks.iter().find(|b| b.title == "Team standup").expect("placed");
    assert_eq!(standup.why, "Every week, from your timetable");
    let work = plan.blocks.iter().find(|b| b.kind == BlockKind::Task).expect("task");
    assert_eq!(work.starts, at(MONDAY, 10, 15), "the hour does not run over the standup");
    assert!(plan.nudges.iter().all(|n| n.kind != NudgeKind::Class), "nothing to mark");

    let life = week.session.life_today(now(MONDAY, 9, 30), IST, &Phone::default());
    let standing = &life.courses[0];
    assert_eq!(
        (standing.percent, standing.safe_misses, standing.to_recover),
        (None, None, None)
    );
}

// ---------------------------------------------------------------------------
// What moved (M35) and the widget (M46)

#[test]
fn the_part_of_the_day_turns_at_noon_and_at_five() {
    let part = |h, m| brain_core::day::moment(now(MONDAY, h, m), IST).1;
    assert_eq!((part(11, 59), part(12, 0), part(16, 59), part(17, 0)), (0, 1, 1, 2));
    assert_eq!(brain_core::day::moment(now(MONDAY, 0, 1), IST).0, MONDAY);
}

#[test]
fn what_moved_names_the_time_the_reader_changed_and_what_it_pushed() {
    let week = Week::new()
        .on(at(MONDAY, 7, 0), task("a", None, Some(at(MONDAY, 8, 30)), 60))
        .on(at(MONDAY, 7, 1), task("b", Some(at(MONDAY, 20, 0)), None, 60));
    let phone = Phone::default();
    let (said, shown) = week.session.moved(&[], now(MONDAY, 8, 0), IST, &phone);
    assert_eq!(said, None, "nothing to compare against yet");

    // Nothing moved: nothing said, even as time passes.
    let (said, _) = week.session.moved(&shown, now(MONDAY, 8, 1), IST, &phone);
    assert_eq!(said, None);

    // Twenty minutes earlier pushes the other task twenty minutes: under the
    // half hour worth saying, so only the reader's own change is named.
    let nudged = Week::new()
        .on(at(MONDAY, 7, 0), task("a", None, Some(at(MONDAY, 8, 30)), 60))
        .on(at(MONDAY, 7, 1), task("b", Some(at(MONDAY, 20, 0)), None, 60))
        .on(at(MONDAY, 8, 2), task("a", None, Some(at(MONDAY, 8, 10)), 60));
    let (said, _) = nudged.session.moved(&shown, now(MONDAY, 8, 3), IST, &phone);
    assert_eq!(
        said.as_deref(),
        Some("Task a moved to 8:10 am. The rest of the day fits around it.")
    );

    // Moved to ten: the other task now fits first, an hour and a half sooner.
    let week = week.on(at(MONDAY, 8, 2), task("a", None, Some(at(MONDAY, 10, 0)), 60));
    let (said, _) = week.session.moved(&shown, now(MONDAY, 8, 3), IST, &phone);
    assert_eq!(said.as_deref(), Some("Task a moved to 10:00 am, so Task b goes to 8:05 am."));
}

#[test]
fn the_calendar_widget_shows_today_from_now_and_the_week_ahead() {
    let week = Week::new()
        .on(
            at(MONDAY, 7, 0),
            course(
                "c1",
                "Physics",
                vec![slot(Weekday::Mon, 9, 0, 60), slot(Weekday::Mon, 14, 0, 60)],
            ),
        )
        .on(at(MONDAY, 7, 1), task("essay", Some(at(MONDAY + 3, 23, 59)), None, 30));
    let c = week.session.calendar(now(MONDAY, 10, 30), IST, &Phone::default());
    assert_eq!(c.date, "Monday 2 November");
    let titles: Vec<&str> = c.today.iter().map(|r| r.title.as_str()).collect();
    assert!(titles.contains(&"Physics"), "{titles:?}");
    assert!(c.today.iter().all(|r| r.ends > at(MONDAY, 10, 30)), "the 9:00 class is over");
    assert_eq!(c.ahead.len(), 1);
    assert_eq!((c.ahead[0].when.as_str(), c.ahead[0].title.as_str()), ("Thu 5", "Task essay"));
}

/// ADR-0189: a time set on Monday for Wednesday is in Monday's list for the
/// phone, through everything the session adds and limits - even with Ward
/// told to stay quiet, since the reader asked for that time themselves.
#[test]
fn a_reminder_set_for_wednesday_is_handed_to_the_phone_on_monday() {
    let wednesday_six = at(MONDAY + 2, 18, 0);
    let week =
        Week::new().on(at(MONDAY, 8, 0), task("call", None, Some(wednesday_six), 10)).on(
            at(MONDAY, 8, 1),
            OpKind::ButlerSet {
                name: "Ward".to_owned(),
                speaks: false,
                morning: None,
                evening: None,
            },
        );
    let plan = week.session.day_with(now(MONDAY, 9, 0), IST, &Phone::default());
    let rings: Vec<_> =
        plan.nudges.iter().filter(|n| n.task == Some(TaskId::new("call"))).collect();
    assert_eq!(rings.len(), 1, "{:?}", plan.nudges);
    assert_eq!(rings[0].at, wednesday_six);
    assert_eq!(rings[0].kind, NudgeKind::Task);
    assert!(rings[0].exact);
}
