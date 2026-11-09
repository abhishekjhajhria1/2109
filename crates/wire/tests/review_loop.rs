//! The review loop, end to end, through the boundary every surface uses.
//!
//! # Why this file exists
//!
//! Everything downstream of a review was built and tested first: FSRS-6, the
//! per-user curve fit, five temperatures, the roadmap, the diagnosis of a
//! repeatedly failed card. Three hundred tests passed. And no surface could
//! put a single card into a log, so `due_cards` returned an empty vector for
//! every reader who ever installed this, and every one of those tests was
//! exercising a machine with nothing to run on.
//!
//! Nothing caught it because every test built its own cards as ops first. The
//! missing assertion was never about a projection - it was that the path a
//! *person* takes reaches the same place. That is what is asserted here, and
//! why these tests go through `brain_wire` rather than `brain_core`: the
//! boundary is the only thing all three surfaces share, so it is the only
//! place a parity guarantee can actually live (invariant I-9).

use brain_core::ids::{CardId, ConceptId};
use brain_core::session::Session;
use brain_core::time::{Now, Timestamp};

const DAY_MS: i64 = 86_400_000;
const START_MS: i64 = 1_700_000_000_000;

fn at(day: i64) -> f64 {
    (START_MS + day * DAY_MS) as f64
}

fn now(day: i64) -> Now {
    Now::at(Timestamp::from_millis(START_MS + day * DAY_MS))
}

/// A bundle with two concepts, one prerequisite edge and three questions.
fn bundle() -> &'static str {
    r#"{
      "format": 1,
      "concepts": [
        { "id": "arithmetic/fractions", "title": "Fractions" },
        { "id": "algebra/linear", "title": "Linear equations" }
      ],
      "edges": [
        { "from": "arithmetic/fractions", "kind": "requires", "to": "algebra/linear" }
      ],
      "cards": [
        { "id": "gq-frac-1", "concept": "arithmetic/fractions",
          "prompt": "1/2 + 1/3?", "answer": "5/6" },
        { "id": "gq-frac-2", "concept": "arithmetic/fractions",
          "prompt": "Invert and multiply divides by what?", "answer": "the reciprocal" },
        { "id": "gq-lin-1", "concept": "algebra/linear",
          "prompt": "Solve 2x + 3 = 11", "answer": "x = 4" }
      ],
      "exams": [
        { "id": "quant", "name": "Quant", "concepts": [
          { "concept": "arithmetic/fractions", "weight": "core" },
          { "concept": "algebra/linear", "weight": "core" }
        ] }
      ]
    }"#
}

/// Loads content, follows its one path, and returns a session that can be
/// asked something. On a path, because a reader with none is asked nothing
/// new (ADR-0158) - and day one puts every exam-taker on one (ADR-0156).
fn loaded() -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, bundle()).expect("the bundle loads");
    let op = brain_wire::exam_chosen_op("op-path", at(0), "quant").expect("an op");
    brain_wire::append(&mut session, &op).expect("it records");
    session
}

/// Runs one review the way a surface must: build the ops, record them in order.
fn review(session: &mut Session, op_id: &str, day: i64, card: &str, grade: u8) {
    let built = brain_wire::review_ops(session, op_id, at(day), card, grade, 4_000)
        .unwrap_or_else(|why| panic!("review_ops refused {card}: {why}"));

    let ops: Vec<serde_json::Value> = serde_json::from_str(&built).expect("an array of ops");
    for op in ops {
        brain_wire::append(session, &op.to_string()).expect("the op records");
    }
}

fn queue(session: &Session, day: i64) -> Vec<serde_json::Value> {
    serde_json::from_str(&brain_wire::due_cards(session, at(day)).expect("a queue"))
        .expect("an array")
}

// ---- the loop closes ----

#[test]
fn a_reader_who_has_done_nothing_is_still_asked_something() {
    // The whole bug, in one assertion. Before curated cards existed this was
    // empty for everybody, forever, and looked exactly like a reader who had
    // nothing due rather than a product with no questions in it.
    let session = loaded();
    let queue = queue(&session, 0);

    assert!(!queue.is_empty(), "a loaded deck must give a new reader something to answer");
    assert!(
        queue.iter().all(|card| card["is_new"] == true),
        "nothing has been answered yet, so every card is a first sight"
    );
}

