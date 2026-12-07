//! The day lent to the reader's own AI app (ADR-0175): nothing until its own
//! grant, then the day Today shows - and never the exam's date.

use brain_core::session::Session;
use serde_json::Value;

/// Monday 19 October 2026, 08:00 in India.
const MONDAY_8AM: f64 = 1_792_384_200_000.0 - 2.0 * 3_600_000.0;
const IST: i16 = 330;
const DAY_MS: f64 = 86_400_000.0;

fn record(session: &mut Session, op: Result<String, String>) {
    brain_wire::append(session, &op.expect("op")).expect("records");
}

fn copy(session: &Session) -> String {
    brain_wire::day_copy(session, MONDAY_8AM, IST, "{}").expect("answered")
}

fn reader() -> Session {
    let mut session = Session::new();
    // A lab report due tomorrow evening, and an exam on Friday.
    record(
        &mut session,
        brain_wire::tasks::task_set_op(
            "op-t",
            MONDAY_8AM,
            "t-1",
            "Lab report",
            MONDAY_8AM + DAY_MS + 10.0 * 3_600_000.0,
            -1.0,
            45,
            "",
            "",
            "",
            "",
            "",
            -1.0,
            "",
        ),
    );
    record(&mut session, brain_wire::exam_chosen_op("op-e", MONDAY_8AM, "cat"));
    record(
        &mut session,
        brain_wire::goal_set_op("op-g", MONDAY_8AM, "cat", MONDAY_8AM + 4.0 * DAY_MS),
    );
    session
}

#[test]
fn nothing_is_lent_until_the_day_is_granted_and_neither_other_grant_opens_it() {
    let mut session = reader();
    assert_eq!(copy(&session), "null");
    for which in ["studied", "notes"] {
        record(
            &mut session,
            brain_wire::connector_allowed_op(&format!("op-{which}"), MONDAY_8AM, which, true),
        );
    }
    assert_eq!(copy(&session), "null", "a grant for what was studied is not the day");
    let open: Value =
        serde_json::from_str(&brain_wire::connectors(&session).expect("ok")).expect("json");
    assert_eq!(open["day"], false);
}

#[test]
fn the_day_lent_is_todays_plan_the_week_and_what_is_due() {
    let mut session = reader();
    record(&mut session, brain_wire::connector_allowed_op("op-d", MONDAY_8AM, "day", true));
    let day: Value = serde_json::from_str(&copy(&session)).expect("json");
    assert_eq!(day["today"], "Monday 19 October");
    assert_eq!(day["as_of_ms"], MONDAY_8AM);
    assert_eq!(day["week"].as_array().map(Vec::len), Some(7));
    assert_eq!(day["due"][0]["title"], "Lab report");
    assert_eq!(day["due"][0]["due"], "Tuesday 20 October");
    assert!(day["blocks"].is_array());

    // Withdrawn, it is closed on the very next call.
    record(&mut session, brain_wire::connector_allowed_op("op-d2", MONDAY_8AM, "day", false));
    assert_eq!(copy(&session), "null");
}

#[test]
fn the_exam_date_never_leaves_through_the_day() {
    // ADR-0089: a deadline an assistant recites becomes a countdown.
    let mut session = reader();
    record(&mut session, brain_wire::connector_allowed_op("op-d", MONDAY_8AM, "day", true));
    let lent = copy(&session).to_lowercase();
    assert!(!lent.contains("exam"), "{lent}");
    assert!(!lent.contains("cat"), "{lent}");
    // Today's own week still shows it.
    let week = brain_wire::signals::week_ahead(&session, MONDAY_8AM, IST, "{}").expect("week");
    assert!(week.contains("the exam"), "{week}");
}
