//! Prints the boundary's answers for a reader five weeks in, for the camera's
//! scene shots (ADR-0094).
//!
//! ```text
//! cargo run -p brain-wire --example landscape > app/test/fixtures/landscape.json
//! ```
//!
//! Run from the repository root: it reads `content/`.
//!
//! # Why a generator
//!
//! The scene is a picture of a log, and a hand-written scene would be a
//! picture of nothing - the one thing ADR-0060 says a fixture may not be. So
//! this scripts a real reader through the real core: GMAT Focus and Frontend
//! followed, some concepts answered often enough to be held, some once, some
//! long ago and slipping, a few only saved about, and a morning's work today -
//! cards answered, a note written, a page kept. Every tree, the mist and the
//! lanterns in the photographs come out of `brain_wire::scene` from that.

use brain_core::session::Session;
use serde_json::{json, Map, Value};

/// Saturday 26 September 2026, 10:30 in Delhi: mid Autumn Equinox.
const NOW: f64 = 1_790_380_800_000.0 + 5.0 * HOUR;
const HOUR: f64 = 3_600_000.0;
const DAY: f64 = 24.0 * HOUR;
/// India, for "today".
const IST: i16 = 330;

fn main() {
    // `--scene-for <fixture>`: the scene for a fixture that has no log to
    // replay - the week-in one - composed by the core from that fixture's own
    // answers, so its Today shot has a landscape that agrees with its census.
    let args: Vec<String> = std::env::args().collect();
    if let [_, flag, fixture] = args.as_slice() {
        if flag == "--scene-for" {
            println!("{}", scene_for(fixture));
            return;
        }
    }
    let (mut session, cards, titles) = loaded();
    let mut n = 0_u32;
    let mut next = || {
        n += 1;
        format!("op-{n:04}")
    };

    for exam in ["gmat", "frontend"] {
        let op = brain_wire::exam_chosen_op(&next(), NOW - 40.0 * DAY, exam).expect("op");
        brain_wire::append(&mut session, &op).expect("records");
    }

    let scope: Vec<String> =
        session.scope().into_keys().map(|c| c.as_str().to_owned()).collect();
    let on = |prefix: &str| -> Vec<String> {
        scope.iter().filter(|c| c.starts_with(prefix)).cloned().collect()
    };
    let gmat = on("quant/");
    let frontend = on("tech/frontend/");

    // Held: three good answers, the last two days ago.
    let held: Vec<&String> = gmat.iter().take(6).chain(frontend.iter().take(2)).collect();
    // Learned once, yesterday.
    let once: Vec<&String> =
        gmat.iter().skip(6).take(4).chain(frontend.iter().skip(2).take(1)).collect();
    // Learned once, long ago: slipping now.
    let slipping: Vec<&String> = gmat.iter().skip(10).take(3).collect();
    // Answered this morning: today's work.
    let today: Vec<&String> =
        gmat.iter().skip(13).take(4).chain(frontend.iter().skip(3).take(2)).collect();
    // Only saved about.
    let seen: Vec<&String> = gmat.iter().skip(17).take(3).collect();

    let mut answer = |session: &mut Session, concept: &str, at: f64| {
        let Some(card) = cards.get(concept) else { return };
        let ops = brain_wire::review_ops(session, &next(), at, card, 3, 6_000).expect("review");
        for op in serde_json::from_str::<Vec<Value>>(&ops).expect("ops") {
            brain_wire::append(session, &op.to_string()).expect("records");
        }
    };
    for concept in &held {
        for days_ago in [12.0, 9.0, 2.0] {
            answer(&mut session, concept, NOW - days_ago * DAY);
        }
    }
    for concept in &once {
        answer(&mut session, concept, NOW - DAY);
    }
    for concept in &slipping {
        answer(&mut session, concept, NOW - 25.0 * DAY);
    }
    for (i, concept) in today.iter().enumerate() {
        answer(&mut session, concept, NOW - 3.0 * HOUR + i as f64 * 60_000.0);
    }

    // A page kept three days ago that names three concepts, and one this
    // morning: the first makes them seen, the second is a lantern.
    let named: Vec<String> = seen.iter().filter_map(|c| titles.get(*c).cloned()).collect();
    for (capture, at, title) in [
        ("cap-old", NOW - 3.0 * DAY, "Three ideas worth a second look"),
        ("cap-today", NOW - 2.0 * HOUR, "A page kept this morning"),
    ] {
        let op = brain_wire::capture_saved_op(
            &next(),
            at,
            capture,
            &format!("https://example.test/{capture}"),
            title,
            "article",
            &format!("hash-{capture}"),
            900,
            None,
        )
        .expect("op");
        brain_wire::append(&mut session, &op).expect("records");
        if capture == "cap-old" {
            let text = format!("{title}\n{}", named.join(". "));
            let filed =
                brain_wire::sources::capture_touched_ops(&session, &next(), at, capture, &text)
                    .expect("filed");
            for op in serde_json::from_str::<Vec<Value>>(&filed).expect("ops") {
                brain_wire::append(&mut session, &op.to_string()).expect("records");
            }
        }
    }

    // A note written this morning.
    let op = brain_wire::note_created_op(&next(), NOW - HOUR, "note-today").expect("op");
    brain_wire::append(&mut session, &op).expect("records");

    let parse =
        |raw: String| -> Value { serde_json::from_str(&raw).expect("an answer parses") };
    let mut out = Map::new();
    out.insert(
        "about".into(),
        json!(
            "A real core five weeks in: GMAT Focus and Frontend followed, eight concepts \
             held, five learned once, three slipping, three only saved about, and this \
             morning six cards, a note and a page. Written by `cargo run -p brain-wire \
             --example landscape`, never by hand."
        ),
    );
    out.insert("now".into(), json!(NOW));
    out.insert("today".into(), parse(brain_wire::today(&session, NOW).expect("today")));
    out.insert("scene".into(), parse(brain_wire::scene(&session, NOW, IST).expect("scene")));
    // The same day's sky at five hours on the same clock, for the camera's
    // frames of the light (ADR-0095): first light, the morning's golden hour,
    // noon, sunset, and night.
    let midnight = NOW - 10.5 * HOUR;
    let hours: Vec<Value> = [6.0, 6.6, 12.0, 18.0, 21.5]
        .iter()
        .map(|hour| {
            parse(brain_wire::scene(&session, midnight + hour * HOUR, IST).expect("scene"))
                ["light"]
                .clone()
        })
        .collect();
    out.insert("hours".into(), Value::Array(hours));

    // The same reader as a partner sees them (ADR-0096): their shape, and
    // their shape with its warmth, drawn by the core for a phone that holds
    // the same syllabus - for the camera's frames of a partner's sheet.
    for (grain, key) in [("shape", "partnerShape"), ("warmth", "partnerWarmth")] {
        let op = brain_wire::sharing_allowed_op(&next(), NOW, grain).expect("op");
        brain_wire::append(&mut session, &op).expect("records");
        let shared = brain_wire::shared(&session, NOW).expect("shared");
        let scene =
            brain_wire::party::partner_scene(&session, &shared, NOW, IST).expect("a scene");
        out.insert(key.into(), parse(scene));
    }
    // And the QR a phone shows for a code, as the core draws it.
    out.insert(
        "qr".into(),
        parse(
            brain_wire::party::qr("https://11x-party.jhajhria2112.workers.dev/j/7K2M9QXD")
                .expect("qr"),
        ),
    );
    out.insert("mapNodes".into(), parse(brain_wire::map_nodes(&session, NOW).expect("nodes")));
    out.insert("exams".into(), parse(brain_wire::exams(&session).expect("exams")));
    println!("{}", serde_json::to_string_pretty(&Value::Object(out)).expect("serialises"));
}