#[test]
fn answering_a_curated_card_writes_it_into_the_reader_own_log() {
    let mut session = loaded();
    // Loading content writes nothing (ADR-0021); following the path is the
    // reader's one op.
    assert_eq!(session.op_count(), 1, "only the path chosen");

    review(&mut session, "op-1", 0, "gq-frac-1", 3);

    // Two more: the card became theirs, then they answered it.
    assert_eq!(session.op_count(), 3);
    assert!(
        session.knowledge().holds(&CardId::new("gq-frac-1")),
        "after one answer the card is in the log, not merely in the deck"
    );
}

#[test]
fn the_second_answer_to_the_same_card_writes_only_the_review() {
    let mut session = loaded();
    review(&mut session, "op-1", 0, "gq-frac-1", 3);
    review(&mut session, "op-2", 4, "gq-frac-1", 3);

    assert_eq!(session.op_count(), 4, "the path, then created once, answered twice");
}

#[test]
fn an_answered_card_comes_back_scheduled_rather_than_new() {
    let mut session = loaded();
    review(&mut session, "op-1", 0, "gq-frac-1", 1); // Again: due again soon.

    let later = queue(&session, 2);
    let asked = later
        .iter()
        .find(|card| card["card"] == "gq-frac-1")
        .expect("a failed card comes back");

    assert_eq!(asked["is_new"], false, "it has history now");
    assert!(
        asked["recall"].as_f64().expect("a number") > 0.0,
        "a card with history has a real recall estimate, not the 0 of a first sight"
    );
    assert_eq!(asked["prompt"], "1/2 + 1/3?", "the log carries its own words");
}

#[test]
fn the_answer_survives_the_card_being_dropped_from_a_later_syllabus() {
    // The reason a curated card is copied into the log rather than referenced.
    // A question withdrawn from the next bundle must not take somebody's
    // history with it - an append-only log promises exactly that.
    let mut session = loaded();
    review(&mut session, "op-1", 0, "gq-frac-1", 3);

    brain_wire::load_content(
        &mut session,
        r#"{"format":1,"concepts":[{"id":"arithmetic/fractions"}],"cards":[]}"#,
    )
    .expect("a bundle with no cards loads");

    assert!(session.deck().is_empty());
    assert!(
        session.knowledge().holds(&CardId::new("gq-frac-1")),
        "the reader keeps what they answered"
    );
    assert_eq!(session.knowledge().card(&CardId::new("gq-frac-1")).expect("kept").reps, 1);
}

#[test]
fn a_republished_bundle_corrects_a_question_nobody_has_answered() {
    let mut session = loaded();
    brain_wire::load_content(
        &mut session,
        r#"{"format":1,"concepts":[{"id":"arithmetic/fractions"}],
            "cards":[{"id":"gq-frac-1","concept":"arithmetic/fractions",
                      "prompt":"1/2 + 1/3?","answer":"5/6, not 2/5"}],
            "exams":[{"id":"quant","name":"Quant",
                      "concepts":[{"concept":"arithmetic/fractions","weight":"core"}]}]}"#,
    )
    .expect("the corrected bundle loads");

    let asked = queue(&session, 0);
    assert_eq!(asked[0]["answer"], "5/6, not 2/5", "a fix reaches an unanswered card");
}

// ---- what the queue is allowed to contain ----

#[test]
fn recall_comes_before_first_sight() {
    // Losing what you have in order to meet what you do not is the one trade a
    // spaced-repetition queue exists to prevent.
    let mut session = loaded();
    review(&mut session, "op-1", 0, "gq-frac-1", 1);

    let queue = queue(&session, 3);
    let first_new = queue.iter().position(|card| card["is_new"] == true);
    let last_old = queue.iter().rposition(|card| card["is_new"] == false);

    let (Some(first_new), Some(last_old)) = (first_new, last_old) else {
        panic!("this queue should hold both kinds: {queue:#?}");
    };
    assert!(last_old < first_new, "every card with history comes first");
}

