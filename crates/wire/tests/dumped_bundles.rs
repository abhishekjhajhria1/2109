//! A directory of bundles that did not come from `content/`, checked by the
//! core that has to read them.
//!
//! `bundles.rs` proves the *files* are loadable. Once roadmaps are edited in a
//! database instead, the thing a reader actually receives is assembled by a SQL
//! view — and nothing in this repository would notice if that view started
//! producing something subtly different: a dropped alias, a weight that arrived
//! as null, an exam whose concepts vanished because a join changed.
//!
//! So this runs the same checks against whatever directory it is pointed at:
//!
//! ```text
//! psql "$DATABASE_URL" -At \
//!   -c "select body from bundle_json where name = 'study.json'" > dump/study.json
//! BRAIN_BUNDLE_DIR=dump cargo test -p brain-wire --test dumped_bundles
//! ```
//!
//! **Skipped, loudly, when the variable is not set.** A test that silently
//! passes because it did nothing is worse than no test, so the skip prints the
//! reason rather than reporting a green tick nobody earned.

use brain_core::session::Session;
use std::collections::BTreeSet;

/// The directory to check, or `None` when this run has nothing to do.
fn dir() -> Option<String> {
    match std::env::var("BRAIN_BUNDLE_DIR") {
        Ok(path) if !path.trim().is_empty() => Some(path),
        _ => {
            println!(
                "BRAIN_BUNDLE_DIR is not set; nothing checked. Point it at a directory \
                 of bundles dumped from the database - see the top of this file."
            );
            None
        }
    }
}

/// Every `.json` in that directory, concatenated the way the app concatenates
/// them, because a bundle is only ever loaded alongside the others.
fn combined(dir: &str) -> (String, usize) {
    let mut concepts = Vec::new();
    let mut edges = Vec::new();
    let mut cards = Vec::new();
    let mut exams = Vec::new();
    let mut files = 0;

    let entries = std::fs::read_dir(dir).unwrap_or_else(|e| panic!("{dir} is unreadable: {e}"));
    for entry in entries {
        let path = entry.expect("a readable directory entry").path();
        if path.extension().map_or(true, |ext| ext != "json") {
            continue;
        }
        let name = path.file_name().expect("a file").to_string_lossy().into_owned();
        let raw = std::fs::read_to_string(&path).expect("a readable bundle");
        let bundle: serde_json::Value = serde_json::from_str(&raw)
            .unwrap_or_else(|e| panic!("{name} is not valid JSON: {e}"));

        for (key, into) in [
            ("concepts", &mut concepts),
            ("edges", &mut edges),
            ("cards", &mut cards),
            ("exams", &mut exams),
        ] {
            if let Some(rows) = bundle.get(key).and_then(serde_json::Value::as_array) {
                into.extend(rows.iter().cloned());
            }
        }
        files += 1;
    }

    let json = serde_json::json!({
        "format": 1,
        "about": "Bundles dumped from the database, concatenated as the app concatenates them.",
        "concepts": concepts,
        "edges": edges,
        "cards": cards,
        "exams": exams,
    });
    (json.to_string(), files)
}

#[test]
fn what_the_database_assembles_is_something_the_core_will_load() {
    let Some(dir) = dir() else { return };

    let (json, files) = combined(&dir);
    assert!(files > 0, "{dir} holds no .json bundles; this test would pass vacuously");

    let mut session = Session::new();
    let summary = brain_wire::load_content(&mut session, &json)
        .unwrap_or_else(|e| panic!("the core refuses what the database assembled: {e}"));

    // A cycle formed across two bundles is the failure no per-bundle check can
    // see, and a view that joins wrongly is exactly how one would appear.
    session
        .graph()
        .learning_order()
        .expect("there is an order the assembled graph can be learned in");

    assert!(!session.graph().is_empty(), "the assembled graph is empty: {summary}");
    assert!(!session.deck().is_empty(), "the assembled deck asks nothing: {summary}");

    // **Not asserted to be zero, and that is a change of mind worth writing
    // down.** `load_content`'s doc says a content check should fail on a
    // non-zero `ambiguous` count, and that was right when the graph was one
    // syllabus: two concepts in GMAT quant sharing a name is a defect.
    //
    // Across twenty-nine roadmaps spanning maths, engineering and life it is
    // the world. `async` really does name three different things, and the
    // lexicon refusing to guess between them is correct - a miss is
    // recoverable, a confident wrong match teaches somebody that the map
    // guesses (ADR-0031). What *is* a defect is two concepts called the same
    // thing, which `bundles.rs` checks for every build.
    //
    // What matters here is that the database is no worse than the files.
    let (from_files, _) = combined(concat!(env!("CARGO_MANIFEST_DIR"), "/../../content"));
    let mut theirs = Session::new();
    let expected = brain_wire::load_content(&mut theirs, &from_files).expect("the files load");
    let count = |s: &str| -> String {
        s.split("\"ambiguous\":")
            .nth(1)
            .unwrap_or("")
            .split(&[',', '}'][..])
            .next()
            .unwrap_or("")
            .to_owned()
    };
    assert_eq!(
        count(&summary),
        count(&expected),
        "the database produces different ambiguity than the files:
  db   {summary}
  file {expected}"
    );

    println!("{dir}: {files} bundle(s) -> {summary}");
}

