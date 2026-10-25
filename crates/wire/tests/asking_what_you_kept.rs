//! Asking what you kept (ADR-0129): a question is answered with the reader's
//! own passage and where it came from; a search is not a question; and when
//! nothing kept says it, the answer says so and invents nothing.

use brain_core::session::Session;
use serde_json::Value;

const NOW: f64 = 1_792_384_200_000.0;

fn record(session: &mut Session, op: Result<String, String>) {
    brain_wire::append(session, &op.expect("op")).expect("records");
}

fn ask(session: &Session, question: &str) -> Value {
    serde_json::from_str(&brain_wire::finding::ask(session, question, NOW).expect("ok"))
        .expect("json")
}

fn kept() -> Session {
    let mut session = Session::new();
    record(&mut session, brain_wire::note_created_op("op-n", NOW - 9.0, "note-1"));
    record(&mut session, brain_wire::note_titled_op("op-t", NOW - 8.0, "note-1", "Applying"));
    record(
        &mut session,
        brain_wire::block_upserted_op(
            "op-b",
            NOW - 7.0,
            "note-1",
            "b-1",
            None,
            0,
            "My GMAT application number is GM-48213, from the confirmation email.",
        ),
    );
    record(
        &mut session,
        brain_wire::block_upserted_op(
            "op-c",
            NOW - 6.0,
            "note-1",
            "b-2",
            None,
            1,
            "Bring two pencils to the centre.",
        ),
    );
    session
}

#[test]
fn a_question_is_answered_with_your_own_words_and_where_they_are() {
    let session = kept();
    let answer = ask(&session, "what is my GMAT application number?");
    assert_eq!(answer["asking"], true);
    assert_eq!(answer["said"], "From your notes.");
    let cited = answer["cited"].as_array().expect("cited");
    assert_eq!(cited.len(), 1, "one note, cited once: {answer}");
    assert_eq!(cited[0]["kind"], "note");
    assert_eq!(cited[0]["id"], "note-1", "an id that exists");
    assert!(cited[0]["passage"].as_str().expect("p").contains("GM-48213"), "{answer}");
}

#[test]
fn a_search_is_not_a_question_and_nothing_is_never_filled_in() {
    let session = kept();
    let search = ask(&session, "pencils");
    assert_eq!(search["asking"], false);
    assert!(search["cited"].as_array().expect("c").is_empty());

    let nothing = ask(&session, "when is the CAT exam?");
    assert_eq!(nothing["asking"], true);
    assert_eq!(nothing["said"], "Nothing you kept says that yet.");
    assert!(nothing["cited"].as_array().expect("c").is_empty());
}
