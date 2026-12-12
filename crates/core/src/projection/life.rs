//! Life around the studying (ADR-0145): the exercise plan and the sessions
//! done, the courses the reader takes with their classes and marks, what they
//! said is in the way of a task, and the day they keep light.
//!
//! A fold of what the reader said and did. Everything that needs the clock -
//! where this week's sessions go, how many classes can still be missed, what
//! the end-sem needs - is a query in `crate::life`.

use std::collections::BTreeMap;

use crate::ids::{CaptureId, CourseId, GoalId, OpId, SkillId, TaskId};
use crate::op::{
    ClassSlot, CourseKind, ExerciseKind, GoalToward, Meal, Obstacle, Op, OpKind, SpendKind,
    Weekday, WorkSlot,
};
use crate::projection::Projection;
use crate::time::Timestamp;

/// The longest course name or mark label kept.
pub const LONGEST_NAME: usize = 60;

/// Sessions kept, newest last. A few years of a gym habit is well under this.
const RECENT_SESSIONS: usize = 1_000;

/// Classes a week one course may hold in its timetable (ADR-0146).
pub const MOST_SLOTS: usize = 14;

/// The longest goal title kept (ADR-0167).
pub const LONGEST_GOAL: usize = 80;

/// The most a goal may ask for in a week: sixteen hours of a skill, or a
/// count nobody does more of in seven days.
pub const MOST_PER_WEEK: u16 = 960;

/// Review instants kept for study goals, newest last.
const RECENT_REVIEWS: usize = 20_000;

/// The longest description of a spend kept (ADR-0168).
pub const LONGEST_SPEND: usize = 60;

/// Stretches of work a week kept (ADR-0192): two a day.
pub const MOST_WORK_SLOTS: usize = 14;

/// The longest one stretch of work may run, in minutes (ADR-0192): sixteen
/// hours, which a double shift reaches and nothing a person works goes past.
pub const LONGEST_SHIFT: u16 = 960;

/// A spend the reader logged and has not taken back (ADR-0168).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Spend {
    /// The `Spent` op's own id, which names it.
    pub id: OpId,
    /// When it was logged.
    pub at: Timestamp,
    /// How much, in the currency's smallest unit.
    pub minor: u32,
    /// The currency's three-letter code.
    pub currency: String,
    /// What it was on, in the reader's words.
    pub on: String,
    /// What kind of spending.
    pub kind: SpendKind,
}

/// A three-letter currency code, upper case, or nothing for anything else.
fn currency_code(raw: &str) -> Option<String> {
    let code = raw.trim().to_ascii_uppercase();
    (code.len() == 3 && code.bytes().all(|b| b.is_ascii_uppercase())).then_some(code)
}

/// A goal on the list, as the last `WeeklyGoalSet` left it (ADR-0167).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct WeeklyGoal {
    /// Which goal.
    pub goal: GoalId,
    /// What it is, in the reader's words.
    pub title: String,
    /// What it is measured by.
    pub toward: GoalToward,
    /// How much a week the reader means, in the measure's own unit.
    pub per_week: u16,
    /// When it is for, if it has a date.
    pub by: Option<Timestamp>,
    /// When it was first set.
    pub made: Timestamp,
}

/// The exercise plan, as the last `ExercisePlanSet` left it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct ExercisePlan {
    /// What kind of exercise.
    pub kind: ExerciseKind,
    /// Sessions a week.
    pub per_week: u8,
    /// Minutes a session.
    pub minutes: u16,
    /// The earliest local minute a session may start.
    pub from: u16,
    /// The latest local minute a session may end.
    pub until: u16,
    /// Whether sessions are hard.
    pub hard: bool,
}

/// One course, as its last `CourseSet` left it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Course {
    /// Which course.
    pub course: CourseId,
    /// What it is called.
    pub name: String,
    /// Its credits.
    pub credits: u8,
    /// The attendance it needs, in percent.
    pub min_attendance: u8,
    /// The final percent aimed for.
    pub target: Option<u8>,
    /// The grade point received, out of 10.
    pub points: Option<u8>,
    /// Classes attended.
    pub attended: u32,
    /// Classes held (attended or missed).
    pub held: u32,
    /// The marks recorded, in the order they came.
    pub marks: Vec<Mark>,
    /// When it was first set.
    pub made: Timestamp,
    /// When its classes are in a week, by day and start (ADR-0146).
    pub slots: Vec<ClassSlot>,
    /// A class, or something else the reader does every week (ADR-0146).
    pub kind: CourseKind,
    /// When a class of it was last marked, attended or missed (ADR-0157).
    pub last_marked: Option<Timestamp>,
    /// When its most recent classes were marked, oldest first, at most
    /// [`RECENT_MARKS`] (ADR-0191): a course that meets twice in a day needs
    /// each class's own mark, which `last_marked` alone cannot tell apart.
    pub recent_marks: Vec<Timestamp>,
    /// When its next exam begins, once the reader said (ADR-0201).
    pub exam: Option<Timestamp>,
}

