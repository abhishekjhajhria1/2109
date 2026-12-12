//! What the reader means to do, the day the core plans, and the words they
//! want found (ADR-0103, ADR-0104).
//!
//! Op builders that take primitives, and queries that ask `Session` once and
//! shape the answer. The plan's rules are all in `brain_core::day`; nothing
//! here decides what goes in a day.
//!
//! # Optional numbers, the C way
//!
//! A task's dates and estimate are optional, and both boundaries must take the
//! same primitives (I-9) - C has no `Option<f64>`. So: **a negative or
//! non-finite instant is none, zero minutes is none, and an empty string is
//! none.** No real deadline falls before 1970.

use super::{at, encode, encode_op, id_of, nights_from};
use brain_core::day::{Block, BlockKind, Plan};
use brain_core::design::fill_of;
use brain_core::ids::{ConceptId, NoteId, TaskId};
use brain_core::keywords::{self, Hit, LONGEST_WORD, MOST_WORDS};
use brain_core::op::{NudgeKind, OpKind, Repeat, ReplyVia, TaskSource};
use brain_core::projection::tasks::LONGEST_TITLE;
use brain_core::projection::Task;
use brain_core::session::Session;
use brain_core::time::{Now, Timestamp};
use serde::Serialize;

/// The longest a task's estimate may be: a day.
pub const MOST_MINUTES: u32 = 24 * 60;

/// How much of a line a "come back to" title quotes.
const QUOTED: usize = 100;

/// The longest name of someone to get back to (ADR-0194).
pub const LONGEST_PERSON: usize = 80;

/// The `via` that makes a task's person someone who owes the reader
/// (ADR-0202) rather than someone to get back to.
pub const OWED: &str = "owed";

/// At most this many done tasks are listed, most recent first. **No count of
/// them is given anywhere** - a tally of things done is a score (ADR-0103
/// section 5) - and a year of them is not a list anybody reads.
pub const DONE_SHOWN: usize = 20;

/// Builds a `TaskSet` op: the whole task, superseding the last for its id.
///
/// `task` is minted by the surface. Optional fields follow this module's rule
/// (negative instant, zero minutes, empty string: none). A source is a note
/// **and** the line from it, or neither.
///
/// **An empty title with a line** is a line to come back to (ADR-0104), and
/// the title is composed here - *Come back to: "…the line…"* - so the phone
/// and the browser word it alike and neither cuts a quotation itself.
///
/// **A person** is someone to get back to (ADR-0194): `app` and `wrote_ms`
/// when Saekhi saw their message, and `via` - `busy`, `told`, `shared` or
/// `said`, empty for `said`. An empty title with a person is worded here,
/// *Get back to Aman*. A task comes from a note or a person, never both, and
/// every surface that rewrites a task sends its source back.
#[allow(clippy::too_many_arguments)]
pub fn task_set_op(
    op_id: &str,
    at_ms: f64,
    task: &str,
    title: &str,
    due_ms: f64,
    planned_ms: f64,
    minutes: u32,
    concept: &str,
    note: &str,
    line: &str,
    person: &str,
    app: &str,
    wrote_ms: f64,
    via: &str,
) -> Result<String, String> {
    task_set_repeating(
        op_id, at_ms, task, title, due_ms, planned_ms, minutes, concept, note, line, person,
        app, wrote_ms, via, None,
    )
}

/// [`task_set_op`] with a repeat (ADR-0211). Only the core's own reading of
/// words makes one, so no surface hand-writes a rule: `intention_task_op`
/// passes what it read. `None` keeps whatever repeat the task had.
#[allow(clippy::too_many_arguments)]
pub(crate) fn task_set_repeating(
    op_id: &str,
    at_ms: f64,
    task: &str,
    title: &str,
    due_ms: f64,
    planned_ms: f64,
    minutes: u32,
    concept: &str,
    note: &str,
    line: &str,
    person: &str,
    app: &str,
    wrote_ms: f64,
    via: &str,
    repeat: Option<Repeat>,
) -> Result<String, String> {
    if task.trim().is_empty() {
        return Err("a task needs an id".to_owned());
    }
    if minutes > MOST_MINUTES {
        return Err(format!("{minutes} minutes is longer than a day; split it into tasks"));
    }
    let line = line.split_whitespace().collect::<Vec<_>>().join(" ");
    let person = person.split_whitespace().collect::<Vec<_>>().join(" ");
    let app = app.split_whitespace().collect::<Vec<_>>().join(" ");
    let wrote = instant(wrote_ms);
    if person.is_empty() && (!app.is_empty() || wrote.is_some() || !via.trim().is_empty()) {
        return Err("an app, a time they wrote or a via needs a person".to_owned());
    }
    if person.chars().count() > LONGEST_PERSON {
        return Err(format!("a name is at most {LONGEST_PERSON} characters"));
    }
    let source = match (note.trim().is_empty(), line.is_empty(), person.is_empty()) {
        (true, true, true) => None,
        (false, false, true) => {
            Some(TaskSource::Note { note: NoteId::new(note), line: line.clone() })
        }
        // Someone who owes the reader (ADR-0202) rides on the same fields,
        // so every surface that sends a task's `reply` back sends it whole.
        (true, true, false) if via.trim() == OWED => {
            if !app.is_empty() || wrote.is_some() {
                return Err(
                    "someone who owes the reader has no app or time they wrote".to_owned()
                );
            }
            Some(TaskSource::Owed { person: person.clone() })
        }
        (true, true, false) => Some(TaskSource::Reply {
            person: person.clone(),
            app: (!app.is_empty()).then(|| app.clone()),
            wrote,
            via: if via.trim().is_empty() {
                ReplyVia::Said
            } else {
                ReplyVia::of(via.trim())
                    .ok_or_else(|| format!("{via:?} is not busy, told, shared, said or owed"))?
            },
        }),
        (_, _, false) => {
            return Err("a task comes from a note or a person, never both".to_owned())
        }
        _ => {
            return Err("a task's source is a note and the line from it, or neither".to_owned())
        }
    };

    let title = title.split_whitespace().collect::<Vec<_>>().join(" ");
    let title = if title.is_empty() && !line.is_empty() {
        come_back_to(&line)
    } else if title.is_empty() && !person.is_empty() {
        brain_core::get_back::title(&[person.as_str()])
    } else {
        title
    };
    if title.is_empty() {
        return Err("a task needs words: what is it?".to_owned());
    }
    if title.chars().count() > LONGEST_TITLE {
        return Err(format!(
            "a task is a line, and this is {} characters; at most {LONGEST_TITLE}",
            title.chars().count()
        ));
    }

    encode_op(
        op_id,
        at_ms,
        OpKind::TaskSet {
            task: TaskId::new(task),
            title,
            due: instant(due_ms),
            planned: instant(planned_ms),
            minutes: (minutes > 0).then(|| u16::try_from(minutes).unwrap_or(u16::MAX)),
            concept: (!concept.trim().is_empty()).then(|| ConceptId::new(concept.trim())),
            source,
            repeat,
        },
    )
}

