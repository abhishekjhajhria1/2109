//! Every shipped bundle, loaded the way the app actually loads them.
//!
//! `content.rs` knows `gmat-quant.json` deeply - its counts, its ordering, the
//! page a new reader gets. This file knows **nothing about any bundle in
//! particular** and everything about what all of them must be true of, so a
//! bundle dropped into `content/` tomorrow is checked by a test written today.
//! Three of the four shipped bundles had no test at all until this existed.
//!
//! The app concatenates every bundle into one before calling `load_content`
//! (`_bundledContent` in `app/lib/core/view.dart`), so that combination - not
//! any single file - is what the core is ever asked to read. It is what is
//! loaded here, which is why an id collision *between* two bundles is a failure
//! this file can see and a per-file check never could.

use brain_core::session::Session;
use std::collections::{BTreeMap, BTreeSet};

const NOW_MS: f64 = 1_700_000_000_000.0;

/// The bundles the tests read.
const CONTENT: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../content");

/// The **seed** the app ships, which Flutter requires to live inside the
/// package - `pubspec.yaml` cannot reference an asset directory above itself.
///
/// Since ADR-0082 this is a *subset* of `content/` and not a copy of it: one
/// bundle, so a first launch with no network has a syllabus, and the rest
/// arrive from the content site per path.
const SHIPPED: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../app/content");

/// Every bundle in `content/`, by file name, parsed.
///
/// Read from the directory rather than from a list, so that adding a bundle
/// cannot quietly add an unchecked one.
fn shipped() -> Vec<(String, serde_json::Value)> {
    let dir = CONTENT;
    let mut found: Vec<(String, serde_json::Value)> = std::fs::read_dir(dir)
        .expect("content/ exists")
        .map(|entry| entry.expect("a readable directory entry").path())
        .filter(|path| path.extension().is_some_and(|ext| ext == "json"))
        .map(|path| {
            let name = path.file_name().expect("a file").to_string_lossy().into_owned();
            let raw = std::fs::read_to_string(&path).expect("a readable bundle");
            let parsed = serde_json::from_str(&raw)
                .unwrap_or_else(|error| panic!("{name} is not valid JSON: {error}"));
            (name, parsed)
        })
        .collect();
    found.sort_by(|(a, _), (b, _)| a.cmp(b));

    assert!(!found.is_empty(), "content/ holds no bundles; this test would pass vacuously");
    found
}

/// Every array joined, exactly as `_bundledContent` joins them on the phone.
fn combined() -> String {
    let mut concepts = Vec::new();
    let mut edges = Vec::new();
    let mut cards = Vec::new();
    let mut exams = Vec::new();

    for (_, bundle) in shipped() {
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
    }

    serde_json::json!({
        "format": 1,
        "about": "Every shipped bundle, concatenated as the app concatenates them.",
        "concepts": concepts,
        "edges": edges,
        "cards": cards,
        "exams": exams,
    })
    .to_string()
}

fn loaded() -> (Session, String) {
    let mut session = Session::new();
    let summary = brain_wire::load_content(&mut session, &combined())
        .expect("everything this build ships loads into the core");
    (session, summary)
}

/// One field out of every row of one array, across every bundle, with the name
/// of the file each came from.
fn field(array: &str, key: &str) -> Vec<(String, String)> {
    shipped()
        .into_iter()
        .flat_map(|(name, bundle)| {
            let rows = bundle.get(array).and_then(serde_json::Value::as_array).cloned();
            rows.unwrap_or_default().into_iter().map(move |row| {
                let value = row
                    .get(key)
                    .and_then(serde_json::Value::as_str)
                    .unwrap_or_else(|| panic!("a {array} row in {name} has no {key}: {row}"))
                    .to_owned();
                (name.clone(), value)
            })
        })
        .collect()
}

#[test]
fn everything_this_build_ships_loads_as_one_graph() {
    let (session, summary) = loaded();

    // A cycle across two bundles is the failure this guards: each file is
    // acyclic on its own and the union is not, which no per-file check sees.
    session
        .graph()
        .learning_order()
        .expect("there is an order the whole shipped graph can be learned in");

    assert!(!session.graph().is_empty(), "the shipped graph is empty: {summary}");
    assert!(!session.deck().is_empty(), "the shipped deck asks nothing: {summary}");
}

