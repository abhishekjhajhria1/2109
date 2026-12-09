//! Dates found in what the reader kept, and what can be done with one
//! (ADR-0111).
//!
//! The reading is `brain_core::dates`; this asks it once and shapes the
//! answer. Everything a surface needs to offer a date is here and worded:
//! when it begins and ends for a calendar, the sentence that goes in the
//! calendar entry, and the times it could be a reminder at. The surface
//! formats instants in the reader's own way and decides nothing.

use super::tasks::task_set_op;
use super::{at, encode, encode_op};
use brain_core::dates::{self, FoundDate};
use brain_core::ids::{BlockId, NoteId};
use brain_core::op::{OpKind, TaskSource};
use brain_core::projection::notes::Page;
use brain_core::session::Session;
use serde::Serialize;

/// Dates still ahead in the reader's notes, soonest first.
///
/// `note_id` empty is every note on the shelf - the notes sheet's *Coming
/// up* - and a note's id is that note alone, archived or not. `limit` zero is
/// all of them; `total` is how many there are either way.
pub fn found_dates(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    note_id: &str,
    limit: u32,
) -> Result<String, String> {
    let now = at(now_ms);
    let note = NoteId::new(note_id.trim());
    let only = (!note_id.trim().is_empty()).then_some(&note);
    let found = dates::coming(session.notes(), now, utc_offset_minutes, only);
    let total = found.len();
    let take = if limit == 0 { total } else { limit as usize };

    let open = session.tasks().open();
    encode(&FoundDatesDto {
        dates: found
            .into_iter()
            .take(take)
            .map(|(page, found)| {
                let reminded = open
                    .iter()
                    .filter(|task| {
                        task.source.as_ref().is_some_and(|source| match source {
                            TaskSource::Note { note, line } => {
                                *note == page.note && *line == found.line
                            }
                            TaskSource::Reply { .. } | TaskSource::Owed { .. } => false,
                        })
                    })
                    .find_map(|task| task.planned)
                    .map(|planned| planned.as_millis());
                date_dto(
                    &found,
                    now,
                    page.note.as_str(),
                    page.title.clone(),
                    about(page, &found),
                    reminded,
                )
            })
            .collect(),
        total,
    })
}

/// One found date, shaped for a surface: shared with the facts in a page the
/// reader hands over (ADR-0151), which has no note yet - `note` is empty
/// there.
pub(crate) fn date_dto(
    found: &FoundDate,
    now: brain_core::time::Now,
    note: &str,
    note_title: Option<String>,
    about: String,
    reminded: Option<i64>,
) -> FoundDateDto {
    let (begins, ends) = found.calendar();
    FoundDateDto {
        note: note.to_owned(),
        note_title,
        block: found.block.as_str().to_owned(),
        said: found.said.clone(),
        title: found.title.clone(),
        line: found.line.clone(),
        start_ms: found.start().as_millis(),
        due_ms: found.due().as_millis(),
        end_ms: ends.as_millis(),
        begins_ms: begins.as_millis(),
        days: u32::try_from(found.last_day - found.day + 1).unwrap_or(1),
        all_day: found.all_day(),
        deadline: found.deadline,
        place: found.place.clone(),
        about,
        remind: found
            .reminders(now)
            .into_iter()
            .map(|reminder| ReminderDto {
                label: reminder.label,
                at_ms: reminder.at.as_millis(),
            })
            .collect(),
        reminded_ms: reminded,
    }
}

/// What goes in a calendar entry's description: where the date was found.
fn about(page: &Page, found: &FoundDate) -> String {
    match page.title.as_deref().map(str::trim).filter(|title| !title.is_empty()) {
        Some(title) => format!("From your note \u{201c}{title}\u{201d}: {}", found.line),
        None => format!("From your notes: {}", found.line),
    }
}

/// What is coming, soonest first: found dates and timed tasks in one order
/// (`Session::coming_up`). `{items: [{kind: "date", note, block, said, title,
/// start_ms} | {kind: "task", task, title, start_ms}], total}`; `limit` zero
/// is all of them.
pub fn coming_up(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    limit: u32,
) -> Result<String, String> {
    use brain_core::session::Coming;
    let all = session.coming_up(at(now_ms), utc_offset_minutes);
    let total = all.len();
    let take = if limit == 0 { total } else { limit as usize };
    let items: Vec<ComingDto> = all
        .into_iter()
        .take(take)
        .map(|coming| match coming {
            Coming::Date(page, found) => ComingDto {
                kind: "date",
                note: Some(page.note.as_str().to_owned()),
                block: Some(found.block.as_str().to_owned()),
                said: Some(found.said.clone()),
                task: None,
                title: found.title.clone(),
                start_ms: found.start().as_millis(),
            },
            Coming::Task(task) => ComingDto {
                kind: "task",
                note: None,
                block: None,
                said: None,
                task: Some(task.task.as_str().to_owned()),
                title: task.title.clone(),
                start_ms: task.planned.or(task.due).map_or(0, |at| at.as_millis()),
            },
        })
        .collect();
    encode(&ComingUpDto { items, total })
}

#[derive(Serialize)]
struct ComingUpDto {
    items: Vec<ComingDto>,
    total: usize,
}

