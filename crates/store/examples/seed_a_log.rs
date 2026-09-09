//! Writes an `ops.jsonl` for a reader in a state that takes days to reach.
//!
//! # Why this exists
//!
//! Some of what this product says only appears after a **history**. The
//! diagnosis is the sharpest case: `Session::diagnose` speaks once a card has
//! been failed several times, and failing a card schedules it a day out, so
//! there is no sequence of taps that reaches that state in one sitting. The
//! screen that draws it therefore could not be seen on a real device at all -
//! only asserted about in tests, which this project's own runbook says is not
//! the same thing (`none of the three harnesses catches a dead tap`).
//!
//! So: build the log with the real core, against the real shipped content, and
//! write the file the app reads.
//!
//! ```text
//! cargo run -p brain-store --example seed_a_log -- <out.jsonl>
//! adb shell run-as com.constellation.constellation \
//!   sh -c 'cat > files/ops.jsonl' < out.jsonl
//! ```
//!
//! **Every op here is one the app itself would have written.** They are built
//! by `brain_wire`, appended through the same `Session`, and stored by the same
//! `Store` - so this is a fast-forward, not a fake. Anything it can produce, a
//! reader could have produced.

use std::env;
use std::fs;
use std::path::PathBuf;
use std::process::ExitCode;

use brain_core::ids::ConceptId;
use brain_core::session::Session;
use brain_store::FileLog;
use serde_json::Value;

/// The instant the seeded history starts. Fixed rather than `now`, so two runs
/// of this produce the same log and a screenshot taken from it is comparable
/// with one taken last week.
const START: f64 = 1_788_000_000_000.0;
const DAY: f64 = 86_400_000.0;

