//! Signals the reader turns on one by one (ADR-0141): the consent op, which
//! are allowed, and the phone's answer about today handed in whole.
//!
//! Everything a phone reads arrives as one JSON object, `{nights, screen,
//! apps, steps, busy, workouts}`, and goes into a query as an argument.
//! Nothing in it is ever written to the log. `busy` is `[{from_ms, to_ms,
//! title?}]`; a title counts only with meeting names allowed (ADR-0192).

use super::{at, encode, encode_op, nights_from};
use brain_core::day::{AppUse, BusyTime, LONGEST_TITLE};
use brain_core::life::Workout;
use brain_core::op::{ExerciseKind, OpKind, Signal};
use brain_core::session::{Phone, Session};
use brain_core::time::Timestamp;
use serde::{Deserialize, Serialize};

/// Builds `SignalAllowed` for `apps`, `steps`, `calendar`, `sleep`,
/// `workouts` (ADR-0174), `sleep_sensed` (ADR-0181), `messages` (ADR-0182)
/// or `meeting_titles` (ADR-0192), refusing any other word.
pub fn signal_allowed_op(
    op_id: &str,
    at_ms: f64,
    signal: &str,
    allowed: bool,
) -> Result<String, String> {
    encode_op(op_id, at_ms, OpKind::SignalAllowed { signal: signal_from(signal)?, allowed })
}

/// Which signals the reader allowed, and what Saekhi may do for them:
/// `{apps, steps, calendar, sleep, workouts, sleep_sensed, messages,
/// busy_replies, send_sms, meeting_titles}`. `apps` is only true with the screen's total allowed too,
/// because it is that total broken down, and `meeting_titles` only with the
/// calendar, because a title is read beside its times.
pub fn signals(session: &Session) -> Result<String, String> {
    let shape = session.shape();
    encode(&SignalsDto {
        apps: session.companion().may_watch() && shape.may_read(Signal::Apps),
        steps: shape.may_read(Signal::Steps),
        calendar: shape.may_read(Signal::Calendar),
        sleep: shape.may_read(Signal::Sleep),
        workouts: shape.may_read(Signal::Workouts),
        // The phone senses nights only for the core to use them: without
        // `sleep`, sensing would be reading for nothing (ADR-0181).
        sleep_sensed: shape.may_read(Signal::Sleep) && shape.may_read(Signal::SleepSensed),
        messages: shape.may_read(Signal::Messages),
        // An answer is to a message read: no reading, no replies (ADR-0182).
        busy_replies: shape.may_read(Signal::Messages)
            && shape.may_act(brain_core::op::Act::BusyReplies),
        send_sms: shape.may_act(brain_core::op::Act::SendSms),
        // A title is read beside its times: no calendar, no names (ADR-0192).
        meeting_titles: shape.may_read(Signal::Calendar)
            && shape.may_read(Signal::MeetingTitles),
    })
}

/// The phone's answer about today, read once. Unknown fields are ignored and
/// missing ones are none, so an older phone still plans a day.
pub fn phone_from(json: &str) -> Result<Phone, String> {
    let raw: PhoneIn = serde_json::from_str(json)
        .map_err(|e| format!("this is not what a phone sends: {e}"))?;
    // Missing is none: an empty list, not the JSON string "[]" (which is
    // what `"[]".into()` made of a `Value`, and refused).
    let nights =
        nights_from(&raw.nights.map_or_else(|| "[]".to_owned(), |nights| nights.to_string()))?;
    Ok(Phone {
        nights,
        screen: raw.screen,
        apps: raw
            .apps
            .unwrap_or_default()
            .into_iter()
            .filter(|a| !a.name.trim().is_empty())
            .take(MOST_APPS)
            .map(|a| AppUse {
                name: a.name.trim().chars().take(40).collect(),
                minutes: a.minutes,
            })
            .collect(),
        steps: raw.steps,
        busy: raw
            .busy
            .unwrap_or_default()
            .into_iter()
            .filter(|b| b.to_ms > b.from_ms && b.to_ms - b.from_ms <= LONGEST_BUSY_MS)
            .take(MOST_BUSY)
            .map(|b| BusyTime {
                from: Timestamp::from_millis(b.from_ms),
                to: Timestamp::from_millis(b.to_ms),
                // Bounded here; cleaned, and kept or dropped, by the core
                // (`Session::meetings`, ADR-0192).
                title: b.title.map(|t| t.chars().take(4 * LONGEST_TITLE).collect()),
            })
            .collect(),
        workouts: raw
            .workouts
            .unwrap_or_default()
            .into_iter()
            .filter(|w| w.minutes > 0 && w.minutes <= LONGEST_WORKOUT_MINUTES)
            .take(MOST_WORKOUTS)
            .map(|w| Workout {
                ended: Timestamp::from_millis(w.ended_ms),
                minutes: w.minutes,
                kind: exercise_kind(&w.kind),
            })
            .collect(),
        // Never from a phone (ADR-0173): only `Session::what_if` weighs.
        weighing: Vec::new(),
    })
}

