//! Ready for your go-ahead, jobs, replies and the scroll watch, for a surface
//! (ADR-0157).

use super::{at, encode, encode_op};
use brain_core::jobs::{Channel, Work};
use brain_core::ready::{Kind, Offer};
use brain_core::replies;
use brain_core::session::Session;
use serde::Serialize;

/// Everything ready for the reader's go-ahead: `[{key, helper, title, said,
/// go, other, kind, task}]`, the most pressing first. `kind` is `note`,
/// `class`, `way`, `practise` or `sleep`; `task` is set for `way` and
/// `course` for `class`, so a surface can leave out what it would otherwise
/// draw twice.
pub fn ready_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let offers = session.ready(at(now_ms), utc_offset_minutes, &phone.nights);
    encode(&offers.iter().map(offer_dto).collect::<Vec<_>>())
}

fn offer_dto(o: &Offer) -> OfferDto {
    OfferDto {
        key: o.key.clone(),
        helper: o.helper.word(),
        title: o.title.clone(),
        said: o.said.clone(),
        go: o.go,
        other: o.other,
        kind: match o.kind {
            Kind::NoteLine { .. } => "note",
            Kind::Class { .. } => "class",
            Kind::InTheWay { .. } => "way",
            Kind::Practise { .. } => "practise",
            Kind::Sleep { .. } => "sleep",
        },
        task: match &o.kind {
            Kind::InTheWay { task } => Some(task.as_str().to_owned()),
            _ => None,
        },
        course: match &o.kind {
            Kind::Class { course } => Some(course.as_str().to_owned()),
            _ => None,
        },
    }
}

#[derive(Serialize)]
struct OfferDto {
    key: String,
    helper: &'static str,
    title: String,
    said: String,
    go: &'static str,
    other: Option<&'static str>,
    kind: &'static str,
    task: Option<String>,
    course: Option<String>,
}

/// The op the go-ahead on offer `key` writes - or its other answer, when
/// `other` - as a pending op to append. An error when the offer is gone or
/// writes nothing (what is in the way opens its question instead).
pub fn ready_op(
    session: &Session,
    op_id: &str,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
    key: &str,
    other: bool,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let now = at(now_ms);
    let offer = session
        .ready(now, utc_offset_minutes, &phone.nights)
        .into_iter()
        .find(|o| o.key == key)
        .ok_or_else(|| format!("nothing is ready under {key:?}"))?;
    let kind = offer
        .go(other, &format!("t-{op_id}"), now, utc_offset_minutes)
        .ok_or("this offer writes nothing; the surface asks instead")?;
    encode_op(op_id, now_ms, kind)
}

/// A job read from `text`, or `null`: `{kind: "draft" | "event" | "plan" |
/// "alarm" | "timer" | "directions" | "call", helper, steps, channel, to,
/// subject, body, title, starts_ms, minutes, hour, minute, seconds, label,
/// place, who, number}`, the fields its kind has; `helper` is `Writer`,
/// `Planner` or `Keeper` (ADR-0186).
pub fn job_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
    text: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let job = session.job(text, at(now_ms), utc_offset_minutes, &phone);
    encode(&job.map(|j| {
        let mut dto = JobDto {
            kind: "plan",
            helper: j.helper().word(),
            steps: j.steps.clone(),
            ..JobDto::default()
        };
        match j.work {
            Work::Draft { channel, to, subject, body } => {
                dto.kind = "draft";
                dto.channel = Some(match channel {
                    Channel::Email => "email",
                    Channel::Message => "message",
                });
                dto.to = Some(to);
                dto.subject = Some(subject);
                dto.body = Some(body);
            }
            Work::Event { title, starts, minutes } => {
                dto.kind = "event";
                dto.title = Some(title);
                dto.starts_ms = Some(starts.as_millis());
                dto.minutes = Some(minutes);
            }
            Work::Plan => {}
            Work::Alarm { hour, minute, label } => {
                dto.kind = "alarm";
                dto.hour = Some(hour);
                dto.minute = Some(minute);
                dto.label = Some(label);
            }
            Work::Timer { seconds, label } => {
                dto.kind = "timer";
                dto.seconds = Some(seconds);
                dto.label = Some(label);
            }
            Work::Directions { place } => {
                dto.kind = "directions";
                dto.place = Some(place);
            }
            Work::Call { who, number } => {
                dto.kind = "call";
                dto.who = Some(who);
                dto.number = number;
            }
        }
        dto
    }))
}

/// A question about the reader's own day, answered (ADR-0163), or `null`
/// when the words are not one: `{topic, said, lines, door}`. `topic` is
/// `next`, `today`, `day`, `week`, `due`, `free`, `classes`, `attendance`,
/// `list`, `practice`, `review`, `goals`, `money`, `wait`, `health`,
/// `month` or `what_if` (ADR-0173: a commitment weighed against the week);
/// `door` is where the whole of it can be seen (`today`, `week`, `list`,
/// `courses`, `practice`, `review`, `money`, `letter`, `health`). Writes
/// nothing and asks no model.
pub fn about_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
    text: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let told = session.about(text, at(now_ms), utc_offset_minutes, &phone);
    encode(&told.map(|t| ToldDto {
        topic: t.topic.word(),
        door: t.topic.door(),
        said: t.said,
        lines: t.lines,
    }))
}

/// Something said to be done to the day, as an offer (ADR-0165), or `null`:
/// `{said, go, done, op}`. `said` asks ("Mark Physics as attended today?"),
/// `go` is the one button's words, `done` what to say afterwards, and `op`
/// the whole op as a string, **to append only when the reader taps `go`**.
/// Nothing is written here.
pub fn deed_with(
    session: &Session,
    op_id: &str,
    now_ms: f64,
    utc_offset_minutes: i16,
    text: &str,
) -> Result<String, String> {
    let Some(offer) = session.deed(text, at(now_ms), utc_offset_minutes) else {
        return Ok("null".to_owned());
    };
    encode(&DeedDto {
        said: offer.said,
        go: offer.go,
        done: offer.done,
        op: encode_op(op_id, now_ms, offer.kind)?,
    })
}

/// Focus time asked for (plan `2026-12-08-goldmine` step 2), as an offer,
/// or `null`: `{said, go, done, op}` as [`deed_with`] gives them. *"Focus on
/// the deck for 2 hours"* holds the deck in the longest free stretch left
/// today inside work hours (before bed on a day without work), around the
/// meetings in `phone_json`. `task_id` is the new task's id, minted by the
/// surface (ADR-0005). Nothing is written here.
pub fn focus_with(
    session: &Session,
    op_id: &str,
    task_id: &str,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
    text: &str,
) -> Result<String, String> {
    if task_id.trim().is_empty() {
        return Err("focus time needs a task id".to_owned());
    }
    let phone = super::signals::phone_from(phone_json)?;
    let Some(offer) = session.focus(
        text,
        at(now_ms),
        utc_offset_minutes,
        &phone,
        brain_core::ids::TaskId::new(task_id),
    ) else {
        return Ok("null".to_owned());
    };
    encode(&DeedDto {
        said: offer.said,
        go: offer.go,
        done: offer.done,
        op: encode_op(op_id, now_ms, offer.kind)?,
    })
}

