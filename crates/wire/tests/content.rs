//! The shipped syllabus, checked against the core that has to read it.
//!
//! Content is the moat, and it is also the part of the project with no
//! compiler. A JSON file with a typo'd id, a reversed prerequisite or a cycle
//! passes every other test in the repo and then teaches somebody the wrong
//! thing in the wrong order.
//!
//! So the real file is loaded here, not a fixture. If `content/gmat-quant.json`
//! is edited badly, this is what says so.

use brain_core::ids::ConceptId;
use brain_core::session::Session;
use brain_core::time::{Now, Timestamp};

/// The shipped bundle, read from disk.
fn bundle() -> String {
    std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../content/gmat-quant.json"
    ))
    .expect("content/gmat-quant.json exists")
}

fn now() -> Now {
    Now::at(Timestamp::from_millis(1_700_000_000_000))
}

#[test]
fn the_shipped_syllabus_loads() {
    let mut session = Session::new();
    let summary = brain_wire::load_content(&mut session, &bundle())
        .expect("the shipped content loads into the core");

    // A cycle would have been refused above. This is the positive half: the
    // graph is not merely acyclic, it is populated - an empty bundle that
    // parsed would pass a "no error" assertion and ship an empty map.
    assert!(summary.contains("\"concepts\":49"), "unexpected concept count: {summary}");
    assert!(session.graph().len() >= 49);

    session
        .graph()
        .learning_order()
        .expect("there is an order the whole syllabus can be learned in");
}

#[test]
fn every_edge_names_a_concept_the_bundle_declares() {
    // An id typo'd in an edge would otherwise create a *new* concept silently -
    // the graph builder registers unknown endpoints on purpose, because that is
    // right for user-asserted edges. For curated content it is a ghost node on
    // the map with no title and no way to reach it.
    let raw: serde_json::Value = serde_json::from_str(&bundle()).expect("valid JSON");

    let declared: std::collections::BTreeSet<&str> = raw["concepts"]
        .as_array()
        .expect("concepts is an array")
        .iter()
        .map(|concept| concept["id"].as_str().expect("every concept has an id"))
        .collect();

    let mut ghosts = Vec::new();
    for edge in raw["edges"].as_array().expect("edges is an array") {
        for end in ["from", "to"] {
            let id = edge[end].as_str().expect("every edge end is a string");
            if !declared.contains(id) {
                ghosts.push(id.to_owned());
            }
        }
    }
    ghosts.sort();
    ghosts.dedup();

    assert!(ghosts.is_empty(), "edges name concepts that are not declared: {ghosts:?}");
}

#[test]
fn every_concept_has_a_title_a_person_could_read() {
    // The core ignores titles; the surfaces render them. A missing one shows a
    // reader `quant/arithmetic/gcd-lcm` where a name should be.
    let raw: serde_json::Value = serde_json::from_str(&bundle()).expect("valid JSON");

    let mut nameless = Vec::new();
    for concept in raw["concepts"].as_array().expect("concepts is an array") {
        let id = concept["id"].as_str().unwrap_or_default();
        match concept["title"].as_str() {
            Some(title) if !title.trim().is_empty() => {}
            _ => nameless.push(id.to_owned()),
        }
    }

    assert!(nameless.is_empty(), "concepts with no title: {nameless:?}");
}

#[test]
fn a_reader_who_has_done_nothing_gets_a_page_with_something_on_it() {
    // The bug that made all of this necessary: `workings` read only the edges a
    // user had asserted as ops, so on day one - the only day that matters for
    // whether somebody stays - every explainer was blank.
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle()).expect("content loads");

    let page = brain_wire::workings(
        &session,
        "quant/arithmetic/ratio-proportion",
        1_700_000_000_000.0,
    )
    .expect("the page renders");

    // Fractions is what ratio stands on, and is named in both `rests_on` and
    // `gaps` - a principle this reader does not hold.
    assert!(page.contains("quant/arithmetic/fractions"), "no prerequisite: {page}");

    // Percent change illustrates it.
    assert!(page.contains("quant/arithmetic/percent-change"), "nothing shows it: {page}");

    // And the section the whole surface exists for: other things standing on
    // the same principle. Averages and probability also rest on fractions, so
    // learning fractions is partly learning all three - which is the sentence
    // that makes a principle feel worth the effort.
    assert!(page.contains("quant/arithmetic/averages"), "no siblings: {page}");
    assert!(page.contains("quant/stats/probability"), "siblings stop at one section: {page}");

    // And the reader holds none of it, so the principle under it is named as a
    // gap - on the page, never as a gate in front of it.
    assert!(page.contains("\"gaps\""), "gaps missing entirely: {page}");
    assert!(page.contains("unlit"), "a reader with no history should be unlit: {page}");
}