/// How many mark times a course keeps: more than a course meets in one day.
pub const RECENT_MARKS: usize = 8;

/// One mark in one assessment.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Mark {
    /// What it was.
    pub label: String,
    /// What was got.
    pub got: u16,
    /// Out of what.
    pub out_of: u16,
    /// Its weight in the final percent.
    pub weight: u8,
}

/// Practice sessions kept, newest last: ten years of a daily habit (ADR-0153).
const RECENT_PRACTICE: usize = 20_000;

/// The longest focus or next-time note kept with a session.
pub const LONGEST_NOTE: usize = 140;

/// One skill, as its last `SkillSet` left it (ADR-0153).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Skill {
    /// Which skill.
    pub skill: SkillId,
    /// What it is called.
    pub name: String,
    /// The hours worked towards; 10,000 when the reader named none.
    pub target_hours: u32,
    /// Sessions a week the reader means to put in.
    pub per_week: u8,
    /// Minutes a session.
    pub minutes: u16,
    /// When it was first set.
    pub made: Timestamp,
}

/// One practice session.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Session {
    /// When it ended.
    pub at: Timestamp,
    /// Which skill.
    pub skill: SkillId,
    /// How long, in minutes.
    pub minutes: u16,
    /// What it worked on.
    pub focus: Option<String>,
    /// What to work on next time.
    pub next: Option<String>,
    /// The saved lesson it was spent on, if any.
    pub lesson: Option<CaptureId>,
}

/// When the reader said they sleep, as the last `SleepSet` left it
/// (ADR-0156). Read with the nights by `crate::rest::hours`.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct SleepSaid {
    /// Whether at a fixed time; when not, the hours are worked out.
    pub fixed: bool,
    /// Bed, local minutes past midnight.
    pub bed: u16,
    /// Waking, local minutes past midnight.
    pub wake: u16,
}

/// How often a task was put off, and what the reader said is in the way.
#[derive(Clone, Default, PartialEq, Eq, Debug)]
pub struct Putting {
    /// When the reader last planned it for.
    pub planned: Option<Timestamp>,
    /// How many times its planned time moved later.
    pub laters: u32,
    /// The last answer to "What's in the way?", and when it was given.
    pub obstacle: Option<(Timestamp, Obstacle)>,
}

