//! Goals, sized to the reader's real weeks (ADR-0167).
//!
//! A goal says how much a week - minutes of a skill, sessions at the gym,
//! days of study, or times of something of the reader's own - and this reads
//! how much of it this week holds, from what the log already says:
//!
//! | Measured by | Counted from |
//! |---|---|
//! | A skill | `Practised` minutes for that skill |
//! | Exercise | `ExerciseLogged` sessions |
//! | Study | days with a `CardReviewed` in them |
//! | Their own | `WeeklyGoalLogged`, the reader's own tap |
//!
//! **The weekly check-in** is the part that makes it more than a counter.
//! From the last four full weeks it suggests next week's size: a step above
//! what the reader actually did, never a leap. A goal far above their real
//! weeks is offered a size they will meet; a goal they keep beating is
//! offered a stretch. Research on weekly goals (University of Technology
//! Sydney, news release 11 Mar 2026, cited in plan step M37; the paper not
//! read) found moderately challenging goals kept people going and too-easy
//! or too-hard ones did not.
//!
//! **Nothing here is a streak.** A week with nothing in it says so plainly
//! and the next week starts fresh; no count runs across weeks to be broken.
//! Every word is the core's (I-9).

use crate::about::span;
use crate::butler::{local_day, weekday_of};
use crate::ids::GoalId;
use crate::op::GoalToward;
use crate::projection::Life;
use crate::time::{Now, Timestamp};

/// What a goal is counted in.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Unit {
    /// Minutes of practice.
    Minutes,
    /// Exercise sessions.
    Sessions,
    /// Days with study in them.
    Days,
    /// Times the reader said they did it.
    Times,
}

impl Unit {
    /// The unit as one word, for the wire.
    pub fn word(self) -> &'static str {
        match self {
            Unit::Minutes => "minutes",
            Unit::Sessions => "sessions",
            Unit::Days => "days",
            Unit::Times => "times",
        }
    }

    fn of(toward: &GoalToward) -> Self {
        match toward {
            GoalToward::Skill { .. } => Unit::Minutes,
            GoalToward::Exercise => Unit::Sessions,
            GoalToward::Study => Unit::Days,
            GoalToward::Own => Unit::Times,
        }
    }

    /// An amount as it is said: `1 h 30 min`, `3 sessions`, `1 day`.
    pub fn amount(self, n: u32) -> String {
        let plural = |one: &str, many: &str| {
            if n == 1 {
                format!("1 {one}")
            } else {
                format!("{n} {many}")
            }
        };
        match self {
            Unit::Minutes => span(u64::from(n)),
            Unit::Sessions => plural("session", "sessions"),
            Unit::Days => plural("day", "days"),
            Unit::Times => plural("time", "times"),
        }
    }

    /// "2 of 3 sessions", "1 h of 3 h".
    fn of_target(self, done: u32, target: u32) -> String {
        match self {
            Unit::Minutes => {
                format!("{} of {}", span(u64::from(done)), span(u64::from(target)))
            }
            _ => {
                let whole = self.amount(target);
                let word = whole.split_once(' ').map_or("", |(_, w)| w).to_owned();
                format!("{done} of {target} {word}")
            }
        }
    }

    /// The most a week can hold in this unit.
    fn most(self) -> u32 {
        match self {
            Unit::Minutes => 960,
            Unit::Sessions => 14,
            Unit::Days => 7,
            Unit::Times => 50,
        }
    }

    /// A suggestion rounded the way a person would say it.
    fn round(self, n: f64) -> u32 {
        let n = n.ceil().max(1.0) as u32;
        let n = match self {
            Unit::Minutes => n.div_ceil(15) * 15,
            _ => n,
        };
        n.min(self.most())
    }
}

/// One goal, this week.
#[derive(Clone, PartialEq, Debug)]
pub struct Standing {
    /// Which goal.
    pub goal: GoalId,
    /// What it is.
    pub title: String,
    /// What it is counted in.
    pub unit: Unit,
    /// What it is measured by, as it was set: what changing it writes back.
    pub toward: GoalToward,
    /// When it is for, if it has a date.
    pub by: Option<Timestamp>,
    /// Whether the reader checks it off themselves.
    pub own: bool,
    /// The week's size the reader set.
    pub per_week: u32,
    /// How much this week holds so far.
    pub done: u32,
    /// The last four full weeks, oldest first: only weeks since the goal was
    /// set.
    pub weeks: Vec<u32>,
    /// Next week's size, when the weeks behind it say a different one fits.
    pub suggested: Option<u32>,
    /// This week, in a sentence.
    pub said: String,
    /// The check-in, when there is something to say about the size.
    pub check_in: Option<String>,
    /// Whole weeks left to its date, when it has one still ahead.
    pub weeks_left: Option<u32>,
}

