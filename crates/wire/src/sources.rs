//! What the reader adds, and what speaks of what (ADR-0090).
//!
//! Three things a reader brings that the syllabus did not, joined to it here:
//!
//! - **A save is filed against the concepts it speaks of**, as the op that has
//!   meant exactly that since the schema was written - `ConceptTouched`, `Seen`,
//!   `via: Capture` - and that no surface wrote until now. [`capture_touched_ops`]
//!   is the only way to make them, so the extension and the phone file a page
//!   by the same rule: the core's lexicon, exact names, at most a handful.
//! - **A note is read against the syllabus on demand**, never filed: its text is
//!   in the log, so [`sources_of`] finds it by reading it again with today's
//!   names, and nothing is written to make that so.
//! - **A concept of the reader's own** ([`concept_declared_op`]), so a card
//!   about a coaching class's chapter has somewhere to live.
//!
//! Everything here is either an op builder that takes primitives or a query
//! that asks `Session` once and shapes the answer. There is no decision in this
//! file that `Session` has not already made.

use super::{at, encode, encode_op, id_of, temperature_name};
use brain_core::ids::{CaptureId, ConceptId, NoteId};
use brain_core::op::{is_own_concept, OpKind, TouchDepth, TouchSource, OWN_CONCEPTS};
use brain_core::projection::Item;
use brain_core::session::Session;
use serde::Serialize;
use std::collections::BTreeMap;

/// The longest name a reader may give a concept of their own.
///
/// A name is a heading on a card, a row and a place on the map. Past this it is
/// a sentence, and a sentence is a note.
pub const TITLE_LIMIT: usize = 120;

/// Builds the op naming a concept of the reader's own, or renaming one.
///
/// `concept` is minted by the surface - ids arrive from the edge (ADR-0005) -
/// and **must** sit under [`OWN_CONCEPTS`]. Refused here rather than trusted to
/// the fold, because a surface that got it wrong should hear so while the
/// reader is still looking at what they typed; the projection ignoring it later
/// would be a name that silently never appeared.
pub fn concept_declared_op(
    op_id: &str,
    at_ms: f64,
    concept: &str,
    title: &str,
) -> Result<String, String> {
    let id = ConceptId::new(concept);
    if !is_own_concept(&id) || concept.len() <= OWN_CONCEPTS.len() {
        return Err(format!(
            "{concept} is not a concept a reader can name: their own live under {OWN_CONCEPTS}"
        ));
    }
    let title = title.trim();
    if title.is_empty() {
        return Err("a concept needs a name".to_owned());
    }
    if title.chars().count() > TITLE_LIMIT {
        return Err(format!("a name is at most {TITLE_LIMIT} characters; that one is a note"));
    }
    encode_op(op_id, at_ms, OpKind::ConceptDeclared { concept: id, title: title.to_owned() })
}

/// The ops that file one save against the concepts its text speaks of.
///
/// `text` is everything the surface read - title and body - and it is **not
/// kept**: only which concepts it named is. One `ConceptTouched` per concept,
/// `Seen` (a save is exposure, not effort), ids `{op_id}~about~{n}` so a
/// repeated call writes nothing new. An empty array when nothing matched,
/// which is common and not an error: most of what anybody saves is not in a
/// syllabus.
pub fn capture_touched_ops(
    session: &Session,
    op_id: &str,
    at_ms: f64,
    capture: &str,
    text: &str,
) -> Result<String, String> {
    let capture = CaptureId::new(capture);
    let mut ops: Vec<serde_json::Value> = Vec::new();
    for (n, concept) in session.spoken_of(text).into_iter().enumerate() {
        let op = encode_op(
            &format!("{op_id}~about~{n}"),
            at_ms,
            OpKind::ConceptTouched {
                concept,
                depth: TouchDepth::Seen,
                via: TouchSource::Capture { capture: capture.clone() },
            },
        )?;
        ops.push(
            serde_json::from_str(&op).map_err(|e| format!("could not re-read an op: {e}"))?,
        );
    }
    encode(&ops)
}