#[test]
fn a_first_sight_offers_four_real_intervals() {
    // A surface must never compute an interval of its own, so a new card has
    // to arrive with the same four outcomes a reviewed one does. Without them
    // the review screen would have nothing to schedule from and would either
    // guess or refuse.
    let session = loaded();
    let card = &queue(&session, 0)[0];
    let schedule = card["schedule"].as_array().expect("four outcomes");

    assert_eq!(schedule.len(), 4);
    let days: Vec<f64> =
        schedule.iter().map(|s| s["intervalDays"].as_f64().expect("a number")).collect();

    assert!(days.iter().all(|d| *d >= 1.0), "no interval is shorter than a day: {days:?}");
    assert!(days[0] < days[3], "Again must schedule sooner than Easy: {days:?}");
}

#[test]
fn new_questions_stop_arriving_once_the_backlog_is_long() {
    // The rationing rule. Somebody who has not opened the app in a fortnight
    // does not need ten new questions on top of what they already owe.
    let mut deck = String::from(r#"{"format":1,"concepts":[{"id":"c"}],"cards":["#);
    for n in 0..80 {
        if n > 0 {
            deck.push(',');
        }
        deck.push_str(&format!(
            r#"{{"id":"k-{n:02}","concept":"c","prompt":"q{n}","answer":"a{n}"}}"#
        ));
    }
    deck.push_str(
        r#"],"exams":[{"id":"big","name":"Big","concepts":[{"concept":"c","weight":"core"}]}]}"#,
    );

    let mut session = Session::new();
    brain_wire::load_content(&mut session, &deck).expect("a big deck loads");
    // On its path: with none, nothing new is asked (ADR-0158).
    let op = brain_wire::exam_chosen_op("op-path", at(0), "big").expect("an op");
    brain_wire::append(&mut session, &op).expect("it records");

    // A fresh reader gets a session's worth, not the whole deck.
    assert_eq!(queue(&session, 0).len(), 10);

    // Fail fifty of them and the backlog closes the door.
    for n in 0..50 {
        review(&mut session, &format!("op-{n}"), 0, &format!("k-{n:02}"), 1);
    }

    let backlogged = queue(&session, 1);
    assert!(backlogged.len() >= 40, "the failures are all still owed");
    assert!(
        backlogged.iter().all(|card| card["is_new"] == false),
        "no new material while fifty answers are outstanding"
    );
}

#[test]
fn concepts_the_reader_has_met_are_asked_about_first() {
    // A question about something read yesterday is a review; one about
    // something never seen is a diagnostic. Both belong, but an opening run of
    // failures is how somebody decides this app is not for them.
    let mut session = loaded();

    let touched = brain_wire::concept_read_op("op-read", at(0), "algebra/linear")
        .expect("a read op builds");
    brain_wire::append(&mut session, &touched).expect("it records");

    let queue = queue(&session, 0);
    assert_eq!(
        queue[0]["concept"], "algebra/linear",
        "the concept they have actually met leads: {queue:#?}"
    );
}

#[test]
fn prerequisites_are_asked_about_before_what_they_unlock() {
    // Nobody is asked about quadratics before they are asked about factoring.
    // The order comes from the curated graph, which is the only thing that
    // knows it - the log cannot, because the reader has done nothing yet.
    let session = loaded();
    let queue = queue(&session, 0);

    let rank = |concept: &str| {
        queue.iter().position(|card| card["concept"] == concept).expect("asked about")
    };

    // The edge reads "fractions must be understood before linear", so the
    // questions about fractions are the ones asked first.
    assert!(rank("arithmetic/fractions") < rank("algebra/linear"), "{queue:#?}");
}

// ---- what the boundary refuses ----

#[test]
fn reviewing_a_card_nobody_has_and_no_deck_holds_is_refused_out_loud() {
    // The failure this replaces was silent: `Knowledge` drops a review of an
    // unknown card by design, so a surface using the bare review builder would
    // have written an op, seen no error, and watched the question come back
    // tomorrow unchanged.
    let session = loaded();
    let why = brain_wire::review_ops(&session, "op-1", at(0), "not-a-card", 3, 1_000)
        .expect_err("a card that exists nowhere is refused");

    assert!(why.contains("not-a-card"), "the message names the card: {why}");
    assert!(why.contains("deck"), "and says where it looked: {why}");
}

#[test]
fn a_retry_after_a_crash_produces_the_same_two_op_ids() {
    // What op ids are for. The creation op's id is derived from the review's,
    // so replaying the same user action is refused as a duplicate rather than
    // creating the card twice.
    let session = loaded();
    let once = brain_wire::review_ops(&session, "op-1", at(0), "gq-frac-1", 3, 4_000).unwrap();
    let twice = brain_wire::review_ops(&session, "op-1", at(0), "gq-frac-1", 3, 4_000).unwrap();

    assert_eq!(once, twice);

    let ops: Vec<serde_json::Value> = serde_json::from_str(&once).unwrap();
    assert_eq!(ops.len(), 2);
    assert_eq!(ops[0]["id"], "op-1~new");
    assert_eq!(ops[1]["id"], "op-1");
    assert_eq!(ops[0]["kind"]["op"], "card_created", "creation first, always");
}

#[test]
fn a_card_with_no_question_is_refused() {
    let empty = brain_wire::card_created_op("op-1", at(0), "k-1", "c", "   ", "an answer")
        .expect_err("a blank prompt is refused");
    assert!(empty.contains("question"), "{empty}");

    let unanswerable = brain_wire::card_created_op("op-1", at(0), "k-1", "c", "a question", "")
        .expect_err("a blank answer is refused");
    assert!(unanswerable.contains("answer"), "{unanswerable}");
}

#[test]
fn a_card_without_an_id_is_refused_by_name() {
    let why = brain_wire::load_content(
        &mut Session::new(),
        r#"{"format":1,"concepts":[{"id":"c"}],
            "cards":[{"id":"","concept":"c","prompt":"q","answer":"a"}]}"#,
    )
    .expect_err("an id-less card is refused");

    assert!(why.contains("\"c\""), "the message names the concept to look in: {why}");
}

