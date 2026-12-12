//! Edit Today (ADR-0195): which setup is in force, and the sections the
//! day carries in the reader's order.
//!
//! Through the public session, as a surface would: ops in, `Plan.sections`
//! out. The section builders themselves are tested beside them, in
//! `today.rs`; this proves the session wires the reader's choice, what fills
//! their days and the plan together.

use brain_core::ids::{CourseId, OpId, SkillId, TaskId};
use brain_core::op::{Band, CourseKind, Days, OpKind, PendingOp, Setup, SpendKind};
use brain_core::projection::{default_tiles, preset};
use brain_core::session::{Phone, Session};
use brain_core::time::{Now, Timestamp};
use brain_core::today::Look;

/// India: a half-hour offset is where local-day arithmetic goes wrong.
const IST: i16 = 330;
const DAY: i64 = 86_400_000;
const MINUTE: i64 = 60_000;

/// Monday 7 December 2026, as days since the epoch.
const MONDAY: i64 = 20_794;

fn at(day: i64, hour: i64, minute: i64) -> Timestamp {
    Timestamp::from_millis(day * DAY + (hour * 60 + minute) * MINUTE - i64::from(IST) * MINUTE)
}

struct Reader {
    session: Session,
    next: u64,
}

impl Reader {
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

    fn said(self, days: Days) -> Self {
        self.on(at(MONDAY, 8, 0), OpKind::DaysSaid { days })
    }

    fn chose(self, setup: Setup, bands: &[Band]) -> Self {
        self.chose_looks(setup, bands, &default_tiles(bands))
    }

    fn chose_looks(self, setup: Setup, bands: &[Band], tiles: &[Band]) -> Self {
        self.on(
            at(MONDAY, 8, 1),
            OpKind::TodayComposed {
                bands: bands.to_vec(),
                setup: Some(setup),
                tiles: tiles.to_vec(),
            },
        )
    }

    /// The sections Today draws at ten in the morning, with their looks.
    fn looks(&self) -> Vec<(Band, Look)> {
        self.session
            .day_with(Now::at(at(MONDAY, 10, 0)), IST, &Phone::default())
            .sections
            .into_iter()
            .map(|s| (s.band, s.look))
            .collect()
    }

    /// The sections Today draws at ten in the morning, by band.
    fn sections(&self) -> Vec<Band> {
        self.session
            .day_with(Now::at(at(MONDAY, 10, 0)), IST, &Phone::default())
            .sections
            .into_iter()
            .map(|s| s.band)
            .collect()
    }
}

fn due_friday(reader: Reader) -> Reader {
    reader.on(
        at(MONDAY, 8, 2),
        OpKind::TaskSet {
            task: TaskId::new("t-report"),
            title: "DBMS report".to_owned(),
            due: Some(at(MONDAY + 4, 17, 0)),
            planned: None,
            minutes: None,
            concept: None,
            source: None,
            repeat: None,
        },
    )
}

#[test]
fn a_reader_who_never_chose_and_never_said_has_the_today_of_seven_december() {
    let reader = Reader::new();
    let force = reader.session.today_in_force();
    assert_eq!(force.setup, Setup::JustTheDay);
    assert_eq!(force.bands, preset(Setup::JustTheDay));
    assert!(reader.sections().is_empty(), "nothing due and nobody to answer: no section");

    let reader = due_friday(reader);
    assert_eq!(reader.sections(), vec![Band::DueSoon]);
}

#[test]
fn a_student_who_never_chose_starts_from_student() {
    let reader = due_friday(Reader::new().said(Days::Studying));
    assert_eq!(reader.session.today_in_force().setup, Setup::Student);
    // Due soon, then Timetable and Money saying how to start; nobody to get
    // back to and no cards, so those two are left out.
    assert_eq!(reader.sections(), vec![Band::DueSoon, Band::Timetable, Band::Money]);
}

#[test]
fn the_readers_own_order_is_the_order_today_draws() {
    let reader = due_friday(Reader::new().said(Days::Working))
        .chose(Setup::Work, &[Band::Money, Band::Goals, Band::DueSoon, Band::GetBackTo]);
    let force = reader.session.today_in_force();
    assert!(force.chosen && force.changed);
    assert_eq!(reader.sections(), vec![Band::Money, Band::Goals, Band::DueSoon]);
}

