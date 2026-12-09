//! Ward, the butler, over the boundary (ADR-0138).
//!
//! It never speaks first until the reader sets it up; once set up, the morning
//! brief and the evening look-back are nudges the phone rings for, worded by
//! the core; the look-back names what was done and asks how the day felt; a
//! low evening makes the next day lighter, and says so; and a kind of nudge
//! the reader stops opening stops.

use brain_core::session::Session;
use serde_json::Value;

/// Monday 19 October 2026, ten in the morning in India.
const MONDAY: f64 = 1_792_384_200_000.0;
const HOUR: f64 = 3_600_000.0;
const IST: i16 = 330;

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

fn ward(session: &Session, now: f64) -> Value {
    json(&brain_wire::butler::ward(session, now, IST, "[]", -1).expect("answered"))
}

fn day(session: &Session, now: f64) -> Value {
    json(&brain_wire::tasks::day(session, now, IST, "[]", -1).expect("answered"))
}

fn kinds(day: &Value) -> Vec<String> {
    day["nudges"]
        .as_array()
        .expect("nudges")
        .iter()
        .map(|n| n["kind"].as_str().expect("kind").to_owned())
        .collect()
}

/// Ward set up: a brief at 07:30 and a look-back at 21:00.
fn set_up(session: &mut Session, at: f64) {
    let op = brain_wire::butler::butler_set_op(
        &format!("op-ward-{at}"),
        at,
        "Ward",
        true,
        450,
        21 * 60,
    )
    .expect("op");
    record(session, &op);
}

