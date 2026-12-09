//! What an AI app the reader connected actually receives (ADR-0089).
//!
//! The grant is proved in `projection::shape` and the answers are built in
//! `core::connect`. This file asserts what neither can: **what the serialised
//! bytes do and do not contain**, over the whole syllabus this build ships.
//!
//! The owner's rule is the reason for almost every check here: share *what
//! they studied*, not the exact theory or content. The syllabus is the moat,
//! and an explanation that crept into a connector would fail no screen and no
//! core test - it would just quietly hand the syllabus to whichever app asked.

use brain_core::session::Session;
use serde_json::Value;

const CONTENT: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../content");

/// Some time after the reviews below, so recall has moved.
const NOW: f64 = 1_700_000_000_000.0 + 3.0 * 86_400_000.0;

fn json(text: &str) -> Value {
    serde_json::from_str(text).expect("valid JSON")
}

/// Every bundle in `content/`, parsed, by file name.
fn bundles() -> Vec<(String, Value)> {
    let mut found: Vec<(String, Value)> = std::fs::read_dir(CONTENT)
        .expect("content/ exists")
        .map(|entry| entry.expect("an entry").path())
        .filter(|path| path.extension().is_some_and(|ext| ext == "json"))
        .map(|path| {
            let name = path.file_name().expect("a file").to_string_lossy().into_owned();
            (name, json(&std::fs::read_to_string(&path).expect("readable")))
        })
        .collect();
    found.sort_by(|a, b| a.0.cmp(&b.0));
    found
}

/// Every bundle joined into one, the way a phone following everything would
/// hold them.
fn everything() -> String {
    let mut joined = serde_json::Map::new();
    for key in ["concepts", "edges", "cards", "exams"] {
        let rows: Vec<Value> = bundles()
            .into_iter()
            .flat_map(|(_, bundle)| bundle[key].as_array().cloned().unwrap_or_default())
            .collect();
        joined.insert(key.to_owned(), Value::Array(rows));
    }
    joined.insert("format".to_owned(), Value::from(1));
    Value::Object(joined).to_string()
}

/// Every piece of syllabus prose, from every bundle: explanations, and the
/// prompts and answers of cards. Short answers ("45", "Yes") are left out,
/// because they occur in any JSON by chance and would prove nothing.
fn prose() -> Vec<String> {
    let mut out = Vec::new();
    for (_, bundle) in bundles() {
        for concept in bundle["concepts"].as_array().cloned().unwrap_or_default() {
            if let Some(text) = concept["explanation"].as_str() {
                out.push(text.to_owned());
                // A leak is as likely to be a first sentence as the whole thing.
                out.push(text.chars().take(40).collect());
            }
        }
        for card in bundle["cards"].as_array().cloned().unwrap_or_default() {
            for key in ["prompt", "answer"] {
                if let Some(text) = card[key].as_str().filter(|t| t.chars().count() >= 12) {
                    out.push(text.to_owned());
                }
            }
        }
    }
    assert!(out.len() > 1_000, "the syllabus is where the prose is: {}", out.len());
    out
}

fn record(session: &mut Session, op: &str) {
    brain_wire::append(session, op).expect("the op records");
}

