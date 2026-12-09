//! Day one, answered (ADR-0156).
//!
//! A new reader is asked a few things on the first launch: what they are
//! studying, what they would like to learn, when they go to the gym, and
//! whether they sleep at a fixed time. Every answer is an op the core already
//! knows (`ExamChosen`, `CourseSet`, `SkillSet`, `ConceptDeclared`,
//! `ExercisePlanSet`, `SleepSet`); this reads which of them exist.
//!
//! **Started** is the one thing a surface needs from it: whether the reader
//! has answered enough to begin. Since ADR-0185 that is day one's first
//! question - what fills their days (`DaysSaid`) - or, for a reader from
//! before it, something they are working towards. Nobody is turned away for
//! having nothing to study (the owner, 16 Nov 2026: *"let's build it for
//! managers working in any industry"*). Until then the app shows the
//! questions; from then on, everything.

use crate::op::Days;
use crate::projection::life::SleepSaid;
use crate::rest::Hours;

/// What a reader has told the app about themselves, by kind.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Start {
    /// Whether they may begin: they said what fills their days, or they have
    /// something they are working towards - an exam or role roadmap, a
    /// course, a skill or a topic of their own.
    pub started: bool,
    /// What fills their days, if they said (ADR-0185).
    pub days: Option<Days>,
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

/// Reads day one from the first answer, the counts and the sleep answer.
#[allow(clippy::too_many_arguments)]
pub fn start(
    days: Option<Days>,
    exams: usize,
    courses: usize,
    skills: usize,
    topics: usize,
    gym: bool,
    sleep: Option<SleepSaid>,
    hours: Hours,
) -> Start {
    Start {
        started: days.is_some() || exams + courses + skills + topics > 0,
        days,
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
    fn started_needs_the_first_answer_or_something_to_work_towards() {
        let none = start(None, 0, 0, 0, 0, true, None, Hours::USUAL);
        assert!(!none.started, "a gym plan alone does not begin");
        for (e, c, s, t) in [(1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)] {
            assert!(start(None, e, c, s, t, false, None, Hours::USUAL).started);
        }
    }

    #[test]
    fn whatever_fills_the_days_nobody_is_turned_away() {
        // ADR-0185: a working person with nothing to study begins.
        for days in Days::ALL {
            let s = start(Some(days), 0, 0, 0, 0, false, None, Hours::USUAL);
            assert!(s.started, "{days:?} with no goal still begins");
            assert_eq!(s.days, Some(days));
        }
    }
}

// ---------------------------------------------------------------------------
// The first steps (ADR-0176)

/// The key `OfferDeclined` carries when the reader taps *Not now* on the
/// first steps: they never come back (ADR-0157's rule for every offer).
pub const FIRST_STEPS_OFFER: &str = "first-steps";

/// One of a new reader's first steps on Today.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Step {
    /// Which, and so what a tap opens: `timetable` (the timetable import),
    /// `keep` (the capture sheet), `work` (the work-hours sheet), `learn`
    /// (the topic in [`Step::concept`]), `practise` (the skill in
    /// [`Step::skill`]) or `path` (the Path tab).
    pub key: &'static str,
    /// What to do, as a button says it: "Add your timetable".
    pub title: String,
    /// Why, in a line: "Take a photo of it. Your classes go into your day."
    pub said: String,
    /// Whether the log already holds it.
    pub done: bool,
    /// For `learn`: the topic it starts.
    pub concept: Option<crate::ids::ConceptId>,
    /// For `practise`: the skill whose sheet it opens.
    pub skill: Option<crate::ids::SkillId>,
}

