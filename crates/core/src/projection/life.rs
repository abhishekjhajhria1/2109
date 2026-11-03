//! Life around the studying (ADR-0145): the exercise plan and the sessions
//! done, the courses the reader takes with their classes and marks, what they
//! said is in the way of a task, and the day they keep light.
//!
//! A fold of what the reader said and did. Everything that needs the clock -
//! where this week's sessions go, how many classes can still be missed, what
//! the end-sem needs - is a query in `crate::life`.

use std::collections::BTreeMap;

use crate::ids::{CourseId, TaskId};
use crate::op::{ClassSlot, CourseKind, ExerciseKind, Obstacle, Op, OpKind, Weekday};
use crate::projection::Projection;
use crate::time::Timestamp;

/// The longest course name or mark label kept.
pub const LONGEST_NAME: usize = 60;

/// Sessions kept, newest last. A few years of a gym habit is well under this.
const RECENT_SESSIONS: usize = 1_000;

/// Classes a week one course may hold in its timetable (ADR-0146).
pub const MOST_SLOTS: usize = 14;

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
}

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
                let (attended, held, marks, made) = previous
                    .map(|c| (c.attended, c.held, c.marks, c.made))
                    .unwrap_or((0, 0, Vec::new(), op.at));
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
                    if *attended {
                        c.attended += 1;
                    }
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
            OpKind::TaskDone { task, done: true } | OpKind::TaskDropped { task } => {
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
}
