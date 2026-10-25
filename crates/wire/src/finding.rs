//! Finding things again: a saved page's words, one search across everything
//! kept, and what else is about the same thing (ADR-0115).
//!
//! The reading of a page is `brain_core::page`, the ranking is
//! `brain_core::search`, and what is related is `Session::related`; this asks
//! once and shapes the answer. A surface draws rows and decides nothing.

use super::{at, encode, encode_op, temperature_name};
use brain_core::ids::{CaptureId, NoteId};
use brain_core::op::OpKind;
use brain_core::page;
use brain_core::search::{Match, Scope, Where};
use brain_core::session::{Owner, Session};
use serde::Serialize;

/// The most results one search answers.
pub const MOST_HITS: u32 = 50;

/// Builds a `CaptureRead` op from a page's HTML: the core reads the page
/// (`page::read`), and the op keeps its words (ADR-0115).
///
/// Answers `{op, words, title}` - the op to append, how many words were kept,
/// and the title the page gives itself. A page with no readable words is an
/// error rather than an op holding nothing: the capture stays a bookmark.
pub fn capture_read_op(
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
    html: &str,
) -> Result<String, String> {
    if capture_id.trim().is_empty() {
        return Err("a page's words belong to a capture".to_owned());
    }
    let read = page::read(html);
    if read.words == 0 {
        return Err("the page has no words to keep".to_owned());
    }
    let op = encode_op(
        op_id,
        at_ms,
        OpKind::CaptureRead { capture: CaptureId::new(capture_id), text: read.text },
    )?;
    let op: serde_json::Value =
        serde_json::from_str(&op).map_err(|e| format!("could not read op: {e}"))?;
    encode(&serde_json::json!({ "op": op, "words": read.words, "title": read.title }))
}

/// Searches everything the reader kept: notes, saved pages (titles and
/// words), and marked passages - each kind switched by its flag, all three
/// when none is set. `limit` is at most [`MOST_HITS`]; zero is that many.
pub fn search(
    session: &Session,
    query: &str,
    captures: bool,
    notes: bool,
    highlights: bool,
    limit: u32,
    now_ms: f64,
) -> Result<String, String> {
    let scope = if captures || notes || highlights {
        Scope { captures, notes, highlights }
    } else {
        Scope::everything()
    };
    let limit = if limit == 0 { MOST_HITS } else { limit.min(MOST_HITS) } as usize;
    let lexicon = session.lexicon();
    let library = session.library();
    let address = |capture: Option<&CaptureId>| {
        capture.and_then(|id| library.item(id)).map(|item| item.url.clone())
    };
    let hits = session
        .search(query, scope, limit, at(now_ms))
        .into_iter()
        .map(|found| {
            let (kind, capture, note, block, highlight) = match &found.at {
                Where::Capture(capture) | Where::Page(capture) => {
                    ("capture", Some(capture), None, None, None)
                }
                Where::Note(note) => ("note", None, Some(note), None, None),
                Where::Block(note, block) => ("note", None, Some(note), Some(block), None),
                Where::Highlight(capture, highlight) => {
                    ("highlight", Some(capture), None, None, Some(highlight))
                }
            };
            HitDto {
                kind,
                url: address(capture),
                capture: capture.map(|id| id.as_str().to_owned()),
                note: note.map(|id| id.as_str().to_owned()),
                block: block.map(|id| id.as_str().to_owned()),
                highlight: highlight.map(|id| id.as_str().to_owned()),
                in_page: matches!(found.at, Where::Page(_)),
                title: found.title,
                excerpt: found.excerpt,
                guessed: found.how == Match::Near,
                concepts: found
                    .names
                    .into_iter()
                    .map(|(concept, temperature)| ConceptDto {
                        title: lexicon.title(&concept),
                        id: concept.as_str().to_owned(),
                        temperature: temperature_name(temperature),
                    })
                    .collect(),
            }
        })
        .collect();
    encode(&SearchDto { query: query.trim().to_owned(), hits })
}