/// Life around the studying, as the log says it.
#[derive(Clone, Default, PartialEq, Debug)]
pub struct Life {
    exercise: Option<ExercisePlan>,
    /// Sessions done: when, and how long.
    sessions: Vec<(Timestamp, u16)>,
    /// When the reader said a session would not happen.
    skipped: Vec<Timestamp>,
    courses: BTreeMap<CourseId, Course>,
    /// Courses taken off the list, kept so a class marked later still counts
    /// if the course comes back.
    dropped: BTreeMap<CourseId, Course>,
    putting: BTreeMap<TaskId, Putting>,
    light: Option<Weekday>,
    skills: BTreeMap<SkillId, Skill>,
    /// Skills taken off the list, kept so they come back with their hours.
    dropped_skills: BTreeMap<SkillId, Skill>,
    practice: Vec<Session>,
    sleep: Option<SleepSaid>,
    /// What fills the reader's days, as the last `DaysSaid` left it.
    days: Option<crate::op::Days>,
    /// When the reader works, as the last `WorkHoursSet` left it (ADR-0192):
    /// `None` when never asked, empty for "no fixed hours". Sorted, each
    /// slot inside the limits, at most [`MOST_WORK_SLOTS`].
    work: Option<Vec<WorkSlot>>,
    /// The reader's rules for their days (ADR-0183), with their own words,
    /// the last `RuleSet` of each, until `RuleDropped`.
    rules: BTreeMap<crate::ids::RuleId, (String, crate::op::Rule)>,
    /// Days the reader is off (ADR-0203), as local days, the last
    /// `DayOffSet` of each.
    days_off: std::collections::BTreeSet<i64>,
    /// Offers the reader said "Not now" to (ADR-0157), by key.
    declined: std::collections::BTreeSet<String>,
    /// The scroll watch: minutes in one app, and which apps (ADR-0157).
    scroll: Option<(u16, Vec<String>)>,
    /// Goals on the list (ADR-0167).
    goals: BTreeMap<GoalId, WeeklyGoal>,
    /// Goals taken off, kept so what was done toward them still counts if
    /// they come back.
    dropped_goals: BTreeMap<GoalId, WeeklyGoal>,
    /// Each time the reader did a goal of their own, oldest first.
    goal_logged: Vec<(GoalId, Timestamp)>,
    /// When cards were reviewed, oldest first: what a study goal counts days
    /// of. Only the instants: which card and how it went is the deck's.
    reviews: Vec<Timestamp>,
    /// Spends logged and not taken back, by the `Spent` op's id (ADR-0168).
    spends: BTreeMap<OpId, Spend>,
    /// Spends taken back, so a `Spent` that arrives after its drop (from
    /// another device) stays taken back.
    dropped_spends: std::collections::BTreeSet<OpId>,
    /// The weekly budget and its currency, if the reader set one.
    budget: Option<(u32, String)>,
    /// Water logged, oldest first: when, and glasses (negative takes back)
    /// (ADR-0171).
    water: Vec<(Timestamp, i8)>,
    /// Meals logged, oldest first: when, which, and whether eaten.
    meals: Vec<(Timestamp, Meal, bool)>,
    /// Glasses a day the reader means to drink; 0 is none.
    water_goal: u8,
}

