//! Life around the studying, across the wire (ADR-0145).
//!
//! One answer, [`life_with`], carries everything a surface draws of it -
//! this week's exercise, the courses with attendance and marks, what cannot
//! be missed, what keeps moving, the weeks ahead that are too full, today's
//! size and the stop sign - so a screen asks once and decides nothing.
//!
//! One builder, [`life_op`], makes all eight of ADR-0145's ops from a small
//! object of primitives, validated here: the surface names the kind and the
//! fields, never the tagged op itself.

use super::{at, encode, encode_op};
use brain_core::ids::{CaptureId, CourseId, GoalId, OpId, SkillId, TaskId};
use brain_core::life::{DayState, Today, DAYS};
use brain_core::op::{
    ClassSlot, CourseKind, ExerciseKind, GoalToward, Meal, Obstacle, OpKind, SpendKind,
    Weekday, WorkSlot,
};
use brain_core::projection::life::{LONGEST_SHIFT, MOST_WORK_SLOTS};
use brain_core::session::Session;
use serde::Serialize;
use serde_json::{Map, Value};

/// Everything about life around the studying, for this moment, from what
/// the phone read today.
pub fn life_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let today = session.life_today(at(now_ms), utc_offset_minutes, &phone);
    encode(&dto(&today))
}

#[derive(Serialize)]
struct LifeDto {
    exercise: Option<ExerciseDto>,
    courses: Vec<CourseDto>,
    sgpa: Option<String>,
    cant_miss: Vec<CantMissDto>,
    ask: Vec<AskDto>,
    fixes: Vec<FixDto>,
    crunch: Vec<String>,
    size: SizeDto,
    stop: Option<String>,
    light_day: Option<&'static str>,
    /// When the reader works (ADR-0192): `null` when never asked.
    work_hours: Option<WorkHoursDto>,
    /// Something in the calendar over a class or an exam this week
    /// (ADR-0213), soonest first: empty without the calendar's grant.
    clashes: Vec<ClashDto>,
}

#[derive(Serialize)]
struct ClashDto {
    /// The course's id.
    course: String,
    /// Whether it is the course's exam rather than a class.
    exam: bool,
    /// When the class or the exam begins.
    at_ms: i64,
    /// The busy time over it.
    from_ms: i64,
    to_ms: i64,
    /// The core's line: `Tomorrow: Team call at 9:00 am is over Physics.
    /// You have 1 miss to spare.`
    said: String,
}

#[derive(Serialize)]
struct WorkHoursDto {
    /// Each stretch, as the work-hours sheet edits it: an `end` at or
    /// before `start` is the next morning.
    slots: Vec<WorkSlotDto>,
    /// The week in a line, the core's: `Mon to Fri, 9 to 6`.
    said: String,
}

#[derive(Serialize)]
struct WorkSlotDto {
    day: &'static str,
    start: u16,
    end: u16,
}

#[derive(Serialize)]
struct ExerciseDto {
    kind: &'static str,
    target: u8,
    done: u8,
    minutes: u16,
    days: Vec<DayDto>,
    today: Option<SessionDto>,
    said: String,
}

#[derive(Serialize)]
struct DayDto {
    day: &'static str,
    state: &'static str,
    start: Option<String>,
    today: bool,
}

#[derive(Serialize)]
struct SessionDto {
    start: String,
    minutes: u16,
    walk_instead: bool,
}

#[derive(Serialize)]
struct CourseDto {
    id: String,
    name: String,
    credits: u8,
    attended: u32,
    held: u32,
    percent: Option<u32>,
    min_attendance: u8,
    safe_misses: Option<u32>,
    to_recover: Option<u32>,
    at_risk: bool,
    attendance: String,
    marks: Option<String>,
    target: Option<u8>,
    points: Option<u8>,
    needed: Option<u32>,
    slots: Vec<SlotDto>,
    kind: &'static str,
    /// When its next exam begins, once said (ADR-0201).
    exam_ms: Option<i64>,
}

#[derive(Serialize)]
struct SlotDto {
    day: &'static str,
    start: u16,
    minutes: u16,
    said: String,
}

#[derive(Serialize)]
struct CantMissDto {
    task: String,
    title: String,
    due_ms: i64,
    when: String,
    overdue: bool,
}

#[derive(Serialize)]
struct AskDto {
    task: String,
    title: String,
    laters: u32,
}

#[derive(Serialize)]
struct FixDto {
    task: String,
    title: String,
    obstacle: &'static str,
    said: String,
}

#[derive(Serialize)]
struct SizeDto {
    routine: u32,
    proven: Option<u32>,
    done_today: u32,
    said: Option<String>,
}

