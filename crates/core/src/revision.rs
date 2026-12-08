//! Revision for a course's exam, spread back from its date (ADR-0201, plan
//! `2026-12-08-goldmine` step 3).
//!
//! Practice tests and spaced practice are *"of high utility"*; rereading and
//! underlining *"of surprisingly low utility"* (Dunlosky et al., 2013;
//! `docs/memory/research/2026-12-08-goldmine-needs.md` §S3). So once a
//! course has an exam date, each day from two or three weeks out has one
//! session for it, and the last week's sessions are practice questions.
//!
//! Two halves: [`heard`] reads *"Physics exam on 12 Jan"* as a date for a
//! course the reader has, and [`due_today`] says which courses need a
//! session today. The planner places them; nothing here is written.

use crate::butler::local_day;
use crate::ids::CourseId;
use crate::projection::life::{Course, Life};
use crate::time::{Now, Timestamp};

const MINUTE: i64 = 60_000;
const DAY: i64 = 86_400_000;

/// Days before the exam revision starts, for a course under 4 credits.
pub const WINDOW: i64 = 14;
/// Days before the exam revision starts, for a course of 4 credits or more.
pub const WINDOW_HEAVY: i64 = 21;
/// Days added when the target is far off: the rest needs more than
/// [`FAR_OFF`] percent.
pub const WINDOW_FAR: i64 = 7;
/// What the rest of a course must score, in percent, for its target to
/// count as far off.
pub const FAR_OFF: u32 = 75;
/// The last days before an exam, when a session is practice questions.
pub const QUESTIONS: i64 = 7;
/// Revision sessions on one day, at most, nearest exam first: past three,
/// the day is only revision and the later ones would be cut at bed anyway.
pub const MOST_A_DAY: usize = 3;

/// A course's revision due today.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Due {
    /// Which course.
    pub course: CourseId,
    /// The block's title: *Revise Physics*, or *Physics: practice
    /// questions* in the last week.
    pub title: String,
    /// How long the session is.
    pub minutes: u16,
    /// Why today, in a sentence the log proves.
    pub why: String,
    /// Whole days to the exam.
    pub days: i64,
}

/// The session's length for a course: more for more credits, and more when
/// its target is far off.
fn minutes_for(course: &Course, far: bool) -> u16 {
    let base = match course.credits {
        0..=2 => 30,
        3 => 45,
        _ => 60,
    };
    if far {
        base + 15
    } else {
        base
    }
}

/// How many days before its exam a course's revision starts.
pub fn window_for(course: &Course) -> i64 {
    let base = if course.credits >= 4 { WINDOW_HEAVY } else { WINDOW };
    if far_off(course) {
        base + WINDOW_FAR
    } else {
        base
    }
}

fn far_off(course: &Course) -> bool {
    crate::life::standing(course).needed.is_some_and(|needed| needed > FAR_OFF)
}

/// The courses whose exam needs a session today, nearest exam first, at
/// most [`MOST_A_DAY`]. A course with no exam date, one whose exam is today
/// or past, or something done weekly that is not a class has none.
pub fn due_today(life: &Life, now: Now, utc_offset_minutes: i16) -> Vec<Due> {
    let today = local_day(now.instant(), utc_offset_minutes);
    let mut due: Vec<Due> = life
        .courses()
        .filter(|c| c.kind.is_class())
        .filter_map(|course| {
            let exam = local_day(course.exam?, utc_offset_minutes);
            let days = exam - today;
            if days < 1 || days > window_for(course) {
                return None;
            }
            let far = far_off(course);
            let name = &course.name;
            let (title, why) = if days <= QUESTIONS {
                (
                    format!("{name}: practice questions"),
                    match days {
                        1 => format!(
                            "The {name} exam is tomorrow. Answering questions sticks better \
                             than rereading."
                        ),
                        n => format!(
                            "{n} days to the {name} exam. Answering questions sticks better \
                             than rereading."
                        ),
                    },
                )
            } else {
                (
                    format!("Revise {name}"),
                    format!(
                        "{days} days to the {name} exam. A little each day beats cramming."
                    ),
                )
            };
            Some(Due {
                course: course.course.clone(),
                title,
                minutes: minutes_for(course, far),
                why,
                days,
            })
        })
        .collect();
    due.sort_by(|a, b| a.days.cmp(&b.days).then(a.course.cmp(&b.course)));
    due.truncate(MOST_A_DAY);
    due
}

/// An exam date said for a course the reader has.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Heard {
    /// Which course.
    pub course: CourseId,
    /// When the exam begins: the time said, or local midnight of the day.
    pub at: Timestamp,
    /// Whole days from today.
    pub days: i64,
}

/// Words that name an exam.
const EXAM_WORDS: &[&str] = &[
    "exam", "exams", "paper", "endsem", "endsems", "end-sem", "midsem", "midsems", "mid-sem",
    "final", "finals", "viva", "test",
];

