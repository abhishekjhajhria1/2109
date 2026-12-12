//! The wire format: what every surface says, in one place.
//!
//! The extension, the phone app and the desktop app all ask the core the same
//! questions and must get back the same answers, byte for byte. That is
//! invariant I-9, and the only way to keep it true as three surfaces drift is
//! to give them **one implementation of the answer** rather than three careful
//! ones.
//!
//! So this crate owns the shape of every reply and the construction of every
//! op. `brain-wasm` and `brain-ffi` are adapters over it: one turns these
//! functions into JavaScript methods, the other into a C ABI, and neither is
//! allowed to decide anything.
//!
//! ```text
//!                        ┌── brain-wasm ──> the extension
//!   Session ──> wire ────┤
//!                        └── brain-ffi  ──> iOS, Android, desktop
//! ```
//!
//! # Why this is not in the core
//!
//! The core's types are internal and must stay free to change. These DTOs are a
//! deliberate, separate contract with the UI, so a rename inside `Knowledge`
//! cannot silently break a screen, and a field a screen needs does not force
//! itself into a projection.
//!
//! # Why it is not in `brain-wasm` any more
//!
//! It was, while there was one surface. The moment a second one existed,
//! keeping it there meant either a wasm-bindgen dependency inside an iOS binary
//! or a second copy of every DTO - and a second copy is two contracts that
//! agree until the day they do not. See ADR-0019.
//!
//! # Adding an endpoint
//!
//! Ask [`Session`] for the answer and shape it into a DTO here. Every function
//! below is one `session.*` call plus a struct; if a new one needs more than
//! that, the missing composition belongs in `Session`, not here. See ADR-0007.

// **Nothing below may panic on data.** The release profile sets
// `panic = "abort"` to keep the WASM bundle small, so `catch_unwind` in
// `crates/ffi` holds in debug and test and nowhere else: a panic reachable from
// a boundary takes the host application down with it, with no crash reporter to
// say why. Part 14 of the carry-over doc called for an audit of every `expect`
// and `unwrap` reachable from the boundary; this is that audit, kept.
//
// Denied only outside `cfg(test)`, where a panic is how a test fails. Each
// remaining call sits under its own `#[allow]` and says why it cannot fire.
#![cfg_attr(
    not(test),
    deny(
        clippy::unwrap_used,
        clippy::expect_used,
        clippy::panic,
        clippy::todo,
        clippy::unimplemented
    )
)]

use brain_core::blocks::{self, Block, Change};
use brain_core::drift;
use brain_core::fsrs::{Budget, Effort, Grade};
use brain_core::ids::{
    BlockId, CaptureId, CardId, ConceptId, ExamId, HighlightId, NoteId, OpId, PartnerId, Seq,
};
use brain_core::ingest::{Line, Scan, Shot};
use brain_core::log::OpLog;
use brain_core::markdown;
use brain_core::op::{
    AnswerVia, Band, CaptureKind, Catch, Connector, EdgeKind, Feature, HighlightColour,
    NoticeKind, Op, OpKind, PendingOp, Place, ShareGrain, SuggestionKind, TextAnchor, Tone,
    TouchDepth, TouchSource, TriageState, Weekday,
};
use brain_core::projection::notes::Look;
use brain_core::projection::{
    Archetype, DueCard, Lit, Rapport, Suggestion, Temperature, Trigger, LADDER,
};
use brain_core::rest::Night;
use brain_core::roadmap::Priority;
use brain_core::session::{Named, Session, Verdict};
use brain_core::syllabus::{QuestionFormat, Weight};
use brain_core::time::{Now, Timestamp};
use brain_core::voice::{self, Recall, Utterance};
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

/// The op schema this build speaks.
pub fn schema_version() -> u32 {
    brain_core::SCHEMA_VERSION
}

/// The content format this build reads.
///
/// Separate from the op schema on purpose. Content and user data version
/// independently: a syllabus is republished far more often than the log format
/// changes, and tying them would mean a schema migration every time a concept
/// was renamed.
pub const CONTENT_FORMAT: u32 = 1;

/// A syllabus bundle: the concepts that exist and how they relate.
///
/// **Content, not user data.** It ships with the app, never through the log,
/// and every reader on a given release has the same one. That is why it is
/// loaded rather than replayed, and why loading it writes nothing: the log is
/// the user's, and a syllabus update must not appear in it as though they had
/// done something.
///
/// Loading is idempotent and destructive of the previous graph only - no op, no
/// projection, no temperature is touched. Concepts that are new simply begin
/// unlit, which is the truth about them.
#[derive(serde::Deserialize)]
struct ContentDto {
    /// [`CONTENT_FORMAT`]. Refused if it is from the future, for the same
    /// reason a newer log is: guessing at a format we do not know is how a
    /// syllabus silently loses half its edges.
    format: u32,
    /// Every concept, whether or not it has edges. Isolated concepts matter -
    /// an unlit node with no prerequisites is exactly what a beginner should be
    /// shown first.
    #[serde(default)]
    concepts: Vec<ConceptDto>,
    /// Typed relationships. Only `requires` constrains learning order; the rest
    /// are what the explainer pages are built from.
    #[serde(default)]
    edges: Vec<EdgeDto>,
    /// The curated questions.
    ///
    /// Optional, and absent from the first published bundles. A build that
    /// predates them reads such a file and simply has no deck, which is the
    /// same state it was already in - so this stays format 1 rather than
    /// stranding every installed copy on a version check.
    #[serde(default)]
    cards: Vec<CardDto>,
    /// What each exam tests, and how heavily.
    ///
    /// Also optional, and for the same reason as `cards`: a bundle published
    /// before this existed still loads, and a reader on it simply has no exam
    /// to pick. Without this block the concept graph is a shape with no
    /// priority on it, which is why the roadmap - the one screen that ranks
    /// rather than lists - had nothing to rank.
    #[serde(default)]
    exams: Vec<ExamDto>,
}

/// One exam's opinion about the shared concepts - ADR-0003.
#[derive(serde::Deserialize)]
struct ExamDto {
    id: String,
    /// What a reader calls it. Read by the core since ADR-0056, for the reason
    /// concept titles are (ADR-0026): the core now writes a sentence that names
    /// a path, and the surface reads the same field from the same file for its
    /// lists, so both come from one string.
    #[serde(default)]
    name: Option<String>,
    #[serde(default)]
    #[allow(dead_code)]
    blurb: Option<String>,
    #[serde(default)]
    concepts: Vec<ScopeDto>,
}

/// One concept's place in one exam.
#[derive(serde::Deserialize)]
struct ScopeDto {
    concept: String,
    /// `rare`, `occasional`, `common` or `core`.
    weight: String,
    /// Roughly how many of the last ten papers contained it. Zero means
    /// nobody has counted, which ranks the same as rare but reads honestly.
    #[serde(default)]
    papers_in_ten: u8,
    /// The formats it is examined in, if the curator has said.
    #[serde(default)]
    formats: Vec<String>,
}

#[derive(serde::Deserialize)]
struct ConceptDto {
    id: String,
    /// What to call it.
    ///
    /// This was deliberately dropped once, on the reasoning that the core never
    /// renders anything and a surface could read the same file. That held until
    /// the core had to *match* prose against concept names - speech, OCR and
    /// captured pages all need it - at which point the names were in the core
    /// anyway and a surface reading them separately was a second answer to
    /// "what is this called". Two surfaces already disagreed. See ADR-0026.
    #[serde(default)]
    title: Option<String>,
    /// Anything else somebody might call it: `bayes rule`, `hcf`, `nCr`.
    ///
    /// The escape hatch for every name the folds in [`brain_core::lexicon`]
    /// cannot reach. Optional, and absent from every bundle written before it
    /// existed, which is why it defaults rather than being required.
    #[serde(default)]
    aliases: Vec<String>,
    /// What this idea *is*, in a paragraph a curator wrote - ADR-0034.
    ///
    /// Plain prose, paragraphs separated by blank lines, no other syntax. Most
    /// concepts have none and that is not a defect: a syllabus has thousands
    /// of them and every one of these is written by hand.
    ///
    /// Additive and optional, so this stays format 1 - the same judgement as
    /// `cards` and `exams` above, and the reason it matters is sharper here.
    /// A bundle at format 2 is *refused whole* by an installed build, so
    /// bumping to announce a paragraph would trade a reader missing some prose
    /// for a reader missing their entire syllabus.
    #[serde(default)]
    explanation: Option<String>,
    /// A daily-life example of the idea - ADR-0097. Plain prose, like
    /// `explanation`, and optional for the same reason: an older bundle has
    /// none and is poorer rather than wrong, so this stays format 1.
    #[serde(default)]
    example: Option<String>,
    /// One line to remember it by - ADR-0097.
    #[serde(default)]
    hook: Option<String>,
    /// A flowchart, cycle, tree or table - ADR-0097. Checked at load and laid
    /// out by the core, so a surface only ever draws boxes where it is told.
    #[serde(default)]
    diagram: Option<DiagramInDto>,
}

/// A diagram as a bundle writes it (ADR-0097). See `brain_core::diagram`.
#[derive(serde::Deserialize)]
struct DiagramInDto {
    kind: String,
    #[serde(default)]
    caption: Option<String>,
    #[serde(default)]
    nodes: Vec<DiagramNodeInDto>,
    #[serde(default)]
    edges: Vec<DiagramEdgeInDto>,
    #[serde(default)]
    columns: Vec<String>,
    #[serde(default)]
    rows: Vec<Vec<String>>,
}

#[derive(serde::Deserialize)]
struct DiagramNodeInDto {
    id: String,
    label: String,
}

#[derive(serde::Deserialize)]
struct DiagramEdgeInDto {
    from: String,
    to: String,
    #[serde(default)]
    label: Option<String>,
}

/// One edge, in both directions across the boundary.
///
/// **Deserialized from a content bundle and serialized back out to a map**, and
/// the fact that it is one struct is the point rather than a saving: a surface
/// that draws the graph and this crate that owns it then cannot hold two
/// spellings of what an edge is. `map_edges` was added precisely because a
/// surface had started parsing bundles itself, and giving that surface a
/// *differently shaped* answer would have recreated the problem in a place
/// nobody would look for it.
#[derive(serde::Deserialize, Serialize)]
struct EdgeDto {
    from: String,
    /// `requires`, `part_of`, `example_of` or `contradicts`.
    kind: String,
    to: String,
}

#[derive(serde::Deserialize)]
struct CardDto {
    /// Stable across republishes. It becomes the `CardId` in the reader's own
    /// log the first time they answer, so changing it later orphans their
    /// history and asks the question again from zero.
    id: String,
    concept: String,
    prompt: String,
    answer: String,
}

/// The census, including the part of the syllabus nobody has met.
///
/// `Knowledge::census` folds over the log, so it can only count concepts
/// somebody has touched. That makes it exactly wrong for a proportion bar:
/// three answered cards out of a forty-nine concept syllabus came out as a
/// full bar of *learned*, which reads as "you are done" on day one.
///
/// The remainder comes from the loaded graph, which is the only thing that
/// knows how much syllabus there is. A concept in the log but not in the
/// graph — arriving at an idea from outside the syllabus is allowed — cannot
/// make the remainder negative, because `saturating_sub` floors it at zero.
fn census_of(session: &Session, now: Now) -> BTreeMap<String, usize> {
    let mut census: BTreeMap<String, usize> = session
        .knowledge()
        .census(now)
        .into_iter()
        .map(|(state, count)| (state.to_owned(), count))
        .collect();

    // The syllabus once one is chosen, the whole graph before that. A reader
    // sitting GMAT should not have their bar diluted by concepts their exam
    // does not test, and a reader who has chosen nothing should still see the
    // size of what is in front of them.
    let scope = session.scope();
    let total = if scope.is_empty() { session.graph().len() } else { scope.len() };

    let touched: usize = census.values().sum();
    let untouched = total.saturating_sub(touched);
    if untouched > 0 {
        *census.entry("unlit".to_owned()).or_insert(0) += untouched;
    }

    census
}

/// The roadmap, in its three bands.
#[derive(Serialize)]
struct RoadmapDto {
    /// Known and now fading. Recovered first, always.
    slipping: Vec<StepDto>,
    /// Every prerequisite warm. Ready to be learned.
    ready: Vec<StepDto>,
    /// Something underneath is missing. Shown, not hidden.
    blocked: Vec<StepDto>,
    /// How much of the scope is mastered, 0 to 1. Cooling does not count.
    mastery: f64,
    total: usize,
    /// The exams this plan is for. What the header names and the chips filter.
    exams: Vec<String>,
    /// Where the reader stands on each followed path - one track each on the
    /// Path screen. ADR-0055.
    paths: Vec<PathDto>,
}

/// One followed path's standing.
#[derive(Serialize)]
struct PathDto {
    exam: String,
    /// How many concepts it tests.
    total: usize,
    /// How many of those have been touched at all.
    lit: usize,
    /// How many are mastered: "3 of 41 held".
    held: usize,
    /// Cards due now in concepts it tests.
    due: usize,
    /// Whole days since anything in it was reviewed. Null when nothing has.
    days_idle: Option<i64>,
    /// The exam date named for this path, as an instant. Null when none.
    goal_ms: Option<f64>,
}

/// Everything saved, in the three states a capture can be in.
///
/// The three counts are carried as well as the three lists, and that is not
/// redundancy for its own sake: a surface that only wants "is there anything
/// waiting" - the phone's fourth destination, the standing row on **You** -
/// otherwise counts a list itself, which is a second definition of the same
/// number living somewhere the core cannot see. Both halves are computed here,
/// from the same source, in the same breath, so they cannot disagree. See I-9.
#[derive(Serialize)]
struct LibraryDto {
    /// Saved and not yet dealt with.
    inbox: Vec<ItemDto>,
    /// Deliberately deferred.
    later: Vec<ItemDto>,
    /// Done with, kept for reference.
    archived: Vec<ItemDto>,
    /// How many are in the inbox. The same number `today` calls `inbox_count`.
    inbox_count: usize,
    /// How many were deferred.
    later_count: usize,
    /// How many were archived.
    archived_count: usize,
}

/// One rung of the disclosure ladder.
#[derive(Serialize)]
struct RungDto {
    /// The feature it unlocks, as `feature_name` spells it.
    feature: String,
    /// Position in the ladder. Lower fires first when several qualify.
    position: u8,
    /// What has to be true, as a name: `active_days`, `concepts_lit`, ...
    needs: String,
    /// How many of that thing. Zero for a trigger that is not a count.
    count: u32,
    /// Whether the condition is already true.
    met: bool,
    /// Whether the feature is switched on.
    enabled: bool,
    /// Whether it has been offered or declined already, so it is not offered
    /// again.
    handled: bool,
}

/// One concept's sheet.
#[derive(Serialize)]
struct ConceptSheetDto {
    concept: String,
    /// One of `unlit`, `seen`, `encoded`, `mastered`, `cooling`.
    state: String,
    /// The chance of recalling it right now, 0.0 to 1.0. The dial.
    ///
    /// Null when nothing here has ever been answered. A surface that drew a
    /// full ring for that would be reporting perfect recall of something the
    /// reader has never met.
    recall: Option<f64>,
    /// Days since the last answer about it. Null if never tested.
    days_since_seen: Option<i64>,
    unlocks: usize,
    cards: usize,
    due: usize,
    /// What it is built on, each with its own temperature. A cold row under a
    /// warm one is the diagnosis, visible before anything says a word.
    built_on: Vec<BuiltOnDto>,
    /// The subset of `built_on` that is not warm enough to build on.
    missing: Vec<String>,
    examined_by: Vec<ExaminedDto>,
    /// `missing_foundation`, `needs_repetition`, `not_struggling`, or null
    /// when no card here has been answered enough times to have a verdict.
    verdict: Option<String>,
    /// What this idea is, if the bundle explains it - ADR-0034. Null is the
    /// ordinary answer and means nobody has written one, not that the read
    /// failed.
    explanation: Option<String>,
    /// A daily-life example, if one was written (ADR-0097).
    example: Option<String>,
    /// One line to remember it by (ADR-0097).
    hook: Option<String>,
    /// Its diagram, laid out (ADR-0097), or null.
    diagram: Option<DiagramDto>,
    /// Questions about it the reader can try on the page: the syllabus's and
    /// their own, at most six, the reader's first (ADR-0097). Answering one
    /// here is a review like any other.
    questions: Vec<QuestionDto>,
}

/// A diagram, laid out: boxes with their centres, 0 to 1 each way.
#[derive(Serialize)]
struct DiagramDto {
    kind: &'static str,
    caption: Option<String>,
    nodes: Vec<PlacedDto>,
    edges: Vec<ArrowDto>,
    /// How many rows of boxes, so a surface can size it.
    layers: usize,
    /// The widest row, so a surface can size a box.
    widest: usize,
    columns: Vec<String>,
    rows: Vec<Vec<String>>,
}

#[derive(Serialize)]
struct PlacedDto {
    id: String,
    label: String,
    x: f64,
    y: f64,
}

#[derive(Serialize)]
struct ArrowDto {
    from: String,
    to: String,
    label: Option<String>,
}

/// A question to try on a concept's page.
#[derive(Serialize)]
struct QuestionDto {
    card: String,
    prompt: String,
    answer: String,
    /// Whether the reader wrote it.
    mine: bool,
}

/// One prerequisite, with its temperature.
#[derive(Serialize)]
struct BuiltOnDto {
    concept: String,
    state: String,
}

/// One exam's opinion about this concept.
#[derive(Serialize)]
struct ExaminedDto {
    exam: String,
    /// rare, occasional, common or core.
    weight: String,
}

/// One exam, as a picker needs it.
#[derive(Serialize)]
struct ExamOfferDto {
    id: String,
    /// How many concepts it examines.
    concepts: usize,
    /// Whether it is already in scope.
    chosen: bool,
    /// How many of its concepts another chosen exam already covers. Zero when
    /// nothing else is chosen, which is the truth on first launch.
    shares: usize,
}

/// One step on the roadmap.
#[derive(Serialize)]
struct StepDto {
    concept: String,
    state: String,
    /// How many concepts this one opens up. What makes an order defensible.
    unlocks: usize,
    /// Prerequisites not warm enough to build on. Empty unless blocked.
    blocked_by: Vec<String>,
    /// How heavily the exam tests it: rare, occasional, common or core.
    weight: String,
    /// Which followed paths need it, as exam ids. ADR-0055.
    paths: Vec<String>,
}

/// A page of the log, for pushing.
#[derive(Serialize)]
struct SinceDto {
    /// The position of the last op held, so a caller can tell how far behind
    /// the page leaves it.
    head: u64,
    /// Whether another page follows.
    more: bool,
    ops: Vec<brain_core::Op>,
}

/// What a pull actually added.
#[derive(Serialize)]
struct MergedDto {
    /// How many were new. An overlapping pull answers 0, which is a success.
    merged: usize,
    head: u64,
    /// Exactly the ops taken, at their new local positions, for a caller that
    /// persists the log.
    ops: Vec<brain_core::Op>,
}

/// What a load changed.
#[derive(Serialize)]
struct LoadedDto {
    concepts: usize,
    edges: usize,
    cards: usize,
    exams: usize,
    /// How many concepts arrived with a title. Anything short of `concepts` is
    /// a bundle written before titles reached the core, and those fall back to
    /// a readable form of their id.
    named: usize,
    /// Phrases that name more than one concept, and therefore name none.
    ///
    /// Reported rather than hidden: every one is a content defect that a reader
    /// would otherwise meet as a concept that silently refuses to light up. A
    /// content check should fail on a non-zero count.
    ambiguous: usize,
    /// How many concepts arrived with an explanation - ADR-0034.
    ///
    /// Reported like `named`, and low is not a failure. It is here so a
    /// curator can see the number move, and so a bundle that loses its prose
    /// to a typo'd key says so at load rather than at the first blank page.
    explained: usize,
}