impl Projection for Life {
    fn apply(&mut self, op: &Op) {
        match &op.kind {
            OpKind::ExercisePlanSet { kind, per_week, minutes, from, until, hard } => {
                self.exercise =
                    (*per_week > 0 && *minutes > 0 && from < until).then(|| ExercisePlan {
                        kind: *kind,
                        per_week: (*per_week).min(14),
                        minutes: (*minutes).min(300),
                        from: (*from).min(24 * 60),
                        until: (*until).min(24 * 60),
                        hard: *hard,
                    });
            }
            OpKind::ExerciseLogged { minutes } => {
                self.sessions.push((op.at, (*minutes).min(600)));
                if self.sessions.len() > RECENT_SESSIONS {
                    self.sessions.remove(0);
                }
            }
            OpKind::ExerciseSkipped => {
                self.skipped.push(op.at);
                if self.skipped.len() > RECENT_SESSIONS {
                    self.skipped.remove(0);
                }
            }
            OpKind::CourseSet {
                course,
                name,
                credits,
                min_attendance,
                target,
                points,
                dropped,
                slots,
                kind,
            } => {
                let name: String = name.trim().chars().take(LONGEST_NAME).collect();
                if name.is_empty() {
                    return;
                }
                let previous =
                    self.courses.remove(course).or_else(|| self.dropped.remove(course));
                let (attended, held, marks, made, last_marked, recent_marks, exam) = previous
                    .map(|c| {
                        (
                            c.attended,
                            c.held,
                            c.marks,
                            c.made,
                            c.last_marked,
                            c.recent_marks,
                            c.exam,
                        )
                    })
                    .unwrap_or((0, 0, Vec::new(), op.at, None, Vec::new(), None));
                let next = Course {
                    course: course.clone(),
                    name,
                    credits: (*credits).min(30),
                    min_attendance: (*min_attendance).min(100),
                    target: target.map(|t| t.min(100)),
                    points: points.map(|p| p.min(10)),
                    attended,
                    held,
                    marks,
                    made,
                    slots: timetable(slots),
                    kind: *kind,
                    last_marked,
                    recent_marks,
                    exam,
                };
                if *dropped {
                    self.dropped.insert(course.clone(), next);
                } else {
                    self.courses.insert(course.clone(), next);
                }
            }
            OpKind::ClassMarked { course, attended } => {
                if let Some(c) =
                    self.courses.get_mut(course).or_else(|| self.dropped.get_mut(course))
                {
                    c.held += 1;
                    c.last_marked = Some(op.at);
                    // By time, not by arrival: a mark synced late is not
                    // the newest one.
                    c.recent_marks.push(op.at);
                    c.recent_marks.sort();
                    if c.recent_marks.len() > RECENT_MARKS {
                        c.recent_marks.remove(0);
                    }
                    if *attended {
                        c.attended += 1;
                    }
                }
            }
            OpKind::DayOffSet { date, off, .. } => {
                if *off {
                    self.days_off.insert(*date);
                } else {
                    self.days_off.remove(date);
                }
            }
            OpKind::CourseExamSet { course, at } => {
                if let Some(c) =
                    self.courses.get_mut(course).or_else(|| self.dropped.get_mut(course))
                {
                    c.exam = *at;
                }
            }
            OpKind::MarkRecorded { course, label, got, out_of, weight } => {
                if *out_of == 0 {
                    return;
                }
                if let Some(c) =
                    self.courses.get_mut(course).or_else(|| self.dropped.get_mut(course))
                {
                    c.marks.push(Mark {
                        label: label.trim().chars().take(LONGEST_NAME).collect(),
                        got: (*got).min(*out_of),
                        out_of: *out_of,
                        weight: (*weight).min(100),
                    });
                }
            }
            OpKind::ObstacleNoted { task, obstacle } => {
                self.putting.entry(task.clone()).or_default().obstacle =
                    Some((op.at, *obstacle));
            }
            OpKind::LightDaySet { day } => self.light = *day,
            OpKind::RuleSet { rule, said, kind } => {
                // Cleaned again here, as everywhere a reader's words reach a
                // projection: an import or an older build is not trusted.
                if let Some(kind) = crate::rules::clean(kind) {
                    let said: String = said.split_whitespace().collect::<Vec<_>>().join(" ");
                    self.rules.insert(rule.clone(), (said.chars().take(120).collect(), kind));
                }
            }
            OpKind::RuleDropped { rule } => {
                self.rules.remove(rule);
            }
            OpKind::SleepSet { fixed, bed, wake } => {
                // A bed and a waking an instant apart is not a night: kept as
                // "not fixed", so the nights decide.
                let (bed, wake) = ((*bed).min(1439), (*wake).min(1439));
                self.sleep = Some(SleepSaid { fixed: *fixed && bed != wake, bed, wake });
            }
            OpKind::DaysSaid { days } => self.days = Some(*days),
            OpKind::WorkHoursSet { slots } => {
                // Kept as said, inside the limits: a slot that cannot be a
                // stretch of work is left out rather than stretched to fit.
                let mut kept: Vec<WorkSlot> = slots
                    .iter()
                    .filter(|s| s.start < 24 * 60 && (1..=LONGEST_SHIFT).contains(&s.minutes))
                    .copied()
                    .collect();
                kept.sort_unstable();
                kept.dedup();
                kept.truncate(MOST_WORK_SLOTS);
                self.work = Some(kept);
            }
            OpKind::WeeklyGoalSet { goal, title, toward, per_week, by, dropped } => {
                let title: String = title.trim().chars().take(LONGEST_GOAL).collect();
                if title.is_empty() {
                    return;
                }
                let made = self
                    .goals
                    .remove(goal)
                    .or_else(|| self.dropped_goals.remove(goal))
                    .map_or(op.at, |g| g.made);
                let kept = WeeklyGoal {
                    goal: goal.clone(),
                    title,
                    toward: toward.clone(),
                    per_week: (*per_week).min(MOST_PER_WEEK),
                    by: *by,
                    made,
                };
                if *dropped {
                    self.dropped_goals.insert(goal.clone(), kept);
                } else {
                    self.goals.insert(goal.clone(), kept);
                }
            }
            OpKind::WeeklyGoalLogged { goal } => {
                self.goal_logged.push((goal.clone(), op.at));
            }
            OpKind::Spent { minor, currency, on, kind } => {
                let Some(currency) = currency_code(currency) else {
                    return;
                };
                if *minor == 0 || self.dropped_spends.contains(&op.id) {
                    return;
                }
                let on: String = on.trim().chars().take(LONGEST_SPEND).collect();
                self.spends.insert(
                    op.id.clone(),
                    Spend {
                        id: op.id.clone(),
                        at: op.at,
                        minor: *minor,
                        currency,
                        on,
                        kind: *kind,
                    },
                );
            }
            OpKind::SpendDropped { spent } => {
                self.spends.remove(spent);
                self.dropped_spends.insert(spent.clone());
            }
            OpKind::WaterLogged { glasses } => {
                if *glasses != 0 {
                    self.water.push((op.at, *glasses));
                    if self.water.len() > RECENT_REVIEWS {
                        self.water.remove(0);
                    }
                }
            }
            OpKind::MealLogged { meal, ate } => {
                self.meals.push((op.at, *meal, *ate));
                if self.meals.len() > RECENT_REVIEWS {
                    self.meals.remove(0);
                }
            }
            OpKind::WaterGoalSet { glasses } => self.water_goal = (*glasses).min(30),
            OpKind::SpendBudgetSet { minor, currency } => {
                self.budget = match currency_code(currency) {
                    Some(code) if *minor > 0 => Some((*minor, code)),
                    _ => None,
                };
            }
            OpKind::CardReviewed { .. } => {
                self.reviews.push(op.at);
                if self.reviews.len() > RECENT_REVIEWS {
                    let over = self.reviews.len() - RECENT_REVIEWS;
                    self.reviews.drain(..over);
                }
            }
            OpKind::OfferDeclined { offer } => {
                if !offer.is_empty() && offer.len() <= 300 {
                    self.declined.insert(offer.clone());
                }
            }
            OpKind::ScrollWatchSet { minutes, apps } => {
                let apps: Vec<String> = apps
                    .iter()
                    .map(|a| a.trim().chars().take(40).collect::<String>())
                    .filter(|a| !a.is_empty())
                    .take(20)
                    .collect();
                self.scroll = (*minutes > 0 && !apps.is_empty())
                    .then(|| ((*minutes).clamp(5, 240), apps));
            }
            OpKind::SkillSet { skill, name, target_hours, per_week, minutes, dropped } => {
                let name: String = name.trim().chars().take(LONGEST_NAME).collect();
                if name.is_empty() {
                    return;
                }
                let made = self
                    .skills
                    .remove(skill)
                    .or_else(|| self.dropped_skills.remove(skill))
                    .map_or(op.at, |s| s.made);
                let next = Skill {
                    skill: skill.clone(),
                    name,
                    target_hours: if *target_hours == 0 {
                        10_000
                    } else {
                        (*target_hours).min(100_000)
                    },
                    per_week: (*per_week).min(21),
                    minutes: (*minutes).min(600),
                    made,
                };
                if *dropped {
                    self.dropped_skills.insert(skill.clone(), next);
                } else {
                    self.skills.insert(skill.clone(), next);
                }
            }
            OpKind::Practised { skill, minutes, focus, next, lesson } => {
                if *minutes == 0 {
                    return;
                }
                let note = |text: &Option<String>| {
                    text.as_deref()
                        .map(|t| t.trim().chars().take(LONGEST_NOTE).collect::<String>())
                        .filter(|t| !t.is_empty())
                };
                self.practice.push(Session {
                    at: op.at,
                    skill: skill.clone(),
                    minutes: (*minutes).min(16 * 60),
                    focus: note(focus),
                    next: note(next),
                    lesson: lesson.clone(),
                });
                if self.practice.len() > RECENT_PRACTICE {
                    self.practice.remove(0);
                }
            }
            // A task's planned time moving later is a "Later" (ADR-0145):
            // counted here, from the same op every edit is, so nothing new is
            // written to count it.
            OpKind::TaskSet { task, planned, .. } => {
                let entry = self.putting.entry(task.clone()).or_default();
                if let (Some(before), Some(after)) = (entry.planned, planned) {
                    if *after > before {
                        entry.laters += 1;
                    }
                }
                if planned.is_some() {
                    entry.planned = *planned;
                }
            }
            OpKind::TaskDone { task, done: true, occurrence: None }
            | OpKind::TaskDropped { task } => {
                self.putting.remove(task);
            }
            _ => {}
        }
    }
}

