//! What Today's sky is told, across the wire (ADR-0092).
//!
//! Two fields, both drawn in the hero: `recall`, which the moon's lit share
//! is, and `season`, the solar term beside the date. Neither is composed by
//! a surface - a moon computed in Dart and another in the browser would be two
//! moons, and a term looked up twice is a term that can disagree on a boundary.

use brain_core::session::Session;
use serde_json::Value;

/// Saturday 26 September 2026, 00:00 UTC: four days into the Autumn Equinox.
const SAT_26_SEP: f64 = 1_790_380_800_000.0;
const HOUR: f64 = 3_600_000.0;

fn bundle() -> String {
    std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../content/gmat-quant.json"
    ))
    .expect("content/gmat-quant.json exists")
}

fn loaded() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle()).expect("the shipped content loads");
    session
}

fn today(session: &Session, at: f64) -> Value {
    serde_json::from_str(&brain_wire::today(session, at).expect("today")).expect("json")
}

fn record(session: &mut Session, op: Result<String, String>) {
    brain_wire::append(session, &op.expect("an op")).expect("it records");
}

#[test]
fn with_no_path_there_is_no_moon_but_there_is_still_a_season() {
    let answer = today(&loaded(), SAT_26_SEP);
    assert!(answer["recall"].is_null(), "a moon over no path is about nothing: {answer}");
    assert_eq!(answer["season"], "Autumn Equinox");
}

#[test]
fn the_moon_is_new_on_day_one_and_waxes_with_the_first_answer() {
    let mut session = loaded();
    record(&mut session, brain_wire::exam_chosen_op("op-gmat", SAT_26_SEP, "gmat"));
    assert_eq!(today(&session, SAT_26_SEP)["recall"], 0.0, "a path, nothing answered");

    let concept = session.scope().into_keys().next().expect("gmat covers something");
    record(
        &mut session,
        brain_wire::card_created_op(
            "op-card",
            SAT_26_SEP,
            "mine-1",
            concept.as_str(),
            "q",
            "a",
        ),
    );
    record(
        &mut session,
        brain_wire::card_reviewed_op("op-good", SAT_26_SEP, "mine-1", 3, 4_000),
    );

    let after = today(&session, SAT_26_SEP + HOUR)["recall"].as_f64().expect("a share");
    assert!(after > 0.0 && after < 0.2, "one concept of a whole exam is a sliver: {after}");
}

#[test]
fn the_term_changes_at_its_instant_whatever_the_time_zone() {
    // 23 Sep 2026 00:05:09 UTC. The core is handed an instant and answers the
    // term that instant is in - so Delhi at 05:35 and Tokyo at 09:05 turn over
    // together, and neither can be a day out.
    let equinox = 1_790_121_909_000.0;
    let session = loaded();
    assert_eq!(today(&session, equinox - 1_000.0)["season"], "White Dew");
    assert_eq!(today(&session, equinox)["season"], "Autumn Equinox");
}

#[test]
fn the_landscape_grows_a_tree_and_lights_a_lantern_for_one_answer() {
    // ADR-0094, through the boundary a phone calls: choosing a path draws its
    // mountain and a seed per concept; one answer grows one tree and lights
    // one lantern, on the reader's own day.
    let mut session = loaded();
    record(&mut session, brain_wire::exam_chosen_op("op-gmat", SAT_26_SEP, "gmat"));
    let scene = |session: &Session| -> Value {
        serde_json::from_str(
            &brain_wire::scene(session, SAT_26_SEP + HOUR, 330).expect("scene"),
        )
        .expect("json")
    };

    let before = scene(&session);
    assert_eq!(before["season"], "autumn");
    assert_eq!(before["peaks"].as_array().expect("peaks").len(), 1);
    let trees = before["trees"].as_array().expect("trees");
    assert_eq!(trees.len(), session.scope().len(), "a tree for every concept on the path");
    assert!(trees.iter().all(|t| t["stage"] == "unlit"), "day one is seeds");
    assert_eq!(before["lanterns"], 0);

    let concept = session.scope().into_keys().next().expect("gmat covers something");
    record(
        &mut session,
        brain_wire::card_created_op(
            "op-card",
            SAT_26_SEP,
            "mine-1",
            concept.as_str(),
            "q",
            "a",
        ),
    );
    record(
        &mut session,
        brain_wire::card_reviewed_op("op-good", SAT_26_SEP, "mine-1", 3, 4_000),
    );

    let after = scene(&session);
    let grown: Vec<&Value> = after["trees"]
        .as_array()
        .expect("trees")
        .iter()
        .filter(|t| t["stage"] != "unlit")
        .collect();
    assert_eq!(grown.len(), 1);
    assert_eq!(grown[0]["concept"], concept.as_str());
    assert_eq!(after["lanterns"], 1, "one card lights one");
    assert_eq!(after["work"]["answered"], 1);
}

#[test]
fn the_clouds_are_the_review_buttons_count_and_the_light_is_the_readers_clock() {
    // ADR-0095: a cloud per five cards due - the same count the review button
    // carries, because it is the same question - and the sky's colour the
    // hour on the reader's own clock.
    let mut session = loaded();
    record(&mut session, brain_wire::exam_chosen_op("op-gmat", SAT_26_SEP, "gmat"));
    let at = SAT_26_SEP + HOUR / 2.0;
    let scene: Value =
        serde_json::from_str(&brain_wire::scene(&session, at, 330).expect("scene"))
            .expect("json");
    let due = today(&session, at)["due_cards"].as_u64().expect("a count");
    assert!(due > 0, "a first day offers new cards");
    assert_eq!(scene["due"].as_u64(), Some(due));
    assert_eq!(
        scene["clouds"].as_u64(),
        Some(u64::from(brain_core::scene::clouds_for(due as u32)))
    );

    // 00:30 UTC is 06:00 in Delhi, first light; 09:30 in Tokyo, full day.
    assert_eq!(scene["light"]["phase"], "dawn");
    let tokyo: Value =
        serde_json::from_str(&brain_wire::scene(&session, at, 540).expect("scene"))
            .expect("json");
    assert_eq!(tokyo["light"]["phase"], "day");
    assert!(tokyo["light"]["sun"].as_f64().expect("degrees") > 30.0);
}