#[test]
fn no_two_bundles_claim_the_same_concept() {
    // Ids are namespaced by prefix - quant/..., tech/..., world/... - and this
    // is what holds that convention up. A collision does not error: the second
    // one silently wins, and two different ideas become one star with one
    // history between them.
    let mut seen: BTreeMap<String, String> = BTreeMap::new();
    for (bundle, id) in field("concepts", "id") {
        if let Some(first) = seen.insert(id.clone(), bundle.clone()) {
            panic!("{id} is declared in both {first} and {bundle}");
        }
    }
}

#[test]
fn no_two_bundles_claim_the_same_card() {
    // The deck is a map by card id, so a collision does not duplicate a
    // question - it loses one. The id is also what ties a question to the
    // history of answering it, so the loser takes that history with it.
    let mut seen: BTreeMap<String, String> = BTreeMap::new();
    for (bundle, id) in field("cards", "id") {
        if let Some(first) = seen.insert(id.clone(), bundle.clone()) {
            panic!("card {id} is declared in both {first} and {bundle}");
        }
    }
}

#[test]
fn every_edge_and_card_names_a_concept_something_declares() {
    // The graph builder registers an unknown endpoint on purpose, because that
    // is right for edges a *user* asserts. In curated content it is a ghost
    // node: on the map, with no title, and unreachable from anywhere.
    let declared: BTreeSet<String> =
        field("concepts", "id").into_iter().map(|(_, id)| id).collect();

    for (bundle, id) in field("cards", "concept") {
        assert!(
            declared.contains(&id),
            "{bundle}: a card is about {id:?}, which nothing declares"
        );
    }
    for end in ["from", "to"] {
        for (bundle, id) in field("edges", end) {
            assert!(declared.contains(&id), "{bundle}: an edge {end} {id:?} is not a concept");
        }
    }
}

#[test]
fn every_explanation_the_content_carries_reaches_a_surface() {
    // ADR-0034. The prose used to live in a file beside the bundle that one
    // screen read for itself; the point of moving it into the format is that it
    // now arrives through the boundary, so this walks the path a surface walks
    // rather than reading the file a second way.
    let (session, summary) = loaded();

    let written: Vec<(String, String)> = shipped()
        .into_iter()
        .flat_map(|(_, bundle)| {
            let rows = bundle["concepts"].as_array().cloned().unwrap_or_default();
            rows.into_iter().filter_map(|concept| {
                let page = concept.get("explanation")?.as_str()?.to_owned();
                Some((concept["id"].as_str().unwrap_or_default().to_owned(), page))
            })
        })
        .collect();

    assert!(!written.is_empty(), "no shipped concept is explained; this test proves nothing");
    assert!(
        summary.contains(&format!("\"explained\":{}", written.len())),
        "the load reported a different count than the files hold: {summary}"
    );

    for (id, page) in written {
        let sheet = brain_wire::concept(&session, &id, NOW_MS).expect("the sheet renders");
        let parsed: serde_json::Value = serde_json::from_str(&sheet).expect("valid JSON");
        assert_eq!(
            parsed["explanation"].as_str(),
            Some(page.as_str()),
            "the sheet for {id} does not carry the explanation the bundle wrote"
        );
    }
}

#[test]
fn a_concept_nobody_wrote_about_says_so_with_null_rather_than_an_empty_page() {
    let mut session = Session::new();
    brain_wire::load_content(
        &mut session,
        r#"{"format": 1, "concepts": [{"id": "a", "title": "A"}]}"#,
    )
    .expect("a bundle with no prose in it is ordinary, not an error");

    let sheet = brain_wire::concept(&session, "a", NOW_MS).expect("the sheet renders");
    assert!(sheet.contains("\"explanation\":null"), "expected a null explanation: {sheet}");
}

#[test]
fn a_blank_explanation_is_refused_and_names_the_concept() {
    // Absent and blank must not arrive as the same thing: `None` has to mean
    // "nobody has written this" so a surface can say so out loud. A whitespace
    // string is a half-finished edit, and storing it would put an empty page in
    // front of somebody who pressed a name.
    let mut session = Session::new();
    let error = brain_wire::load_content(
        &mut session,
        r#"{"format": 1, "concepts": [{"id": "world/light/waves", "explanation": "   "}]}"#,
    )
    .expect_err("a blank explanation must be refused");

    assert!(error.contains("world/light/waves"), "does not name the concept: {error}");
}