/// A course's timetable as the fold keeps it: whole classes inside one day,
/// sorted by day and start, without repeats, at most [`MOST_SLOTS`].
fn timetable(slots: &[ClassSlot]) -> Vec<ClassSlot> {
    let mut kept: Vec<ClassSlot> = slots
        .iter()
        .filter(|s| s.minutes > 0 && u32::from(s.start) + u32::from(s.minutes) <= 24 * 60)
        .copied()
        .collect();
    kept.sort();
    kept.dedup_by(|a, b| a.day == b.day && a.start == b.start);
    kept.truncate(MOST_SLOTS);
    kept
}

impl Life {
    /// The spends logged and not taken back, in no promised order
    /// (ADR-0168).
    pub fn spends(&self) -> impl Iterator<Item = &Spend> {
        self.spends.values()
    }

    /// Water logged, oldest first: when, and glasses (ADR-0171).
    pub fn water(&self) -> &[(Timestamp, i8)] {
        &self.water
    }

    /// Meals logged, oldest first: when, which, and whether eaten.
    pub fn meals(&self) -> &[(Timestamp, Meal, bool)] {
        &self.meals
    }

    /// Glasses a day the reader means to drink; 0 is none.
    pub fn water_goal(&self) -> u8 {
        self.water_goal
    }