fn dto(today: &Today) -> LifeDto {
    LifeDto {
        exercise: today.exercise.as_ref().map(|week| ExerciseDto {
            kind: kind_name(week.kind),
            target: week.target,
            done: week.done,
            minutes: week.minutes,
            days: week
                .days
                .iter()
                .map(|d| DayDto {
                    day: DAYS[d.weekday % 7],
                    state: match d.state {
                        DayState::Done => "done",
                        DayState::Planned => "planned",
                        DayState::Skipped => "skipped",
                        DayState::Rest => "rest",
                    },
                    start: d.start.map(|m| brain_core::life::clock(i64::from(m))),
                    today: d.today,
                })
                .collect(),
            today: week.today.as_ref().map(|s| SessionDto {
                start: brain_core::life::clock(i64::from(s.start)),
                minutes: s.minutes,
                walk_instead: s.walk_instead,
            }),
            said: week.said.clone(),
        }),
        courses: today
            .courses
            .iter()
            .map(|c| CourseDto {
                id: c.course.as_str().to_owned(),
                name: c.name.clone(),
                credits: c.credits,
                attended: c.attended,
                held: c.held,
                percent: c.percent,
                min_attendance: c.min_attendance,
                safe_misses: c.safe_misses,
                to_recover: c.to_recover,
                at_risk: c.to_recover.is_some() || c.safe_misses == Some(0),
                attendance: c.attendance_said.clone(),
                marks: c.marks_said.clone(),
                target: c.target,
                points: c.points,
                needed: c.needed,
                slots: c.slots.iter().map(slot_dto).collect(),
                kind: course_kind_name(c.kind),
                exam_ms: c.exam.map(|at| at.as_millis()),
            })
            .collect(),
        sgpa: today.sgpa_tenths.map(|t| format!("{}.{}", t / 10, t % 10)),
        cant_miss: today
            .cant_miss
            .iter()
            .map(|c| CantMissDto {
                task: c.task.as_str().to_owned(),
                title: c.title.clone(),
                due_ms: c.due.as_millis(),
                when: c.when.clone(),
                overdue: c.overdue,
            })
            .collect(),
        ask: today
            .ask
            .iter()
            .map(|a| AskDto {
                task: a.task.as_str().to_owned(),
                title: a.title.clone(),
                laters: a.laters,
            })
            .collect(),
        fixes: today
            .fixes
            .iter()
            .map(|f| FixDto {
                task: f.task.as_str().to_owned(),
                title: f.title.clone(),
                obstacle: obstacle_name(f.obstacle),
                said: f.said.clone(),
            })
            .collect(),
        crunch: today.crunch.iter().map(|c| c.said.clone()).collect(),
        size: SizeDto {
            routine: today.size.routine,
            proven: today.size.proven,
            done_today: today.size.done_today,
            said: today.size.said.clone(),
        },
        stop: today.stop.clone(),
        light_day: today.light_day.map(weekday_name),
        work_hours: today.work_hours.as_ref().map(|w| WorkHoursDto {
            slots: w
                .slots
                .iter()
                .map(|s| WorkSlotDto {
                    day: weekday_name(s.day),
                    start: s.start,
                    end: ((u32::from(s.start) + u32::from(s.minutes)) % (24 * 60)) as u16,
                })
                .collect(),
            said: w.said.clone(),
        }),
        clashes: today
            .clashes
            .iter()
            .map(|c| ClashDto {
                course: c.course.as_str().to_owned(),
                exam: c.exam,
                at_ms: c.starts.as_millis(),
                from_ms: c.from.as_millis(),
                to_ms: c.to.as_millis(),
                said: c.said.clone(),
            })
            .collect(),
    }
}

/// The work-hours sheet's slots, `[{day, start, end}]` in local minutes,
/// as a [`WorkSlot`] list (ADR-0192). An end at or before the start is the
/// next morning, so a night shift is one slot; the same start and end is no
/// stretch at all and is refused, as is one past [`LONGEST_SHIFT`].
fn work_slots_from(fields: &Map<String, Value>) -> Result<Vec<WorkSlot>, String> {
    let list = fields
        .get("slots")
        .and_then(Value::as_array)
        .ok_or("work hours need a list of slots: an empty one for no fixed hours")?;
    if list.len() > MOST_WORK_SLOTS {
        return Err(format!("{} stretches of work is more than a week holds", list.len()));
    }
    list.iter()
        .map(|item| {
            let item = item.as_object().ok_or("a stretch of work is not an object")?;
            let day = weekday_from(&text(item, "day")?)?;
            let start: u16 = small(item, "start")?;
            let end: u16 = small(item, "end")?;
            if start >= 24 * 60 || end >= 24 * 60 {
                return Err("start and end are minutes past midnight".to_owned());
            }
            let minutes = (i32::from(end) - i32::from(start)).rem_euclid(24 * 60) as u16;
            if minutes == 0 {
                return Err("a stretch of work cannot start and end at once".to_owned());
            }
            if minutes > LONGEST_SHIFT {
                return Err(format!("{minutes} minutes is longer than one stretch of work"));
            }
            Ok(WorkSlot { day, start, minutes })
        })
        .collect()
}

fn course_kind_name(kind: CourseKind) -> &'static str {
    match kind {
        CourseKind::Class => "class",
        CourseKind::Weekly => "weekly",
    }
}

fn course_kind_from(fields: &Map<String, Value>) -> Result<CourseKind, String> {
    match fields.get("kind").and_then(Value::as_str) {
        None | Some("class") => Ok(CourseKind::Class),
        Some("weekly") => Ok(CourseKind::Weekly),
        Some(other) => Err(format!("unknown course kind {other:?}; class or weekly")),
    }
}

fn slot_dto(slot: &ClassSlot) -> SlotDto {
    SlotDto {
        day: weekday_name(slot.day),
        start: slot.start,
        minutes: slot.minutes,
        said: format!(
            "{} {} - {}",
            DAYS[slot.day as usize],
            brain_core::life::clock(i64::from(slot.start)),
            brain_core::life::clock(i64::from(slot.start) + i64::from(slot.minutes))
        ),
    }
}

/// A course's timetable from `slots`: `[{day, start, minutes}]`, each start a
/// local minute. Missing is none; anything malformed is refused.
fn slots_from(fields: &Map<String, Value>) -> Result<Vec<ClassSlot>, String> {
    let Some(raw) = fields.get("slots") else { return Ok(Vec::new()) };
    let Some(list) = raw.as_array() else {
        return Err("slots is not a list".to_owned());
    };
    list.iter()
        .map(|item| {
            let item = item.as_object().ok_or("a slot is not an object")?;
            let day = weekday_from(&text(item, "day")?)?;
            let start: u16 = small(item, "start")?;
            let minutes: u16 = small(item, "minutes")?;
            if minutes == 0 || u32::from(start) + u32::from(minutes) > 24 * 60 {
                return Err(format!("{start}+{minutes} is not a class inside one day"));
            }
            Ok(ClassSlot { day, start, minutes })
        })
        .collect()
}