/// Builds the op marking a task done, or not done after all.
pub fn task_done_op(op_id: &str, at_ms: f64, task: &str, done: bool) -> Result<String, String> {
    if task.trim().is_empty() {
        return Err("a task needs an id".to_owned());
    }
    encode_op(
        op_id,
        at_ms,
        OpKind::TaskDone { task: TaskId::new(task), done, occurrence: None },
    )
}

/// Builds the op taking a task off the list. Its history stays.
pub fn task_dropped_op(op_id: &str, at_ms: f64, task: &str) -> Result<String, String> {
    if task.trim().is_empty() {
        return Err("a task needs an id".to_owned());
    }
    encode_op(op_id, at_ms, OpKind::TaskDropped { task: TaskId::new(task) })
}

/// Builds the op setting the words to listen for: the whole list, as a JSON
/// array of strings, superseding the last. An empty array clears them.
///
/// **Refused, not trimmed, when the reader asked for more than the core
/// keeps** - a word silently dropped is a word they think is being listened
/// for. Blanks and repeats are tidied away, because nobody meant those.
pub fn keywords_set_op(op_id: &str, at_ms: f64, words_json: &str) -> Result<String, String> {
    let typed: Vec<String> =
        serde_json::from_str(words_json).map_err(|e| format!("words: {e}"))?;
    if let Some(long) = typed.iter().find(|word| word.trim().chars().count() > LONGEST_WORD) {
        return Err(format!(
            "{:?} is longer than {LONGEST_WORD} characters; a word to listen for is a word or a short phrase",
            long.trim()
        ));
    }
    let words = keywords::clean(&typed);
    let wanted = typed.iter().filter(|word| !word.trim().is_empty()).count();
    if words.len() == MOST_WORDS && wanted > MOST_WORDS {
        return Err(format!(
            "at most {MOST_WORDS} words; a longer list is a search, not a watch"
        ));
    }
    encode_op(op_id, at_ms, OpKind::KeywordsSet { words })
}

/// Every task: what is open, soonest first, and the most recent done.
pub fn tasks(session: &Session) -> Result<String, String> {
    let tasks = session.tasks();
    let dto = |task: &Task| task_dto(session, task);
    encode(&TasksDto {
        open: tasks.open().into_iter().map(dto).collect(),
        done: tasks.done().into_iter().take(DONE_SHOWN).map(dto).collect(),
    })
}

/// The rest of today, planned (ADR-0103).
///
/// `nights_json` is what `rested` takes, and `screen_minutes` is today's
/// screen time - **both read and not kept**, and the screen time ignored by
/// the core unless the reader allowed watching. A negative `screen_minutes`
/// is none.
pub fn day(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    nights_json: &str,
    screen_minutes: i32,
) -> Result<String, String> {
    let nights = nights_from(nights_json)?;
    let screen = u32::try_from(screen_minutes).ok();
    let plan = session.day(at(now_ms), utc_offset_minutes, &nights, screen);
    encode(&day_dto(&plan, at(now_ms)))
}

/// Brings a task that could wait back into today (ADR-0169): the task's
/// own `TaskSet`, everything carried over and `planned` at `back_ms` - the
/// `back_ms` the day's `can_wait` gave. Returned unwritten for the surface
/// to append on the tap; `null` when the task is not open or the time has
/// passed.
pub fn bring_back(
    session: &Session,
    op_id: &str,
    now_ms: f64,
    task: &str,
    back_ms: f64,
) -> Result<String, String> {
    if !back_ms.is_finite() {
        return Err("back_ms is not a time".to_owned());
    }
    let back = brain_core::time::Timestamp::from_millis(back_ms as i64);
    match session.bring_back(&TaskId::new(task), back, at(now_ms)) {
        Some(kind) => encode_op(op_id, now_ms, kind),
        None => Ok("null".to_owned()),
    }
}

/// A planned day, encoded as [`day`] answers it, read at `now`.
pub(crate) fn encode_day(plan: &Plan, now: Now) -> Result<String, String> {
    encode(&day_dto(plan, now))
}

/// The words to listen for, as the reader wrote them.
pub fn keywords(session: &Session) -> Result<String, String> {
    encode(&session.shape().keywords())
}

/// The lines of `text` that hold the reader's words - a transcript, before or
/// after it is kept. The text is read, never kept.
pub fn keyword_hits(session: &Session, text: &str) -> Result<String, String> {
    encode(&session.keyword_hits(text).iter().map(hit_dto).collect::<Vec<_>>())
}

/// The same, across every kept note, most recently edited first.
pub fn keywords_in_notes(session: &Session) -> Result<String, String> {
    let notes = session.notes();
    encode(
        &session
            .keywords_in_notes()
            .into_iter()
            .map(|(note, hits)| NoteHitsDto {
                title: notes.page(&note).and_then(|page| page.title.clone()),
                note: note.as_str().to_owned(),
                hits: hits.iter().map(hit_dto).collect(),
            })
            .collect::<Vec<_>>(),
    )
}

fn come_back_to(line: &str) -> String {
    let quoted: String = if line.chars().count() > QUOTED {
        let cut: String = line.chars().take(QUOTED).collect();
        // At a word, so the quotation does not end mid-syllable.
        let cut = cut.rsplit_once(' ').map_or(cut.as_str(), |(head, _)| head).to_owned();
        format!("{}…", cut.trim_end_matches([',', ';', ':', '.', ' ']))
    } else {
        line.to_owned()
    };
    format!("Come back to: \u{201c}{quoted}\u{201d}")
}

fn instant(ms: f64) -> Option<Timestamp> {
    (ms.is_finite() && ms >= 0.0).then(|| Timestamp::from_millis(ms as i64))
}