// ---- the machine downstream actually runs now ----

#[test]
fn answering_cards_warms_the_concept_they_test() {
    // Mastery is earned through reviews and nothing else. Until a surface could
    // create a card, no concept could ever get past Seen - the top two
    // temperatures in this product were unreachable by construction.
    let mut session = loaded();
    let fractions = ConceptId::new("arithmetic/fractions");

    for (n, day) in [0, 3, 10, 25].into_iter().enumerate() {
        review(&mut session, &format!("op-{n}"), day, "gq-frac-1", 4);
        review(&mut session, &format!("op-b{n}"), day, "gq-frac-2", 4);
    }

    let warmth = session.knowledge().temperature(&fractions, now(26));
    assert_ne!(
        format!("{warmth:?}"),
        "Unlit",
        "four spaced successes must move a concept off unlit"
    );
    assert!(session.knowledge().recall(&fractions, now(26)) > 0.5);
}

#[test]
fn a_repeatedly_failed_card_reaches_the_diagnosis_that_was_written_for_it() {
    // `Session::diagnose` has always existed and could never fire, because
    // firing it needs a card with lapses and nothing could make a card.
    let mut session = loaded();
    for (n, day) in [0, 1, 2, 3].into_iter().enumerate() {
        review(&mut session, &format!("op-{n}"), day, "gq-lin-1", 1);
    }

    let found = session.diagnose(now(4));
    assert!(!found.is_empty(), "four failures in a row is what this feature is for");
    assert_eq!(found[0].card, CardId::new("gq-lin-1"));
    assert!(found[0].lapses >= 3);
}

#[test]
fn today_and_the_review_screen_agree_about_how_much_is_due() {
    // The one number a reader can check the app against. Today counting only
    // settled cards while the queue held ten first sights would be wrong in
    // the most visible place available.
    let session = loaded();

    let today: serde_json::Value =
        serde_json::from_str(&brain_wire::today(&session, at(0)).expect("today")).unwrap();
    assert_eq!(
        today["due_cards"].as_u64(),
        Some(queue(&session, 0).len() as u64),
        "Today and the queue must be the same length: {today}"
    );
    assert!(
        today["due_minutes"].as_u64().expect("minutes") > 0,
        "a queue with cards in it takes a non-zero amount of time: {today}"
    );
}