#[test]
fn money_stops_saying_how_to_start_once_anything_was_spent() {
    // As rows: the reader made Money a list.
    let reader = Reader::new().chose_looks(Setup::Work, &[Band::Money], &[]);
    let starter = reader.session.day_with(Now::at(at(MONDAY, 10, 0)), IST, &Phone::default());
    assert_eq!(starter.sections[0].lines[0].title, "Nothing spent yet");

    // Spent on Sunday: a history, and nothing today, so Money as rows is
    // left out.
    let sunday = reader.on(
        at(MONDAY - 1, 13, 0),
        OpKind::Spent {
            minor: 12_000,
            currency: "INR".to_owned(),
            on: "lunch".to_owned(),
            kind: SpendKind::Food,
        },
    );
    assert!(sunday.sections().is_empty());

    let today = sunday.on(
        at(MONDAY, 9, 30),
        OpKind::Spent {
            minor: 24_000,
            currency: "INR".to_owned(),
            on: "books".to_owned(),
            kind: SpendKind::Study,
        },
    );
    let plan = today.session.day_with(Now::at(at(MONDAY, 10, 0)), IST, &Phone::default());
    assert_eq!(plan.sections[0].lines[0].title, "₹240 spent today");
}

#[test]
fn a_money_tile_stays_on_a_day_with_nothing_spent_and_keeps_its_plus() {
    // The default look: a tile. A quiet day after a spend is exactly when
    // the reader wants the plus.
    let sunday = Reader::new().chose(Setup::Work, &[Band::Money]).on(
        at(MONDAY - 1, 13, 0),
        OpKind::Spent {
            minor: 12_000,
            currency: "INR".to_owned(),
            on: "lunch".to_owned(),
            kind: SpendKind::Food,
        },
    );
    let plan = sunday.session.day_with(Now::at(at(MONDAY, 10, 0)), IST, &Phone::default());
    let money = &plan.sections[0];
    assert_eq!((money.band, money.look), (Band::Money, Look::Tile));
    assert!(money.lines.is_empty(), "nothing to say as rows");
    assert_eq!(money.tile.figure, "₹0");
    assert_eq!(money.tile.line.as_deref(), Some("Nothing spent yet"));
    assert!(money.tile.button.is_some_and(|b| b.plus));
}

#[test]
fn timetable_says_how_to_start_when_the_only_course_is_not_a_class() {
    let reader = Reader::new().chose(Setup::Student, &[Band::Timetable]).on(
        at(MONDAY, 8, 5),
        OpKind::CourseSet {
            course: CourseId::new("gym"),
            name: "Gym".to_owned(),
            credits: 0,
            min_attendance: 0,
            target: None,
            points: None,
            dropped: false,
            slots: Vec::new(),
            kind: CourseKind::Weekly,
        },
    );
    let plan = reader.session.day_with(Now::at(at(MONDAY, 10, 0)), IST, &Phone::default());
    assert_eq!(plan.sections.len(), 1, "never a switch that draws nothing");
    assert_eq!(plan.sections[0].lines[0].title, "Add your timetable");
    assert_eq!(plan.sections[0].tile.figure, "Add your timetable");
}

#[test]
fn the_practice_dots_are_the_seven_days_to_today_for_the_skill_named() {
    let skill = |id: &str, name: &str| OpKind::SkillSet {
        skill: SkillId::new(id),
        name: name.to_owned(),
        target_hours: 100,
        per_week: 3,
        minutes: 30,
        dropped: false,
    };
    let practised = |id: &str| OpKind::Practised {
        skill: SkillId::new(id),
        minutes: 30,
        focus: None,
        next: None,
        lesson: None,
    };
    // Guitar last Friday, last Sunday and today, a Wednesday; piano only
    // last Thursday, so guitar leads the week and names the tile.
    let reader = Reader::new()
        .chose(Setup::Learner, &[Band::Practice])
        .on(at(MONDAY - 7, 8, 0), skill("guitar", "Guitar"))
        .on(at(MONDAY - 7, 8, 1), skill("piano", "Piano"))
        .on(at(MONDAY - 4, 18, 0), practised("piano"))
        .on(at(MONDAY - 3, 18, 0), practised("guitar"))
        .on(at(MONDAY - 1, 18, 0), practised("guitar"))
        .on(at(MONDAY + 2, 9, 0), practised("guitar"));
    let plan = reader.session.day_with(Now::at(at(MONDAY + 2, 10, 0)), IST, &Phone::default());
    let tile = &plan.sections[0].tile;
    assert_eq!(tile.line.as_deref(), Some("Guitar, this week"));
    // Thursday to Wednesday: piano's Thursday is not guitar's, and no day
    // after today is drawn.
    assert_eq!(tile.days, vec![false, true, false, true, false, false, true]);
}