fn task_dto(session: &Session, task: &Task) -> TaskDto {
    let (note, line, note_title) = match &task.source {
        Some(TaskSource::Note { note, line }) => (
            Some(note.as_str().to_owned()),
            Some(line.clone()),
            session.notes().page(note).and_then(|page| page.title.clone()),
        ),
        Some(TaskSource::Reply { .. } | TaskSource::Owed { .. }) | None => (None, None, None),
    };
    let reply = match &task.source {
        Some(TaskSource::Reply { person, app, wrote, via }) => Some(ReplyDto {
            person: person.clone(),
            app: app.clone(),
            wrote_ms: wrote.map(Timestamp::as_millis),
            via: via.word(),
        }),
        Some(TaskSource::Owed { person }) => {
            Some(ReplyDto { person: person.clone(), app: None, wrote_ms: None, via: OWED })
        }
        _ => None,
    };
    TaskDto {
        task: task.task.as_str().to_owned(),
        title: task.title.clone(),
        due_ms: task.due.map(Timestamp::as_millis),
        planned_ms: task.planned.map(Timestamp::as_millis),
        minutes: task.minutes,
        concept: task.concept.as_ref().map(id_of),
        note,
        note_title,
        line,
        reply,
        done: task.done,
        made_ms: task.made.as_millis(),
        repeats: task.repeats(),
    }
}

/// The wire's word for a kind of block, shared by the day and the week.
pub(crate) fn kind_word(kind: BlockKind) -> &'static str {
    match kind {
        BlockKind::Rest => "rest",
        BlockKind::Task => "task",
        BlockKind::Review => "review",
        BlockKind::Learn => "learn",
        BlockKind::Break => "break",
        BlockKind::Class => "class",
        BlockKind::Exercise => "exercise",
        BlockKind::Busy => "busy",
        BlockKind::Practice => "practice",
        BlockKind::Revise => "revise",
    }
}

fn day_dto(plan: &Plan, now: Now) -> DayDto {
    DayDto {
        wake: plan.wake,
        bed: plan.bed,
        focus: plan.focus,
        said: plan.said.clone(),
        quiet: plan.quiet,
        minutes: plan.minutes,
        can_wait: plan
            .can_wait
            .iter()
            .map(|w| WaitingDto {
                task: w.task.as_str().to_owned(),
                title: w.title.clone(),
                why: w.why.clone(),
                back_ms: w.back.map(|t| t.as_millis()),
            })
            .collect(),
        can_wait_said: plan.can_wait_said(),
        rule_said: plan.rule_said.clone(),
        blocks: plan.blocks.iter().map(|block| block_dto(plan, block, now)).collect(),
        said_from: plan
            .said_from
            .iter()
            .map(|(at, said)| SaidDto { from_ms: at.as_millis(), said: said.clone() })
            .collect(),
        next_from: plan
            .next_from
            .iter()
            .map(|(at, block)| NextDto { from_ms: at.as_millis(), block: *block })
            .collect(),
        free: plan
            .free
            .iter()
            .map(|f| FreeDto {
                from_ms: f.from.as_millis(),
                until_ms: f.until.as_millis(),
                said: f.said.clone(),
            })
            .collect(),
        // The same shape as a free stretch: a line with a span (ADR-0192).
        work_hours: plan
            .work_hours
            .iter()
            .map(|w| FreeDto {
                from_ms: w.starts.as_millis(),
                until_ms: w.ends.as_millis(),
                said: w.said.clone(),
            })
            .collect(),
        due_soon: plan
            .due_soon
            .iter()
            .map(|d| DueSoonDto {
                task: d.task.as_ref().map(|t| t.as_str().to_owned()),
                title: d.title.clone(),
                due_ms: d.due.as_millis(),
                when: d.when.clone(),
                said: d.said.clone(),
                overdue: d.overdue,
                fill: brain_core::design::Fill::Deadline.name(),
                fill_word: brain_core::design::Fill::Deadline.word(),
                long: d.long.clone(),
                from: d.from,
                reminds: d.reminds.clone(),
            })
            .collect(),
        get_back_to: plan
            .get_back_to
            .iter()
            .map(|r| GetBackDto {
                task: r.task.as_str().to_owned(),
                person: r.person.clone(),
                title: r.title.clone(),
                own: r.own.clone(),
                at_ms: r.at.as_millis(),
                when: r.when.clone(),
                said: r.said.clone(),
                wrote: r.wrote.clone(),
                reminds: r.reminds.clone(),
                ring_ms: r.ring.map(Timestamp::as_millis),
                app: r.app.clone(),
                open: r.open.clone(),
                via: r.via.word(),
                fill: brain_core::design::Fill::Personal.name(),
                fill_word: brain_core::design::Fill::Personal.word(),
            })
            .collect(),
        earlier: plan
            .earlier
            .iter()
            .map(|e| EarlierDto {
                block: block_dto(plan, &e.block, now),
                mark: e.mark.name(),
                // Only a done task has an inverse (`TaskDone { done: false }`);
                // a mark or a logged session stands as given.
                untick: e.mark == brain_core::day::Mark::Done && e.block.task.is_some(),
            })
            .collect(),
        sections: plan
            .sections
            .iter()
            .map(|section| SectionDto {
                key: crate::name_of(section.band),
                name: section.name,
                look: section.look.word(),
                tile: (section.look == brain_core::today::Look::Tile).then(|| {
                    let tile = &section.tile;
                    TileDto {
                        figure: tile.figure.clone(),
                        words: tile.words,
                        line: tile.line.clone(),
                        open: tile.open.word(),
                        id: tile.open.id().map(str::to_owned),
                        button: tile.button.map(|b| ButtonDto {
                            said: b.said,
                            plus: b.plus,
                            does: b.does.word(),
                        }),
                        progress: tile.progress,
                        days: tile.days.clone(),
                        fill: tile.fill.name(),
                    }
                }),
                lines: section
                    .lines
                    .iter()
                    .map(|line| LineDto {
                        title: line.title.clone(),
                        sub: line.sub.clone(),
                        open: line.open.word(),
                        id: line.open.id().map(str::to_owned),
                        action: line.action,
                    })
                    .collect(),
            })
            .collect(),
        nudges: plan
            .nudges
            .iter()
            .map(|nudge| NudgeDto {
                kind: super::butler::kind_name(nudge.kind),
                at_ms: nudge.at.as_millis(),
                title: nudge.title.clone(),
                said: nudge.said.clone(),
                task: nudge.task.as_ref().map(|task| task.as_str().to_owned()),
                exact: nudge.exact,
                later_ms: nudge.later.map(|at| at.as_millis()),
                course: nudge.course.as_ref().map(|c| c.as_str().to_owned()),
                minutes: nudge.minutes,
                // The study nudge offers Study mode until the end of the
                // block it opens, when the reader allowed it (ADR-0128).
                focus_until_ms: (plan.focus && nudge.kind == NudgeKind::Study)
                    .then(|| plan.blocks.iter().find(|b| b.starts == nudge.at && b.studies()))
                    .flatten()
                    .map(|block| block.ends().as_millis()),
            })
            .collect(),
    }
}

