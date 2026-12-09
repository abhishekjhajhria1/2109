//! Meetings with their names (ADR-0192): where a calendar event's title may
//! go, and every place it may not.
//!
//! A title is kept only while the reader allows the calendar **and** meeting
//! names, and then only on their own screen: Today's rows, the sentence for
//! now, and the answer to "am I free at 11?". It never reaches the log, the
//! connector's copy, the home-screen widget, a busy reply's window or a
//! nudge (I-87). Through the public session, as a surface would.

use brain_core::day::{BlockKind, BusyTime};
use brain_core::ids::OpId;
use brain_core::op::{Connector, OpKind, PendingOp, Signal};
use brain_core::session::{Phone, Session};
use brain_core::time::{Now, Timestamp};

/// India: a half-hour offset is where local-day arithmetic goes wrong.
const IST: i16 = 330;
const DAY: i64 = 86_400_000;
const MINUTE: i64 = 60_000;

/// Monday 2 November 2026, as days since the epoch.
const MONDAY: i64 = 20_759;

const TITLE: &str = "Design review";

fn at(hour: i64, minute: i64) -> Timestamp {
    Timestamp::from_millis(
        MONDAY * DAY + (hour * 60 + minute) * MINUTE - i64::from(IST) * MINUTE,
    )
}

fn now(hour: i64, minute: i64) -> Now {
    Now::at(at(hour, minute))
}

struct Day {
    session: Session,
    next: u64,
}

impl Day {
    fn new() -> Self {
        Self { session: Session::new(), next: 0 }
    }

    fn on(mut self, kind: OpKind) -> Self {
        self.next += 1;
        let when = Timestamp::from_millis(at(7, 0).as_millis() + self.next as i64 * MINUTE);
        self.session
            .record(PendingOp::new(OpId::new(format!("op-{}", self.next)), when, kind))
            .expect("records");
        self
    }

    fn allow(self, signal: Signal, allowed: bool) -> Self {
        self.on(OpKind::SignalAllowed { signal, allowed })
    }

    /// The Busy rows Today draws at nine, by title.
    fn busy_rows(&self, phone: &Phone) -> Vec<String> {
        self.session
            .day_with(now(9, 0), IST, phone)
            .blocks
            .into_iter()
            .filter(|b| b.kind == BlockKind::Busy)
            .map(|b| b.title)
            .collect()
    }
}

/// What the phone read: a named meeting at eleven, and one straight after.
fn phone() -> Phone {
    Phone {
        busy: vec![
            BusyTime { from: at(11, 0), to: at(11, 30), title: Some(TITLE.to_owned()) },
            BusyTime { from: at(11, 30), to: at(12, 0), title: Some("Standup".to_owned()) },
        ],
        ..Phone::default()
    }
}

fn both() -> Day {
    Day::new().allow(Signal::Calendar, true).allow(Signal::MeetingTitles, true)
}

#[test]
fn a_meeting_title_is_dropped_without_its_own_yes() {
    let day = Day::new().allow(Signal::Calendar, true);
    assert_eq!(day.busy_rows(&phone()), vec!["Busy"], "the calendar alone: busy, as before");

    let day = day.allow(Signal::MeetingTitles, true);
    assert_eq!(day.busy_rows(&phone()), vec![TITLE, "Standup"]);

    let day = day.allow(Signal::MeetingTitles, false);
    assert_eq!(day.busy_rows(&phone()), vec!["Busy"], "withdrawn");
}

#[test]
fn a_meeting_title_is_dropped_when_the_calendar_is_off() {
    let day = Day::new().allow(Signal::MeetingTitles, true);
    assert!(day.busy_rows(&phone()).is_empty(), "names mean nothing without the calendar");

    let day = both().allow(Signal::Calendar, false);
    assert!(day.busy_rows(&phone()).is_empty());
}

