//! Two devices, one server, through the boundary a surface actually calls.
//!
//! # Why this file exists
//!
//! The sync protocol was written, tested and correct. The routes were written,
//! tested and correct. And no surface could answer the one question standing
//! between them - *which of my ops has the server not seen?* - so the protocol
//! and the routes had never been on opposite ends of the same wire.
//!
//! The trap these tests pin down is that this app numbers its own log. It has
//! to: a review must change the queue while the phone is in a tunnel, and
//! recording mints a position. So the server's #5 and this device's #5 are
//! different ops, and a pull that honoured the number it arrived with would put
//! one reader's op on top of another's. An op's *id* is its identity here.

use brain_core::log::OpLog;
use brain_core::session::Session;
use brain_core::sync::{Push, Server};
use brain_core::{Op, PendingOp};

const AT: f64 = 1_700_000_000_000.0;

/// A capture op, built the way a surface builds one.
fn capture(n: u32) -> String {
    brain_wire::capture_saved_op(
        &format!("op-{n}"),
        AT + f64::from(n),
        &format!("cap-{n}"),
        &format!("https://example.test/{n}"),
        "Something saved",
        "article",
        &format!("hash-{n}"),
        600,
        None,
    )
    .expect("a capture op builds")
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

/// What `ops_since` gives back, decoded.
fn since(session: &Session, after: u64, limit: usize) -> serde_json::Value {
    serde_json::from_str(&brain_wire::ops_since(session, after, limit).expect("a page"))
        .expect("json")
}

#[test]
fn a_device_can_say_which_ops_a_server_has_not_seen() {
    let mut phone = Session::new();
    for n in 0..3 {
        record(&mut phone, &capture(n));
    }

    let page = since(&phone, 0, 0);
    assert_eq!(page["ops"].as_array().expect("ops").len(), 3);
    assert_eq!(page["head"], 3);
    assert_eq!(page["more"], false);

    // And after pushing the first two, only the third is outstanding.
    let rest = since(&phone, 2, 0);
    assert_eq!(rest["ops"].as_array().expect("ops").len(), 1);
    assert_eq!(rest["ops"][0]["id"], "op-2");
}

#[test]
fn a_page_says_when_there_is_another_one() {
    // A caller that ignored `more` would push one page, believe it was done,
    // and leave everything past the boundary on the device forever.
    let mut phone = Session::new();
    for n in 0..5 {
        record(&mut phone, &capture(n));
    }

    let page = since(&phone, 0, 2);
    assert_eq!(page["ops"].as_array().expect("ops").len(), 2);
    assert_eq!(page["more"], true);

    let last = since(&phone, 4, 2);
    assert_eq!(last["more"], false);
}

#[test]
fn what_a_device_pushes_is_what_the_server_accepts() {
    // The shapes either side of the wire. `ops_since` emits committed ops and
    // the server takes pending ones; the sequence number is simply ignored,
    // which is correct because the server assigns its own. If that ever stops
    // being true this test fails rather than a user's push silently 400ing.
    let mut phone = Session::new();
    for n in 0..3 {
        record(&mut phone, &capture(n));
    }

    let page = since(&phone, 0, 0);
    let ops: Vec<PendingOp> =
        serde_json::from_value(page["ops"].clone()).expect("the server can read these");

    let mut server = Server::new(brain_core::log::MemoryLog::new());
    let result = server
        .push(Push { ops, schema: brain_core::SCHEMA_VERSION })
        .expect("the server takes them");

    assert_eq!(result.accepted(), 3);
    assert_eq!(result.duplicates(), 0);
    assert_eq!(server.log().head().get(), 3);
}

#[test]
fn a_pushed_op_that_comes_back_is_not_stored_twice() {
    // The commonest real sequence: a device pushes, then pulls a range that
    // includes what it just sent. Getting this wrong doubles every review the
    // reader did on the device that pushed first.
    let mut phone = Session::new();
    record(&mut phone, &capture(0));
    record(&mut phone, &capture(1));

    let page = since(&phone, 0, 0);
    let returned = serde_json::to_string(&page["ops"]).expect("json");

    let merged: serde_json::Value =
        serde_json::from_str(&brain_wire::merge(&mut phone, &returned).expect("a merge"))
            .expect("json");

    assert_eq!(merged["merged"], 0, "nothing new came back");
    assert_eq!(merged["ops"].as_array().expect("ops").len(), 0);
    assert_eq!(phone.op_count(), 2, "the log did not grow");
}

#[test]
fn an_op_from_another_device_lands_at_a_local_position_not_the_one_it_carried() {
    // The trap. The laptop's op is #1 in the laptop's log; the phone already
    // has a #1 of its own. Honouring the incoming number would drop the
    // laptop's op on top of the phone's, and nothing would ever report it.
    let mut phone = Session::new();
    record(&mut phone, &capture(0));

    let mut laptop = Session::new();
    record(&mut laptop, &capture(1));

    let from_laptop = serde_json::to_string(&since(&laptop, 0, 0)["ops"]).expect("json");
    assert!(from_laptop.contains("\"seq\":1"), "the laptop numbered it 1");

    let merged: serde_json::Value =
        serde_json::from_str(&brain_wire::merge(&mut phone, &from_laptop).expect("a merge"))
            .expect("json");

    assert_eq!(merged["merged"], 1);
    assert_eq!(phone.op_count(), 2, "both ops survive");
    assert_eq!(merged["ops"][0]["seq"], 2, "renumbered into this log's order");
    assert_eq!(merged["ops"][0]["id"], "op-1", "and it is still the same op");
}

#[test]
fn merging_the_same_op_twice_is_free() {
    let mut phone = Session::new();
    let mut laptop = Session::new();
    record(&mut laptop, &capture(7));

    let ops = serde_json::to_string(&since(&laptop, 0, 0)["ops"]).expect("json");

    brain_wire::merge(&mut phone, &ops).expect("first merge");
    let again: serde_json::Value =
        serde_json::from_str(&brain_wire::merge(&mut phone, &ops).expect("second merge"))
            .expect("json");

    assert_eq!(again["merged"], 0);
    assert_eq!(phone.op_count(), 1);
}

#[test]
fn a_merged_review_actually_changes_what_is_due() {
    // The point of syncing at all. An op that arrives but does not reach the
    // projections is an op that was not synced, whatever the counter says.
    let bundle = r#"{"format":1,"concepts":[{"id":"c"}],
        "cards":[{"id":"k-1","concept":"c","prompt":"q","answer":"a"}],
        "exams":[{"id":"p","name":"P","concepts":[{"concept":"c","weight":"core"}]}]}"#;
    // Both on the path: with none, nothing new is asked (ADR-0158).
    let follow = |session: &mut Session, id: &str| {
        let op = brain_wire::exam_chosen_op(id, AT, "p").expect("an op");
        brain_wire::append(session, &op).expect("it records");
    };

    let mut laptop = Session::new();
    brain_wire::load_content(&mut laptop, bundle).expect("content loads");
    follow(&mut laptop, "op-path-laptop");
    let built = brain_wire::review_ops(&laptop, "op-r", AT, "k-1", 3, 4_000).expect("ops");
    for op in serde_json::from_str::<Vec<serde_json::Value>>(&built).expect("array") {
        record(&mut laptop, &op.to_string());
    }

    let mut phone = Session::new();
    brain_wire::load_content(&mut phone, bundle).expect("content loads");
    follow(&mut phone, "op-path-phone");
    assert_eq!(phone.due_cards(now()).len(), 1, "the phone has not answered it yet");

    let ops = serde_json::to_string(&since(&laptop, 0, 0)["ops"]).expect("json");
    brain_wire::merge(&mut phone, &ops).expect("a merge");

    let queue = phone.due_cards(now());
    assert!(
        queue.iter().all(|card| !card.is_new),
        "the answer from the laptop is the phone's answer too: {queue:#?}"
    );
    assert!(phone.knowledge().holds(&brain_core::ids::CardId::new("k-1")));
}

#[test]
fn an_empty_log_offers_nothing_and_says_so_calmly() {
    let page = since(&Session::new(), 0, 0);
    assert_eq!(page["ops"].as_array().expect("ops").len(), 0);
    assert_eq!(page["head"], 0);
    assert_eq!(page["more"], false);
}

#[test]
fn merging_something_that_is_not_ops_says_what_it_wanted() {
    let mut phone = Session::new();
    let why = brain_wire::merge(&mut phone, "{\"ops\": 3}").expect_err("refused");
    assert!(why.contains("not ops"), "{why}");
}

#[test]
fn a_committed_op_round_trips_through_the_wire_shape_unchanged() {
    // Guards the one silent failure available here: a field added to `Op` that
    // does not survive a push and a pull would lose data with no error at all.
    let mut phone = Session::new();
    record(&mut phone, &capture(3));

    let page = since(&phone, 0, 0);
    let there: Op = serde_json::from_value(page["ops"][0].clone()).expect("an op");
    let back = serde_json::to_value(&there).expect("json");

    assert_eq!(back, page["ops"][0]);
}

fn now() -> brain_core::time::Now {
    brain_core::time::Now::at(brain_core::time::Timestamp::from_millis(AT as i64))
}