    /// The weekly budget and its currency, if the reader set one.
    pub fn budget(&self) -> Option<(u32, &str)> {
        self.budget.as_ref().map(|(m, c)| (*m, c.as_str()))
    }

    /// The goals on the list, by id (ADR-0167).
    pub fn goals(&self) -> impl Iterator<Item = &WeeklyGoal> {
        self.goals.values()
    }

    /// One goal on the list.
    pub fn goal(&self, goal: &GoalId) -> Option<&WeeklyGoal> {
        self.goals.get(goal)
    }

    /// Each time the reader did a goal of their own, oldest first.
    pub fn goal_logged(&self) -> &[(GoalId, Timestamp)] {
        &self.goal_logged
    }

    /// When cards were reviewed, oldest first (the newest twenty thousand).
    pub fn reviews(&self) -> &[Timestamp] {
        &self.reviews
    }

    /// The skills on the list, by id (ADR-0153).
    pub fn skills(&self) -> impl Iterator<Item = &Skill> {
        self.skills.values()
    }

    /// One skill on the list.
    pub fn skill(&self, skill: &SkillId) -> Option<&Skill> {
        self.skills.get(skill)
    }

    /// Every practice session, oldest first, for skills on the list or not.
    pub fn practice(&self) -> &[Session] {
        &self.practice
    }

    /// The exercise plan, when there is one.
    pub fn exercise(&self) -> Option<&ExercisePlan> {
        self.exercise.as_ref()
    }

    /// Sessions done, oldest first.
    pub fn sessions(&self) -> &[(Timestamp, u16)] {
        &self.sessions
    }

    /// When the reader said a session would not happen, oldest first.
    pub fn skipped(&self) -> &[Timestamp] {
        &self.skipped
    }

    /// The courses on the list, by id.
    pub fn courses(&self) -> impl Iterator<Item = &Course> {
        self.courses.values()
    }

    /// One course on the list.
    pub fn course(&self, course: &CourseId) -> Option<&Course> {
        self.courses.get(course)
    }

    /// How often a task was put off, and what the reader said is in the way.
    pub fn putting(&self, task: &TaskId) -> Option<&Putting> {
        self.putting.get(task)
    }

    /// The weekday the reader keeps light.
    pub fn light_day(&self) -> Option<Weekday> {
        self.light
    }

    /// When the reader said they sleep, if they said (ADR-0156).
    pub fn sleep(&self) -> Option<SleepSaid> {
        self.sleep
    }

    /// What fills the reader's days, if they said (ADR-0185).
    pub fn days(&self) -> Option<crate::op::Days> {
        self.days
    }

    /// Whether the reader said local day `day` is off (ADR-0203).
    pub fn is_off(&self, day: i64) -> bool {
        self.days_off.contains(&day)
    }

    /// When the reader works, if they said (ADR-0192): empty for "no fixed
    /// hours", `None` when never asked.
    pub fn work_hours(&self) -> Option<&[WorkSlot]> {
        self.work.as_deref()
    }

    /// The reader's rules (ADR-0183): each with its id and their words, in id
    /// order.
    pub fn rules(
        &self,
    ) -> impl Iterator<Item = (&crate::ids::RuleId, &String, &crate::op::Rule)> {
        self.rules.iter().map(|(id, (said, rule))| (id, said, rule))
    }

    /// Whether the reader said "Not now" to this offer (ADR-0157).
    pub fn declined(&self, offer: &str) -> bool {
        self.declined.contains(offer)
    }

    /// The scroll watch, when it is on: minutes, and the apps (ADR-0157).
    pub fn scroll_watch(&self) -> Option<(u16, &[String])> {
        self.scroll.as_ref().map(|(m, apps)| (*m, apps.as_slice()))
    }
}