/// Every shipped bundle, merged the way the app merges them; each concept's
/// first card; and each concept's title.
fn loaded() -> (
    Session,
    std::collections::BTreeMap<String, String>,
    std::collections::BTreeMap<String, String>,
) {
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
    let mut first_card = std::collections::BTreeMap::new();
    for card in &cards {
        if let (Some(id), Some(concept)) = (card["id"].as_str(), card["concept"].as_str()) {
            first_card.entry(concept.to_owned()).or_insert_with(|| id.to_owned());
        }
    }
    let mut titles = std::collections::BTreeMap::new();
    for concept in &concepts {
        if let (Some(id), Some(title)) = (concept["id"].as_str(), concept["title"].as_str()) {
            titles.insert(id.to_owned(), title.to_owned());
        }
    }
    let merged = json!({
        "format": 1,
        "concepts": concepts,
        "edges": edges,
        "cards": cards,
        "exams": exams,
    });
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &merged.to_string()).expect("the content loads");
    (session, first_card, titles)
}

/// The scene for a fixture with no log: its temperatures, its path's recall
/// and its instant, through `brain_core::scene::compose`. No work today - the
/// fixture does not say when its cards were answered.
fn scene_for(fixture: &str) -> String {
    use brain_core::ids::{ConceptId, ExamId};
    use brain_core::projection::Temperature;
    use brain_core::scene::{compose, light_at, PathInput, Work};
    use brain_core::time::{Now, Timestamp};

    let raw = std::fs::read_to_string(fixture).expect("the fixture reads");
    let f: Value = serde_json::from_str(&raw).expect("the fixture parses");
    let (session, _, _) = loaded();
    let now = f["now"].as_f64().expect("the fixture has its instant");
    let recall = f["today"]["recall"].as_f64().unwrap_or(0.0);
    let temperatures: std::collections::BTreeMap<String, Temperature> = f["mapNodes"]
        .as_array()
        .expect("map nodes")
        .iter()
        .filter_map(|n| {
            let state: Temperature = serde_json::from_value(n["state"].clone()).ok()?;
            Some((n["id"].as_str()?.to_owned(), state))
        })
        .collect();
    let exams: Vec<String> = f["today"]["exams"]
        .as_array()
        .expect("exams")
        .iter()
        .filter_map(|e| e.as_str().map(str::to_owned))
        .collect();
    let paths: Vec<PathInput> = exams
        .iter()
        .filter_map(|exam| {
            let syllabus = session.syllabus().get(&ExamId::new(exam))?;
            Some(PathInput { exam: ExamId::new(exam), size: syllabus.len(), recall })
        })
        .collect();
    let mut concepts: Vec<(ConceptId, Temperature)> = Vec::new();
    for exam in &exams {
        if let Some(syllabus) = session.syllabus().get(&ExamId::new(exam)) {
            for concept in syllabus.concepts() {
                let t =
                    temperatures.get(concept.as_str()).copied().unwrap_or(Temperature::Unlit);
                concepts.push((concept.clone(), t));
            }
        }
    }
    concepts.sort_by(|a, b| a.0.cmp(&b.0));
    concepts.dedup_by(|a, b| a.0 == b.0);
    let instant = Timestamp::from_millis(now as i64);
    let term = brain_core::season::term_at(instant);
    let light = light_at(Now::at(instant), IST);
    let due = f["today"]["due_cards"].as_u64().unwrap_or(0) as u32;
    let scene = compose(&paths, &concepts, Work::default(), term, light, due);
    let json: Value =
        serde_json::from_str(&brain_wire::scene_json(&scene).expect("serialises"))
            .expect("parses");
    serde_json::to_string_pretty(&json).expect("serialises")
}
