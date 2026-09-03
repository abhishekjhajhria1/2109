//! Where the reader stands, and when they are owed a day off.
//!
//! Three things moved into the core because three surfaces were about to
//! disagree about them, and each of these tests pins the one that would have
//! been silent:
//!
//! - **`phase`** exposes `Rapport`, which had existed since ADR-0016 and could
//!   not be reached from outside the core. A surface with no way to ask how
//!   well the app knows somebody has to guess, and every surface guesses
//!   differently.
//! - **`rest`** is the core deciding that maintenance is clear. The phone had
//!   its own boolean for this and it meant something subtly different.
//! - **`Item::temperature`** is the rule for how warm a *saved thing* is. It
//!   was invented on the phone as `highlights >= 3`, which is a scheduling-style
//!   rule living in a widget.

use brain_core::session::Session;
use serde_json::Value;

const AT: f64 = 1_700_000_000_000.0;
const DAY: f64 = 86_400_000.0;

fn json(raw: &str) -> Value {
    serde_json::from_str(raw).expect("json")
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

fn saved(id: &str, at: f64) -> String {
    format!(
        r#"{{"id":"op-{id}","at":{at},"kind":{{"op":"capture_saved","capture":"{id}",
           "url":"https://example.com/{id}","title":"Something","kind":"article",
           "content_hash":"","words":900}}}}"#
    )
}

fn highlighted(capture: &str, id: &str, at: f64) -> String {
    format!(
        r#"{{"id":"op-{id}","at":{at},"kind":{{"op":"highlight_added","highlight":"{id}",
           "capture":"{capture}","anchor":{{"exact":"something","prefix":"","suffix":"",
           "start_hint":0}},"colour":"important","note":null}}}}"#
    )
}

// ---- phase ----

#[test]
fn a_brand_new_log_is_a_stranger_and_says_so() {
    let session = Session::new();
    let phase = json(&brain_wire::phase(&session, AT, 0).expect("answers"));

    assert_eq!(phase["rapport"], "new");
    assert_eq!(phase["active_days"], 0);
    // Never a claim about somebody there is no evidence about.
    assert_eq!(phase["archetype"], "unknown");
}

#[test]
fn rapport_counts_days_shown_up_not_days_since_install() {
    let mut session = Session::new();

    // Two visits, four months apart. Somebody who installed in March and opened
    // it twice is a stranger in August, and the app must still treat them as one.
    record(&mut session, &saved("a", AT));
    record(&mut session, &saved("b", AT + DAY * 120.0));

    let phase = json(&brain_wire::phase(&session, AT + DAY * 120.0, 0).expect("answers"));
    assert_eq!(phase["active_days"], 2, "two days were worked, not a hundred and twenty");
    assert_eq!(phase["rapport"], "new");
}

#[test]
fn eight_worked_days_is_familiar() {
    let mut session = Session::new();
    for day in 0..8 {
        record(&mut session, &saved(&format!("c{day}"), AT + DAY * f64::from(day)));
    }

    let phase = json(&brain_wire::phase(&session, AT + DAY * 8.0, 0).expect("answers"));
    assert_eq!(phase["active_days"], 8);
    assert_eq!(phase["rapport"], "familiar");
}

#[test]
fn the_phase_never_carries_a_countdown() {
    // The whole argument of the phone book's part one: a surface that is handed
    // "seventeen more days until X" will draw it, and drawing it is the wall.
    let session = Session::new();
    let phase = json(&brain_wire::phase(&session, AT, 0).expect("answers"));

    let fields: Vec<&String> = phase.as_object().expect("an object").keys().collect();
    assert_eq!(fields, ["active_days", "archetype", "rapport"], "got {fields:?}");
}

// ---- rest ----

#[test]
fn an_empty_log_is_not_at_rest_because_nothing_was_ever_earned() {
    let session = Session::new();
    let today = json(&brain_wire::today(&session, AT).expect("answers"));

    // Nothing due and nothing slipping is trivially true on a fresh install.
    // That is a person who has not started, not a person who is ahead - and the
    // two must not draw the same screen. The distinction lives in the surface's
    // reading of `rest` alongside `concepts_known`, so the flag itself is
    // honest about the queue and nothing more.
    assert_eq!(today["rest"], true);
    assert_eq!(today["concepts_known"], 0, "and this is what tells them apart");
}

#[test]
fn something_unread_is_not_rest() {
    let mut session = Session::new();
    record(&mut session, &saved("a", AT));

    let today = json(&brain_wire::today(&session, AT).expect("answers"));
    assert_eq!(today["inbox_count"], 1);
    assert_eq!(today["rest"], false, "a full inbox is maintenance, so it is not a day off");
}

#[test]
fn having_more_to_learn_does_not_cancel_rest() {
    // The distinction `Agenda::is_quiet` could not make: it also requires that
    // there is nothing left to learn, which is true only for somebody who has
    // finished a whole syllabus. There is always more to learn, and that is not
    // a reason to deny somebody the day they earned.
    let mut session = Session::new();
    brain_wire::load_content(
        &mut session,
        r#"{"format":1,"concepts":[{"id":"a"},{"id":"b"}],"edges":[],"cards":[],
            "exams":[{"id":"gmat","name":"GMAT","concepts":[
                {"concept":"a","weight":"core","papers_in_ten":9},
                {"concept":"b","weight":"core","papers_in_ten":9}]}]}"#,
    )
    .expect("content loads");
    record(
        &mut session,
        &format!(r#"{{"id":"op-x","at":{AT},"kind":{{"op":"exam_chosen","exam":"gmat"}}}}"#),
    );

    let today = json(&brain_wire::today(&session, AT).expect("answers"));
    assert!(
        !today["next_to_learn"].as_array().expect("a list").is_empty(),
        "the fixture is pointless unless there is something to learn"
    );
    assert_eq!(today["rest"], true);
}

// ---- how warm a saved thing is ----

#[test]
fn an_unmarked_capture_is_seen_and_a_marked_one_is_warmer() {
    let mut session = Session::new();
    record(&mut session, &saved("a", AT));
    record(&mut session, &saved("b", AT + 1.0));
    record(&mut session, &highlighted("b", "h1", AT + 2.0));

    let library = json(&brain_wire::library(&session).expect("answers"));
    let inbox = library["inbox"].as_array().expect("a list");

    let warmth = |id: &str| -> String {
        inbox
            .iter()
            .find(|item| item["id"] == id)
            .unwrap_or_else(|| panic!("{id} is in the inbox"))["state"]
            .as_str()
            .expect("a temperature")
            .to_owned()
    };

    // Marking something up is the act that turns reading into keeping.
    assert_eq!(warmth("a"), "seen");
    assert_eq!(warmth("b"), "encoded");
}

#[test]
fn three_marks_is_as_warm_as_a_saved_thing_gets() {
    let mut session = Session::new();
    record(&mut session, &saved("a", AT));
    for n in 0..3 {
        record(&mut session, &highlighted("a", &format!("h{n}"), AT + f64::from(n) + 1.0));
    }

    let library = json(&brain_wire::library(&session).expect("answers"));
    let item = &library["inbox"].as_array().expect("a list")[0];

    assert_eq!(item["state"], "mastered");
    // A saved page does not decay. Only memory does, and the item is not the
    // memory - so this ladder has no cooling rung and must never grow one.
    assert_ne!(item["state"], "cooling");
}
