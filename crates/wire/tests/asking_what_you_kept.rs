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

const CLAUDE: &str = r#"{"dialect":"anthropic","base_url":"https://api.anthropic.com","model":"claude-haiku-4-5-20251001"}"#;

#[test]
fn your_own_ai_words_it_only_with_the_grant_and_only_from_what_is_cited() {
    let mut session = kept();
    record(&mut session, brain_wire::note_created_op("op-x", NOW - 5.0, "note-2"));
    record(
        &mut session,
        brain_wire::block_upserted_op(
            "op-y",
            NOW - 4.0,
            "note-2",
            "b-9",
            None,
            0,
            "A private line about the weekend plans with family.",
        ),
    );
    let question = "what is my GMAT application number?";
    let refused = brain_wire::ai::ask(&session, question, CLAUDE, NOW);
    assert!(refused.is_err(), "no grant, no call");
    assert_eq!(ask(&session, question)["lend"], false);

    record(&mut session, brain_wire::asking_allowed_op("op-g", NOW - 1.0, true));
    assert_eq!(ask(&session, question)["lend"], true);
    let call = brain_wire::ai::ask(&session, question, CLAUDE, NOW).expect("builds");
    assert!(call.contains("GM-48213"), "the cited passage goes: {call}");
    assert!(!call.contains("weekend"), "nothing uncited goes");
    assert!(call.contains("\"purpose\":\"ask\""), "{call}");

    let nothing = brain_wire::ai::ask(&session, "when is the CAT exam?", CLAUDE, NOW);
    assert!(nothing.is_err(), "nothing cited, nothing to word");

    let answered = brain_wire::ai::answer(
        &session,
        "ask",
        "anthropic",
        200,
        r#"{"content":[{"type":"text","text":"It is GM-48213."}],"usage":{"input_tokens":90,"output_tokens":8}}"#,
    )
    .expect("an answer");
    assert!(answered.contains("GM-48213"));
}