#[derive(Serialize)]
struct ComingDto {
    kind: &'static str,
    note: Option<String>,
    block: Option<String>,
    said: Option<String>,
    task: Option<String>,
    title: String,
    start_ms: i64,
}

/// Builds a `DateHidden` op: the reader said this date is not one to
/// offer, or took that back.
pub fn date_hidden_op(
    op_id: &str,
    at_ms: f64,
    note_id: &str,
    block_id: &str,
    said: &str,
    hidden: bool,
) -> Result<String, String> {
    if note_id.trim().is_empty() || block_id.trim().is_empty() || said.is_empty() {
        return Err("a hidden date is a note, a block and the words that said it".to_owned());
    }
    encode_op(
        op_id,
        at_ms,
        OpKind::DateHidden {
            note: NoteId::new(note_id),
            block: BlockId::new(block_id),
            said: said.to_owned(),
            hidden,
        },
    )
}

/// Builds the `TaskSet` that is a reminder of a date found in a note.
///
/// The core finds the date again from the note's words, so the surface sends
/// only which one and when to be reminded: the task's title is the date's,
/// it is due when the date begins (at the end of its day for a deadline), it
/// is planned at `remind_ms`, and its source is the note and the line, so the
/// task still says what it was about after the note is edited (ADR-0104).
#[allow(clippy::too_many_arguments)]
pub fn date_task_op(
    session: &Session,
    op_id: &str,
    at_ms: f64,
    task_id: &str,
    note_id: &str,
    block_id: &str,
    said: &str,
    remind_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let note = NoteId::new(note_id);
    let page =
        session.notes().page(&note).ok_or_else(|| format!("there is no note {note_id}"))?;
    let block = BlockId::new(block_id);
    let found = dates::find(page, utc_offset_minutes)
        .into_iter()
        .find(|found| found.block == block && found.said == said)
        .ok_or_else(|| format!("the note no longer says \u{201c}{said}\u{201d}"))?;
    if !remind_ms.is_finite() || remind_ms < 0.0 {
        return Err("a reminder needs a time".to_owned());
    }
    task_set_op(
        op_id,
        at_ms,
        task_id,
        &found.title,
        found.due().as_millis() as f64,
        remind_ms,
        0,
        "",
        note_id,
        &found.line,
        "",
        "",
        -1.0,
        "",
    )
}

#[derive(Serialize)]
struct FoundDatesDto {
    dates: Vec<FoundDateDto>,
    total: usize,
}

#[derive(Serialize)]
pub(crate) struct FoundDateDto {
    note: String,
    note_title: Option<String>,
    block: String,
    /// The words that said it: with `note` and `block`, what hiding it names.
    said: String,
    title: String,
    line: String,
    /// When it begins: the time said, or local midnight of its first day.
    start_ms: i64,
    /// What a task made from it is due by: the time said, or the last
    /// minute of its last day. A deadline's due, never `start_ms`, which is
    /// midnight at the start of the day for a date with no time.
    due_ms: i64,
    /// Where a calendar entry begins and ends.
    begins_ms: i64,
    end_ms: i64,
    /// How many days it spans: one, unless a span of days was said.
    days: u32,
    all_day: bool,
    deadline: bool,
    place: Option<String>,
    /// The calendar entry's description, worded.
    about: String,
    /// When it could be a reminder, latest first; only times still ahead.
    remind: Vec<ReminderDto>,
    /// When an open reminder made from it is planned, if one is.
    reminded_ms: Option<i64>,
}

#[derive(Serialize)]
struct ReminderDto {
    label: &'static str,
    at_ms: i64,
}

/// Your things (ADR-0159): what the reader kept, counted by kind, the dates
/// found across notes and kept pages that are still ahead, and the newest.
pub fn things(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let things = session.things(at(now_ms), utc_offset_minutes);
    encode(&ThingsDto {
        notes: things.notes,
        pictures: things.pictures,
        links: things.links,
        documents: things.documents,
        new: things.new,
        found: things
            .found
            .into_iter()
            .map(|f| FoundThingDto {
                title: f.title,
                said: f.said,
                from: f.from,
                start_ms: f.at.as_millis(),
                note: f.note.map(|n| n.as_str().to_owned()),
                capture: f.capture.map(|c| c.as_str().to_owned()),
            })
            .collect(),
        recent: things
            .recent
            .into_iter()
            .map(|r| RecentDto {
                title: r.title,
                kind: r.kind,
                at_ms: r.at.as_millis(),
                note: r.note.map(|n| n.as_str().to_owned()),
                capture: r.capture.map(|c| c.as_str().to_owned()),
            })
            .collect(),
    })
}

#[derive(Serialize)]
struct ThingsDto {
    notes: usize,
    pictures: usize,
    links: usize,
    documents: usize,
    new: usize,
    found: Vec<FoundThingDto>,
    recent: Vec<RecentDto>,
}

#[derive(Serialize)]
struct FoundThingDto {
    title: String,
    said: String,
    from: String,
    start_ms: i64,
    note: Option<String>,
    capture: Option<String>,
}

#[derive(Serialize)]
struct RecentDto {
    title: String,
    kind: &'static str,
    at_ms: i64,
    note: Option<String>,
    capture: Option<String>,
}
