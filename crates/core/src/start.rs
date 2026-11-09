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