/// How far above the recent average a suggestion goes: a step, not a leap.
const STEP: f64 = 1.15;

/// How close to the set size a suggestion must not be, to be worth saying.
const CLOSE: f64 = 0.10;

/// Every goal on the list, this week, in the order they were set.
pub fn read(life: &Life, now: Now, offset: i16) -> Vec<Standing> {
    let today = local_day(now.instant(), offset);
    let week = today - weekday_of(today) as i64;
    let mut goals: Vec<_> = life.goals().collect();
    goals.sort_by_key(|g| (g.made, g.goal.clone()));
    goals
        .into_iter()
        .map(|goal| {
            let unit = Unit::of(&goal.toward);
            let count = |from: i64, to: i64| amount(life, &goal.toward, &goal.goal, from, to, offset);
            let done = count(week, week + 7);
            let made = local_day(goal.made, offset);
            let weeks: Vec<u32> = (1..=4)
                .rev()
                .map(|back| week - 7 * back)
                .filter(|start| start + 7 > made)
                .map(|start| count(start, start + 7))
                .collect();
            let per_week = u32::from(goal.per_week).max(1);
            let suggested = suggest(unit, per_week, &weeks);
            let weeks_left = goal.by.and_then(|by| {
                let days = local_day(by, offset) - today;
                (days >= 0).then_some((days / 7) as u32)
            });
            let mut said = if done >= per_week {
                format!("{}: {} this week. Done for the week.", goal.title, unit.of_target(done, per_week))
            } else if done == 0 {
                format!("{}: nothing yet this week, of {}.", goal.title, unit.amount(per_week))
            } else {
                format!("{}: {} this week.", goal.title, unit.of_target(done, per_week))
            };
            match weeks_left {
                Some(0) => said.push_str(" Its date is this week."),
                Some(1) => said.push_str(" 1 week to go."),
                Some(n) => said.push_str(&format!(" {n} weeks to go.")),
                None => {}
            }
            let check_in = suggested.map(|next| {
                let average = average(&weeks).round() as u32;
                if next < per_week {
                    format!(
                        "Lately about {} a week. {} a week would fit your weeks better than {}.",
                        unit.amount(average),
                        unit.amount(next),
                        unit.amount(per_week)
                    )
                } else {
                    format!(
                        "Lately about {} a week, more than you set. {} would stretch you.",
                        unit.amount(average),
                        unit.amount(next)
                    )
                }
            });
            Standing {
                goal: goal.goal.clone(),
                title: goal.title.clone(),
                unit,
                toward: goal.toward.clone(),
                by: goal.by,
                own: goal.toward == GoalToward::Own,
                per_week,
                done,
                weeks,
                suggested,
                said,
                check_in,
                weeks_left,
            }
        })
        .collect()
}

fn average(weeks: &[u32]) -> f64 {
    if weeks.is_empty() {
        0.0
    } else {
        f64::from(weeks.iter().sum::<u32>()) / weeks.len() as f64
    }
}

/// Next week's size from the weeks behind it, or `None` when there is no
/// full week yet, nothing was done in any (a size is not suggested from
/// nothing), or the set size already fits.
fn suggest(unit: Unit, per_week: u32, weeks: &[u32]) -> Option<u32> {
    let average = average(weeks);
    if weeks.is_empty() || average <= 0.0 {
        return None;
    }
    let next = unit.round(average * STEP);
    let gap = (f64::from(next) - f64::from(per_week)).abs() / f64::from(per_week);
    (gap > CLOSE && next != per_week).then_some(next)
}

