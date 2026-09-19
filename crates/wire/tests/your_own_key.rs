//! A reader's own key, end to end short of the network (ADR-0070).
//!
//! Everything a surface does with a provider except open the socket: what it
//! is told to send, where the key goes, what comes back and what may be shown.
//! The two properties that matter most are absences - no key anywhere in what
//! the core builds, and no key over plain http to a stranger - so both are
//! asserted as absences.

use brain_core::op::AiPurpose;
use brain_core::session::Session;
use brain_core::time::{Now, Timestamp};
use serde_json::Value;

/// Two concepts, one resting on the other, each with the syllabus's own words.
const CONTENT: &str = r#"{
  "format": 1,
  "about": "Two concepts, one resting on the other.",
  "concepts": [
    {"id": "prob/conditional", "title": "Conditional probability", "aliases": [],
     "explanation": "The chance of one thing, given that another has happened."},
    {"id": "prob/bayes", "title": "Bayes' theorem", "aliases": ["bayes"],
     "explanation": "Turns the chance of the evidence given a cause into the chance of the cause given the evidence."}
  ],
  "edges": [{"from": "prob/conditional", "to": "prob/bayes", "kind": "requires"}],
  "cards": [],
  "exams": []
}"#;

const GEMINI: &str = r#"{"dialect":"openai","base_url":"https://generativelanguage.googleapis.com/v1beta/openai/","model":"gemini-2.5-flash"}"#;
const CLAUDE: &str = r#"{"dialect":"anthropic","base_url":"https://api.anthropic.com","model":"claude-haiku-4-5-20251001"}"#;

fn loaded() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, CONTENT).expect("the fixture loads");
    session
}

fn json(text: &str) -> Value {
    serde_json::from_str(text).expect("valid JSON")
}

/// The body a call would POST, parsed.
fn body(call: &Value) -> Value {
    json(call["request"]["body"].as_str().expect("the body travels as a string"))
}

fn endpoint(base_url: &str) -> String {
    serde_json::json!({ "dialect": "openai", "base_url": base_url, "model": "m" }).to_string()
}

// ---- what is sent ----

#[test]
fn an_explanation_is_a_request_the_surface_only_has_to_sign() {
    let session = loaded();
    let call = json(
        &brain_wire::ai::explain(&session, "prob/bayes", CLAUDE, 1_000.0).expect("builds"),
    );

    assert_eq!(call["purpose"], "explain_deeper");
    assert_eq!(call["request"]["url"], "https://api.anthropic.com/v1/messages");
    assert_eq!(call["request"]["key"]["header"], "x-api-key");
    assert_eq!(call["request"]["key"]["prefix"], "");

    let sent = body(&call);
    assert_eq!(sent["model"], "claude-haiku-4-5-20251001");
    assert!(sent["system"].as_str().expect("a system prompt").contains("trust=\"none\""));

    let said = sent["messages"][0]["content"].as_str().expect("one user turn");
    assert!(said.contains("this is about: Bayes' theorem (prob/bayes)"), "{said}");
    assert!(
        said.contains("not yet solid underneath it: Conditional probability (prob/conditional)"),
        "the foundation nobody has built yet is named, so the answer can say learn it first: {said}"
    );
    assert!(
        said.contains("Turns the chance of the evidence"),
        "grounded in the syllabus: {said}"
    );
}

#[test]
fn one_shape_serves_gemini_openrouter_openai_and_a_model_on_this_computer() {
    let session = loaded();
    let call = json(
        &brain_wire::ai::explain(&session, "prob/bayes", GEMINI, 1_000.0).expect("builds"),
    );

    assert_eq!(
        call["request"]["url"],
        "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions",
        "a trailing slash on the address does not become two"
    );
    assert_eq!(call["request"]["key"]["header"], "authorization");
    assert_eq!(call["request"]["key"]["prefix"], "Bearer ");

    let sent = body(&call);
    assert_eq!(sent["messages"][0]["role"], "system");
    assert_eq!(sent["messages"][1]["role"], "user");
    assert!(
        sent.get("max_tokens").is_none(),
        "OpenAI's newer models refuse max_tokens outright"
    );

    let ollama =
        r#"{"dialect":"openai","base_url":"http://localhost:11434/v1","model":"llama3.2"}"#;
    assert!(brain_wire::ai::explain(&session, "prob/bayes", ollama, 1_000.0).is_ok());
}

#[test]
fn an_anthropic_address_given_with_its_version_is_not_doubled() {
    let session = loaded();
    let with_version =
        r#"{"dialect":"anthropic","base_url":"https://api.anthropic.com/v1/","model":"m"}"#;
    let call = json(
        &brain_wire::ai::explain(&session, "prob/bayes", with_version, 0.0).expect("builds"),
    );
    assert_eq!(call["request"]["url"], "https://api.anthropic.com/v1/messages");
}