/// One save, as a source row.
#[derive(Serialize)]
struct SavedDto {
    capture: String,
    title: String,
    url: String,
    kind: String,
    saved_at: i64,
}

impl SavedDto {
    fn of(item: &Item) -> Self {
        Self {
            capture: item.capture.as_str().to_owned(),
            title: item.title.clone(),
            url: item.url.clone(),
            kind: format!("{:?}", item.kind).to_lowercase(),
            saved_at: item.saved_at.as_millis(),
        }
    }
}

/// One note, as a source row.
#[derive(Serialize)]
struct WrittenDto {
    note: String,
    title: Option<String>,
    opening: Option<String>,
    edited_at: i64,
}

#[derive(Serialize)]
struct SourcesDto {
    concept: String,
    saved: Vec<SavedDto>,
    notes: Vec<WrittenDto>,
}

/// Everything the reader kept or wrote that speaks of one concept.
pub fn sources_of(session: &Session, concept: &str) -> Result<String, String> {
    let id = ConceptId::new(concept);
    let sources = session.sources_of(&id);
    encode(&SourcesDto {
        concept: id_of(&id),
        saved: sources.saved.iter().map(SavedDto::of).collect(),
        notes: sources
            .notes
            .into_iter()
            .map(|note| WrittenDto {
                note: note.note.as_str().to_owned(),
                title: note.title,
                opening: note.opening,
                edited_at: note.edited.as_millis(),
            })
            .collect(),
    })
}

#[derive(Serialize)]
struct CountDto {
    saved: usize,
    notes: usize,
}

/// How much of the reader's own material stands behind each concept, for the
/// map. Concepts with none are absent rather than zero.
pub fn source_counts(session: &Session) -> Result<String, String> {
    let counts: BTreeMap<String, CountDto> = session
        .source_counts()
        .into_iter()
        .map(|(concept, n)| (id_of(&concept), CountDto { saved: n.saved, notes: n.notes }))
        .collect();
    encode(&counts)
}

#[derive(Serialize)]
struct NamedDto {
    concept: String,
    title: String,
}

/// The concepts one note names, with their titles.
pub fn concepts_in_note(session: &Session, note: &str) -> Result<String, String> {
    let lexicon = session.lexicon();
    let named: Vec<NamedDto> = session
        .concepts_in_note(&NoteId::new(note))
        .into_iter()
        .map(|concept| NamedDto { title: lexicon.title(&concept), concept: id_of(&concept) })
        .collect();
    encode(&named)
}

/// One concept of the reader's own, as a row.
#[derive(Serialize)]
struct YoursDto {
    concept: String,
    title: String,
    since: i64,
    /// Cards about it, asked or not.
    cards: usize,
    /// `unlit`, `seen`, `encoded`, `mastered` or `cooling`.
    state: String,
}

/// Every concept the reader named for themselves, oldest first.
pub fn yours(session: &Session, now_ms: f64) -> Result<String, String> {
    let now = at(now_ms);
    let knowledge = session.knowledge();
    let rows: Vec<YoursDto> = session
        .yours()
        .into_iter()
        .map(|(concept, declared)| YoursDto {
            cards: knowledge.cards_for(&concept).len(),
            state: temperature_name(knowledge.temperature(&concept, now)).to_owned(),
            concept: id_of(&concept),
            title: declared.title,
            since: declared.since.as_millis(),
        })
        .collect();
    encode(&rows)
}

#[cfg(test)]
mod tests {
    use super::*;
    use brain_core::ids::OpId;
    use brain_core::lexicon::Lexicon;
    use brain_core::op::PendingOp;
    use brain_core::time::Timestamp;
    use serde_json::Value;

    fn session() -> Session {
        let mut lexicon = Lexicon::new();
        lexicon.insert(ConceptId::new("quant/ratio"), "Ratio");
        lexicon.insert(ConceptId::new("quant/speed"), "Speed");
        Session::new().with_lexicon(lexicon)
    }

