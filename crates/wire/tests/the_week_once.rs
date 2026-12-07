//! The week, looked back on once (ADR-0131): off until taken, on the day
//! after the routine's last day, standing in for that day's evening and
//! helpful nudges, and naming what the week held without a number.

use brain_core::session::Session;
use serde_json::Value;

const DAY: f64 = 86_400_000.0;
const HOUR: f64 = 3_600_000.0;
/// Sunday 1 November 2026, midnight UTC.
const SUNDAY: f64 = 20_758.0 * DAY;
/// 09:00 that Sunday.
const NOW: f64 = SUNDAY + 9.0 * HOUR;

fn record(session: &mut Session, op: Result<String, String>) {
    brain_wire::append(session, &op.expect("op")).expect("records");
}

fn week(session: &Session, now: f64) -> Value {
    serde_json::from_str(&brain_wire::butler::week(session, now, 0).expect("ok")).expect("json")
}

fn kinds(session: &Session, now: f64) -> Vec<(String, f64)> {
    let day: Value =
        serde_json::from_str(&brain_wire::tasks::day(session, now, 0, "[]", -1).expect("ok"))
            .expect("json");
    day["nudges"]
        .as_array()
        .expect("nudges")
        .iter()
        .map(|n| {
            (n["kind"].as_str().expect("kind").to_owned(), n["at_ms"].as_f64().expect("at"))
        })
        .collect()
}

/// Ward set up to speak in the morning and at 21:00.
fn ward(session: &mut Session) {
    record(
        session,
        brain_wire::butler::butler_set_op("op-ward", NOW - DAY, "Ward", true, 7 * 60, 21 * 60),
    );
}

#[test]
fn it_is_off_until_taken_and_a_dismissal_turns_it_off_again() {
    let mut session = Session::new();
    ward(&mut session);
    assert_eq!(week(&session, NOW)["on"], false);
    assert!(!kinds(&session, NOW).iter().any(|(k, _)| k == "week"), "off: never sent");

    record(&mut session, brain_wire::feature_enabled_op("op-on", NOW - 1.0, "weekly_review"));
    assert_eq!(week(&session, NOW)["on"], true);
    let sent: Vec<_> = kinds(&session, NOW).into_iter().filter(|(k, _)| k == "week").collect();
    assert_eq!(sent, vec![("week".to_owned(), SUNDAY + 21.0 * HOUR)], "Ward's evening minute");

    record(&mut session, brain_wire::feature_dismissed_op("op-off", NOW, "weekly_review"));
    assert_eq!(week(&session, NOW)["on"], false, "the latest word decides");
    assert!(!kinds(&session, NOW).iter().any(|(k, _)| k == "week"));
}

#[test]
fn on_the_review_day_it_stands_in_for_the_evening_and_the_helpful_nudges() {
    let mut session = Session::new();
    ward(&mut session);
    let early = SUNDAY + 6.0 * HOUR;
    assert!(kinds(&session, early).iter().any(|(k, _)| k == "evening"));
    record(&mut session, brain_wire::feature_enabled_op("op-on", early - 1.0, "weekly_review"));
    let sent = kinds(&session, early);
    assert!(sent.iter().any(|(k, _)| k == "week"), "{sent:?}");
    assert!(!sent.iter().any(|(k, _)| k == "evening"), "one evening voice: {sent:?}");
    assert!(
        !sent.iter().any(|(k, _)| k == "study" || k == "fading"),
        "nor a helpful one: {sent:?}"
    );
}

#[test]
fn the_day_follows_the_routine_and_quiet_means_quiet() {
    let mut session = Session::new();
    record(
        &mut session,
        brain_wire::routine_set_op("op-r", NOW - DAY, "mon,tue,wed,thu,fri", 6, 30),
    );
    record(&mut session, brain_wire::feature_enabled_op("op-on", NOW - DAY, "weekly_review"));
    let answer = week(&session, NOW);
    assert_eq!(answer["day"], "Saturday", "the day after a weekday routine");
    assert_eq!(answer["today"], false, "not on Sunday then");
    // Friday 08:00: tomorrow is the day, at the routine's hour moved out of
    // quiet hours.
    let friday = SUNDAY - 2.0 * DAY + 8.0 * HOUR;
    let sent: Vec<_> =
        kinds(&session, friday).into_iter().filter(|(k, _)| k == "week").collect();
    assert_eq!(sent, vec![("week".to_owned(), SUNDAY - DAY + 7.0 * HOUR)]);

    record(
        &mut session,
        brain_wire::butler::butler_set_op("op-quiet", friday - 1.0, "Ward", false, -1, -1),
    );
    assert!(!kinds(&session, friday).iter().any(|(k, _)| k == "week"), "told to be quiet");
}

