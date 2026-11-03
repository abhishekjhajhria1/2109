//! Ward, the butler, across the wire (ADR-0138).
//!
//! One answer, [`ward`], carries everything a surface draws of the butler -
//! its name and setting, the greeting, You's line, the morning brief, the
//! evening look-back and which kinds are paused - so a screen asks once and
//! decides nothing. The three ops it needs are built here from primitives.

use super::{at, encode, encode_op, nights_from};
use brain_core::butler::{Line, LookBack, Morning};
use brain_core::op::{Mood, NudgeKind, OpKind};
use brain_core::projection::butler::LONGEST_NAME;
use brain_core::session::{Phone, Session};
use brain_core::time::Timestamp;
use serde::Serialize;

/// Everything about Ward, for this moment.
pub fn ward(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    nights_json: &str,
    screen_minutes: i32,
) -> Result<String, String> {
    let phone = Phone {
        nights: nights_from(nights_json)?,
        screen: u32::try_from(screen_minutes).ok(),
        ..Phone::default()
    };
    ward_of(session, now_ms, utc_offset_minutes, &phone)
}

/// Everything about Ward, from everything the phone handed in (ADR-0141).
pub fn ward_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    ward_of(session, now_ms, utc_offset_minutes, &phone)
}

fn ward_of(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone: &Phone,
) -> Result<String, String> {
    let now = at(now_ms);
    let butler = session.butler();
    let greeting = session.greeting(now, utc_offset_minutes);
    let allowance = session.allowance();
    encode(&WardDto {
        name: butler.name().to_owned(),
        setting: butler.setting().map(|s| SettingDto {
            speaks: s.speaks,
            morning: s.morning,
            evening: s.evening,
        }),
        part: greeting.part,
        hello: greeting.hello,
        date: greeting.date,
        you: session.you_brief(now, utc_offset_minutes),
        morning: morning_dto(&session.morning_with(now, utc_offset_minutes, phone)),
        look_back: look_back_dto(session.look_back(now, utc_offset_minutes)),
        paused: allowance.paused.iter().map(|kind| kind_name(*kind)).collect(),
        helpful: allowance.helpful,
    })
}

/// The week, looked back on (ADR-0131): whether it is on, the day it falls
/// on and whether that is today, and what the seven days ending today held,
/// by name.
pub fn week(session: &Session, now_ms: f64, utc_offset_minutes: i16) -> Result<String, String> {
    let now = at(now_ms);
    let review = session.review_weekday();
    let today = brain_core::butler::weekday_of(brain_core::butler::local_day(
        now.instant(),
        utc_offset_minutes,
    )) == review;
    let week = session.week(now, utc_offset_minutes);
    encode(&WeekDto {
        on: session.week_is_on(),
        offer: session.week_offered(),
        day: brain_core::butler::weekday_name(review),
        today,
        said: week.said,
        kept: week.kept,
        kept_more: week.kept_more,
        done: week.done,
        done_more: week.done_more,
        open: week
            .open
            .into_iter()
            .map(|(task, title)| MoveDto { task: task.as_str().to_owned(), title })
            .collect(),
        open_more: week.open_more,
        practised: week.practised,
        practised_more: week.practised_more,
    })
}

/// Builds `ButlerSet`: the whole setting, superseding the last. A minute of
/// `-1` (or anything outside a day) is off.
pub fn butler_set_op(
    op_id: &str,
    at_ms: f64,
    name: &str,
    speaks: bool,
    morning: i32,
    evening: i32,
) -> Result<String, String> {
    let minute = |m: i32| u16::try_from(m).ok().filter(|m| *m < 24 * 60);
    let name: String = name.trim().chars().take(LONGEST_NAME).collect();
    encode_op(
        op_id,
        at_ms,
        OpKind::ButlerSet { name, speaks, morning: minute(morning), evening: minute(evening) },
    )
}

/// Builds `MoodNoted` from `low`, `okay` or `good`, refusing anything else
/// rather than guessing a feeling.
pub fn mood_noted_op(op_id: &str, at_ms: f64, mood: &str) -> Result<String, String> {
    let mood = match mood {
        "low" => Mood::Low,
        "okay" => Mood::Okay,
        "good" => Mood::Good,
        other => return Err(format!("not a mood: {other:?} (low, okay or good)")),
    };
    encode_op(op_id, at_ms, OpKind::MoodNoted { mood })
}

