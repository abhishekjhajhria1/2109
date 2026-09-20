//! The full twenty-one weight fit, at the boundary a surface actually uses.
//!
//! `fsrs.rs` proves the optimiser. This file proves the thing no core test
//! can: that the answer a **screen** gets is the right one, in the right
//! shape, and — far more often — that it is honestly nothing.
//!
//! ## Why most of this asserts a refusal
//!
//! A full-weight fit needs 400 scorable reviews across 40 cards, and then has
//! to beat the population default by 1% on chains it never trained on. For
//! almost every reader, for months, the correct answer is `null`. That is
//! I-29: **a calibration that has not earned its evidence returns `None`, and
//! the caller uses the population default.**
//!
//! It is also the half that breaks silently. A fit that wrongly returned
//! `Some` would not fail a test, would not fail a screen, and would show up
//! six weeks later as somebody having forgotten things the app said they knew.
//! A schedule change cannot be undone — you cannot un-forget somebody's cards
//! — so the worst case of fitting has to be that nothing happens (I-25).

use brain_core::session::Session;
use serde_json::Value;

const CONTENT: &str = r#"{
  "format": 1,
  "about": "One concept, so cards have somewhere to hang.",
  "concepts": [
    {"id": "prob/bayes", "title": "Bayes' theorem", "aliases": [],
     "explanation": "Turns the chance of the evidence into the chance of the cause."}
  ],
  "edges": [],
  "cards": [],
  "exams": []
}"#;

const DAY: f64 = 86_400_000.0;

fn json(text: &str) -> Value {
    serde_json::from_str(text).expect("valid JSON")
}

/// A reader with `cards` cards, each reviewed `each` times a week apart.
///
/// The first review of a card is never scorable — nothing predicted it — so a
/// card reviewed `n` times contributes `n - 1`.
fn reader(cards: usize, each: usize) -> Session {
    let mut session = Session::new();
    brain_wire::load_content(&mut session, CONTENT).expect("the fixture loads");

    for card in 0..cards {
        let id = format!("card-{card}");
        let made = brain_wire::card_created_op(
            &format!("op-new-{card}"),
            1_000.0,
            &id,
            "prob/bayes",
            "What does Bayes' theorem turn?",
            "The chance of the evidence into the chance of the cause.",
        )
        .expect("a card builds");
        brain_wire::append(&mut session, &made).expect("it records");

        // **Irregular on purpose, and deterministically so.** A history where
        // every card is answered Good exactly a week apart is not a memory,
        // it is a metronome - the loss surface over the weights is so smooth
        // that a three-candidate grid finds the same answer a twelve-candidate
        // one does, and a test built on it cannot tell a real search from a
        // token one. Found by mutation, 20 Sep 2026.
        //
        // No RNG: two devices must fit the same log identically (I-24), and a
        // fixture with a seed is a fixture somebody eventually reseeds.
        const GAPS: [f64; 8] = [1.0, 3.0, 7.0, 2.0, 14.0, 5.0, 21.0, 9.0];
        const GRADES: [u8; 8] = [3, 4, 3, 2, 3, 3, 1, 4];

        let mut when = 2_000.0;
        for turn in 0..each {
            when += GAPS[(turn + card) % GAPS.len()] * DAY;
            let done = brain_wire::card_reviewed_op(
                &format!("op-rev-{card}-{turn}"),
                when,
                &id,
                GRADES[(turn * 3 + card) % GRADES.len()],
                4_000,
            )
            .expect("a review builds");
            brain_wire::append(&mut session, &done).expect("it records");
        }
    }
    session
}

#[test]
fn a_reader_with_no_reviews_is_told_how_far_off_they_are_in_both_dimensions() {
    let out = brain_wire::weight_fit_progress(&Session::new()).expect("answers");
    let said = json(&out);

    assert_eq!(said["reviews"], 0);
    assert_eq!(said["cards"], 0);
    assert_eq!(said["reviews_needed"], 400);
    assert_eq!(said["cards_needed"], 40);
    assert_eq!(said["ready"], false);
}