/// At most this many workouts are taken from a phone: two a day for a
/// week, and more.
const MOST_WORKOUTS: usize = 40;

/// A workout longer than this is a watch left running: eight hours.
const LONGEST_WORKOUT_MINUTES: u32 = 8 * 60;

/// A workout's kind as the phone words it - `gym`, `run`, `sport`, `yoga`,
/// `home`, `walk` - in the plan's words; anything else is no kind the plan
/// knows (ADR-0174).
fn exercise_kind(word: &str) -> Option<ExerciseKind> {
    match word {
        "gym" => Some(ExerciseKind::Gym),
        "run" => Some(ExerciseKind::Run),
        "sport" => Some(ExerciseKind::Sport),
        "yoga" => Some(ExerciseKind::Yoga),
        "home" => Some(ExerciseKind::Home),
        "walk" => Some(ExerciseKind::Walk),
        _ => None,
    }
}

/// At most this many busy times are taken from a phone: a fortnight of a
/// full calendar is well under it.
const MOST_BUSY: usize = 300;

/// A busy time longer than this is a holiday or a mistake, not an hour the
/// day must flow around: a week.
const LONGEST_BUSY_MS: i64 = 7 * 86_400_000;

/// The day, from everything the phone handed in. See `tasks::day`.
pub fn day_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
) -> Result<String, String> {
    let phone = phone_from(phone_json)?;
    let plan = session.day_with(at(now_ms), utc_offset_minutes, &phone);
    super::tasks::encode_day(&plan, at(now_ms))
}

/// The week ahead (ADR-0159): today and the six days after it, each planned
/// by the same planner as Today, with a strip of what each holds, what falls
/// due, a line a day and a sentence for the week. Each day also carries its
/// work hours as `work: [{start, minutes}]` (ADR-0192), and its line starts
/// *"Work 9 to 6"* on a day work starts.
pub fn week_ahead(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
) -> Result<String, String> {
    let phone = phone_from(phone_json)?;
    let week = session.week_ahead(at(now_ms), utc_offset_minutes, &phone);
    encode(&WeekAheadDto {
        said: week.said,
        days: week
            .days
            .into_iter()
            .map(|d| DayAheadDto {
                weekday: &brain_core::butler::weekday_name(d.weekday)[..3],
                date: d.date,
                today: d.today,
                line: d.line,
                due: d.due,
                load: d.load,
                stretches: d
                    .stretches
                    .into_iter()
                    .map(|s| StretchDto {
                        kind: super::tasks::kind_word(s.kind),
                        start: s.start,
                        minutes: s.minutes,
                    })
                    .collect(),
                work: d
                    .work
                    .into_iter()
                    .map(|w| WorkDto { start: w.start, minutes: w.minutes })
                    .collect(),
            })
            .collect(),
    })
}

#[derive(Serialize)]
struct WeekAheadDto {
    said: String,
    days: Vec<DayAheadDto>,
}

#[derive(Serialize)]
struct DayAheadDto {
    weekday: &'static str,
    date: u32,
    today: bool,
    line: String,
    due: Vec<String>,
    load: u32,
    stretches: Vec<StretchDto>,
    /// Its work hours, cut to the day (ADR-0192): `[{start, minutes}]` in
    /// local minutes. Never in `load`.
    work: Vec<WorkDto>,
}

