//! Signals, one by one (ADR-0141): which apps and steps are read only once
//! the reader allowed each, are used for the day's reason, and are never kept.

use brain_core::session::Session;
use serde_json::Value;

/// Monday 19 October 2026, 16:00 in India.
const MONDAY_4PM: f64 = 1_792_384_200_000.0 + 6.0 * 3_600_000.0;
const IST: i16 = 330;

const PHONE: &str = r#"{"nights":[],"screen":300,"apps":[{"name":"Instagram","minutes":130},{"name":"Maps","minutes":10}],"steps":900}"#;

fn record(session: &mut Session, op: Result<String, String>) {
    brain_wire::append(session, &op.expect("op")).expect("records");
}

fn day(session: &Session) -> Value {
    serde_json::from_str(
        &brain_wire::signals::day_with(session, MONDAY_4PM, IST, PHONE).expect("answered"),
    )
    .expect("json")
}

fn reasons(day: &Value) -> String {
    day["blocks"]
        .as_array()
        .expect("blocks")
        .iter()
        .map(|b| format!("{}: {}", b["title"], b["why"]))
        .collect::<Vec<_>>()
        .join(" | ")
}

/// Something to do today, so the day has blocks to put a rest before.
fn with_a_task(session: &mut Session) {
    record(
        session,
        brain_wire::tasks::task_set_op(
            "op-t",
            MONDAY_4PM,
            "t-1",
            "Essay",
            MONDAY_4PM + 3_600_000.0,
            -1.0,
            30,
            "",
            "",
            "",
            "",
            "",
            -1.0,
            "",
        ),
    );
}

#[test]
fn nothing_is_read_until_each_signal_is_allowed() {
    let mut session = Session::new();
    with_a_task(&mut session);
    let before = reasons(&day(&session));
    assert!(!before.contains("Instagram") && !before.contains("steps"), "{before}");
    let none: Value =
        serde_json::from_str(&brain_wire::signals::signals(&session).expect("ok"))
            .expect("json");
    assert_eq!(
        none,
        serde_json::json!({
            "apps": false, "steps": false, "calendar": false, "sleep": false, "workouts": false,
            "sleep_sensed": false, "messages": false, "busy_replies": false, "send_sms": false,
            "meeting_titles": false
        })
    );

    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-s", MONDAY_4PM, "steps", true),
    );
    let walking = reasons(&day(&session));
    assert!(walking.contains("A walk") && walking.contains("900 steps"), "{walking}");

    // Which apps needs the screen's total allowed as well.
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-a", MONDAY_4PM, "apps", true),
    );
    let apps_alone = reasons(&day(&session));
    assert!(!apps_alone.contains("Instagram"), "{apps_alone}");
    record(&mut session, brain_wire::watching_allowed_op("op-w", MONDAY_4PM, true));
    let named = reasons(&day(&session));
    assert!(named.contains("of it in Instagram"), "{named}");

    // Taken back, it is not read again.
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-a2", MONDAY_4PM, "apps", false),
    );
    assert!(!reasons(&day(&session)).contains("Instagram"));
    assert!(
        brain_wire::signals::signal_allowed_op("op-x", MONDAY_4PM, "location", true).is_err()
    );
}

#[test]
fn a_short_night_lightens_the_day_only_once_sleep_is_allowed() {
    // ADR-0174: four hours, ending at 6:30 this morning.
    let woke = MONDAY_4PM - (9.0 * 60.0 + 30.0) * 60_000.0;
    let phone = format!(r#"{{"nights":[{{"woke_ms":{woke},"minutes":240}}]}}"#);
    let said = |session: &Session| -> String {
        let day: Value = serde_json::from_str(
            &brain_wire::signals::day_with(session, MONDAY_4PM, IST, &phone).expect("answered"),
        )
        .expect("json");
        day["said"].as_str().unwrap_or_default().to_owned()
    };
    let mut session = Session::new();
    with_a_task(&mut session);
    assert!(!said(&session).contains("short night"), "{}", said(&session));
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-sl", MONDAY_4PM, "sleep", true),
    );
    assert!(said(&session).contains("A short night"), "{}", said(&session));
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-sl2", MONDAY_4PM, "sleep", false),
    );
    assert!(!said(&session).contains("short night"), "taken back, it is not read again");
}

#[test]
fn the_phone_senses_sleep_only_with_both_grants() {
    // ADR-0181: sensing is its own yes, and it is for nothing without the
    // core's leave to use a night at all.
    let mut session = Session::new();
    let sensed = |session: &Session| -> bool {
        let v: Value =
            serde_json::from_str(&brain_wire::signals::signals(session).expect("ok"))
                .expect("json");
        v["sleep_sensed"].as_bool().expect("a bool")
    };
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-ss", MONDAY_4PM, "sleep_sensed", true),
    );
    assert!(!sensed(&session), "not without sleep");
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-sl", MONDAY_4PM, "sleep", true),
    );
    assert!(sensed(&session));
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-sl2", MONDAY_4PM, "sleep", false),
    );
    assert!(!sensed(&session), "taking sleep back stops sensing too");
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-sl3", MONDAY_4PM, "sleep", true),
    );
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-ss2", MONDAY_4PM, "sleep_sensed", false),
    );
    assert!(!sensed(&session), "and sensing can be taken back alone");
}

#[test]
fn busy_replies_need_the_messages_read_and_each_yes_can_be_taken_back() {
    // ADR-0182: an answer is to a message read.
    let mut session = Session::new();
    let flag = |session: &Session, key: &str| -> bool {
        let v: Value =
            serde_json::from_str(&brain_wire::signals::signals(session).expect("ok"))
                .expect("json");
        v[key].as_bool().expect("a bool")
    };
    record(
        &mut session,
        brain_wire::busy::acting_allowed_op("op-b", MONDAY_4PM, "busy_replies", true),
    );
    assert!(!flag(&session, "busy_replies"), "not without the messages");
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-m", MONDAY_4PM, "messages", true),
    );
    assert!(flag(&session, "messages") && flag(&session, "busy_replies"));
    record(
        &mut session,
        brain_wire::busy::acting_allowed_op("op-b2", MONDAY_4PM, "busy_replies", false),
    );
    assert!(!flag(&session, "busy_replies") && flag(&session, "messages"));
    assert!(!flag(&session, "send_sms"));
    record(
        &mut session,
        brain_wire::busy::acting_allowed_op("op-s", MONDAY_4PM, "send_sms", true),
    );
    assert!(flag(&session, "send_sms"));
}

#[test]
fn what_the_phone_read_never_reaches_the_log() {
    let mut session = Session::new();
    record(&mut session, brain_wire::watching_allowed_op("op-w", MONDAY_4PM, true));
    record(
        &mut session,
        brain_wire::signals::signal_allowed_op("op-a", MONDAY_4PM, "apps", true),
    );
    let _ = day(&session);
    let archive = brain_wire::export(&session, MONDAY_4PM).expect("exports");
    assert!(!archive.contains("Instagram"), "a signal is an argument, never an op");
}