#[test]
fn an_op_from_the_old_today_changes_nothing_on_the_new_one() {
    let reader = Reader::new().said(Days::Working).on(
        at(MONDAY, 8, 1),
        OpKind::TodayComposed {
            bands: vec![Band::Waiting, Band::Curiosity],
            setup: None,
            tiles: Vec::new(),
        },
    );
    let force = reader.session.today_in_force();
    assert_eq!(force.setup, Setup::Work);
    assert!(!force.chosen, "the old switch is not a choice on the new Today");
}

#[test]
fn switching_every_section_off_leaves_the_timeline_alone() {
    let reader = due_friday(Reader::new()).chose(Setup::JustTheDay, &[]);
    assert!(reader.sections().is_empty());
    let plan = reader.session.day_with(Now::at(at(MONDAY, 10, 0)), IST, &Phone::default());
    assert_eq!(plan.due_soon.len(), 1, "the rows stay on the plan; only the section is off");
}

#[test]
fn an_op_written_before_schema_39_reads_and_writes_exactly_as_it_did() {
    // ADR-0195: the setup is left out when absent, so an old op re-encodes
    // byte for byte - a sync that re-wrote it would change its hash.
    let stored = r#"{"op":"today_composed","bands":["waiting","notes","next"]}"#;
    let kind: OpKind = serde_json::from_str(stored).expect("an old op still decodes");
    assert_eq!(
        kind,
        OpKind::TodayComposed {
            bands: vec![Band::Waiting, Band::Notes, Band::Next],
            setup: None,
            tiles: Vec::new()
        }
    );
    assert_eq!(serde_json::to_string(&kind).expect("encodes"), stored);

    let new = OpKind::TodayComposed {
        bands: vec![Band::GetBackTo],
        setup: Some(Setup::Work),
        tiles: Vec::new(),
    };
    assert_eq!(
        serde_json::to_string(&new).expect("encodes"),
        r#"{"op":"today_composed","bands":["get_back_to"],"setup":"work"}"#
    );
    let tiled = OpKind::TodayComposed {
        bands: vec![Band::Money, Band::GetBackTo],
        setup: Some(Setup::Work),
        tiles: vec![Band::Money],
    };
    let encoded = serde_json::to_string(&tiled).expect("encodes");
    assert_eq!(
        encoded,
        r#"{"op":"today_composed","bands":["money","get_back_to"],"setup":"work","tiles":["money"]}"#
    );
    assert_eq!(serde_json::from_str::<OpKind>(&encoded).expect("decodes"), tiled);
}

#[test]
fn a_student_who_never_chose_sees_one_number_as_a_tile_and_a_list_as_rows() {
    // q-in-app-tiles: Timetable and Money say how to start, as tiles; Due
    // soon is a list to tick, so it stays rows.
    let reader = due_friday(Reader::new().said(Days::Studying));
    assert_eq!(
        reader.looks(),
        vec![
            (Band::DueSoon, Look::Rows),
            (Band::Timetable, Look::Tile),
            (Band::Money, Look::Tile)
        ]
    );
}

#[test]
fn the_reader_turns_any_section_either_way() {
    let reader = due_friday(Reader::new()).chose_looks(
        Setup::Work,
        &[Band::DueSoon, Band::Money],
        &[Band::DueSoon],
    );
    assert_eq!(reader.looks(), vec![(Band::DueSoon, Look::Tile), (Band::Money, Look::Rows)]);
    let plan = reader.session.day_with(Now::at(at(MONDAY, 10, 0)), IST, &Phone::default());
    let due = &plan.sections[0].tile;
    assert_eq!(due.figure, "DBMS report");
    assert!(reader.session.today_in_force().changed);
}