#[derive(Serialize)]
struct WorkDto {
    start: i64,
    minutes: u32,
}

#[derive(Serialize)]
struct StretchDto {
    kind: &'static str,
    start: i64,
    minutes: u32,
}

/// At most this many apps are taken from a phone: the top few are the whole
/// of what the core uses.
const MOST_APPS: usize = 5;

fn signal_from(word: &str) -> Result<Signal, String> {
    match word {
        "apps" => Ok(Signal::Apps),
        "steps" => Ok(Signal::Steps),
        "calendar" => Ok(Signal::Calendar),
        "sleep" => Ok(Signal::Sleep),
        "workouts" => Ok(Signal::Workouts),
        "sleep_sensed" => Ok(Signal::SleepSensed),
        "messages" => Ok(Signal::Messages),
        "meeting_titles" => Ok(Signal::MeetingTitles),
        other => Err(format!(
            "not a signal: {other:?} (apps, steps, calendar, sleep, workouts, sleep_sensed, \
             messages or meeting_titles)"
        )),
    }
}

#[derive(Deserialize)]
struct PhoneIn {
    #[serde(default)]
    nights: Option<serde_json::Value>,
    #[serde(default)]
    screen: Option<u32>,
    #[serde(default)]
    apps: Option<Vec<AppIn>>,
    #[serde(default)]
    steps: Option<u32>,
    /// Busy times from the calendar: start and end (ADR-0146), and the
    /// event's title when the phone read one (ADR-0192).
    #[serde(default)]
    busy: Option<Vec<BusyIn>>,
    /// Workouts from the health store: end, length, kind (ADR-0174).
    #[serde(default)]
    workouts: Option<Vec<WorkoutIn>>,
}

#[derive(Deserialize)]
struct WorkoutIn {
    ended_ms: i64,
    minutes: u32,
    #[serde(default)]
    kind: String,
}

#[derive(Deserialize)]
struct BusyIn {
    from_ms: i64,
    to_ms: i64,
    /// Missing on an older phone, or one that read no names.
    #[serde(default)]
    title: Option<String>,
}

#[derive(Deserialize)]
struct AppIn {
    name: String,
    minutes: u32,
}

#[derive(Serialize)]
struct SignalsDto {
    apps: bool,
    steps: bool,
    calendar: bool,
    sleep: bool,
    workouts: bool,
    sleep_sensed: bool,
    messages: bool,
    busy_replies: bool,
    send_sms: bool,
    meeting_titles: bool,
}

#[cfg(test)]
mod tests {
    use super::*;
    use brain_core::ids::OpId;
    use brain_core::op::PendingOp;
    use serde_json::Value;

    fn allow(session: &mut Session, id: &str, signal: Signal, allowed: bool) {
        session
            .record(PendingOp::new(
                OpId::new(id),
                Timestamp::from_millis(1_000),
                OpKind::SignalAllowed { signal, allowed },
            ))
            .expect("records");
    }

    fn names(session: &Session) -> Value {
        let v: Value = serde_json::from_str(&signals(session).unwrap()).unwrap();
        v["meeting_titles"].clone()
    }

    #[test]
    fn meeting_titles_mean_nothing_without_the_calendar() {
        let mut session = Session::new();
        assert_eq!(names(&session), false, "off until turned on");
        allow(&mut session, "op-1", Signal::MeetingTitles, true);
        assert_eq!(
            names(&session),
            false,
            "a name is read beside its times, and there are none"
        );
        allow(&mut session, "op-2", Signal::Calendar, true);
        assert_eq!(names(&session), true);
        // Turning the calendar off takes the names with it, and they stay
        // gone when the calendar comes back, until a second yes.
        allow(&mut session, "op-3", Signal::Calendar, false);
        assert_eq!(names(&session), false);
        allow(&mut session, "op-4", Signal::Calendar, true);
        assert_eq!(names(&session), false, "times only, until names are asked for again");
        allow(&mut session, "op-5", Signal::MeetingTitles, true);
        assert_eq!(names(&session), true);
        allow(&mut session, "op-6", Signal::MeetingTitles, false);
        assert_eq!(names(&session), false);
        assert!(signal_allowed_op("op-7", 1.0, "meeting_titles", true).is_ok());
    }

