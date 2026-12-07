//! Dates found in what the reader kept, over the boundary (ADR-0111).
//!
//! A poster kept as words, read by the core, answered with everything a
//! calendar entry and a reminder need - and the two things a reader can do
//! with one that the log has to hold: be reminded of it, which is a task, and
//! hide it, which is the only op a found date has.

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
fn kept(session: &mut Session, note: &str, title: &str, lines: &[&str]) {
    record(
        session,
        &brain_wire::note_created_op(&format!("op-{note}"), MONDAY, note).expect("op"),
    );
    record(
        session,
        &brain_wire::note_titled_op(&format!("op-{note}-t"), MONDAY, note, title).expect("op"),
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

fn coming(session: &Session, note: &str, now: f64) -> Value {
    json(&brain_wire::found_dates::found_dates(session, now, IST, note, 0).expect("answered"))
}

fn poster(session: &mut Session) {
    kept(
        session,
        "poster",
        "Screenshot",
        &[
            "GMAT info session",
            "Date: Fri 23 Oct 2026",
            "Time: 6 pm",
            "Venue: British Council, KG Marg",
        ],
    );
}

#[test]
fn a_poster_kept_as_words_is_answered_with_what_a_calendar_needs() {
    let mut session = Session::new();
    poster(&mut session);
    let answer = coming(&session, "", MONDAY);
    assert_eq!(answer["total"], 1);
    let found = &answer["dates"][0];
    assert_eq!(found["note"], "poster");
    assert_eq!(found["block"], "poster-b1");
    assert_eq!(found["title"], "GMAT info session");
    assert_eq!(found["said"], "Fri 23 Oct 2026, 6 pm");
    assert_eq!(found["place"], "British Council, KG Marg");
    assert_eq!(found["all_day"], false);
    assert_eq!(found["deadline"], false);
    assert_eq!(found["days"], 1);
    // Friday 23 October, six in the evening in India.
    let six = MONDAY + 4.0 * 24.0 * HOUR + 8.0 * HOUR;
    assert_eq!(found["start_ms"].as_f64(), Some(six));
    assert_eq!(found["begins_ms"].as_f64(), Some(six));
    assert_eq!(found["end_ms"].as_f64(), Some(six + HOUR), "an hour, as a calendar gives one");
    assert_eq!(
        found["about"],
        "From your note \u{201c}Screenshot\u{201d}: Date: Fri 23 Oct 2026"
    );
    let labels: Vec<&str> = found["remind"]
        .as_array()
        .expect("choices")
        .iter()
        .map(|r| r["label"].as_str().unwrap())
        .collect();
    assert_eq!(labels, ["An hour before", "That morning", "The evening before"]);
    assert!(found["reminded_ms"].is_null());
}

#[test]
fn a_reminder_is_a_task_due_when_it_begins_and_planned_when_chosen() {
    let mut session = Session::new();
    poster(&mut session);
    let found = coming(&session, "", MONDAY)["dates"][0].clone();
    let remind = found["remind"][0]["at_ms"].as_f64().expect("an hour before");

    let op = brain_wire::found_dates::date_task_op(
        &session,
        "op-task",
        MONDAY + 2.0,
        "task-1",
        "poster",
        "poster-b1",
        "Fri 23 Oct 2026, 6 pm",
        remind,
        IST,
    )
    .expect("a task");
    record(&mut session, &op);

    let again = &coming(&session, "", MONDAY)["dates"][0];
    assert_eq!(again["reminded_ms"].as_f64(), Some(remind), "the date says it is in hand");

    let tasks = json(&brain_wire::tasks::tasks(&session).expect("tasks"));
    let task = &tasks["open"][0];
    assert_eq!(task["title"], "GMAT info session");
    assert_eq!(task["planned_ms"].as_f64(), Some(remind));
    assert_eq!(task["due_ms"].as_f64(), found["start_ms"].as_f64());
    assert_eq!(task["note"], "poster");
    assert_eq!(task["line"], "Date: Fri 23 Oct 2026");
}

#[test]
fn a_reminder_of_words_the_note_no_longer_says_is_refused() {
    let mut session = Session::new();
    poster(&mut session);
    let refused = brain_wire::found_dates::date_task_op(
        &session,
        "op",
        MONDAY,
        "task",
        "poster",
        "poster-b1",
        "Sat 24 Oct",
        MONDAY + HOUR,
        IST,
    );
    assert!(refused.is_err());
    assert!(brain_wire::found_dates::date_task_op(
        &session,
        "op",
        MONDAY,
        "task",
        "no-such-note",
        "b",
        "x",
        MONDAY + HOUR,
        IST,
    )
    .is_err());
}

#[test]
fn a_hidden_date_is_not_offered_and_undoing_it_offers_it_again() {
    let mut session = Session::new();
    poster(&mut session);
    let said = "Fri 23 Oct 2026, 6 pm";
    let hide = |hidden: bool| {
        let id = if hidden { "op-hide" } else { "op-unhide" };
        brain_wire::found_dates::date_hidden_op(
            id,
            MONDAY + 3.0,
            "poster",
            "poster-b1",
            said,
            hidden,
        )
        .expect("op")
    };
    record(&mut session, &hide(true));
    assert_eq!(coming(&session, "", MONDAY)["total"], 0);
    assert_eq!(coming(&session, "poster", MONDAY)["total"], 0, "hidden in its own sheet too");
    record(&mut session, &hide(false));
    assert_eq!(coming(&session, "", MONDAY)["total"], 1);

    assert!(brain_wire::found_dates::date_hidden_op("op", MONDAY, "", "b", "x", true).is_err());
}

#[test]
fn a_date_in_a_note_put_away_is_shown_only_in_that_note() {
    let mut session = Session::new();
    poster(&mut session);
    kept(&mut session, "list", "To do", &["Apply by 31 Oct"]);
    assert_eq!(coming(&session, "", MONDAY)["total"], 2);
    record(
        &mut session,
        &brain_wire::note_archived_op("op-a", MONDAY + 4.0, "poster", true).expect("op"),
    );
    let all = coming(&session, "", MONDAY);
    assert_eq!(all["total"], 1);
    assert_eq!(all["dates"][0]["title"], "Apply");
    assert_eq!(all["dates"][0]["deadline"], true);
    assert_eq!(coming(&session, "poster", MONDAY)["total"], 1, "its own sheet still shows it");
}

#[test]
fn a_date_gone_is_not_coming() {
    let mut session = Session::new();
    poster(&mut session);
    let saturday = MONDAY + 5.0 * 24.0 * HOUR;
    assert_eq!(coming(&session, "", saturday)["total"], 0);
}

#[test]
fn coming_up_holds_dates_and_timed_tasks_in_one_order_and_a_reminder_once() {
    let mut session = Session::new();
    let at = MONDAY;
    kept(&mut session, "note-k", "GMAT plan", &["GMAT info session Fri 6 pm"]);
    let task = brain_wire::tasks::task_set_op(
        "op-t",
        at,
        "t-1",
        "Call Mum",
        -1.0,
        at + 2.0 * HOUR,
        0,
        "",
        "",
        "",
        "",
        "",
        -1.0,
        "",
    )
    .expect("op");
    brain_wire::append(&mut session, &task).expect("records");

    let coming =
        json(&brain_wire::found_dates::coming_up(&session, at, IST, 0).expect("answered"));
    let kinds: Vec<&str> = coming["items"]
        .as_array()
        .expect("items")
        .iter()
        .map(|i| i["kind"].as_str().expect("kind"))
        .collect();
    assert_eq!(kinds, vec!["task", "date"], "today's call before Friday's session: {coming}");
    assert_eq!(coming["total"], 2);
}

/// A deadline in a shared screenshot or PDF with no time is due at the last
/// minute of its day, as one said in + Ask is - not at the midnight it
/// begins, which read "Was due earlier today" all that day (7 Dec 2026).
#[test]
fn a_deadline_found_in_a_shared_page_is_due_at_the_end_of_its_day() {
    let read = json(
        &brain_wire::facts::facts("Hostel fee Rs. 12,500 by 30 Oct 2026", MONDAY, IST)
            .expect("facts"),
    );
    let date = &read["dates"][0];
    assert_eq!(date["deadline"], true);
    let start = date["start_ms"].as_f64().expect("a start");
    assert_eq!(
        date["due_ms"].as_f64(),
        Some(start + 24.0 * HOUR - 60_000.0),
        "the last minute of 30 Oct, not its first"
    );

    let timed = json(
        &brain_wire::facts::facts("Submit the form by 30 Oct 2026, 5 pm", MONDAY, IST)
            .expect("facts"),
    );
    let date = &timed["dates"][0];
    assert_eq!(date["deadline"], true);
    assert_eq!(date["due_ms"].as_f64(), date["start_ms"].as_f64(), "the time said");
}