/// Replaces the concept graph from a content bundle.
///
/// The only way content reaches the core. Without it every surface runs on an
/// empty graph: no map, no prerequisites, no explainer with anything on it -
/// which is exactly where all three surfaces were until this existed.
///
/// A cycle is refused rather than repaired. `Requires` edges that loop mean
/// there is no order to learn them in, and a graph that quietly drops one edge
/// to break a cycle would teach the wrong thing forever.
pub fn load_content(session: &mut Session, content_json: &str) -> Result<String, String> {
    let content: ContentDto = serde_json::from_str(content_json)
        .map_err(|error| format!("this is not a content bundle: {error}"))?;

    if content.format > CONTENT_FORMAT {
        return Err(format!(
            "the content is format {} and this build reads {CONTENT_FORMAT}; update the app",
            content.format
        ));
    }

    let mut builder = brain_core::graph::ConceptGraph::builder();
    let mut lexicon = brain_core::lexicon::Lexicon::new();
    let mut prose = brain_core::prose::Prose::new();

    for concept in &content.concepts {
        let id = ConceptId::new(&concept.id);
        builder.concept(id.clone());

        // A concept with no title still gets an entry, so the lexicon can find
        // it by its own id leaf and `title` has one place to fall back in.
        lexicon.insert(id.clone(), concept.title.clone().unwrap_or_default());
        for alias in &concept.aliases {
            lexicon.alias(&id, alias);
        }

        if let Some(explanation) = &concept.explanation {
            // Refused rather than stored, so that `Prose::of` answering `None`
            // means one thing only - nobody has written this yet. A blank
            // string is a half-finished edit, and storing it would put an
            // empty page in front of a reader who pressed a name.
            if explanation.trim().is_empty() {
                return Err(format!(
                    "the explanation for {:?} is blank; leave the field out until                      there is something to say",
                    concept.id
                ));
            }
            prose.insert(id.clone(), explanation.trim());
        }

        // ADR-0097: the example and the hook are refused blank for the same
        // reason the explanation is, and a diagram that cannot be drawn is
        // refused whole, naming the concept, rather than drawn as a guess.
        for (field, text) in [("example", &concept.example), ("hook", &concept.hook)] {
            if let Some(text) = text {
                if text.trim().is_empty() {
                    return Err(format!(
                        "the {field} for {:?} is blank; leave the field out instead",
                        concept.id
                    ));
                }
                if field == "example" {
                    prose.set_example(id.clone(), text.trim());
                } else {
                    prose.set_hook(id.clone(), text.trim());
                }
            }
        }
        if let Some(diagram) = &concept.diagram {
            let kind = match diagram.kind.as_str() {
                "flow" => brain_core::diagram::Kind::Flow,
                "cycle" => brain_core::diagram::Kind::Cycle,
                "tree" => brain_core::diagram::Kind::Tree,
                "compare" => brain_core::diagram::Kind::Compare,
                other => {
                    return Err(format!(
                        "the diagram for {:?} is a {other:?}; a diagram is a flow, cycle, \
                         tree or compare",
                        concept.id
                    ))
                }
            };
            let drawn = brain_core::diagram::Diagram {
                kind,
                caption: diagram.caption.as_ref().map(|c| c.trim().to_owned()),
                nodes: diagram
                    .nodes
                    .iter()
                    .map(|n| brain_core::diagram::Node {
                        id: n.id.clone(),
                        label: n.label.clone(),
                    })
                    .collect(),
                edges: diagram
                    .edges
                    .iter()
                    .map(|e| brain_core::diagram::Edge {
                        from: e.from.clone(),
                        to: e.to.clone(),
                        label: e.label.clone(),
                    })
                    .collect(),
                columns: diagram.columns.clone(),
                rows: diagram.rows.clone(),
            };
            drawn.check().map_err(|why| {
                format!("the diagram for {:?} cannot be drawn: {why}", concept.id)
            })?;
            prose.set_diagram(id.clone(), drawn);
        }
    }

    for edge in &content.edges {
        let kind = match edge.kind.as_str() {
            "requires" => brain_core::op::EdgeKind::Requires,
            "part_of" => brain_core::op::EdgeKind::PartOf,
            "example_of" => brain_core::op::EdgeKind::ExampleOf,
            "contradicts" => brain_core::op::EdgeKind::Contradicts,
            other => {
                return Err(format!(
                    "unknown edge kind {other:?} from {:?} to {:?}; expected requires, \
                     part_of, example_of or contradicts",
                    edge.from, edge.to
                ))
            }
        };
        builder.edge(ConceptId::new(&edge.from), kind, ConceptId::new(&edge.to));
    }

    let graph = builder.build().map_err(|error| format!("{error}"))?;

    let mut deck = brain_core::deck::CardDeck::new();
    for card in content.cards {
        if card.id.is_empty() {
            return Err(format!(
                "a card about {:?} has no id; an id is what ties a question to the \
                 history of answering it",
                card.concept
            ));
        }
        deck.insert(
            CardId::new(&card.id),
            brain_core::deck::DeckCard {
                concept: ConceptId::new(&card.concept),
                prompt: card.prompt,
                answer: card.answer,
            },
        );
    }

    let mut syllabi = brain_core::syllabus::SyllabusSet::new();
    for exam in content.exams {
        if exam.id.is_empty() {
            return Err("an exam has no id; the id is what an ExamChosen op names".to_owned());
        }
        let mut syllabus = brain_core::syllabus::Syllabus::new(ExamId::new(&exam.id))
            .named(exam.name.as_deref().unwrap_or_default());
        for entry in exam.concepts {
            let weight = weight_from(&entry.weight, &exam.id, &entry.concept)?;
            let mut node =
                brain_core::syllabus::SyllabusNode::new(ConceptId::new(&entry.concept), weight)
                    .seen_in(entry.papers_in_ten);
            for format in &entry.formats {
                node = node.in_format(format_from(format, &entry.concept)?);
            }
            syllabus = syllabus.with(node);
        }
        syllabi = syllabi.with(syllabus);
    }

    let loaded = LoadedDto {
        concepts: graph.len(),
        edges: graph.edges().count(),
        cards: deck.len(),
        exams: syllabi.exams().count(),
        named: lexicon.len(),
        ambiguous: lexicon.ambiguous().len(),
        explained: prose.len(),
    };
    session.set_graph(graph);
    session.set_deck(deck);
    session.set_syllabus(syllabi);
    session.set_lexicon(lexicon);
    session.set_prose(prose);

    encode(&loaded)
}

/// A weight word from the bundle.
///
/// Refused rather than defaulted. A typo silently landing on `rare` would put a
/// core concept at the bottom of every roadmap, and nothing downstream could
/// tell that from a curator's honest judgement.
fn weight_from(word: &str, exam: &str, concept: &str) -> Result<Weight, String> {
    match word {
        "rare" => Ok(Weight::Rare),
        "occasional" => Ok(Weight::Occasional),
        "common" => Ok(Weight::Common),
        "core" => Ok(Weight::Core),
        other => Err(format!(
            "unknown weight {other:?} for {concept:?} in {exam:?}; expected rare,              occasional, common or core"
        )),
    }
}

/// A question format from the bundle.
fn format_from(word: &str, concept: &str) -> Result<QuestionFormat, String> {
    match word {
        "problem_solving" => Ok(QuestionFormat::ProblemSolving),
        "data_sufficiency" => Ok(QuestionFormat::DataSufficiency),
        "data_interpretation" => Ok(QuestionFormat::DataInterpretation),
        "quant_comparison" => Ok(QuestionFormat::QuantComparison),
        "reading_comprehension" => Ok(QuestionFormat::ReadingComprehension),
        "critical_reasoning" => Ok(QuestionFormat::CriticalReasoning),
        "sentence_correction" => Ok(QuestionFormat::SentenceCorrection),
        "text_completion" => Ok(QuestionFormat::TextCompletion),
        "logical_reasoning" => Ok(QuestionFormat::LogicalReasoning),
        other => Err(format!("unknown question format {other:?} on {concept:?}")),
    }
}

// ---- sync ----

/// Everything after `after`, up to `limit` ops, ready to send.
///
/// The client half of the protocol in `brain_core::sync`, and the door that
/// was missing: the routes existed, the protocol existed, and no surface
/// could say which of its ops the server had not seen yet - so every surface
/// had exactly two options, send the whole archive or send nothing.
///
/// `more` is what makes a large first sync finish. A caller that ignored it
/// would push one page and believe it was done, and the ops past the page
/// boundary would sit on the device forever with nothing ever asking again.
pub fn ops_since(session: &Session, after: u64, limit: usize) -> Result<String, String> {
    let mut ops = Vec::new();
    session
        .log()
        .read_after(Seq::new(after), &mut ops)
        .map_err(|error| format!("could not read the log: {error}"))?;

    let limit = if limit == 0 { brain_core::sync::PAGE } else { limit };
    let more = ops.len() > limit;
    ops.truncate(limit);

    encode(&SinceDto { head: session.head().get(), more, ops })
}

/// Folds ops pulled from a server in, and answers with the ones it took.
///
/// # Why the server's sequence numbers are dropped on the way in
///
/// `Session::absorb` reinstates ops at the positions they carry, and that is
/// right for the client `brain_core::sync` describes - one that holds a
/// synced log of server-numbered ops beside an outbox of unnumbered ones.
///
/// This app is not that client and cannot be. It records locally the moment
/// something happens, because a review has to change the queue while the
/// phone is in a tunnel, and recording mints a local position. So this
/// device already has a #5, the server has its own #5, and they are not the
/// same op. Reinstating a pulled op at the number it arrived with would put
/// somebody else's op on top of one of theirs.
///
/// So an op's **id** is its identity here and its sequence number is local
/// bookkeeping. Pulled ops are offered as pending, exactly as an archive
/// import is: the log mints fresh local positions and skips any id it
/// already holds. The server's numbering survives where it is actually
/// needed - as the cursor saying what to ask for next - and nowhere else.
///
/// The reply carries the ops actually taken, because a caller that persists
/// the log has to write exactly those and nothing else.
pub fn merge(session: &mut Session, ops_json: &str) -> Result<String, String> {
    let ops: Vec<brain_core::Op> = serde_json::from_str(ops_json)
        .map_err(|error| format!("these are not ops: {error}"))?;

    // Only the ops the log did not already hold come back, so a caller that
    // persists the answer unconditionally never writes a duplicate line. The
    // batch folds once, in the order things happened (ADR-0067).
    let taken = session.merge(ops).map_err(|error| format!("could not merge: {error}"))?;

    encode(&MergedDto { merged: taken.len(), head: session.head().get(), ops: taken })
}

/// What migrating a log from `stored_version` would do, one line per step.
///
/// Worth logging before a migration runs: if something goes wrong after,
/// knowing which steps ran is most of the diagnosis.
pub fn migration_plan(stored_version: u32) -> Result<String, String> {
    encode(&brain_core::migrate::plan(stored_version))
}

/// Replays stored ops, migrating them forward first.
///
/// `stored_version` is the schema the ops were written at. Older logs come
/// forward automatically; a log from a *newer* build is refused, because
/// guessing at a field this build has never heard of would corrupt it.
pub fn load(
    session: &mut Session,
    stored_version: u32,
    ops_json: &str,
) -> Result<usize, String> {
    session.load_stored_json(stored_version, ops_json).map_err(|e| e.to_string())
}

/// Packs the whole log into a portable archive.
///
/// Returns the archive as a JSON string ready to be written to a file. This
/// is the one call that is linear in the size of the log and returns all of
/// it, so a surface should treat it as a download rather than a query.
pub fn export(session: &Session, now_ms: f64) -> Result<String, String> {
    encode(&session.export(at(now_ms)))
}

/// Merges an archive back in.
///
/// Returns what it did: the ops that were new, committed at their new
/// positions and ready to persist, plus how many were already held. Never
/// destroys anything - see [`brain_core::archive`].
pub fn import(session: &mut Session, archive_json: &str) -> Result<String, String> {
    let payload: serde_json::Value = serde_json::from_str(archive_json)
        .map_err(|e| format!("this file is not JSON: {e}"))?;

    let outcome = session.import(&payload).map_err(|e| e.to_string())?;

    encode(&ImportedDto {
        added: outcome.added.len(),
        already_had: outcome.already_had,
        from_schema: outcome.manifest.schema,
        exported_at: outcome.manifest.exported_at.as_millis() as f64,
        // Serialised straight from the ops. Going through `serde_json::Value`
        // first builds a whole intermediate tree per op, which measured at
        // 1.93s for a 36k-op import against 272ms without it - the tree,
        // not the import, was the cost. See `extension/test/cost.cjs`.
        ops: &outcome.added,
    })
}