#[test]
fn a_bundle_written_before_explanations_existed_still_loads() {
    // Why this is not a format bump, as a test. A file with no `explanation`
    // anywhere in it is every bundle published before ADR-0034, and it has to
    // keep loading whole rather than being refused for what it does not say.
    let mut session = Session::new();
    let summary = brain_wire::load_content(
        &mut session,
        r#"{"format": 1, "concepts": [{"id": "a", "title": "A"}, {"id": "b", "title": "B"}],
            "edges": [{"from": "a", "kind": "requires", "to": "b"}]}"#,
    )
    .expect("an older bundle still loads");

    assert!(summary.contains("\"concepts\":2"), "the graph did not arrive: {summary}");
    assert!(summary.contains("\"explained\":0"), "expected nothing explained: {summary}");
}

#[test]
fn the_seed_the_app_ships_is_the_content_these_tests_read() {
    // I-41. There are still two copies of the moat, and the danger is
    // unchanged: Flutter will not take an asset directory above the package,
    // so `app/content/` is hand-copied from `content/` - and every test in
    // this file, plus every one in `content.rs`, reads the copy nobody
    // installs.
    //
    // The failure is silent in the worst possible way: a curator fixes a
    // prerequisite, the whole Rust suite goes green against the fix, and the
    // app ships the file from before it. Nothing else in the repo would say so.
    //
    // **What changed in ADR-0082 is the direction, not the rule.** The shipped
    // directory is now a subset - one seed bundle - so this asserts that every
    // file in it is byte-identical to its namesake upstream, rather than that
    // the two sets match. The bundles that are *not* shipped are covered by
    // `tools/build-content-site.cjs --check`, which runs in the sweep and in
    // CI and compares the published site against this same directory.
    let read = |dir: &str| -> BTreeMap<String, Vec<u8>> {
        std::fs::read_dir(dir)
            .unwrap_or_else(|error| panic!("{dir} is unreadable: {error}"))
            .map(|entry| entry.expect("a readable directory entry").path())
            .filter(|path| path.extension().is_some_and(|ext| ext == "json"))
            .map(|path| {
                let name = path.file_name().expect("a file").to_string_lossy().into_owned();
                (name, std::fs::read(&path).expect("a readable bundle"))
            })
            .collect()
    };

    let authored = read(CONTENT);
    let installed = read(SHIPPED);

    // An APK with no syllabus at all opens on an empty screen for anybody who
    // installs it out of range of a network, which is the one state this seed
    // exists to prevent.
    assert!(!installed.is_empty(), "app/content/ holds no seed bundle");

    let authored_names: BTreeSet<&String> = authored.keys().collect();
    let shipped_names: BTreeSet<&String> = installed.keys().collect();
    assert!(
        shipped_names.is_subset(&authored_names),
        "app/content/ ships a bundle content/ has never heard of: {:?}",
        shipped_names.difference(&authored_names).collect::<Vec<_>>()
    );

    for (name, bytes) in &installed {
        assert_eq!(
            &authored[name], bytes,
            "content/{name} and app/content/{name} differ; copy the first over the second"
        );
    }
}

#[test]
fn the_seed_the_apk_carries_is_exactly_what_view_dart_loads() {
    // The app names its seed in a hardcoded list, because Flutter's asset
    // directory declaration ships the files without telling anybody they are
    // there. Since ADR-0082 that list is one line, and it can be wrong in two
    // directions - both of which reach a reader:
    //
    // - **A file in `app/content/` that Dart never names** is dead weight in
    //   the APK, which is the thing that ADR bought back.
    // - **A name in Dart with no file behind it** is worse: `rootBundle`
    //   throws, `_bundledContent` is inside the launch path's `try`, and the
    //   app opens on the failure screen. That is precisely what deleting seven
    //   files from `app/content/` would have done if this list had been left
    //   alone, and no Dart test covers it because the widget tests read
    //   `../content` rather than the asset bundle.
    let dart = std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../app/lib/core/view.dart"
    ))
    .expect("app/lib/core/view.dart exists");

    let carried: BTreeSet<String> = std::fs::read_dir(SHIPPED)
        .expect("app/content/ is readable")
        .map(|entry| entry.expect("a readable directory entry").path())
        .filter(|path| path.extension().is_some_and(|ext| ext == "json"))
        .map(|path| path.file_name().expect("a file").to_string_lossy().into_owned())
        .collect();

    for name in &carried {
        assert!(
            dart.contains(&format!("content/{name}")),
            "app/content/{name} is shipped and never loaded: name it in view.dart, \
             or delete it and let the content site serve it"
        );
    }

    // The other direction. `_seed` is the one name Dart may hold, so anything
    // else it spells `content/…` must be on disk beside it.
    for (name, _) in shipped() {
        if dart.contains(&format!("content/{name}")) {
            assert!(
                carried.contains(&name),
                "view.dart loads content/{name} and the APK does not carry it; \
                 rootBundle will throw and the app will open on the failure screen"
            );
        }
    }
}