/// The exam to choose on day one.
const EXAM: &str = "cat";
fn main() -> ExitCode {
    let Some(out) = env::args().nth(1).map(PathBuf::from) else {
        eprintln!("usage: seed_a_log <out.jsonl>");
        return ExitCode::FAILURE;
    };

    let mut session = Session::new();

    // The same five bundles the app ships, concatenated the way the app
    // concatenates them. Read from `content/`, which is the source copy that
    // `app/content/` is asserted byte-identical to (I-41).
    let mut concepts = Vec::new();
    let mut edges = Vec::new();
    let mut cards = Vec::new();
    let mut exams = Vec::new();
    let mut bundles: Vec<PathBuf> = fs::read_dir("content")
        .expect("content/ - run this from the repository root")
        .filter_map(|entry| entry.ok().map(|found| found.path()))
        .filter(|path| path.extension().is_some_and(|kind| kind == "json"))
        .collect();
    bundles.sort();

    for path in &bundles {
        let raw = fs::read_to_string(path).expect("a bundle reads");
        let parsed: Value = serde_json::from_str(&raw).expect("a bundle parses");
        for (from, into) in [
            ("concepts", &mut concepts),
            ("edges", &mut edges),
            ("cards", &mut cards),
            ("exams", &mut exams),
        ] {
            if let Some(rows) = parsed[from].as_array() {
                into.extend(rows.iter().cloned());
            }
        }
    }

    let bundle = serde_json::json!({
        "format": 1,
        "concepts": concepts,
        "edges": edges,
        "cards": cards,
        "exams": exams,
    });
    brain_wire::load_content(&mut session, &bundle.to_string()).expect("content loads");

    // 1. Choose an exam, which is what day one does.
    record(
        &mut session,
        &brain_wire::exam_chosen_op("seed-exam", START, EXAM).expect("an exam op"),
    );

    // 2. Take a card that is actually due, on a concept that actually stands on
    //    something — chosen from the graph rather than hardcoded, because the
    //    content moves and a seeder that silently stops producing the state it
    //    exists to produce is worse than one that fails loudly.
    let due: Value =
        serde_json::from_str(&brain_wire::due_cards(&session, START).expect("a queue"))
            .expect("json");
    let mut chosen: Option<(String, String)> = None;
    for row in due.as_array().expect("an array") {
        let (Some(card), Some(concept)) = (row["card"].as_str(), row["concept"].as_str())
        else {
            continue;
        };
        if !session.graph().prerequisites_of(&ConceptId::new(concept)).is_empty() {
            chosen = Some((card.to_owned(), concept.to_owned()));
            break;
        }
    }
    let (card, concept) = chosen.expect(
        "no due card sits on a prerequisite, so no diagnosis is reachable from a fresh log",
    );

    // 3. Fail it, once a day, until the core has something to say. `Again` is
    //    grade 1; four of them is comfortably past the threshold.
    for day in 0..4 {
        let at = START + DAY * f64::from(day);
        let built =
            brain_wire::review_ops(&session, &format!("seed-fail-{day}"), at, &card, 1, 9_000)
                .expect("review ops");
        for row in serde_json::from_str::<Vec<Value>>(&built).expect("an array") {
            record(&mut session, &row.to_string());
        }
    }

    // 4. Learn some *other* things well, so the reader is somebody who has been
    //    using this rather than somebody who has only ever failed. It is also
    //    what makes the map arrive - it unlocks on concepts lit - and the map
    //    is where the diagnosis offers to send them, so a fixture without it
    //    cannot exercise the thing it was built to exercise.
    //
    //    The failing concept and everything under it are left alone. Lighting
    //    the missing prerequisite would *resolve* the diagnosis, which is
    //    correct behaviour and the opposite of what this fixture is for.
    let mut avoid: Vec<String> = vec![concept.clone()];
    avoid.extend(
        session
            .graph()
            .prerequisites_of(&ConceptId::new(&concept))
            .iter()
            .map(|id| id.as_str().to_owned()),
    );

    let later = START + DAY * 4.0;
    let due: Value =
        serde_json::from_str(&brain_wire::due_cards(&session, later).expect("a queue"))
            .expect("json");
    let mut learned = 0;
    for row in due.as_array().expect("an array") {
        if learned >= 6 {
            break;
        }
        let (Some(other), Some(about)) = (row["card"].as_str(), row["concept"].as_str()) else {
            continue;
        };
        if avoid.iter().any(|held| held == about) {
            continue;
        }
        // Twice each, a day apart: once is `seen`, and it takes a second
        // successful recall for a concept to be `encoded`.
        for pass in 0..2 {
            let at = later + DAY * f64::from(pass);
            let built = brain_wire::review_ops(
                &session,
                &format!("seed-learn-{learned}-{pass}"),
                at,
                other,
                4,
                6_000,
            )
            .expect("review ops");
            for op in serde_json::from_str::<Vec<Value>>(&built).expect("an array") {
                record(&mut session, &op.to_string());
            }
        }
        learned += 1;
    }

    // 5. Prove it worked before writing anything. A seeder that quietly emits a
    //    log without the state in it sends somebody hunting through a screen
    //    for a bug that is in the fixture.
    let end = START + DAY * 6.0;
    let found: Value =
        serde_json::from_str(&brain_wire::diagnose(&session, end).expect("diagnose"))
            .expect("json");
    let verdicts: Vec<&str> = found
        .as_array()
        .map(|rows| rows.iter().filter_map(|row| row["verdict"].as_str()).collect())
        .unwrap_or_default();
    assert!(
        verdicts.contains(&"missing_foundation"),
        "the seeded history produced no missing foundation: {found}"
    );

    // 6. Write it through the real store, so the file is byte-for-byte what the
    //    app would have written itself.
    let _ = fs::remove_file(&out);
    let mut store = FileLog::open(&out).expect("the store opens");
    let ops: Vec<_> = session.log().iter().cloned().collect();
    store.store(&ops).expect("the ops store");

    println!("{} ops -> {}", ops.len(), out.display());
    println!("failed card: {card} on {concept}");
    println!("{learned} other concepts learned, so the map has arrived");
    println!("diagnosis: {found}");
    ExitCode::SUCCESS
}

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}
