//! What the reader said they would do, read into a task (ADR-0116).
//!
//! The reading is `brain_core::intentions`; this asks it once and shapes the
//! answer. A surface sends the words or names the line, and gets back the task
//! already decided: its title, when it is due and when the phone should ring.
//! It formats instants in the reader's own way and decides nothing.

use super::tasks::task_set_repeating;
use super::{at, encode};
use brain_core::ids::{BlockId, NoteId};
use brain_core::intentions::{self, Intention, Standing};
use brain_core::session::Session;
use brain_core::time::{Now, Timestamp};
use serde::Serialize;

/// None, the C way: a negative instant (see `tasks.rs`).
const NONE_MS: f64 = -1.0;

/// Reads typed or spoken words as an intention, against `now_ms`.
///
/// Answers the JSON `null` when nothing is left once the marker and the time
/// are taken out - *remind me tomorrow* says when, and not what.
///
/// Words that say *reply to Aman* are someone to get back to (ADR-0194):
/// offered with or without a time, and the task made from them names them.
///
/// `offered` says whether the words ask for a task on their own (ADR-0191):
/// they opened with *remind me* or the like, or they say when and are not a
/// question (`ask::is_question`). *What did I note about ratios on Monday*
/// says when and asks something, with or without its question mark, so Ask
/// offers no task for it - read as it is typed or after Go alike.
pub fn intention_read(
    text: &str,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let now = at(now_ms);
    let read = intentions::read(text, now.instant(), utc_offset_minutes);
    encode(&read.map(|intention| {
        let timed = intention.due().is_some() || intention.planned(now).is_some();
        ReadDto {
            // Someone to get back to is offered with or without a time
            // (ADR-0194), and so is someone who owes the reader (ADR-0202):
            // *reply to Aman* and *Arjun owes me the deck* are requests on
            // their own - unless asked, as a time is.
            offered: intention.marked
                || ((intention.reply_to.is_some() || intention.owed_by.is_some() || timed)
                    && !brain_core::ask::is_question(text)),
            read: IntentionDto::of(&intention, now),
        }
    }))
}

/// A reading of typed words: the intention, and whether it is offered.
#[derive(Serialize)]
struct ReadDto {
    #[serde(flatten)]
    read: IntentionDto,
    offered: bool,
}

/// Builds the `TaskSet` that typed or spoken words ask for: the core's title,
/// due and planned time. An error for words that are not an intention.
pub fn intention_task_op(
    op_id: &str,
    at_ms: f64,
    task_id: &str,
    text: &str,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let now = at(at_ms);
    let intention = intentions::read(text, now.instant(), utc_offset_minutes)
        .ok_or_else(|| format!("\u{201c}{}\u{201d} says when, and not what", text.trim()))?;
    task_set_repeating(
        op_id,
        at_ms,
        task_id,
        &intention.title,
        millis(intention.due()),
        millis(intention.reminder(now)),
        0,
        "",
        "",
        "",
        intention.reply_to.as_deref().or(intention.owed_by.as_deref()).unwrap_or(""),
        "",
        -1.0,
        if intention.owed_by.is_some() { super::tasks::OWED } else { "" },
        intention.repeat.clone(),
    )
}

/// The intentions in the reader's notes (ADR-0116).
///
/// `note_id` empty is the task list's *In your notes*: what is offered, from
/// notes on the shelf, written lately, newest first. A note's id is every one
/// in that note, each saying whether it is on the list. `limit` zero is all;
/// `total` is how many there are either way.
pub fn note_intentions(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    note_id: &str,
    limit: u32,
) -> Result<String, String> {
    let now = at(now_ms);
    let note = NoteId::new(note_id.trim());
    let only = (!note_id.trim().is_empty()).then_some(&note);
    let found =
        intentions::in_notes(session.notes(), session.tasks(), now, utc_offset_minutes, only);
    let total = found.len();
    let take = if limit == 0 { total } else { limit as usize };
    encode(&NoteIntentionsDto {
        intentions: found
            .into_iter()
            .take(take)
            .map(|(page, found, standing)| NoteIntentionDto {
                note: page.note.as_str().to_owned(),
                note_title: page.title.clone(),
                block: found.block.as_str().to_owned(),
                line: found.line.clone(),
                boxed: found.boxed,
                task: match standing {
                    Standing::Offered => None,
                    Standing::OnList(task) => Some(task.as_str().to_owned()),
                },
                read: IntentionDto::of(&found.intention, now),
            })
            .collect(),
        total,
    })
}

/// Builds the `TaskSet` for one intention found in a note: the core finds the
/// line again from the note's words, so the surface sends only which one. Its
/// source is the note and the line, so the task still says what it was about
/// after the note is edited (ADR-0104).
#[allow(clippy::too_many_arguments)]
pub fn note_intention_task_op(
    session: &Session,
    op_id: &str,
    at_ms: f64,
    task_id: &str,
    note_id: &str,
    block_id: &str,
    line: &str,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let now = at(at_ms);
    let note = NoteId::new(note_id);
    let page =
        session.notes().page(&note).ok_or_else(|| format!("there is no note {note_id}"))?;
    let block = BlockId::new(block_id);
    let found = intentions::in_page(page, utc_offset_minutes)
        .into_iter()
        .find(|found| found.block == block && found.line == line)
        .ok_or_else(|| format!("the note no longer says \u{201c}{line}\u{201d}"))?;
    task_set_repeating(
        op_id,
        at_ms,
        task_id,
        &found.intention.title,
        millis(found.intention.due()),
        millis(found.intention.reminder(now)),
        0,
        "",
        note_id,
        &found.line,
        "",
        "",
        -1.0,
        "",
        found.intention.repeat.clone(),
    )
}