#[test]
fn a_handful_of_cards_cannot_reach_the_review_floor_however_hard_they_are_ground() {
    // The case the second number exists for, and it turns out to be stronger
    // than a gate. A chain stops at `TRACE_REPS` reviews - the **head**, not
    // the tail, because the early repetitions are where the weights are
    // identifiable and review forty of a mature card says almost nothing
    // review four did not.
    //
    // So five cards cannot contribute four hundred scorable reviews *at all*,
    // no matter how many times they are answered. "Four hundred reviews of
    // five cards" is not a history this core can be handed, which is a better
    // guarantee than refusing it would have been.
    let ground = reader(5, 200);
    let said = json(&brain_wire::weight_fit_progress(&ground).expect("answers"));

    assert_eq!(said["cards"], 5);
    assert!(
        said["reviews"].as_u64().expect("a number") < 400,
        "the per-card cap is what makes this impossible rather than merely refused: {said}"
    );
    assert_eq!(said["ready"], false, "and a surface must be able to say which half: {said}");

    // And answering the same five cards for another year adds nothing.
    let harder = reader(5, 400);
    assert_eq!(
        brain_wire::weight_fit_progress(&harder).expect("answers"),
        brain_wire::weight_fit_progress(&ground).expect("answers"),
        "past the cap, more of the same cards is not more evidence"
    );
}

#[test]
fn enough_reviews_from_too_few_cards_is_still_not_enough() {
    // **The case both numbers exist for**, and the one a single count would
    // get wrong. Twenty cards at the per-card cap is four hundred and sixty
    // scorable reviews - past the review floor - from half the cards needed.
    // Twenty weights fitted to that would be twenty numbers describing twenty
    // items rather than a memory.
    let session = reader(20, 25);
    let said = json(&brain_wire::weight_fit_progress(&session).expect("answers"));

    assert!(
        said["reviews"].as_u64().expect("a number") >= 400,
        "the review floor is meant to be cleared here: {said}"
    );
    assert!(
        said["cards"].as_u64().expect("a number") < 40,
        "and the card floor is not: {said}"
    );
    assert_eq!(
        said["ready"], false,
        "a surface asking one question must not be told yes by half the evidence: {said}"
    );
}

#[test]
fn and_the_fit_itself_refuses_on_the_same_grounds() {
    // The gate and the answer have to agree. A `ready: false` beside a fit
    // that went ahead anyway would be a screen explaining why nothing has
    // happened while something happened.
    let mut session = reader(20, 25);
    assert_eq!(
        brain_wire::refit_all(&mut session, 0, 0).expect("answers").trim(),
        "null",
        "enough reviews from too few cards is not evidence about a memory"
    );
}

#[test]
fn forty_cards_reviewed_twice_is_not_enough_either() {
    let session = reader(40, 2);
    let said = json(&brain_wire::weight_fit_progress(&session).expect("answers"));

    assert_eq!(said["cards"], 40);
    assert!(said["reviews"].as_u64().expect("a number") < 400);
    assert_eq!(said["ready"], false);
}

#[test]
fn a_thin_history_changes_nothing_and_says_so_in_json() {
    let mut session = reader(3, 4);

    // The bytes a surface actually receives. `null` rather than an error,
    // because there is nothing wrong: there is simply not enough yet.
    let out = brain_wire::refit_all(&mut session, 0, 0).expect("answers");
    assert_eq!(out.trim(), "null", "the honest answer for almost every reader");
}

#[test]
fn a_refusal_leaves_the_schedule_exactly_where_it_was() {
    // The assertion that matters most in this file, and the one that would not
    // fail if `refit_all` silently half-applied something: whatever the fit
    // decided, the queue afterwards is the queue before.
    let mut session = reader(6, 6);
    let now = 2_000.0 + 40.0 * 7.0 * DAY;

    let before = brain_wire::due_cards(&session, now).expect("a queue");
    assert_eq!(brain_wire::refit_all(&mut session, 0, 0).expect("answers").trim(), "null");
    let after = brain_wire::due_cards(&session, now).expect("a queue");

    assert_eq!(before, after, "a refused fit must not move a single card");
}