/// What the first steps are worked out from.
pub struct Firsts {
    /// Whether the reader tapped *Not now* on them.
    pub declined: bool,
    /// Whether the reader named any course: only then is there a timetable
    /// to add. Someone with an exam and no college has none.
    pub courses: bool,
    /// Whether any weekly thing has times - a timetable brought in or typed.
    pub timetable: bool,
    /// Whether the reader kept anything: a note, a page, a screenshot.
    pub kept: bool,
    /// How many topics the reader has met.
    pub met: usize,
    /// Whether any practice was logged.
    pub practised: bool,
    /// The next topic on their path, its name, and how many others build on
    /// it, when there is one.
    pub next: Option<(crate::ids::ConceptId, String, usize)>,
    /// A skill they practise, when they have one: the first they named.
    pub skill: Option<(crate::ids::SkillId, String)>,
    /// What fills their days, when they said (ADR-0185): a reader who does
    /// not study is asked to pick something to get better at, not to learn,
    /// and one who works is asked for their work hours (ADR-0192).
    pub days: Option<Days>,
    /// Whether the reader answered the work-hours sheet - hours, or *No
    /// fixed hours* (ADR-0192).
    pub work_hours: bool,
}

/// A new reader's first steps (ADR-0176): add a timetable (when they named
/// courses), keep one thing, and start improving - learn a first topic,
/// practise a skill once, or pick something on Path, whichever is theirs.
/// Each is done once the log holds it. Empty once all are done, or once the
/// reader said *Not now*.
///
/// **A reader who works is also asked for their work hours** (ADR-0192), so
/// the gym and study land after work - but that step never holds the card
/// up on its own: once the others are done the card goes, and a card gone
/// does not come back for it. Settings is the way in after that.
///
/// The owner, 10 Nov 2026, asked what bothers them most: *it is not clear
/// what to do*. A day one that ends on an empty plan answers nothing; a few
/// small things that each make the plan real answer it. **Every step is one
/// the reader can finish**: a step nobody could complete would keep the card
/// on Today for good.
pub fn first_steps(firsts: &Firsts) -> Vec<Step> {
    if firsts.declined {
        return Vec::new();
    }
    let mut steps = Vec::new();
    if firsts.courses || firsts.timetable {
        steps.push(Step {
            key: "timetable",
            title: "Add your timetable".to_owned(),
            said: "Take a photo of it. Your classes go into your day.".to_owned(),
            done: firsts.timetable,
            concept: None,
            skill: None,
        });
    }
    steps.push(Step {
        key: "keep",
        title: "Keep one thing".to_owned(),
        said: "Share a screenshot or write a note. Saekhi finds the dates in it.".to_owned(),
        done: firsts.kept,
        concept: None,
        skill: None,
    });
    if firsts.days.is_some_and(Days::works) {
        steps.push(Step {
            key: "work",
            title: "Add your work hours".to_owned(),
            said: "So the gym and study land after work.".to_owned(),
            done: firsts.work_hours,
            concept: None,
            skill: None,
        });
    }
    let improving = firsts.met > 0 || firsts.practised;
    steps.push(match (&firsts.next, &firsts.skill) {
        (Some((id, name, opens)), _) => Step {
            key: "learn",
            title: "Learn your first topic".to_owned(),
            said: if *opens > 1 {
                format!("{name}, about 5 minutes. {opens} other topics build on it.")
            } else {
                format!("{name}, about 5 minutes.")
            },
            done: improving,
            concept: Some(id.clone()),
            skill: None,
        },
        (None, Some((id, name))) => Step {
            key: "practise",
            title: format!("Practise {name} once"),
            said: "Start its clock, or tell Ask how long you practised.".to_owned(),
            done: improving,
            concept: None,
            skill: Some(id.clone()),
        },
        (None, None) if firsts.days.is_some_and(|d| !d.studies()) => Step {
            key: "path",
            title: "Pick something to get better at".to_owned(),
            said: "A skill, a goal or a roadmap, on Path.".to_owned(),
            done: improving,
            concept: None,
            skill: None,
        },
        (None, None) => Step {
            key: "path",
            title: "Pick something to learn".to_owned(),
            said: "A roadmap or a skill of your own, on Path.".to_owned(),
            done: improving,
            concept: None,
            skill: None,
        },
    });
    // The work step is never the one that keeps the card up.
    if steps.iter().filter(|s| s.key != "work").all(|s| s.done) {
        Vec::new()
    } else {
        steps
    }
}