/// What the phone's own model understood of what the reader `said` (ADR-0180),
/// answered as the rules answer the same thing: `{read_as, deed, told,
/// intention}`. `read_as` is the
/// model's reading in plain words ("done with chem lab"); exactly one of the
/// other three is set, in the shape `deed_with`, `about_with` and
/// `intention_read` give. `null` when the model's `output` is no call Saekhi
/// knows, or names nothing the log holds. **Nothing is written here.**
pub fn understood_with(
    session: &Session,
    op_id: &str,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
    said: &str,
    output: &str,
) -> Result<String, String> {
    use brain_core::session::Understanding;
    let phone = super::signals::phone_from(phone_json)?;
    let now = at(now_ms);
    let Some((read_as, answer)) =
        session.understood(said, output, now, utc_offset_minutes, &phone)
    else {
        return Ok("null".to_owned());
    };
    let mut dto = UnderstoodDto { read_as, deed: None, told: None, intention: None };
    match answer {
        Understanding::Offer(offer) => {
            dto.deed = Some(DeedDto {
                said: offer.said,
                go: offer.go,
                done: offer.done,
                op: encode_op(op_id, now_ms, offer.kind)?,
            });
        }
        Understanding::Told(t) => {
            dto.told = Some(ToldDto {
                topic: t.topic.word(),
                door: t.topic.door(),
                said: t.said,
                lines: t.lines,
            });
        }
        Understanding::Remember(intention) => {
            dto.intention = Some(super::intentions::IntentionDto::of(&intention, now));
        }
    }
    encode(&dto)
}

/// The prompt the phone's own model is asked under for what the reader
/// `said` (ADR-0180), as a JSON string: the one it was trained on, with any
/// special token the words carried taken out.
pub fn understood_prompt(said: &str) -> Result<String, String> {
    encode(&brain_core::understood::prompt(said))
}

#[derive(Serialize)]
struct UnderstoodDto {
    read_as: String,
    deed: Option<DeedDto>,
    told: Option<ToldDto>,
    intention: Option<super::intentions::IntentionDto>,
}

#[derive(Serialize)]
struct DeedDto {
    said: String,
    go: &'static str,
    done: &'static str,
    op: String,
}

#[derive(Serialize)]
struct ToldDto {
    topic: &'static str,
    said: String,
    lines: Vec<String>,
    door: &'static str,
}

#[derive(Serialize, Default)]
struct JobDto {
    kind: &'static str,
    helper: &'static str,
    steps: Vec<String>,
    channel: Option<&'static str>,
    to: Option<String>,
    subject: Option<String>,
    body: Option<String>,
    title: Option<String>,
    starts_ms: Option<i64>,
    minutes: Option<u32>,
    hour: Option<u8>,
    minute: Option<u8>,
    seconds: Option<u32>,
    label: Option<String>,
    place: Option<String>,
    who: Option<String>,
    number: Option<String>,
}

/// The replies that fit a message shared in, or `null`: `{kind, choices,
/// when, to_do, task, due_ms, starts_ms}` - `task` the line it asks for,
/// `due_ms` when by, `starts_ms` when a meeting it asks for starts. The
/// message is read, never kept.
pub fn replies_for(text: &str, now_ms: f64, utc_offset_minutes: i16) -> Result<String, String> {
    encode(&replies::read(text, at(now_ms), utc_offset_minutes).map(|r| RepliesDto {
        kind: match r.kind {
            replies::Kind::Meeting => "meeting",
            replies::Kind::Request => "request",
            replies::Kind::Question => "question",
            replies::Kind::Thanks => "thanks",
            replies::Kind::Note => "note",
        },
        choices: r.choices,
        when: r.when,
        to_do: r.to_do,
        task: r.task,
        due_ms: r.due.map(|t| t.as_millis()),
        starts_ms: r.starts.map(|t| t.as_millis()),
    }))
}

#[derive(Serialize)]
struct RepliesDto {
    kind: &'static str,
    choices: Vec<String>,
    when: Option<String>,
    to_do: bool,
    task: Option<String>,
    due_ms: Option<i64>,
    starts_ms: Option<i64>,
}

/// The scroll watch: `{on, minutes, apps, quiet_from, quiet_to}` (ADR-0157).
/// Off is `{on: false, minutes: 0, apps: [], ...}`. `quiet_from` and
/// `quiet_to` are local minutes after midnight - bedtime and waking, as the
/// core works them out from what the reader said or the nights - between
/// which the phone is never asked to say anything.
pub fn scroll_watch(
    session: &Session,
    utc_offset_minutes: i16,
    phone_json: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let hours = session.sleep_hours(&phone.nights, utc_offset_minutes);
    let watch = session.life().scroll_watch();
    encode(&ScrollDto {
        on: watch.is_some(),
        minutes: watch.map_or(0, |(m, _)| m),
        apps: watch.map_or_else(Vec::new, |(_, apps)| apps.to_vec()),
        quiet_from: hours.bed.rem_euclid(1440),
        quiet_to: hours.wake.rem_euclid(1440),
    })
}

#[derive(Serialize)]
struct ScrollDto {
    on: bool,
    minutes: u16,
    apps: Vec<String>,
    quiet_from: i64,
    quiet_to: i64,
}

#[cfg(test)]
mod tests {
    use super::super::life::life_op;
    use super::*;
    use brain_core::op::PendingOp;
    use serde_json::Value;

    // Wednesday 4 November 2026, 12:30 IST.
    const NOW: f64 = 1_793_775_600_000.0;

    fn record(session: &mut Session, n: usize, kind: &str, fields: &str, at_ms: f64) {
        let json = life_op(&format!("op-{n}"), at_ms, kind, fields).unwrap();
        session.record(serde_json::from_str::<PendingOp>(&json).unwrap()).unwrap();
    }

