//! Messages while the reader is busy, for a surface (ADR-0182).

use super::{at, encode, encode_op};
use brain_core::busy::{self, Caught};
use brain_core::op::{Act, OpKind};
use brain_core::session::Session;
use brain_core::time::Timestamp;
use serde::{Deserialize, Serialize};

/// Builds `ActingAllowed` for `busy_replies` or `send_sms`, refusing any
/// other word.
pub fn acting_allowed_op(
    op_id: &str,
    at_ms: f64,
    act: &str,
    allowed: bool,
) -> Result<String, String> {
    let act = match act {
        "busy_replies" => Act::BusyReplies,
        "send_sms" => Act::SendSms,
        other => return Err(format!("not an act: {other:?} (busy_replies or send_sms)")),
    };
    encode_op(op_id, at_ms, OpKind::ActingAllowed { act, allowed })
}

/// When the reader is busy from now, and the reply for each stretch:
/// `{windows: [{starts_ms, ends_ms, why, words}], open}`. `template` is the
/// reader's own sentence, `{until}` where the time goes; empty is the
/// default. Writes nothing.
pub fn busy_with(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
    template: &str,
) -> Result<String, String> {
    let phone = super::signals::phone_from(phone_json)?;
    let b = session.busy_replies(at(now_ms), utc_offset_minutes, &phone, template);
    encode(&BusyDto {
        windows: b
            .windows
            .into_iter()
            .map(|w| WindowDto {
                starts_ms: w.starts.as_millis(),
                ends_ms: w.ends.as_millis(),
                why: w.why.word(),
                words: w.words,
            })
            .collect(),
        open: b.open,
    })
}

/// What the reader is told about the messages the phone caught while they
/// were busy, or `null` for none: `{said, rows: [{who, app, said, at_ms,
/// kind, done, replies, task}]}`. `caught_json` is the phone's list, each
/// `{who, app, text, at_ms, replied, group}`. Writes nothing; nothing in it
/// is kept.
pub fn messages_with(
    now_ms: f64,
    utc_offset_minutes: i16,
    caught_json: &str,
) -> Result<String, String> {
    let raw: Vec<CaughtIn> = serde_json::from_str(caught_json)
        .map_err(|e| format!("not a list of caught messages: {e}"))?;
    let caught: Vec<Caught> = raw
        .into_iter()
        .filter(|c| !c.who.trim().is_empty() && !c.text.trim().is_empty())
        .map(|c| Caught {
            who: c.who.trim().chars().take(60).collect(),
            app: c.app.trim().chars().take(30).collect(),
            text: c.text.chars().take(1000).collect(),
            at: Timestamp::from_millis(c.at_ms),
            replied: c.replied,
            group: c.group,
        })
        .collect();
    let Some(d) = busy::digest(&caught, at(now_ms), utc_offset_minutes) else {
        return Ok("null".to_owned());
    };
    encode(&DigestDto {
        said: d.said,
        rows: d
            .rows
            .into_iter()
            .map(|r| RowDto {
                who: r.who,
                app: r.app,
                said: r.said,
                at_ms: r.at.as_millis(),
                kind: r.kind,
                done: r.done,
                replies: r.replies,
                task: r.task,
            })
            .collect(),
    })
}

/// A WhatsApp chat with `number`, `words` in its box, as a JSON string the
/// phone opens like any page, or `null` for a number too short to be one.
pub fn chat_link(number: &str, words: &str) -> Result<String, String> {
    encode(&busy::chat_link(number, words))
}

#[derive(Serialize)]
struct BusyDto {
    windows: Vec<WindowDto>,
    open: String,
}

#[derive(Serialize)]
struct WindowDto {
    starts_ms: i64,
    ends_ms: i64,
    why: &'static str,
    words: String,
}

#[derive(Deserialize)]
struct CaughtIn {
    who: String,
    #[serde(default)]
    app: String,
    text: String,
    at_ms: i64,
    #[serde(default)]
    replied: bool,
    #[serde(default)]
    group: bool,
}

#[derive(Serialize)]
struct DigestDto {
    said: String,
    rows: Vec<RowDto>,
}

#[derive(Serialize)]
struct RowDto {
    who: String,
    app: String,
    said: String,
    at_ms: i64,
    kind: &'static str,
    done: &'static str,
    replies: Vec<String>,
    task: Option<String>,
}

#[cfg(test)]
mod tests {
    use super::*;
    use brain_core::op::PendingOp;
    use serde_json::Value;

    // Wednesday 4 November 2026, 12:30 IST.
    const NOW: f64 = 1_793_775_600_000.0;

    #[test]
    fn a_class_on_now_is_a_busy_stretch_with_the_readers_words() {
        let mut session = Session::new();
        let course = super::super::life::life_op(
            "op-c",
            NOW - 86_400_000.0,
            "course",
            r#"{"course":"phy","name":"Physics","credits":3,"min_attendance":75,"slots":[{"day":"wed","start":720,"minutes":60}]}"#,
        )
        .unwrap();
        session.record(serde_json::from_str::<PendingOp>(&course).unwrap()).unwrap();
        let busy: Value = serde_json::from_str(
            &busy_with(&session, NOW, 330, "{}", "In a class till {until}").unwrap(),
        )
        .unwrap();
        let first = &busy["windows"][0];
        assert_eq!(first["why"], "class");
        assert_eq!(first["words"], "In a class till 1:00 pm");
        assert!(
            !first["words"].as_str().unwrap().contains("Physics"),
            "never the class's name"
        );
        assert_eq!(busy["open"], "Can't reply right now. I'll get back to you soon.");
    }

    #[test]
    fn caught_messages_become_a_digest_and_nothing_else() {
        let caught = format!(
            r#"[{{"who":"Riya","app":"WhatsApp","text":"Can you send me the lab report by Friday?","at_ms":{},"replied":true}}]"#,
            NOW as i64 - 600_000
        );
        let d: Value =
            serde_json::from_str(&messages_with(NOW, 330, &caught).unwrap()).unwrap();
        assert_eq!(
            d["said"],
            "1 person wrote while you were busy. Riya was told you'd reply later."
        );
        assert_eq!(d["rows"][0]["kind"], "request");
        assert_eq!(d["rows"][0]["done"], "replied");
        assert_eq!(messages_with(NOW, 330, "[]").unwrap(), "null");
        assert!(messages_with(NOW, 330, "nonsense").is_err());
    }

    #[test]
    fn only_two_acts_can_be_allowed() {
        assert!(acting_allowed_op("op-a", NOW, "busy_replies", true)
            .unwrap()
            .contains("acting_allowed"));
        assert!(acting_allowed_op("op-a", NOW, "send_sms", false).is_ok());
        assert!(acting_allowed_op("op-a", NOW, "order_food", true).is_err());
    }
}