/// Builds `NudgeHeard`: a nudge fired at `sent_ms`, and whether the reader
/// opened the app from it.
pub fn nudge_heard_op(
    op_id: &str,
    at_ms: f64,
    kind: &str,
    sent_ms: f64,
    opened: bool,
) -> Result<String, String> {
    let kind = kind_from(kind)?;
    encode_op(
        op_id,
        at_ms,
        OpKind::NudgeHeard { kind, sent: Timestamp::from_millis(sent_ms as i64), opened },
    )
}

/// The wire spelling of a nudge's kind.
pub(crate) fn kind_name(kind: NudgeKind) -> &'static str {
    match kind {
        NudgeKind::Morning => "morning",
        NudgeKind::Evening => "evening",
        NudgeKind::Study => "study",
        NudgeKind::Fading => "fading",
        NudgeKind::Task => "task",
        NudgeKind::Week => "week",
        NudgeKind::Exercise => "exercise",
        NudgeKind::Class => "class",
    }
}

fn kind_from(kind: &str) -> Result<NudgeKind, String> {
    Ok(match kind {
        "morning" => NudgeKind::Morning,
        "evening" => NudgeKind::Evening,
        "study" => NudgeKind::Study,
        "fading" => NudgeKind::Fading,
        "task" => NudgeKind::Task,
        "week" => NudgeKind::Week,
        "exercise" => NudgeKind::Exercise,
        "class" => NudgeKind::Class,
        other => return Err(format!("not a kind of nudge: {other:?}")),
    })
}

fn line_dto(line: &Line) -> LineDto {
    LineDto { said: line.said.clone(), why: line.why.clone() }
}

fn morning_dto(morning: &Morning) -> MorningDto {
    MorningDto {
        said: morning.said.clone(),
        lines: morning.lines.iter().map(line_dto).collect(),
        body: (!morning.is_empty()).then(|| morning.body()),
    }
}

fn look_back_dto(back: LookBack) -> LookBackDto {
    LookBackDto {
        said: back.said,
        done: back.done,
        reviewed: back.reviewed,
        reviewed_more: back.reviewed_more,
        moves: back
            .moves
            .into_iter()
            .map(|(task, title)| MoveDto { task: task.as_str().to_owned(), title })
            .collect(),
        ask_mood: back.ask_mood,
    }
}

/// Ward, whole.
#[derive(Serialize)]
struct WardDto {
    /// What the reader calls it.
    name: String,
    /// Null until the reader first set it up: then it never speaks first.
    setting: Option<SettingDto>,
    /// `morning`, `afternoon` or `evening`, on the reader's clock.
    part: &'static str,
    /// `Good evening`.
    hello: String,
    /// `Saturday 25 October`.
    date: String,
    /// You's one line.
    you: String,
    /// The brief for the day as planned now.
    morning: MorningDto,
    /// Today, looked back on.
    look_back: LookBackDto,
    /// Kinds paused because they went unopened.
    paused: Vec<&'static str>,
    /// Helpful nudges a day may hold.
    helpful: usize,
}

#[derive(Serialize)]
struct SettingDto {
    speaks: bool,
    /// Local minutes past midnight, or null for off.
    morning: Option<u16>,
    evening: Option<u16>,
}

#[derive(Serialize)]
struct LineDto {
    said: String,
    why: String,
}

#[derive(Serialize)]
struct MorningDto {
    /// The day's sentence, or null.
    said: Option<String>,
    lines: Vec<LineDto>,
    /// What the notification says, or null when there is nothing to say.
    body: Option<String>,
}

#[derive(Serialize)]
struct LookBackDto {
    said: String,
    done: Vec<String>,
    reviewed: Vec<String>,
    reviewed_more: bool,
    moves: Vec<MoveDto>,
    ask_mood: bool,
}

#[derive(Serialize)]
struct MoveDto {
    task: String,
    title: String,
}

/// The week (ADR-0131). **No number in it**: every list is names, and a
/// `_more` flag stands for the rest.
#[derive(Serialize)]
struct WeekDto {
    /// Whether the reader turned it on.
    on: bool,
    /// Whether to offer it, once: after two weeks of use, never again after
    /// an answer.
    offer: bool,
    /// The weekday it is looked back on: `Sunday`.
    day: &'static str,
    /// Whether today is that day.
    today: bool,
    said: String,
    kept: Vec<String>,
    kept_more: bool,
    done: Vec<String>,
    done_more: bool,
    open: Vec<MoveDto>,
    open_more: bool,
    practised: Vec<String>,
    practised_more: bool,
}