    #[test]
    fn the_day_and_the_week_carry_work_hours_with_the_cores_words() {
        let mut session = Session::new();
        let json = crate::life::life_op(
            "op-w",
            1_000.0,
            "work_hours",
            r#"{"slots":[{"day":"mon","start":540,"end":1080}]}"#,
        )
        .unwrap();
        session.record(serde_json::from_str::<PendingOp>(&json).unwrap()).unwrap();
        // Monday 2 November 2026, 10:00 in India.
        let monday_ten = (20_759.0 * 86_400_000.0) + (10.0 * 60.0 - 330.0) * 60_000.0;
        let day: Value =
            serde_json::from_str(&day_with(&session, monday_ten, 330, "{}").unwrap()).unwrap();
        let work = day["work_hours"].as_array().expect("a list");
        assert_eq!(work.len(), 1);
        assert_eq!(work[0]["said"], "At work until 6:00");
        assert_eq!(
            work[0]["until_ms"].as_f64().unwrap() - work[0]["from_ms"].as_f64().unwrap(),
            9.0 * 3_600_000.0
        );
        assert_eq!(day["said_from"][0]["said"], "At work until 6:00.");
        assert_eq!(day["free"], serde_json::json!([]), "never free at work");
        let week: Value =
            serde_json::from_str(&week_ahead(&session, monday_ten, 330, "{}").unwrap())
                .unwrap();
        assert_eq!(week["days"][0]["line"], "Work 9 to 6");
        assert_eq!(
            week["days"][0]["work"],
            serde_json::json!([{"start": 540, "minutes": 540}])
        );
        assert_eq!(week["days"][1]["work"], serde_json::json!([]), "Tuesday has none");
    }

    #[test]
    fn a_meeting_is_drawn_by_name_and_an_older_phone_without_names_still_plans() {
        let mut session = Session::new();
        allow(&mut session, "op-1", Signal::Calendar, true);
        allow(&mut session, "op-2", Signal::MeetingTitles, true);
        // Monday 2 November 2026 in India, at a local minute.
        let local = |minute: f64| (20_759.0 * 86_400_000.0) + (minute - 330.0) * 60_000.0;
        let busy_of = |phone: &str| -> Vec<(String, String)> {
            let day: Value =
                serde_json::from_str(&day_with(&session, local(540.0), 330, phone).unwrap())
                    .unwrap();
            day["blocks"]
                .as_array()
                .unwrap()
                .iter()
                .filter(|b| b["kind"] == "busy")
                .map(|b| {
                    (
                        b["title"].as_str().unwrap().to_owned(),
                        b["why"].as_str().unwrap().to_owned(),
                    )
                })
                .collect()
        };
        let named = format!(
            r#"{{"busy":[{{"from_ms":{},"to_ms":{},"title":"Design review"}}]}}"#,
            local(660.0),
            local(690.0)
        );
        assert_eq!(
            busy_of(&named),
            vec![("Design review".to_owned(), "In your calendar".to_owned())]
        );
        let older =
            format!(r#"{{"busy":[{{"from_ms":{},"to_ms":{}}}]}}"#, local(660.0), local(690.0));
        assert_eq!(busy_of(&older), vec![("Busy".to_owned(), "In your calendar".to_owned())]);
        let unnamed = format!(
            r#"{{"busy":[{{"from_ms":{},"to_ms":{},"title":null}}]}}"#,
            local(660.0),
            local(690.0)
        );
        assert_eq!(busy_of(&unnamed), busy_of(&older));
        // However long the phone sends it, a name is one short line.
        let long = format!(
            r#"{{"busy":[{{"from_ms":{},"to_ms":{},"title":"{}"}}]}}"#,
            local(660.0),
            local(690.0),
            "x".repeat(5_000)
        );
        assert_eq!(busy_of(&long)[0].0.chars().count(), brain_core::day::LONGEST_TITLE);
    }
}