/// Records something that happened.
///
/// Takes a pending op as JSON, returns the committed op as JSON for the
/// caller to persist. The returned op carries its sequence number, so
/// storage never has to invent one.
pub fn append(session: &mut Session, pending_json: &str) -> Result<String, String> {
    let pending: PendingOp =
        serde_json::from_str(pending_json).map_err(|e| format!("malformed op: {e}"))?;

    let op = session.record(pending).map_err(|e| e.to_string())?;

    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

pub mod ai;
pub mod busy;
pub mod butler;
pub mod catch;
pub mod facts;
pub mod finding;
pub mod found_dates;
pub mod intentions;
pub mod life;
pub mod link;
pub mod party;
pub mod practice;
pub mod ready;
pub mod rules;
pub mod signals;
pub mod sources;
pub mod tasks;

/// Everything a home screen needs, in one call.
///
/// One round trip rather than six, because each crossing of this boundary
/// costs a serialisation and the popup opens on a keystroke.
pub fn today(session: &Session, now_ms: f64) -> Result<String, String> {
    let now = at(now_ms);
    let agenda = session.agenda(now);
    let progress = session.progress(now);
    let lead = session.lead(now);

    encode(&TodayDto {
        headline: lead.said,
        headline_kind: lead.kind.word(),
        headline_concept: lead.about.as_ref().map(id_of),
        due_cards: agenda.due.len(),
        due_minutes: agenda.review_minutes,
        inbox_count: agenda.inbox,
        inbox_minutes: agenda.inbox_minutes,
        slipping: agenda.slipping.len(),
        next_to_learn: agenda.next_to_learn.iter().map(id_of).collect(),
        census: census_of(session, now),
        exams: session.exams().iter().map(|exam| exam.as_str().to_owned()).collect(),
        offer: agenda.offer.map(|feature| feature_name(&feature).to_owned()),
        concepts_known: progress.touched,
        mastered: progress.mastered,
        rest: agenda.is_at_rest(),
        mix: agenda
            .mix
            .as_ref()
            .map(|mix| MixDto { lead: mix.lead.as_str().to_owned(), said: mix.said.clone() }),
        pacing: agenda.pacing.as_ref().map(|pacing| pacing.said.clone()),
        sitting: agenda.sitting,
        recall: session.within_recall(now),
        season: brain_core::season::term_at(now.instant()).map(|term| term.name()),
    })
}

/// The reader's study as a landscape, for the top of Today (ADR-0094).
///
/// **Composed here, drawn there.** The core decides which of the surface's
/// stored elements appear, where and in what state - a mountain per path, a
/// tree per concept at its temperature, mist for what is slipping, a lantern
/// per piece of today's work, the season's marks - and a surface draws them
/// from its own library. So two surfaces that draw a scene draw the same one.
///
/// `utc_offset_minutes` places *today* for the lanterns.
pub fn scene(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    scene_json(&session.scene(at(now_ms), utc_offset_minutes))
}

/// A composed scene as the boundary sends it.
///
/// Public so a fixture composed without a log (`examples/landscape.rs`) goes
/// out in exactly the shape `brain_scene` answers in, rather than a copy of it
/// that drifts the first time a field is added.
pub fn scene_json(scene: &brain_core::scene::Scene) -> Result<String, String> {
    encode(&SceneDto {
        season: scene.season.map(|season| season.word()),
        peaks: scene
            .peaks
            .iter()
            .map(|peak| PeakDto {
                exam: peak.exam.as_str().to_owned(),
                x: peak.x,
                height: peak.height,
                recall: peak.recall,
                form: peak.form,
            })
            .collect(),
        trees: scene
            .trees
            .iter()
            .map(|tree| TreeDto {
                concept: id_of(&tree.concept),
                x: tree.x,
                depth: tree.depth,
                // Null when the temperature is not known - a partner who
                // shares their shape and not its warmth (ADR-0096) - so a
                // surface cannot draw a guess as a claim.
                stage: tree.known.then_some(tree.stage),
            })
            .collect(),
        mist: scene.mist,
        lanterns: scene.lanterns,
        work: WorkDto {
            answered: scene.work.answered,
            written: scene.work.written,
            saved: scene.work.saved,
        },
        light: LightDto {
            phase: scene.light.phase.word(),
            sun: scene.light.sun,
            across: scene.light.across,
            hour: scene.light.hour,
        },
        due: scene.due,
        clouds: scene.clouds,
    })
}

/// The landscape on Today. See [`scene`].
#[derive(Serialize)]
struct SceneDto {
    /// `spring`, `summer`, `autumn` or `winter`; null outside the solar-term
    /// table.
    season: Option<&'static str>,
    peaks: Vec<PeakDto>,
    /// Farthest first, the order they are painted in.
    trees: Vec<TreeDto>,
    /// 0 to 1: what was learned and is slipping, over what was learned.
    mist: f64,
    /// 0 to 5. Only lit ones exist.
    lanterns: u32,
    /// What lit them.
    work: WorkDto,
    /// The hour's light (ADR-0095).
    light: LightDto,
    /// Cards due now: the review button's own count.
    due: u32,
    /// 0 to 6: a cloud per five due, and a clear sky when nothing is.
    clouds: u32,
}

/// The light over the scene: the reader's clock and the time of year, never
/// their place (ADR-0095).
#[derive(Serialize)]
struct LightDto {
    /// `night`, `dawn`, `golden`, `day` or `dusk`.
    phase: &'static str,
    /// The sun's height in degrees; negative below the horizon.
    sun: f64,
    /// 0 (east, left) to 1 (west, right).
    across: f64,
    /// Local hours from midnight.
    hour: f64,
}

/// One mountain: one followed path.
#[derive(Serialize)]
struct PeakDto {
    exam: String,
    /// 0 (left) to 1 (right), clear of the moon.
    x: f64,
    /// 0 to 1 of the tallest a peak may be.
    height: f64,
    /// How much of the path could be recalled now: its ink.
    recall: f64,
    /// 0 a cone, 1 twin summits, 2 a long ridge.
    form: u8,
}

/// One tree: one concept on a followed path.
#[derive(Serialize)]
struct TreeDto {
    concept: String,
    /// The star's own position, so a tree grows where its star was.
    x: f64,
    depth: f64,
    /// Its temperature, which is how it is drawn; null when not known.
    stage: Option<brain_core::projection::Temperature>,
}

/// Today's work, local time.
#[derive(Serialize)]
struct WorkDto {
    answered: u32,
    written: u32,
    saved: u32,
}

/// Where this reader stands with the app, and how long they have stood there.
///
/// `Rapport` and `Archetype` have existed since ADR-0016 and no surface could
/// reach either of them, which meant the one thing the core knew about how well
/// it knows somebody was unreachable by the only things that talk to people.
///
/// **The count travels; the threshold does not.** A surface gets the number of
/// days somebody has actually shown up and the band that puts them in. It does
/// not get "seventeen more days until X", because a countdown to a feature is
/// the thing that turns disclosure into a wall - see the phone book, part one.
///
/// Days are days the reader *did something*, never days since install. Somebody
/// who installed in March and opened it twice is a stranger in August, and the
/// app should still be treating them like one.
pub fn phase(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let standing = session.standing(at(now_ms), utc_offset_minutes);

    encode(&PhaseDto {
        rapport: match standing.rapport {
            Rapport::New => "new",
            Rapport::Familiar => "familiar",
            Rapport::Known => "known",
        }
        .to_owned(),
        active_days: standing.active_days,
        // The name only. `Archetype::describe` renders English, and this crate
        // renders nothing - "you save more than you review" is a sentence in
        // one language for one surface, the same reasoning as `trigger_of`.
        archetype: match standing.archetype {
            Archetype::Unknown => "unknown",
            Archetype::Magpie => "magpie",
            Archetype::Crammer => "crammer",
            Archetype::Steady => "steady",
            Archetype::Deliberate => "deliberate",
        }
        .to_owned(),
    })
}

/// The inbox, newest first.
/// Everything already saved carrying this exact content, newest first.
///
/// **The question a capture asks before it exists.** The library has matched on
/// content hash since it was written and no boundary could reach it, so a reader
/// who saved the same article twice got two of it and the second was
/// indistinguishable from a deliberate re-save. Answers the same rows `inbox`
/// does, so a caller can say *what* it already holds and not merely that it
/// holds something.
pub fn duplicates_of_hash(session: &Session, content_hash: &str) -> Result<String, String> {
    let items: Vec<ItemDto> = session
        .library()
        .with_content_hash(content_hash)
        .into_iter()
        .map(|item| ItemDto {
            id: item.capture.as_str().to_owned(),
            title: item.title.clone(),
            url: item.url.clone(),
            kind: format!("{:?}", item.kind).to_lowercase(),
            minutes: item.minutes(),
            highlights: item.highlights.len(),
            saved_at: item.saved_at.as_millis(),
            state: temperature_name(item.temperature()).to_owned(),
            remind_at: item.remind_at.map(|at| at.as_millis()),
        })
        .collect();
    encode(&items)
}

pub fn inbox(session: &Session) -> Result<String, String> {
    let items: Vec<ItemDto> = session
        .library()
        .in_state(TriageState::Inbox)
        .into_iter()
        .map(|item| ItemDto {
            id: item.capture.as_str().to_owned(),
            title: item.title.clone(),
            url: item.url.clone(),
            kind: format!("{:?}", item.kind).to_lowercase(),
            minutes: item.minutes(),
            highlights: item.highlights.len(),
            saved_at: item.saved_at.as_millis(),
            state: temperature_name(item.temperature()).to_owned(),
            remind_at: item.remind_at.map(|at| at.as_millis()),
        })
        .collect();

    encode(&items)
}

/// The whole library, in its three states.
///
/// [`inbox`] answers one of these and was the only way in, which meant a
/// surface could show what was waiting and nothing else: everything a reader
/// deliberately deferred, and everything they finished, was written to the log
/// and unreachable from the phone forever.
///
/// All three in one call rather than three, because the chips above the list
/// carry counts and a screen that had to ask three times to draw its own header
/// would draw it in stages.
pub fn library(session: &Session) -> Result<String, String> {
    let library = session.library();

    let listed = |state: TriageState| -> Vec<ItemDto> {
        library
            .in_state(state)
            .into_iter()
            .map(|item| ItemDto {
                id: item.capture.as_str().to_owned(),
                title: item.title.clone(),
                url: item.url.clone(),
                kind: format!("{:?}", item.kind).to_lowercase(),
                minutes: item.minutes(),
                highlights: item.highlights.len(),
                saved_at: item.saved_at.as_millis(),
                state: temperature_name(item.temperature()).to_owned(),
                remind_at: item.remind_at.map(|at| at.as_millis()),
            })
            .collect()
    };

    let inbox = listed(TriageState::Inbox);
    let later = listed(TriageState::Later);
    let archived = listed(TriageState::Archived);

    encode(&LibraryDto {
        inbox_count: inbox.len(),
        later_count: later.len(),
        archived_count: archived.len(),
        inbox,
        later,
        archived,
    })
}

/// Concepts and their temperatures, for drawing the map.
///
/// Returns every concept the user has touched. The unlit remainder of a
/// syllabus is the caller's to draw from its own copy - shipping thousands
/// of untouched nodes across this boundary on every render would be wasteful
/// when none of them have changed.
pub fn map_nodes(session: &Session, now_ms: f64) -> Result<String, String> {
    let now = at(now_ms);
    let knowledge = session.knowledge();

    let nodes: Vec<NodeDto> = knowledge
        .concepts()
        .map(|concept| NodeDto {
            id: id_of(concept),
            state: temperature_name(knowledge.temperature(concept, now)).to_owned(),
            recall: knowledge.recall(concept, now),
        })
        .collect();

    encode(&nodes)
}

/// Concepts whose name a reader is typing into the Atlas's search, best first
/// (ADR-0140): `[{id, title, state}]`, `state` as [`map_nodes`] names a
/// temperature. `limit` zero is ten.
pub fn find_concepts(
    session: &Session,
    now_ms: f64,
    query: &str,
    limit: u32,
) -> Result<String, String> {
    let now = at(now_ms);
    let knowledge = session.knowledge();
    let lexicon = session.lexicon();
    let limit = if limit == 0 { 10 } else { limit as usize };
    encode(
        &lexicon
            .find(query, limit)
            .into_iter()
            .map(|concept| FoundConceptDto {
                id: id_of(concept),
                title: lexicon.title(concept),
                state: temperature_name(knowledge.temperature(concept, now)),
            })
            .collect::<Vec<_>>(),
    )
}

/// One concept a search found.
#[derive(Serialize)]
struct FoundConceptDto {
    id: String,
    title: String,
    state: &'static str,
}

/// Every curated edge, for drawing the map.
///
/// The other half of [`map_nodes`], and it exists for the same reason that one
/// does not ship it: `map_nodes` answers only concepts the reader has *touched*,
/// so a surface drawing a map has to hold its own copy of the shape of the
/// world. It was holding that copy by **parsing the content bundle a second
/// time**, which made the surface a second reader of a format this crate
/// already parses - and a second parser is a second set of rules about what an
/// edge is, which will disagree eventually.
///
/// **Curated edges only, and the omission is deliberate.** A prerequisite the
/// reader asserted is an op and lives in the knowledge projection; this is the
/// graph the content shipped. Joining the two is what `workings` does, and it
/// needs both stores plus a temperature per edge - a different answer, at a
/// different size, for a different screen. Widening this one to match would
/// send the whole joined graph across the boundary on every render, which is
/// the exact cost `map_nodes` refuses to pay.
///
/// Ordering is the graph's own, which is sorted, so two calls give the same
/// answer and a surface can rely on the order it draws in.
pub fn map_edges(session: &Session) -> Result<String, String> {
    let edges: Vec<EdgeDto> = session
        .graph()
        .edges()
        .map(|(from, kind, to)| EdgeDto {
            from: id_of(from),
            // Named rather than derived from the enum, and named to match the
            // content bundle's own spelling - which is the same struct this
            // very function returns, so the two can never drift.
            kind: match kind {
                EdgeKind::Requires => "requires",
                EdgeKind::PartOf => "part_of",
                EdgeKind::ExampleOf => "example_of",
                EdgeKind::Contradicts => "contradicts",
            }
            .to_owned(),
            to: id_of(to),
        })
        .collect();

    encode(&edges)
}

/// Every note, newest work first, as a list a surface can draw.
///
/// **The second-brain half of this product, and until 6 Sep 2026 nothing could
/// ask for it.** `Notes` has been folded on every op since it was written and
/// `Session` had no accessor for it, so no wire function could exist and no
/// surface could show a note. See ADR-0048.
pub fn notes(session: &Session) -> Result<String, String> {
    let notes = session.notes();
    // Who links to whom, worked out once for the whole shelf (ADR-0160).
    let backlinks = notes.all_backlinks();
    let pages: Vec<NoteDto> = notes
        .pages()
        .into_iter()
        .map(|page| NoteDto {
            note: page.note.as_str().to_owned(),
            title: page.title.clone(),
            // The first line or so, for a row. Composed here rather than by the
            // surface because `Page` already knows how to skip a heading and
            // stop on a word boundary.
            opening: page.opening(90),
            words: page.words(),
            blocks: page.len(),
            links: page.links(),
            backlinks: backlinks
                .get(&page.note)
                .into_iter()
                .flatten()
                .map(|id| id.as_str().to_owned())
                .collect(),
            pinned: page.pinned,
            archived: page.archived,
        })
        .collect();

    encode(&pages)
}

/// One note: its blocks in order, and what points at it.
pub fn note_page(session: &Session, note_id: &str) -> Result<String, String> {
    let notes = session.notes();
    let note = NoteId::new(note_id);
    let Some(page) = notes.page(&note) else {
        // A note that does not exist is `null`, not an error. A surface that
        // opened a deleted note should draw an absence, not a failure.
        return Ok("null".to_owned());
    };

    encode(&PageDto {
        note: page.note.as_str().to_owned(),
        title: page.title.clone(),
        // **What an editor loads.** The blocks are below it and are what
        // highlights and cards anchor to; this is the same note as one piece of
        // markdown, and saving it back unchanged writes nothing.
        source: page.source(),
        words: page.words(),
        blocks: page
            .in_order()
            .into_iter()
            .map(|held| BlockDto {
                block: held.block.as_str().to_owned(),
                parent: held.parent.as_ref().map(|id| id.as_str().to_owned()),
                order: held.order,
                text: held.text.clone(),
            })
            .collect(),
        links: page.links(),
        tags: page.tags(),
        pinned: page.pinned,
        archived: page.archived,
        // The note's boxes with the block each one is, so a sheet can draw a
        // box to tick without reading the markdown itself (ADR-0110).
        boxes: page
            .checklist()
            .into_iter()
            .map(|(block, done, text)| BoxDto { block: block.as_str().to_owned(), done, text })
            .collect(),
        backlinks: notes
            .backlinks(&note)
            .into_iter()
            .filter_map(|id| notes.page(id))
            .map(|other| NoteRefDto {
                note: other.note.as_str().to_owned(),
                title: other.title.clone(),
                // **Because most notes are untitled.** A backlink is often the
                // first time a note is named anywhere, and a note somebody
                // started by typing rather than by naming has only its first
                // line. Falling back to the id put `note-01M1TQRY…` on screen,
                // which is worse than any sentence.
                opening: other.opening(60),
            })
            .collect(),
    })
}

/// Titles that are linked to and do not exist yet.
///
/// Obsidian calls these unresolved links and they are one of the two things it
/// is famous for. Here they are also a **writing prompt**: a name somebody
/// reached for is a note they already believe should exist.
pub fn wanted_notes(session: &Session) -> Result<String, String> {
    encode(&session.notes().wanted())
}

/// The notes on one shelf, each with a glimpse, and the shelf's labels
/// (ADR-0110).
///
/// **One answer for Today's band and for the grid**, so the two can never
/// disagree about which note leads: Today asks for four notes of three lines,
/// the grid for all of them. `archived` picks the reader's shelf or the ones
/// they put away; `label` narrows it to one `#tag`, empty for every note;
/// `limit` is how many notes, zero for all; `lines` is how much of each note's
/// glimpse to show, between one and twelve.
///
/// `total` is how many notes the shelf holds before the limit, so Today can
/// say how many the grid has; `archived` is how many are put away, so the
/// grid offers its *Archive* shelf only when there is one.
pub fn note_shelf(
    session: &Session,
    archived: bool,
    label: &str,
    limit: u32,
    lines: u32,
) -> Result<String, String> {
    let notes = session.notes();
    let label = label.trim().trim_start_matches('#');
    let shelf = notes.shelf(archived, (!label.is_empty()).then_some(label));
    let total = shelf.len();
    let take = if limit == 0 { total } else { limit as usize };
    let lines = lines.clamp(1, 12) as usize;

    encode(&ShelfDto {
        notes: shelf
            .into_iter()
            .take(take)
            .map(|page| {
                let (glimpse, more) = page.glimpse(lines, 80);
                let (done, boxes) = page.boxes();
                ShelfNoteDto {
                    note: page.note.as_str().to_owned(),
                    title: page.title.clone(),
                    glimpse: glimpse
                        .into_iter()
                        .map(|line| GlimpseDto {
                            look: match line.look {
                                Look::Heading => "heading",
                                Look::Box { .. } => "box",
                                Look::Line => "line",
                            },
                            done: matches!(line.look, Look::Box { done: true }),
                            text: line.text,
                        })
                        .collect(),
                    more,
                    pinned: page.pinned,
                    labels: page.tags(),
                    boxes,
                    boxes_done: done,
                    edited_ms: page.edited.as_millis(),
                }
            })
            .collect(),
        total,
        labels: notes
            .labels(archived)
            .into_iter()
            .map(|(label, notes)| LabelDto { label, notes })
            .collect(),
        archived: notes.shelf(true, None).len(),
    })
}

/// Why the repeatedly-failed cards are being failed.
///
/// Came for free when this crate moved onto `Session` - the composition of
/// readiness, the graph and knowledge already lived there.
pub fn diagnose(session: &Session, now_ms: f64) -> Result<String, String> {
    let found: Vec<DiagnosisDto> = session
        .diagnose(at(now_ms))
        .into_iter()
        .map(|diagnosis| DiagnosisDto {
            card: diagnosis.card.as_str().to_owned(),
            concept: id_of(&diagnosis.concept),
            lapses: diagnosis.lapses,
            missing: diagnosis.missing_prerequisites.iter().map(id_of).collect(),
            verdict: match diagnosis.verdict {
                Verdict::MissingFoundation => "missing_foundation",
                Verdict::NeedsRepetition => "needs_repetition",
                Verdict::NotStruggling => "not_struggling",
            }
            .to_owned(),
        })
        .collect();

    encode(&found)
}

/// What is slipping, worst first.
pub fn forgetting(session: &Session, now_ms: f64) -> Result<String, String> {
    let slipping: Vec<ForgettingDto> = session
        .forgetting(at(now_ms))
        .into_iter()
        .map(|(concept, recall)| ForgettingDto { concept: id_of(&concept), recall })
        .collect();

    encode(&slipping)
}

/// The review queue, each card ready to be asked.
///
/// One call for a whole session rather than one per card: the popup dies
/// after thirty idle seconds, and a queue fetched card by card would be a
/// queue that stops working halfway through.
pub fn due_cards(session: &Session, now_ms: f64) -> Result<String, String> {
    let cards: Vec<DueCardDto> = session
        .due_cards(at(now_ms))
        .into_iter()
        .map(|card| due_card_dto(session, card))
        .collect();

    encode(&cards)
}

/// One card as both queues send it, so `due_cards` and `worth_doing` cannot
/// disagree about what a card says.
fn due_card_dto(session: &Session, card: DueCard) -> DueCardDto {
    DueCardDto {
        from_note: session.card_note(&card.card).map(|page| FromNoteDto {
            note: page.note.as_str().to_owned(),
            title: page.title.clone(),
        }),
        card: card.card.as_str().to_owned(),
        concept: id_of(&card.concept),
        prompt: card.prompt,
        answer: card.answer,
        recall: card.recall,
        lapses: card.lapses,
        is_new: card.is_new,
        schedule: card
            .schedule
            .iter()
            .map(|step| ScheduledDto {
                grade: step.grade as u8,
                interval_days: step.interval,
                stability: step.memory.stability,
            })
            .collect(),
    }
}

/// The roadmap: what to learn, in the order the graph says to learn it.
///
/// The Path screen, which is a destination in the design book and had no
/// boundary call behind it - so the tab existed on paper and could not be
/// built. `Session::roadmap` has been correct and unreachable since it was
/// written.
///
/// Three bands, and the order between them is not negotiable: **recovering
/// something you already knew always beats learning something new.** It
/// costs less and it protects everything built on top of it. Blocked steps
/// stay visible at the end rather than being hidden, because hiding them
/// would make the path feel short and the syllabus feel small.
///
/// Empty until an exam is chosen: the scope comes from the syllabus, and a
/// roadmap over no scope is a roadmap to nowhere rather than an error.
pub fn roadmap(session: &Session, now_ms: f64) -> Result<String, String> {
    let now = at(now_ms);
    let roadmap = session.roadmap(now);

    let band = |priority: Priority| -> Vec<StepDto> {
        roadmap
            .in_band(priority)
            .into_iter()
            .map(|step| StepDto {
                concept: id_of(&step.concept),
                state: temperature_name(step.temperature).to_owned(),
                unlocks: step.unlocks,
                blocked_by: step.blocked_by.iter().map(id_of).collect(),
                // The word, not the multiplier. A surface that received 8.0
                // would have to know the scale to say "core", and inventing that
                // mapping in four places is how two of them end up wrong.
                weight: weight_name(step.weight).to_owned(),
                paths: step.paths.iter().map(|exam| exam.as_str().to_owned()).collect(),
            })
            .collect()
    };

    encode(&RoadmapDto {
        slipping: band(Priority::Slipping),
        ready: band(Priority::Ready),
        blocked: band(Priority::Blocked),
        mastery: roadmap.mastery_fraction(),
        total: roadmap.len(),
        exams: session.exams().iter().map(|exam| exam.as_str().to_owned()).collect(),
        paths: session
            .paths(now)
            .into_iter()
            .map(|path| PathDto {
                exam: path.exam.as_str().to_owned(),
                total: path.total,
                lit: path.lit,
                held: path.held,
                due: path.due,
                days_idle: path
                    .last_touched
                    .map(|last| last.days_until(now.instant()).floor() as i64),
                goal_ms: path.goal.map(|goal| goal.as_millis() as f64),
            })
            .collect(),
    })
}

/// The whole disclosure policy, and where the reader stands on it.
///
/// Every rung: what it unlocks, what has to be true first, whether that is
/// already true, and whether the feature is on. In ladder order.
///
/// **A system that decides what you can see owes you the list.** Progressive
/// disclosure without this screen is indistinguishable from a product that is
/// simply missing features, and the difference matters: nothing here is held
/// back as a reward, and every rung can be switched on early by anybody who
/// wants it.
pub fn ladder(session: &Session, now_ms: f64) -> Result<String, String> {
    let now = at(now_ms);
    let readiness = session.readiness();
    let knowledge = session.knowledge();

    let rungs: Vec<RungDto> = LADDER
        .iter()
        .map(|rung| {
            let (needs, count) = trigger_of(rung.trigger);
            RungDto {
                feature: feature_name(&rung.feature).to_owned(),
                position: rung.position,
                needs: needs.to_owned(),
                count,
                met: readiness.satisfies(rung.trigger, knowledge, now),
                enabled: readiness.is_enabled(rung.feature),
                handled: readiness.already_handled(rung.feature),
            }
        })
        .collect();

    encode(&rungs)
}

/// A trigger, as a name and a number.
///
/// Structural rather than a sentence, for the same reason a concept has no
/// title in the core: this crate renders nothing, and "twenty concepts lit"
/// is a sentence in one language for one surface. The number travels with the
/// name so a caller can say `day 14` or `20 concepts` in its own words.
fn trigger_of(trigger: Trigger) -> (&'static str, u32) {
    match trigger {
        Trigger::CapturesSaved(n) => ("captures_saved", n),
        Trigger::HighlightsMade(n) => ("highlights_made", n),
        Trigger::CardsReviewed(n) => ("cards_reviewed", n),
        Trigger::ConceptsLit(n) => ("concepts_lit", n),
        Trigger::SameCardFailed(n) => ("same_card_failed", n),
        Trigger::SomethingCooling => ("something_cooling", 0),
        Trigger::InboxUnread(n) => ("inbox_unread", n),
        Trigger::VideosSaved(n) => ("videos_saved", n),
        Trigger::NotesWritten(n) => ("notes_written", n),
        Trigger::ActiveDays(n) => ("active_days", n),
        Trigger::ExamsChosen(n) => ("exams_chosen", n),
    }
}

/// Everything one concept's sheet shows, in one call.
///
/// The screen behind a star on the map. One call rather than five, because the
/// sheet opens on a tap and a surface that had to ask separately for the
/// recall, the prerequisites, their temperatures, the weighting and the verdict
/// would draw itself in stages.
///
/// Answers for a concept nobody has touched, and for one that is not in the
/// graph at all - an empty sheet is a truthful sheet.
pub fn concept(session: &Session, concept: &str, now_ms: f64) -> Result<String, String> {
    let now = at(now_ms);
    let id = ConceptId::new(concept);
    let sheet = session.concept_sheet(&id, now);

    encode(&ConceptSheetDto {
        concept: id_of(&sheet.concept),
        state: temperature_name(sheet.temperature).to_owned(),
        recall: sheet.recall,
        days_since_seen: sheet.days_since_seen,
        unlocks: sheet.unlocks,
        cards: sheet.cards,
        due: sheet.due,
        built_on: sheet
            .built_on
            .iter()
            .map(|(prerequisite, temperature)| BuiltOnDto {
                concept: id_of(prerequisite),
                state: temperature_name(*temperature).to_owned(),
            })
            .collect(),
        missing: sheet.missing.iter().map(id_of).collect(),
        examined_by: sheet
            .examined_by
            .iter()
            .map(|(exam, weight)| ExaminedDto {
                exam: exam.as_str().to_owned(),
                weight: weight_name(*weight).to_owned(),
            })
            .collect(),
        verdict: sheet.verdict.map(|verdict| {
            match verdict {
                Verdict::MissingFoundation => "missing_foundation",
                Verdict::NeedsRepetition => "needs_repetition",
                Verdict::NotStruggling => "not_struggling",
            }
            .to_owned()
        }),
        explanation: session.explanation(&id).map(str::to_owned),
        example: session.prose().example(&id).map(str::to_owned),
        hook: session.prose().hook(&id).map(str::to_owned),
        diagram: session.prose().diagram(&id).and_then(|d| d.laid()).map(|laid| DiagramDto {
            kind: laid.kind.word(),
            caption: laid.caption,
            nodes: laid
                .nodes
                .into_iter()
                .map(|n| PlacedDto { id: n.id, label: n.label, x: n.x, y: n.y })
                .collect(),
            edges: laid
                .edges
                .into_iter()
                .map(|e| ArrowDto { from: e.from, to: e.to, label: e.label })
                .collect(),
            layers: laid.layers,
            widest: laid.widest,
            columns: laid.columns,
            rows: laid.rows,
        }),
        questions: questions_about(session, &id),
    })
}

/// The questions a concept's page offers (ADR-0097): the reader's own first,
/// then the syllabus's in id order, at most six, each once.
fn questions_about(session: &Session, concept: &ConceptId) -> Vec<QuestionDto> {
    const MOST: usize = 6;
    let knowledge = session.knowledge();
    let mut seen = std::collections::BTreeSet::new();
    let mut mine = Vec::new();
    for card in knowledge.cards_for(concept) {
        if let Some(state) = knowledge.card(&card) {
            if session.deck().get(&card).is_none() && seen.insert(card.clone()) {
                mine.push(QuestionDto {
                    card: card.to_string(),
                    prompt: state.prompt.clone(),
                    answer: state.answer.clone(),
                    mine: true,
                });
            }
        }
    }
    let theirs =
        session.deck().about(concept).filter(|(card, _)| seen.insert((*card).clone())).map(
            |(card, entry)| QuestionDto {
                card: card.to_string(),
                prompt: entry.prompt.clone(),
                answer: entry.answer.clone(),
                mine: false,
            },
        );
    mine.into_iter().chain(theirs).take(MOST).collect()
}

/// Every exam the loaded content knows, and where the reader stands with it.
///
/// What the first-launch picker is built from. `shares` is the honest version
/// of a claim this product wants to make - *you have already covered a third
/// of the GRE from your CAT work* - and it is a set intersection rather than a
/// similarity guess, so it is either true or the content is wrong.
///
/// Answers with an empty list when the bundle carries no syllabus. A surface
/// showing nothing is right in that case: there is genuinely nothing to pick.
pub fn exams(session: &Session) -> Result<String, String> {
    let syllabi = session.syllabus();
    let chosen = session.exams();

    let offers: Vec<ExamOfferDto> = syllabi
        .exams()
        .map(|exam| {
            // Against everything else already chosen, not against one other
            // exam. Somebody sitting CAT and GRE asking about GMAT wants the
            // head start they actually have, which is the union of the two.
            let others: Vec<&ExamId> = chosen.iter().filter(|other| *other != exam).collect();

            let (concepts, shares) = syllabi.get(exam).map_or((0, 0), |syllabus| {
                let shares = syllabus
                    .concepts()
                    .filter(|concept| {
                        others.iter().any(|other| {
                            syllabi.get(other).is_some_and(|theirs| theirs.covers(concept))
                        })
                    })
                    .count();
                (syllabus.len(), shares)
            });

            ExamOfferDto {
                id: exam.as_str().to_owned(),
                concepts,
                chosen: chosen.contains(exam),
                shares,
            }
        })
        .collect();

    encode(&offers)
}

/// One workings page: how a thing works, drawn at this reader's temperature.
///
/// Everything the page needs in one call, temperatures included. A surface
/// that had to ask for each principle's warmth separately would make N
/// calls to colour a diagram, and a surface that has to do that renders
/// grey instead - which would cost the feature the only thing an
/// encyclopaedia cannot do. See ADR-0013.
///
/// Answers for a concept nobody has ever touched, and for one that is not
/// in the graph at all: an empty page is a truthful page, and refusing
/// would put a gate on curiosity.
pub fn workings(session: &Session, concept: &str, now_ms: f64) -> Result<String, String> {
    let now = at(now_ms);
    let concept = ConceptId::new(concept);
    let knowledge = session.knowledge();
    let found = session.workings(&concept, now);

    let kin = |lit: &[Lit]| -> Vec<LitDto> { lit.iter().map(lit_dto).collect() };

    // `same_principles` is unbounded by design - a principle under two
    // hundred machines has two hundred siblings - and the core has already
    // sorted the good part to the front. Slicing here is transport, not
    // policy: the count travels too, so a surface can say how many it is
    // not showing rather than pretending the list ended.
    let total = found.same_principles.len();
    let shown = found.same_principles.iter().take(SAME_PRINCIPLES_SHOWN);

    encode(&WorkingsDto {
        concept: id_of(&found.concept),
        state: temperature_name(knowledge.temperature(&found.concept, now)).to_owned(),
        rests_on: kin(&found.rests_on),
        made_of: kin(&found.made_of),
        shown_by: kin(&found.shown_by),
        same_principles: shown.map(lit_dto).collect(),
        same_principles_total: total,
        leads_to: kin(&found.leads_to),
        gaps: found.gaps.iter().map(id_of).collect(),
    })
}

/// The companion: one thing worth saying, and what to do with the time.
///
/// `minutes` is how long the user has right now. One call rather than two,
/// because the observation and the plan are read together or not at all.
///
/// The sentence arrives already written, at the user's chosen tone. A model
/// may rewrite it to sound like someone; nothing waits on that, and if the
/// call never happens this is what ships. See ADR-0015.
/// `utc_offset_minutes` is the caller's own offset - in JavaScript,
/// `-new Date().getTimezoneOffset()`, which is positive east of UTC. It
/// crosses the boundary for the same reason `now_ms` does: the core holds
/// no timezone, so anything needing one takes it as an argument.
pub fn check_in(
    session: &Session,
    now_ms: f64,
    minutes: u32,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let found = session.check_in(at(now_ms), minutes, utc_offset_minutes);
    let library = session.library();

    encode(&CheckInDto {
        tone: tone_name(found.tone).to_owned(),
        said: found.said,
        notice: found.notice.as_ref().map(|notice| notice_name(notice.kind()).to_owned()),
        plan: found
            .plan
            .iter()
            .map(|step| {
                // The url is resolved here rather than carried through the
                // core: a `Suggestion` is a decision, and a decision does
                // not need to know how to open a browser tab.
                let capture = match step {
                    Suggestion::Watch { capture, .. }
                    | Suggestion::Read { capture, .. }
                    | Suggestion::Look { capture, .. } => Some(capture),
                    _ => None,
                };

                PlanStepDto {
                    kind: suggestion_name(step).to_owned(),
                    // Named by the lexicon, not by the id's last segment: the
                    // popup said "factors multiples" until 24 Sep 2026.
                    said: step.say_naming(&|concept| session.lexicon().title(concept)),
                    minutes: step.minutes(),
                    capture: capture.map(|id| id.as_str().to_owned()),
                    url: capture.and_then(|id| library.item(id)).map(|item| item.url.clone()),
                    concept: match step {
                        Suggestion::Wander { concept } => Some(id_of(concept)),
                        _ => None,
                    },
                }
            })
            .collect(),
    })
}

/// When the user said they mean to work, and for how long.
///
/// Always answers. With no routine set it returns the default one rather
/// than null, so the caller has no branch to forget - and the default has
/// no days in it, which means "never speak first" without anyone having to
/// encode that rule twice.
pub fn routine(session: &Session) -> Result<String, String> {
    let companion = session.companion();

    encode(&match companion.routine() {
        Some(routine) => RoutineDto {
            days: routine.days.iter().map(|day| weekday_name(*day).to_owned()).collect(),
            hour: routine.hour,
            minutes: u32::from(routine.minutes),
            set: true,
        },
        None => RoutineDto { days: Vec::new(), hour: 19, minutes: 25, set: false },
    })
}

/// What the standing routine came to, over the last four weeks.
///
/// The answer to a question nothing in this system used to ask: `RoutineSet` is
/// an intention and the op log is a record, and they had never been joined.
///
/// **Null when nothing was promised.** A surface must draw that absence rather
/// than zeroes - "0 of 0" reads as an accusation aimed at somebody who never
/// said anything. It is also deliberately not a streak: no consecutive count,
/// nothing to break, and it reports the same fact on a good day as on a bad
/// one.
pub fn kept(session: &Session, now_ms: f64, utc_offset_minutes: i16) -> Result<String, String> {
    let found = session.companion().kept(at(now_ms), utc_offset_minutes);

    encode(&found.map(|kept| {
        KeptDto {
            asked: kept.asked,
            kept: kept.kept,
            by_day: kept
                .by_day
                .iter()
                .map(|row| DayKeptDto {
                    day: weekday_name(row.day).to_owned(),
                    asked: row.asked,
                    kept: row.kept,
                })
                .collect(),
            never: kept.never.iter().map(|day| weekday_name(*day).to_owned()).collect(),
        }
    }))
}

/// The party: who is here, in the order they must be drawn, and what they see.
///
/// Liveness is deliberately absent. Whether somebody showed up today is not in
/// the log and not on the device - it is a day-resolution answer from the
/// server, cached by the surface. ADR-0100 §7 is why, and
/// `projection::party` carries the argument in full.
pub fn party(session: &Session) -> Result<String, String> {
    let party = session.party();

    encode(&PartyDto {
        partners: party
            .roster()
            .into_iter()
            .map(|partner| PartnerDto { id: partner.id.to_string(), name: partner.name })
            .collect(),
        grain: match party.grain() {
            ShareGrain::Nothing => "nothing",
            ShareGrain::Shape => "shape",
            ShareGrain::Warmth => "warmth",
        }
        .to_owned(),
        shares: party.shares_anything(),
        any: !party.is_empty(),
    })
}

/// **What actually leaves the device for the party**, or `null` (ADR-0077).
///
/// `party` above says who may look and at what grain; this is the thing they
/// look at. `null` — the JSON literal — is the answer for a reader who has
/// never allowed sharing and for one who has taken it back, which are the same
/// state and are answered in one place (I-39).
///
/// Concept **ids** and nothing else: the receiver resolves them against the
/// same syllabus they already hold. There is no count, no total, no date, no
/// duration, no recall figure and no name anywhere in here, and
/// `nothing_measurable_about_a_person_leaves_with_their_shape` searches the
/// bytes for all of them. `core::shared` carries the argument in full.
pub fn shared(session: &Session, now_ms: f64) -> Result<String, String> {
    let Some(shared) = session.shared(at(now_ms)) else {
        return encode(&Option::<SharedDto>::None);
    };

    encode(&Some(SharedDto {
        grain: match shared.grain {
            ShareGrain::Nothing => "nothing",
            ShareGrain::Shape => "shape",
            ShareGrain::Warmth => "warmth",
        }
        .to_owned(),
        concepts: shared
            .concepts
            .iter()
            .map(|one| SharedConceptDto {
                id: one.concept.to_string(),
                // Absent rather than null at `shape`, so the field does not
                // exist at all in the bytes that travel.
                state: one.heat.map(|heat| temperature_name(heat).to_owned()),
            })
            .collect(),
        edges: shared
            .edges
            .iter()
            .map(|(from, to)| [from.to_string(), to.to_string()])
            .collect(),
    }))
}

/// Whether the user allowed activity signals to be used.
///
/// Returns false until an op says otherwise. A surface that collects a
/// signal without checking this is breaking rule 4 of `AGENTS.md`, and this
/// method existing is what makes that a choice rather than an accident.
pub fn may_watch(session: &Session) -> bool {
    session.companion().may_watch()
}

/// Fits the forgetting curve to this user, and rebuilds against it.
///
/// The one thing here that genuinely gets better with use. Costs a full
/// replay, so a caller should run it when the device is idle rather than on
/// every open - on a phone, that means charging or backgrounded.
///
/// `steps` is the work budget, in **candidate values, never milliseconds**:
/// a slow phone and a fast desktop given the same number reach the same
/// curve, which is what keeps two devices agreeing about what is due.
/// Pass 0 for the default.
///
/// Returns `null` when there is not enough history or nothing to gain.
pub fn refit(session: &mut Session, steps: u32) -> Result<String, String> {
    let budget = if steps == 0 { Budget::default() } else { Budget { steps } };

    encode(&session.refit(budget).map(|fitted| FittedDto {
        decay: fitted.decay,
        samples: fitted.samples,
        improvement: fitted.improvement(),
    }))
}

// ---- prose in, knowledge out ----------------------------------------------
//
// Three surfaces, three sources of text - a captured page, a photograph, a
// sentence somebody said - and one pipeline after that. Everything below is a
// projection of `brain_core::lexicon` and its two callers, and none of it
// touches the log: matching is a question, not an event. The op that records
// what a person decided to keep is written separately, by an explicit act.

/// What every concept is called.
///
/// The one answer to "what do I put on this row". Surfaces used to work this
/// out themselves - the phone by parsing the content bundle a second time, the
/// extension by splitting the id on `/` - and they disagreed, which is exactly
/// the drift I-9 exists to stop. See ADR-0026.
///
/// Every concept the graph knows is present, titled or not: an untitled one
/// gets a readable form of its own id rather than a blank.
pub fn titles(session: &Session) -> Result<String, String> {
    let lexicon = session.lexicon();
    let named: BTreeMap<String, String> = session
        .knowledge()
        .concepts()
        .chain(session.graph().concepts())
        .map(|concept| (id_of(concept), lexicon.title(concept)))
        .collect();

    encode(&named)
}

/// The concepts a stretch of prose names.
///
/// Used live, on a partial transcript, while somebody is still speaking - and
/// on the text of a photographed page, and on a captured article. Same
/// function, because after the first step they are the same problem.
///
/// `known` is what the caller has already lit, so the reply can say which of
/// these is **new** without the surface diffing two lists. Pass an empty array
/// on the first call.
pub fn heard(session: &Session, said: &str, known: &[String]) -> Result<String, String> {
    let lexicon = session.lexicon();
    // **`Utterance` does the matching, not this function.** It used to run its
    // own loop here, which was a second matcher beside the core's - and the two
    // did not agree about the case that matters: a recogniser revising `Bayes`
    // back to `bays` two words later would have taken the concept out of
    // `named` again, un-lighting a star somebody had just watched arrive.
    // Once named, stays named, and the rule lives in one place.
    let mut utterance = Utterance::resuming(known.iter().map(ConceptId::new).collect());
    let heard = utterance.hear(said, lexicon);

    let name =
        |concept: &ConceptId| TouchedDto { id: id_of(concept), title: lexicon.title(concept) };

    encode(&HeardDto {
        named: heard.named.iter().map(name).collect(),
        fresh: heard.fresh.iter().map(name).collect(),
    })
}

/// A transcript, cleaned up the way the speaker would have typed it.
///
/// Fillers out, a repeated word collapsed, a concept's real spelling restored
/// where the difference is only spelling, a capital at the front and a full
/// stop at the end. Nothing else - see `brain_core::voice::polish` for why each
/// of those and no more.
pub fn polish(session: &Session, said: &str) -> Result<String, String> {
    encode(&voice::polish(said, session.lexicon()))
}

/// Reads a page of OCR lines into paragraphs.
///
/// Takes what iOS Vision and Android ML Kit both hand back - lines with boxes,
/// in no particular order - and returns prose in reading order, columns
/// resolved and hyphenated words repaired. The concepts it touched come back
/// with it, because that is the only reason a photograph is worth taking.
pub fn read_scan(session: &Session, scan_json: &str) -> Result<String, String> {
    let lines: Vec<ScanLineDto> = serde_json::from_str(scan_json)
        .map_err(|error| format!("this is not a page of scanned lines: {error}"))?;

    let scan = Scan::new(
        lines
            .into_iter()
            .map(|line| Line::new(line.text, line.left, line.top, line.right, line.bottom))
            .collect(),
    );

    let lexicon = session.lexicon();
    let text = scan.text();
    let touched = lexicon
        .concepts_in(&text)
        .into_iter()
        .map(|concept| TouchedDto { id: id_of(&concept), title: lexicon.title(&concept) })
        .collect();

    encode(&ScanDto {
        paragraphs: scan.paragraphs(),
        words: text.split_whitespace().count(),
        text,
        touched,
    })
}

/// A phrase that nearly named a concept, with both spellings.
#[derive(Serialize)]
struct AliasDto {
    said: String,
    concept: String,
    title: String,
    why: &'static str,
}

/// A screenshot, read and placed against what the reader knows.
#[derive(Serialize)]
struct ArrivalDto {
    /// `question`, `passage` or `slight`.
    sort: &'static str,
    /// The one line a surface leads with, built in the core so that a phone and
    /// a browser say the same sentence about the same image (I-9).
    note: String,
    paragraphs: Vec<String>,
    /// Everything, as markdown - paragraphs separated by a blank line.
    text: String,
    /// Word count, for `CaptureSaved { words }`.
    words: usize,
    /// Lines of app furniture taken off, and what they said. Shown so a person
    /// can check that the rule was right.
    furniture: Vec<String>,
    about: Option<TouchedDto>,
    touched: Vec<TouchedDto>,
    /// `unlit`, `seen`, `encoded`, `mastered` or `cooling`. Absent when nothing
    /// on the syllabus was named.
    temperature: Option<&'static str>,
    /// Chance of recalling it now. Absent when it has never been studied -
    /// which is not the same as zero, and must not be drawn as zero.
    recall: Option<f64>,
    /// Absent when no exam has been chosen: nothing is outside a scope that
    /// does not exist yet.
    in_scope: Option<bool>,
    missing: Vec<TouchedDto>,
    suggestions: Vec<AliasDto>,
}

/// Reads a screenshot: the page, minus the app it was taken in.
///
/// The same OCR lines [`read_scan`] takes, read as a *screen* rather than a
/// page - a status bar and a tab bar come off first - and then placed against
/// what this reader knows. See `core::ingest::Shot` for the two rules and
/// `Session::arrival` for what is added on top of them.
///
/// Writes nothing. The op is written when the person presses save.
pub fn read_shot(session: &Session, scan_json: &str, now_ms: f64) -> Result<String, String> {
    let lines: Vec<ScanLineDto> = serde_json::from_str(scan_json)
        .map_err(|error| format!("this is not a page of scanned lines: {error}"))?;

    let shot = Shot::read(Scan::new(
        lines
            .into_iter()
            .map(|line| Line::new(line.text, line.left, line.top, line.right, line.bottom))
            .collect(),
    ));

    let read = session.arrival(&shot, at(now_ms));
    let page = shot.page();
    let named =
        |found: &Named| TouchedDto { id: id_of(&found.concept), title: found.title.clone() };

    encode(&ArrivalDto {
        sort: read.sort.word(),
        note: read.note(),
        paragraphs: page.paragraphs(),
        text: shot.text(),
        words: read.words,
        furniture: shot.furniture().iter().map(|line| line.text.clone()).collect(),
        about: read.about.as_ref().map(named),
        touched: read.touched.iter().map(named).collect(),
        temperature: read.temperature.map(temperature_name),
        recall: read.recall,
        in_scope: read.in_scope,
        missing: read.missing.iter().map(named).collect(),
        suggestions: read
            .suggestions
            .iter()
            .map(|alias| AliasDto {
                said: alias.said.clone(),
                concept: id_of(&alias.concept),
                title: alias.title.clone(),
                why: alias.why.word(),
            })
            .collect(),
    })
}

/// What somebody who knew this concept would be likely to mention.
///
/// Free recall, rung fourteen. The list comes from the concept's own cards -
/// nothing is invented - and never includes the concept itself, because saying
/// the name of the thing you were asked about is not evidence.
pub fn recall_prompt(session: &Session, concept: &str) -> Result<String, String> {
    let target = ConceptId::new(concept);
    let lexicon = session.lexicon();
    let recall = Recall::about(&target, session.deck(), lexicon);

    encode(&RecallPromptDto {
        concept: id_of(&target),
        title: lexicon.title(&target),
        expects: recall.expected.len(),
    })
}

/// Marks a spoken free-recall attempt.
///
/// `missed` is the half that matters: the things somebody thought they knew.
/// The grade is derived from coverage and is the grade to record - the caller
/// writes a `CardReviewed` with it, exactly as a flashcard would.
pub fn mark_recall(session: &Session, concept: &str, said: &str) -> Result<String, String> {
    let target = ConceptId::new(concept);
    let lexicon = session.lexicon();
    let marked = Recall::about(&target, session.deck(), lexicon).mark(said, lexicon);

    let name =
        |concept: &ConceptId| TouchedDto { id: id_of(concept), title: lexicon.title(concept) };

    encode(&MarkedDto {
        covered: marked.covered.iter().map(name).collect(),
        missed: marked.missed.iter().map(name).collect(),
        extra: marked.extra.iter().map(name).collect(),
        grade: marked.grade as u8,
    })
}

/// One concept, named.
#[derive(Clone, Serialize)]
struct TouchedDto {
    id: String,
    title: String,
}

/// What a stretch of prose named, and what was new about it.
#[derive(Serialize)]
struct HeardDto {
    named: Vec<TouchedDto>,
    /// Those not in the caller's `known` list. What to animate.
    fresh: Vec<TouchedDto>,
}

/// One line off a photographed page, with its box.
#[derive(serde::Deserialize)]
struct ScanLineDto {
    text: String,
    left: f32,
    top: f32,
    right: f32,
    bottom: f32,
}

/// A photographed page, read.
#[derive(Serialize)]
struct ScanDto {
    paragraphs: Vec<String>,
    /// Everything, as markdown - paragraphs separated by a blank line.
    text: String,
    /// Word count, for `CaptureSaved { words }`.
    words: usize,
    touched: Vec<TouchedDto>,
}

/// What a free-recall attempt is about.
#[derive(Serialize)]
struct RecallPromptDto {
    concept: String,
    title: String,
    /// How many concepts the cards expect to hear. Zero means coverage cannot
    /// be measured and the attempt will be graded on whether anything was said.
    expects: usize,
}

/// How a free-recall attempt went.
#[derive(Serialize)]
struct MarkedDto {
    covered: Vec<TouchedDto>,
    missed: Vec<TouchedDto>,
    extra: Vec<TouchedDto>,
    /// 1 Again to 4 Easy - the same number `card_reviewed_op` takes.
    grade: u8,
}

/// How many review outcomes are available to fit against, and how many are
/// needed.
///
/// So a surface can answer "why has nothing been personalised yet?" with a
/// number rather than a shrug.
pub fn fit_progress(session: &Session) -> Result<String, String> {
    let (have, needed) = session.fit_progress();
    encode(&FitProgressDto { have, needed })
}

/// Fits the **whole twenty-one weight set** to this reader, and rebuilds.
///
/// The expensive twin of [`refit`], which fits one parameter - the shape of
/// the curve - and leaves the other twenty at the population default. Those
/// twenty govern how stability and difficulty *evolve*, and no snapshot can
/// show that: scoring them means replaying every card's whole history under
/// candidate weights. That is why this one costs a thousand model evaluations
/// where the other costs a hundred and twenty-eight.
///
/// `steps` and `rounds` are the grid, and **0 means the default for either**.
/// Counted in steps and rounds rather than milliseconds, for the reason
/// `Budget` is: two devices given the same log and the same numbers must reach
/// identical weights (I-24), and a time-boxed fit finds a different answer on
/// a fast phone than on a slow one.
///
/// Returns `null` and changes nothing when:
///
/// - there are fewer than 400 scorable reviews, or fewer than 40 cards;
/// - the fit did not beat the population default by at least 1% **on chains it
///   never saw**;
/// - or it landed on the weights already in use.
///
/// All three are the common answer and the safe one. A schedule change cannot
/// be undone - you cannot un-forget somebody's cards - so the worst case of
/// fitting has to be that nothing happens (I-25).
pub fn refit_all(session: &mut Session, steps: u32, rounds: u32) -> Result<String, String> {
    let default = Effort::default();
    let effort = Effort {
        steps: if steps == 0 { default.steps } else { steps },
        rounds: if rounds == 0 { default.rounds } else { rounds },
    };

    encode(&session.refit_all(effort).map(|fitted| FitAllDto {
        samples: fitted.samples,
        cards: fitted.cards,
        loss: fitted.loss,
        baseline: fitted.baseline,
        train_loss: fitted.train_loss,
        improvement: fitted.improvement(),
    }))
}

/// How far this reader is from a full-weight fit, in both of its dimensions.
pub fn weight_fit_progress(session: &Session) -> Result<String, String> {
    let (reviews, cards, reviews_needed, cards_needed) = session.weight_fit_progress();
    encode(&WeightFitProgressDto {
        reviews,
        cards,
        reviews_needed,
        cards_needed,
        ready: reviews >= reviews_needed && cards >= cards_needed,
    })
}

/// Chance of recalling a concept on a given date.
///
/// Takes the date rather than an offset, so the caller cannot disagree with
/// the core about how long a day is.
pub fn recall_on(session: &Session, concept: &str, when_ms: f64) -> f64 {
    session.recall_on(&ConceptId::new(concept), at(when_ms))
}

/// How many ops are held.
pub fn op_count(session: &Session) -> usize {
    session.op_count()
}

/// The position of the newest op.
pub fn head(session: &Session) -> u64 {
    session.head().get()
}

/// Builds a `CaptureSaved` op without the caller hand-writing JSON.
///
/// The extension calls this from a content script where getting a field name
/// wrong would fail at runtime rather than at build time. Everything else is
/// constructed in TypeScript, where the shapes are simple enough to be obvious.
#[allow(clippy::too_many_arguments)]
pub fn capture_saved_op(
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
    url: &str,
    title: &str,
    kind: &str,
    content_hash: &str,
    words: u32,
    // How long it runs, for a video. `None` for everything else, and `None` for
    // a video whose page did not say - in which case the behaviour is exactly
    // what it was before the field existed. ADR-0066.
    seconds: Option<u32>,
) -> Result<String, String> {
    let kind = match kind {
        "article" => CaptureKind::Article,
        "video" => CaptureKind::Video,
        "pdf" => CaptureKind::Pdf,
        "selection" => CaptureKind::Selection,
        "bookmark" => CaptureKind::Bookmark,
        other => {
            return Err(format!(
                "unknown capture kind {other:?}; expected article, video, pdf, selection or bookmark"
            ))
        }
    };

    let op = PendingOp::new(
        OpId::new(op_id),
        Timestamp::from_millis(at_ms as i64),
        OpKind::CaptureSaved {
            capture: CaptureId::new(capture_id),
            url: url.to_owned(),
            title: title.to_owned(),
            kind,
            content_hash: content_hash.to_owned(),
            words,
            seconds,
        },
    );

    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

/// What a share from another app becomes (ADR-0102), decided by the core.
///
/// `{"kind": "link", "op": {...}, "capture", "title", "url", "video"}` for a
/// link not kept before - the op is a `CaptureSaved` ready to append, its
/// content hash the SHA-256 of the address exactly as the extension hashes a
/// bookmark; `{"kind": "duplicate", "capture", "title"}` for a link already
/// kept, so a second share adds nothing; `{"kind": "text", "text"}` for words
/// with no link, which the surface keeps as a note; `{"kind": "nothing"}` for
/// an empty share. Nothing is appended here: the surface appends the op, which
/// keeps the one write path every other op has.
pub fn keep_shared(
    session: &Session,
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
    text: &str,
    subject: &str,
) -> Result<String, String> {
    use brain_core::inbound::{self, Inbound};
    use sha2::{Digest, Sha256};
    let answer = match inbound::read(text, subject) {
        Inbound::Nothing => serde_json::json!({ "kind": "nothing" }),
        Inbound::Text(text) => serde_json::json!({ "kind": "text", "text": text }),
        Inbound::Link { url, title, kind } => {
            if let Some(item) = session.library().with_url(&url) {
                serde_json::json!({
                    "kind": "duplicate",
                    "capture": item.capture.as_str(),
                    "title": item.title,
                })
            } else {
                let hash: String = Sha256::digest(url.as_bytes())
                    .iter()
                    .map(|byte| format!("{byte:02x}"))
                    .collect();
                let word = match kind {
                    CaptureKind::Video => "video",
                    _ => "bookmark",
                };
                let op = capture_saved_op(
                    op_id, at_ms, capture_id, &url, &title, word, &hash, 0, None,
                )?;
                let op: serde_json::Value =
                    serde_json::from_str(&op).map_err(|e| format!("could not read op: {e}"))?;
                serde_json::json!({
                    "kind": "link",
                    "op": op,
                    "capture": capture_id,
                    "title": title,
                    "url": url,
                    "video": word == "video",
                })
            }
        }
    };
    Ok(answer.to_string())
}

/// A PDF's words, as a note to keep (ADR-0127): `{note, words, cut}`. `note`
/// is the paragraphs quoted - these were the document's words, not the
/// reader's, as a kept screenshot's are - for `note_save_ops`; empty when the
/// PDF held no text. `cut` says the document held more than was kept.
pub fn document_note(text: &str) -> Result<String, String> {
    let doc = brain_core::page::document(text);
    let note: String =
        doc.paragraphs.iter().map(|p| format!("> {p}")).collect::<Vec<_>>().join("\n\n");
    encode(&serde_json::json!({ "note": note, "words": doc.words, "cut": doc.cut }))
}

/// A bookmark export, read (ADR-0127): `{format, ops, new, already,
/// unreadable, left}`. `ops` are the `CaptureSaved` for every link not kept
/// before, ready to append in order; nothing is appended or fetched here, and
/// each page's words are read only when the reader opens it.
///
/// Ids are minted at the edge: `op_id_prefix` and `capture_id_prefix` each
/// gain `-00000`, `-00001`, ... so ops written in one millisecond still fold
/// in file order (ADR-0067).
pub fn bookmark_import(
    session: &Session,
    text: &str,
    op_id_prefix: &str,
    capture_id_prefix: &str,
    at_ms: f64,
) -> Result<String, String> {
    use sha2::{Digest, Sha256};
    let export = brain_core::bookmarks::read(text);
    let mut ops: Vec<serde_json::Value> = Vec::new();
    let mut already = 0usize;
    for bookmark in &export.links {
        if session.library().with_url(&bookmark.url).is_some() {
            already += 1;
            continue;
        }
        let n = ops.len();
        let hash: String = Sha256::digest(bookmark.url.as_bytes())
            .iter()
            .map(|b| format!("{b:02x}"))
            .collect();
        let op = capture_saved_op(
            &format!("{op_id_prefix}-{n:05}"),
            at_ms,
            &format!("{capture_id_prefix}-{n:05}"),
            &bookmark.url,
            &bookmark.title,
            if bookmark.video { "video" } else { "bookmark" },
            &hash,
            0,
            None,
        )?;
        ops.push(serde_json::from_str(&op).map_err(|e| format!("could not read op: {e}"))?);
    }
    let answer = serde_json::json!({
        "format": export.format,
        "new": ops.len(),
        "already": already,
        "unreadable": export.unreadable,
        "left": export.left,
        "ops": ops,
    });
    Ok(answer.to_string())
}

/// Builds a `CardReviewed` op.
///
/// The single most important op in the system, and the one a surface is most
/// likely to get wrong by hand: `grade` is the model's own 1-4 scale, and a
/// silent off-by-one there would corrupt every schedule without failing.
pub fn card_reviewed_op(
    op_id: &str,
    at_ms: f64,
    card_id: &str,
    grade: u8,
    took_ms: u32,
) -> Result<String, String> {
    reviewed_op(op_id, at_ms, card_id, grade, took_ms, None, None)
}

/// The one place a `CardReviewed` is built, with or without observations.
///
/// Private, so the only way to attach `revealed_ms` or `via` is through
/// [`review_ops_observed`], which checks the reader allowed it first.
fn reviewed_op(
    op_id: &str,
    at_ms: f64,
    card_id: &str,
    grade: u8,
    took_ms: u32,
    revealed_ms: Option<u32>,
    via: Option<AnswerVia>,
) -> Result<String, String> {
    let grade = match grade {
        1 => Grade::Again,
        2 => Grade::Hard,
        3 => Grade::Good,
        4 => Grade::Easy,
        other => return Err(format!("unknown grade {other}; expected 1 Again to 4 Easy")),
    };

    let op = PendingOp::new(
        OpId::new(op_id),
        Timestamp::from_millis(at_ms as i64),
        OpKind::CardReviewed { card: CardId::new(card_id), grade, took_ms, revealed_ms, via },
    );

    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

/// Turns an edited note into the ops that bring it up to date.
///
/// **This is what makes an editor possible without the surface knowing what a
/// block is.** A reader edits one piece of text; `blocks::reconcile` works out
/// which existing block each new line *is*, so a paragraph that did not change
/// keeps its id and every highlight and card anchored to it survives (I-7).
/// Writing block ops from a surface's own diff would break that on the first
/// inserted paragraph, silently.
///
/// `fresh` is a pool of block ids **minted at the edge**, per ADR-0005 — ids do
/// not come from here. The pool is drawn from only when a genuinely new block
/// appears, so a save that changes nothing consumes none and produces no ops.
/// Running out is an error naming how many more were needed rather than a
/// silent truncation.
///
/// Returns a JSON array of ops, in order, for the caller to append.
pub fn note_save_ops(
    session: &Session,
    op_id_prefix: &str,
    at_ms: f64,
    note_id: &str,
    text: &str,
    fresh: &[String],
) -> Result<String, String> {
    let note = NoteId::new(note_id);
    let existing: Vec<Block> = session
        .notes()
        .page(&note)
        .map(|page| {
            page.in_order()
                .into_iter()
                .map(|held| Block {
                    id: held.block.clone(),
                    parent: held.parent.clone(),
                    order: held.order,
                    text: held.text.clone(),
                })
                .collect()
        })
        .unwrap_or_default();

    let incoming = markdown::parse(text);

    let mut pool = fresh.iter();
    let mut short = 0usize;
    let changes = blocks::reconcile(&existing, &incoming, || match pool.next() {
        Some(id) => BlockId::new(id),
        None => {
            short += 1;
            // Reconcile needs an id to continue; this one is reported as an
            // error below and never reaches an op.
            BlockId::new("")
        }
    });
    if short > 0 {
        return Err(format!("{short} more block ids were needed than were supplied"));
    }

    // `PendingOp`, exactly like every other builder here: a sequence number is
    // the server's to assign, and the caller appends these the same way it
    // appends a single built op.
    let ops: Vec<PendingOp> = changes
        .into_iter()
        .enumerate()
        .map(|(n, change)| {
            let kind = match change {
                Change::Upsert { block, parent, order, text } => {
                    OpKind::BlockUpserted { note: note.clone(), block, parent, order, text }
                }
                Change::Remove { block } => OpKind::BlockRemoved { block },
            };
            PendingOp::new(
                OpId::new(format!("{op_id_prefix}-{n}")),
                Timestamp::from_millis(at_ms as i64),
                kind,
            )
        })
        .collect();

    serde_json::to_string(&ops).map_err(|e| format!("could not encode ops: {e}"))
}

/// Builds a `NoteCreated` op.
///
/// A note starts empty and untitled; the first block and the title are separate
/// ops, because a surface should be able to create the page before the reader
/// has decided either.
pub fn note_created_op(op_id: &str, at_ms: f64, note_id: &str) -> Result<String, String> {
    encode_op(op_id, at_ms, OpKind::NoteCreated { note: NoteId::new(note_id) })
}

/// Builds a `NoteTitled` op.
pub fn note_titled_op(
    op_id: &str,
    at_ms: f64,
    note_id: &str,
    title: &str,
) -> Result<String, String> {
    if title.trim().is_empty() {
        return Err("a title cannot be blank; leave it untitled instead".to_owned());
    }
    encode_op(
        op_id,
        at_ms,
        OpKind::NoteTitled { note: NoteId::new(note_id), title: title.to_owned() },
    )
}

/// Builds a `NotePinned` op: a note kept at the top of the shelf, or let go of
/// (ADR-0110).
pub fn note_pinned_op(
    op_id: &str,
    at_ms: f64,
    note_id: &str,
    pinned: bool,
) -> Result<String, String> {
    encode_op(op_id, at_ms, OpKind::NotePinned { note: NoteId::new(note_id), pinned })
}

/// Builds a `NoteArchived` op: a note put away, or brought back (ADR-0110).
pub fn note_archived_op(
    op_id: &str,
    at_ms: f64,
    note_id: &str,
    archived: bool,
) -> Result<String, String> {
    encode_op(op_id, at_ms, OpKind::NoteArchived { note: NoteId::new(note_id), archived })
}

/// Ticks or unticks one box in a note, as the ops that do it (ADR-0110).
///
/// **The box's own block, rewritten in place**: the same id, parent and order,
/// and a source that differs in the one character inside the box
/// ([`markdown::check`]), so a card or highlight anchored to that line
/// survives (I-7). A box already in the state asked for writes nothing - an
/// empty array, as an unchanged save is. A block that is not a box is refused
/// rather than edited, because ticking a paragraph is not a thing to do
/// quietly.
///
/// Returns a JSON array of ops, as [`note_save_ops`] does, so a surface
/// appends both the same way.
pub fn note_check_ops(
    session: &Session,
    op_id_prefix: &str,
    at_ms: f64,
    note_id: &str,
    block_id: &str,
    done: bool,
) -> Result<String, String> {
    let note = NoteId::new(note_id);
    let block = BlockId::new(block_id);
    let notes = session.notes();
    let page = notes.page(&note).ok_or_else(|| format!("no note {note_id}"))?;
    let held = page.block(&block).ok_or_else(|| format!("{block_id} is not in {note_id}"))?;
    let text =
        markdown::check(&held.text, done).ok_or_else(|| format!("{block_id} is not a box"))?;

    let ops: Vec<PendingOp> = if text == held.text {
        Vec::new()
    } else {
        vec![PendingOp::new(
            OpId::new(format!("{op_id_prefix}-0")),
            Timestamp::from_millis(at_ms as i64),
            OpKind::BlockUpserted {
                note,
                block,
                parent: held.parent.clone(),
                order: held.order,
                text,
            },
        )]
    };
    serde_json::to_string(&ops).map_err(|e| format!("could not encode ops: {e}"))
}

/// Builds a `BlockUpserted` op - a block written or rewritten.
///
/// **Upsert, so a surface never has to know whether the block exists.** The
/// block id is minted at the edge and is stable across edits to its neighbours
/// (I-7), which is what lets a card or a highlight keep pointing at the right
/// paragraph after the one above it is rewritten.
pub fn block_upserted_op(
    op_id: &str,
    at_ms: f64,
    note_id: &str,
    block_id: &str,
    parent: Option<&str>,
    order: u32,
    text: &str,
) -> Result<String, String> {
    encode_op(
        op_id,
        at_ms,
        OpKind::BlockUpserted {
            note: NoteId::new(note_id),
            block: BlockId::new(block_id),
            parent: parent.map(BlockId::new),
            order,
            text: text.to_owned(),
        },
    )
}

/// Builds a `BlockRemoved` op.
pub fn block_removed_op(op_id: &str, at_ms: f64, block_id: &str) -> Result<String, String> {
    encode_op(op_id, at_ms, OpKind::BlockRemoved { block: BlockId::new(block_id) })
}

/// Every highlight in one saved thing, oldest first (ADR-0007).
///
/// `library` carries only a **count** of these, which is the right thing on a
/// list and useless on the page that opens one. The passages themselves are the
/// reason somebody saved it.
///
/// Oldest first, deliberately: highlights are marks made while reading
/// something top to bottom, so the order they were made in is the order they
/// appear on the page. Sorting by anything else would scramble a passage.
///
/// The anchor's `prefix` and `suffix` are **not** sent. They exist to find the
/// text again in a page, which is the content script's job, and a list that
/// carried them would be three times the size for a surface that cannot use
/// them. `exact` is what a reader reads.
pub fn highlights(session: &Session, capture: &str) -> Result<String, String> {
    if capture.trim().is_empty() {
        return Err("a highlight belongs to something saved".to_owned());
    }

    let id = CaptureId::new(capture);
    let mut marks = session.library().highlights_in(&id);
    marks.sort_by_key(|mark| (mark.made_at, mark.highlight.as_str().to_owned()));

    encode(
        &marks
            .into_iter()
            .map(|mark| HighlightDto {
                highlight: mark.highlight.as_str().to_owned(),
                exact: mark.anchor.exact.clone(),
                means: colour_name(mark.colour).to_owned(),
                note: mark.note.clone(),
            })
            .collect::<Vec<_>>(),
    )
}

/// What a highlight's colour means, as a word rather than an ordinal.
fn colour_name(colour: HighlightColour) -> &'static str {
    match colour {
        HighlightColour::Important => "important",
        HighlightColour::Confusing => "confusing",
        HighlightColour::Known => "known",
    }
}

/// Builds a `HighlightAdded` op.
///
/// The anchor is the marked text plus a little either side, **not** an offset:
/// a character range breaks the moment the extractor changes by one word, and
/// the extractor is a density heuristic that changes often.
///
/// Ten arguments, and clippy is right that it is a lot. The alternative is a
/// struct that would be flattened again one layer down at the C boundary, which
/// cannot take one — so the shape here is the boundary's, not this function's.
#[allow(clippy::too_many_arguments)]
pub fn highlight_added_op(
    op_id: &str,
    at_ms: f64,
    highlight_id: &str,
    capture: &str,
    exact: &str,
    prefix: &str,
    suffix: &str,
    start_hint: u32,
    colour: &str,
    note: Option<&str>,
) -> Result<String, String> {
    if exact.trim().is_empty() {
        return Err("a highlight has to mark some text".to_owned());
    }
    encode_op(
        op_id,
        at_ms,
        OpKind::HighlightAdded {
            highlight: HighlightId::new(highlight_id),
            capture: CaptureId::new(capture),
            // **The anchor carries its neighbours, not an offset.** A character
            // range breaks the moment the extractor changes by one word; the
            // exact text plus a little either side survives a re-render, which
            // is the whole reason `TextAnchor` has this shape.
            anchor: TextAnchor {
                exact: exact.to_owned(),
                prefix: prefix.to_owned(),
                suffix: suffix.to_owned(),
                start_hint,
            },
            colour: highlight_colour(colour)?,
            note: note.map(str::to_owned).filter(|n| !n.trim().is_empty()),
        },
    )
}

/// The wire spelling of a highlight colour, refused rather than defaulted.
///
/// A colour here is a *meaning* - worth remembering, not understood, already
/// known - and defaulting an unknown one would file a confusion as something
/// the reader already knows.
fn highlight_colour(name: &str) -> Result<HighlightColour, String> {
    match name {
        "important" => Ok(HighlightColour::Important),
        "confusing" => Ok(HighlightColour::Confusing),
        "known" => Ok(HighlightColour::Known),
        other => Err(format!("unknown highlight colour: {other}")),
    }
}

/// Builds an `EdgeAsserted` op - a link the reader drew themselves.
///
/// **Typed, and there is no untyped option.** An untyped "these are related"
/// link is what makes a knowledge graph decorative, which is the single
/// clearest thing this product has learnt from the tools it is competing with.
pub fn edge_asserted_op(
    op_id: &str,
    at_ms: f64,
    from: &str,
    kind: &str,
    to: &str,
) -> Result<String, String> {
    if from == to {
        return Err("a concept cannot stand on itself".to_owned());
    }
    encode_op(
        op_id,
        at_ms,
        OpKind::EdgeAsserted {
            from: ConceptId::new(from),
            to: ConceptId::new(to),
            kind: edge_kind(kind)?,
        },
    )
}

/// Builds an `EdgeRetracted` op.
pub fn edge_retracted_op(
    op_id: &str,
    at_ms: f64,
    from: &str,
    kind: &str,
    to: &str,
) -> Result<String, String> {
    encode_op(
        op_id,
        at_ms,
        OpKind::EdgeRetracted {
            from: ConceptId::new(from),
            to: ConceptId::new(to),
            kind: edge_kind(kind)?,
        },
    )
}

/// One op, encoded. Every builder above funnels through here.
fn encode_op(op_id: &str, at_ms: f64, kind: OpKind) -> Result<String, String> {
    let op = PendingOp::new(OpId::new(op_id), Timestamp::from_millis(at_ms as i64), kind);
    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

/// The wire spelling of an edge kind, refused rather than defaulted.
///
/// Defaulting an unrecognised kind to `Requires` would put a prerequisite in
/// somebody's graph that they did not draw, and prerequisites decide what the
/// app tells them they are not ready for.
fn edge_kind(name: &str) -> Result<EdgeKind, String> {
    match name {
        "requires" => Ok(EdgeKind::Requires),
        "part_of" => Ok(EdgeKind::PartOf),
        "example_of" => Ok(EdgeKind::ExampleOf),
        "contradicts" => Ok(EdgeKind::Contradicts),
        other => Err(format!("unknown edge kind: {other}")),
    }
}

/// Builds a `CardCreated` op.
///
/// The door that did not exist. Every projection over review history was
/// built and tested, the scheduler was fitted to real curves, and no surface
/// could put a single card into a log - so the review queue was structurally
/// empty for every reader who ever installed this.
///
/// `concept` may be one the graph has never heard of. Arriving at an idea
/// from outside the syllabus is a thing this product deliberately allows, and
/// refusing the card would be the app telling somebody their own question was
/// not on the list.
pub fn card_created_op(
    op_id: &str,
    at_ms: f64,
    card_id: &str,
    concept: &str,
    prompt: &str,
    answer: &str,
) -> Result<String, String> {
    // `source` is for a card cut from something the reader wrote, and
    // `card_from_note_op` fills it in. A fabricated block id here would point
    // at nothing.
    card_op(op_id, at_ms, card_id, concept, None, prompt, answer)
}

/// Builds a `CardCreated` op for a card the reader made from one of their
/// notes (ADR-0117 §6).
///
/// The source is **the note's first block, chosen here** and not by the
/// surface, so Review can say *From your note Ratios* and open it. A block
/// rather than the note because that is what `CardCreated` has always
/// carried; the core reads the note back through it even after the line is
/// rewritten away. A note with no words yet has no block to name, and the
/// card is made with no source rather than refused - the reader's question is
/// still theirs.
#[allow(clippy::too_many_arguments)]
pub fn card_from_note_op(
    session: &Session,
    op_id: &str,
    at_ms: f64,
    card_id: &str,
    concept: &str,
    note_id: &str,
    prompt: &str,
    answer: &str,
) -> Result<String, String> {
    let source = session
        .notes()
        .page(&NoteId::new(note_id))
        .and_then(|page| page.in_order().into_iter().next())
        .map(|held| held.block);
    card_op(op_id, at_ms, card_id, concept, source, prompt, answer)
}

fn card_op(
    op_id: &str,
    at_ms: f64,
    card_id: &str,
    concept: &str,
    source: Option<BlockId>,
    prompt: &str,
    answer: &str,
) -> Result<String, String> {
    if prompt.trim().is_empty() {
        return Err("a card needs a question; an empty prompt can never be answered".to_owned());
    }
    if answer.trim().is_empty() {
        return Err("a card needs an answer; there would be nothing to reveal".to_owned());
    }

    let op = PendingOp::new(
        OpId::new(op_id),
        Timestamp::from_millis(at_ms as i64),
        OpKind::CardCreated {
            card: CardId::new(card_id),
            concept: ConceptId::new(concept),
            source,
            prompt: prompt.to_owned(),
            answer: answer.to_owned(),
        },
    );

    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

/// Everything answering one card writes: one op, or two.
///
/// **The call a review screen should make.** `card_reviewed_op` alone is
/// correct only for a card the log already holds, and a surface that used it
/// on a curated question would write a review of a card that, as far as every
/// projection is concerned, does not exist - `Knowledge` drops such a review
/// on the floor by design, so the answer would vanish silently and the
/// question would come back tomorrow unchanged.
///
/// So the decision lives here, once, rather than in three surfaces that would
/// each have to remember it (invariant I-9). A curated question is copied
/// into the reader's own log the first time they answer it - prompt, answer
/// and all - and from then on it is theirs: it survives being dropped from a
/// later syllabus, and their history stays readable, which is the whole
/// promise of an append-only log. See [`brain_core::deck`].
///
/// The ops come back in the order they must be recorded, creation first.
/// Stopping between them leaves a card that exists and has not been answered,
/// which is a true statement about the world; the other order would leave a
/// review of nothing.
///
/// The creation op's id is derived from the one given, so a retry after a
/// crash produces the same two ids and the log refuses both as duplicates -
/// which is what op ids are for.
pub fn review_ops(
    session: &Session,
    op_id: &str,
    at_ms: f64,
    card_id: &str,
    grade: u8,
    took_ms: u32,
) -> Result<String, String> {
    review_ops_observed(session, op_id, at_ms, card_id, grade, took_ms, None, None)
}

/// [`review_ops`], with what the reader allowed to be noticed about the answer.
///
/// `revealed_ms` is how long the question was on screen before the answer was
/// shown; `via` is `tap` or `voice`. **Consent is checked here rather than
/// trusted from the caller** (ADR-0057): for a reader who has not allowed
/// observing, both are dropped before the op is built, so a surface that
/// forgot to ask cannot write them into a log that keeps everything forever.
#[allow(clippy::too_many_arguments)]
pub fn review_ops_observed(
    session: &Session,
    op_id: &str,
    at_ms: f64,
    card_id: &str,
    grade: u8,
    took_ms: u32,
    revealed_ms: Option<u32>,
    via: Option<&str>,
) -> Result<String, String> {
    let via = via.map(answer_via_from).transpose()?;
    let (revealed_ms, via) =
        if session.usage().may_observe() { (revealed_ms, via) } else { (None, None) };
    let card = CardId::new(card_id);
    let mut ops: Vec<serde_json::Value> = Vec::with_capacity(2);

    if !session.knowledge().holds(&card) {
        let Some(entry) = session.deck().get(&card) else {
            return Err(format!(
                "no card {card_id}: it is not in this reader's log and not in the \
                 loaded deck, so there is nothing to review"
            ));
        };

        let created = card_created_op(
            &format!("{op_id}~new"),
            at_ms,
            card_id,
            entry.concept.as_str(),
            &entry.prompt,
            &entry.answer,
        )?;
        ops.push(decode(&created)?);
    }

    let reviewed = reviewed_op(op_id, at_ms, card_id, grade, took_ms, revealed_ms, via)?;
    ops.push(decode(&reviewed)?);

    encode(&ops)
}

/// Reads an op back out of the string it was just encoded into.
///
/// Only used to put ops into an array. Cheap next to what a caller does with
/// them, and it keeps every op in this module built by exactly one function.
fn decode(op_json: &str) -> Result<serde_json::Value, String> {
    serde_json::from_str(op_json).map_err(|e| format!("could not re-read an op: {e}"))
}

/// Builds the op recording that the reader wants this capture back at a time.
///
/// One per capture: calling it again for the same capture moves the reminder,
/// because the log is ordered and the last op wins. `at_ms` is a wall-clock
/// instant the surface computed, not an offset - the core holds no clock, and
/// "in three hours" is a question only the surface can answer. ADR-0066.
pub fn reminder_set_op(
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
    remind_at_ms: f64,
) -> Result<String, String> {
    let op = PendingOp::new(
        OpId::new(op_id),
        Timestamp::from_millis(at_ms as i64),
        OpKind::ReminderSet {
            capture: CaptureId::new(capture_id),
            at: Timestamp::from_millis(remind_at_ms as i64),
        },
    );

    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

/// Builds the op recording that the reader no longer wants this one back.
///
/// A later fact, never an erasure. Clearing a capture that has no reminder is
/// not an error; it is a statement that ends up true either way. ADR-0066.
pub fn reminder_cleared_op(
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
) -> Result<String, String> {
    let op = PendingOp::new(
        OpId::new(op_id),
        Timestamp::from_millis(at_ms as i64),
        OpKind::ReminderCleared { capture: CaptureId::new(capture_id) },
    );

    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

/// Builds the op moving a capture through the queue: `inbox`, `later` or
/// `archived`.
///
/// The extension wrote this one by hand as a tagged object until the phone
/// needed it too - exactly the JSON this crate exists so that no surface writes.
/// A place the queue does not have is refused by name rather than defaulted,
/// because a default here would quietly archive something.
pub fn capture_triaged_op(
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
    state: &str,
) -> Result<String, String> {
    let state = match state {
        "inbox" => TriageState::Inbox,
        "later" => TriageState::Later,
        "archived" => TriageState::Archived,
        other => {
            return Err(format!(
                "{other:?} is not a place in the queue: it is inbox, later or archived"
            ))
        }
    };
    let op = PendingOp::new(
        OpId::new(op_id),
        Timestamp::from_millis(at_ms as i64),
        OpKind::CaptureTriaged { capture: CaptureId::new(capture_id), state },
    );

    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

/// Builds the `ConceptTouched` op a workings page writes when it is opened.
///
/// Narrow on purpose. `TouchSource` is a tagged enum and `TouchDepth` is an
/// ordered one, and both are the kind of shape a caller hand-writing JSON gets
/// wrong in a way nothing catches until a temperature is quietly wrong months
/// later. A page can only ever record *read it, here*, so neither is a
/// parameter - see ADR-0013.
pub fn concept_read_op(op_id: &str, at_ms: f64, concept: &str) -> Result<String, String> {
    let op = PendingOp::new(
        OpId::new(op_id),
        Timestamp::from_millis(at_ms as i64),
        OpKind::ConceptTouched {
            concept: ConceptId::new(concept),
            depth: TouchDepth::Seen,
            via: TouchSource::Workings,
        },
    );

    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

/// Builds the op recording that the user took the companion up on something.
///
/// The only feedback signal in the system, and deliberately not a question.
/// "Was this helpful?" measures politeness as much as usefulness; what someone
/// actually clicks cannot be answered dishonestly. See ADR-0016.
pub fn suggestion_followed_op(op_id: &str, at_ms: f64, kind: &str) -> Result<String, String> {
    let kind = match kind {
        "review" => SuggestionKind::Review,
        "watch" => SuggestionKind::Watch,
        "read" => SuggestionKind::Read,
        "look" => SuggestionKind::Look,
        "wander" => SuggestionKind::Wander,
        other => {
            return Err(format!(
                "unknown suggestion {other:?}; expected review, watch, read, look or wander"
            ))
        }
    };

    build(op_id, at_ms, OpKind::SuggestionFollowed { kind })
}

/// Builds the op recording that the companion said something.
///
/// Written the moment a notice is *shown*, not when it is dismissed: the rule
/// is one hearing, and a user who closes the popup mid-sentence has still heard
/// it. Recording on dismissal would let the same line return forever to anyone
/// who never clicks.
pub fn notice_shown_op(op_id: &str, at_ms: f64, notice: &str) -> Result<String, String> {
    let notice = match notice {
        "known_but_slow" => NoticeKind::KnownButSlow,
        "saved_and_never_opened" => NoticeKind::SavedAndNeverOpened,
        "reading_without_reviewing" => NoticeKind::ReadingWithoutReviewing,
        "slipping_while_saving" => NoticeKind::SlippingWhileSaving,
        "nothing_due" => NoticeKind::NothingDue,
        "back_after_absence" => NoticeKind::BackAfterAbsence,
        "exam_pace" => NoticeKind::ExamPace,
        "principle_travelled" => NoticeKind::PrincipleTravelled,
        "best_hour" => NoticeKind::BestHour,
        "known_rhythm" => NoticeKind::KnownRhythm,
        "never_takes_these" => NoticeKind::NeverTakesThese,
        other => return Err(format!("unknown notice {other:?}")),
    };

    build(op_id, at_ms, OpKind::NoticeShown { notice })
}

/// Builds the op recording how the user wants to be spoken to.
pub fn tone_chosen_op(op_id: &str, at_ms: f64, tone: &str) -> Result<String, String> {
    let tone = match tone {
        "plain" => Tone::Plain,
        "warm" => Tone::Warm,
        "roast" => Tone::Roast,
        other => return Err(format!("unknown tone {other:?}; expected plain, warm or roast")),
    };

    build(op_id, at_ms, OpKind::ToneChosen { tone })
}

/// Builds the op recording when the user means to work.
///
/// `days` is a comma-separated list of `mon`..`sun`. A list rather than a
/// bitmask because these ops get read in diffs, and `"mon,wed,fri"` can be read.
pub fn routine_set_op(
    op_id: &str,
    at_ms: f64,
    days: &str,
    hour: u8,
    minutes: u16,
) -> Result<String, String> {
    if hour > 23 {
        return Err(format!("hour {hour} is not a time of day"));
    }

    let days: Result<Vec<Weekday>, String> = days
        .split(',')
        .map(str::trim)
        .filter(|day| !day.is_empty())
        .map(|day| match day {
            "mon" => Ok(Weekday::Mon),
            "tue" => Ok(Weekday::Tue),
            "wed" => Ok(Weekday::Wed),
            "thu" => Ok(Weekday::Thu),
            "fri" => Ok(Weekday::Fri),
            "sat" => Ok(Weekday::Sat),
            "sun" => Ok(Weekday::Sun),
            other => Err(format!("unknown day {other:?}; expected mon..sun")),
        })
        .collect();

    let days = days?;
    if days.is_empty() {
        return Err("a routine needs at least one day".to_owned());
    }

    build(op_id, at_ms, OpKind::RoutineSet { days, hour, minutes })
}

/// Builds the op recording that the user allowed - or withdrew - the use of
/// activity signals.
///
/// Separate from every other preference on purpose. This is the one the user is
/// asked for out loud, and having it as its own op means the answer, and every
/// change of mind, is auditable in the log rather than buried in a settings
/// blob. See ADR-0015 and rule 4 of `AGENTS.md`.
pub fn watching_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    build(op_id, at_ms, OpKind::WatchingAllowed { granted })
}

/// Builds the op that allows, or withdraws, observing - ADR-0057.
///
/// The first-start question. `true` lets the surface record how the reader
/// studies - the pause before a reveal, where a review is put down, which
/// places they open, whether they answer aloud; `false` stops it and makes the
/// core forget what it had concluded. Either can be written at any time, and
/// every change of mind stays in the log where it can be audited.
pub fn observing_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    build(op_id, at_ms, OpKind::ObservingAllowed { granted })
}

/// Builds the op that switches the plan's adaptations on or off - ADR-0056.
///
/// `false` returns the plain plan: no lead path among several, no pacing of new
/// concepts, no runs sized to the reader. Nothing that is true changes, only
/// what is offered first. With no such op the adaptations are on.
pub fn adapting_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    build(op_id, at_ms, OpKind::AdaptingAllowed { granted })
}

/// Builds the op that allows, or withdraws, catching one source - ADR-0080.
///
/// `source` is `"screenshot"` or `"clipboard"`, and they are separate grants
/// on purpose: one wants the phone's photo library, the other sees what people
/// paste. Saying yes to either must never say yes to the other.
///
/// **This authorises noticing, not recording.** Nothing about a caught thing
/// may be read, hashed or written to the log until the reader taps Keep, which
/// is the whole reason this is compatible with rule 4 of `AGENTS.md`. A
/// surface that reads a screenshot to draw a nicer offer has broken that and
/// needs its own ADR.
pub fn catching_allowed_op(
    op_id: &str,
    at_ms: f64,
    source: &str,
    granted: bool,
) -> Result<String, String> {
    let source = match source {
        "screenshot" => Catch::Screenshot,
        "clipboard" => Catch::Clipboard,
        "folder" => Catch::Folder,
        other => {
            return Err(format!(
                "unknown catch source {other}; expected screenshot, clipboard or folder"
            ))
        }
    };
    build(op_id, at_ms, OpKind::CatchingAllowed { source, granted })
}

/// Builds `AskingAllowed` (ADR-0143): whether the reader's own AI may word an
/// answer from the passages a question cites.
pub fn asking_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    build(op_id, at_ms, OpKind::AskingAllowed { granted })
}

/// Builds `FocusAllowed` (ADR-0128): whether Study mode may be offered.
pub fn focus_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    build(op_id, at_ms, OpKind::FocusAllowed { granted })
}

/// Builds the op that allows, or withdraws, an AI app the reader connected
/// reading one part of what is here - ADR-0089.
///
/// `connector` is `"studied"` or `"notes"`, and they are separate grants on
/// purpose: what somebody studied and what they wrote are different
/// disclosures, and saying yes to one must never say yes to the other.
pub fn connector_allowed_op(
    op_id: &str,
    at_ms: f64,
    connector: &str,
    granted: bool,
) -> Result<String, String> {
    let connector = connector_from(connector)?;
    build(op_id, at_ms, OpKind::ConnectorAllowed { connector, granted })
}

/// A connector from its wire word.
fn connector_from(word: &str) -> Result<Connector, String> {
    match word {
        "studied" => Ok(Connector::Studied),
        "notes" => Ok(Connector::Notes),
        "day" => Ok(Connector::Day),
        other => Err(format!("unknown connector {other}; expected studied, notes or day")),
    }
}

/// Builds the op carrying the reader's Edit Today - ADR-0195.
///
/// `setup` is `student`, `work`, `learner` or `just_the_day`: the setup the
/// list started from. `bands` is a comma-separated list in draw order, from
/// `get_back_to`, `due_soon`, `timetable`, `review`, `goals`, `money`,
/// `food_water`, `practice`, `come_back`, `notes` and `next`. **An empty
/// string is a legal list** - every section off, the timeline alone - and is
/// not the same as never having chosen, which is the absence of any op.
///
/// The whole list every time: a tap on a setup sends its sections, a switch
/// or a drag sends the whole list again with the same setup. Sending one band
/// per op would make two devices reordering independently a merge with no
/// right answer.
///
/// **Refused**, rather than quietly cleaned: an unknown word, a band of the
/// old Today (`noticed`, `waiting` and the rest, which the new Today does not
/// draw), and a band named twice. Each means the surface has a bug, and
/// swallowing it would hide that. The spine - the date, the sentence, the
/// timeline with Needs you in it - is not in the vocabulary at all.
///
/// `tiles` is the comma-separated list of the sections drawn as tiles
/// (ADR-0195 §6), each also in `bands`; the rest draw as rows. Empty means
/// every section is rows. A tile not in `bands`, or named twice, is refused.
pub fn today_set_op(
    op_id: &str,
    at_ms: f64,
    setup: &str,
    bands: &str,
    tiles: &str,
) -> Result<String, String> {
    let setup = brain_core::projection::SETUPS
        .into_iter()
        .find(|s| brain_core::today::setup_word(*s) == setup)
        .ok_or_else(|| {
            format!("unknown setup {setup}; expected student, work, learner or just_the_day")
        })?;
    let mut wanted: Vec<Band> = Vec::new();
    for name in bands.split(',').map(str::trim).filter(|name| !name.is_empty()) {
        let band = brain_core::projection::SECTIONS
            .iter()
            .copied()
            .find(|band| name_of(*band) == name)
            .ok_or_else(|| format!("unknown section {name}"))?;
        if wanted.contains(&band) {
            return Err(format!("section {name} was named twice"));
        }
        wanted.push(band);
    }
    // A tile is a look of a section on Today, so naming one that is not on
    // it is a surface's mistake - refused rather than quietly dropped.
    let mut tiled: Vec<Band> = Vec::new();
    for name in tiles.split(',').map(str::trim).filter(|name| !name.is_empty()) {
        let band = wanted
            .iter()
            .copied()
            .find(|band| name_of(*band) == name)
            .ok_or_else(|| format!("tile {name} is not a section on Today"))?;
        if tiled.contains(&band) {
            return Err(format!("tile {name} was named twice"));
        }
        tiled.push(band);
    }
    build(
        op_id,
        at_ms,
        OpKind::TodayComposed { bands: wanted, setup: Some(setup), tiles: tiled },
    )
}

/// Builds the op recording that a place in the app was opened.
///
/// **Refused unless the reader allowed observing.** An op cannot be taken back
/// out of an append-only log, so the check that matters is this one, before
/// the op exists - not the fold's, after it.
pub fn place_visited_op(
    session: &Session,
    op_id: &str,
    at_ms: f64,
    place: &str,
) -> Result<String, String> {
    refuse_unless_observing(session, "place_visited_op")?;
    build(op_id, at_ms, OpKind::PlaceVisited { place: place_from(place)? })
}

/// Builds the op recording that a review was put down with cards still left.
///
/// Refused unless observing is allowed, and refused when nothing was left: a
/// review that ran to the end was finished, not left.
pub fn review_left_op(
    session: &Session,
    op_id: &str,
    at_ms: f64,
    answered: u32,
    left: u32,
) -> Result<String, String> {
    refuse_unless_observing(session, "review_left_op")?;
    if left == 0 {
        return Err("a review with nothing left was finished, not left; there is \
                    nothing to record"
            .to_owned());
    }
    build(op_id, at_ms, OpKind::ReviewLeft { answered, left })
}

/// Whether the reader allowed the app to notice how they study. ADR-0057.
pub fn may_observe(session: &Session) -> bool {
    session.usage().may_observe()
}

/// What the app has noticed, whether it is allowed to, and the run length it
/// sizes reviews by.
///
/// The receipt that sits beside the switch on You. `noticed` arrives already
/// worded, and is empty for everybody who said no.
pub fn usage(session: &Session) -> Result<String, String> {
    encode(&UsageDto {
        observing: session.usage().may_observe(),
        adapting: session.may_adapt(),
        noticed: session.noticed(),
        sitting: session.sitting(),
    })
}

/// What [`usage`] answers.
#[derive(Serialize)]
struct UsageDto {
    observing: bool,
    /// Whether the plan adapts to how the reader studies (ADR-0056). True
    /// until they switch it off.
    adapting: bool,
    noticed: Vec<String>,
    sitting: Option<u32>,
}

/// What the app may notice elsewhere on the phone, and what has been answered.
///
/// Four fields rather than two, because "no" and "not asked" are different
/// screens: one says the reader turned it off, the other has never come up.
pub fn catching(session: &Session) -> Result<String, String> {
    let shape = session.shape();
    encode(&CatchingDto {
        screenshot: shape.may_catch(Catch::Screenshot),
        clipboard: shape.may_catch(Catch::Clipboard),
        screenshot_answered: shape.answered_about(Catch::Screenshot),
        clipboard_answered: shape.answered_about(Catch::Clipboard),
        folder: shape.may_catch(Catch::Folder),
        folder_answered: shape.answered_about(Catch::Folder),
    })
}

/// What [`catching`] answers.
#[derive(Serialize)]
struct CatchingDto {
    screenshot: bool,
    clipboard: bool,
    screenshot_answered: bool,
    clipboard_answered: bool,
    /// The linked folder (ADR-0126).
    folder: bool,
    folder_answered: bool,
}

/// Which connectors are open: `{studied, notes, day}`. ADR-0089, ADR-0175.
pub fn connectors(session: &Session) -> Result<String, String> {
    let shape = session.shape();
    encode(&ConnectorsDto {
        studied: shape.may_connect(Connector::Studied),
        notes: shape.may_connect(Connector::Notes),
        day: shape.may_connect(Connector::Day),
    })
}

/// What [`connectors`] answers.
#[derive(Serialize)]
struct ConnectorsDto {
    studied: bool,
    notes: bool,
    day: bool,
}

/// A new reader's first steps on Today (ADR-0176): `[{key, title, said,
/// done, concept, skill}]`, `key` one of `timetable`, `keep`, `learn`,
/// `practise`, `path` - what a tap opens - with `concept` the topic `learn`
/// starts and `skill` the skill `practise` opens. An empty list once all
/// are done or the reader said *Not now* (`offer_declined` with the key
/// `first-steps`), and the card is gone.
pub fn first_steps(session: &Session, now_ms: f64) -> Result<String, String> {
    encode(
        &session
            .first_steps(at(now_ms))
            .into_iter()
            .map(|s| FirstStepDto {
                key: s.key,
                title: s.title,
                said: s.said,
                done: s.done,
                concept: s.concept.as_ref().map(id_of),
                skill: s.skill.as_ref().map(|id| id.as_str().to_owned()),
            })
            .collect::<Vec<_>>(),
    )
}

#[derive(Serialize)]
struct FirstStepDto {
    key: &'static str,
    title: String,
    said: String,
    done: bool,
    concept: Option<String>,
    skill: Option<String>,
}

/// What an AI app the reader connected may read about their day, or `null`
/// while that connector is closed (ADR-0175): `{as_of_ms, today, said,
/// blocks: [{start, minutes, kind, title}], week_said, week: [{day, line,
/// due}], due: [{title, due}], exercise}`.
///
/// **Built by `connect::day` and only there**: this shapes it and adds
/// nothing. `phone_json` is what the phone read today, as the day takes it,
/// so the copy is the day Today shows - with every meeting called Busy,
/// whatever the reader allowed (ADR-0192, I-87).
pub fn day_copy(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
    phone_json: &str,
) -> Result<String, String> {
    let phone = signals::phone_from(phone_json)?;
    let Some(day) = brain_core::connect::day(session, at(now_ms), utc_offset_minutes, &phone)
    else {
        return Ok("null".to_owned());
    };
    encode(&DayCopyDto {
        as_of_ms: now_ms,
        today: day.today,
        said: day.said,
        blocks: day
            .blocks
            .into_iter()
            .map(|b| DayBlockDto {
                start: b.start,
                minutes: b.minutes,
                kind: b.kind,
                title: b.title,
            })
            .collect(),
        week_said: day.week_said,
        week: day
            .week
            .into_iter()
            .map(|d| DayAheadDto { day: d.day, line: d.line, due: d.due })
            .collect(),
        due: day.due.into_iter().map(|d| DueDto { title: d.title, due: d.due }).collect(),
        exercise: day.exercise,
    })
}

#[derive(Serialize)]
struct DayCopyDto {
    as_of_ms: f64,
    today: String,
    said: Option<String>,
    blocks: Vec<DayBlockDto>,
    week_said: String,
    week: Vec<DayAheadDto>,
    due: Vec<DueDto>,
    exercise: Option<String>,
}

#[derive(Serialize)]
struct DayBlockDto {
    start: String,
    minutes: u32,
    kind: &'static str,
    title: String,
}

#[derive(Serialize)]
struct DayAheadDto {
    day: String,
    line: String,
    due: Vec<String>,
}

#[derive(Serialize)]
struct DueDto {
    title: String,
    due: String,
}

/// Builds the op that allows, changes or withdraws noticing a drift - ADR-0099.
///
/// `places_json` is a JSON list of what the reader typed, in any shape a
/// person pastes (`https://www.YouTube.com/feed`); each is normalised by
/// `drift::place` and a duplicate is kept once. **Refused, not repaired**, when
/// granting with no place that is a host, with more than twelve, or with a
/// wait outside 10 to 120 minutes: the reader chose those words and those
/// minutes, and a surface that sent something else should hear about it rather
/// than record a setting nobody chose. Withdrawing needs none of it.
pub fn drifting_allowed_op(
    op_id: &str,
    at_ms: f64,
    granted: bool,
    places_json: &str,
    minutes: u32,
) -> Result<String, String> {
    let typed: Vec<String> =
        serde_json::from_str(places_json).map_err(|e| format!("places: {e}"))?;
    let mut places: Vec<String> = Vec::new();
    for word in &typed {
        match drift::place(word) {
            Some(place) if !places.contains(&place) => places.push(place),
            Some(_) => {}
            None if granted => return Err(format!("{word:?} is not a web address")),
            None => {}
        }
    }
    if granted {
        if places.is_empty() {
            return Err("name at least one place".to_owned());
        }
        if places.len() > drift::MOST_PLACES {
            return Err(format!("at most {} places", drift::MOST_PLACES));
        }
        if !(drift::FEWEST_MINUTES..=drift::MOST_MINUTES).contains(&minutes) {
            return Err(format!(
                "minutes must be {} to {}",
                drift::FEWEST_MINUTES,
                drift::MOST_MINUTES
            ));
        }
    }
    build(op_id, at_ms, OpKind::DriftingAllowed { granted, places, minutes })
}

/// Where the reader drifts and when to say so: `{granted, places, minutes}`,
/// with `granted: false`, no places and the default wait when never set or
/// withdrawn. ADR-0099.
pub fn drifting(session: &Session) -> Result<String, String> {
    let set = session.shape().drifting();
    encode(&DriftingDto {
        granted: set.is_some(),
        places: set.map(|d| d.places.clone()).unwrap_or_default(),
        minutes: set.map_or(drift::DEFAULT_MINUTES, |d| d.minutes),
    })
}

/// What [`drifting`] answers.
#[derive(Serialize)]
struct DriftingDto {
    granted: bool,
    places: Vec<String>,
    minutes: u32,
}

/// Whether the browser may time a tab on this host at all - ADR-0099.
///
/// False until an op names a place this host is. **Ask before timing**, and
/// never keep a host this said no to: that is rule 4 of `AGENTS.md`, and I-75.
pub fn may_notice_drift(session: &Session, host: &str) -> bool {
    session.shape().may_notice_drift(host)
}

/// What to tell a reader `minutes` into a sitting on `host`, or `null`.
///
/// `{said, place, concept}` once the sitting has reached the reader's own wait
/// on one of their places; `concept` is what is slipping, when something is,
/// so a click can go to it. The minutes are an argument: nothing is recorded.
pub fn drift_notice(
    session: &Session,
    host: &str,
    minutes: u32,
    now_ms: f64,
) -> Result<String, String> {
    let Some(notice) = session.drift_notice(host, minutes, at(now_ms)) else {
        return Ok("null".to_owned());
    };
    encode(&DriftNoticeDto {
        said: notice.said,
        place: notice.place,
        concept: notice.concept.as_ref().map(id_of),
    })
}

/// What [`drift_notice`] answers.
#[derive(Serialize)]
struct DriftNoticeDto {
    said: String,
    place: String,
    concept: Option<String>,
}

/// What an AI app the reader connected may read about what they studied, or
/// `null` while that connector is closed. ADR-0089.
///
/// **Built by `connect::studied` and only there**: this function shapes it and
/// adds nothing. `as_of_ms` is the moment it was taken, because a connected
/// app reads a copy, and a copy has to say how old it is.
pub fn studied(session: &Session, now_ms: f64) -> Result<String, String> {
    let now = at(now_ms);
    let Some(studied) = session.studied(now) else {
        return Ok("null".to_owned());
    };
    encode(&StudiedDto {
        as_of_ms: now_ms,
        headline: studied.headline,
        paths: studied
            .paths
            .into_iter()
            .map(|path| StudiedPathDto {
                name: path.name,
                held: path.held,
                lit: path.lit,
                total: path.total,
                due: path.due,
            })
            .collect(),
        concepts: studied
            .concepts
            .into_iter()
            .map(|concept| StudiedConceptDto {
                name: concept.name,
                state: concept.temperature,
                recall: concept.recall,
                days_since_seen: concept.days_since_seen,
            })
            .collect(),
        next: studied.next,
        slipping: studied.slipping,
        gaps: studied
            .gaps
            .into_iter()
            .map(|gap| StudiedGapDto { concept: gap.concept, missing: gap.missing })
            .collect(),
        due: studied.due,
    })
}

/// What [`studied`] answers.
#[derive(Serialize)]
struct StudiedDto {
    as_of_ms: f64,
    headline: String,
    paths: Vec<StudiedPathDto>,
    concepts: Vec<StudiedConceptDto>,
    next: Vec<String>,
    slipping: Vec<String>,
    gaps: Vec<StudiedGapDto>,
    due: usize,
}

/// One followed path in [`StudiedDto`].
#[derive(Serialize)]
struct StudiedPathDto {
    name: String,
    held: usize,
    lit: usize,
    total: usize,
    due: usize,
}

/// One met concept in [`StudiedDto`].
#[derive(Serialize)]
struct StudiedConceptDto {
    name: String,
    state: Temperature,
    recall: Option<f64>,
    days_since_seen: Option<i64>,
}

/// One diagnosed gap in [`StudiedDto`].
#[derive(Serialize)]
struct StudiedGapDto {
    concept: String,
    missing: Vec<String>,
}

/// What an AI app the reader connected may read of what they wrote and saved,
/// or `null` while that connector is closed. ADR-0089.
///
/// Built by `connect::written`: the reader's notes as typed, and what they
/// saved **by title and address only**, never a saved page's body.
pub fn written(session: &Session, now_ms: f64) -> Result<String, String> {
    let Some(written) = session.written() else {
        return Ok("null".to_owned());
    };
    encode(&WrittenDto {
        as_of_ms: now_ms,
        notes: written
            .notes
            .into_iter()
            .map(|note| WrittenNoteDto {
                title: note.title,
                markdown: note.markdown,
                edited_ms: note.edited.as_millis(),
            })
            .collect(),
        saved: written
            .saved
            .into_iter()
            .map(|save| WrittenSaveDto {
                title: save.title,
                url: save.url,
                saved_ms: save.saved_at.as_millis(),
            })
            .collect(),
    })
}

/// What [`written`] answers.
#[derive(Serialize)]
struct WrittenDto {
    as_of_ms: f64,
    notes: Vec<WrittenNoteDto>,
    saved: Vec<WrittenSaveDto>,
}

/// One note in [`WrittenDto`].
#[derive(Serialize)]
struct WrittenNoteDto {
    title: Option<String>,
    markdown: String,
    edited_ms: i64,
}

/// One saved item in [`WrittenDto`].
#[derive(Serialize)]
struct WrittenSaveDto {
    title: String,
    url: String,
    saved_ms: i64,
}

/// What Edit Today shows (ADR-0195).
///
/// `{setup, said, chosen, changed, setups: [{key, name, sections, tiles}],
/// sections: [{key, name, about, on, tile}]}`. `said` is *"Student"* or
/// *"Student, changed"*; `chosen` is false while the setup follows what
/// fills the reader's days. `sections` lists the ones switched on in the
/// reader's order, then the rest in one fixed order: a surface draws it as
/// it comes and sends the switched-on keys, and those drawn as tiles, back
/// to `today_set_op`.
pub fn composition(session: &Session) -> Result<String, String> {
    use brain_core::today;
    let force = session.today_in_force();
    let off = brain_core::projection::SECTIONS.iter().filter(|b| !force.bands.contains(b));
    let sections = force
        .bands
        .iter()
        .map(|b| (*b, true))
        .chain(off.map(|b| (*b, false)))
        .filter_map(|(band, on)| {
            let (name, about) = today::named(band)?;
            // On Today, the look the reader has; off it, the look it takes
            // when switched on, so a surface hands back what it was given.
            let tile = if on {
                force.tiles.contains(&band)
            } else {
                brain_core::projection::tile_by_default(band)
            };
            Some(SectionChoiceDto { key: name_of(band), name, about, on, tile })
        })
        .collect();
    encode(&CompositionDto {
        setup: today::setup_word(force.setup),
        said: today::in_force_said(&force),
        chosen: force.chosen,
        changed: force.changed,
        setups: brain_core::projection::SETUPS
            .into_iter()
            .map(|s| SetupDto {
                key: today::setup_word(s),
                name: today::setup_name(s),
                said: today::setup_said(s),
                sections: brain_core::projection::preset(s)
                    .iter()
                    .copied()
                    .map(name_of)
                    .collect(),
                tiles: brain_core::projection::default_tiles(brain_core::projection::preset(s))
                    .into_iter()
                    .map(name_of)
                    .collect(),
            })
            .collect(),
        sections,
    })
}

/// What [`composition`] answers.
#[derive(Serialize)]
struct CompositionDto {
    setup: &'static str,
    said: String,
    chosen: bool,
    changed: bool,
    setups: Vec<SetupDto>,
    sections: Vec<SectionChoiceDto>,
}

/// One setup Edit Today offers.
#[derive(Serialize)]
struct SetupDto {
    key: &'static str,
    name: &'static str,
    /// Its first three sections by name, the line under it on day one's
    /// last page (ADR-0209).
    said: String,
    /// The setup's own sections, in order: what a tap on it sends back, so
    /// no surface keeps its own copy of a preset.
    sections: Vec<&'static str>,
    /// Which of them are tiles, as the setup has them.
    tiles: Vec<&'static str>,
}

/// One row of Edit Today.
#[derive(Serialize)]
struct SectionChoiceDto {
    key: &'static str,
    name: &'static str,
    /// The line under its name: *"People you said you'd reply to"*.
    about: &'static str,
    on: bool,
    /// Drawn as a tile: on Today, the reader's look; off it, the look it
    /// takes once switched on.
    tile: bool,
}

/// The wire name of a band: the vocabulary `today_set_op` parses and Today's
/// sections carry, so a surface can hand back exactly what it was given.
pub(crate) fn name_of(band: Band) -> &'static str {
    match band {
        Band::Noticed => "noticed",
        Band::Missing => "missing",
        Band::Fading => "fading",
        Band::Asked => "asked",
        Band::Waiting => "waiting",
        Band::Notes => "notes",
        Band::Next => "next",
        Band::Curiosity => "curiosity",
        Band::Day => "day",
        Band::GetBackTo => "get_back_to",
        Band::DueSoon => "due_soon",
        Band::Timetable => "timetable",
        Band::Goals => "goals",
        Band::Money => "money",
        Band::FoodWater => "food_water",
        Band::Practice => "practice",
        Band::ComeBack => "come_back",
        Band::Review => "review",
    }
}

fn refuse_unless_observing(session: &Session, call: &str) -> Result<(), String> {
    if session.usage().may_observe() {
        Ok(())
    } else {
        Err(format!(
            "{call}: the reader has not allowed observing; ask first and record \
             ObservingAllowed (ADR-0057)"
        ))
    }
}

/// A place name from a surface.
///
/// Refused rather than defaulted, like every enum word that crosses this
/// boundary: a typo silently landing on `today` would put a false fact in a
/// log that keeps everything.
fn place_from(word: &str) -> Result<Place, String> {
    Ok(match word {
        "today" => Place::Today,
        "path" => Place::Path,
        "map" => Place::Map,
        "you" => Place::You,
        "review" => Place::Review,
        "library" => Place::Library,
        "notes" => Place::Notes,
        "roadmaps" => Place::Roadmaps,
        "concept" => Place::Concept,
        "note" => Place::Note,
        other => {
            return Err(format!(
                "unknown place {other:?}; expected today, path, map, you, review, library, \
                 notes, roadmaps, concept or note"
            ))
        }
    })
}

/// An answer mode from a surface.
fn answer_via_from(word: &str) -> Result<AnswerVia, String> {
    match word {
        "tap" => Ok(AnswerVia::Tap),
        "voice" => Ok(AnswerVia::Voice),
        other => Err(format!("unknown answer mode {other:?}; expected tap or voice")),
    }
}

/// Builds the op naming when the exam is.
pub fn goal_set_op(
    op_id: &str,
    at_ms: f64,
    exam: &str,
    target_ms: f64,
) -> Result<String, String> {
    build(
        op_id,
        at_ms,
        OpKind::GoalSet {
            exam: ExamId::new(exam),
            target: Timestamp::from_millis(target_ms as i64),
        },
    )
}

/// Builds the op that switches a feature on.
///
/// The other half of the ladder screen. A policy that decides what somebody
/// can see has to be overridable by them, or it is not disclosure, it is a
/// gate - see ADR-0007 and the book's *Starting, and seeing the ladder*.
pub fn feature_enabled_op(op_id: &str, at_ms: f64, feature: &str) -> Result<String, String> {
    build(op_id, at_ms, OpKind::FeatureEnabled { feature: feature_from(feature)? })
}

/// Builds the op recording that a feature was declined. Never offered again.
pub fn feature_dismissed_op(op_id: &str, at_ms: f64, feature: &str) -> Result<String, String> {
    build(op_id, at_ms, OpKind::FeatureDismissed { feature: feature_from(feature)? })
}

/// A feature name from a surface, back into the enum.
///
/// The exact inverse of `feature_name`, and refused rather than defaulted: a
/// typo silently enabling the wrong feature would be indistinguishable from
/// the reader having asked for it.
fn feature_from(name: &str) -> Result<Feature, String> {
    match name {
        "highlighting" => Ok(Feature::Highlighting),
        "flashcards" => Ok(Feature::Flashcards),
        "review_queue" => Ok(Feature::ReviewQueue),
        "map" => Ok(Feature::Map),
        "roadmap_lens" => Ok(Feature::RoadmapLens),
        "prerequisite_diagnosis" => Ok(Feature::PrerequisiteDiagnosis),
        "decay_view" => Ok(Feature::DecayView),
        "triage_tools" => Ok(Feature::TriageTools),
        "watch_queue" => Ok(Feature::WatchQueue),
        "linking" => Ok(Feature::Linking),
        "suggested_links" => Ok(Feature::SuggestedLinks),
        "progress_over_time" => Ok(Feature::ProgressOverTime),
        "subject_filters" => Ok(Feature::SubjectFilters),
        "free_recall" => Ok(Feature::FreeRecall),
        "overlap_view" => Ok(Feature::OverlapView),
        "weekly_review" => Ok(Feature::WeeklyReview),
        other => Err(format!("unknown feature {other:?}")),
    }
}

/// Builds the op that fills the sky.
///
/// The single most consequential op a reader writes: every concept the exam
/// covers enters scope unlit, and with it the roadmap, the census denominator
/// and the map's untouched remainder. Before it there is a graph and no
/// opinion about any of it.
pub fn exam_chosen_op(op_id: &str, at_ms: f64, exam: &str) -> Result<String, String> {
    if exam.is_empty() {
        return Err("an exam needs an id".to_owned());
    }
    build(op_id, at_ms, OpKind::ExamChosen { exam: ExamId::new(exam) })
}

/// Builds the op that takes an exam back out of scope.
///
/// Nothing learned is lost - see `OpKind::ExamDropped`. Only the scope
/// narrows, which is what somebody who picked the wrong one actually wants.
pub fn exam_dropped_op(op_id: &str, at_ms: f64, exam: &str) -> Result<String, String> {
    if exam.is_empty() {
        return Err("an exam needs an id".to_owned());
    }
    build(op_id, at_ms, OpKind::ExamDropped { exam: ExamId::new(exam) })
}

/// Builds the op adding somebody to the party.
///
/// `name` is what *this* reader calls them, and it rides on the op rather than
/// being looked up, because applying an op may never require a lookup outside
/// the log - the row has to draw with the server unreachable. See ADR-0100 §7.
pub fn partner_pinned_op(
    op_id: &str,
    at_ms: f64,
    partner: &str,
    name: &str,
) -> Result<String, String> {
    if partner.is_empty() {
        return Err("a partner needs an id".to_owned());
    }
    let name = name.trim();
    if name.is_empty() {
        // A nameless row cannot be drawn and cannot be sorted, and the roster's
        // only ordering is by name. Refuse here rather than write an op that
        // makes a screen guess.
        return Err("a partner needs a name".to_owned());
    }
    build(
        op_id,
        at_ms,
        OpKind::PartnerPinned { partner: PartnerId::new(partner), name: name.to_owned() },
    )
}

/// Builds the op taking somebody out of the party.
///
/// A retraction, not an erasure: the pinning stays in the log forever (I-1).
pub fn partner_released_op(op_id: &str, at_ms: f64, partner: &str) -> Result<String, String> {
    if partner.is_empty() {
        return Err("a partner needs an id".to_owned());
    }
    build(op_id, at_ms, OpKind::PartnerReleased { partner: PartnerId::new(partner) })
}

/// Builds the op recording how much of the graph the party may see.
///
/// `grain` is `"nothing"`, `"shape"` or `"warmth"`. **An unrecognised value is
/// refused rather than defaulted**, because the two plausible defaults sit on
/// opposite sides of a consent decision: falling back to `nothing` silently
/// ignores somebody turning sharing on, and falling back to anything else
/// shares a graph nobody asked to share. See ADR-0100 §7.
pub fn sharing_allowed_op(op_id: &str, at_ms: f64, grain: &str) -> Result<String, String> {
    let grain = match grain {
        "nothing" => ShareGrain::Nothing,
        "shape" => ShareGrain::Shape,
        "warmth" => ShareGrain::Warmth,
        other => return Err(format!("no such share grain: {other}")),
    };
    build(op_id, at_ms, OpKind::SharingAllowed { grain })
}

/// The shared tail of every op builder above.
fn build(op_id: &str, at_ms: f64, kind: OpKind) -> Result<String, String> {
    let op = PendingOp::new(OpId::new(op_id), Timestamp::from_millis(at_ms as i64), kind);
    serde_json::to_string(&op).map_err(|e| format!("could not encode op: {e}"))
}

// ---- wire format ----

/// The home screen, in one payload.
#[derive(Serialize)]
struct TodayDto {
    /// The sentence the screen leads with. Written by the core so that all
    /// four surfaces describe one morning the same way.
    headline: String,
    /// Which kind of sentence it is: `empty`, `rest`, `slipping`, `next`,
    /// `queue` or `inbox` (ADR-0058). So a surface can state the queue's size
    /// once — on the headline or on its button, never both — without parsing.
    headline_kind: &'static str,
    /// The concept the headline names, when it names one.
    ///
    /// Today draws the headline and, below it, what to learn next. On a
    /// reader's first morning both led with the same concept. Which one a
    /// sentence is about is the core's to say, for the same reason
    /// `headline_kind` is — the alternative is a screen reading prose it did
    /// not write.
    headline_concept: Option<String>,
    due_cards: usize,
    due_minutes: u32,
    inbox_count: usize,
    inbox_minutes: u32,
    slipping: usize,
    next_to_learn: Vec<String>,
    census: BTreeMap<String, usize>,
    /// Which exams are in scope. Empty means nobody has chosen one yet, and
    /// that is the single fact a first launch turns on: no exam, no scope, no
    /// path, and a home screen that should be asking the question instead.
    exams: Vec<String>,
    /// The one feature worth volunteering, if any.
    offer: Option<String>,
    concepts_known: usize,
    mastered: f64,
    /// Whether the maintenance is clear and the reader is owed a day off.
    ///
    /// Not "is there nothing at all to do" - there is always more to learn, and
    /// having more to learn is not a reason to deny somebody the day they
    /// earned. See `Agenda::is_at_rest`.
    rest: bool,
    /// Which followed path leads today and why, in the core's words. Null for
    /// one path, or when no reason is clear-cut. ADR-0056.
    mix: Option<MixDto>,
    /// Why no new concepts arrive today, when that is the case. ADR-0056.
    pacing: Option<String>,
    /// How many cards into a sitting this reader stays sharp. Null until the
    /// calibration has its evidence (I-29).
    sitting: Option<u32>,
    /// How much of what the paths cover could be recalled right now, 0 to 1,
    /// weighted by exam weight - the moon on Today (ADR-0092). Only answered
    /// cards count; a save is exposure, not recall. Null with no path.
    recall: Option<f64>,
    /// The solar term this instant falls in, by its English name - *Autumn
    /// Equinox* (ADR-0092). From a table checked against Japan's National
    /// Astronomical Observatory, never estimated; null outside it.
    season: Option<&'static str>,
}

/// The lead path, and the sentence that explains it.
#[derive(Serialize)]
struct MixDto {
    lead: String,
    said: String,
}

/// Where the reader stands, and how long they have stood there.
#[derive(Serialize)]
struct PhaseDto {
    /// `new`, `familiar` or `known`.
    rapport: String,
    /// Days they actually did something.
    active_days: usize,
    /// How they appear to study. Derived, never stored.
    archetype: String,
}

/// One saved thing, as a list needs it.
#[derive(Serialize)]
struct ItemDto {
    id: String,
    title: String,
    url: String,
    kind: String,
    /// `None` when the content was never measured.
    minutes: Option<u32>,
    highlights: usize,
    saved_at: i64,
    /// How far this item has been worked, as a temperature.
    ///
    /// An item's warmth is not its concept's warmth - see `Item::temperature`.
    /// It travels here because three surfaces draw this row, and the one that
    /// invented the rule locally drew it a different colour from the other two.
    state: String,
    /// When the reader asked to be brought back to this, in epoch milliseconds.
    ///
    /// Absent when they never did, which is almost every row - so it is omitted
    /// rather than sent as null, and a surface written before reminders existed
    /// sees exactly the object it saw before. ADR-0066.
    #[serde(skip_serializing_if = "Option::is_none")]
    remind_at: Option<i64>,
}

/// One concept on the map.
#[derive(Serialize)]
struct NodeDto {
    id: String,
    /// One of `unlit`, `seen`, `encoded`, `mastered`, `cooling`.
    state: String,
    /// Current recall probability, 0.0 to 1.0.
    recall: f64,
}

/// One note, as a row.
#[derive(Serialize)]
struct NoteDto {
    note: String,
    title: Option<String>,
    opening: Option<String>,
    words: usize,
    blocks: usize,
    links: Vec<String>,
    backlinks: Vec<String>,
    pinned: bool,
    archived: bool,
}

/// One note, opened.
#[derive(Serialize)]
struct PageDto {
    note: String,
    title: Option<String>,
    source: String,
    words: usize,
    blocks: Vec<BlockDto>,
    links: Vec<String>,
    tags: Vec<String>,
    pinned: bool,
    archived: bool,
    boxes: Vec<BoxDto>,
    backlinks: Vec<NoteRefDto>,
}

/// One box in an opened note: the block a tick rewrites (ADR-0110).
#[derive(Serialize)]
struct BoxDto {
    block: String,
    done: bool,
    text: String,
}

/// What [`note_shelf`] answers.
#[derive(Serialize)]
struct ShelfDto {
    notes: Vec<ShelfNoteDto>,
    total: usize,
    labels: Vec<LabelDto>,
    archived: usize,
}

/// One note on a shelf, on Today or in the grid. **Not a card**: a card is
/// asked in review (`docs/glossary.md`).
#[derive(Serialize)]
struct ShelfNoteDto {
    note: String,
    title: Option<String>,
    glimpse: Vec<GlimpseDto>,
    more: bool,
    pinned: bool,
    labels: Vec<String>,
    /// How many boxes the note holds, and how many are ticked. Two counts and
    /// never a percentage: a list is not graded.
    boxes: usize,
    boxes_done: usize,
    edited_ms: i64,
}

/// One line of a glimpse: `heading`, `box` or `line`, and whether a box is ticked.
#[derive(Serialize)]
struct GlimpseDto {
    look: &'static str,
    done: bool,
    text: String,
}

/// One label on a shelf, and how many of its notes carry it.
#[derive(Serialize)]
struct LabelDto {
    label: String,
    notes: usize,
}

/// One block of a note.
#[derive(Serialize)]
struct BlockDto {
    block: String,
    parent: Option<String>,
    order: u32,
    text: String,
}

/// A note named from somewhere else.
#[derive(Serialize)]
struct NoteRefDto {
    note: String,
    title: Option<String>,
    opening: Option<String>,
}

/// Why one card keeps being failed.
#[derive(Serialize)]
struct DiagnosisDto {
    card: String,
    concept: String,
    lapses: u32,
    missing: Vec<String>,
    /// One of `missing_foundation`, `needs_repetition`, `not_struggling`.
    verdict: String,
}

/// One slipping concept.
#[derive(Serialize)]
struct ForgettingDto {
    concept: String,
    recall: f64,
}

/// One card, ready to be asked.
#[derive(Serialize)]
struct DueCardDto {
    card: String,
    concept: String,
    prompt: String,
    answer: String,
    recall: f64,
    lapses: u32,
    /// True the first time a card will ever be asked, when `recall` is 0
    /// because there is nothing to predict from rather than because the
    /// answer is about to be lost.
    is_new: bool,
    /// The note it was made from, or `null` (ADR-0117 §6).
    from_note: Option<FromNoteDto>,
    /// Four entries, worst grade first. Ordered by the core, not by the caller.
    schedule: Vec<ScheduledDto>,
}

/// The note a card was made from: enough to say its name and open it.
#[derive(Serialize)]
struct FromNoteDto {
    note: String,
    /// `null` for a note never named; the surface says *a note of yours*.
    title: Option<String>,
}

/// What one grade would schedule.
#[derive(Serialize)]
struct ScheduledDto {
    /// 1 Again, 2 Hard, 3 Good, 4 Easy - the numbers the model itself uses.
    grade: u8,
    #[serde(rename = "intervalDays")]
    interval_days: f64,
    stability: f64,
}

/// One concept beside its warmth, as every section of a workings page needs it.
#[derive(Serialize)]
struct LitDto {
    concept: String,
    /// One of `unlit`, `seen`, `encoded`, `mastered`, `cooling`.
    state: String,
}

/// A whole workings page.
#[derive(Serialize)]
struct WorkingsDto {
    /// The thing being explained.
    concept: String,
    /// How warm the subject itself is for this reader.
    state: String,
    /// The principles it stands on.
    rests_on: Vec<LitDto>,
    /// The parts it is made from - the cutaway.
    made_of: Vec<LitDto>,
    /// What illustrates it.
    shown_by: Vec<LitDto>,
    /// Other things on the same principles, most recognisable first, capped at
    /// [`SAME_PRINCIPLES_SHOWN`].
    same_principles: Vec<LitDto>,
    /// How many there were before the cap. Never smaller than the list above.
    same_principles_total: usize,
    /// What this concept is a prerequisite for. The only section a root
    /// concept has, and the reason its page is worth opening.
    leads_to: Vec<LitDto>,
    /// The principles in `rests_on` this reader does not hold. Named on the
    /// page, never a gate on it.
    gaps: Vec<String>,
}

/// How many cross-references cross the boundary.
///
/// The section exists to be *recognised*, and recognition happens in the first
/// few or not at all. Nine is what fits a 372px popup without the page becoming
/// a list of everything - the count travels alongside, so nothing is hidden.
const SAME_PRINCIPLES_SHOWN: usize = 9;

fn lit_dto(lit: &Lit) -> LitDto {
    LitDto { concept: id_of(&lit.concept), state: temperature_name(lit.temperature).to_owned() }
}

/// What is waiting on the reader today.
#[derive(Serialize)]
struct ToDoDto {
    /// The whole list in one sentence, or `None` when nothing is on it.
    said: Option<String>,
    /// Saves that have waited a while beyond the ones named.
    more_waiting: usize,
    /// Rows, in list order.
    items: Vec<ToDoItemDto>,
}

/// One row of it.
#[derive(Serialize)]
struct ToDoItemDto {
    /// One of `fading`, `asked`, `task`, `review`, `waiting`.
    kind: &'static str,
    /// The first line: a capture's title, or a count said as a sentence.
    title: String,
    /// The second line: why it is on the list.
    said: String,
    /// The capture, for `asked` and `waiting`.
    capture: Option<String>,
    /// The task, for `task` (ADR-0103).
    task: Option<String>,
    /// Where that capture lives.
    url: Option<String>,
    /// The concept closest to gone, for `fading`.
    concept: Option<String>,
    /// Roughly how long, when known.
    minutes: Option<u32>,
    /// Epoch milliseconds: the reminder for `asked`, the deadline or planned
    /// time for `task`, the save for `waiting`.
    since: Option<i64>,
    /// How many things the row stands for.
    count: usize,
}

/// The companion's whole answer.
#[derive(Serialize)]
struct CheckInDto {
    /// One of `plain`, `warm`, `roast`.
    tone: String,
    /// The observation, already in words. `None` when there is nothing to say -
    /// which is most of the time, and is correct rather than a failure.
    said: Option<String>,
    /// Which observation it was, so the surface can record it as heard.
    notice: Option<String>,
    /// What to do with the time, best first.
    plan: Vec<PlanStepDto>,
}

/// One thing worth doing.
#[derive(Serialize)]
struct PlanStepDto {
    /// One of `review`, `watch`, `read`, `look`, `wander`.
    kind: String,
    /// The offer, in words.
    said: String,
    /// How long it would take, when knowable.
    minutes: Option<u32>,
    /// The capture to open, for the three that name one.
    capture: Option<String>,
    /// Where it lives, resolved here so the surface does not have to join.
    url: Option<String>,
    /// The concept to open, for `wander`.
    concept: Option<String>,
}

/// What a fit changed.
#[derive(Serialize)]
struct FittedDto {
    /// The fitted decay exponent. Negative; closer to zero is a flatter curve
    /// and longer intervals.
    decay: f64,
    /// How many review outcomes it was fitted from.
    samples: usize,
    /// How much better calibrated it is than the population average, 0 to 1.
    improvement: f64,
}

/// Progress towards being able to fit at all.
#[derive(Serialize)]
struct FitProgressDto {
    have: usize,
    needed: usize,
}

/// What a full-weight fit changed.
///
/// Every number here is measured on the **held-out** quarter - chains the fit
/// never trained on - except [`FitAllDto::train_loss`], which is there so the
/// gap between the two is visible rather than inferred. A fit much better on
/// what it saw than on what it did not has learned that reader's accidents,
/// and the margin gate refuses it.
#[derive(Serialize)]
struct FitAllDto {
    /// How many review outcomes it was fitted from.
    samples: usize,
    /// How many cards contributed a chain.
    cards: usize,
    /// Mean log-loss on the held-out slice at the fitted weights.
    loss: f64,
    /// Mean log-loss on the same slice at the population default.
    baseline: f64,
    /// Mean log-loss on the slice it actually trained on.
    train_loss: f64,
    /// How much better than the population average, 0 to 1, held out.
    improvement: f64,
}

/// Progress towards being able to fit the whole weight set.
///
/// **Two numbers, not one.** Four hundred reviews spread over five cards is a
/// fortnight with five cards rather than a memory, and a surface should be
/// able to say which half is missing.
#[derive(Serialize)]
struct WeightFitProgressDto {
    reviews: usize,
    cards: usize,
    reviews_needed: usize,
    cards_needed: usize,
    /// Whether both floors are cleared, so a surface does not re-derive the
    /// comparison and get it subtly different from the core.
    ready: bool,
}

/// What importing an archive did.
#[derive(Serialize)]
struct ImportedDto<'a> {
    /// How many ops were new to this log.
    added: usize,
    /// How many were already held, and left untouched.
    already_had: usize,
    /// The schema the archive was written at, before any migration.
    from_schema: u32,
    /// When the archive was written, in epoch milliseconds.
    exported_at: f64,
    /// The new ops, committed, for the caller to persist. Only these - writing
    /// the whole log back would rewrite rows that never changed.
    ops: &'a [Op],
}

/// Somebody in the party, as a row.
///
/// **There is no count here and there never will be.** ADR-0100 §7: no
/// surface that appears without being asked for may draw another person's
/// knowledge, and nothing in this struct can be put next to the same field on
/// another row and compared.
#[derive(Serialize)]
struct PartnerDto {
    /// The account to ask the server about.
    id: String,
    /// What this reader calls them. Already in roster order.
    name: String,
}

/// What one reader lets their party see (ADR-0077).
///
/// Every field here was argued for by what is **not** beside it. There is no
/// `count`, no `total`, no `since`, no `minutes`, no `recall` and no `name`,
/// and none of those is an oversight to be helpfully filled in later: a number
/// is a thing to be ahead of, and a date is a thing to be measured against.
#[derive(Serialize)]
struct SharedDto {
    /// `shape` or `warmth`. Never `nothing` — that answers `null` instead.
    grain: String,
    /// Concepts met, in id order.
    concepts: Vec<SharedConceptDto>,
    /// Curated edges, both ends of which are in `concepts`. `[from, to]`, with
    /// the kind deliberately dropped: *why* two things connect is the
    /// syllabus's business, and the receiver has the same syllabus.
    edges: Vec<[String; 2]>,
}

/// One concept, as somebody else sees it.
#[derive(Serialize)]
struct SharedConceptDto {
    /// The concept id. Resolved by the receiver's own lexicon.
    id: String,
    /// The temperature, **at `warmth` only**. Skipped entirely at `shape`, so
    /// the field is not in the bytes rather than being present and null.
    #[serde(skip_serializing_if = "Option::is_none")]
    state: Option<String>,
}

/// One passage somebody marked, and what marking it meant.
#[derive(Serialize)]
struct HighlightDto {
    highlight: String,
    /// The marked text. Never the surrounding context — that is for finding it
    /// again, which is the content script's job and nobody else's.
    exact: String,
    /// `important`, `confusing` or `known`. **A meaning, not a colour**: the
    /// vocabulary is what lets this drive scheduling later, and a surface that
    /// drew it as decoration would be throwing that away.
    means: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    note: Option<String>,
}

/// The party, and what it may see.
#[derive(Serialize)]
struct PartyDto {
    /// Everybody, **alphabetically** - the only ordering this list is ever
    /// allowed to have (ADR-0100 §7). A surface must draw them in the
    /// order given and must not re-sort.
    partners: Vec<PartnerDto>,
    /// `nothing`, `shape` or `warmth`.
    grain: String,
    /// Whether any of the graph leaves this device.
    shares: bool,
    /// Whether the block is drawn at all. False means draw nothing - not an
    /// empty state, not an invitation. The book: *"an empty party is a lonely
    /// screen that says so"*.
    any: bool,
}

/// When the user means to work.
#[derive(Serialize)]
struct RoutineDto {
    /// `mon`..`sun`. Empty means "never speak first".
    days: Vec<String>,
    /// Hour of day, local, 0-23.
    hour: u8,
    /// Minutes they can give it.
    minutes: u32,
    /// Whether this was chosen or is just the default.
    set: bool,
}

/// A promise, and what it came to - the join between `RoutineSet` and the log.
#[derive(Serialize)]
struct KeptDto {
    /// Occasions the routine asked for in the last four weeks, already past.
    /// Today is never among them.
    asked: usize,
    /// How many of those they turned up for.
    kept: usize,
    /// The same, split by weekday, in the order the routine names them.
    by_day: Vec<DayKeptDto>,
    /// Weekdays that came round at least three times and were never once kept.
    /// What a surface offers to *remove* from the routine, rather than nag
    /// about - a promise made smaller is a promise made true.
    never: Vec<String>,
}

/// One weekday of a promise.
#[derive(Serialize)]
struct DayKeptDto {
    /// `mon`..`sun`.
    day: String,
    asked: usize,
    kept: usize,
}

/// Encodes a response.
///
/// Errors are plain `String`s rather than `JsError` throughout this crate.
/// `JsError` cannot be constructed off-wasm, which would make every error path
/// here untestable under a normal `cargo test` - and the error paths are
/// exactly the ones worth testing. wasm-bindgen turns a `String` error into a
/// thrown JavaScript string, which the extension wraps back into an `Error` at
/// the call site.
/// What the exam looks like from here, assuming no further study.
///
/// See `Session::outlook` for why every number is a floor rather than a
/// forecast. The wire shape keeps that distinction visible: there is no
/// `predicted_score` field and there will not be one.
#[derive(Serialize)]
struct OutlookDto {
    has_date: bool,
    /// The day itself, as an instant, so a surface can show the reader the date
    /// they gave rather than only a count of days to it. **A number nobody can
    /// check is a number nobody can correct** - "in 38 days" cannot be read
    /// back as a typo and "12 October" can.
    day_ms: Option<f64>,
    days_left: f64,
    holding: usize,
    at_risk: usize,
    cold: usize,
    untouched: usize,
    /// Weighted fraction of the exam still held on the day, 0 to 1.
    covered: f64,
    at_risk_weight: f64,
    /// The fade line, from everything held now to what is left on the day.
    /// Empty without a date ahead.
    curve: Vec<CurvePointDto>,
}

/// One point on the fade line.
#[derive(Serialize)]
struct CurvePointDto {
    /// Days from now.
    days: f64,
    /// Concepts held now that would still be held then, with no more study.
    holding: usize,
}

/// The exam outlook.
pub fn outlook(session: &Session, now_ms: f64) -> Result<String, String> {
    let outlook = session.outlook(at(now_ms));
    encode(&OutlookDto {
        has_date: outlook.has_date(),
        day_ms: outlook.day.map(|day| day.as_millis() as f64),
        days_left: outlook.days_left,
        holding: outlook.holding,
        at_risk: outlook.at_risk,
        cold: outlook.cold,
        untouched: outlook.untouched,
        covered: outlook.covered(),
        at_risk_weight: outlook.at_risk_weight,
        curve: outlook
            .curve
            .iter()
            .map(|(days, holding)| CurvePointDto { days: *days, holding: *holding })
            .collect(),
    })
}

/// What is waiting on the reader today, in list order (ADR-0068).
///
/// `said` is the whole list in one sentence, for a notification, and `null`
/// when the list is empty - a day with nothing on it is said by saying nothing.
/// Each row's `url` is resolved here, as the plan's is, so no surface joins a
/// capture id against its own copy of the library.
pub fn to_do(
    session: &Session,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    use brain_core::todo::ToDoKind;

    let found = session.to_do(at(now_ms), utc_offset_minutes);
    let library = session.library();

    encode(&ToDoDto {
        said: found.said(),
        more_waiting: found.more_waiting,
        items: found
            .items
            .iter()
            .map(|item| ToDoItemDto {
                kind: match item.kind {
                    ToDoKind::Fading => "fading",
                    ToDoKind::Asked => "asked",
                    ToDoKind::Task => "task",
                    ToDoKind::Review => "review",
                    ToDoKind::Waiting => "waiting",
                },
                title: item.title.clone(),
                said: item.said.clone(),
                capture: item.capture.as_ref().map(|id| id.as_str().to_owned()),
                task: item.task.as_ref().map(|id| id.as_str().to_owned()),
                url: item
                    .capture
                    .as_ref()
                    .and_then(|id| library.item(id))
                    .map(|saved| saved.url.clone()),
                concept: item.concept.as_ref().map(id_of),
                minutes: item.minutes,
                since: item.since.map(|at| at.as_millis()),
                count: item.count,
            })
            .collect(),
    })
}

/// What this reader's nights did to what they remembered (ADR-0073).
///
/// `nights_json` is `[{"woke_ms": ..., "minutes": ...}]` as the phone's health
/// store reported it. **It is read and not kept** - no op is written, here or
/// anywhere, because sleep is refetchable and the log is permanent.
///
/// Answers JSON `null` until there is enough of both kinds of night to compare,
/// which for a reader who sleeps well is always. That is a successful answer.
pub fn rested(
    session: &Session,
    nights_json: &str,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let nights = nights_from(nights_json)?;

    let Some(found) = session.rested(&nights, utc_offset_minutes) else {
        return encode(&Option::<RestedDto>::None);
    };

    // Floored, like every figure this app gives about somebody's memory.
    let short = (found.short_rate() * 100.0).floor();
    let full = (found.full_rate() * 100.0).floor();
    let nights_said = found.short_nights;
    let said = if !found.worth_saying() {
        None
    } else if found.difference() > 0.0 {
        Some(format!(
            "After the {nights_said} nights you slept under six hours, {short}% of what came \
             up came back - against {full}% after a full night."
        ))
    } else {
        // The other direction is real and is not a failure to find something.
        // Spaced items survive sleep loss far better than massed ones, so a
        // reader whose short nights cost them nothing has been protected by the
        // spacing, and telling them that is more use than a warning.
        Some(format!(
            "Your short nights have cost you nothing measurable: {short}% came back after \
             them, against {full}% after a full night."
        ))
    };

    encode(&Some(RestedDto {
        nights: found.nights,
        short_nights: found.short_nights,
        after_short: found.after_short,
        after_full: found.after_full,
        short_recall: found.short_rate(),
        full_recall: found.full_rate(),
        said,
    }))
}

/// Nights as a surface sends them, `[{"woke_ms": ..., "minutes": ...}]`.
/// One reading for every endpoint that takes them, so `rested` and `day`
/// cannot disagree about what a night is.
pub(crate) fn nights_from(nights_json: &str) -> Result<Vec<Night>, String> {
    let nights: Vec<NightIn> = serde_json::from_str(nights_json)
        .map_err(|error| format!("these are not nights: {error}"))?;
    Ok(nights
        .into_iter()
        .map(|night| Night {
            woke: Timestamp::from_millis(night.woke_ms as i64),
            minutes: night.minutes,
        })
        .collect())
}

/// One night, as a surface sends it.
#[derive(Deserialize)]
struct NightIn {
    /// When the sleep ended, in epoch milliseconds.
    woke_ms: f64,
    /// How long it lasted.
    minutes: u32,
}

/// What the nights did, and the one sentence about it.
#[derive(Serialize)]
struct RestedDto {
    nights: usize,
    short_nights: usize,
    after_short: usize,
    after_full: usize,
    short_recall: f64,
    full_recall: f64,
    /// `None` when the gap is too small to be worth a sentence.
    said: Option<String>,
}

/// The review queue, ordered by what each card is worth on exam day.
pub fn worth_doing(session: &Session, now_ms: f64) -> Result<String, String> {
    let cards: Vec<DueCardDto> = session
        .worth_doing(at(now_ms))
        .into_iter()
        .map(|card| due_card_dto(session, card))
        .collect();

    encode(&cards)
}

/// The four numbers that used to be constants.
///
/// **Every one is nullable and usually null.** A surface must draw the absence
/// rather than a default: "not enough yet" is the honest state for most of a
/// user's life with the app, and a screen that filled in Anki's eight would be
/// claiming a personalisation that has not happened.
#[derive(Serialize)]
struct CalibrationDto {
    reviews: u32,
    session_length: Option<u32>,
    leech_threshold: Option<u32>,
    weekly_intake: Option<u32>,
    overall_recall: Option<f64>,
}

/// What the calibrations currently say about this reader.
pub fn calibration(session: &Session) -> Result<String, String> {
    let calibration = session.calibration();
    encode(&CalibrationDto {
        reviews: calibration.reviews(),
        session_length: calibration.session_length(),
        leech_threshold: calibration.leech_threshold(),
        weekly_intake: calibration.weekly_intake(),
        overall_recall: calibration.overall(),
    })
}

pub(crate) fn encode<T: Serialize>(value: &T) -> Result<String, String> {
    serde_json::to_string(value).map_err(|e| format!("could not encode response: {e}"))
}

pub(crate) fn at(now_ms: f64) -> Now {
    Now::at(Timestamp::from_millis(now_ms as i64))
}

fn id_of(concept: &ConceptId) -> String {
    concept.as_str().to_owned()
}

fn weight_name(weight: brain_core::syllabus::Weight) -> &'static str {
    use brain_core::syllabus::Weight;
    match weight {
        Weight::Rare => "rare",
        Weight::Occasional => "occasional",
        Weight::Common => "common",
        Weight::Core => "core",
    }
}