#[test]
fn nothing_the_core_builds_has_a_place_for_a_key_but_the_one_it_names() {
    let session = loaded();

    for provider in [CLAUDE, GEMINI] {
        let text =
            brain_wire::ai::explain(&session, "prob/bayes", provider, 1_000.0).expect("builds");
        let call = json(&text);

        let headers: Vec<String> = call["request"]["headers"]
            .as_array()
            .expect("headers")
            .iter()
            .map(|pair| pair[0].as_str().expect("a name").to_ascii_lowercase())
            .collect();
        assert!(
            !headers.iter().any(|name| name == "authorization" || name == "x-api-key"),
            "the key's header is left for the surface to set: {headers:?}"
        );

        for shaped_like_a_key in ["sk-ant", "sk-proj", "AIzaSy", "sb_secret"] {
            assert!(!text.contains(shaped_like_a_key), "{shaped_like_a_key} in {text}");
        }
    }
}

#[test]
fn a_key_never_crosses_the_internet_unencrypted() {
    for refused in [
        "http://api.openai.com/v1",
        "http://8.8.8.8/v1",
        "http://172.32.0.1/v1",
        "http://192.169.1.1/v1",
        "ftp://example.test/v1",
        "api.openai.com/v1",
        "https://api.openai.com@evil.example/v1",
        "https:///v1",
    ] {
        assert!(
            brain_wire::ai::endpoint(&endpoint(refused)).is_err(),
            "{refused} was let through"
        );
    }

    for allowed in [
        "https://api.openai.com/v1",
        "http://localhost:11434/v1",
        "http://127.0.0.1:8080/v1",
        "http://10.0.0.5/v1",
        "http://172.20.0.2/v1",
        "http://192.168.1.20:11434/v1",
        "http://[::1]:11434/v1",
        "http://studio.local:1234/v1",
    ] {
        assert!(brain_wire::ai::endpoint(&endpoint(allowed)).is_ok(), "{allowed} was refused");
    }
}

#[test]
fn an_endpoint_is_checked_before_a_key_is_kept_for_it() {
    let kept = json(&brain_wire::ai::check(GEMINI).expect("passes"));
    assert_eq!(
        kept["base_url"], "https://generativelanguage.googleapis.com/v1beta/openai",
        "kept as the core will use it, with the trailing slash gone"
    );
    assert_eq!(kept["dialect"], "openai");
    assert_eq!(kept["model"], "gemini-2.5-flash");

    let why =
        brain_wire::ai::check(&endpoint("http://api.openai.com/v1")).expect_err("refused");
    assert!(why.contains("unencrypted"), "the reason is one a person can act on: {why}");
}

#[test]
fn a_model_has_to_be_named() {
    let unnamed = r#"{"dialect":"openai","base_url":"https://api.openai.com/v1","model":"  "}"#;
    let why = brain_wire::ai::endpoint(unnamed).expect_err("no model");
    assert!(why.contains("model"), "{why}");
}

#[test]
fn a_concept_the_content_does_not_have_is_refused_by_name() {
    let why =
        brain_wire::ai::explain(&loaded(), "prob/nope", GEMINI, 0.0).expect_err("unknown");
    assert!(why.contains("prob/nope"), "{why}");
}

#[test]
fn a_capture_note_is_grounded_in_the_concept_its_title_names() {
    let mut session = loaded();
    let saved = brain_wire::capture_saved_op(
        "op-save",
        1_000.0,
        "cap-1",
        "https://example.test/bayes",
        "A visual guide to Bayes' theorem",
        "article",
        "hash-1",
        400,
        None,
    )
    .expect("a capture builds");
    brain_wire::append(&mut session, &saved).expect("it records");

    let call = json(
        &brain_wire::ai::capture_note(&session, "cap-1", GEMINI, 2_000.0).expect("builds"),
    );
    assert_eq!(call["purpose"], "summarise");

    let said = body(&call)["messages"][1]["content"].as_str().expect("a user turn").to_owned();
    assert!(
        said.contains("this is about: Bayes' theorem (prob/bayes)"),
        "the core named the concept, so the note can state it rather than guess it: {said}"
    );

    let fence = said.find("<saved_page trust=\"none\">").expect("the title is fenced");
    let title = said.find("A visual guide to Bayes").expect("and still readable");
    assert!(fence < title, "a title is something the page wrote, so it is data: {said}");
    assert!(said.contains("not its text"), "the job admits the text was never kept: {said}");
}

#[test]
fn a_capture_nobody_saved_is_refused_by_name() {
    let why =
        brain_wire::ai::capture_note(&loaded(), "cap-nope", GEMINI, 0.0).expect_err("unknown");
    assert!(why.contains("cap-nope"), "{why}");
}

// ---- what comes back ----

