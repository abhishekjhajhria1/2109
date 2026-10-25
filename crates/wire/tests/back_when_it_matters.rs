//! One of the reader's own things, back when it matters (ADR-0130): a note
//! about the next concept on their path is brought back with the reason, and
//! one put away is not.

use brain_core::ids::ConceptId;
use brain_core::session::Session;
use serde_json::Value;

const NOW: f64 = 1_792_384_200_000.0;

fn record(session: &mut Session, op: Result<String, String>) {
    brain_wire::append(session, &op.expect("op")).expect("records");
}

fn loaded() -> Session {
    let bundle = std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../content/gmat-quant.json"
    ))
    .expect("the bundle");
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle).expect("loads");
    session
}

fn back(session: &Session) -> Value {
    serde_json::from_str(&brain_wire::sources::resurface(session, NOW).expect("ok"))
        .expect("json")
}

#[test]
fn a_note_about_what_is_next_comes_back_and_one_put_away_does_not() {
    let mut session = loaded();
    assert!(back(&session).is_null(), "nothing of the reader's yet");
    record(&mut session, brain_wire::exam_chosen_op("op-e", NOW - 1.0, "gmat"));
    let next: ConceptId = session
        .agenda(brain_core::time::Now::at(brain_core::time::Timestamp::from_millis(NOW as i64)))
        .next_to_learn
        .first()
        .cloned()
        .expect("something is next");
    let name = session.lexicon().title(&next);

    record(&mut session, brain_wire::note_created_op("op-n", NOW - 1.0, "note-1"));
    record(
        &mut session,
        brain_wire::block_upserted_op(
            "op-b",
            NOW - 1.0,
            "note-1",
            "b-1",
            None,
            0,
            &format!("{name} - the trick"),
        ),
    );
    let found = back(&session);
    assert_eq!(found["kind"], "note", "{found}");
    assert_eq!(found["id"], "note-1");
    assert_eq!(found["concept"], next.as_str());
    assert!(found["why"].as_str().expect("why").ends_with("next on your path"), "{found}");

    record(&mut session, brain_wire::note_archived_op("op-a", NOW, "note-1", true));
    assert!(back(&session).is_null(), "a note put away stays away");
}
