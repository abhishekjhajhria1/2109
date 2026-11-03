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
use brain_core::ids::{CourseId, TaskId};
use brain_core::life::{DayState, Today, DAYS};
use brain_core::op::{ExerciseKind, Obstacle, OpKind, Weekday};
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
    }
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

fn flag(fields: &Map<String, Value>, key: &str) -> bool {
    fields.get(key).and_then(Value::as_bool).unwrap_or(false)
}

/// Builds one of ADR-0145's ops from its kind and a JSON object of its
/// fields, refusing anything malformed rather than guessing.
///
/// Kinds and fields:
/// - `exercise_plan`: `kind` (gym, run, sport, yoga, home, walk), `per_week`,
///   `minutes`, `from` and `until` (local minutes), `hard`.
/// - `exercise_logged`: `minutes`. `exercise_skipped`: nothing.
/// - `course`: `course` (an id the surface minted), `name`, `credits`,
///   `min_attendance`, optional `target` and `points`, `dropped`.
/// - `class_marked`: `course`, `attended`.
/// - `mark`: `course`, `label`, `got`, `out_of`, `weight`.
/// - `obstacle`: `task`, `obstacle` (too_big, too_tired, no_start, other).
/// - `light_day`: `day` (mon..sun), or none to clear it.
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
            }
        }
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
        other => return Err(format!("unknown life op {other:?}")),
    };
    encode_op(op_id, at_ms, op)
}