/// Words that may sit around the course and the exam word.
const AROUND: &[&str] = &[
    "my", "the", "is", "on", "sem", "sems", "end", "mid", "of", "for", "a", "our", "will",
    "be", "semester", "exam's", "has", "have", "got",
];

/// Reads *"Physics exam on 12 Jan"*, *"my maths end sem is on the 15th"*
/// or *"DBMS paper on Monday"* as an exam date for one of `courses`. The
/// words need an exam word, a day said, and a course named by its own
/// words - nothing else left over. A question, a day already past, or a
/// course the reader does not have gives `None`, and the words are read by
/// the rest of Ask (a task called *Physics exam* on that day, as before).
pub fn heard(
    text: &str,
    courses: &[&Course],
    now: Now,
    utc_offset_minutes: i16,
) -> Option<Heard> {
    if text.contains('?') {
        return None;
    }
    let read = crate::intentions::read(text, now.instant(), utc_offset_minutes)?;
    let day = read.day?;
    let today = local_day(now.instant(), utc_offset_minutes);
    if day < today {
        return None;
    }
    // *End sem*, *mid semester*: one exam word.
    let title = read
        .title
        .to_lowercase()
        .replace("end semester", "endsem")
        .replace("mid semester", "midsem")
        .replace("end sem", "endsem")
        .replace("mid sem", "midsem");
    let words: Vec<String> = title
        .split(|c: char| c.is_whitespace() || c == ',' || c == '.' || c == ':')
        .filter(|w| !w.is_empty())
        .map(str::to_owned)
        .collect();
    if !words.iter().any(|w| EXAM_WORDS.contains(&w.as_str())) {
        return None;
    }
    let left: Vec<String> = words
        .into_iter()
        .filter(|w| !EXAM_WORDS.contains(&w.as_str()) && !AROUND.contains(&w.as_str()))
        .collect();
    if left.is_empty() {
        return None;
    }
    let names: Vec<String> = courses.iter().map(|c| c.name.to_lowercase()).collect();
    // Every word left must be the course's own: *Physics test series
    // registration* is not the Physics exam.
    let course = courses.iter().zip(&names).find(|(_, name)| {
        let own: Vec<&str> = name.split_whitespace().collect();
        left.iter().all(|w| own.contains(&w.as_str())) && left.len() * 2 >= own.len()
    })?;
    let minutes = i64::from(read.minutes.unwrap_or(0));
    let offset = i64::from(utc_offset_minutes) * MINUTE;
    let at = Timestamp::from_millis(day * DAY + minutes * MINUTE - offset);
    Some(Heard { course: course.0.course.clone(), at, days: day - today })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq};
    use crate::op::{CourseKind, Op, OpKind, PendingOp};
    use crate::projection::Projection;

    const IST: i16 = 330;
    /// Friday 6 November 2026, about 10:00 IST.
    const NOW: i64 = 1_793_939_400_000;

    fn today() -> i64 {
        local_day(Timestamp::from_millis(NOW), IST)
    }

    /// Local midnight `days` from today, in India.
    fn in_days(days: i64) -> Timestamp {
        Timestamp::from_millis((today() + days) * DAY - i64::from(IST) * MINUTE)
    }

    fn op(n: u64, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), Timestamp::from_millis(NOW - DAY), kind)
            .commit(Seq::new(n + 1))
    }

    fn course(id: &str, name: &str, credits: u8, kind: CourseKind) -> OpKind {
        OpKind::CourseSet {
            course: CourseId::new(id),
            name: name.into(),
            credits,
            min_attendance: 75,
            target: None,
            points: None,
            dropped: false,
            slots: Vec::new(),
            kind,
        }
    }

    fn exam(id: &str, days: i64) -> OpKind {
        OpKind::CourseExamSet { course: CourseId::new(id), at: Some(in_days(days)) }
    }

    fn life(kinds: Vec<OpKind>) -> Life {
        let mut life = Life::default();
        for (n, kind) in kinds.into_iter().enumerate() {
            life.apply(&op(n as u64, kind));
        }
        life
    }

    fn now() -> Now {
        Now::at(Timestamp::from_millis(NOW))
    }

    #[test]
    fn revision_starts_two_weeks_out_and_turns_to_questions_in_the_last_week() {
        let at = |days: i64| {
            due_today(
                &life(vec![course("phy", "Physics", 3, CourseKind::Class), exam("phy", days)]),
                now(),
                IST,
            )
        };
        assert!(at(15).is_empty(), "too early: the window is 14 days");
        let early = at(14);
        assert_eq!(early[0].title, "Revise Physics");
        assert_eq!(early[0].minutes, 45, "3 credits");
        assert_eq!(
            early[0].why,
            "14 days to the Physics exam. A little each day beats cramming."
        );
        let late = at(5);
        assert_eq!(late[0].title, "Physics: practice questions");
        assert_eq!(
            late[0].why,
            "5 days to the Physics exam. Answering questions sticks better than rereading."
        );
        assert_eq!(
            at(1)[0].why,
            "The Physics exam is tomorrow. Answering questions sticks better than rereading."
        );
        assert!(at(0).is_empty(), "nothing on the exam day");
        assert!(at(-2).is_empty(), "nothing after it");
    }

    #[test]
    fn more_credits_and_a_far_off_target_start_sooner_and_run_longer() {
        let heavy =
            life(vec![course("dsa", "Algorithms", 4, CourseKind::Class), exam("dsa", 20)]);
        let due = due_today(&heavy, now(), IST);
        assert_eq!(due.len(), 1, "4 credits: three weeks");
        assert_eq!(due[0].minutes, 60);

        // A target of 90 with 40 of 50 assessed marks at 40%: the rest needs
        // far more than 75%, so a week more and a quarter hour more.
        let far = life(vec![
            OpKind::CourseSet {
                course: CourseId::new("chem"),
                name: "Chemistry".into(),
                credits: 2,
                min_attendance: 75,
                target: Some(90),
                points: None,
                dropped: false,
                slots: Vec::new(),
                kind: CourseKind::Class,
            },
            OpKind::MarkRecorded {
                course: CourseId::new("chem"),
                label: "Mid-sem".into(),
                got: 20,
                out_of: 50,
                weight: 50,
            },
            exam("chem", 20),
        ]);
        let due = due_today(&far, now(), IST);
        assert_eq!(due.len(), 1, "14 + 7 days");
        assert_eq!(due[0].minutes, 45, "30 for 2 credits, and 15 more");
    }

    #[test]
    fn the_nearest_three_exams_come_first_and_a_weekly_thing_has_none() {
        let due = due_today(
            &life(vec![
                course("a", "Physics", 3, CourseKind::Class),
                course("b", "Maths", 3, CourseKind::Class),
                course("c", "Chemistry", 3, CourseKind::Class),
                course("d", "English", 3, CourseKind::Class),
                course("e", "Standup", 0, CourseKind::Weekly),
                exam("a", 9),
                exam("b", 3),
                exam("c", 6),
                exam("d", 12),
                exam("e", 2),
            ]),
            now(),
            IST,
        );
        let titles: Vec<&str> = due.iter().map(|d| d.title.as_str()).collect();
        assert_eq!(
            titles,
            ["Maths: practice questions", "Chemistry: practice questions", "Revise Physics"]
        );
    }

    #[test]
    fn a_course_set_again_keeps_its_exam_and_a_clear_takes_it_away() {
        let mut kinds = vec![course("phy", "Physics", 3, CourseKind::Class), exam("phy", 10)];
        kinds.push(course("phy", "Physics I", 4, CourseKind::Class));
        let kept = life(kinds.clone());
        assert_eq!(kept.course(&CourseId::new("phy")).unwrap().exam, Some(in_days(10)));
        kinds.push(OpKind::CourseExamSet { course: CourseId::new("phy"), at: None });
        assert_eq!(life(kinds).course(&CourseId::new("phy")).unwrap().exam, None);
        // A course the log does not know ignores it.
        assert!(life(vec![exam("ghost", 3)]).courses().next().is_none());
    }

    #[test]
    fn an_exam_date_is_heard_for_a_course_the_reader_has() {
        let held = life(vec![
            course("phy", "Physics", 3, CourseKind::Class),
            course("dbms", "Database Systems", 4, CourseKind::Class),
        ]);
        let courses: Vec<&Course> = held.courses().collect();
        let heard_on = |text: &str| heard(text, &courses, now(), IST);
        // Friday 6 Nov: Monday is 3 days on, 12 Nov is 6.
        for (text, course, days) in [
            ("Physics exam on 12 Nov", "phy", 6),
            ("my physics end sem is on 12 november", "phy", 6),
            ("Physics paper on Monday", "phy", 3),
            ("physics endsem monday", "phy", 3),
            ("Database Systems final on 12 Nov", "dbms", 6),
        ] {
            let got = heard_on(text).unwrap_or_else(|| panic!("{text}"));
            assert_eq!(got.course.as_str(), course, "{text}");
            assert_eq!(got.days, days, "{text}");
            assert_eq!(got.at, in_days(days), "{text}: local midnight with no time said");
        }
        assert_eq!(
            heard_on("Physics exam on 12 Nov at 10 am").unwrap().at,
            Timestamp::from_millis(in_days(6).as_millis() + 600 * MINUTE)
        );
        for text in [
            "when is my physics exam?",
            "Physics test series registration on 12 Nov",
            "Chemistry exam on 12 Nov",
            "Physics exam",
            "exam on 12 Nov",
            "Physics lab report due 12 Nov",
            "Physics exam on 1 Nov",
        ] {
            assert_eq!(heard_on(text), None, "{text}");
        }
    }
}
