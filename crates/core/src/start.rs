//! Day one, answered (ADR-0156).
//!
//! A new reader is asked a few things on the first launch: what they are
//! studying, what they would like to learn, when they go to the gym, and
//! whether they sleep at a fixed time. Every answer is an op the core already
//! knows (`ExamChosen`, `CourseSet`, `SkillSet`, `ConceptDeclared`,
//! `ExercisePlanSet`, `SleepSet`); this reads which of them exist.
//!
//! **Started** is the one thing a surface needs from it: whether the reader
//! has said what they are working towards. Only that question is required
//! (the owner, 9 Nov 2026: the others may be skipped, and a skipped schedule
//! is worked out from the phone). Until then the app shows the questions;
//! from then on, everything.

use crate::projection::life::SleepSaid;
use crate::rest::Hours;

/// What a reader has told the app about themselves, by kind.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Start {
    /// Whether they have said what they are working towards: an exam or
    /// role roadmap, a course, a skill or a topic of their own.
    pub started: bool,
    /// Roadmaps followed.
    pub exams: usize,
    /// Courses on the list.
    pub courses: usize,
    /// Skills on the list.
    pub skills: usize,
    /// Topics of their own.
    pub topics: usize,
    /// Whether an exercise plan is set.
    pub gym: bool,
    /// What they said about their sleep, if anything.
    pub sleep: Option<SleepSaid>,
    /// When they sleep, as the core uses it.
    pub hours: Hours,
}

/// Reads day one from the counts and the sleep answer.
pub fn start(
    exams: usize,
    courses: usize,
    skills: usize,
    topics: usize,
    gym: bool,
    sleep: Option<SleepSaid>,
    hours: Hours,
) -> Start {
    Start {
        started: exams + courses + skills + topics > 0,
        exams,
        courses,
        skills,
        topics,
        gym,
        sleep,
        hours,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn started_needs_something_to_work_towards_and_nothing_else() {
        let none = start(0, 0, 0, 0, true, None, Hours::USUAL);
        assert!(!none.started, "a gym plan alone is not a goal");
        for (e, c, s, t) in [(1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)] {
            assert!(start(e, c, s, t, false, None, Hours::USUAL).started);
        }
    }
}

// ---------------------------------------------------------------------------
// The first steps (ADR-0176)

/// One of a new reader's first steps on Today.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Step {
    /// Which: `timetable`, `keep` or `learn` - what a surface opens on a tap.
    pub key: &'static str,
    /// What to do, as a button says it: "Add your timetable".
    pub title: String,
    /// Why, in a line: "Take a photo of it. Your classes go into your day."
    pub said: String,
    /// Whether the log already holds it.
    pub done: bool,
    /// For `learn`: the topic it starts, when there is one.
    pub concept: Option<crate::ids::ConceptId>,
}

/// What the first steps are worked out from.
pub struct Firsts {
    /// Whether any weekly thing has times - a timetable brought in or typed.
    pub timetable: bool,
    /// Whether the reader kept anything: a note, a page, a screenshot.
    pub kept: bool,
    /// How many topics the reader has met.
    pub met: usize,
    /// The next topic on their path, its name, and how many others build on
    /// it, when there is one.
    pub next: Option<(crate::ids::ConceptId, String, usize)>,
}

/// A new reader's three first steps (ADR-0176): add a timetable, keep one
/// thing, learn a first topic - each done once the log holds it, and all
/// three gone from Today once every one is. Empty then.
///
/// The owner, 10 Nov 2026, asked what bothers them most: *it is not clear
/// what to do*. A day one that ends on an empty plan answers nothing; three
/// small things that each make the plan real answer it.
pub fn first_steps(firsts: &Firsts) -> Vec<Step> {
    let learn_said = match &firsts.next {
        Some((_, name, opens)) if *opens > 1 => {
            format!("{name}, about 5 minutes. {opens} other topics build on it.")
        }
        Some((_, name, _)) => format!("{name}, about 5 minutes."),
        None => "Pick something to learn on Path, about 5 minutes.".to_owned(),
    };
    let steps = vec![
        Step {
            key: "timetable",
            title: "Add your timetable".to_owned(),
            said: "Take a photo of it. Your classes go into your day.".to_owned(),
            done: firsts.timetable,
            concept: None,
        },
        Step {
            key: "keep",
            title: "Keep one thing".to_owned(),
            said: "Share a screenshot or write a note. Saekhi finds the dates in it."
                .to_owned(),
            done: firsts.kept,
            concept: None,
        },
        Step {
            key: "learn",
            title: "Learn your first topic".to_owned(),
            said: learn_said,
            done: firsts.met > 0,
            concept: firsts.next.as_ref().map(|(id, _, _)| id.clone()),
        },
    ];
    if steps.iter().all(|s| s.done) {
        Vec::new()
    } else {
        steps
    }
}

#[cfg(test)]
mod first_steps_tests {
    use super::*;
    use crate::ids::ConceptId;

    fn firsts(timetable: bool, kept: bool, met: usize) -> Firsts {
        Firsts {
            timetable,
            kept,
            met,
            next: Some((ConceptId::new("quant/integers"), "Integers".to_owned(), 38)),
        }
    }

    #[test]
    fn a_new_reader_has_three_steps_none_done() {
        let steps = first_steps(&firsts(false, false, 0));
        assert_eq!(steps.len(), 3);
        assert!(steps.iter().all(|s| !s.done));
        assert_eq!(steps[0].title, "Add your timetable");
        assert_eq!(steps[2].said, "Integers, about 5 minutes. 38 other topics build on it.");
        assert_eq!(steps[2].concept, Some(ConceptId::new("quant/integers")));
    }

    #[test]
    fn each_step_is_done_by_what_the_log_holds_and_all_go_once_all_are() {
        let steps = first_steps(&firsts(true, false, 0));
        assert!(steps[0].done && !steps[1].done && !steps[2].done);
        assert!(first_steps(&firsts(true, true, 1)).is_empty());
    }

    #[test]
    fn with_no_path_the_learning_step_points_at_path() {
        let steps = first_steps(&Firsts { timetable: false, kept: false, met: 0, next: None });
        assert_eq!(steps[2].said, "Pick something to learn on Path, about 5 minutes.");
        assert_eq!(steps[2].concept, None);
    }
}
