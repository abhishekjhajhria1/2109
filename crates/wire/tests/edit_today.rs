//! Edit Today at the boundary (ADR-0195): what `today_set_op` refuses, what
//! `composition` answers, and the sections a day carries.

use brain_core::session::Session;
use serde_json::Value;

const AT: f64 = 1_765_090_800_000.0;

fn record(session: &mut Session, op_json: &str) {
    brain_wire::append(session, op_json).expect("the op records");
}

fn json(text: &str) -> Value {
    serde_json::from_str(text).expect("json")
}

#[test]
fn an_unknown_word_an_old_band_and_a_repeat_are_refused() {
    assert!(brain_wire::today_set_op("op", AT, "student", "due_soon,money", "money").is_ok());
    assert!(
        brain_wire::today_set_op("op", AT, "just_the_day", "", "").is_ok(),
        "all off is a list"
    );
    let refused = |setup: &str, bands: &str| {
        brain_wire::today_set_op("op", AT, setup, bands, "").expect_err("refused")
    };
    assert!(refused("teacher", "money").contains("unknown setup"));
    assert!(refused("work", "money,weather").contains("unknown section weather"));
    assert!(refused("work", "waiting").contains("unknown section waiting"), "an old band");
    assert!(refused("work", "money,money").contains("twice"));
}

#[test]
fn a_tile_must_be_a_section_on_today_and_named_once() {
    let tiles = |tiles: &str| brain_wire::today_set_op("op", AT, "work", "money,goals", tiles);
    assert!(tiles("goals,money").is_ok(), "any order");
    assert!(tiles("review")
        .expect_err("refused")
        .contains("tile review is not a section on Today"));
    assert!(tiles("money,money").expect_err("refused").contains("twice"));
}

#[test]
fn a_reader_who_never_chose_is_shown_just_the_day_with_the_rest_off() {
    let composition = json(&brain_wire::composition(&Session::new()).expect("composition"));
    assert_eq!(composition["setup"], "just_the_day");
    assert_eq!(composition["said"], "Just the day");
    assert_eq!(composition["chosen"], false);
    let sections = composition["sections"].as_array().expect("sections");
    assert_eq!(sections.len(), 11, "every section is listed, on or off");
    assert_eq!(sections[0]["key"], "get_back_to");
    assert_eq!(sections[0]["on"], true);
    assert_eq!(sections[1]["key"], "due_soon");
    assert_eq!(sections[2]["on"], false);
    assert_eq!(sections[0]["about"], "People you said you'd reply to");
    let setups: Vec<&str> = composition["setups"]
        .as_array()
        .expect("setups")
        .iter()
        .map(|s| s["name"].as_str().expect("name"))
        .collect();
    assert_eq!(setups, ["Student", "Work", "Learner", "Just the day"]);
    // Each setup carries its own sections, so a tap on it sends them back and
    // no surface keeps a copy of a preset.
    let student: Vec<&str> = composition["setups"][0]["sections"]
        .as_array()
        .expect("a setup's sections")
        .iter()
        .map(|s| s.as_str().expect("word"))
        .collect();
    assert_eq!(student, ["due_soon", "timetable", "get_back_to", "review", "money"]);
    let words =
        |field: &str| composition["setups"][0][field].to_string().replace(['[', ']', '"'], "");
    assert_eq!(words("tiles"), "timetable,review,money");
    assert!(brain_wire::today_set_op("op", AT, "student", &words("sections"), &words("tiles"))
        .is_ok());
    // Off Today, a section says the look it takes once switched on.
    let goals = sections.iter().find(|s| s["key"] == "goals").expect("goals");
    assert_eq!((goals["on"].as_bool(), goals["tile"].as_bool()), (Some(false), Some(true)));
    assert_eq!(sections[0]["tile"], false, "Get back to is a list to tick");
}

#[test]
fn the_day_carries_the_sections_with_every_word_from_the_core() {
    let mut session = Session::new();
    record(
        &mut session,
        &brain_wire::today_set_op("op-t", AT, "work", "money,practice", "money").expect("op"),
    );
    let day = json(&brain_wire::tasks::day(&session, AT + 3.6e6, 330, "[]", -1).expect("day"));
    let sections = day["sections"].as_array().expect("sections");
    assert_eq!(sections.len(), 2);
    assert_eq!(sections[0]["key"], "money");
    assert_eq!(sections[0]["name"], "Money");
    assert_eq!(sections[0]["lines"][0]["title"], "Nothing spent yet");
    assert_eq!(sections[0]["lines"][0]["open"], "money");
    assert_eq!(sections[1]["name"], "Practice");
    assert_eq!(sections[1]["lines"][0]["open"], "practice");
    assert!(sections[1]["lines"][0]["id"].is_null());
    // Money is a tile, every word from the core; Practice is rows and so
    // carries no tile.
    assert_eq!(sections[0]["look"], "tile");
    let tile = &sections[0]["tile"];
    assert_eq!(tile["figure"], "₹0");
    assert_eq!(tile["line"], "Nothing spent yet");
    assert_eq!(tile["words"], false);
    assert_eq!(tile["open"], "money");
    assert_eq!(tile["button"]["plus"], true);
    assert_eq!(tile["button"]["does"], "open");
    assert_eq!(tile["button"]["said"], "Add what you spent");
    assert_eq!(tile["fill"], "personal");
    assert_eq!(sections[1]["look"], "rows");
    assert!(sections[1].get("tile").is_none());
}
