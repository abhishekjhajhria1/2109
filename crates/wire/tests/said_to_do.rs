//! What the reader said they would do, over the boundary (ADR-0116).
//!
//! Words typed or said become a task the core titles and times, a note's lines
//! that say what to do are offered as tasks, and a task planned for later
//! today is one the day plan hands the phone to ring for.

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

/// A note of these lines, one block each, written on Monday.
fn kept(session: &mut Session, note: &str, lines: &[&str]) {
    record(
        session,
        &brain_wire::note_created_op(&format!("op-{note}"), MONDAY, note).expect("op"),
    );
    for (index, line) in lines.iter().enumerate() {
        let op = brain_wire::block_upserted_op(
            &format!("op-{note}-{index}"),
            MONDAY + 1.0,
            note,
            &format!("{note}-b{index}"),
            None,
            index as u32,
            line,
        )
        .expect("op");
        record(session, &op);
    }
}

fn read(text: &str) -> Value {
    json(&brain_wire::intentions::intention_read(text, MONDAY, IST).expect("answered"))
}

fn in_notes(session: &Session, note: &str, now: f64) -> Value {
    json(
        &brain_wire::intentions::note_intentions(session, now, IST, note, 0).expect("answered"),
    )
}

#[test]
fn remind_me_to_is_read_into_a_title_and_a_time() {
    let call = read("remind me to call Mum tomorrow at 6 pm");
    assert_eq!(call["title"], "Call Mum");
    assert_eq!(call["said"], "tomorrow at 6 pm");
    assert_eq!(call["planned_ms"].as_f64(), Some(MONDAY + 32.0 * HOUR), "{call}");
    assert!(call["due_ms"].is_null(), "a time to do it is not a deadline");
    assert_eq!(call["marked"], true);
    assert_eq!(call["all_day"], false);

    let form = read("submit the form by Friday");
    assert_eq!(form["deadline"], true);
    assert_eq!(form["all_day"], true);
    assert!(form["due_ms"].as_f64().is_some() && form["planned_ms"].as_f64().is_some());

    assert!(read("remind me tomorrow").is_null(), "when, and not what");
    assert_eq!(read("Call the bank")["marked"], false);
}

#[test]
fn the_reading_says_when_and_its_one_button_in_the_cores_words() {
    // ADR-0191: Ask's reading draws these as given; the app builds no
    // sentence of its own.
    let call = read("remind me to call Mum tomorrow at 6 pm");
    assert_eq!(call["when"], "Tomorrow, 6:00 pm");
    assert_eq!(call["go"], "Add to your list");
    assert_eq!(read("submit the form by Friday")["when"], "By Friday");
    assert!(read("Call the bank")["when"].is_null(), "no day said, no when");
}

#[test]
fn the_task_it_makes_is_one_the_phone_rings_for() {
    let mut session = Session::new();
    let op = brain_wire::intentions::intention_task_op(
        "op-1",
        MONDAY,
        "t-1",
        "remind me to call Mum at 6",
        IST,
    )
    .expect("an intention");
    record(&mut session, &op);

    let tasks = json(&brain_wire::tasks::tasks(&session).expect("tasks"));
    assert_eq!(tasks["open"][0]["title"], "Call Mum", "{tasks}");

    let day = json(&brain_wire::tasks::day(&session, MONDAY, IST, "[]", -1).expect("day"));
    let rings = day["nudges"].as_array().expect("nudges").iter().any(|nudge| {
        nudge["task"] == "t-1" && nudge["at_ms"].as_f64() == Some(MONDAY + 8.0 * HOUR)
    });
    assert!(rings, "six this evening is a nudge: {day}");

    assert!(
        brain_wire::intentions::intention_task_op("op-2", MONDAY, "t-2", "todo:", IST).is_err()
    );
}

#[test]
fn a_notes_lines_that_say_what_to_do_are_offered_and_its_list_is_not() {
    let mut session = Session::new();
    kept(
        &mut session,
        "n-1",
        &[
            "Remember to email Prof. Rao by Friday",
            "- [ ] passport",
            "- [ ] submit the form by 24 Oct",
            "Read the chapter on Bayes",
        ],
    );
    let found = in_notes(&session, "", MONDAY);
    assert_eq!(found["total"], 2, "{found}");
    let lines: Vec<&str> = found["intentions"]
        .as_array()
        .unwrap()
        .iter()
        .map(|row| row["line"].as_str().unwrap())
        .collect();
    assert!(lines.contains(&"Remember to email Prof. Rao by Friday"));
    assert!(lines.contains(&"submit the form by 24 Oct"));
    assert!(!lines.contains(&"passport"), "a list item is ticked, not reminded");
}