fn millis(instant: Option<Timestamp>) -> f64 {
    instant.map_or(NONE_MS, |at| at.as_millis() as f64)
}

#[derive(Serialize)]
pub(crate) struct IntentionDto {
    /// What it is: the task's title.
    title: String,
    /// The words that said when, as written.
    said: Option<String>,
    /// When it is due, if it is.
    due_ms: Option<i64>,
    /// When the phone will ring, if that is still ahead.
    planned_ms: Option<i64>,
    /// Whether no time was said, only a day.
    all_day: bool,
    deadline: bool,
    /// Whether it opened with *remind me*, *remember to* and the like.
    marked: bool,
    /// When it is, said under the title in Ask's reading (ADR-0191):
    /// `Today, 6:00 pm`, `By Friday`. Null when no day or time was said.
    /// Not `line`: a note's row flattens this beside its own `line`.
    when: Option<String>,
    /// The one button that keeps it: `Add to To do`.
    go: &'static str,
}

impl IntentionDto {
    pub(crate) fn of(intention: &Intention, now: Now) -> Self {
        Self {
            title: intention.title.clone(),
            said: intention.said.clone(),
            due_ms: intention.due().map(Timestamp::as_millis),
            planned_ms: intention.planned(now).map(Timestamp::as_millis),
            all_day: intention.day.is_some() && intention.minutes.is_none(),
            deadline: intention.deadline,
            marked: intention.marked,
            when: intention.when_said(now),
            go: "Add to To do",
        }
    }
}

#[derive(Serialize)]
struct NoteIntentionsDto {
    intentions: Vec<NoteIntentionDto>,
    total: usize,
}

#[derive(Serialize)]
struct NoteIntentionDto {
    note: String,
    note_title: Option<String>,
    block: String,
    /// The line: with `note` and `block`, what making it a task names.
    line: String,
    /// Whether it is an open box.
    boxed: bool,
    /// The task made from it, when it is on the list.
    task: Option<String>,
    /// The intention it says.
    #[serde(flatten)]
    read: IntentionDto,
}

#[cfg(test)]
mod tests {
    use super::intention_read;
    use serde_json::Value;

    /// Wednesday 10:00, UTC.
    const NOW: f64 = 20.0 * 86_400_000.0 + 10.0 * 3_600_000.0;

    fn offered(text: &str) -> Option<bool> {
        let read: Value =
            serde_json::from_str(&intention_read(text, NOW, 0).expect("read")).expect("json");
        read.get("offered").and_then(Value::as_bool)
    }

    #[test]
    fn a_question_that_says_when_is_not_offered_as_a_task_with_or_without_its_mark() {
        assert_eq!(offered("remind me to call Asha at 6"), Some(true), "asked for");
        assert_eq!(offered("call Asha at 6"), Some(true), "says when");
        assert_eq!(offered("what did I write about ratios on monday"), Some(false));
        assert_eq!(offered("what did I write about ratios on monday?"), Some(false));
        assert_eq!(offered("remind me what is due on friday"), Some(true), "asked for, still");
    }

    #[test]
    fn someone_to_get_back_to_is_offered_without_a_time_and_named_by_the_task() {
        assert_eq!(offered("reply to Aman"), Some(true), "a request on its own");
        assert_eq!(offered("buy milk"), Some(false), "a thought, not a request");
        for asked in ["reply to Aman?", "did I reply to Aman", "should I respond to Riya"] {
            assert_ne!(offered(asked), Some(true), "a question, not a request: {asked:?}");
        }
        let op = super::intention_task_op("o", NOW, "t", "get back to mom tonight", 0)
            .expect("built");
        let set: Value = serde_json::from_str(&op).expect("json");
        let kind = &set["kind"];
        assert_eq!(kind["op"], "task_set", "{set}");
        assert_eq!(kind["title"], "Get back to Mom");
        assert_eq!(kind["source"]["from"], "reply");
        assert_eq!(kind["source"]["person"], "Mom");
        assert_eq!(kind["source"]["via"], "said");
        assert!(kind["planned"].is_number(), "tonight is the time chosen: {kind}");
    }

    #[test]
    fn rent_said_once_is_one_task_that_says_how_it_comes_round_and_moves_on_a_tick() {
        use brain_core::session::Session;
        let mut session = Session::new();
        let op =
            super::intention_task_op("op-1", NOW, "rent", "Pay rent on the 1st every month", 0)
                .expect("built");
        assert!(op.contains("\"repeat\""), "the op carries the rule: {op}");
        session.record(serde_json::from_str(&op).expect("pending")).expect("recorded");
        let tasks: Value =
            serde_json::from_str(&crate::tasks::tasks(&session).expect("tasks")).expect("json");
        let rent = &tasks["open"][0];
        assert_eq!(rent["title"], "Pay rent");
        assert_eq!(rent["repeats"], "Every month on the 1st");
        let first = rent["due_ms"].as_i64().expect("due");
        let tick = crate::tasks::task_done_op("op-2", NOW + 1.0, "rent", true).expect("tick");
        session.record(serde_json::from_str(&tick).expect("pending")).expect("recorded");
        let tasks: Value =
            serde_json::from_str(&crate::tasks::tasks(&session).expect("tasks")).expect("json");
        let next = tasks["open"][0]["due_ms"].as_i64().expect("still on the list");
        assert!(next - first >= 28 * 86_400_000, "a month on, not off the list");
    }
}