fn kind_name(kind: ExerciseKind) -> &'static str {
    match kind {
        ExerciseKind::Gym => "gym",
        ExerciseKind::Run => "run",
        ExerciseKind::Sport => "sport",
        ExerciseKind::Yoga => "yoga",
        ExerciseKind::Home => "home",
        ExerciseKind::Walk => "walk",
    }
}

fn kind_from(name: &str) -> Result<ExerciseKind, String> {
    Ok(match name {
        "gym" => ExerciseKind::Gym,
        "run" => ExerciseKind::Run,
        "sport" => ExerciseKind::Sport,
        "yoga" => ExerciseKind::Yoga,
        "home" => ExerciseKind::Home,
        "walk" => ExerciseKind::Walk,
        other => return Err(format!("unknown exercise kind {other:?}")),
    })
}

fn obstacle_name(obstacle: Obstacle) -> &'static str {
    match obstacle {
        Obstacle::TooBig => "too_big",
        Obstacle::TooTired => "too_tired",
        Obstacle::NoStart => "no_start",
        Obstacle::Other => "other",
    }
}

fn obstacle_from(name: &str) -> Result<Obstacle, String> {
    Ok(match name {
        "too_big" => Obstacle::TooBig,
        "too_tired" => Obstacle::TooTired,
        "no_start" => Obstacle::NoStart,
        "other" => Obstacle::Other,
        other => return Err(format!("unknown obstacle {other:?}")),
    })
}

fn weekday_name(day: Weekday) -> &'static str {
    match day {
        Weekday::Mon => "mon",
        Weekday::Tue => "tue",
        Weekday::Wed => "wed",
        Weekday::Thu => "thu",
        Weekday::Fri => "fri",
        Weekday::Sat => "sat",
        Weekday::Sun => "sun",
    }
}

fn weekday_from(name: &str) -> Result<Weekday, String> {
    Ok(match name {
        "mon" => Weekday::Mon,
        "tue" => Weekday::Tue,
        "wed" => Weekday::Wed,
        "thu" => Weekday::Thu,
        "fri" => Weekday::Fri,
        "sat" => Weekday::Sat,
        "sun" => Weekday::Sun,
        other => return Err(format!("unknown day {other:?}; expected mon..sun")),
    })
}

fn text(fields: &Map<String, Value>, key: &str) -> Result<String, String> {
    fields
        .get(key)
        .and_then(Value::as_str)
        .map(str::to_owned)
        .ok_or_else(|| format!("{key} is missing or not text"))
}

fn whole(fields: &Map<String, Value>, key: &str) -> Result<u64, String> {
    fields
        .get(key)
        .and_then(Value::as_u64)
        .ok_or_else(|| format!("{key} is missing or not a whole number"))
}

fn small<T: TryFrom<u64>>(fields: &Map<String, Value>, key: &str) -> Result<T, String> {
    T::try_from(whole(fields, key)?).map_err(|_| format!("{key} is out of range"))
}

fn maybe_small<T: TryFrom<u64>>(
    fields: &Map<String, Value>,
    key: &str,
) -> Result<Option<T>, String> {
    match fields.get(key) {
        None | Some(Value::Null) => Ok(None),
        Some(_) => small(fields, key).map(Some),
    }
}

/// A three-letter currency code, `INR` when left out.
fn currency(fields: &Map<String, Value>) -> Result<String, String> {
    let code = fields.get("currency").and_then(Value::as_str).unwrap_or("INR").trim();
    if code.len() == 3 && code.bytes().all(|b| b.is_ascii_alphabetic()) {
        Ok(code.to_ascii_uppercase())
    } else {
        Err(format!("{code:?} is not a currency code"))
    }
}

fn flag(fields: &Map<String, Value>, key: &str) -> bool {
    fields.get(key).and_then(Value::as_bool).unwrap_or(false)
}

