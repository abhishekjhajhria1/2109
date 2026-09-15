//! Moving a capture through the queue, as every surface now builds it.
//!
//! The extension wrote this op by hand until the phone needed it too. These are
//! the two properties a hand-written copy had no way to keep: the state is one
//! the queue has, and the op it builds is one the core folds.

use brain_core::ids::CaptureId;
use brain_core::op::TriageState;
use brain_core::session::Session;

fn saved(session: &mut Session) {
    let op = brain_wire::capture_saved_op(
        "op-save",
        1_000.0,
        "cap-1",
        "https://example.test/1",
        "One",
        "article",
        "hash-1",
        400,
        None,
    )
    .expect("a capture builds");
    brain_wire::append(session, &op).expect("it records");
}

#[test]
fn a_triage_the_core_builds_moves_the_capture() {
    let mut session = Session::new();
    saved(&mut session);

    let op = brain_wire::capture_triaged_op("op-t", 2_000.0, "cap-1", "archived")
        .expect("archived is a place in the queue");
    brain_wire::append(&mut session, &op).expect("it records");

    let item = session.library().item(&CaptureId::new("cap-1")).expect("still there");
    assert_eq!(item.state, TriageState::Archived);
}

#[test]
fn a_place_the_queue_does_not_have_is_refused_by_name() {
    for bad in ["deleted", "Archived", ""] {
        let why = brain_wire::capture_triaged_op("op-t", 0.0, "cap-1", bad)
            .expect_err("not a place in the queue");
        assert!(why.contains("inbox, later or archived"), "{why}");
    }
}