fn block_dto(plan: &Plan, block: &Block, now: Now) -> BlockDto {
    let due_today = block.task.as_ref().is_some_and(|t| plan.due_today.contains(t));
    BlockDto {
        kind: kind_word(block.kind),
        starts_ms: block.starts.as_millis(),
        minutes: block.minutes,
        title: block.title.clone(),
        why: block.why.clone(),
        task: block.task.as_ref().map(|task| task.as_str().to_owned()),
        skill: block.skill.as_ref().map(|s| s.as_str().to_owned()),
        concept: block.concept.as_ref().map(id_of),
        chosen: block.chosen,
        focus: plan.focus && block.studies(),
        ends_ms: block.ends().as_millis(),
        from: block.source(block.task.as_ref().is_some_and(|t| plan.from_notes.contains(t))),
        course: block.course.as_ref().map(|c| c.as_str().to_owned()),
        fill: fill_of(block.kind, due_today).map(|f| f.name()),
        fill_word: fill_of(block.kind, due_today).map(|f| f.word()),
        tick: block.tick(now).map(|t| t.name()),
    }
}

fn hit_dto(hit: &Hit) -> HitDto {
    HitDto { line: hit.line, text: hit.text.clone(), words: hit.words.clone() }
}

/// Every task.
#[derive(Serialize)]
struct TasksDto {
    /// Not done, soonest first.
    open: Vec<TaskDto>,
    /// Done, most recently written first, at most [`DONE_SHOWN`].
    done: Vec<TaskDto>,
}

/// One task.
#[derive(Serialize)]
struct TaskDto {
    task: String,
    title: String,
    /// When it must be done by, epoch milliseconds.
    due_ms: Option<i64>,
    /// When the reader means to do it.
    planned_ms: Option<i64>,
    /// Their estimate.
    minutes: Option<u16>,
    concept: Option<String>,
    /// The note it came from, its title when it has one, and the line.
    note: Option<String>,
    note_title: Option<String>,
    line: Option<String>,
    /// Someone to get back to (ADR-0194), or null. A surface rewriting the
    /// task sends these back to `task_set_op`.
    reply: Option<ReplyDto>,
    done: bool,
    /// When it was first written.
    made_ms: i64,
    /// How it comes round again (ADR-0211), said under the title: *Every
    /// month on the 1st*, *Every weekday at 8:00 am, 4 more times*. Null
    /// when it does not repeat. `due_ms` and `planned_ms` are its current
    /// time; ticking it moves them to the next.
    repeats: Option<String>,
}

/// Someone to get back to (ADR-0194): never what they wrote.
#[derive(Serialize)]
struct ReplyDto {
    person: String,
    /// The app they wrote on, when Saekhi saw it.
    app: Option<String>,
    /// When they wrote, when Saekhi saw it.
    wrote_ms: Option<i64>,
    /// `busy`, `told`, `shared` or `said` for someone to get back to;
    /// `owed` for someone who owes the reader (ADR-0202), with no app and
    /// no time they wrote.
    via: &'static str,
}

/// The day.
#[derive(Serialize)]
struct DayDto {
    /// Whether the reader allowed Study mode (ADR-0128).
    focus: bool,
    /// One sentence for it, or null.
    said: Option<String>,
    /// Quiet hours now: nothing more tonight.
    quiet: bool,
    /// The minutes of study it was sized for.
    minutes: u32,
    /// In time order.
    blocks: Vec<BlockDto>,
    /// The instants worth a nudge, in time order.
    nudges: Vec<NudgeDto>,
    /// The reader's waking and bed, local minutes past midnight (bed past
    /// 1440 after midnight), for the day's arc (ADR-0159).
    wake: i64,
    bed: i64,
    /// What can wait (ADR-0169): `[{task, title, why, back_ms}]`, most
    /// waitable first; `back_ms` is null when today has no room left.
    can_wait: Vec<WaitingDto>,
    /// What can wait, in a sentence, or null.
    can_wait_said: Option<String>,
    /// A rule of the reader's own that held study back today, said plainly,
    /// or null (ADR-0183).
    rule_said: Option<String>,
    /// What is on now and what comes next, from each instant it changes
    /// (ADR-0191): `[{from_ms, said}]`. Show the last whose `from_ms` has
    /// come; when none has, `said` stands.
    said_from: Vec<SaidDto>,
    /// The block the home-screen widget leads with, from each instant it
    /// changes: `[{from_ms, block}]`, `block` an index into `blocks` - the
    /// first that has something to press and has not ended - or null once
    /// none is left. Show the last whose `from_ms` has come, as `said_from`.
    next_from: Vec<NextDto>,
    /// Stretches of 75 minutes or more with nothing planned (ADR-0191):
    /// `[{from_ms, until_ms, said}]`, said *"Free until 4:00"*.
    free: Vec<FreeDto>,
    /// The reader's work hours that fall in the day (ADR-0192), in time
    /// order: `[{from_ms, until_ms, said}]`, said *"At work until 6:00"*. A
    /// line, never a row; a night shift begun yesterday starts before
    /// midnight.
    work_hours: Vec<FreeDto>,
    /// What is due in the next week that today's rows do not hold, anything
    /// past due first, and the exam in that week (feat-deadlines):
    /// `[{task, title, due_ms, when, said, overdue, fill, fill_word}]`.
    /// `task` is null for the exam, which has no tick. `when` is the time
    /// column (*"Sat 9:00"*), `said` the line under it (*"Due 5:00 pm"*).
    due_soon: Vec<DueSoonDto>,
    /// The people to get back to (ADR-0194), the one who has waited longest
    /// first: `[{task, person, title, own, at_ms, when, said, wrote,
    /// reminds, ring_ms, app, open, via, fill, fill_word}]`. `when` is the time
    /// column, `said` the line under the name, `wrote` and `reminds` the
    /// sheet's two lines, `open` *"Open WhatsApp"* or null.
    get_back_to: Vec<GetBackDto>,
    /// What today already held, in time order (ADR-0191): each a block with
    /// `mark` (`done`, `marked`, `asked` - *"Did you go?"* - or `passed`) and
    /// `untick`, whether a tick on it can be taken back.
    earlier: Vec<EarlierDto>,
    /// Today's sections in the reader's order (ADR-0195): `[{key, name,
    /// look, tile, lines: [{title, sub, open, id, action}]}]`. Only the
    /// wanted ones that draw - a tile always, rows only with something in
    /// them - so a surface draws each as it comes and decides nothing.
    /// `get_back_to` and `due_soon` carry no lines: their rows are
    /// `get_back_to` and `due_soon` above. `open` says what a tap opens
    /// (`review`, `timetable`, `goals`, `add_goal`, `money`, `food_water`,
    /// `skill`, `practice`, `come_back`, `note`, `concept`), with `id` for a
    /// skill, a note or a concept; `action` is a button's word, *"Start"*,
    /// or null.
    /// `look` is `rows` or `tile` (ADR-0195 §6): a section that is a tile
    /// carries `tile` and is drawn as that alone; one that is rows carries
    /// no tile. A tile also opens `get_back_to` or `due_soon`, with the task
    /// as `id` (none for the exam).
    sections: Vec<SectionDto>,
}

