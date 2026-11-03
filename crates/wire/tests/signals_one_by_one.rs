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
    assert_eq!(none, serde_json::json!({"apps": false, "steps": false, "calendar": false}));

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