pub(crate) fn temperature_name(temperature: Temperature) -> &'static str {
    match temperature {
        Temperature::Unlit => "unlit",
        Temperature::Seen => "seen",
        Temperature::Encoded => "encoded",
        Temperature::Mastered => "mastered",
        Temperature::Cooling => "cooling",
    }
}

fn weekday_name(day: Weekday) -> &'static str {
    match day {
        Weekday::Mon => "mon",
        Weekday::Tue => "tue",
        Weekday::Wed => "wed",
        Weekday::Thu => "thu",
        Weekday::Fri => "fri",
        Weekday::Sat => "sat",
        Weekday::Sun => "sun",
    }
}

fn tone_name(tone: Tone) -> &'static str {
    match tone {
        Tone::Plain => "plain",
        Tone::Warm => "warm",
        Tone::Roast => "roast",
    }
}

fn notice_name(notice: NoticeKind) -> &'static str {
    match notice {
        NoticeKind::KnownButSlow => "known_but_slow",
        NoticeKind::SavedAndNeverOpened => "saved_and_never_opened",
        NoticeKind::ReadingWithoutReviewing => "reading_without_reviewing",
        NoticeKind::SlippingWhileSaving => "slipping_while_saving",
        NoticeKind::NothingDue => "nothing_due",
        NoticeKind::BackAfterAbsence => "back_after_absence",
        NoticeKind::ExamPace => "exam_pace",
        NoticeKind::PrincipleTravelled => "principle_travelled",
        NoticeKind::BestHour => "best_hour",
        NoticeKind::KnownRhythm => "known_rhythm",
        NoticeKind::NeverTakesThese => "never_takes_these",
    }
}

fn suggestion_name(suggestion: &Suggestion) -> &'static str {
    match suggestion {
        Suggestion::Review { .. } => "review",
        Suggestion::Watch { .. } => "watch",
        Suggestion::Read { .. } => "read",
        Suggestion::Look { .. } => "look",
        Suggestion::Wander { .. } => "wander",
    }
}

fn feature_name(feature: &Feature) -> &'static str {
    match feature {
        Feature::Highlighting => "highlighting",
        Feature::Flashcards => "flashcards",
        Feature::ReviewQueue => "review_queue",
        Feature::Map => "map",
        Feature::RoadmapLens => "roadmap_lens",
        Feature::PrerequisiteDiagnosis => "prerequisite_diagnosis",
        Feature::DecayView => "decay_view",
        Feature::TriageTools => "triage_tools",
        Feature::WatchQueue => "watch_queue",
        Feature::Linking => "linking",
        Feature::SuggestedLinks => "suggested_links",
        Feature::ProgressOverTime => "progress_over_time",
        Feature::SubjectFilters => "subject_filters",
        Feature::FreeRecall => "free_recall",
        Feature::OverlapView => "overlap_view",
        Feature::WeeklyReview => "weekly_review",
    }
}