#[test]
fn loading_content_writes_nothing_to_the_log() {
    // Content is not user data. If loading a syllabus appended even one op, then
    // every reader's history would carry a copy of the curriculum, every device
    // would sync it, and updating it would mean rewriting the past.
    let mut session = Session::new();
    let before = session.op_count();

    brain_wire::load_content(&mut session, &bundle()).expect("content loads");

    assert_eq!(session.op_count(), before);
    assert_eq!(session.head(), brain_core::ids::Seq::new(0));

    // Nor does it invent any knowledge: 49 concepts exist, and this reader has
    // touched none of them.
    assert_eq!(session.knowledge().concepts().count(), 0);
    assert!(session.graph().len() >= 49);
    let _ = now();
}

#[test]
fn a_cycle_is_refused_rather_than_repaired() {
    // Silently dropping an edge to break a loop would teach the wrong order
    // forever, and nothing downstream would ever report it.
    let mut session = Session::new();

    let looped = r#"{
        "format": 1,
        "concepts": [{"id": "a"}, {"id": "b"}],
        "edges": [
            {"from": "a", "kind": "requires", "to": "b"},
            {"from": "b", "kind": "requires", "to": "a"}
        ]
    }"#;

    let error = brain_wire::load_content(&mut session, looped)
        .expect_err("a prerequisite cycle must be refused");
    assert!(error.contains('a') && error.contains('b'), "the error names neither: {error}");

    // And the session is untouched - a refused bundle must not half-load.
    assert_eq!(session.graph().len(), 0);
}

#[test]
fn content_from_the_future_is_refused_rather_than_guessed_at() {
    let mut session = Session::new();
    let error = brain_wire::load_content(&mut session, r#"{"format": 99, "concepts": []}"#)
        .expect_err("a newer format must be refused");
    assert!(error.contains("update the app"), "unhelpful message: {error}");
}

#[test]
fn an_unknown_edge_kind_names_itself_and_both_ends() {
    let mut session = Session::new();
    let error = brain_wire::load_content(
        &mut session,
        r#"{"format": 1, "concepts": [{"id": "a"}, {"id": "b"}],
            "edges": [{"from": "a", "kind": "relates-to", "to": "b"}]}"#,
    )
    .expect_err("an unknown edge kind must be refused");

    // Whoever authored the file needs to find the line, not be told "invalid".
    assert!(error.contains("relates-to"), "does not name the kind: {error}");
    assert!(error.contains('a') && error.contains('b'), "does not name the ends: {error}");
}

#[test]
fn a_concept_the_syllabus_has_never_heard_of_still_renders() {
    // Arriving by curiosity, from outside the syllabus, is the whole point of
    // the explainer. Refusing would put a gate on it.
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle()).expect("content loads");

    let page = brain_wire::workings(&session, "the-mammoth", 1_700_000_000_000.0)
        .expect("an unknown concept still answers");

    assert!(page.contains("the-mammoth"));
    let _ = ConceptId::new("the-mammoth");
}

// ---- the deck ----

/// The shipped bundle, parsed as JSON so the cards can be inspected directly.
///
/// The core deliberately drops everything it does not need - titles, and the
/// text of a question nobody has answered - so checks about what an author
/// wrote have to read the file rather than the loaded session.
fn raw() -> serde_json::Value {
    serde_json::from_str(&bundle()).expect("the bundle is valid JSON")
}

#[test]
fn the_shipped_deck_loads_and_is_not_empty() {
    let mut session = Session::new();
    let summary = brain_wire::load_content(&mut session, &bundle()).expect("the bundle loads");

    assert!(summary.contains("\"cards\":"), "the summary reports a deck: {summary}");
    assert!(
        session.deck().len() >= 90,
        "the starter deck shrank to {}; questions are the product",
        session.deck().len()
    );
}