#[test]
fn a_hidden_character_in_a_title_never_reaches_the_screen() {
    let phone = Phone {
        busy: vec![BusyTime {
            from: at(11, 0),
            to: at(11, 30),
            title: Some("Pay\u{202E}fdp.exe\u{200B}\n".to_owned()),
        }],
        ..Phone::default()
    };
    assert_eq!(both().busy_rows(&phone), vec!["Payfdp.exe"]);
    // Nothing left once cleaned is a time with no name.
    let blank = Phone {
        busy: vec![BusyTime {
            from: at(11, 0),
            to: at(11, 30),
            title: Some("\u{200B} ".into()),
        }],
        ..Phone::default()
    };
    assert_eq!(both().busy_rows(&blank), vec!["Busy"]);
}

#[test]
fn now_and_asked_name_the_meeting_on_the_readers_own_screen() {
    let day = both();
    let plan = day.session.day_with(now(10, 55), IST, &phone());
    assert!(plan.said_from.iter().any(|(_, s)| s.starts_with(TITLE)), "{:?}", plan.said_from);
    let told =
        day.session.about("am I free at 11?", now(9, 0), IST, &phone()).expect("an answer");
    assert_eq!(told.said, "No. Design review runs until 11:30 am.");

    // Without names: as before.
    let day = Day::new().allow(Signal::Calendar, true);
    let told =
        day.session.about("am I free at 11?", now(9, 0), IST, &phone()).expect("an answer");
    assert_eq!(told.said, "No. Something in your calendar runs until 12:00 pm.");
}

#[test]
fn a_lent_day_is_the_same_with_meeting_titles_on_or_off() {
    let lend = |day: &Day| {
        brain_core::connect::day(&day.session, now(9, 0), IST, &phone()).expect("granted")
    };
    let grant = OpKind::ConnectorAllowed { connector: Connector::Day, granted: true };
    let on = both().on(grant.clone());
    let off = Day::new().allow(Signal::Calendar, true).on(grant);
    assert_eq!(lend(&on), lend(&off));
    let lent = format!("{:?}", lend(&on));
    assert!(lent.contains("Busy"), "the time is lent: {lent}");
    assert!(!lent.contains(TITLE) && !lent.contains("Standup"), "{lent}");
}

#[test]
fn the_calendar_widget_never_keeps_a_meeting_title() {
    let day = both();
    let widget = day.session.calendar(now(9, 0), IST, &phone());
    let off =
        Day::new().allow(Signal::Calendar, true).session.calendar(now(9, 0), IST, &phone());
    assert_eq!(widget, off);
    let kept = format!("{widget:?}");
    assert!(kept.contains("busy"), "the time is shown: {kept}");
    assert!(!kept.contains(TITLE) && !kept.contains("Standup"), "{kept}");
}

#[test]
fn the_reply_windows_are_the_same_with_meeting_titles_on_or_off() {
    let template = "Busy till {until}";
    let on = both().session.busy_replies(now(9, 0), IST, &phone(), template);
    let off = Day::new().allow(Signal::Calendar, true).session.busy_replies(
        now(9, 0),
        IST,
        &phone(),
        template,
    );
    assert_eq!(on, off);
    assert_eq!(on.windows.len(), 1, "two meetings back to back are one stretch");
    assert!(!format!("{on:?}").contains(TITLE));
}

#[test]
fn nudges_never_carry_a_meeting_title() {
    let plan = both().session.day_with(now(9, 0), IST, &phone());
    assert!(!format!("{:?}", plan.nudges).contains(TITLE));
}

#[test]
fn reading_the_day_writes_no_meeting_title_to_the_log() {
    let day = both().on(OpKind::ConnectorAllowed { connector: Connector::Day, granted: true });
    let before = day.session.log().iter().count();
    let phone = phone();
    let _ = day.session.day_with(now(9, 0), IST, &phone);
    let _ = day.session.week_ahead(now(9, 0), IST, &phone);
    let _ = day.session.calendar(now(9, 0), IST, &phone);
    let _ = day.session.busy_replies(now(9, 0), IST, &phone, "");
    let _ = day.session.about("am I free at 11?", now(9, 0), IST, &phone);
    let _ = brain_core::connect::day(&day.session, now(9, 0), IST, &phone);
    assert_eq!(day.session.log().iter().count(), before, "reading writes nothing");
    let log =
        serde_json::to_string(&day.session.log().iter().collect::<Vec<_>>()).expect("encodes");
    assert!(!log.contains(TITLE) && !log.contains("Standup"));
}