#[test]
fn an_answer_is_its_words_and_what_they_cost_in_either_shape() {
    let session = loaded();

    let anthropic = r#"{"content":[{"type":"text","text":"Bayes turns it round."}],"usage":{"input_tokens":312,"output_tokens":41}}"#;
    let got = json(
        &brain_wire::ai::answer(&session, "explain_deeper", "anthropic", 200, anthropic)
            .expect("reads"),
    );
    assert_eq!(got["said"], "Bayes turns it round.");
    assert_eq!(got["tokens_in"], 312);
    assert_eq!(got["tokens_out"], 41);

    let openai = r#"{"choices":[{"message":{"role":"assistant","content":"  A guide to Bayes, which you are slipping on.  "}}],"usage":{"prompt_tokens":120,"completion_tokens":18}}"#;
    let got = json(
        &brain_wire::ai::answer(&session, "summarise", "openai", 200, openai).expect("reads"),
    );
    assert_eq!(got["said"], "A guide to Bayes, which you are slipping on.");
    assert_eq!(got["tokens_in"], 120);
}

#[test]
fn a_note_is_a_line_and_an_explanation_may_be_longer() {
    let session = loaded();
    let paragraph =
        serde_json::json!({ "choices": [{ "message": { "content": "word ".repeat(200) } }] })
            .to_string();

    assert!(
        brain_wire::ai::answer(&session, "summarise", "openai", 200, &paragraph).is_err(),
        "a note that runs to a page is refused"
    );
    assert!(
        brain_wire::ai::answer(&session, "explain_deeper", "openai", 200, &paragraph).is_ok()
    );

    let empty = r#"{"choices":[{"message":{"content":""}}]}"#;
    let why = brain_wire::ai::answer(&session, "explain_deeper", "openai", 200, empty)
        .expect_err("empty");
    assert!(why.contains("empty"), "{why}");
}

#[test]
fn a_refused_key_says_so_and_repeats_nothing_the_provider_said() {
    let session = loaded();

    let echoed = r#"{"error":{"message":"Incorrect API key provided: sk-proj-abc***xyz"}}"#;
    let why = brain_wire::ai::answer(&session, "explain_deeper", "openai", 401, echoed)
        .expect_err("refused");
    assert!(why.contains("refused this key"), "{why}");
    assert!(
        !why.contains("sk-proj"),
        "a provider's echo of the key never comes back out: {why}"
    );

    let slow =
        brain_wire::ai::answer(&session, "summarise", "openai", 429, "{}").expect_err("quota");
    assert!(slow.contains("quota"), "{slow}");

    // Gemini says a bad key with a 400, in a list.
    let gemini = r#"[{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT"}}]"#;
    let why = brain_wire::ai::answer(&session, "summarise", "openai", 400, gemini)
        .expect_err("bad key");
    assert!(why.contains("API key not valid"), "{why}");

    let in_a_success = r#"{"error":{"message":"No endpoints found for that model."}}"#;
    let why = brain_wire::ai::answer(&session, "summarise", "openai", 200, in_a_success)
        .expect_err("error");
    assert!(
        why.contains("No endpoints found"),
        "an error inside a 200 is still an error: {why}"
    );
}

#[test]
fn a_call_this_build_does_not_make_is_refused() {
    let session = loaded();
    let ok = r#"{"choices":[{"message":{"content":"Fine."}}]}"#;
    let why = brain_wire::ai::answer(&session, "grade_recall", "openai", 200, ok)
        .expect_err("not yet");
    assert!(why.contains("grade_recall"), "{why}");
    assert!(
        brain_wire::ai::answer(&session, "summarise", "gemini", 200, ok).is_err(),
        "not a dialect"
    );
}

// ---- what it cost ----

#[test]
fn a_call_is_metered_by_the_op_it_writes() {
    let mut session = loaded();
    let now = Now::at(Timestamp::from_millis(2_000));
    assert!(session.may_call(AiPurpose::ExplainDeeper, now, Some(1)), "nothing spent yet");

    let op = brain_wire::ai::call_made_op("op-ai", 1_000.0, "explain_deeper", 312, 41)
        .expect("builds");
    brain_wire::append(&mut session, &op).expect("it records");

    assert!(
        !session.may_call(AiPurpose::ExplainDeeper, now, Some(1)),
        "one call spends an allowance of one"
    );
    assert!(session.may_call(AiPurpose::ExplainDeeper, now, Some(2)));
    assert!(
        brain_wire::ai::call_made_op("op", 0.0, "chat", 1, 1).is_err(),
        "no bucket for that"
    );
}

#[test]
fn every_provider_offered_is_one_this_accepts() {
    let offered = json(&brain_wire::ai::providers().expect("lists"));
    let offered = offered.as_array().expect("a list");

    assert_eq!(offered[0]["id"], "gemini", "first is the one with a free key and no card");

    for provider in offered {
        let base = provider["base_url"].as_str().expect("an address");
        if base.is_empty() {
            assert_eq!(
                provider["id"], "custom",
                "only 'something else' leaves the address to the reader"
            );
            continue;
        }
        assert!(base.starts_with("https://"), "{provider}");

        let model = provider["model"].as_str().expect("a model");
        let model = if model.is_empty() { "typed-by-the-reader" } else { model };
        let chosen = serde_json::json!({ "dialect": provider["dialect"], "base_url": base, "model": model });
        assert!(brain_wire::ai::endpoint(&chosen.to_string()).is_ok(), "{provider}");
    }
}
