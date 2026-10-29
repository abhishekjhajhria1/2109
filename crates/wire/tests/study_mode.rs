//! Study mode (ADR-0128): off until the reader allows it; once allowed, only
//! a block of study offers it, the study nudge carries the block's end, and
//! nothing in the plan ever starts it - that is always the reader's tap.

use brain_core::session::Session;
use serde_json::Value;

/// Sunday 1 November 2026, 06:00 UTC.
const NOW: f64 = 20_758.0 * 86_400_000.0 + 6.0 * 3_600_000.0;

fn record(session: &mut Session, op: Result<String, String>) {
    brain_wire::append(session, &op.expect("op")).expect("records");
}

fn studying() -> Session {
    let bundle = std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../content/gmat-quant.json"
    ))
    .expect("the bundle");
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle).expect("loads");
    record(&mut session, brain_wire::exam_chosen_op("op-e", NOW - 1.0, "gmat"));
    record(
        &mut session,
        brain_wire::routine_set_op("op-r", NOW - 1.0, "mon,tue,wed,thu,fri,sat,sun", 18, 60),
    );
    session
}

fn day(session: &Session) -> Value {
    serde_json::from_str(&brain_wire::tasks::day(session, NOW, 0, "[]", -1).expect("ok"))
        .expect("json")
}

#[test]
fn it_is_off_until_allowed_then_offered_only_on_study() {
    let mut session = studying();
    let before = day(&session);
    assert_eq!(before["focus"], false);
    let blocks = before["blocks"].as_array().expect("blocks");
    assert!(!blocks.is_empty(), "{before}");
    assert!(blocks.iter().all(|b| b["focus"] == false), "never offered unasked");
    assert!(before["nudges"]
        .as_array()
        .expect("n")
        .iter()
        .all(|n| n["focus_until_ms"].is_null()));

    record(&mut session, brain_wire::focus_allowed_op("op-f", NOW - 1.0, true));
    let after = day(&session);
    assert_eq!(after["focus"], true);
    for block in after["blocks"].as_array().expect("blocks") {
        let study = matches!(block["kind"].as_str(), Some("review" | "learn"));
        assert_eq!(block["focus"], study, "{block}");
        let ends = block["starts_ms"].as_i64().expect("s")
            + block["minutes"].as_i64().expect("m") * 60_000;
        assert_eq!(block["ends_ms"].as_i64(), Some(ends));
    }
    for nudge in after["nudges"].as_array().expect("n") {
        if nudge["kind"] != "study" {
            assert!(nudge["focus_until_ms"].is_null(), "only the study nudge offers it");
        }
    }

    record(&mut session, brain_wire::focus_allowed_op("op-g", NOW, false));
    assert_eq!(day(&session)["focus"], false, "withdrawn is off");
}
