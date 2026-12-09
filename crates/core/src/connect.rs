//! What an AI app the reader connected may read (ADR-0089).
//!
//! # The third door, and why it is not either of the others
//!
//! [`Session::brief`] tells a model about a learner, per call, from inside
//! this app. [`Session::shared`] tells a person the reader knows, and is built
//! to the anti-comparison rule: ids, no counts, no dates, no names. This is the
//! third place that decides what leaves the device, and it answers a different
//! reader again: **the reader's own assistant, which they talk to about
//! themselves.** It has no lexicon, so it is told names. It answers the reader
//! rather than judging them, so it may be told figures - how much of a path is
//! held, how many days since something was seen - that the party's door
//! refuses, because there is nobody here to be ahead of.
//!
//! Each connector is one function, small enough to read in a sitting, and
//! nothing else in the codebase may assemble what leaves through one.
//!
//! # Nothing is lent until its own grant says so
//!
//! [`studied`] answers `None` unless [`Connector::Studied`] is granted, and
//! [`written`] unless [`Connector::Notes`] is. Neither grant opens the other,
//! and a withdrawn grant answers `None` on the very next call: there is no
//! cache between the log and the answer to forget to clear.
//!
//! # What is deliberately not in here
//!
//! - **No syllabus prose, in either.** Not an explanation, not a card's prompt
//!   or answer. The owner's words: share *what they studied*, not the exact
//!   theory or content. The assistant knows the subject; what it does not know
//!   is the reader. `crates/wire/tests/what_leaves_through_a_connector.rs`
//!   serialises both answers over the whole shipped syllabus and searches them
//!   for every explanation and every card.
//! - **No page anybody else wrote.** [`written`] lends the reader's own notes,
//!   and what they saved by title and address only. The body of a saved page
//!   is attacker-controlled (ADR-0030 rule 2); handing it to somebody's
//!   assistant is exactly how an instruction hidden in a page would reach it.
//! - **No exam date.** It is a deadline, and a deadline recited back by an
//!   assistant becomes a countdown, which this product refuses on every
//!   surface (the anti-addiction rule).

use crate::ids::ConceptId;
use crate::op::Connector;
use crate::projection::knowledge::Temperature;
use crate::session::Session;
use crate::time::{Now, Timestamp};
use std::collections::BTreeMap;

/// One followed path, as the reader's assistant is told it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct StudiedPath {
    /// What the reader calls it: "GMAT Focus", not `gmat`.
    pub name: String,
    /// Concepts in it that are held - encoded or mastered.
    pub held: usize,
    /// Concepts in it that have been met at all.
    pub lit: usize,
    /// Concepts in it.
    pub total: usize,
    /// Cards in it due now.
    pub due: usize,
}

/// One concept the reader has met.
#[derive(Clone, PartialEq, Debug)]
pub struct StudiedConcept {
    /// Its name, from the lexicon.
    pub name: String,
    /// How well it is held: the same five words the map draws.
    pub temperature: Temperature,
    /// The chance of recalling it now, once a card on it has been answered.
    /// `None` before that, **never zero**: a concept only read about has
    /// nothing to have forgotten.
    pub recall: Option<f64>,
    /// Days since it was last seen. `None` when it never has been.
    pub days_since_seen: Option<i64>,
}

/// A concept that keeps being missed because something under it was never
/// learned - the core's diagnosis, by name.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct StudiedGap {
    /// The concept being missed.
    pub concept: String,
    /// What it stands on that is not held yet.
    pub missing: Vec<String>,
}

/// Everything [`Connector::Studied`] lends.
#[derive(Clone, PartialEq, Debug)]
pub struct Studied {
    /// The core's own sentence for what matters most right now - the one Today
    /// leads with, so the assistant and the phone say the same thing (I-9).
    pub headline: String,
    /// The paths the reader follows.
    pub paths: Vec<StudiedPath>,
    /// Every concept met, in name order.
    pub concepts: Vec<StudiedConcept>,
    /// What the plan says to learn next, in its order.
    pub next: Vec<String>,
    /// Concepts that were held and are fading.
    pub slipping: Vec<String>,
    /// Missing foundations the core has diagnosed.
    pub gaps: Vec<StudiedGap>,
    /// Cards due now, across everything followed.
    pub due: usize,
}