/// One of Today's sections.
#[derive(Serialize)]
struct SectionDto {
    key: &'static str,
    name: &'static str,
    look: &'static str,
    #[serde(skip_serializing_if = "Option::is_none")]
    tile: Option<TileDto>,
    lines: Vec<LineDto>,
}

/// A section drawn as one tile: its name (the section's), then `figure` -
/// smaller and on up to two lines when `words` - then `line`, and at most
/// one button. `progress` (0-100) draws a bar; `days`, oldest first, draws
/// seven dots; `fill` is its colour under Pastel rows.
#[derive(Serialize)]
struct TileDto {
    figure: String,
    words: bool,
    line: Option<String>,
    open: &'static str,
    id: Option<String>,
    button: Option<ButtonDto>,
    progress: Option<u8>,
    days: Vec<bool>,
    fill: &'static str,
}

/// A tile's one button: `said` is its word (or, with `plus`, what a screen
/// reader says for the plus); `does` is `open` - what the tile opens - or
/// `glass`, which records a glass of water at once.
#[derive(Serialize)]
struct ButtonDto {
    said: &'static str,
    plus: bool,
    does: &'static str,
}

/// One line of a section.
#[derive(Serialize)]
struct LineDto {
    title: String,
    sub: Option<String>,
    open: &'static str,
    id: Option<String>,
    action: Option<&'static str>,
}

/// One sentence, and when it starts to hold.
#[derive(Serialize)]
struct SaidDto {
    from_ms: i64,
    said: String,
}

/// Which block leads, and when it starts to.
#[derive(Serialize)]
struct NextDto {
    from_ms: i64,
    block: Option<usize>,
}

/// A free stretch.
#[derive(Serialize)]
struct FreeDto {
    from_ms: i64,
    until_ms: i64,
    said: String,
}

/// A row today already held.
#[derive(Serialize)]
struct EarlierDto {
    #[serde(flatten)]
    block: BlockDto,
    mark: &'static str,
    untick: bool,
}

/// Something due soon, worded for Today's due list.
#[derive(Serialize)]
struct DueSoonDto {
    task: Option<String>,
    title: String,
    due_ms: i64,
    when: String,
    said: String,
    overdue: bool,
    fill: &'static str,
    fill_word: &'static str,
    /// Its sheet's first line: *"Due Friday, by the end of the day"*.
    long: String,
    /// *"To do"* or *"From a note"*; null for the exam.
    from: Option<&'static str>,
    /// When the phone will ring for it (ADR-0193): *"Reminders tonight at
    /// 8:00 pm and Friday at 9:00 am"*; null when nothing ahead rings.
    reminds: Option<String>,
}

/// Someone to get back to (ADR-0194), worded by the core.
#[derive(Serialize)]
struct GetBackDto {
    task: String,
    person: String,
    title: String,
    /// The title when it says more than *Get back to Aman*, else null.
    own: Option<String>,
    /// When they wrote, or when the reader added them.
    at_ms: i64,
    when: String,
    said: String,
    wrote: String,
    reminds: String,
    /// When the phone will ring for them; null when nothing is left to.
    ring_ms: Option<i64>,
    app: Option<String>,
    open: Option<String>,
    /// `busy`, `told`, `shared` or `said`.
    via: &'static str,
    fill: &'static str,
    fill_word: &'static str,
}

/// A task the day has no room for, and why (ADR-0169).
#[derive(Serialize)]
struct WaitingDto {
    task: String,
    title: String,
    why: String,
    back_ms: Option<i64>,
}

/// One block of it.
#[derive(Serialize)]
struct BlockDto {
    /// One of `rest`, `task`, `review`, `learn`, `break`, `practice`
    /// (ADR-0172), or - placed from the reader's own week (ADR-0146) -
    /// `class`, `exercise`, `busy`.
    kind: &'static str,
    starts_ms: i64,
    minutes: u32,
    title: String,
    why: String,
    task: Option<String>,
    /// The skill, for a `practice` block: what its Start starts.
    skill: Option<String>,
    concept: Option<String>,
    /// The reader chose this time.
    chosen: bool,
    /// Whether Study mode may be offered for it (ADR-0128): the reader
    /// allowed it, and it is a block of study.
    focus: bool,
    ends_ms: i64,
    /// Where the block came from, in a few words (ADR-0157).
    from: Option<&'static str>,
    /// The course a `class` block marks, when its attendance is kept.
    course: Option<String>,
    /// Its Pastel fill (ADR-0191): `class`, `study`, `exercise`, `personal`
    /// or `deadline`, or null for rest and breaks, which sit plain.
    fill: Option<&'static str>,
    /// The fill's word, said with it, so colour is never the only signal
    /// (I-35).
    fill_word: Option<&'static str>,
    /// What ticking it writes (ADR-0191): `task_done`, `class_marked`,
    /// `exercise_logged`, or null when it cannot be ticked.
    tick: Option<&'static str>,
}