#[test]
fn every_card_names_a_concept_the_bundle_declares() {
    // The same check the edges get, for the same reason. A typo here does not
    // fail anything: the question is still asked, it just never warms the node
    // it was written for, so the map stays dark while somebody answers.
    let raw = raw();
    let known: std::collections::BTreeSet<&str> = raw["concepts"]
        .as_array()
        .expect("concepts")
        .iter()
        .map(|concept| concept["id"].as_str().expect("an id"))
        .collect();

    for card in raw["cards"].as_array().expect("cards") {
        let concept = card["concept"].as_str().expect("a concept");
        assert!(
            known.contains(concept),
            "card {} tests {concept}, which the bundle never declares",
            card["id"]
        );
    }
}

#[test]
fn no_two_cards_share_an_id() {
    // An id becomes a CardId in a reader's own log the first time they answer
    // it. Two questions under one id means the second silently replaces the
    // first, and somebody's history ends up attached to a question they were
    // never asked.
    let raw = raw();
    let mut seen = std::collections::BTreeSet::new();

    for card in raw["cards"].as_array().expect("cards") {
        let id = card["id"].as_str().expect("an id");
        assert!(!id.is_empty(), "a card with no id cannot be answered twice");
        assert!(seen.insert(id), "two cards share the id {id}");
    }
}

#[test]
fn every_card_has_both_a_question_and_an_answer() {
    for card in raw()["cards"].as_array().expect("cards") {
        let prompt = card["prompt"].as_str().expect("a prompt");
        let answer = card["answer"].as_str().expect("an answer");
        let id = card["id"].as_str().expect("an id");

        assert!(!prompt.trim().is_empty(), "{id} asks nothing");
        assert!(!answer.trim().is_empty(), "{id} reveals nothing");
        assert!(prompt.trim() != answer.trim(), "{id} answers itself, so it measures nothing");
    }
}

#[test]
fn a_new_reader_is_asked_about_foundations_before_what_they_unlock() {
    // The claim the whole product rests on: order comes from the graph, not
    // from the order somebody happened to author the questions in. Nothing in
    // the log can supply it, because a new reader has done nothing.
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle()).expect("the bundle loads");
    // A new reader on a path, as day one makes every reader who studies for
    // an exam (ADR-0156): with no path, nothing new is asked (ADR-0158).
    let op = brain_wire::exam_chosen_op("op-gmat", 1_700_000_000_000.0, "gmat").expect("an op");
    brain_wire::append(&mut session, &op).expect("it records");

    let queue = session.due_cards(now());
    assert!(!queue.is_empty(), "a new reader has something to answer");

    let graph = session.graph();
    for card in &queue {
        let blocked = graph.prerequisites_of(&card.concept);
        assert!(
            blocked.is_empty() || blocked.iter().all(|need| graph.contains(need)),
            "card {} tests {} whose prerequisites are not in the graph",
            card.card.as_str(),
            card.concept.as_str()
        );
    }

    // Data sufficiency sits at the far end of the prerequisite chain. Opening
    // a new reader on it would be the exact failure this ordering prevents.
    assert!(
        !queue.iter().any(|card| card.concept.as_str() == "quant/reasoning/data-sufficiency"),
        "the first questions should not be the last topic: {:?}",
        queue.iter().map(|c| c.concept.as_str()).collect::<Vec<_>>()
    );
}

#[test]
fn the_deck_covers_every_concept_the_map_draws() {
    // A lit node with no question behind it is a promise the app cannot keep:
    // the map says the topic exists, and the review queue never asks about it.
    let raw = raw();
    let asked: std::collections::BTreeSet<&str> = raw["cards"]
        .as_array()
        .expect("cards")
        .iter()
        .map(|card| card["concept"].as_str().expect("a concept"))
        .collect();

    let bare: Vec<&str> = raw["concepts"]
        .as_array()
        .expect("concepts")
        .iter()
        .map(|concept| concept["id"].as_str().expect("an id"))
        .filter(|id| !asked.contains(id))
        .collect();

    assert!(bare.is_empty(), "concepts on the map with nothing to ask: {bare:?}");
}