/// What [`Connector::Studied`] lends, or `None` while it is not granted.
pub fn studied(session: &Session, now: Now) -> Option<Studied> {
    if !session.shape().may_connect(Connector::Studied) {
        return None;
    }
    let name = |concept: &ConceptId| session.lexicon().title(concept);
    let knowledge = session.knowledge();
    let agenda = session.agenda(now);

    let paths = session
        .paths(now)
        .into_iter()
        .map(|path| StudiedPath {
            name: path.name,
            held: path.held,
            lit: path.lit,
            total: path.total,
            due: path.due,
        })
        .collect();

    // Met means anything but unlit. Keyed by name so the list reads in the
    // order a person would look something up.
    let mut met: BTreeMap<String, StudiedConcept> = BTreeMap::new();
    for concept in knowledge.concepts() {
        if knowledge.temperature(concept, now) == Temperature::Unlit {
            continue;
        }
        let sheet = session.concept_sheet(concept, now);
        let title = name(concept);
        met.insert(
            title.clone(),
            StudiedConcept {
                name: title,
                temperature: sheet.temperature,
                recall: sheet.recall,
                days_since_seen: sheet.days_since_seen,
            },
        );
    }

    // One gap per concept, however many of its cards were diagnosed.
    let mut gaps: BTreeMap<String, Vec<String>> = BTreeMap::new();
    for diagnosis in session.diagnose(now) {
        if diagnosis.missing_prerequisites.is_empty() {
            continue;
        }
        let under = gaps.entry(name(&diagnosis.concept)).or_default();
        for missing in &diagnosis.missing_prerequisites {
            let missing = name(missing);
            if !under.contains(&missing) {
                under.push(missing);
            }
        }
    }

    Some(Studied {
        headline: session.lead(now).said,
        paths,
        concepts: met.into_values().collect(),
        next: agenda.next_to_learn.iter().map(name).collect(),
        slipping: agenda.slipping.iter().map(name).collect(),
        gaps: gaps
            .into_iter()
            .map(|(concept, missing)| StudiedGap { concept, missing })
            .collect(),
        due: agenda.due.len(),
    })
}

/// One of the reader's notes, as they typed it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct WrittenNote {
    /// Its title, if it has one.
    pub title: Option<String>,
    /// The note as markdown, exactly as typed (I-46).
    pub markdown: String,
    /// When it was last changed.
    pub edited: Timestamp,
}

/// Something the reader saved, by what it is called and where it lives.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct WrittenSave {
    /// Its title.
    pub title: String,
    /// Its address.
    pub url: String,
    /// When it was saved.
    pub saved_at: Timestamp,
}

/// Everything [`Connector::Notes`] lends.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Written {
    /// The reader's notes, most recently changed first.
    pub notes: Vec<WrittenNote>,
    /// What they saved, most recent first. **Titles and addresses only.**
    pub saved: Vec<WrittenSave>,
}

/// What [`Connector::Notes`] lends, or `None` while it is not granted.
pub fn written(session: &Session) -> Option<Written> {
    if !session.shape().may_connect(Connector::Notes) {
        return None;
    }

    let mut notes: Vec<WrittenNote> = session
        .notes()
        .pages()
        .into_iter()
        .map(|page| WrittenNote {
            title: page.title.clone(),
            markdown: page.source(),
            edited: page.edited,
        })
        .collect();
    notes.sort_by_key(|note| std::cmp::Reverse(note.edited));

    let library = session.library();
    let mut saved: Vec<WrittenSave> = [
        crate::op::TriageState::Inbox,
        crate::op::TriageState::Later,
        crate::op::TriageState::Archived,
    ]
    .into_iter()
    .flat_map(|state| library.in_state(state))
    .map(|item| WrittenSave {
        title: item.title.clone(),
        url: item.url.clone(),
        saved_at: item.saved_at,
    })
    .collect();
    saved.sort_by_key(|save| std::cmp::Reverse(save.saved_at));

    Some(Written { notes, saved })
}

// ---------------------------------------------------------------------------
// The day (ADR-0175)