    #[test]
    fn a_class_is_ready_marked_by_its_go_ahead_and_gone_once_declined() {
        let mut session = Session::new();
        record(
            &mut session,
            0,
            "course",
            r#"{"course":"phy","name":"Physics","credits":3,"min_attendance":75,"slots":[{"day":"wed","start":540,"minutes":60}]}"#,
            NOW - 86_400_000.0,
        );
        let v: Value =
            serde_json::from_str(&ready_with(&session, NOW, 330, "{}").unwrap()).unwrap();
        assert_eq!(v[0]["kind"], "class");
        assert_eq!(v[0]["helper"], "Planner");
        assert_eq!(v[0]["go"], "I was there");
        assert_eq!(v[0]["course"], "phy");
        let key = v[0]["key"].as_str().unwrap().to_owned();

        let op = ready_op(&session, "op-9", NOW, 330, "{}", &key, true).unwrap();
        assert!(op.contains("class_marked") && op.contains("\"attended\":false"), "{op}");

        record(&mut session, 1, "offer_declined", &format!(r#"{{"offer":"{key}"}}"#), NOW);
        let after: Value =
            serde_json::from_str(&ready_with(&session, NOW, 330, "{}").unwrap()).unwrap();
        assert_eq!(after.as_array().map(Vec::len), Some(0));
    }

    #[test]
    fn a_job_and_replies_come_back_shaped_and_the_scroll_watch_is_a_consent() {
        let mut session = Session::new();
        let job: Value = serde_json::from_str(
            &job_with(
                &session,
                NOW,
                330,
                "{}",
                "email my professor that I'll miss class tomorrow",
            )
            .unwrap(),
        )
        .unwrap();
        assert_eq!(job["kind"], "draft");
        assert_eq!(job["channel"], "email");
        assert_eq!(job["to"], "Professor");
        assert_eq!(job["helper"], "Writer");
        assert!(job["steps"].as_array().unwrap().len() >= 3);
        assert_eq!(job_with(&session, NOW, 330, "{}", "what is due").unwrap(), "null");

        // The phone's own things (ADR-0186): each kind with the fields it has.
        let said = |text: &str| -> Value {
            serde_json::from_str(&job_with(&session, NOW, 330, "{}", text).unwrap()).unwrap()
        };
        let alarm = said("set an alarm for 6:30 am to go to the gym");
        assert_eq!(alarm["kind"], "alarm");
        assert_eq!((alarm["hour"].as_u64(), alarm["minute"].as_u64()), (Some(6), Some(30)));
        assert_eq!(alarm["label"], "Go to the gym");
        assert_eq!(alarm["helper"], "Keeper");
        let timer = said("set a timer for 25 minutes");
        assert_eq!(
            (timer["kind"].as_str(), timer["seconds"].as_u64()),
            (Some("timer"), Some(1500))
        );
        let way = said("navigate to Connaught Place");
        assert_eq!(
            (way["kind"].as_str(), way["place"].as_str()),
            (Some("directions"), Some("Connaught Place"))
        );
        let call = said("call Riya");
        assert_eq!((call["kind"].as_str(), call["who"].as_str()), (Some("call"), Some("Riya")));
        assert!(call["number"].is_null());
        assert_eq!(said("dial 98765 43210")["number"], "9876543210");

        let r: Value = serde_json::from_str(
            &replies_for("Free for coffee tomorrow at 4?", NOW, 330).unwrap(),
        )
        .unwrap();
        assert_eq!(r["kind"], "meeting");
        assert_eq!(r["choices"][0], "Tomorrow at 4 works for me.");
        let asked: Value = serde_json::from_str(
            &replies_for("Can you send me the notes by Friday?", NOW, 330).unwrap(),
        )
        .unwrap();
        assert_eq!(asked["task"], "Send the notes");
        assert!(asked["due_ms"].is_i64());

        let off: Value =
            serde_json::from_str(&scroll_watch(&session, 330, "{}").unwrap()).unwrap();
        assert_eq!(off["on"], false);
        assert_eq!(off["quiet_from"], 23 * 60, "the usual bedtime, with nothing said");
        assert_eq!(off["quiet_to"], 7 * 60);
        record(
            &mut session,
            0,
            "scroll_watch",
            r#"{"minutes":20,"apps":["Instagram","YouTube"]}"#,
            NOW,
        );
        let on: Value =
            serde_json::from_str(&scroll_watch(&session, 330, "{}").unwrap()).unwrap();
        assert_eq!(on["on"], true);
        assert_eq!(on["minutes"], 20);
        assert_eq!(on["apps"][1], "YouTube");
        record(&mut session, 1, "scroll_watch", r#"{"minutes":0,"apps":[]}"#, NOW + 1.0);
        let stopped: Value =
            serde_json::from_str(&scroll_watch(&session, 330, "{}").unwrap()).unwrap();
        assert_eq!(stopped["on"], false);
    }

    #[test]
    fn a_question_about_the_day_is_answered_from_the_log_and_others_are_not() {
        let mut session = Session::new();
        // Physics was this morning (Wednesday 9:00); Chemistry is tomorrow.
        record(
            &mut session,
            0,
            "course",
            r#"{"course":"phy","name":"Physics","credits":3,"min_attendance":75,"slots":[{"day":"wed","start":540,"minutes":60}]}"#,
            NOW - 30.0 * 86_400_000.0,
        );
        record(
            &mut session,
            1,
            "course",
            r#"{"course":"chem","name":"Chemistry","credits":3,"min_attendance":75,"slots":[{"day":"thu","start":600,"minutes":60}]}"#,
            NOW - 30.0 * 86_400_000.0,
        );
        for (n, attended) in [(2, true), (3, true), (4, true), (5, false)] {
            record(
                &mut session,
                n,
                "class_marked",
                &format!(r#"{{"course":"phy","attended":{attended}}}"#),
                NOW - (10.0 - n as f64) * 86_400_000.0,
            );
        }
        let ask = |text: &str| -> Value {
            serde_json::from_str(&about_with(&session, NOW, 330, "{}", text).unwrap()).unwrap()
        };

        let next_class = ask("When is my next class?");
        assert_eq!(next_class["topic"], "classes");
        assert_eq!(next_class["said"], "Your next class is Chemistry at 10:00 am tomorrow.");
        assert_eq!(next_class["door"], "courses");

        assert_eq!(
            ask("do I have class today")["said"],
            "One class today: Physics at 9:00 am."
        );

        let physics = ask("how many classes can I miss in physics?");
        assert_eq!(physics["topic"], "attendance");
        assert_eq!(
            physics["said"],
            "Physics: 3 of 4 attended. Right on the line: don't miss the next one."
        );

        let all = ask("how is my attendance");
        assert_eq!(all["lines"].as_array().map(Vec::len), Some(1), "only marked classes");

        assert_eq!(ask("what's on my list?")["said"], "Nothing in To do.");
        assert_eq!(ask("any deadlines?")["said"], "Nothing is due in the next seven days.");
        assert_eq!(ask("what's next?")["topic"], "next");
        assert_eq!(ask("am I free at 9 pm")["topic"], "free");

        // Not about the day: left for the list, the job and what was kept.
        for other in
            ["What did I keep about interviews?", "Remind me to call home at 7", "ratios"]
        {
            assert_eq!(about_with(&session, NOW, 330, "{}", other).unwrap(), "null", "{other}");
        }
    }

    #[test]
    fn a_commitment_being_weighed_is_answered_from_the_week_planned_twice() {
        let mut session = Session::new();
        // Wednesday 4 Nov 2026, 12:30 in India. Physics is on Tuesdays at
        // 10, with all four classes so far attended; the gym three times a
        // week in the evening.
        record(
            &mut session,
            0,
            "course",
            r#"{"course":"phy","name":"Physics","credits":3,"min_attendance":75,"slots":[{"day":"tue","start":600,"minutes":60}]}"#,
            NOW - 30.0 * 86_400_000.0,
        );
        for n in 1..=4 {
            record(
                &mut session,
                n,
                "class_marked",
                r#"{"course":"phy","attended":true}"#,
                NOW - (20.0 - n as f64) * 86_400_000.0,
            );
        }
        record(
            &mut session,
            5,
            "exercise_plan",
            r#"{"kind":"gym","per_week":3,"minutes":60,"from":1020,"until":1260,"hard":false}"#,
            NOW - 10.0 * 86_400_000.0,
        );
        let ask = |text: &str| -> Value {
            serde_json::from_str(&about_with(&session, NOW, 330, "{}", text).unwrap()).unwrap()
        };

        // Weekdays 9 to 5 for six weeks takes six Tuesdays of Physics, and
        // four of four attended can lose only one.
        let internship =
            ask("What if I take the internship, Mon-Fri 9 to 5, from 9 Nov until 18 Dec?");
        assert_eq!(internship["topic"], "what_if");
        assert_eq!(internship["door"], "week");
        assert_eq!(internship["said"], "Not as things are: Physics would fall under 75%.");
        assert_eq!(
            internship["lines"],
            serde_json::json!([
                "The internship: weekdays, 9:00 am to 5:00 pm, 9 Nov to 18 Dec.",
                "It clashes with Physics on Tuesdays: 6 classes over its dates, and Physics can miss only 1 to stay at 75%.",
                "Your study keeps its 3 h 30 min a week.",
                "Weekdays would leave 6 h 30 min free after study, down from 14 h 30 min.",
                "The gym keeps its 3 sessions."
            ])
        );

        // Seven to ten on weekdays covers the gym's evening window: the
        // week fits two sessions, at the weekend.
        let job = ask("what if I do the job weekdays 7am to 10pm");
        assert_eq!(job["said"], "Only for about 1 week: then Physics would fall under 75%.");
        assert_eq!(job["lines"][3], "Weekdays would leave 30 min free after study, down from 14 h 30 min: tight, before travel.");
        assert_eq!(job["lines"][4], "Only 2 of the gym's 3 sessions would fit that week.");

        // Coaching from six leaves the gym its hour from five.
        let coaching = ask("what if I join coaching mon wed fri 6 to 9");
        assert_eq!(coaching["said"], "It fits around everything you have planned.");
        assert_eq!(coaching["lines"][3], "The gym keeps its 3 sessions.");

        assert_eq!(
            ask("what if I take the internship")["said"],
            "Say how long the internship takes and it can be weighed against your week."
        );

        // Weighing writes nothing, and no other reader takes these words
        // first: not a job, not a deed.
        let before = session.log().iter().count();
        for text in [
            "What if I take the internship, Mon-Fri 9 to 5, from 9 Nov until 18 Dec?",
            "if I join coaching mon wed fri 6 to 9",
        ] {
            assert_eq!(deed_with(&session, "op-x", NOW, 330, text).unwrap(), "null", "{text}");
            assert_eq!(job_with(&session, NOW, 330, "{}", text).unwrap(), "null", "{text}");
        }
        assert_eq!(session.log().iter().count(), before);
        // Missing a class weighs no commitment.
        assert_ne!(ask("what if I miss Physics?")["topic"], "what_if");
        assert_eq!(ask("can I miss Physics?")["topic"], "attendance");
    }

    #[test]
    fn something_said_is_offered_and_changes_nothing_until_it_is_appended() {
        let mut session = Session::new();
        record(
            &mut session,
            0,
            "course",
            r#"{"course":"phy","name":"Physics","credits":3,"min_attendance":75,"slots":[{"day":"wed","start":540,"minutes":60}]}"#,
            NOW - 86_400_000.0,
        );
        record(
            &mut session,
            1,
            "skill",
            r#"{"skill":"gtr","name":"Guitar","target_hours":100,"per_week":3,"minutes":30,"dropped":false}"#,
            NOW - 86_400_000.0,
        );
        // Wednesday 12:30 IST, so "tomorrow at 6 pm" is Thursday evening.
        let set = super::super::tasks::task_set_op(
            "op-t",
            NOW - 3_600_000.0,
            "t-lab",
            "Lab report",
            -1.0,
            -1.0,
            0,
            "",
            "",
            "",
            "",
            "",
            -1.0,
            "",
        )
        .unwrap();
        session.record(serde_json::from_str::<PendingOp>(&set).unwrap()).unwrap();
        let before = session.op_count();
        let offer = |text: &str| -> Value {
            serde_json::from_str(&deed_with(&session, "op-d", NOW, 330, text).unwrap()).unwrap()
        };

        let there = offer("I attended Physics");
        assert_eq!(there["said"], "Mark Physics as attended today?");
        assert_eq!(there["go"], "I was there");
        let op = there["op"].as_str().unwrap().to_owned();
        assert!(op.contains("class_marked") && op.contains("\"attended\":true"), "{op}");

        assert_eq!(offer("bunked physics")["said"], "Mark Physics as missed today?");
        assert_eq!(offer("45min of guitar")["said"], "Log 45 min of Guitar?");
        // No length said: the skill's own session.
        assert_eq!(offer("practised guitar")["said"], "Log 30 min of Guitar?");
        // Time is practice; money is a spend (ADR-0168).
        assert_eq!(offer("spent 45 min on guitar")["said"], "Log 45 min of Guitar?");
        assert_eq!(offer("had 2 glasses of water")["said"], "Log 2 glasses of water?");
        assert_eq!(offer("skipped breakfast")["said"], "Log breakfast as skipped today?");
        let spend = offer("spent 120 on lunch");
        assert_eq!(spend["said"], "Log ₹120 on lunch?");
        assert_eq!(spend["go"], "Log it");
        let spend_op = spend["op"].as_str().unwrap();
        assert!(spend_op.contains("\"spent\"") && spend_op.contains("\"food\""), "{spend_op}");

        // A move: the task by its own title, and when, read from the words.
        let moved = offer("move the lab report to tomorrow at 6 pm");
        assert_eq!(moved["said"], "Move \u{201c}Lab report\u{201d} to tomorrow at 6:00 pm?");
        assert_eq!(moved["go"], "Move it");
        assert!(moved["op"].as_str().unwrap().contains("task_set"));
        // No time said: nowhere to move it to, so no offer.
        assert_eq!(deed_with(&session, "op-d", NOW, 330, "move lab report").unwrap(), "null");

        // Nothing the log holds by that name, a question, plain words.
        for other in
            ["I attended Biology", "gym done", "Can I miss Physics?", "done with it", "hello"]
        {
            assert_eq!(
                deed_with(&session, "op-d", NOW, 330, other).unwrap(),
                "null",
                "{other}"
            );
        }
        assert_eq!(session.op_count(), before, "offering writes nothing");

        // The tap: the op is appended, and the standing moves.
        session.record(serde_json::from_str::<PendingOp>(&op).unwrap()).unwrap();
        let told: Value = serde_json::from_str(
            &about_with(&session, NOW, 330, "{}", "how is my attendance in physics").unwrap(),
        )
        .unwrap();
        assert_eq!(
            told["said"],
            "Physics: 1 of 1 attended. Right on the line: don't miss the next one."
        );
    }

    #[test]
    fn work_hours_said_in_ask_are_offered_and_set_only_on_the_tap() {
        let mut session = Session::new();
        let before = session.op_count();
        let offer = |session: &Session, text: &str| -> Value {
            serde_json::from_str(&deed_with(session, "op-w", NOW, 330, text).unwrap()).unwrap()
        };

        let office = offer(&session, "I work 9 to 6");
        assert_eq!(office["said"], "Set your work hours to Mon to Fri, 9 to 6?");
        assert_eq!(office["go"], "Set work hours");
        let op = office["op"].as_str().unwrap().to_owned();
        assert!(op.contains("work_hours_set"), "{op}");
        assert_eq!(op.matches("\"day\"").count(), 5, "{op}");

        assert_eq!(
            offer(&session, "night shift 10 pm to 6 am")["said"],
            "Set your work hours to Mon to Fri, 10 pm to 6 am?"
        );
        assert_eq!(offer(&session, "no fixed hours")["said"], "No fixed work hours?");
        // Ask tries a rule and a job before a deed: neither takes these words.
        for said in ["I work 9 to 6", "night shift 10 pm to 6 am", "no fixed hours"] {
            assert_eq!(
                super::super::rules::rule_with("op-r", NOW, "r-1", said).unwrap(),
                "null",
                "{said}"
            );
            assert_eq!(job_with(&session, NOW, 330, "{}", said).unwrap(), "null", "{said}");
        }

        // Not a working week: nothing is offered as hours.
        for other in ["I work out at 6", "homework 9 to 6", "what are my work hours?"] {
            let said = deed_with(&session, "op-w", NOW, 330, other).unwrap();
            assert!(!said.contains("work_hours_set"), "{other}: {said}");
        }
        assert_eq!(session.op_count(), before, "offering writes nothing");

        // The tap writes it, and settings says it back the same way.
        session.record(serde_json::from_str::<PendingOp>(&op).unwrap()).unwrap();
        assert_eq!(session.op_count(), before + 1);
    }

    #[test]
    fn marks_are_told_with_what_the_rest_needs_and_the_sgpa_once_graded() {
        let mut session = Session::new();
        let course = |name: &str, id: &str, credits: u8, extra: &str| {
            format!(
                r#"{{"course":"{id}","name":"{name}","credits":{credits},"min_attendance":75,"slots":[{{"day":"wed","start":540,"minutes":60}}]{extra}}}"#
            )
        };
        let day = NOW - 86_400_000.0;
        record(&mut session, 0, "course", &course("Physics", "phy", 4, r#","target":80"#), day);
        record(&mut session, 1, "course", &course("Chemistry", "chem", 3, ""), day);
        let ask = |session: &Session, text: &str| -> Value {
            serde_json::from_str(&about_with(session, NOW, 330, "{}", text).unwrap()).unwrap()
        };

        assert_eq!(
            ask(&session, "how are my marks")["said"],
            "No marks recorded yet. Add a test's marks to a course and what the rest needs is \
             worked out."
        );
        record(
            &mut session,
            2,
            "mark",
            r#"{"course":"phy","label":"Midsem","got":30,"out_of":50,"weight":30}"#,
            day,
        );
        record(
            &mut session,
            3,
            "mark",
            r#"{"course":"chem","label":"Quiz 1","got":9,"out_of":10,"weight":10}"#,
            day,
        );

        let all = ask(&session, "how are my marks");
        assert_eq!(all["topic"], "marks");
        assert_eq!(all["door"], "courses");
        assert_eq!(
            all["said"],
            "Physics needs the most. 18.0% earned of 30% assessed. 80% needs 89% in the \
             remaining 70%."
        );
        assert_eq!(all["lines"][1], "Chemistry · 9.0% earned of 10% assessed so far.");
        assert_eq!(
            ask(&session, "what do I need in the end sem for physics")["said"],
            "Physics: 18.0% earned of 30% assessed. 80% needs 89% in the remaining 70%."
        );

        assert_eq!(
            ask(&session, "whats my sgpa")["said"],
            "No grade points yet. Add each course's grade point when results are out and the \
             SGPA is worked out."
        );
        record(&mut session, 4, "course", &course("Physics", "phy", 4, r#","points":9"#), NOW);
        record(
            &mut session,
            5,
            "course",
            &course("Chemistry", "chem", 3, r#","points":8"#),
            NOW,
        );
        assert_eq!(
            ask(&session, "what is my cgpa")["said"],
            "This semester's SGPA is 8.5, from 2 courses with a grade point."
        );
        // A grade point set again keeps the marks already recorded.
        assert!(ask(&session, "physics marks")["said"].as_str().unwrap().contains("18.0%"));
    }

    #[test]
    fn the_exam_is_told_in_days_left_and_what_holds_by_then() {
        let mut session = Session::new();
        let ask = |session: &Session, text: &str| -> Value {
            serde_json::from_str(&about_with(session, NOW, 330, "{}", text).unwrap()).unwrap()
        };
        let add = |session: &mut Session, json: String| {
            session.record(serde_json::from_str::<PendingOp>(&json).unwrap()).unwrap();
        };
        let day = 86_400_000.0;

        assert_eq!(
            ask(&session, "how many days to my exam")["said"],
            "No exam chosen yet. Choose one on Path and set when you sit it."
        );
        add(&mut session, super::super::exam_chosen_op("op-e", NOW - day, "gmat").unwrap());
        assert_eq!(
            ask(&session, "when is my gmat")["said"],
            "No date is set for the GMAT. Set when you sit it on Path and the days left are \
             counted."
        );

        add(
            &mut session,
            super::super::goal_set_op("op-g", NOW, "gmat", NOW + 42.0 * day).unwrap(),
        );
        let told = ask(&session, "how many days to my exam");
        assert_eq!(told["topic"], "exam");
        assert_eq!(told["door"], "path");
        // Nothing learned yet in this session: nothing held, nothing at risk.
        assert_eq!(
            told["said"],
            "The GMAT is in 42 days. Nothing is held yet: what you learn on Path counts toward it."
        );

        add(&mut session, super::super::goal_set_op("op-h", NOW, "gmat", NOW + day).unwrap());
        assert!(ask(&session, "exam")["said"]
            .as_str()
            .unwrap()
            .starts_with("The GMAT is tomorrow."));
        add(
            &mut session,
            super::super::goal_set_op("op-i", NOW, "gmat", NOW - 2.0 * day).unwrap(),
        );
        assert_eq!(
            ask(&session, "am I ready for the gmat")["said"],
            "The date set for the GMAT has passed. Set the next one on Path."
        );
    }

    #[test]
    fn who_is_waiting_on_a_reply_is_told_longest_waiting_first() {
        let mut session = Session::new();
        let ask = |session: &Session, text: &str| -> Value {
            serde_json::from_str(&about_with(session, NOW, 330, "{}", text).unwrap()).unwrap()
        };
        let reply = |session: &mut Session, id: &str, person: &str, wrote: f64| {
            let op = super::super::tasks::task_set_op(
                &format!("op-{id}"),
                wrote,
                id,
                "",
                -1.0,
                -1.0,
                0,
                "",
                "",
                "",
                person,
                "WhatsApp",
                wrote,
                "busy",
            )
            .unwrap();
            session.record(serde_json::from_str::<PendingOp>(&op).unwrap()).unwrap();
        };
        let hour = 3_600_000.0;

        assert_eq!(
            ask(&session, "who do I need to get back to")["said"],
            "Nobody is waiting on a reply from you."
        );
        reply(&mut session, "t-riya", "Riya", NOW - hour);
        let one = ask(&session, "anyone waiting on me");
        assert_eq!(one["topic"], "replies");
        assert_eq!(one["door"], "today");
        let said = one["said"].as_str().unwrap();
        assert!(
            said.starts_with("Riya is waiting on a reply. Wrote on WhatsApp at "),
            "{said}"
        );
        assert!(said.ends_with(", while you were busy."), "{said}");

        reply(&mut session, "t-aman", "Aman", NOW - 3.0 * hour);
        let two = ask(&session, "who do I owe a reply");
        assert_eq!(two["said"], "2 people are waiting on a reply. Aman has waited longest.");
        assert!(two["lines"][0].as_str().unwrap().starts_with("Aman · "));
        assert!(two["lines"][1].as_str().unwrap().starts_with("Riya · "));
        // Said as something to do, it is not a question about replies.
        assert_ne!(ask(&session, "get back to Aman tomorrow")["topic"], "replies");
    }

    #[test]
    fn what_came_of_a_call_reaches_the_intention_reading_and_nothing_before_it() {
        let session = Session::new();
        for (said, title) in [
            ("just had a call with Priya: deck by Friday", "Deck (Priya)"),
            (
                "meeting with the design team - share the mocks by Thursday",
                "Share the mocks (design team)",
            ),
            ("I agreed to send the numbers by Thursday", "Send the numbers"),
            ("promised to review Kabir's PR tomorrow", "Review Kabir's PR"),
        ] {
            // Ask's order: a rule, a job, a deed, the day; then the reading.
            assert_eq!(
                super::super::rules::rule_with("op-r", NOW, "r-1", said).unwrap(),
                "null",
                "{said}"
            );
            assert_eq!(job_with(&session, NOW, 330, "{}", said).unwrap(), "null", "{said}");
            assert_eq!(deed_with(&session, "op-d", NOW, 330, said).unwrap(), "null", "{said}");
            assert_eq!(about_with(&session, NOW, 330, "{}", said).unwrap(), "null", "{said}");
            let read: Value = serde_json::from_str(
                &super::super::intentions::intention_read(said, NOW, 330).unwrap(),
            )
            .unwrap();
            assert_eq!(read["title"], title, "{said}");
            assert_eq!(read["offered"], true, "{said}");
            assert_eq!(read["deadline"], said.contains(" by "), "{said}");
        }
    }

    #[test]
    fn focus_time_is_held_in_the_longest_free_stretch_of_work_around_meetings() {
        let mut session = Session::new();
        // NOW is Wednesday 12:30 in India. Work 9 to 6, Monday to Friday.
        let hours = life_op(
            "op-w",
            NOW - 86_400_000.0,
            "work_hours",
            r#"{"slots":[{"day":"mon","start":540,"end":1080},{"day":"tue","start":540,"end":1080},{"day":"wed","start":540,"end":1080},{"day":"thu","start":540,"end":1080},{"day":"fri","start":540,"end":1080}]}"#,
        )
        .unwrap();
        session.record(serde_json::from_str::<PendingOp>(&hours).unwrap()).unwrap();
        // The calendar's busy times count only with the reader's yes (rule 4).
        session
            .record(PendingOp::new(
                brain_core::ids::OpId::new("op-c"),
                brain_core::time::Timestamp::from_millis(1_000),
                brain_core::op::OpKind::SignalAllowed {
                    signal: brain_core::op::Signal::Calendar,
                    allowed: true,
                },
            ))
            .unwrap();
        // Local minutes past midnight today, as an instant.
        let local = |minute: f64| NOW + (minute - 750.0) * 60_000.0;
        // A meeting 2:00 to 3:00: the free stretches are 12:30-2:00 and 3:00-6:00.
        let phone =
            format!(r#"{{"busy":[{{"from_ms":{},"to_ms":{}}}]}}"#, local(840.0), local(900.0));
        let offer = |text: &str| -> Value {
            serde_json::from_str(
                &focus_with(&session, "op-f", "task-f", NOW, 330, &phone, text).unwrap(),
            )
            .unwrap()
        };

        let deck = offer("Focus on the deck for 2 hours");
        assert_eq!(deck["said"], "Hold 3:00 pm to 5:00 pm for the deck?");
        assert_eq!(deck["go"], "Hold it");
        let op: Value = serde_json::from_str(deck["op"].as_str().unwrap()).unwrap();
        let task = &op["kind"];
        assert_eq!(task["op"], "task_set");
        assert_eq!(task["task"], "task-f");
        assert_eq!(task["title"], "The deck");
        assert_eq!(task["minutes"], 120);
        assert_eq!(task["planned"].as_f64(), Some(local(900.0)));

        // No length said: the whole stretch, up to two hours.
        assert_eq!(
            offer("deep work: Q3 numbers")["said"],
            "Hold 3:00 pm to 5:00 pm for Q3 numbers?"
        );
        // Longer than any stretch: what fits, said plainly.
        assert_eq!(
            offer("block 4 hours for the report")["said"],
            "The longest free stretch left in your work hours today is 3 hours. Hold 3:00 pm to \
             6:00 pm for the report?"
        );
        // Not focus, or with its own time: left for Ask's other readings.
        for text in ["block Rahul on WhatsApp", "focus on the deck at 4 pm", "gym done"] {
            assert_eq!(
                focus_with(&session, "op-f", "task-f", NOW, 330, &phone, text).unwrap(),
                "null",
                "{text}"
            );
        }
        // Nothing read before it in Ask takes these words first.
        for text in [
            "Focus on the deck for 2 hours",
            "deep work: Q3 numbers",
            "block 4 hours for the report",
        ] {
            assert_eq!(job_with(&session, NOW, 330, &phone, text).unwrap(), "null", "{text}");
            assert_eq!(deed_with(&session, "op-d", NOW, 330, text).unwrap(), "null", "{text}");
            assert_eq!(
                super::super::rules::rule_with("op-r", NOW, "rule-r", text).unwrap(),
                "null",
                "{text}"
            );
        }
        // A task id is the surface's to mint.
        assert!(focus_with(&session, "op-f", " ", NOW, 330, &phone, "focus on it").is_err());
        assert_eq!(session.op_count(), 2, "offering writes nothing");
    }

    #[test]
    fn a_day_off_said_to_ask_clears_that_days_classes_and_work_hours() {
        let mut session = Session::new();
        // Wednesday 4 November, 11:30: Physics at 3, the gym at 7 (a weekly
        // slot), and work from 12 to 6.
        record(
            &mut session,
            0,
            "course",
            r#"{"course":"phy","name":"Physics","credits":3,"min_attendance":75,"slots":[{"day":"wed","start":900,"minutes":60}]}"#,
            NOW - 86_400_000.0,
        );
        record(
            &mut session,
            1,
            "work_hours",
            r#"{"slots":[{"day":"wed","start":720,"end":1080}]}"#,
            NOW - 86_400_000.0,
        );
        let day = |session: &Session| -> Value {
            serde_json::from_str(
                &super::super::signals::day_with(session, NOW, 330, "{}").unwrap(),
            )
            .unwrap()
        };
        let before = day(&session);
        assert!(before["blocks"].as_array().unwrap().iter().any(|b| b["kind"] == "class"));
        assert!(!before["work_hours"].as_array().unwrap().is_empty());

        let text = "holiday today";
        assert_eq!(
            super::super::rules::rule_with("op-r", NOW, "rule-r", text).unwrap(),
            "null",
            "one day, not a weekly rule"
        );
        assert_eq!(job_with(&session, NOW, 330, "{}", text).unwrap(), "null");
        assert_eq!(about_with(&session, NOW, 330, "{}", text).unwrap(), "null");
        let offer: Value =
            serde_json::from_str(&deed_with(&session, "op-x", NOW, 330, text).unwrap())
                .unwrap();
        assert_eq!(offer["said"], "Today off? No work, classes or study planned that day.");
        assert_eq!(offer["go"], "Take the day off");
        let monday: Value = serde_json::from_str(
            &deed_with(&session, "op-y", NOW, 330, "I'm on leave on Monday").unwrap(),
        )
        .unwrap();
        assert_eq!(
            monday["said"],
            "Monday 9 November off? No work, classes or study planned that day."
        );
        assert_eq!(session.op_count(), 2, "offering writes nothing");

        let op: PendingOp = serde_json::from_str(offer["op"].as_str().unwrap()).unwrap();
        session.record(op).unwrap();
        let after = day(&session);
        assert!(
            after["blocks"].as_array().unwrap().iter().all(|b| b["kind"] != "class"),
            "college is not on"
        );
        assert!(after["work_hours"].as_array().unwrap().is_empty(), "nor is work");
        // Said again, it is already off: nothing to offer.
        assert_eq!(deed_with(&session, "op-z", NOW, 330, text).unwrap(), "null");
        let told: Value = serde_json::from_str(
            &about_with(&session, NOW, 330, "{}", "do I have class today?").unwrap(),
        )
        .unwrap();
        assert!(told["said"].as_str().unwrap().starts_with("No class"), "{told}");
    }

    #[test]
    fn what_someone_owes_said_to_ask_is_kept_asked_about_on_its_day_and_listed() {
        let mut session = Session::new();
        let text = "Arjun owes me the deck by Friday";
        // Nothing read before the reminders in Ask takes these words.
        assert_eq!(job_with(&session, NOW, 330, "{}", text).unwrap(), "null");
        assert_eq!(
            focus_with(&session, "op-f", "task-f", NOW, 330, "{}", text).unwrap(),
            "null"
        );
        assert_eq!(deed_with(&session, "op-d", NOW, 330, text).unwrap(), "null");
        assert_eq!(about_with(&session, NOW, 330, "{}", text).unwrap(), "null");
        assert_eq!(
            super::super::rules::rule_with("op-r", NOW, "rule-r", text).unwrap(),
            "null"
        );
        let read: Value = serde_json::from_str(
            &super::super::intentions::intention_read(text, NOW, 330).unwrap(),
        )
        .unwrap();
        assert_eq!(read["title"], "Did Arjun send the deck?");
        assert_eq!(read["offered"], true, "a request on its own, with or without a day");
        assert_eq!(read["when"], "By Friday");
        let bare: Value = serde_json::from_str(
            &super::super::intentions::intention_read(
                "waiting on Priya for the numbers",
                NOW,
                330,
            )
            .unwrap(),
        )
        .unwrap();
        assert_eq!(bare["offered"], true);

        let op = super::super::intentions::intention_task_op("op-1", NOW, "task-1", text, 330)
            .unwrap();
        let op: PendingOp = serde_json::from_str(&op).unwrap();
        session.record(op).unwrap();
        let tasks: Value =
            serde_json::from_str(&super::super::tasks::tasks(&session).unwrap()).unwrap();
        let task = &tasks["open"][0];
        assert_eq!(task["title"], "Did Arjun send the deck?");
        assert_eq!(task["reply"]["person"], "Arjun");
        assert_eq!(task["reply"]["via"], "owed");
        assert!(task["reply"]["app"].is_null() && task["reply"]["wrote_ms"].is_null());

        // A surface rewriting the task sends its reply back, and the source
        // stays what it was.
        let again = super::super::tasks::task_set_op(
            "op-2",
            NOW + 1.0,
            "task-1",
            "Did Arjun send the deck?",
            task["due_ms"].as_f64().unwrap(),
            -1.0,
            0,
            "",
            "",
            "",
            "Arjun",
            "",
            -1.0,
            "owed",
        )
        .unwrap();
        session.record(serde_json::from_str::<PendingOp>(&again).unwrap()).unwrap();
        let tasks: Value =
            serde_json::from_str(&super::super::tasks::tasks(&session).unwrap()).unwrap();
        assert_eq!(tasks["open"][0]["reply"]["via"], "owed");
        assert!(
            super::super::tasks::task_set_op(
                "op-3", NOW, "task-1", "x", -1.0, -1.0, 0, "", "", "", "Arjun", "WhatsApp",
                -1.0, "owed",
            )
            .is_err(),
            "someone who owes the reader wrote nothing on an app"
        );

        let day: Value = serde_json::from_str(
            &super::super::signals::day_with(&session, NOW, 330, "{}").unwrap(),
        )
        .unwrap();
        assert!(
            day["blocks"].as_array().unwrap().iter().all(|b| b["task"] != "task-1"),
            "not placed as the reader's work"
        );
        let rings: Vec<&Value> = day["nudges"]
            .as_array()
            .unwrap()
            .iter()
            .filter(|n| n["task"] == "task-1")
            .collect();
        assert_eq!(rings.len(), 1, "once, on its day: {rings:?}");
        assert_eq!(rings[0]["title"], "Did Arjun send the deck?");

        let told: Value = serde_json::from_str(
            &about_with(&session, NOW, 330, "{}", "what am I waiting on?").unwrap(),
        )
        .unwrap();
        assert_eq!(told["topic"], "owed");
        assert_eq!(told["said"], "You're waiting on Arjun. Due Friday 6 November.");
    }

    #[test]
    fn a_course_exam_said_to_ask_spreads_revision_back_from_its_date() {
        let mut session = Session::new();
        record(
            &mut session,
            0,
            "course",
            r#"{"course":"phy","name":"Physics","credits":3,"min_attendance":75}"#,
            NOW - 86_400_000.0,
        );
        // Wednesday 4 November. The 20th is 16 days on, past the 14-day
        // window; the 14th is 10, inside it.
        let offer = |text: &str| -> Value {
            serde_json::from_str(&deed_with(&session, "op-x", NOW, 330, text).unwrap()).unwrap()
        };
        let later = offer("Physics exam on 20 Nov");
        assert_eq!(
            later["said"],
            "Physics exam on Friday 20 November? Revision starts on Friday 6 November."
        );
        assert_eq!(later["go"], "Set the date");
        let soon = offer("my physics end sem is on 14 nov");
        assert_eq!(
            soon["said"],
            "Physics exam on Saturday 14 November? Revision starts today."
        );
        // Nothing read before a deed in Ask takes these words.
        for text in ["Physics exam on 20 Nov", "my physics end sem is on 14 nov"] {
            assert_eq!(job_with(&session, NOW, 330, "{}", text).unwrap(), "null", "{text}");
            assert_eq!(
                focus_with(&session, "op-f", "task-f", NOW, 330, "{}", text).unwrap(),
                "null",
                "{text}"
            );
            assert_eq!(
                super::super::rules::rule_with("op-r", NOW, "rule-r", text).unwrap(),
                "null",
                "{text}"
            );
        }
        assert_eq!(session.op_count(), 1, "offering writes nothing");

        let op: PendingOp = serde_json::from_str(soon["op"].as_str().unwrap()).unwrap();
        session.record(op).unwrap();
        let day: Value = serde_json::from_str(
            &super::super::signals::day_with(&session, NOW, 330, "{}").unwrap(),
        )
        .unwrap();
        let revise = day["blocks"]
            .as_array()
            .unwrap()
            .iter()
            .find(|b| b["kind"] == "revise")
            .expect("revision on today");
        assert_eq!(revise["title"], "Revise Physics");
        assert_eq!(
            revise["why"],
            "10 days to the Physics exam. A little each day beats cramming."
        );

        let told: Value = serde_json::from_str(
            &about_with(&session, NOW, 330, "{}", "how many days to my exam?").unwrap(),
        )
        .unwrap();
        assert_eq!(told["said"], "The Physics exam is in 10 days, on Saturday 14 November.");

        let life: Value = serde_json::from_str(
            &super::super::life::life_with(&session, NOW, 330, "{}").unwrap(),
        )
        .unwrap();
        assert!(life["courses"][0]["exam_ms"].as_f64().is_some_and(|ms| ms > NOW));
    }

    #[test]
    fn what_the_phones_model_understood_is_offered_as_the_rules_offer_it() {
        let mut session = Session::new();
        record(
            &mut session,
            0,
            "course",
            r#"{"course":"phy","name":"Physics","credits":3,"min_attendance":75,"slots":[{"day":"wed","start":540,"minutes":60}]}"#,
            NOW - 86_400_000.0,
        );
        record(
            &mut session,
            1,
            "skill",
            r#"{"skill":"gtr","name":"Guitar","target_hours":100,"per_week":3,"minutes":30,"dropped":false}"#,
            NOW - 86_400_000.0,
        );
        let set = super::super::tasks::task_set_op(
            "op-t",
            NOW - 3_600_000.0,
            "t-lab",
            "Lab report for Chemistry",
            -1.0,
            -1.0,
            0,
            "",
            "",
            "",
            "",
            "",
            -1.0,
            "",
        )
        .unwrap();
        session.record(serde_json::from_str::<PendingOp>(&set).unwrap()).unwrap();
        let before = session.op_count();
        let call = |name: &str, args: &[(&str, &str)]| -> String {
            let args: Vec<String> =
                args.iter().map(|(k, v)| format!("{k}:<escape>{v}<escape>")).collect();
            format!("<start_function_call>call:{name}{{{}}}<end_function_call>", args.join(","))
        };
        // What the reader typed: every name below is in it.
        let said = "finally wrapped up that chem lab thing, missed physics, the lab report \
                    tomorrow at 6 pm, 40 min of guitar, spent 250 on lunch, physics attendance, \
                    call mom tomorrow at 6 pm, biology, groceries, gym, biryani";
        let understood = |output: &str| -> Value {
            serde_json::from_str(
                &understood_with(&session, "op-m", NOW, 330, "{}", said, output).unwrap(),
            )
            .unwrap()
        };

        // "finally wrapped up that chem lab thing": the model names it, the
        // core finds the task by its own title and offers the same change
        // the rules would.
        let done = understood(&call("task_done", &[("task", "chem lab")]));
        assert_eq!(done["read_as"], "done with chem lab");
        assert_eq!(
            done["deed"]["said"],
            "Mark \u{201c}Lab report for Chemistry\u{201d} as done?"
        );
        assert_eq!(done["deed"]["go"], "Mark done");
        assert!(done["deed"]["op"].as_str().unwrap().contains("task_done"));
        assert!(done["told"].is_null() && done["intention"].is_null());

        // "aaj physics nahi gaya"
        let missed = understood(&call("class_missed", &[("course", "physics")]));
        assert_eq!(missed["read_as"], "missed physics");
        assert_eq!(missed["deed"]["said"], "Mark Physics as missed today?");

        let moved = understood(&call(
            "task_move",
            &[("task", "lab report"), ("when", "tomorrow at 6 pm")],
        ));
        assert_eq!(
            moved["deed"]["said"],
            "Move \u{201c}Lab report for Chemistry\u{201d} to tomorrow at 6:00 pm?"
        );
        assert_eq!(
            understood(&call("practised", &[("skill", "guitar"), ("minutes", "40")]))["deed"]
                ["said"],
            "Log 40 min of Guitar?"
        );
        assert_eq!(
            understood(&call("spent", &[("amount", "250"), ("on", "lunch")]))["deed"]["said"],
            "Log \u{20b9}250 on lunch?"
        );

        let told =
            understood(&call("ask_day", &[("topic", "attendance"), ("subject", "physics")]));
        assert_eq!(told["told"]["topic"], "attendance");
        assert!(told["deed"].is_null());

        let reminder =
            understood(&call("remind", &[("what", "call mom"), ("when", "tomorrow at 6 pm")]));
        assert_eq!(reminder["intention"]["title"], "Call mom");
        assert_eq!(reminder["intention"]["marked"], true);

        // Named but not in the log, a model saying "none", a function it was
        // never taught, and text that is no call: nothing.
        for output in [
            call("class_missed", &[("course", "biology")]),
            call("task_done", &[("task", "groceries")]),
            call("gym_done", &[]),
            call("none", &[]),
            call("order_food", &[("dish", "biryani")]),
            "Sure! I marked it done.".to_owned(),
        ] {
            assert_eq!(
                understood_with(&session, "op-m", NOW, 330, "{}", said, &output).unwrap(),
                "null",
                "{output}"
            );
        }
        assert_eq!(session.op_count(), before, "understanding writes nothing");
    }
}