/// A task for today, with a time, so the day has something in it.
fn a_task(session: &mut Session, id: &str, title: &str, planned: f64) {
    let op = brain_wire::tasks::task_set_op(
        &format!("op-{id}"),
        MONDAY,
        id,
        title,
        -1.0,
        planned,
        15,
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
fn ward_is_quiet_until_asked_and_then_briefs_and_looks_back() {
    let mut session = Session::new();
    a_task(&mut session, "t-1", "Call Mum", MONDAY + 8.0 * HOUR);

    let before = ward(&session, MONDAY);
    assert_eq!(before["name"], "Saekhi");
    assert!(before["setting"].is_null(), "never set up");
    assert_eq!(before["hello"], "Good morning");
    assert_eq!(before["date"], "Monday 19 October");
    assert_eq!(kinds(&day(&session, MONDAY)), vec!["task"], "only the time the reader chose");

    set_up(&mut session, MONDAY);
    let after = kinds(&day(&session, MONDAY));
    // 10:00 now: today's 07:30 has gone, so the brief is tomorrow's; the
    // look-back is tonight's.
    assert_eq!(after, vec!["task", "evening", "morning"], "{after:?}");

    let plan = day(&session, MONDAY);
    let morning = plan["nudges"]
        .as_array()
        .expect("nudges")
        .iter()
        .find(|n| n["kind"] == "morning")
        .expect("a brief")
        .clone();
    assert_eq!(morning["title"], "Saekhi", "set up as Ward before ADR-0144: no name chosen");
    assert!(morning["said"].as_str().expect("said").starts_with("Good morning."), "{morning}");
    let evening = plan["nudges"]
        .as_array()
        .expect("nudges")
        .iter()
        .find(|n| n["kind"] == "evening")
        .expect("a look-back")
        .clone();
    assert!(
        !evening["said"].as_str().expect("said").chars().any(|c| c.is_ascii_digit()),
        "no tally on a lock screen: {evening}"
    );
}

#[test]
fn quiet_ward_sends_only_what_the_reader_timed() {
    let mut session = Session::new();
    a_task(&mut session, "t-1", "Call Mum", MONDAY + 8.0 * HOUR);
    let op = brain_wire::butler::butler_set_op("op-ward", MONDAY, "Alfred", false, 450, 1260)
        .expect("op");
    record(&mut session, &op);
    assert_eq!(kinds(&day(&session, MONDAY)), vec!["task"]);
    assert_eq!(ward(&session, MONDAY)["name"], "Alfred");
}

#[test]
fn the_look_back_names_what_was_done_and_what_moves() {
    let mut session = Session::new();
    a_task(&mut session, "t-1", "Submit the form", MONDAY + HOUR);
    a_task(&mut session, "t-2", "Call Mum", MONDAY + 2.0 * HOUR);
    record(
        &mut session,
        &brain_wire::tasks::task_done_op("op-done", MONDAY + 3.0 * HOUR, "t-1", true)
            .expect("op"),
    );

    let back = &ward(&session, MONDAY + 11.0 * HOUR)["look_back"];
    assert_eq!(back["done"], serde_json::json!(["Submit the form"]));
    assert_eq!(back["moves"][0]["title"], "Call Mum");
    assert_eq!(back["ask_mood"], true);

    let mood =
        brain_wire::butler::mood_noted_op("op-mood", MONDAY + 11.0 * HOUR, "low").expect("op");
    record(&mut session, &mood);
    assert_eq!(ward(&session, MONDAY + 11.5 * HOUR)["look_back"]["ask_mood"], false);
    assert!(brain_wire::butler::mood_noted_op("op-x", MONDAY, "meh").is_err());
}

#[test]
fn after_a_low_evening_the_next_day_is_lighter_and_says_why() {
    let mut session = Session::new();
    let routine = brain_wire::routine_set_op("op-r", MONDAY - 48.0 * HOUR, "mon,tue", 19, 60)
        .expect("op");
    record(&mut session, &routine);
    let tuesday = MONDAY + 24.0 * HOUR;
    // Something owed on Tuesday, so the day has a sentence to say.
    let essay = brain_wire::tasks::task_set_op(
        "op-essay",
        MONDAY,
        "t-essay",
        "Essay",
        tuesday + HOUR,
        -1.0,
        20,
        "",
        "",
        "",
        "",
        "",
        -1.0,
        "",
    )
    .expect("op");
    record(&mut session, &essay);
    let ordinary = day(&session, tuesday);
    assert_eq!(ordinary["minutes"], 60, "{ordinary}");

    let mood =
        brain_wire::butler::mood_noted_op("op-mood", MONDAY + 11.0 * HOUR, "low").expect("op");
    record(&mut session, &mood);
    let lighter = day(&session, tuesday);
    assert_eq!(lighter["minutes"], 48, "80% of the routine's hour");
    assert!(
        lighter["said"].as_str().unwrap_or_default().starts_with("Yesterday felt low"),
        "{lighter}"
    );
}

#[test]
fn a_brief_ignored_five_times_stops_and_is_said_to_have_stopped() {
    let mut session = Session::new();
    set_up(&mut session, MONDAY - 10.0 * 24.0 * HOUR);
    for n in 0..5 {
        let sent = MONDAY - f64::from(5 - n) * 24.0 * HOUR;
        let op = brain_wire::butler::nudge_heard_op(
            &format!("op-h{n}"),
            sent + HOUR,
            "morning",
            sent,
            false,
        )
        .expect("op");
        record(&mut session, &op);
    }
    assert_eq!(ward(&session, MONDAY)["paused"], serde_json::json!(["morning"]));
    assert!(!kinds(&day(&session, MONDAY)).contains(&"morning".to_owned()));

    // Setting Ward up again is the resume.
    set_up(&mut session, MONDAY + 1.0);
    assert!(ward(&session, MONDAY)["paused"].as_array().expect("paused").is_empty());
    assert!(brain_wire::butler::nudge_heard_op("op-x", MONDAY, "spam", MONDAY, true).is_err());
}

#[test]
fn you_says_what_waits_and_never_a_zero() {
    let mut session = Session::new();
    let first = ward(&session, MONDAY);
    assert_eq!(first["you"], "", "the Desk says what gathers there");
    a_task(&mut session, "t-1", "Call Mum", -1.0);
    assert_eq!(ward(&session, MONDAY)["you"], "1 thing to do.");
}

#[test]
fn a_brief_set_before_seven_arrives_at_seven() {
    let mut session = Session::new();
    // Something due on Tuesday, so there is a brief to send.
    a_task(&mut session, "t-1", "Call Mum", MONDAY + 30.0 * HOUR);
    let op = brain_wire::butler::butler_set_op("op-early", MONDAY, "Ward", true, 5 * 60, -1)
        .expect("op");
    record(&mut session, &op);
    let plan = day(&session, MONDAY);
    let morning = plan["nudges"]
        .as_array()
        .expect("nudges")
        .iter()
        .find(|n| n["kind"] == "morning")
        .and_then(|n| n["at_ms"].as_f64())
        .expect("tomorrow's brief");
    // Tuesday 07:00 in India: quiet hours end at seven (ADR-0103).
    assert_eq!(morning, MONDAY - 3.0 * HOUR + 24.0 * HOUR, "{plan}");
}