/// A reader three days into GMAT: a few cards answered, two concepts read, a
/// note of their own and a page saved.
fn reader() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &everything()).expect("the syllabus loads");

    record(
        &mut session,
        &brain_wire::exam_chosen_op("op-exam", 1_700_000_000_000.0, "gmat").expect("builds"),
    );
    for (n, card) in ["gq-int-01", "gq-int-02", "gq-fac-01"].iter().enumerate() {
        let built = brain_wire::review_ops(
            &session,
            &format!("op-review-{n}"),
            1_700_000_100_000.0 + n as f64,
            card,
            3,
            4_000,
        )
        .unwrap_or_else(|why| panic!("{card}: {why}"));
        for op in json(&built).as_array().expect("an array of ops") {
            record(&mut session, &op.to_string());
        }
    }
    for (n, concept) in
        ["quant/arithmetic/primes", "quant/arithmetic/fractions"].iter().enumerate()
    {
        record(
            &mut session,
            &brain_wire::concept_read_op(&format!("op-read-{n}"), 1_700_000_200_000.0, concept)
                .expect("builds"),
        );
    }

    record(
        &mut session,
        &brain_wire::note_created_op("op-note", 1_700_000_300_000.0, "note-1").expect("b"),
    );
    record(
        &mut session,
        &brain_wire::note_titled_op(
            "op-title",
            1_700_000_300_001.0,
            "note-1",
            "Primes, my way",
        )
        .expect("b"),
    );
    record(
        &mut session,
        &brain_wire::block_upserted_op(
            "op-block",
            1_700_000_300_002.0,
            "note-1",
            "block-1",
            None,
            0,
            "Every number breaks into primes one way only - that is the whole trick.",
        )
        .expect("b"),
    );
    record(
        &mut session,
        &brain_wire::capture_saved_op(
            "op-save",
            1_700_000_400_000.0,
            "cap-1",
            "https://example.test/a-page-about-primes",
            "A page about primes I kept",
            "article",
            "hash-1",
            900,
            None,
        )
        .expect("b"),
    );
    session
}

fn opening(mut session: Session, which: &[&str]) -> Session {
    for (n, connector) in which.iter().enumerate() {
        record(
            &mut session,
            &brain_wire::connector_allowed_op(
                &format!("op-open-{n}"),
                1_700_000_500_000.0,
                connector,
                true,
            )
            .expect("builds"),
        );
    }
    session
}

#[test]
fn a_reader_who_never_said_yes_lends_nothing() {
    let quiet = reader();
    assert_eq!(brain_wire::studied(&quiet, NOW).expect("answers"), "null");
    assert_eq!(brain_wire::written(&quiet, NOW).expect("answers"), "null");
}

#[test]
fn each_connector_opens_only_itself() {
    let studied = opening(reader(), &["studied"]);
    assert_ne!(brain_wire::studied(&studied, NOW).expect("a"), "null");
    assert_eq!(
        brain_wire::written(&studied, NOW).expect("a"),
        "null",
        "a revision plan must never carry somebody's notes with it"
    );

    let notes = opening(reader(), &["notes"]);
    assert_ne!(brain_wire::written(&notes, NOW).expect("a"), "null");
    assert_eq!(brain_wire::studied(&notes, NOW).expect("a"), "null");
}

#[test]
fn withdrawing_closes_the_connector_on_the_next_answer() {
    let mut session = opening(reader(), &["studied", "notes"]);
    for (n, connector) in ["studied", "notes"].iter().enumerate() {
        record(
            &mut session,
            &brain_wire::connector_allowed_op(
                &format!("op-close-{n}"),
                1_700_000_600_000.0,
                connector,
                false,
            )
            .expect("builds"),
        );
    }
    assert_eq!(brain_wire::studied(&session, NOW).expect("a"), "null");
    assert_eq!(brain_wire::written(&session, NOW).expect("a"), "null");
}

#[test]
fn what_was_studied_is_said_by_name_with_the_readers_own_standing() {
    let out = brain_wire::studied(&opening(reader(), &["studied"]), NOW).expect("answers");
    let studied = json(&out);

    let path = &studied["paths"][0];
    assert_eq!(path["name"], "GMAT Focus", "an assistant has no lexicon, so it is told names");
    assert!(path["total"].as_u64().expect("a total") > 10);

    let concepts = studied["concepts"].as_array().expect("concepts");
    let integers =
        concepts.iter().find(|c| c["name"] == "Integers").expect("a reviewed concept");
    assert!(integers["recall"].as_f64().is_some(), "answered, so recall is known: {integers}");

    let primes =
        concepts.iter().find(|c| c["name"] == "Prime numbers").expect("a read concept");
    assert!(
        primes["recall"].is_null(),
        "only read about, so there is nothing to have forgotten - null, never zero: {primes}"
    );

    assert!(
        !out.contains("quant/"),
        "ids mean nothing to an assistant and are not sent: {out}"
    );
    assert!(studied["as_of_ms"].as_f64().is_some(), "a copy says how old it is");
}