#[test]
fn making_one_a_task_puts_it_on_the_list_and_dropping_it_lets_it_go() {
    let mut session = Session::new();
    kept(&mut session, "n-1", &["need to renew the library card tomorrow"]);
    let row = in_notes(&session, "n-1", MONDAY)["intentions"][0].clone();
    assert!(row["task"].is_null());
    assert_eq!(row["title"], "Renew the library card");

    let op = brain_wire::intentions::note_intention_task_op(
        &session,
        "op-t",
        MONDAY,
        "t-1",
        "n-1",
        row["block"].as_str().unwrap(),
        row["line"].as_str().unwrap(),
        IST,
    )
    .expect("the line is still there");
    record(&mut session, &op);
    assert_eq!(in_notes(&session, "n-1", MONDAY)["intentions"][0]["task"], "t-1");
    assert_eq!(in_notes(&session, "", MONDAY)["total"], 0, "on the list: not offered");

    let tasks = json(&brain_wire::tasks::tasks(&session).expect("tasks"));
    assert_eq!(tasks["open"][0]["title"], "Renew the library card");

    record(
        &mut session,
        &brain_wire::tasks::task_dropped_op("op-d", MONDAY, "t-1").expect("op"),
    );
    assert_eq!(in_notes(&session, "n-1", MONDAY)["total"], 0, "let go is not offered again");

    assert!(brain_wire::intentions::note_intention_task_op(
        &session,
        "op-x",
        MONDAY,
        "t-9",
        "n-1",
        "n-1-b0",
        "a line it never said",
        IST,
    )
    .is_err());
}

#[test]
fn the_task_list_offers_only_what_was_written_lately() {
    let mut session = Session::new();
    kept(&mut session, "n-1", &["need to renew the library card"]);
    assert_eq!(in_notes(&session, "", MONDAY + 15.0 * 24.0 * HOUR)["total"], 0);
    assert_eq!(in_notes(&session, "n-1", MONDAY + 15.0 * 24.0 * HOUR)["total"], 1);
}

/// ADR-0193: a deadline said to Ask is written with no time to ring, so the
/// core rings for it the evening before and the morning of; a time the
/// reader gave is theirs and rings once.
#[test]
fn a_deadline_said_to_ask_is_reminded_the_evening_before_and_the_morning_of() {
    let mut session = Session::new();
    let op = brain_wire::intentions::intention_task_op(
        "op-1",
        MONDAY,
        "form",
        "submit the form by Friday",
        IST,
    )
    .expect("an intention");
    record(&mut session, &op);

    let tasks = json(&brain_wire::tasks::tasks(&session).expect("tasks"));
    let form = &tasks["open"][0];
    assert!(form["due_ms"].as_f64().is_some(), "{form}");
    assert!(form["planned_ms"].is_null(), "no ring of its own: {form}");

    let rings = |session: &Session| -> Vec<(f64, String)> {
        let day = json(&brain_wire::tasks::day(session, MONDAY, IST, "[]", -1).expect("day"));
        day["nudges"]
            .as_array()
            .expect("nudges")
            .iter()
            .filter(|nudge| nudge["task"] == "form")
            .map(|nudge| {
                (
                    nudge["at_ms"].as_f64().unwrap() - MONDAY,
                    nudge["title"].as_str().unwrap().to_owned(),
                )
            })
            .collect()
    };
    // Monday ten in the morning, so Thursday at eight in the evening is 82
    // hours away and Friday at nine is 95.
    assert_eq!(
        rings(&session),
        vec![
            (82.0 * HOUR, "Submit the form is due tomorrow".to_owned()),
            (95.0 * HOUR, "Submit the form is due today".to_owned()),
        ]
    );

    // Done, and nothing rings for it.
    record(
        &mut session,
        &brain_wire::tasks::task_done_op("op-2", MONDAY + HOUR, "form", true).expect("op"),
    );
    assert!(rings(&session).is_empty(), "a done task is not reminded");

    // A day said without a deadline word keeps the one ring Ask gave it.
    let mut other = Session::new();
    let op = brain_wire::intentions::intention_task_op(
        "op-1",
        MONDAY,
        "form",
        "call the bank Wednesday",
        IST,
    )
    .expect("an intention");
    record(&mut other, &op);
    assert_eq!(rings(&other).len(), 1, "{:?}", rings(&other));
}