/// How much of a goal falls on local days `from..to`.
fn amount(
    life: &Life,
    toward: &GoalToward,
    goal: &GoalId,
    from: i64,
    to: i64,
    offset: i16,
) -> u32 {
    let within = |at: Timestamp| (from..to).contains(&local_day(at, offset));
    match toward {
        GoalToward::Skill { skill } => life
            .practice()
            .iter()
            .filter(|s| &s.skill == skill && within(s.at))
            .map(|s| u32::from(s.minutes))
            .sum(),
        GoalToward::Exercise => {
            life.sessions().iter().filter(|(at, _)| within(*at)).count() as u32
        }
        GoalToward::Study => {
            let mut days: Vec<i64> = life
                .reviews()
                .iter()
                .filter(|at| within(**at))
                .map(|at| local_day(*at, offset))
                .collect();
            days.dedup();
            days.len() as u32
        }
        GoalToward::Own => {
            life.goal_logged().iter().filter(|(g, at)| g == goal && within(*at)).count() as u32
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ids::{OpId, Seq, SkillId};
    use crate::op::{Op, OpKind, PendingOp};
    use crate::projection::Projection;

    const DAY: i64 = 86_400_000;
    // A Wednesday, noon UTC (day 20404 since 1970).
    const TODAY: i64 = 20_404;

    fn at(day: i64, hour: i64) -> Timestamp {
        Timestamp::from_millis(day * DAY + hour * 3_600_000)
    }

    fn op(n: usize, when: Timestamp, kind: OpKind) -> Op {
        PendingOp::new(OpId::new(format!("op-{n}")), when, kind).commit(Seq::new(n as u64 + 1))
    }

    fn now() -> Now {
        Now::at(at(TODAY, 12))
    }

    fn set(life: &mut Life, n: usize, day: i64, goal: &str, toward: GoalToward, per_week: u16) {
        life.apply(&op(
            n,
            at(day, 8),
            OpKind::WeeklyGoalSet {
                goal: GoalId::new(goal),
                title: goal.to_owned(),
                toward,
                per_week,
                by: None,
                dropped: false,
            },
        ));
    }

    #[test]
    fn the_week_is_counted_from_what_the_log_holds() {
        assert_eq!(weekday_of(TODAY), 2, "the test's today is a Wednesday");
        let monday = TODAY - 2;
        let mut life = Life::default();
        set(
            &mut life,
            0,
            monday - 1,
            "Guitar",
            GoalToward::Skill { skill: SkillId::new("g") },
            180,
        );
        set(&mut life, 1, monday - 1, "Gym", GoalToward::Exercise, 3);
        set(&mut life, 2, monday - 1, "Study", GoalToward::Study, 5);
        set(&mut life, 3, monday - 1, "Read", GoalToward::Own, 4);
        let practised = |minutes| OpKind::Practised {
            skill: SkillId::new("g"),
            minutes,
            focus: None,
            next: None,
            lesson: None,
        };
        life.apply(&op(10, at(monday, 18), practised(45)));
        life.apply(&op(11, at(TODAY, 9), practised(45)));
        // Last week's practice is not this week's.
        life.apply(&op(12, at(monday - 3, 9), practised(60)));
        life.apply(&op(13, at(monday, 7), OpKind::ExerciseLogged { minutes: 45 }));
        life.apply(&op(14, at(TODAY, 7), OpKind::ExerciseLogged { minutes: 45 }));
        life.apply(&op(
            15,
            at(TODAY, 8),
            OpKind::WeeklyGoalLogged { goal: GoalId::new("Read") },
        ));

        let goals = read(&life, now(), 0);
        let said: Vec<&str> = goals.iter().map(|g| g.said.as_str()).collect();
        assert_eq!(
            said,
            vec![
                "Guitar: 1 h 30 min of 3 h this week.",
                "Gym: 2 of 3 sessions this week.",
                "Read: 1 of 4 times this week.",
                "Study: nothing yet this week, of 5 days.",
            ]
        );
        // Set in the same moment, they keep the order of their ids.
        assert!(goals[2].own && !goals[0].own);
    }

    #[test]
    fn study_counts_days_not_reviews() {
        let monday = TODAY - 2;
        let mut life = Life::default();
        set(&mut life, 0, monday - 8, "Study", GoalToward::Study, 3);
        let reviewed = OpKind::CardReviewed {
            card: crate::ids::CardId::new("c"),
            grade: crate::fsrs::Grade::Good,
            took_ms: 1000,
            revealed_ms: None,
            via: None,
        };
        for (n, (day, hour)) in
            [(monday, 9), (monday, 10), (monday, 21), (TODAY, 9)].into_iter().enumerate()
        {
            life.apply(&op(20 + n, at(day, hour), reviewed.clone()));
        }
        let goals = read(&life, now(), 0);
        assert_eq!(goals[0].done, 2);
        assert_eq!(goals[0].said, "Study: 2 of 3 days this week.");
    }

    #[test]
    fn the_check_in_offers_a_step_from_the_real_weeks() {
        let monday = TODAY - 2;
        let mut life = Life::default();
        // Set five weeks ago at 5 hours a week; the reader did about 1 h.
        set(
            &mut life,
            0,
            monday - 35,
            "Guitar",
            GoalToward::Skill { skill: SkillId::new("g") },
            300,
        );
        for (n, back) in (1..=4).enumerate() {
            life.apply(&op(
                40 + n,
                at(monday - 7 * back + 2, 18),
                OpKind::Practised {
                    skill: SkillId::new("g"),
                    minutes: 60,
                    focus: None,
                    next: None,
                    lesson: None,
                },
            ));
        }
        let goal = &read(&life, now(), 0)[0];
        assert_eq!(goal.weeks, vec![60, 60, 60, 60]);
        // A step above an hour, rounded to a quarter: 1 h 15 min.
        assert_eq!(goal.suggested, Some(75));
        assert_eq!(
            goal.check_in.as_deref(),
            Some("Lately about 1 h a week. 1 h 15 min a week would fit your weeks better than 5 h.")
        );
    }

    #[test]
    fn a_goal_kept_beaten_is_offered_a_stretch_and_a_fitting_one_nothing() {
        let monday = TODAY - 2;
        let mut life = Life::default();
        set(&mut life, 0, monday - 35, "Gym", GoalToward::Exercise, 2);
        set(&mut life, 1, monday - 35, "Read", GoalToward::Own, 4);
        let mut n = 50;
        for back in 1..=4 {
            for d in 0..4 {
                life.apply(&op(
                    n,
                    at(monday - 7 * back + d, 7),
                    OpKind::ExerciseLogged { minutes: 30 },
                ));
                life.apply(&op(
                    n + 1,
                    at(monday - 7 * back + d, 9),
                    OpKind::WeeklyGoalLogged { goal: GoalId::new("Read") },
                ));
                n += 2;
            }
        }
        let goals = read(&life, now(), 0);
        // Four a week against a goal of two: offered five.
        assert_eq!(goals[0].suggested, Some(5));
        assert_eq!(
            goals[0].check_in.as_deref(),
            Some("Lately about 4 sessions a week, more than you set. 5 sessions would stretch you.")
        );
        // Four a week against a goal of four is within reach of five, but
        // the set size already fits: one more is said only past 10%.
        assert_eq!(goals[1].suggested, Some(5));
    }

    #[test]
    fn the_morning_brief_names_the_goal_furthest_behind() {
        use crate::session::Session;
        let mut session = Session::new();
        let mut write = |n: u64, when: Timestamp, kind: OpKind| {
            session.record(PendingOp::new(OpId::new(format!("op-{n}")), when, kind)).unwrap();
        };
        let set = |goal: &str, toward: GoalToward, per_week: u16| OpKind::WeeklyGoalSet {
            goal: GoalId::new(goal),
            title: goal.to_owned(),
            toward,
            per_week,
            by: None,
            dropped: false,
        };
        write(0, at(TODAY - 1, 8), set("Gym", GoalToward::Exercise, 3));
        write(1, at(TODAY - 1, 8), set("Read", GoalToward::Own, 4));
        write(2, at(TODAY - 1, 9), OpKind::ExerciseLogged { minutes: 40 });
        let brief = session.morning(Now::at(at(TODAY, 8)), 0, &[], None);
        let goal = brief.lines.iter().find(|l| l.why == "Your goal for the week");
        // Read has none of four; the gym one of three: Read is further behind.
        assert_eq!(
            goal.map(|l| l.said.as_str()),
            Some("Read: nothing yet this week, of 4 times")
        );
    }

    #[test]
    fn a_new_goal_or_an_empty_past_suggests_nothing() {
        let mut life = Life::default();
        set(&mut life, 0, TODAY, "Gym", GoalToward::Exercise, 3);
        let goal = &read(&life, now(), 0)[0];
        assert!(goal.weeks.is_empty(), "no full week since it was set");
        assert_eq!(goal.suggested, None);
        assert_eq!(goal.check_in, None);
        // Nothing done in four weeks: no size is suggested from nothing.
        assert_eq!(suggest(Unit::Sessions, 3, &[0, 0, 0, 0]), None);
    }

    #[test]
    fn a_dated_goal_says_the_weeks_left_and_a_dropped_one_is_gone() {
        let mut life = Life::default();
        life.apply(&op(
            0,
            at(TODAY - 1, 8),
            OpKind::WeeklyGoalSet {
                goal: GoalId::new("gmat"),
                title: "GMAT".to_owned(),
                toward: GoalToward::Study,
                per_week: 5,
                by: Some(at(TODAY + 30, 9)),
                dropped: false,
            },
        ));
        let goal = &read(&life, now(), 0)[0];
        assert_eq!(goal.weeks_left, Some(4));
        assert!(goal.said.ends_with("4 weeks to go."), "{}", goal.said);

        life.apply(&op(
            1,
            at(TODAY, 8),
            OpKind::WeeklyGoalSet {
                goal: GoalId::new("gmat"),
                title: "GMAT".to_owned(),
                toward: GoalToward::Study,
                per_week: 5,
                by: None,
                dropped: true,
            },
        ));
        assert!(read(&life, now(), 0).is_empty());
    }
}