/// A question answered from the reader's own things (ADR-0129): `{asking,
/// said, cited: [{kind, id, title, passage, url}]}`. `asking` is whether the
/// core reads the query as a question at all - a surface shows an answer
/// only then; `said` leads it, and says plainly when nothing kept says it.
/// **No model is asked**, and every cited id is one that exists.
pub fn ask(session: &Session, question: &str, now_ms: f64) -> Result<String, String> {
    let asking = brain_core::ask::is_question(question);
    let cited = if asking { session.ask(question, at(now_ms)) } else { Vec::new() };
    let notes = cited.iter().filter(|c| matches!(c.owner, Owner::Note(_))).count();
    let said = if !asking {
        String::new()
    } else if cited.is_empty() {
        "Nothing you kept says that yet.".to_owned()
    } else if notes == cited.len() {
        "From your notes.".to_owned()
    } else if notes == 0 {
        "From pages you saved.".to_owned()
    } else {
        "From your notes and pages you saved.".to_owned()
    };
    let library = session.library();
    let cited: Vec<CitedDto> = cited
        .into_iter()
        .map(|c| {
            let (kind, id, url) = match &c.owner {
                Owner::Note(note) => ("note", note.as_str().to_owned(), None),
                Owner::Capture(capture) => (
                    "capture",
                    capture.as_str().to_owned(),
                    library.item(capture).map(|item| item.url.clone()),
                ),
            };
            CitedDto { kind, id, title: c.title, passage: c.passage, url }
        })
        .collect();
    encode(&AskDto { asking, said, cited, lend: session.shape().may_lend_to_ask() })
}

#[derive(Serialize)]
struct AskDto {
    asking: bool,
    said: String,
    cited: Vec<CitedDto>,
    /// Whether the reader allowed their own AI to word an answer from the
    /// cited passages (ADR-0143).
    lend: bool,
}

#[derive(Serialize)]
struct CitedDto {
    /// `note` or `capture`.
    kind: &'static str,
    id: String,
    title: String,
    /// The reader's own words that hold the answer.
    passage: String,
    /// A saved page's address, so it opens in place.
    url: Option<String>,
}

/// What else the reader has about the same thing as one note (`kind` is
/// `note`) or one saved page (`capture`), most related first, each with why.
pub fn related(session: &Session, kind: &str, id: &str, limit: u32) -> Result<String, String> {
    let of = match kind {
        "note" => Owner::Note(NoteId::new(id)),
        "capture" => Owner::Capture(CaptureId::new(id)),
        other => return Err(format!("{other:?} is not a note or a capture")),
    };
    let limit = if limit == 0 { 5 } else { limit.min(20) } as usize;
    let library = session.library();
    encode(&RelatedDto {
        related: session
            .related(&of, limit)
            .into_iter()
            .map(|related| {
                let (kind, id, url) = match &related.owner {
                    Owner::Note(note) => ("note", note.as_str().to_owned(), None),
                    Owner::Capture(capture) => (
                        "capture",
                        capture.as_str().to_owned(),
                        library.item(capture).map(|item| item.url.clone()),
                    ),
                };
                RelatedRowDto { kind, id, url, title: related.title, why: related.why }
            })
            .collect(),
    })
}

#[derive(Serialize)]
struct SearchDto {
    query: String,
    hits: Vec<HitDto>,
}

#[derive(Serialize)]
struct HitDto {
    /// `capture`, `note` or `highlight`: what a tap opens.
    kind: &'static str,
    capture: Option<String>,
    /// A saved page's address, so a tap can open it; null for a note.
    url: Option<String>,
    note: Option<String>,
    block: Option<String>,
    highlight: Option<String>,
    /// Whether a saved page matched on its words rather than its title.
    in_page: bool,
    title: String,
    /// The passage that matched; empty for a match on a title.
    excerpt: String,
    /// Whether every word matched was a guess at what was typed.
    guessed: bool,
    concepts: Vec<ConceptDto>,
}

#[derive(Serialize)]
struct ConceptDto {
    id: String,
    title: String,
    temperature: &'static str,
}

#[derive(Serialize)]
struct RelatedDto {
    related: Vec<RelatedRowDto>,
}

#[derive(Serialize)]
struct RelatedRowDto {
    kind: &'static str,
    id: String,
    /// A saved page's address; null for a note.
    url: Option<String>,
    title: String,
    why: String,
}