#[test]
fn no_two_concepts_are_called_the_same_thing() {
    // **Two stars with one name is a split.** A reader's progress in
    // "Accessibility" would land on whichever id the roadmap they chose happens
    // to use, they would meet the name twice in any list, and the lexicon would
    // refuse to match it in prose because it names two things and therefore
    // names none.
    //
    // The fix is never to rename one of them: a concept is **global** (ADR-0003),
    // so two roadmaps that both want Accessibility are two overlays on one
    // concept. 54 concepts are already shared that way, which is the entire
    // reason GMAT, GRE and CAT cost 1.3x one exam rather than 3x.
    //
    // Found on 4 Sep 2026, when `study.json` shipped a second Accessibility, a
    // second Infrastructure as code and a second Insurance. Nothing in the repo
    // noticed - `bundles.rs` checked that ids were unique, and these had
    // different ids and the same name.
    let mut seen: BTreeMap<String, (String, String)> = BTreeMap::new();

    for (bundle, id) in field("concepts", "id") {
        let title = shipped()
            .into_iter()
            .find(|(name, _)| *name == bundle)
            .and_then(|(_, doc)| {
                doc["concepts"].as_array()?.iter().find_map(|c| {
                    (c["id"].as_str()? == id)
                        .then(|| c["title"].as_str().unwrap_or("").to_owned())
                })
            })
            .unwrap_or_default();
        if title.trim().is_empty() {
            continue;
        }
        let key = title.trim().to_lowercase();
        if let Some((first_id, first_bundle)) = seen.insert(key, (id.clone(), bundle.clone())) {
            panic!(
                "{title:?} is the name of two concepts: {first_id} in {first_bundle} and \
                 {id} in {bundle}. A concept is global - give the second roadmap an \
                 overlay on the first concept rather than a concept of its own (ADR-0003)."
            );
        }
    }
}

#[test]
fn no_prose_carries_markdown_emphasis() {
    // `content/README.md`: plain prose, no markup of any kind. Emphasis is the
    // markup that slips in, because it is how people write for a web page - and
    // no surface renders it, so a reader on the phone sees `*is*` with its
    // asterisks. Six had crept into four bundles by 25 Sep 2026.
    //
    // Backticks around code (`this`, `git reflog`) are left alone here: they
    // read the same drawn literally, and there are forty of them on purpose.
    let emphasis = |text: &str| -> bool {
        let chars: Vec<char> = text.chars().collect();
        let opens = chars.windows(2).any(|w| w[0] == '*' && w[1].is_alphabetic());
        let closes = chars.windows(2).any(|w| w[0].is_alphabetic() && w[1] == '*');
        opens && closes
    };
    for (name, bundle) in shipped() {
        let rows = |array: &str| {
            bundle.get(array).and_then(serde_json::Value::as_array).cloned().unwrap_or_default()
        };
        for concept in rows("concepts") {
            if let Some(text) = concept.get("explanation").and_then(serde_json::Value::as_str) {
                assert!(
                    !emphasis(text),
                    "{name}: {} is explained with markup: {text}",
                    concept["id"]
                );
            }
        }
        for card in rows("cards") {
            for key in ["prompt", "answer"] {
                if let Some(text) = card.get(key).and_then(serde_json::Value::as_str) {
                    assert!(
                        !emphasis(text),
                        "{name}: card {} has markup in its {key}: {text}",
                        card["id"]
                    );
                }
            }
        }
    }
}