#[test]
fn it_names_the_week_and_holds_no_number() {
    let mut session = Session::new();
    record(
        &mut session,
        brain_wire::feature_enabled_op("op-on", NOW - 9.0 * DAY, "weekly_review"),
    );
    record(
        &mut session,
        brain_wire::capture_saved_op(
            "op-old",
            NOW - 9.0 * DAY,
            "c-old",
            "https://example.com/old",
            "Saved last month",
            "article",
            "h-old",
            100,
            None,
        ),
    );
    record(
        &mut session,
        brain_wire::capture_saved_op(
            "op-c",
            NOW - 2.0 * DAY,
            "c-1",
            "https://example.com/ratios",
            "Ratios, explained",
            "article",
            "h-1",
            100,
            None,
        ),
    );
    record(&mut session, brain_wire::note_created_op("op-n", NOW - DAY, "note-1"));
    record(&mut session, brain_wire::note_titled_op("op-t", NOW - DAY, "note-1", "Mock plan"));
    record(
        &mut session,
        brain_wire::tasks::task_set_op(
            "op-t1",
            NOW - 3.0 * DAY,
            "t-1",
            "Pay the fee",
            -1.0,
            -1.0,
            0,
            "",
            "",
            "",
            "",
            "",
            -1.0,
            "",
        ),
    );
    record(
        &mut session,
        brain_wire::tasks::task_done_op("op-d1", NOW - 2.0 * DAY, "t-1", true),
    );
    record(
        &mut session,
        brain_wire::tasks::task_set_op(
            "op-t2",
            NOW - 3.0 * DAY,
            "t-2",
            "Call the centre",
            NOW - DAY,
            -1.0,
            0,
            "",
            "",
            "",
            "",
            "",
            -1.0,
            "",
        ),
    );

    let answer = week(&session, NOW);
    assert_eq!(
        answer["kept"],
        serde_json::json!(["Ratios, explained", "Mock plan"]),
        "{answer}"
    );
    assert_eq!(answer["done"], serde_json::json!(["Pay the fee"]));
    assert_eq!(answer["open"][0]["title"], "Call the centre");
    assert_eq!(answer["said"], "Here is your week, and what is still open.");

    let keys: Vec<&String> = answer.as_object().expect("object").keys().collect();
    assert_eq!(
        keys,
        vec![
            "day",
            "done",
            "done_more",
            "kept",
            "kept_more",
            "offer",
            "on",
            "open",
            "open_more",
            "practised",
            "practised_more",
            "said",
            "today",
        ],
        "nothing to compare a week against, and no count"
    );
    for (key, value) in answer.as_object().expect("object") {
        assert!(!value.is_number(), "{key} is a number: {value}");
    }
}

#[test]
fn it_is_offered_once_after_two_weeks_and_never_after_an_answer() {
    let mut session = Session::new();
    record(&mut session, brain_wire::exam_chosen_op("op-0", NOW - 20.0 * DAY, "gmat"));
    assert_eq!(week(&session, NOW)["offer"], false, "one day of use");
    for n in 1..14 {
        record(
            &mut session,
            brain_wire::exam_chosen_op(&format!("op-{n}"), NOW - (20 - n) as f64 * DAY, "gmat"),
        );
    }
    assert_eq!(week(&session, NOW)["offer"], true, "fourteen days of use");
    record(&mut session, brain_wire::feature_dismissed_op("op-no", NOW, "weekly_review"));
    assert_eq!(week(&session, NOW)["offer"], false, "not now is an answer");
    assert_eq!(week(&session, NOW)["on"], false);
}
