//! Deadlines on Today, over the boundary (feat-deadlines).
//!
//! What is due in the week ahead comes with the day: worded by the core with
//! its time, anything late first, the exam among it with no tick, and
//! nothing the day's rows already hold - a row says its own due time.

use brain_core::session::Session;
use serde_json::Value;

/// Monday 19 October 2026, ten in the morning in India.
const MONDAY: f64 = 1_792_384_200_000.0;
const HOUR: f64 = 3_600_000.0;
const IST: i16 = 330;
/// Local midnight at the start of that Monday.
const MIDNIGHT: f64 = MONDAY - 10.0 * HOUR;

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

fn task(session: &mut Session, id: &str, title: &str, due: f64, minutes: u32) {
    let op = brain_wire::tasks::task_set_op(
        &format!("op-{id}"),
        MONDAY - HOUR,
        id,
        title,
        due,
        -1.0,
        minutes,
        "",
        "",
        "",
        "",
        "",
        -1.0,
        "",
    )
    .expect("op");
    record(session, &op);
}

#[test]
fn the_day_carries_what_is_due_this_week_with_its_time_and_the_exam() {
    let mut session = Session::new();
    record(
        &mut session,
        &brain_wire::exam_chosen_op("op-e", MONDAY - HOUR, "gmat").expect("op"),
    );
    record(
        &mut session,
        &brain_wire::goal_set_op("op-g", MONDAY - HOUR, "gmat", MIDNIGHT + 48.0 * HOUR)
            .expect("op"),
    );
    task(&mut session, "deck", "Send the deck", MIDNIGHT + 17.0 * HOUR, 30);
    task(&mut session, "fee", "Pay the hostel fee", MIDNIGHT + 82.0 * HOUR, 0);

    let day = json(&brain_wire::tasks::day(&session, MONDAY, IST, "[]", -1).expect("day"));
    let deck = day["blocks"]
        .as_array()
        .expect("blocks")
        .iter()
        .find(|b| b["task"] == "deck")
        .expect("the deck is placed today");
    assert_eq!(deck["why"], "Due 5:00 pm");

    let due = day["due_soon"].as_array().expect("a due list");
    let rows: Vec<(&str, &str, &str)> = due
        .iter()
        .map(|d| {
            (
                d["title"].as_str().unwrap_or(""),
                d["when"].as_str().unwrap_or(""),
                d["said"].as_str().unwrap_or(""),
            )
        })
        .collect();
    assert_eq!(
        rows,
        vec![("GMAT", "Wed", "Your exam"), ("Pay the hostel fee", "Thu 10:00", "Due 10:00 am")],
        "the deck is a row today, so it is not listed twice"
    );
    assert!(due[0]["task"].is_null(), "the exam has no tick");
    assert_eq!(due[1]["task"], "fee");
    assert_eq!(due[1]["fill"], "deadline");
    assert_eq!(due[1]["overdue"], false);
    assert_eq!(due[1]["due_ms"].as_f64(), Some(MIDNIGHT + 82.0 * HOUR));

    // Its sheet's words (ADR-0193): when, where from, and when it rings.
    assert_eq!(due[1]["long"], "Due Thursday at 10:00 am");
    assert_eq!(due[1]["from"], "Your list");
    assert_eq!(due[1]["reminds"], "Reminders Wednesday at 8:00 pm and Thursday at 9:00 am");
    assert_eq!(due[0]["long"], "Your exam is on Wednesday");
    assert!(due[0]["from"].is_null() && due[0]["reminds"].is_null());
}