#[cfg(test)]
mod first_steps_tests {
    use super::*;
    use crate::ids::{ConceptId, SkillId};

    fn firsts(timetable: bool, kept: bool, met: usize) -> Firsts {
        Firsts {
            declined: false,
            courses: true,
            timetable,
            kept,
            met,
            practised: false,
            next: Some((ConceptId::new("quant/integers"), "Integers".to_owned(), 38)),
            skill: None,
            days: None,
            work_hours: false,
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
    fn someone_with_no_courses_is_not_asked_for_a_timetable() {
        let steps = first_steps(&Firsts { courses: false, ..firsts(false, false, 0) });
        assert_eq!(steps.iter().map(|s| s.key).collect::<Vec<_>>(), vec!["keep", "learn"]);
    }

    #[test]
    fn with_a_skill_and_no_path_the_step_is_to_practise_it_once() {
        let guitar = SkillId::new("guitar");
        let mut f = firsts(false, false, 0);
        f.next = None;
        f.skill = Some((guitar.clone(), "Guitar".to_owned()));
        let steps = first_steps(&f);
        assert_eq!(steps[2].key, "practise");
        assert_eq!(steps[2].title, "Practise Guitar once");
        assert_eq!(steps[2].skill, Some(guitar));
        // One practice logged finishes it, though no topic was met.
        f.practised = true;
        assert!(first_steps(&f)[2].done);
    }

    #[test]
    fn with_neither_the_step_points_at_path_and_can_still_be_finished() {
        let mut f = firsts(false, false, 0);
        f.next = None;
        let steps = first_steps(&f);
        assert_eq!(steps[2].key, "path");
        assert_eq!(steps[2].title, "Pick something to learn");
        // A student is still asked to learn; a working person to get better.
        // (By its key: a working reader's work-hours step comes before it.)
        let path =
            |f: &Firsts| first_steps(f).into_iter().find(|s| s.key == "path").unwrap().title;
        f.days = Some(Days::Studying);
        assert_eq!(path(&f), "Pick something to learn");
        f.days = Some(Days::Working);
        assert_eq!(path(&f), "Pick something to get better at");
    }

    #[test]
    fn not_now_takes_them_away_for_good() {
        assert!(first_steps(&Firsts { declined: true, ..firsts(false, false, 0) }).is_empty());
    }

    #[test]
    fn a_reader_who_works_is_asked_for_their_work_hours_until_they_answer() {
        for days in [Days::Working, Days::Both] {
            let asked = Firsts { days: Some(days), ..firsts(false, false, 0) };
            let steps = first_steps(&asked);
            let work = steps.iter().find(|s| s.key == "work").expect("asked");
            assert_eq!(work.title, "Add your work hours");
            assert_eq!(work.said, "So the gym and study land after work.");
            assert!(!work.done);
            let answered = first_steps(&Firsts { work_hours: true, ..asked });
            assert!(
                answered.iter().any(|s| s.key == "work" && s.done),
                "a tick, as the others"
            );
        }
    }

    #[test]
    fn a_reader_who_does_not_work_is_never_asked_for_work_hours() {
        for days in [None, Some(Days::Studying), Some(Days::Other)] {
            let steps = first_steps(&Firsts { days, ..firsts(false, false, 0) });
            assert!(steps.iter().all(|s| s.key != "work"), "{days:?}");
        }
    }

    #[test]
    fn the_work_step_never_brings_back_a_finished_card() {
        // Everything else done, work hours not: the card goes, as it would
        // have before the step existed.
        let done = Firsts { days: Some(Days::Working), ..firsts(true, true, 1) };
        assert!(first_steps(&done).is_empty());
        // With something else still to do, the work step rides along.
        let open = Firsts { days: Some(Days::Working), ..firsts(true, false, 1) };
        assert!(first_steps(&open).iter().any(|s| s.key == "work"));
    }
}