/// Builds one of ADR-0145's ops from its kind and a JSON object of its
/// fields, refusing anything malformed rather than guessing.
///
/// Kinds and fields (`sleep`: `fixed`, `bed`, `wake` as local minutes,
/// ADR-0156):
/// - `exercise_plan`: `kind` (gym, run, sport, yoga, home, walk), `per_week`,
///   `minutes`, `from` and `until` (local minutes), `hard`.
/// - `exercise_logged`: `minutes`. `exercise_skipped`: nothing.
/// - `course`: `course` (an id the surface minted), `name`, `credits`,
///   `min_attendance`, optional `target` and `points`, `dropped`, and
///   optional `slots`: `[{day (mon..sun), start (local minute), minutes}]`
///   and optional `kind`: `class` (the default) or `weekly` (ADR-0146).
/// - `class_marked`: `course`, `attended`.
/// - `mark`: `course`, `label`, `got`, `out_of`, `weight`.
/// - `course_exam` (ADR-0201): `course`, and `at_ms` when its next exam
///   begins, or none to clear it.
/// - `obstacle`: `task`, `obstacle` (too_big, too_tired, no_start, other).
/// - `light_day`: `day` (mon..sun), or none to clear it.
/// - `skill` (ADR-0153): `skill` (an id the surface minted), `name`,
///   `target_hours` (0 for ten thousand), `per_week`, `minutes`, `dropped`.
/// - `practised`: `skill`, `minutes`, optional `focus`, `next` and `lesson`
///   (a saved capture's id).
/// - `weekly_goal` (ADR-0167): `goal` (an id the surface minted), `title`,
///   `toward` (`skill`, `exercise`, `study` or `own`), `skill` when toward a
///   skill, `per_week` (minutes for a skill, else a count), optional `by_ms`,
///   `dropped`.
/// - `weekly_goal_logged`: `goal` - only for a goal toward `own`.
/// - `spent` (ADR-0168): `minor` (paise, cents), `currency` (three letters;
///   left out, the reader's own), `on`, optional `kind` (food, travel,
///   study, fun, shopping, bills, health, other) - left out, the core reads
///   it from `on`.
/// - `spend_dropped`: `spent`, the id of the `Spent` op taken back.
/// - `spend_budget`: `minor` a week (0 for none), `currency`.
/// - `water` (ADR-0171): `glasses`, negative to take back (-20..=20, not 0).
/// - `meal`: `meal` (breakfast, lunch, dinner), `ate`.
/// - `water_goal`: `glasses` a day, 0 for none.
pub fn life_op(
    op_id: &str,
    at_ms: f64,
    kind: &str,
    fields_json: &str,
) -> Result<String, String> {
    let fields: Map<String, Value> = if fields_json.trim().is_empty() {
        Map::new()
    } else {
        serde_json::from_str(fields_json)
            .map_err(|e| format!("fields are not an object: {e}"))?
    };
    let op = match kind {
        "exercise_plan" => {
            let from: u16 = small(&fields, "from")?;
            let until: u16 = small(&fields, "until")?;
            if from >= until || until > 24 * 60 {
                return Err(format!("{from}..{until} is not a window in a day"));
            }
            OpKind::ExercisePlanSet {
                kind: kind_from(&text(&fields, "kind")?)?,
                per_week: small(&fields, "per_week")?,
                minutes: small(&fields, "minutes")?,
                from,
                until,
                hard: flag(&fields, "hard"),
            }
        }
        "exercise_logged" => OpKind::ExerciseLogged { minutes: small(&fields, "minutes")? },
        "exercise_skipped" => OpKind::ExerciseSkipped,
        "course" => {
            let name = text(&fields, "name")?;
            if name.trim().is_empty() {
                return Err("a course needs a name".to_owned());
            }
            OpKind::CourseSet {
                course: CourseId::new(text(&fields, "course")?),
                name,
                credits: small(&fields, "credits")?,
                min_attendance: small(&fields, "min_attendance")?,
                target: maybe_small(&fields, "target")?,
                points: maybe_small(&fields, "points")?,
                dropped: flag(&fields, "dropped"),
                slots: slots_from(&fields)?,
                kind: course_kind_from(&fields)?,
            }
        }
        "course_exam" => OpKind::CourseExamSet {
            course: CourseId::new(text(&fields, "course")?),
            at: fields
                .get("at_ms")
                .and_then(Value::as_f64)
                .filter(|ms| *ms > 0.0)
                .map(|ms| brain_core::time::Timestamp::from_millis(ms as i64)),
        },
        "class_marked" => OpKind::ClassMarked {
            course: CourseId::new(text(&fields, "course")?),
            attended: flag(&fields, "attended"),
        },
        "mark" => {
            let out_of: u16 = small(&fields, "out_of")?;
            if out_of == 0 {
                return Err("a mark needs something to be out of".to_owned());
            }
            OpKind::MarkRecorded {
                course: CourseId::new(text(&fields, "course")?),
                label: text(&fields, "label")?,
                got: small(&fields, "got")?,
                out_of,
                weight: small(&fields, "weight")?,
            }
        }
        "obstacle" => OpKind::ObstacleNoted {
            task: TaskId::new(text(&fields, "task")?),
            obstacle: obstacle_from(&text(&fields, "obstacle")?)?,
        },
        "light_day" => OpKind::LightDaySet {
            day: match fields.get("day").and_then(Value::as_str) {
                Some(day) => Some(weekday_from(day)?),
                None => None,
            },
        },
        "skill" => {
            let name = text(&fields, "name")?;
            if name.trim().is_empty() {
                return Err("a skill needs a name".to_owned());
            }
            OpKind::SkillSet {
                skill: SkillId::new(text(&fields, "skill")?),
                name,
                target_hours: fields
                    .get("target_hours")
                    .and_then(Value::as_u64)
                    .map_or(Ok(0), |h| {
                        u32::try_from(h).map_err(|_| "target_hours is too large".to_owned())
                    })?,
                per_week: small(&fields, "per_week")?,
                minutes: small(&fields, "minutes")?,
                dropped: flag(&fields, "dropped"),
            }
        }
        "practised" => {
            let minutes: u16 = small(&fields, "minutes")?;
            if minutes == 0 {
                return Err("a session needs some minutes".to_owned());
            }
            let words = |key: &str| {
                fields
                    .get(key)
                    .and_then(Value::as_str)
                    .map(str::trim)
                    .filter(|t| !t.is_empty())
                    .map(str::to_owned)
            };
            OpKind::Practised {
                skill: SkillId::new(text(&fields, "skill")?),
                minutes,
                focus: words("focus"),
                next: words("next"),
                lesson: words("lesson").map(CaptureId::new),
            }
        }
        "weekly_goal" => {
            let title = text(&fields, "title")?;
            if title.trim().is_empty() {
                return Err("a goal needs a title".to_owned());
            }
            let toward = match text(&fields, "toward")?.as_str() {
                "skill" => GoalToward::Skill { skill: SkillId::new(text(&fields, "skill")?) },
                "exercise" => GoalToward::Exercise,
                "study" => GoalToward::Study,
                "own" => GoalToward::Own,
                other => return Err(format!("a goal cannot be toward {other:?}")),
            };
            let per_week: u16 = small(&fields, "per_week")?;
            if per_week == 0 {
                return Err("a goal needs something a week".to_owned());
            }
            OpKind::WeeklyGoalSet {
                goal: GoalId::new(text(&fields, "goal")?),
                title,
                toward,
                per_week,
                by: fields
                    .get("by_ms")
                    .and_then(Value::as_f64)
                    .filter(|ms| *ms > 0.0)
                    .map(|ms| brain_core::time::Timestamp::from_millis(ms as i64)),
                dropped: flag(&fields, "dropped"),
            }
        }
        "weekly_goal_logged" => {
            OpKind::WeeklyGoalLogged { goal: GoalId::new(text(&fields, "goal")?) }
        }
        "spent" => {
            let minor: u32 = small(&fields, "minor")?;
            if minor == 0 {
                return Err("a spend needs an amount".to_owned());
            }
            let on = fields.get("on").and_then(Value::as_str).unwrap_or("").trim().to_owned();
            let kind = match fields.get("kind").and_then(Value::as_str) {
                None | Some("") => {
                    let words: Vec<String> =
                        on.to_lowercase().split_whitespace().map(str::to_owned).collect();
                    let words: Vec<&str> = words.iter().map(String::as_str).collect();
                    brain_core::money::kind_of(&words)
                }
                Some(word) => SpendKind::ALL
                    .into_iter()
                    .find(|k| k.word() == word)
                    .ok_or_else(|| format!("{word:?} is not a kind of spending"))?,
            };
            OpKind::Spent { minor, currency: currency(&fields)?, on, kind }
        }
        "spend_dropped" => OpKind::SpendDropped { spent: OpId::new(text(&fields, "spent")?) },
        "water" => {
            let glasses = fields
                .get("glasses")
                .and_then(Value::as_i64)
                .ok_or("glasses is missing or not a whole number")?;
            if glasses == 0 || !(-20..=20).contains(&glasses) {
                return Err(format!("{glasses} glasses is not a log"));
            }
            OpKind::WaterLogged { glasses: glasses as i8 }
        }
        "meal" => {
            let meal = match text(&fields, "meal")?.as_str() {
                "breakfast" => Meal::Breakfast,
                "lunch" => Meal::Lunch,
                "dinner" => Meal::Dinner,
                other => return Err(format!("{other:?} is not a meal")),
            };
            OpKind::MealLogged { meal, ate: flag(&fields, "ate") }
        }
        "water_goal" => {
            let glasses: u8 = small(&fields, "glasses")?;
            if glasses > 30 {
                return Err(format!("{glasses} glasses a day is not a goal"));
            }
            OpKind::WaterGoalSet { glasses }
        }
        "spend_budget" => OpKind::SpendBudgetSet {
            minor: small(&fields, "minor")?,
            currency: currency(&fields)?,
        },
        "sleep" => {
            let bed: u16 = small(&fields, "bed")?;
            let wake: u16 = small(&fields, "wake")?;
            if bed >= 24 * 60 || wake >= 24 * 60 {
                return Err("bed and wake are minutes past midnight".to_owned());
            }
            OpKind::SleepSet { fixed: flag(&fields, "fixed"), bed, wake }
        }
        "days" => {
            let word = text(&fields, "days")?;
            let days = brain_core::op::Days::ALL
                .into_iter()
                .find(|d| d.word() == word)
                .ok_or_else(|| format!("{word:?} is not what fills a day"))?;
            OpKind::DaysSaid { days }
        }
        "work_hours" => OpKind::WorkHoursSet { slots: work_slots_from(&fields)? },
        "offer_declined" => {
            let offer = text(&fields, "offer")?;
            if offer.trim().is_empty() {
                return Err("an offer needs its key".to_owned());
            }
            OpKind::OfferDeclined { offer }
        }
        "scroll_watch" => OpKind::ScrollWatchSet {
            minutes: small(&fields, "minutes")?,
            apps: fields
                .get("apps")
                .and_then(Value::as_array)
                .map(|a| a.iter().filter_map(Value::as_str).map(str::to_owned).collect())
                .unwrap_or_default(),
        },
        other => return Err(format!("unknown life op {other:?}")),
    };
    encode_op(op_id, at_ms, op)
}

