//! ADR-0057 at the boundary, which is where it has to hold.
//!
//! An op cannot be taken back out of an append-only log, so the check that
//! matters is the one made *before* an op exists. These tests drive the same
//! functions the C and WASM boundaries call: nothing about how somebody studies
//! reaches the log before they allowed it, and it stops the moment they take
//! it back.

use brain_core::Session;

fn append(session: &mut Session, json: &str) {
    brain_wire::append(session, json).expect("appends");
}

fn allow(session: &mut Session, granted: bool, at_ms: f64) {
    let op = brain_wire::observing_allowed_op(&format!("op-allow-{at_ms}"), at_ms, granted)
        .expect("builds");
    append(session, &op);
}

fn with_card() -> Session {
    let mut session = Session::new();
    let card =
        brain_wire::card_created_op("op-card", 1_000.0, "card-1", "quant/ratio", "q", "a")
            .expect("builds");
    append(&mut session, &card);
    session
}

/// The review op a surface would write for one answer, pause and voice included.
fn reviewed(session: &Session) -> serde_json::Value {
    let built = brain_wire::review_ops_observed(
        session,
        "op-review",
        2_000.0,
        "card-1",
        3,
        4_000,
        Some(1_500),
        Some("voice"),
    )
    .expect("builds");
    let ops: Vec<serde_json::Value> = serde_json::from_str(&built).expect("an array of ops");
    ops.last().expect("a review").clone()
}

#[test]
fn a_review_carries_no_observation_until_the_reader_allowed_it() {
    let op = reviewed(&with_card());
    let kind = &op["kind"];

    assert_eq!(kind["op"], "card_reviewed");
    assert!(kind.get("revealed_ms").is_none(), "the pause leaked into the log: {op}");
    assert!(kind.get("via").is_none(), "the voice leaked into the log: {op}");
}

#[test]
fn once_allowed_the_pause_and_the_voice_are_recorded() {
    let mut session = with_card();
    allow(&mut session, true, 1_500.0);
    let op = reviewed(&session);

    assert_eq!(op["kind"]["revealed_ms"], 1_500);
    assert_eq!(op["kind"]["via"], "voice");
}

#[test]
fn a_visit_is_refused_before_it_can_enter_the_log_and_again_once_withdrawn() {
    let mut session = Session::new();
    assert!(!brain_wire::may_observe(&session));
    assert!(brain_wire::place_visited_op(&session, "op-v1", 1_000.0, "map").is_err());

    allow(&mut session, true, 1_500.0);
    assert!(brain_wire::may_observe(&session));
    let visit =
        brain_wire::place_visited_op(&session, "op-v2", 2_000.0, "map").expect("allowed");
    append(&mut session, &visit);

    allow(&mut session, false, 3_000.0);
    assert!(
        brain_wire::place_visited_op(&session, "op-v3", 4_000.0, "map").is_err(),
        "taking it back has to stop it at once, not at the next launch"
    );
    assert!(brain_wire::review_left_op(&session, "op-l", 4_000.0, 8, 2).is_err());
}

#[test]
fn a_review_finished_is_not_a_review_left() {
    let mut session = Session::new();
    allow(&mut session, true, 1_000.0);
    assert!(brain_wire::review_left_op(&session, "op-l", 2_000.0, 10, 0).is_err());
    assert!(brain_wire::review_left_op(&session, "op-l", 2_000.0, 7, 3).is_ok());
}

#[test]
fn an_unknown_place_or_answer_mode_is_refused_rather_than_guessed() {
    let mut session = with_card();
    allow(&mut session, true, 1_500.0);
    assert!(brain_wire::place_visited_op(&session, "op-v", 2_000.0, "settings").is_err());
    assert!(brain_wire::review_ops_observed(
        &session,
        "op-r",
        2_000.0,
        "card-1",
        3,
        4_000,
        None,
        Some("telepathy"),
    )
    .is_err());
}

#[test]
fn adapting_is_on_until_the_reader_switches_it_off() {
    // ADR-0056: a preference, not a consent, so the reply says `true` for a
    // reader who has never been asked - and the op is what turns it off.
    let reply = |session: &Session| -> serde_json::Value {
        serde_json::from_str(&brain_wire::usage(session).expect("answers")).expect("json")
    };
    let mut session = Session::new();
    assert_eq!(reply(&session)["adapting"], true);

    let off = brain_wire::adapting_allowed_op("op-plain", 1_000.0, false).expect("builds");
    append(&mut session, &off);
    assert_eq!(reply(&session)["adapting"], false);
    assert_eq!(reply(&session)["sitting"], serde_json::Value::Null);
}

#[test]
fn the_usage_reply_says_nothing_for_somebody_who_said_no() {
    let reply: serde_json::Value =
        serde_json::from_str(&brain_wire::usage(&Session::new()).expect("answers"))
            .expect("json");
    assert_eq!(reply["observing"], false);
    assert_eq!(reply["noticed"], serde_json::json!([]));
    assert_eq!(reply["sitting"], serde_json::Value::Null);
}
