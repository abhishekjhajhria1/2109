//! Prints the boundary's answers for a reader who has just pressed *Start*.
//!
//! # Why this exists
//!
//! `app/test/fixtures/day-one.json` was a literal answer from the real core,
//! and then the content grew from 29 roadmaps to 51 and ADR-0058 put
//! `headline_kind` on `brain_today`. Nothing regenerated it and nothing could
//! see that it had gone stale, so the camera went on photographing a screen the
//! app no longer draws. A fixture with no generator is a fixture that is wrong
//! and cannot be told so.
//!
//! **Day one is not an empty log.** An empty log is the arrival screen, which
//! is now drawn from the shipped bundles directly. This is the state one tap
//! later: content loaded, GMAT Focus followed, and nothing done at all. It is
//! what Today, Path and You show a reader on their first morning, and until
//! 12 Sep 2026 no camera had ever pointed at it.
//!
//! ```text
//! cargo run -p brain-wire --example day_one > app/test/fixtures/day-one.json
//! ```
//!
//! Run from the repository root: it reads `content/`, which is the canonical
//! copy, not the app's shipped duplicate (I-41 keeps the two identical).

use brain_core::session::Session;
use serde_json::{json, Map, Value};

/// A fixed instant, so the fixture is the same file every time it is generated.
/// Nothing about day one depends on which day it is.
const AT: f64 = 1_757_000_000_000.0;

/// The roadmap the reader followed. The camera's day-one shots are this one.
const FOLLOWED: &str = "gmat";

fn main() {
    let mut session = Session::new();

    // **One bundle, merged here.** `load_content` builds a whole graph from
    // what it is handed and replaces what was there, so the bundles cannot be
    // loaded one at a time - the app merges them the same way before the call.
    let mut concepts: Vec<Value> = Vec::new();
    let mut edges: Vec<Value> = Vec::new();
    let mut cards: Vec<Value> = Vec::new();
    let mut exams: Vec<Value> = Vec::new();
    let mut files: Vec<_> = std::fs::read_dir("content")
        .expect("run this from the repository root: content/ is not here")
        .filter_map(|entry| entry.ok().map(|e| e.path()))
        .filter(|p| p.extension().is_some_and(|e| e == "json"))
        .collect();
    files.sort();
    for path in &files {
        let raw = std::fs::read_to_string(path).expect("a content bundle reads");
        let bundle: Value = serde_json::from_str(&raw).expect("a content bundle parses");
        for (key, into) in [
            ("concepts", &mut concepts),
            ("edges", &mut edges),
            ("cards", &mut cards),
            ("exams", &mut exams),
        ] {
            if let Some(Value::Array(rows)) = bundle.get(key) {
                into.extend(rows.iter().cloned());
            }
        }
    }
    let merged = json!({
        "format": 1,
        "concepts": concepts,
        "edges": edges,
        "cards": cards,
        "exams": exams,
    });
    brain_wire::load_content(&mut session, &merged.to_string()).expect("the content loads");

    // The one op day one has: the reader followed a path and did nothing else.
    let op = brain_wire::exam_chosen_op("op-day-one", AT, FOLLOWED).expect("op");
    brain_wire::append(&mut session, &op).expect("the op records");

    let answer =
        |raw: String| -> Value { serde_json::from_str(&raw).expect("an answer parses") };
    let mut out = Map::new();
    out.insert(
        "about".into(),
        json!(
            "The real core, every shipped bundle loaded, GMAT Focus followed and \
             nothing done. What a reader sees on their first morning. Written by \
             `cargo run -p brain-wire --example day_one`, never by hand - and the \
             picker's own rows are not here, because the camera reads those off \
             the bundles so they cannot drift again."
        ),
    );
    out.insert("today".into(), answer(brain_wire::today(&session, AT).expect("today")));
    out.insert("roadmap".into(), answer(brain_wire::roadmap(&session, AT).expect("roadmap")));
    out.insert(
        "mapNodes".into(),
        answer(brain_wire::map_nodes(&session, AT).expect("map nodes")),
    );
    out.insert("library".into(), answer(brain_wire::library(&session).expect("library")));
    // The landscape (ADR-0094): mountains and seeds, nothing grown yet.
    out.insert("scene".into(), answer(brain_wire::scene(&session, AT, 0).expect("scene")));

    println!(
        "{}",
        serde_json::to_string_pretty(&Value::Object(out)).expect("the fixture serialises")
    );
}
