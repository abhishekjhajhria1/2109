//! What one reader shares reaching another (ADR-0096), through the boundary
//! both phones call.
//!
//! `what_leaves_for_the_party.rs` holds what the payload may carry. This file
//! holds what happens to it next: sealed on one phone for exactly one
//! partner, opened on theirs and on nobody else's, and drawn there as a
//! landscape that claims no more than the payload did - no warmth at `shape`,
//! no lanterns and no clouds at any grain.

use brain_core::session::Session;
use serde_json::Value;

/// Saturday 26 September 2026, 00:00 UTC.
const NOW: f64 = 1_790_380_800_000.0;

fn bundle() -> String {
    std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../content/gmat-quant.json"
    ))
    .expect("content/gmat-quant.json exists")
}

fn json(text: &str) -> Value {
    serde_json::from_str(text).expect("valid JSON")
}

fn record(session: &mut Session, op: Result<String, String>) {
    brain_wire::append(session, &op.expect("an op")).expect("it records");
}

/// Asha: GMAT, two cards answered, sharing at `grain`.
fn asha(grain: &str) -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle()).expect("the content loads");
    record(&mut session, brain_wire::exam_chosen_op("op-1", NOW - 86_400_000.0, "gmat"));
    let concepts: Vec<String> =
        session.scope().into_keys().take(2).map(|c| c.as_str().to_owned()).collect();
    for (i, concept) in concepts.iter().enumerate() {
        record(
            &mut session,
            brain_wire::card_created_op(
                &format!("op-c{i}"),
                NOW - 3_600_000.0,
                &format!("k{i}"),
                concept,
                "q",
                "a",
            ),
        );
        record(
            &mut session,
            brain_wire::card_reviewed_op(
                &format!("op-r{i}"),
                NOW - 3_000_000.0,
                &format!("k{i}"),
                3,
                4_000,
            ),
        );
    }
    record(&mut session, brain_wire::sharing_allowed_op("op-share", NOW - 1_000.0, grain));
    session
}

/// Bilal, who has the same syllabus loaded and follows nothing yet.
fn bilal() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, &bundle()).expect("the content loads");
    session
}

const ASHA_SECRET: &str = "0303030303030303030303030303030303030303030303030303030303030303";
const BILAL_SECRET: &str = "0505050505050505050505050505050505050505050505050505050505050505";
const CHEN_SECRET: &str = "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b";

fn public(secret: &str) -> String {
    json(&brain_wire::party::party_key(secret).expect("a key"))["public"]
        .as_str()
        .expect("hex")
        .to_owned()
}

fn nonce() -> String {
    "09".repeat(24)
}

#[test]
fn asha_seals_for_bilal_and_bilal_reads_exactly_what_she_shared() {
    let asha = asha("warmth");
    let shared = brain_wire::shared(&asha, NOW).expect("shared");
    let sealed = json(
        &brain_wire::party::party_seal(ASHA_SECRET, &public(BILAL_SECRET), &nonce(), &shared)
            .expect("seals"),
    )["sealed"]
        .as_str()
        .expect("base64")
        .to_owned();

    let opened = brain_wire::party::party_open(BILAL_SECRET, &public(ASHA_SECRET), &sealed)
        .expect("opens");
    assert_eq!(opened, shared, "byte for byte");
    assert!(
        brain_wire::party::party_open(CHEN_SECRET, &public(ASHA_SECRET), &sealed).is_err(),
        "and nobody else can"
    );
    assert!(
        !sealed.contains("quant") && !sealed.contains("warmth"),
        "the host carries nothing it can read"
    );
}

#[test]
fn her_landscape_on_his_phone_is_her_forest_under_his_sky() {
    let bilal = bilal();
    let warm = brain_wire::shared(&asha("warmth"), NOW).expect("shared");
    let scene =
        json(&brain_wire::party::partner_scene(&bilal, &warm, NOW, 330).expect("a scene"));
    let trees = scene["trees"].as_array().expect("trees");
    assert_eq!(trees.len(), 2, "only what she met");
    assert!(trees.iter().all(|t| t["stage"].is_string()), "warmth travelled, so it is drawn");
    assert_eq!(scene["peaks"][0]["exam"], "gmat", "the path her concepts fall on");
    assert_eq!(
        (scene["lanterns"].as_u64(), scene["clouds"].as_u64(), scene["due"].as_u64()),
        (Some(0), Some(0), Some(0)),
        "her day and her queue are not in the payload"
    );
    assert_eq!(scene["light"]["phase"], "dawn", "his clock: 05:30 in Delhi");

    let shape = brain_wire::shared(&asha("shape"), NOW).expect("shared");
    let scene =
        json(&brain_wire::party::partner_scene(&bilal, &shape, NOW, 330).expect("a scene"));
    assert!(
        scene["trees"].as_array().expect("trees").iter().all(|t| t["stage"].is_null()),
        "a shape carries no temperature, so no tree claims one"
    );
    assert_eq!(scene["mist"], 0.0);

    let nothing = brain_wire::shared(&asha("nothing"), NOW).expect("shared");
    assert_eq!(nothing, "null");
    assert_eq!(
        brain_wire::party::partner_scene(&bilal, &nothing, NOW, 330).expect("null"),
        "null"
    );
}

#[test]
fn a_code_is_read_however_it_is_typed_and_a_typo_is_said_as_one() {
    let minted = json(&brain_wire::party::party_code_mint("5a13c702ff").expect("a code"));
    let shown = minted["shown"].as_str().expect("shown");
    assert_eq!(shown.len(), 9);
    let read = json(&brain_wire::party::party_code(&shown.to_lowercase()).expect("reads"));
    assert_eq!(read["code"], minted["code"]);

    let mut typo = minted["code"].as_str().expect("code").to_owned().into_bytes();
    typo[2] = if typo[2] == b'7' { b'8' } else { b'7' };
    let error = brain_wire::party::party_code(std::str::from_utf8(&typo).expect("ascii"))
        .expect_err("a typo");
    assert!(error.contains("mistyped") || error.contains("check"), "said as a typo: {error}");
}

#[test]
fn the_qr_is_a_square_of_rows() {
    let qr = json(&brain_wire::party::qr("https://example.test/j/7K2M9QXD").expect("a code"));
    let size = qr["size"].as_u64().expect("size") as usize;
    let rows = qr["rows"].as_array().expect("rows");
    assert_eq!(rows.len(), size);
    assert!(rows.iter().all(|r| r.as_str().expect("row").len() == size));
    assert!(brain_wire::party::qr(&"x".repeat(400)).is_err(), "too long to be a link");
}