#[test]
fn the_database_and_the_files_describe_the_same_syllabus() {
    let Some(dir) = dir() else { return };

    // Loaded separately and compared by what the core ended up holding, rather
    // than by bytes. The two are *meant* to differ as text - the view sorts
    // where a curator did not, and emits no indentation - and a byte comparison
    // would fail on formatting forever while missing a dropped card.
    let ids = |json: &str| -> (BTreeSet<String>, BTreeSet<String>, usize) {
        let mut session = Session::new();
        brain_wire::load_content(&mut session, json).expect("content loads");
        (
            session.graph().concepts().map(|c| c.as_str().to_owned()).collect(),
            session.deck().iter().map(|(id, _)| id.as_str().to_owned()).collect(),
            session.graph().edges().count(),
        )
    };

    let (from_db, _) = combined(&dir);
    let (from_files, files) = combined(concat!(env!("CARGO_MANIFEST_DIR"), "/../../content"));
    assert!(files > 0, "content/ holds no bundles");

    let (db_concepts, db_cards, db_edges) = ids(&from_db);
    let (fs_concepts, fs_cards, fs_edges) = ids(&from_files);

    let missing: Vec<&String> = fs_concepts.difference(&db_concepts).collect();
    assert!(missing.is_empty(), "the database is missing these concepts: {missing:?}");
    let extra: Vec<&String> = db_concepts.difference(&fs_concepts).collect();
    assert!(extra.is_empty(), "the database has concepts no file declares: {extra:?}");

    let lost: Vec<&String> = fs_cards.difference(&db_cards).collect();
    assert!(lost.is_empty(), "the database is missing these cards: {lost:?}");

    assert_eq!(db_edges, fs_edges, "the database and the files disagree on edge count");
}

/// The exam fields the **core throws away**, compared as raw JSON.
///
/// `the_database_and_the_files_describe_the_same_syllabus` loads both sides
/// through the core and compares what the core ended up holding, which is the
/// right check for anything the core keeps and a **blind spot** for anything it
/// does not. An exam's `name`, `blurb` and `group` are dropped at load on
/// purpose — the core renders nothing, so carrying a display string would be a
/// second source of truth. Every surface reads them straight from the bundle
/// instead.
///
/// That is not a hypothetical gap. `group`, the shelf a roadmap is filed under,
/// was absent from the `exam` table until 6 Sep 2026: the seed wrote it
/// nowhere, the view emitted it never, and both tests above stayed green while
/// a database-fed build would have filed all twenty-nine roadmaps under "More".
///
/// So this one deliberately does not go through the core.
#[test]
fn the_fields_the_core_drops_survive_the_database_anyway() {
    let Some(dir) = dir() else { return };

    /// Exam id -> (name, blurb, group), read from the JSON rather than a graph.
    fn exams(json: &str) -> std::collections::BTreeMap<String, [String; 3]> {
        let parsed: serde_json::Value = serde_json::from_str(json).expect("valid JSON");
        let mut out = std::collections::BTreeMap::new();
        for exam in parsed["exams"].as_array().into_iter().flatten() {
            let field = |key: &str| {
                exam.get(key).and_then(serde_json::Value::as_str).unwrap_or("").to_owned()
            };
            out.insert(field("id"), [field("name"), field("blurb"), field("group")]);
        }
        out
    }

    let (from_db, _) = combined(&dir);
    let (from_files, files) = combined(concat!(env!("CARGO_MANIFEST_DIR"), "/../../content"));
    assert!(files > 0, "content/ holds no bundles");

    let db = exams(&from_db);
    let fs = exams(&from_files);
    assert!(!fs.is_empty(), "content/ declares no exams; this test would pass vacuously");

    for (id, want) in &fs {
        let Some(got) = db.get(id) else {
            panic!("the database has no roadmap called {id}");
        };
        for (field, want, got) in [
            ("name", &want[0], &got[0]),
            ("blurb", &want[1], &got[1]),
            ("group", &want[2], &got[2]),
        ] {
            assert_eq!(
                want, got,
                "roadmap {id}: the database and the files disagree about `{field}`\n  \
                 file {want:?}\n  db   {got:?}\n\
                 The core drops this field, so nothing else in this suite compares it."
            );
        }
    }

    let extra: Vec<&String> = db.keys().filter(|id| !fs.contains_key(*id)).collect();
    assert!(extra.is_empty(), "the database has roadmaps no file declares: {extra:?}");

    println!("{} roadmap(s): name, blurb and group all match the files", fs.len());
}

/// Prints every ambiguous phrase and what it collides with.
///
/// Not an assertion — a report. Run it when the check above fails, because
/// "41 ambiguous" is a number and the fix needs the names.
#[test]
fn name_the_ambiguous_phrases() {
    let Some(dir) = dir() else { return };
    let (json, _) = combined(&dir);
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &json).expect("content loads");

    let mut rows = session.lexicon().ambiguous();
    rows.sort_by_key(|(phrase, _)| phrase.to_owned());
    println!("\n{} ambiguous phrase(s):", rows.len());
    for (phrase, concepts) in rows {
        let ids: Vec<&str> = concepts.iter().map(|c| c.as_str()).collect();
        println!("  {phrase:<28} {}", ids.join("  |  "));
    }
}