/// One nudge.
#[derive(Serialize)]
struct NudgeDto {
    /// `morning`, `evening`, `study`, `fading`, `task` (ADR-0138) or `week`
    /// (ADR-0131): what the phone reports back once it has fired, for the
    /// limit.
    kind: &'static str,
    at_ms: i64,
    title: String,
    said: String,
    task: Option<String>,
    /// Ring at exactly `at_ms` (ADR-0122): a time the reader gave a task.
    exact: bool,
    /// Where *Later* moves it (ADR-0124), or null when it has no actions.
    later_ms: Option<i64>,
    /// The course *Attended* and *Missed* mark, on a `class` nudge
    /// (ADR-0146).
    course: Option<String>,
    /// The minutes *Done* logs, on an `exercise` nudge (ADR-0146).
    minutes: Option<u16>,
    /// Until when *Start Study mode* on it would quiet the phone, or null.
    focus_until_ms: Option<i64>,
}

/// One line holding the reader's words.
#[derive(Serialize)]
struct HitDto {
    /// Which line, from zero, of the lines the core split the text into.
    line: usize,
    text: String,
    /// Which of the words, in the reader's order.
    words: Vec<String>,
}

/// One note's hits.
#[derive(Serialize)]
struct NoteHitsDto {
    note: String,
    title: Option<String>,
    hits: Vec<HitDto>,
}

#[cfg(test)]
mod tests {
    use super::*;
    use brain_core::op::PendingOp;
    use serde_json::Value;

    fn kind(json: &str) -> OpKind {
        serde_json::from_str::<PendingOp>(json).expect("an op").kind
    }

    #[test]
    fn a_line_to_come_back_to_is_titled_by_the_core() {
        let long = "the lecturer said this ".repeat(10);
        let op = task_set_op(
            "o", 1.0, "t", "", -1.0, 5_000.0, 0, "", "note-1", &long, "", "", -1.0, "",
        )
        .expect("built");
        let OpKind::TaskSet { title, due, planned, minutes, source, .. } = kind(&op) else {
            panic!("not a task")
        };
        assert!(title.starts_with("Come back to: \u{201c}the lecturer said"), "{title}");
        assert!(title.ends_with("\u{2026}\u{201d}"), "{title}");
        assert!(title.chars().count() <= LONGEST_TITLE);
        assert_eq!(due, None, "negative is none");
        assert_eq!(planned, Some(Timestamp::from_millis(5_000)));
        assert_eq!(minutes, None, "zero is none");
        assert!(matches!(source, Some(TaskSource::Note { .. })));
    }

    #[test]
    fn a_task_with_no_words_or_half_a_source_is_refused() {
        assert!(task_set_op("o", 1.0, "t", "  ", -1.0, -1.0, 0, "", "", "", "", "", -1.0, "")
            .is_err());
        assert!(task_set_op(
            "o", 1.0, "t", "Read", -1.0, -1.0, 0, "", "note-1", "", "", "", -1.0, ""
        )
        .is_err());
        assert!(task_set_op(
            "o", 1.0, "t", "Read", -1.0, -1.0, 2_000, "", "", "", "", "", -1.0, ""
        )
        .is_err());
        assert!(task_set_op("o", 1.0, "", "Read", -1.0, -1.0, 0, "", "", "", "", "", -1.0, "")
            .is_err());
        assert!(task_set_op(
            "o",
            1.0,
            "t",
            "Read",
            f64::NAN,
            -1.0,
            30,
            "",
            "",
            "",
            "",
            "",
            -1.0,
            ""
        )
        .is_ok());
    }