// ---------------------------------------------------------------------------
// The week, kept up (ADR-0146)

/// What the home screen's calendar widget shows, from what the phone read
/// today: `{date, today: [{kind, starts_ms, ends_ms, time, title}], ahead:
/// [{at_ms, when, title, due}], said}`.
pub fn calendar_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let c = session.calendar(at(now_ms), utc_offset_minutes, &phone);
    encode(&CalendarDto {
        date: c.date,
        today: c
            .today
            .into_iter()
            .map(|r| RowDto {
                kind: r.kind,
                starts_ms: r.starts.as_millis(),
                ends_ms: r.ends.as_millis(),
                time: r.time,
                title: r.title,
            })
            .collect(),
        ahead: c
            .ahead
            .into_iter()
            .map(|a| AheadDto {
                at_ms: a.at.as_millis(),
                when: a.when,
                title: a.title,
                due: a.due,
            })
            .collect(),
        said: c.said,
    })
}

#[derive(Serialize)]
struct CalendarDto {
    date: String,
    today: Vec<RowDto>,
    ahead: Vec<AheadDto>,
    said: Option<String>,
}

#[derive(Serialize)]
struct RowDto {
    kind: &'static str,
    starts_ms: i64,
    ends_ms: i64,
    time: String,
    title: String,
}

#[derive(Serialize)]
struct AheadDto {
    at_ms: i64,
    when: String,
    title: String,
    due: bool,
}

#[derive(Serialize, serde::Deserialize)]
struct ShownDto {
    key: String,
    title: String,
    starts_ms: i64,
    fixed: bool,
}

#[derive(Serialize, serde::Deserialize, Default)]
struct KeptDto {
    #[serde(default)]
    moment: String,
    #[serde(default)]
    blocks: Vec<ShownDto>,
}

#[derive(Serialize)]
struct MovedDto {
    said: Option<String>,
    kept: KeptDto,
}