    fn record(session: &mut Session, op_json: &str) {
        let pending: PendingOp = serde_json::from_str(op_json).expect("an op");
        session.record(pending).expect("records");
    }

    #[test]
    fn a_reader_cannot_name_a_curated_concept() {
        assert!(concept_declared_op("o", 0.0, "quant/ratio", "Mine now").is_err());
        assert!(concept_declared_op("o", 0.0, "yours/", "Nothing after the prefix").is_err());
        assert!(concept_declared_op("o", 0.0, "yours/topics/a", "   ").is_err());
        assert!(concept_declared_op("o", 0.0, "yours/topics/a", &"x".repeat(121)).is_err());
        assert!(concept_declared_op("o", 0.0, "yours/topics/a", "Venn").is_ok());
    }

    #[test]
    fn a_save_is_filed_against_what_its_text_names_and_the_text_is_not_kept() {
        let mut s = session();
        let ops =
            capture_touched_ops(&s, "op-1", 1_000.0, "cap-1", "Ratio and speed, then ratio")
                .expect("ops");
        assert!(!ops.contains("then ratio"), "the text travelled into the log: {ops}");
        let ops: Vec<Value> = serde_json::from_str(&ops).expect("json");
        assert_eq!(ops.len(), 2);
        assert_eq!(ops[0]["kind"]["concept"], "quant/ratio", "strongest first");
        assert_eq!(ops[0]["id"], "op-1~about~0");
        assert_eq!(ops[0]["kind"]["via"]["capture"], "cap-1");
        assert_eq!(ops[0]["kind"]["depth"], "seen");
        for op in &ops {
            record(&mut s, &op.to_string());
        }
        let counts: Value =
            serde_json::from_str(&source_counts(&s).expect("counts")).expect("json");
        // The capture itself was never saved in this test, so nothing is
        // counted: a filing for a save that does not exist is not a source.
        assert_eq!(counts, serde_json::json!({}));
    }

    #[test]
    fn nothing_named_writes_nothing() {
        let ops = capture_touched_ops(&session(), "op-1", 0.0, "cap-1", "a recipe for dal")
            .expect("ops");
        assert_eq!(ops, "[]");
    }

    #[test]
    fn a_note_is_found_from_the_concept_it_names() {
        let mut s = session();
        let note = PendingOp::new(
            OpId::new("n"),
            Timestamp::from_millis(0),
            OpKind::NoteCreated { note: NoteId::new("note-1") },
        );
        s.record(note).expect("records");
        for op in super::super::note_save_ops(
            &s,
            "op",
            0.0,
            "note-1",
            "Speed is distance over time",
            &["b-1".to_owned()],
        )
        .map(|json| serde_json::from_str::<Vec<Value>>(&json).expect("json"))
        .expect("ops")
        {
            record(&mut s, &op.to_string());
        }
        let found: Value =
            serde_json::from_str(&sources_of(&s, "quant/speed").expect("sources"))
                .expect("json");
        assert_eq!(found["notes"][0]["note"], "note-1");
        let named: Value =
            serde_json::from_str(&concepts_in_note(&s, "note-1").expect("named"))
                .expect("json");
        assert_eq!(named, serde_json::json!([{ "concept": "quant/speed", "title": "Speed" }]));
    }
}

/// One of the reader's own things, back when it matters (ADR-0130):
/// `{kind: "saved" | "note", id, title, concept, why}`, or `null`.
pub fn resurface(session: &Session, now_ms: f64) -> Result<String, String> {
    use brain_core::session::ResurfacedKind;
    let found = session.resurface(super::at(now_ms));
    super::encode(&found.map(|r| ResurfacedDto {
        kind: match r.kind {
            ResurfacedKind::Saved => "saved",
            ResurfacedKind::Note => "note",
        },
        id: r.id,
        title: r.title,
        concept: r.concept.as_str().to_owned(),
        why: r.why,
    }))
}

#[derive(serde::Serialize)]
struct ResurfacedDto {
    kind: &'static str,
    id: String,
    title: String,
    concept: String,
    why: String,
}