    #[test]
    fn too_many_words_are_refused_and_blanks_are_tidied() {
        let many: Vec<String> = (0..30).map(|i| format!("w{i}")).collect();
        assert!(
            keywords_set_op("o", 1.0, &serde_json::to_string(&many).expect("json")).is_err()
        );
        assert!(keywords_set_op("o", 1.0, &format!("[\"{}\"]", "x".repeat(41))).is_err());
        let op = keywords_set_op("o", 1.0, r#"["exam", " ", "Exam", "due date"]"#).expect("ok");
        let OpKind::KeywordsSet { words } = kind(&op) else { panic!("not keywords") };
        assert_eq!(words, vec!["exam".to_owned(), "due date".to_owned()]);
    }

    #[test]
    fn someone_to_get_back_to_is_titled_by_the_core_and_keeps_who_where_and_when() {
        let op = task_set_op(
            "o", 2.0, "t", "", -1.0, -1.0, 0, "", "", "", " Aman ", "WhatsApp", 1_000.0, "told",
        )
        .expect("built");
        let OpKind::TaskSet { title, source, .. } = kind(&op) else { panic!("not a task") };
        assert_eq!(title, "Get back to Aman");
        assert_eq!(
            source,
            Some(TaskSource::Reply {
                person: "Aman".to_owned(),
                app: Some("WhatsApp".to_owned()),
                wrote: Some(Timestamp::from_millis(1_000)),
                via: ReplyVia::Told,
            })
        );
        let mut session = Session::new();
        session.record(serde_json::from_str(&op).expect("pending")).expect("recorded");
        let listed: Value =
            serde_json::from_str(&tasks(&session).expect("tasks")).expect("json");
        let reply = &listed["open"][0]["reply"];
        assert_eq!(reply["person"], "Aman");
        assert_eq!(reply["app"], "WhatsApp");
        assert_eq!(reply["wrote_ms"], 1_000);
        assert_eq!(reply["via"], "told", "a surface rewriting it sends these back");
        // Said to Ask, with no app: `via` defaults to said.
        let said =
            task_set_op("o", 2.0, "t", "", -1.0, -1.0, 0, "", "", "", "Mom", "", -1.0, "")
                .expect("built");
        let OpKind::TaskSet { source: Some(TaskSource::Reply { via, app, wrote, .. }), .. } =
            kind(&said)
        else {
            panic!("not a reply")
        };
        assert_eq!((via, app, wrote), (ReplyVia::Said, None, None));
    }

    #[test]
    fn a_reply_half_made_is_refused() {
        let set = |note: &str, line: &str, person: &str, app: &str, wrote: f64, via: &str| {
            task_set_op(
                "o", 2.0, "t", "", -1.0, -1.0, 0, "", note, line, person, app, wrote, via,
            )
        };
        assert!(set("", "", "", "WhatsApp", -1.0, "").is_err(), "an app needs a person");
        assert!(set("", "", "", "", 5.0, "").is_err(), "a time they wrote needs a person");
        assert!(set("", "", "", "", -1.0, "busy").is_err(), "a via needs a person");
        assert!(set("n", "a line", "Aman", "", -1.0, "").is_err(), "a note or a person");
        assert!(set("", "", "Aman", "", -1.0, "sometime").is_err(), "an unknown via");
        assert!(set("", "", &"A".repeat(81), "", -1.0, "").is_err(), "a name, not a page");
    }

    #[test]
    fn a_person_to_get_back_to_is_on_today_and_never_placed() {
        const DAY: f64 = 20_431.0 * 86_400_000.0;
        const HOUR: f64 = 3_600_000.0;
        let now = DAY + 10.0 * HOUR;
        let mut session = Session::new();
        let mut record = |op: String| {
            session
                .record(serde_json::from_str::<PendingOp>(&op).expect("pending"))
                .expect("ok");
        };
        record(
            task_set_op(
                "op-r",
                now - 0.25 * HOUR,
                "t-r",
                "",
                DAY + 20.0 * HOUR,
                -1.0,
                0,
                "",
                "",
                "",
                "Aman",
                "WhatsApp",
                now - HOUR,
                "busy",
            )
            .expect("reply"),
        );
        let plan: Value =
            serde_json::from_str(&day(&session, now, 0, "[]", -1).expect("day")).expect("json");
        let placed = plan["blocks"].as_array().expect("blocks");
        assert!(placed.iter().all(|b| b["task"] != "t-r"), "never a row: {placed:?}");
        let due = plan["due_soon"].as_array().expect("due");
        assert!(due.iter().all(|d| d["task"] != "t-r"), "never a deadline: {due:?}");
        let row = &plan["get_back_to"][0];
        assert_eq!(row["person"], "Aman");
        assert_eq!(row["when"], "9:00");
        assert_eq!(row["said"], "WhatsApp, while you were busy");
        assert_eq!(row["reminds"], "Reminder at 10:45 am, an hour after you added it");
        assert_eq!(row["fill"], "personal");
        let rings: Vec<&Value> = plan["nudges"]
            .as_array()
            .expect("nudges")
            .iter()
            .filter(|n| n["task"] == "t-r")
            .collect();
        assert_eq!(rings.len(), 1, "one ring, no deadline rings: {rings:?}");
        assert_eq!(rings[0]["title"], "Get back to Aman");
        assert_eq!(rings[0]["at_ms"], (now + 0.75 * HOUR) as i64);

        // *Reply to Riya by Friday* has a day, and is still no deadline: the
        // home-screen widget's week leaves her out as Due soon does.
        let riya = task_set_op(
            "op-f",
            now,
            "t-f",
            "",
            DAY + 2.0 * 24.0 * HOUR + 17.0 * HOUR,
            -1.0,
            0,
            "",
            "",
            "",
            "Riya",
            "",
            -1.0,
            "said",
        )
        .expect("reply");
        session.record(serde_json::from_str::<PendingOp>(&riya).expect("pending")).expect("ok");
        let widget: Value = serde_json::from_str(
            &crate::life::calendar_with(&session, now, 0, "{}").expect("widget"),
        )
        .expect("json");
        let ahead = widget["ahead"].as_array().expect("ahead");
        assert!(
            ahead.iter().all(|a| a["title"] != "Get back to Riya"),
            "never in the widget's week: {ahead:?}"
        );
    }

    #[test]
    fn the_day_and_the_tasks_are_answered_from_the_log() {
        let mut session = Session::new();
        let op = task_set_op(
            "op-1",
            1_000.0,
            "t1",
            "Hand in the essay",
            90_000_000.0,
            -1.0,
            30,
            "",
            "",
            "",
            "",
            "",
            -1.0,
            "",
        )
        .expect("built");
        session.record(serde_json::from_str(&op).expect("pending")).expect("recorded");
        let done = task_done_op("op-2", 2_000.0, "t1", true).expect("built");
        session.record(serde_json::from_str(&done).expect("pending")).expect("recorded");

        let listed: Value =
            serde_json::from_str(&tasks(&session).expect("tasks")).expect("json");
        assert_eq!(listed["open"].as_array().map(Vec::len), Some(0));
        assert_eq!(listed["done"][0]["title"], "Hand in the essay");
        assert!(listed.get("count").is_none(), "no tally of things done");

        let plan: Value =
            serde_json::from_str(&day(&session, 36_000_000.0, 0, "[]", -1).expect("day"))
                .expect("json");
        assert!(plan["blocks"].is_array() && plan["nudges"].is_array());
        assert_eq!(plan["quiet"], false);
    }

    #[test]
    fn what_can_wait_is_said_and_one_is_brought_back() {
        const DAY: f64 = 86_400_000.0;
        const HOUR: f64 = 3_600_000.0;
        let today = 20.0 * DAY;
        let mut session = Session::new();
        fn record(session: &mut Session, op: String) {
            session.record(serde_json::from_str(&op).expect("pending")).expect("recorded");
        }
        // Twelve hours due today, and an hour meant for yesterday, at 10:00
        // with bed at 23:00: the hour waits.
        record(
            &mut session,
            task_set_op(
                "op-1",
                1_000.0,
                "big",
                "Lab record",
                today + 22.0 * HOUR,
                -1.0,
                720,
                "",
                "",
                "",
                "",
                "",
                -1.0,
                "",
            )
            .expect("built"),
        );
        record(
            &mut session,
            task_set_op(
                "op-2",
                2_000.0,
                "late",
                "Call home",
                -1.0,
                today - 15.0 * HOUR,
                60,
                "",
                "",
                "",
                "",
                "",
                -1.0,
                "",
            )
            .expect("built"),
        );
        let now = today + 10.0 * HOUR;
        let plan: Value =
            serde_json::from_str(&day(&session, now, 0, "[]", -1).expect("day")).expect("json");
        assert_eq!(plan["can_wait_said"], "One thing can wait, so today fits.");
        assert_eq!(plan["can_wait"][0]["task"], "late");
        assert_eq!(plan["can_wait"][0]["why"], "No date on it, and today is full");
        let back = plan["can_wait"][0]["back_ms"].as_f64().expect("a time to come back to");
        // Ask says the same, from the same plan.
        let told: Value = serde_json::from_str(
            &super::super::ready::about_with(&session, now, 0, "{}", "what can wait?")
                .expect("told"),
        )
        .expect("json");
        assert_eq!(told["said"], "One thing can wait, so today fits.");
        assert_eq!(told["lines"][0], "Call home: No date on it, and today is full.");
        assert_eq!(back, today + 22.0 * HOUR);

        // The tap: the task written whole, at that time.
        let op = bring_back(&session, "op-3", now, "late", back).expect("op");
        assert!(op.contains("task_set") && op.contains("Call home"), "{op}");
        assert_eq!(bring_back(&session, "op-x", now, "late", now - 1.0).expect("ok"), "null");
        assert_eq!(bring_back(&session, "op-x", now, "nobody", back).expect("ok"), "null");
        record(&mut session, op);
        let plan: Value =
            serde_json::from_str(&day(&session, now, 0, "[]", -1).expect("day")).expect("json");
        assert!(plan["can_wait"].as_array().expect("list").is_empty(), "it is back in today");
        assert!(
            plan["blocks"]
                .as_array()
                .expect("blocks")
                .iter()
                .any(|b| b["task"] == "late" && b["chosen"] == true),
            "placed at the time it was brought back to"
        );
    }

    #[test]
    fn a_skill_due_today_comes_in_the_day_with_its_skill() {
        let mut session = Session::new();
        let op = super::super::life::life_op(
            "op-s",
            1_000.0,
            "skill",
            r#"{"skill":"g","name":"Guitar","target_hours":0,"per_week":2,"minutes":30}"#,
        )
        .expect("built");
        session.record(serde_json::from_str(&op).expect("pending")).expect("recorded");
        // Day 20, 10:00 UTC: never practised, so due today.
        let now = 20.0 * 86_400_000.0 + 10.0 * 3_600_000.0;
        let plan: Value =
            serde_json::from_str(&day(&session, now, 0, "[]", -1).expect("day")).expect("json");
        let block = plan["blocks"]
            .as_array()
            .expect("blocks")
            .iter()
            .find(|b| b["kind"] == "practice")
            .expect("practice placed");
        assert_eq!(block["skill"], "g");
        assert_eq!(block["title"], "Guitar");
        assert_eq!(block["from"], "Your practice plan");
        assert_eq!(block["minutes"], 30);

        // The widget's next is the core's answer, by index into `blocks`: the
        // practice is the one thing today with something to press, and once
        // it has ended nothing is next.
        let at = plan["blocks"]
            .as_array()
            .expect("blocks")
            .iter()
            .position(|b| b["kind"] == "practice")
            .expect("practice placed");
        let next = plan["next_from"].as_array().expect("next_from");
        assert_eq!(next[0]["from_ms"].as_f64(), Some(now));
        assert_eq!(next[0]["block"].as_u64(), Some(at as u64));
        let last = next.last().expect("an end");
        assert!(last["block"].is_null(), "nothing next once it is over: {next:?}");
        assert_eq!(
            last["from_ms"].as_f64(),
            Some(block["ends_ms"].as_f64().expect("ends")),
            "it changes when the practice ends"
        );
    }

    #[test]
    fn today_reads_its_sentence_its_free_stretches_and_what_it_already_held() {
        // Day 20 (a Wednesday), UTC. Physics 9:00-10:00 and Maths 13:00-14:00
        // every Wednesday; an essay done at 8:30; Physics marked at 9:20.
        const DAY: f64 = 86_400_000.0;
        const HOUR: f64 = 3_600_000.0;
        let today = 20.0 * DAY;
        let mut session = Session::new();
        let mut record = |op: String| {
            session.record(serde_json::from_str(&op).expect("pending")).expect("recorded");
        };
        for (id, name, start) in [("phy", "Physics", 9 * 60), ("maths", "Maths", 13 * 60)] {
            record(
                super::super::life::life_op(
                    &format!("op-{id}"),
                    1_000.0,
                    "course",
                    &format!(
                        r#"{{"course":"{id}","name":"{name}","credits":3,"min_attendance":75,"slots":[{{"day":"wed","start":{start},"minutes":60}}]}}"#
                    ),
                )
                .expect("course"),
            );
        }
        record(
            task_set_op(
                "op-t", 2_000.0, "t1", "Essay", -1.0, -1.0, 30, "", "", "", "", "", -1.0, "",
            )
            .expect("task"),
        );
        record(task_done_op("op-d", today + 8.5 * HOUR, "t1", true).expect("done"));
        record(
            super::super::life::life_op(
                "op-m",
                today + 9.0 * HOUR + 20.0 * 60_000.0,
                "class_marked",
                r#"{"course":"phy","attended":true}"#,
            )
            .expect("marked"),
        );

        let now = today + 9.5 * HOUR;
        let plan: Value =
            serde_json::from_str(&day(&session, now, 0, "[]", -1).expect("day")).expect("json");
        let blocks = plan["blocks"].as_array().expect("blocks");
        assert!(
            !blocks.iter().any(|b| b["title"] == "Physics"),
            "a class marked once it began is no longer ahead: {blocks:?}"
        );
        let maths = blocks.iter().find(|b| b["title"] == "Maths").expect("Maths ahead");
        assert_eq!(maths["course"], "maths");
        assert_eq!(maths["fill"], "class");
        assert_eq!(maths["fill_word"], "Class");
        assert_eq!(maths["tick"], Value::Null, "a class not yet begun cannot be marked");
        let at_one: Value = serde_json::from_str(
            &day(&session, today + 13.0 * HOUR + 10.0 * 60_000.0, 0, "[]", -1).expect("day"),
        )
        .expect("json");
        let begun = at_one["blocks"]
            .as_array()
            .expect("blocks")
            .iter()
            .find(|b| b["title"] == "Maths")
            .expect("Maths on");
        assert_eq!(begun["tick"], "class_marked", "once it has begun it can");

        let earlier = plan["earlier"].as_array().expect("earlier");
        let read: Vec<(&str, &str, bool)> = earlier
            .iter()
            .map(|e| {
                (
                    e["title"].as_str().expect("title"),
                    e["mark"].as_str().expect("mark"),
                    e["untick"].as_bool().expect("untick"),
                )
            })
            .collect();
        assert_eq!(read, vec![("Essay", "done", true), ("Physics", "marked", false)]);
        assert_eq!(earlier[0]["tick"], "task_done");
        assert_eq!(earlier[0]["fill"], "personal");

        let said = plan["said_from"].as_array().expect("said_from");
        assert_eq!(said[0]["from_ms"].as_f64(), Some(now));
        assert_eq!(said[0]["said"], "Free until 1:00, then Maths.");
        assert_eq!(said[1]["said"], "Maths now.");
        assert!(
            plan["free"]
                .as_array()
                .expect("free")
                .iter()
                .any(|f| f["said"] == "Free until 1:00"),
            "{}",
            plan["free"]
        );
    }
}