/// What moved in today's plan since the part of the day began (ADR-0146).
///
/// `kept_json` is what the last answer said to keep - `{moment, blocks}` -
/// or empty. A surface keeps whatever `kept` comes back and hands it in
/// next time; it decides nothing. When the part of the day changed, the plan
/// as it is now is what is kept, and nothing is said until something moves.
pub fn moved_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
    kept_json: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let kept: KeptDto = if kept_json.trim().is_empty() {
        KeptDto::default()
    } else {
        serde_json::from_str(kept_json)
            .map_err(|e| format!("kept is not what was given: {e}"))?
    };
    let now = at(now_ms);
    let (day, part) = brain_core::day::moment(now, utc_offset_minutes);
    let moment = format!("{day}/{part}");
    let before: Vec<brain_core::day::Shown> = if kept.moment == moment {
        kept.blocks
            .iter()
            .map(|b| brain_core::day::Shown {
                key: b.key.clone(),
                title: b.title.clone(),
                starts: brain_core::time::Timestamp::from_millis(b.starts_ms),
                fixed: b.fixed,
            })
            .collect()
    } else {
        Vec::new()
    };
    let (said, now_shown) = session.moved(&before, now, utc_offset_minutes, &phone);
    let blocks = if before.is_empty() {
        now_shown
            .into_iter()
            .map(|b| ShownDto {
                key: b.key,
                title: b.title,
                starts_ms: b.starts.as_millis(),
                fixed: b.fixed,
            })
            .collect()
    } else {
        kept.blocks
    };
    encode(&MovedDto { said, kept: KeptDto { moment, blocks } })
}

/// The next three months from a calendar file, a WhatsApp chat export, a
/// timetable, or a photo's lines, read into a draft for the reader to look
/// over (ADR-0146): `{source, weekly: [{name, kind, slots: [{day, start,
/// minutes, said}]}], tasks: [{title, due_ms, timed, when, said}], said}`.
/// Nothing is written; *Keep* writes `course` life ops and ordinary tasks.
pub fn quarterly(text: &str, now_ms: f64, utc_offset_minutes: i16) -> Result<String, String> {
    use brain_core::quarterly::Source;
    let now = at(now_ms);
    // A photo's lines, as the phone's text recognition hands them - a list
    // of `{text, left, top, right, bottom}` - are read as a grid first.
    let seen: Option<Vec<SeenIn>> =
        text.trim_start().starts_with('[').then(|| serde_json::from_str(text).ok()).flatten();
    let draft = match seen {
        Some(seen) => brain_core::quarterly::read_photo(
            &seen
                .into_iter()
                .map(|s| brain_core::quarterly::Seen {
                    text: s.text,
                    left: s.left,
                    top: s.top,
                    right: s.right,
                    bottom: s.bottom,
                })
                .collect::<Vec<_>>(),
        ),
        None => brain_core::quarterly::read(text, now, utc_offset_minutes),
    };
    encode(&QuarterlyDto {
        source: match draft.source {
            Source::Calendar => "calendar",
            Source::Chat => "chat",
            Source::Timetable => "timetable",
        },
        weekly: draft
            .weekly
            .iter()
            .map(|w| DraftWeeklyDto {
                name: w.name.clone(),
                kind: course_kind_name(w.kind),
                slots: w.slots.iter().map(slot_dto).collect(),
            })
            .collect(),
        tasks: draft
            .tasks
            .iter()
            .map(|t| DraftTaskDto {
                title: t.title.clone(),
                due_ms: t.due.as_millis(),
                timed: t.timed,
                when: {
                    let day = brain_core::butler::local_day(t.due, utc_offset_minutes);
                    let date = brain_core::butler::date_words(day);
                    if t.timed {
                        format!(
                            "{date}, {}",
                            brain_core::life::clock(brain_core::life::local_minute_of(
                                t.due,
                                utc_offset_minutes
                            ))
                        )
                    } else {
                        date
                    }
                },
                said: t.said.clone(),
            })
            .collect(),
        said: draft.said,
    })
}

#[derive(serde::Deserialize)]
struct SeenIn {
    text: String,
    left: i32,
    top: i32,
    right: i32,
    bottom: i32,
}

#[derive(Serialize)]
struct QuarterlyDto {
    source: &'static str,
    weekly: Vec<DraftWeeklyDto>,
    tasks: Vec<DraftTaskDto>,
    said: String,
}

#[derive(Serialize)]
struct DraftWeeklyDto {
    name: String,
    kind: &'static str,
    slots: Vec<SlotDto>,
}

#[derive(Serialize)]
struct DraftTaskDto {
    title: String,
    due_ms: i64,
    timed: bool,
    when: String,
    said: String,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn op(kind: &str, fields: &str) -> Result<String, String> {
        life_op("op-1", 1_000.0, kind, fields)
    }