/// One block of today, as [`Connector::Day`] lends it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct DayBlock {
    /// When it starts, on the reader's clock: "9:00 am".
    pub start: String,
    /// How long it is.
    pub minutes: u32,
    /// What kind: `task`, `review`, `learn`, `class`, `exercise`, `busy` or
    /// `practice`.
    pub kind: &'static str,
    /// Its title: a task's or a class's name, the concept, "Busy" for a time
    /// the calendar holds.
    pub title: String,
}

/// One day of the week ahead.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct DayAheadLent {
    /// The day: "Tuesday 14 November".
    pub day: String,
    /// The day in a line, as the week on Today says it.
    pub line: String,
    /// What falls due that day, by title.
    pub due: Vec<String>,
}

/// Something due in the next seven days.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct DueLent {
    /// Its title.
    pub title: String,
    /// The day it is due: "Friday 15 November", or "overdue".
    pub due: String,
}

/// Everything [`Connector::Day`] lends.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Day {
    /// Today, in words: "Thursday 12 November".
    pub today: String,
    /// The day's sentence, when the plan has one.
    pub said: Option<String>,
    /// What is left of today, in time order. Rests and breaks are left out.
    pub blocks: Vec<DayBlock>,
    /// The week in a sentence.
    pub week_said: String,
    /// The seven days from today.
    pub week: Vec<DayAheadLent>,
    /// What falls due in the next seven days, soonest first, and anything
    /// overdue.
    pub due: Vec<DueLent>,
    /// This week's exercise, in a line, when there is a plan.
    pub exercise: Option<String>,
}

/// What [`Connector::Day`] lends at `now`, or `None` while it is not
/// granted (ADR-0175).
///
/// Every line is one Today already shows: the same planner, the same week,
/// the same list. Never the exam's date (ADR-0089: a deadline an assistant
/// recites becomes a countdown), and never a calendar event's name: Today
/// may show one the reader allowed, but the lent day is planned without it
/// (ADR-0192, I-87).
pub fn day(
    session: &Session,
    now: Now,
    utc_offset_minutes: i16,
    phone: &crate::session::Phone,
) -> Option<Day> {
    use crate::butler::{date_words, local_day};
    use crate::day::BlockKind;
    if !session.shape().may_connect(Connector::Day) {
        return None;
    }
    // Never a calendar event's name, as the copy promises (ADR-0192, I-87):
    // the lent day is the same with meeting names on or off.
    let phone = &phone.untitled();
    let offset = utc_offset_minutes;
    let today = local_day(now.instant(), offset);
    let plan = session.planned_with(now, offset, phone);
    let blocks = plan
        .blocks
        .iter()
        .filter(|b| !matches!(b.kind, BlockKind::Rest | BlockKind::Break))
        .filter(|b| b.ends() > now.instant())
        .map(|b| DayBlock {
            start: crate::life::clock(crate::life::local_minute_of(b.starts, offset)),
            minutes: b.minutes,
            kind: match b.kind {
                BlockKind::Task => "task",
                BlockKind::Review => "review",
                BlockKind::Learn => "learn",
                BlockKind::Class => "class",
                BlockKind::Exercise => "exercise",
                BlockKind::Busy => "busy",
                BlockKind::Practice => "practice",
                BlockKind::Revise => "revise",
                BlockKind::Rest | BlockKind::Break => "rest",
            },
            title: b.title.clone(),
        })
        .collect();
    let week = session.week_ahead_with(now, offset, phone, false);
    let horizon = today + 7;
    let mut due: Vec<(i64, String)> = session
        .tasks()
        .open()
        .iter()
        .filter_map(|t| t.due.map(|at| (local_day(at, offset), t.title.clone())))
        .filter(|(day, _)| *day < horizon)
        .collect();
    due.sort();
    Some(Day {
        today: date_words(today),
        said: plan.said.clone(),
        blocks,
        week_said: week.said.clone(),
        week: week
            .days
            .iter()
            .map(|d| DayAheadLent {
                day: date_words(d.day),
                line: d.line.clone(),
                due: d.due.clone(),
            })
            .collect(),
        due: due
            .into_iter()
            .map(|(day, title)| DueLent {
                title,
                due: if day < today { "overdue".to_owned() } else { date_words(day) },
            })
            .collect(),
        exercise: session.life_today(now, offset, phone).exercise.map(|w| w.said),
    })
}
