//! What a notification holds for the reader's day (ADR-0212).
//!
//! The reading is `brain_core::catch`; this asks the session once and
//! shapes the answer. A surface sends the notification's app, title, text
//! and when it was posted, and gets back what was caught - or `null` - with
//! every word already chosen. It decides nothing, and nothing here writes:
//! the reader's tap on the offer writes the op that already exists for it.

use super::{at, encode};
use brain_core::catch::{Catch, Kind, Notification};
use brain_core::session::Session;
use brain_core::time::Timestamp;
use serde::Serialize;

/// What one notification holds, or the JSON `null`.
///
/// `kind` is `date`, `change` or `ask`; `change` says which (`cancelled`,
/// `moved`, `postponed`, `holiday`). `offer` is `add` (make a task: `title`,
/// `due_ms`, `planned_ms`), `move` (the `task` or the `course`'s class to the
/// new time) or `clear` (the class at `class_ms`, or the day). `said` is the
/// one line to show, the offer's question included.
pub fn caught(
    session: &Session,
    app: &str,
    title: &str,
    text: &str,
    at_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let notification = Notification { app, title, text, at: at(at_ms).instant() };
    encode(
        &session.caught(&notification, utc_offset_minutes).map(|c| CatchDto::of(session, &c)),
    )
}

#[derive(Serialize)]
struct CatchDto {
    kind: &'static str,
    change: Option<&'static str>,
    from: String,
    words: String,
    when: Option<String>,
    deadline: bool,
    due_ms: Option<i64>,
    planned_ms: Option<i64>,
    course: Option<String>,
    course_name: Option<String>,
    class_ms: Option<i64>,
    task: Option<String>,
    title: String,
    offer: &'static str,
    /// The offer as asked: `Add it?`.
    asked: &'static str,
    said: String,
}

impl CatchDto {
    fn of(session: &Session, c: &Catch) -> Self {
        Self {
            kind: match c.kind {
                Kind::Date => "date",
                Kind::Change(_) => "change",
                Kind::Ask => "ask",
            },
            change: match c.kind {
                Kind::Change(change) => Some(change.word()),
                _ => None,
            },
            from: c.from.clone(),
            words: c.words.clone(),
            when: c.when.clone(),
            deadline: c.deadline,
            due_ms: c.due().map(Timestamp::as_millis),
            planned_ms: c.planned().map(Timestamp::as_millis),
            course: c.course.as_ref().map(|id| id.as_str().to_owned()),
            course_name: c
                .course
                .as_ref()
                .and_then(|id| session.life().course(id))
                .map(|course| course.name.clone()),
            class_ms: c.class_at.map(Timestamp::as_millis),
            task: c.task.as_ref().map(|id| id.as_str().to_owned()),
            title: c.title.clone(),
            offer: c.offer.word(),
            asked: c.offer.asked(),
            said: c.said.clone(),
        }
    }
}