    #[test]
    fn every_kind_is_built_from_its_fields() {
        for (kind, fields) in [
            (
                "exercise_plan",
                r#"{"kind":"gym","per_week":3,"minutes":45,"from":1020,"until":1290,"hard":true}"#,
            ),
            ("exercise_logged", r#"{"minutes":45}"#),
            ("exercise_skipped", ""),
            (
                "course",
                r#"{"course":"c1","name":"Physics","credits":3,"min_attendance":75,"slots":[{"day":"mon","start":540,"minutes":60}]}"#,
            ),
            (
                "course",
                r#"{"course":"c2","name":"Standup","credits":0,"min_attendance":0,"kind":"weekly"}"#,
            ),
            ("class_marked", r#"{"course":"c1","attended":true}"#),
            ("mark", r#"{"course":"c1","label":"Quiz 1","got":8,"out_of":10,"weight":10}"#),
            ("obstacle", r#"{"task":"t1","obstacle":"too_big"}"#),
            ("light_day", r#"{"day":"sun"}"#),
            ("light_day", "{}"),
            ("days", r#"{"days":"studying"}"#),
            ("days", r#"{"days":"other"}"#),
            ("work_hours", r#"{"slots":[{"day":"mon","start":540,"end":1080}]}"#),
            ("work_hours", r#"{"slots":[]}"#),
            ("work_hours", r#"{"slots":[{"day":"fri","start":1320,"end":360}]}"#),
        ] {
            assert!(op(kind, fields).is_ok(), "{kind} {fields}: {:?}", op(kind, fields));
        }
    }

    #[test]
    fn malformed_fields_are_refused_not_guessed() {
        for (kind, fields) in [
            (
                "exercise_plan",
                r#"{"kind":"gym","per_week":3,"minutes":45,"from":1290,"until":1020}"#,
            ),
            (
                "exercise_plan",
                r#"{"kind":"swim","per_week":3,"minutes":45,"from":60,"until":120}"#,
            ),
            (
                "exercise_plan",
                r#"{"kind":"gym","per_week":300,"minutes":45,"from":60,"until":120}"#,
            ),
            ("course", r#"{"course":"c1","name":"  ","credits":3,"min_attendance":75}"#),
            (
                "course",
                r#"{"course":"c1","name":"X","credits":3,"min_attendance":75,"slots":{}}"#,
            ),
            (
                "course",
                r#"{"course":"c1","name":"X","credits":3,"min_attendance":75,"slots":[{"day":"funday","start":540,"minutes":60}]}"#,
            ),
            (
                "course",
                r#"{"course":"c1","name":"X","credits":3,"min_attendance":75,"slots":[{"day":"mon","start":1400,"minutes":60}]}"#,
            ),
            (
                "course",
                r#"{"course":"c1","name":"X","credits":3,"min_attendance":75,"slots":[{"day":"mon","start":540,"minutes":0}]}"#,
            ),
            ("mark", r#"{"course":"c1","label":"Quiz","got":8,"out_of":0,"weight":10}"#),
            ("obstacle", r#"{"task":"t1","obstacle":"lazy"}"#),
            ("light_day", r#"{"day":"someday"}"#),
            ("class_marked", r#"{"attended":true}"#),
            ("party", "{}"),
            ("course", "not json"),
            (
                "course",
                r#"{"course":"c1","name":"X","credits":0,"min_attendance":0,"kind":"hobby"}"#,
            ),
            ("work_hours", "{}"),
            ("work_hours", r#"{"slots":{}}"#),
            ("work_hours", r#"{"slots":[{"day":"mon","start":540,"end":540}]}"#),
            ("work_hours", r#"{"slots":[{"day":"mon","start":360,"end":1380}]}"#),
            ("work_hours", r#"{"slots":[{"day":"mon","start":1440,"end":60}]}"#),
            ("work_hours", r#"{"slots":[{"day":"someday","start":540,"end":1080}]}"#),
            ("work_hours", r#"{"slots":[{"day":"mon","start":540}]}"#),
        ] {
            assert!(op(kind, fields).is_err(), "{kind} {fields} was built");
        }
        let fortnight = vec![r#"{"day":"mon","start":540,"end":600}"#; MOST_WORK_SLOTS + 1];
        let fields = format!(r#"{{"slots":[{}]}}"#, fortnight.join(","));
        assert!(op("work_hours", &fields).is_err(), "more stretches than a week holds");
    }

    #[test]
    fn the_work_hours_sheet_is_read_back_as_it_was_said() {
        use brain_core::op::PendingOp;
        let mut session = Session::new();
        let life = |session: &Session| -> Value {
            serde_json::from_str(&life_with(session, 1_800_000_000_000.0, 330, "{}").unwrap())
                .unwrap()
        };
        assert_eq!(life(&session)["work_hours"], Value::Null, "never asked");
        // A day shift and a night shift: the night one ends before it starts.
        let json = life_op(
            "op-w",
            1_000.0,
            "work_hours",
            r#"{"slots":[{"day":"mon","start":540,"end":1080},{"day":"sat","start":1320,"end":360}]}"#,
        )
        .unwrap();
        session.record(serde_json::from_str::<PendingOp>(&json).unwrap()).unwrap();
        let v = life(&session);
        assert_eq!(v["work_hours"]["said"], "Mon, 9 to 6; Sat, 10 pm to 6 am");
        assert_eq!(
            v["work_hours"]["slots"],
            serde_json::json!([
                {"day": "mon", "start": 540, "end": 1080},
                {"day": "sat", "start": 1320, "end": 360},
            ])
        );
        // No fixed hours is an answer, said as one.
        let json = life_op("op-x", 2_000.0, "work_hours", r#"{"slots":[]}"#).unwrap();
        session.record(serde_json::from_str::<PendingOp>(&json).unwrap()).unwrap();
        let v = life(&session);
        assert_eq!(v["work_hours"]["said"], "No fixed hours");
        assert_eq!(v["work_hours"]["slots"], serde_json::json!([]));
    }

    #[test]
    fn the_calendar_is_a_signal_and_busy_times_are_bounded() {
        assert!(super::super::signals::signal_allowed_op("op-1", 1.0, "calendar", true).is_ok());
        assert!(
            super::super::signals::signal_allowed_op("op-1", 1.0, "contacts", true).is_err()
        );
        let phone = super::super::signals::phone_from(
            r#"{"busy":[{"from_ms":1000,"to_ms":5000},{"from_ms":5000,"to_ms":1000},{"from_ms":0,"to_ms":900000000}]}"#,
        )
        .expect("a phone");
        assert_eq!(phone.busy.len(), 1, "backwards and week-long spans are dropped");
        assert!(super::super::signals::phone_from("{}")
            .expect("an older phone")
            .busy
            .is_empty());
    }

    #[test]
    fn what_moved_keeps_the_plan_from_the_start_of_the_part_of_the_day() {
        let session = Session::new();
        let first: serde_json::Value =
            serde_json::from_str(&moved_with(&session, 0.0, 0, "{}", "").expect("answers"))
                .expect("json");
        assert_eq!(first["said"], serde_json::Value::Null);
        assert_eq!(first["kept"]["moment"], "0/0");
        // The same part of the day: what was kept comes back as it was.
        let kept = first["kept"].to_string();
        let again: serde_json::Value = serde_json::from_str(
            &moved_with(&session, 60_000.0, 0, "{}", &kept).expect("answers"),
        )
        .expect("json");
        assert_eq!(again["kept"], first["kept"]);
        assert!(moved_with(&session, 0.0, 0, "{}", "not json").is_err());
    }

    #[test]
    fn a_quarterly_draft_is_read_from_text_or_a_photos_lines() {
        let typed: serde_json::Value = serde_json::from_str(
            &quarterly("Mon 9:00-10:00 Physics", 0.0, 330).expect("answers"),
        )
        .expect("json");
        assert_eq!(typed["source"], "timetable");
        assert_eq!(typed["weekly"][0]["kind"], "class");
        assert_eq!(typed["weekly"][0]["slots"][0]["said"], "Mon 9:00 am - 10:00 am");
        let photo = r#"[{"text":"Mon","left":0,"top":0,"right":40,"bottom":20},
                        {"text":"9:00-10:00 Physics","left":60,"top":0,"right":200,"bottom":20}]"#;
        let read: serde_json::Value =
            serde_json::from_str(&quarterly(photo, 0.0, 330).expect("answers")).expect("json");
        assert_eq!(read["weekly"][0]["name"], "Physics");
    }

    #[test]
    fn day_one_reads_started_from_a_goal_and_the_hours_from_the_answer() {
        use brain_core::op::PendingOp;
        let mut session = Session::new();
        let v = |s: &Session| -> Value {
            serde_json::from_str(&start_with(s, 330, "{}").unwrap()).unwrap()
        };
        let fresh = v(&session);
        assert_eq!(fresh["started"], false);
        assert_eq!(fresh["days"], Value::Null);
        assert_eq!(fresh["sleep"], Value::Null);
        assert_eq!(fresh["hours_from"], "usual");
        assert_eq!((fresh["bed"].as_i64(), fresh["wake"].as_i64()), (Some(1380), Some(420)));

        for (n, (kind, fields)) in [
            ("sleep", r#"{"fixed":true,"bed":60,"wake":540}"#),
            (
                "skill",
                r#"{"skill":"g","name":"Guitar","target_hours":0,"per_week":3,"minutes":30}"#,
            ),
        ]
        .into_iter()
        .enumerate()
        {
            let json = life_op(&format!("op-{n}"), 1_000.0, kind, fields).unwrap();
            session.record(serde_json::from_str::<PendingOp>(&json).unwrap()).unwrap();
        }
        let after = v(&session);
        assert_eq!(after["started"], true);
        assert_eq!(after["skills"], 1);
        assert_eq!(after["sleep"], "fixed");
        assert_eq!(after["hours_from"], "said");
        // Bed at one in the morning reads past midnight.
        assert_eq!(after["bed"], 1500);
        assert_eq!(after["wake"], 540);
        assert!(op("sleep", r#"{"fixed":true,"bed":1440,"wake":420}"#).is_err());
    }

    #[test]
    fn what_fills_the_days_begins_the_app_with_no_goal() {
        use brain_core::op::PendingOp;
        // ADR-0185: a working person with nothing to study is not turned away.
        let mut session = Session::new();
        let json = life_op("op-d", 1_000.0, "days", r#"{"days":"working"}"#).unwrap();
        session.record(serde_json::from_str::<PendingOp>(&json).unwrap()).unwrap();
        let v: Value = serde_json::from_str(&start_with(&session, 330, "{}").unwrap()).unwrap();
        assert_eq!(v["started"], true);
        assert_eq!(v["days"], "working");
        assert_eq!((v["exams"].as_i64(), v["skills"].as_i64()), (Some(0), Some(0)));
        // The last answer wins.
        let json = life_op("op-e", 2_000.0, "days", r#"{"days":"both"}"#).unwrap();
        session.record(serde_json::from_str::<PendingOp>(&json).unwrap()).unwrap();
        let v: Value = serde_json::from_str(&start_with(&session, 330, "{}").unwrap()).unwrap();
        assert_eq!(v["days"], "both");
        assert!(op("days", r#"{"days":"retired"}"#).is_err());
        assert!(op("days", r#"{}"#).is_err());
    }
}

// ---------------------------------------------------------------------------
// Day one (ADR-0156)

/// What day one has been told, and when the reader sleeps, from the nights in
/// `phone_json` (the same shape the day reads; `{}` will do): `{started,
/// days: "studying" | "working" | "both" | "other" | null, exams, courses, skills, topics, gym, sleep: "fixed" | "not_fixed" | null,
/// bed, wake, hours_from: "said" | "nights" | "usual", lines}`. `bed` and `wake` are
/// local minutes past midnight; `bed` may be past 1440 (after midnight).
/// `lines` is three sentences on what Saekhi will do with the answers, for
/// day one's last page (ADR-0209).
pub fn start_with(
    session: &Session,
    utc_offset_minutes: i16,
    phone_json: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let s = session.start(&phone.nights, utc_offset_minutes);
    encode(&StartDto {
        started: s.started,
        days: s.days.map(brain_core::op::Days::word),
        exams: s.exams,
        courses: s.courses,
        skills: s.skills,
        topics: s.topics,
        gym: s.gym,
        sleep: s.sleep.map(|said| if said.fixed { "fixed" } else { "not_fixed" }),
        bed: s.hours.bed,
        wake: s.hours.wake,
        hours_from: match s.hours.from {
            brain_core::rest::HoursFrom::Said => "said",
            brain_core::rest::HoursFrom::Nights => "nights",
            brain_core::rest::HoursFrom::Usual => "usual",
        },
        lines: session.start_lines(),
    })
}

#[derive(Serialize)]
struct StartDto {
    started: bool,
    days: Option<&'static str>,
    exams: usize,
    courses: usize,
    skills: usize,
    topics: usize,
    gym: bool,
    sleep: Option<&'static str>,
    bed: i64,
    wake: i64,
    hours_from: &'static str,
    lines: Vec<String>,
}