#[test]
fn the_same_log_and_the_same_grid_give_the_same_answer_twice() {
    // I-24 at the wire. Two devices handed the same log and the same numbers
    // must reach identical weights, which is why the grid is counted in steps
    // and rounds and never in milliseconds — a time-boxed fit finds a
    // different answer on a fast phone than on a slow one.
    let mut once = reader(44, 12);
    let mut twice = reader(44, 12);

    let a = brain_wire::refit_all(&mut once, 8, 2).expect("answers");
    let b = brain_wire::refit_all(&mut twice, 8, 2).expect("answers");

    assert_eq!(a, b, "the same history fitted twice disagreed with itself");
}

#[test]
fn a_fit_that_is_kept_is_better_on_chains_it_never_saw() {
    // Spending more compute buys resolution, never permission: the held-out
    // margin is the gate and no amount of searching talks it past one. Forty
    // four cards at twelve reviews clears both floors, so this fixture does
    // produce a fit - and every number reported about it is measured on the
    // quarter the optimiser never trained on.
    let mut session = reader(44, 12);
    let out = brain_wire::refit_all(&mut session, 24, 6).expect("answers");
    assert_ne!(out.trim(), "null", "this fixture is meant to clear both floors");

    let said = json(&out);
    assert!(
        said["loss"].as_f64().expect("a held-out loss")
            < said["baseline"].as_f64().expect("a baseline"),
        "a fit that was kept must be better on what it never saw: {said}"
    );
    assert!(
        said["improvement"].as_f64().expect("an improvement") >= 0.01,
        "and better by at least the margin: {said}"
    );
    assert!(said["cards"].as_u64().expect("cards") >= 40, "from enough cards: {said}");
    assert!(said["samples"].as_u64().expect("samples") >= 400, "and enough reviews: {said}");

    // **The training loss is reported beside it, and they are not the same
    // number.** A fit far better on what it saw than on what it did not has
    // learned that reader's accidents; the margin gate refuses those, but the
    // gap belongs in the answer rather than being inferred from a refusal.
    //
    // The ordering is the normal shape of a held-out split and is what makes
    // the two fields distinguishable at all: a wire that reported the training
    // loss twice would look exactly like a fit that generalised perfectly.
    let held_out = said["loss"].as_f64().expect("a held-out loss");
    let trained = said["train_loss"].as_f64().expect("a training loss");
    assert!(
        trained < held_out,
        "the fit should do better on what it trained on than on what it did not: {said}"
    );

    // And the headline number is arithmetic on the other two rather than a
    // separate claim, so a surface can show either and never contradict itself.
    let baseline = said["baseline"].as_f64().expect("a baseline");
    let expected = (baseline - held_out) / baseline;
    assert!(
        (said["improvement"].as_f64().expect("an improvement") - expected).abs() < 1e-12,
        "improvement has to be the held-out gain, not the training one: {said}"
    );
}

#[test]
fn a_fitted_reader_is_actually_rescheduled() {
    // The point of all of it. `refit_all` rebuilds every stability against the
    // new weights, so a kept fit has to be visible in what the core says is
    // due - otherwise the whole thing is an expensive number nobody feels.
    let mut session = reader(44, 12);
    let now = 2_000.0 + 60.0 * 7.0 * DAY;

    let before = brain_wire::due_cards(&session, now).expect("a queue");
    assert_ne!(brain_wire::refit_all(&mut session, 0, 0).expect("answers").trim(), "null");
    let after = brain_wire::due_cards(&session, now).expect("a queue");

    assert_ne!(before, after, "a kept fit that changed no schedule changed nothing");
}

#[test]
fn zero_means_the_default_grid_rather_than_no_grid() {
    // A caller that passes 0 is asking for the sensible thing, not for a fit
    // with no candidates. Both ways of asking for the default agree.
    let mut a = reader(44, 12);
    let mut b = reader(44, 12);

    assert_eq!(
        brain_wire::refit_all(&mut a, 0, 0).expect("answers"),
        brain_wire::refit_all(&mut b, 12, 4).expect("answers"),
        "0 has to mean the documented default, or the C header is lying"
    );
}
