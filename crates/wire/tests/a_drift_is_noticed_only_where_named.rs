//! Noticing a drift, end to end through the boundary (ADR-0099).
//!
//! The fold is proved in `projection::shape` and the words in `core::drift`.
//! This file proves what the browser actually gets: that it may time nothing
//! until the reader names a place, that the notice waits for the reader's own
//! minutes and then leads with what is slipping, by its lexicon name, and that
//! withdrawing is one op. I-75.

use brain_core::session::Session;
use serde_json::Value;

const GMAT: &str = include_str!("../../../content/gmat-quant.json");

const T0: f64 = 1_700_000_000_000.0;
const DAY: f64 = 86_400_000.0;

fn json(text: &str) -> Value {
    serde_json::from_str(text).expect("valid JSON")
}

fn record(session: &mut Session, op: &str) {
    brain_wire::append(session, op).expect("the op records");
}

/// A reader who learned integers and then left it for four months, so it is
/// cooling now and its card is due.
fn reader() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, GMAT).expect("the seed loads");
    record(&mut session, &brain_wire::exam_chosen_op("op-exam", T0, "gmat").expect("builds"));
    for (n, card) in ["gq-int-01", "gq-int-02"].iter().enumerate() {
        let built = brain_wire::review_ops(
            &session,
            &format!("op-r{n}"),
            T0 + 1_000.0 + n as f64,
            card,
            3,
            4_000,
        )
        .unwrap_or_else(|why| panic!("{card}: {why}"));
        for op in json(&built).as_array().expect("ops") {
            record(&mut session, &op.to_string());
        }
    }
    session
}

fn allow(session: &mut Session, id: &str, at: f64, granted: bool, places: &str, minutes: u32) {
    let op = brain_wire::drifting_allowed_op(id, at, granted, places, minutes).expect("builds");
    record(session, &op);
}

#[test]
fn nothing_is_timed_until_a_place_is_named_and_then_only_that_place() {
    let mut session = reader();
    let later = T0 + 120.0 * DAY;
    assert!(!brain_wire::may_notice_drift(&session, "www.youtube.com"));
    assert_eq!(
        brain_wire::drift_notice(&session, "youtube.com", 90, later).expect("ok"),
        "null"
    );
    assert_eq!(json(&brain_wire::drifting(&session).expect("ok"))["granted"], false);

    // Watching was granted for idle-to-active. It says nothing about sites.
    record(&mut session, &brain_wire::watching_allowed_op("op-w", T0 + 2.0, true).expect("b"));
    assert!(!brain_wire::may_notice_drift(&session, "youtube.com"), "ADR-0057");

    allow(&mut session, "op-d", T0 + 3.0, true, r#"["https://www.YouTube.com/feed"]"#, 30);
    let set = json(&brain_wire::drifting(&session).expect("ok"));
    assert_eq!(set["places"], serde_json::json!(["youtube.com"]), "normalised by the core");
    assert_eq!(set["minutes"], 30);
    assert!(brain_wire::may_notice_drift(&session, "m.youtube.com"));
    assert!(!brain_wire::may_notice_drift(&session, "en.wikipedia.org"));
}

#[test]
fn the_notice_waits_for_the_readers_minutes_then_leads_with_what_is_slipping() {
    let mut session = reader();
    allow(&mut session, "op-d", T0 + 3.0, true, r#"["youtube.com", "reddit.com"]"#, 30);
    let later = T0 + 120.0 * DAY;

    assert_eq!(
        brain_wire::drift_notice(&session, "m.youtube.com", 29, later).expect("ok"),
        "null",
        "not a minute before the reader's own wait"
    );
    let notice =
        json(&brain_wire::drift_notice(&session, "m.youtube.com", 34, later).expect("ok"));
    let said = notice["said"].as_str().expect("a sentence");
    assert_eq!(notice["place"], "youtube.com", "the reader's own name for it");
    let concept = notice["concept"].as_str().expect("something is slipping four months on");
    assert!(concept.starts_with("quant/"), "{concept}");
    assert!(!said.contains("quant/"), "named by the lexicon, not by an id: {said}");
    assert!(said.contains("34 minutes on youtube.com"), "{said}");
    assert!(said.contains("card"), "and what would hold it: {said}");

    // Not on a place the reader named, however long.
    assert_eq!(
        brain_wire::drift_notice(&session, "github.com", 300, later).expect("ok"),
        "null"
    );
}

#[test]
fn withdrawing_is_one_op_and_the_browser_stops_looking() {
    let mut session = reader();
    allow(&mut session, "op-d", T0 + 3.0, true, r#"["youtube.com"]"#, 30);
    allow(&mut session, "op-e", T0 + 4.0, false, "[]", 30);
    assert!(!brain_wire::may_notice_drift(&session, "youtube.com"));
    assert_eq!(
        brain_wire::drift_notice(&session, "youtube.com", 90, T0 + 120.0 * DAY).expect("ok"),
        "null"
    );
    assert_eq!(json(&brain_wire::drifting(&session).expect("ok"))["granted"], false);
}

#[test]
fn a_setting_nobody_chose_is_refused_not_repaired() {
    let bad = |places: &str, minutes: u32| {
        brain_wire::drifting_allowed_op("op", T0, true, places, minutes).is_err()
    };
    assert!(bad("[]", 30), "granting nothing");
    assert!(bad(r#"["youtube"]"#, 30), "a word that is not a host");
    assert!(bad(r#"["youtube.com"]"#, 5), "a wait under ten minutes");
    assert!(bad(r#"["youtube.com"]"#, 600), "a wait over two hours");
    assert!(bad("not json", 30));
    let thirteen: Vec<String> = (0..13).map(|i| format!("\"site{i}.com\"")).collect();
    assert!(bad(&format!("[{}]", thirteen.join(",")), 30), "more than twelve");
    // Withdrawing needs none of it.
    assert!(brain_wire::drifting_allowed_op("op", T0, false, "[]", 0).is_ok());
    // A duplicate, however it was written, is kept once.
    let op = json(
        &brain_wire::drifting_allowed_op(
            "op",
            T0,
            true,
            r#"["x.com", "https://x.com/home"]"#,
            30,
        )
        .expect("builds"),
    );
    assert_eq!(op["kind"]["places"], serde_json::json!(["x.com"]));
}