#[test]
fn no_syllabus_prose_leaves_with_what_was_studied() {
    // The owner's rule, asserted against the bytes over every bundle shipped.
    let out = brain_wire::studied(&opening(reader(), &["studied", "notes"]), NOW).expect("a");
    for text in prose() {
        assert!(!out.contains(&text), "syllabus prose left through a connector: {text:?}");
    }
}

#[test]
fn what_was_written_is_the_readers_own_words_and_where_things_were_saved() {
    let out = brain_wire::written(&opening(reader(), &["notes"]), NOW).expect("answers");
    let written = json(&out);

    let note = &written["notes"][0];
    assert_eq!(note["title"], "Primes, my way");
    assert!(
        note["markdown"].as_str().expect("markdown").contains("primes one way only"),
        "the note as typed: {note}"
    );

    let saved = &written["saved"][0];
    assert_eq!(saved["title"], "A page about primes I kept");
    assert_eq!(saved["url"], "https://example.test/a-page-about-primes");

    for text in prose() {
        assert!(!out.contains(&text), "syllabus prose left with the notes: {text:?}");
    }
}

#[test]
fn a_sealed_copy_opens_to_exactly_what_was_studied_and_shows_the_host_nothing() {
    let out = brain_wire::studied(&opening(reader(), &["studied"]), NOW).expect("a");
    let secret = "3c".repeat(32);
    let sealed = brain_wire::link::lend_seal(&secret, &"11".repeat(24), &out).expect("seals");
    let sealed = json(&sealed);

    // What the host is handed: a slot and a body. Neither names anything.
    let visible = sealed.to_string();
    for name in ["GMAT Focus", "Integers", "Prime numbers"] {
        assert!(!visible.contains(name), "the host can read {name}: {visible}");
    }
    assert!(!visible.contains(&secret), "and it is never handed the secret");

    let opened = brain_wire::link::lend_open(&secret, sealed["body"].as_str().expect("a body"))
        .expect("the address opens it");
    assert_eq!(opened, out);
    assert!(
        brain_wire::link::lend_open(&"3d".repeat(32), sealed["body"].as_str().expect("b"))
            .is_err(),
        "and no other address does"
    );
}

#[test]
fn a_lent_day_never_carries_a_meeting_title() {
    // A reader who lets Today name their meetings (ADR-0192) and lends their
    // day: the copy says Busy, as it did before names could be read (I-87).
    let mut session = opening(reader(), &["day"]);
    for (n, signal) in ["calendar", "meeting_titles"].iter().enumerate() {
        record(
            &mut session,
            &brain_wire::signals::signal_allowed_op(
                &format!("op-signal-{n}"),
                1_700_000_600_000.0,
                signal,
                true,
            )
            .expect("builds"),
        );
    }
    let morning = NOW + 12.0 * 3_600_000.0;
    let phone = format!(
        r#"{{"busy":[{{"from_ms":{},"to_ms":{},"title":"Salary talk with Priya"}}]}}"#,
        morning + 3_600_000.0,
        morning + 5_400_000.0
    );
    let lent = brain_wire::day_copy(&session, morning, 0, &phone).expect("lends");
    let copy = json(&lent);
    let blocks = copy["blocks"].as_array().expect("blocks");
    assert!(blocks.iter().any(|b| b["kind"] == "busy"), "the time is lent: {lent}");
    assert!(!lent.contains("Salary") && !lent.contains("Priya"), "{lent}");
    // Today, on the reader's own screen, does name it.
    let today = brain_wire::signals::day_with(&session, morning, 0, &phone).expect("a day");
    assert!(today.contains("Salary talk with Priya"));
}
