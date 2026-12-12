//! Where the features meet.
//!
//! Every part of this crate answers one question well and none of them answer
//! the question a user actually has, which is *what should I do right now*.
//! That answer needs the log, three projections, the concept graph and the
//! syllabus at once.
//!
//! ```text
//!    op log ──> Projections ─┐
//!                            ├──> Session ──> Agenda · Diagnosis · Roadmap
//!    ConceptGraph ───────────┤
//!    SyllabusSet ────────────┘
//! ```
//!
//! # Why this exists rather than each surface assembling it
//!
//! Without it, the extension, the app and the server each wire the same six
//! pieces together and each gets it subtly differently - and "subtly different"
//! in a scheduling system means two devices disagreeing about what is due. A
//! surface should ask one question and render the answer.
//!
//! # Adding a feature
//!
//! A new projection goes in [`Projections`] and is reachable here immediately.
//! A new cross-feature answer becomes a method on `Session` returning its own
//! plain struct. Neither touches any surface. See ADR-0007.

use crate::archive::{self, ArchiveError, Manifest};
use crate::brief::{Brief, LEAN_ON};
use crate::deck::{CardDeck, DeckCard};
use crate::drift;
use crate::fsrs::{Budget, Effort, FitAll, Fitted, Params};
use crate::graph::ConceptGraph;
use crate::ids::{CaptureId, CardId, ConceptId, ExamId, NoteId, Seq};
use crate::ingest::{Shot, Sort};
use crate::lexicon::{Lexicon, Why};
use crate::log::{Appended, LogError, MemoryLog, OpLog};
use crate::migrate::{migrate, MigrationError};
use crate::op::{AiPurpose, Feature, Op, OpKind, PendingOp, Tone, TriageState};
use crate::projection::{
    Archetype, Calibration, Companion, DueCard, Facts, Knowledge, Library, Meter, Notes,
    Notice, Page, Party, Projection, Projections, Rapport, Readiness, Suggestion, Temperature,
    Workings,
};
use crate::prose::Prose;
use crate::roadmap::Roadmap;
use crate::search::{Match, Ranked, Scope, Where};
use crate::shared::Shared;
use crate::syllabus::{SyllabusSet, Weight};
use crate::time::{Now, Timestamp};
use std::collections::{BTreeMap, BTreeSet};

/// The most concepts one save is filed against (ADR-0090).
///
/// Enough for a page genuinely about a cluster of ideas - a chapter on
/// probability names conditional probability, Bayes, independence and a few
/// more - and few enough that one long article cannot light a constellation.
const SPOKEN_OF: usize = 6;

/// How much of a note's opening a source row carries, in characters.
const NOTE_OPENING: usize = 90;

/// How many failures make a card worth diagnosing rather than just repeating.
///
/// Matches the disclosure ladder's rung 6, so the feature is offered at exactly
/// the moment it has something to say.
const DIAGNOSE_AFTER: u32 = 3;

/// The backlog at which new questions stop arriving entirely.
///
/// Not a discovery. It is the number of reviews that still reads as a
/// session rather than a punishment, and past it the useful thing to do with
/// somebody's attention is give it back to what they already started.
const NEW_CARD_CEILING: usize = 40;

/// The most first sights any one queue will hold.
///
/// Also not a discovery, and deliberately small. Every new card answered
/// today is a review owed tomorrow, and the day after: ten a day settles at
/// a load somebody can keep up, while fifty is how a streak ends in week
/// three. The reader can always come back - the ceiling above is what stops
/// that turning into a backlog.
const NEW_CARDS_AT_ONCE: usize = 10;

/// What can go wrong bringing a stored log back up.
///
/// Two separate failures wear one type because a caller can do nothing
/// different about them: either way the stored log cannot be trusted and the
/// session must not pretend it loaded.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum LoadError {
    /// The ops could not be brought forward to this schema.
    Migration(MigrationError),
    /// The ops came forward but would not go back into the log.
    Log(LogError),
}

impl From<MigrationError> for LoadError {
    fn from(error: MigrationError) -> Self {
        LoadError::Migration(error)
    }
}

impl From<LogError> for LoadError {
    fn from(error: LogError) -> Self {
        LoadError::Log(error)
    }
}

impl std::fmt::Display for LoadError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            LoadError::Migration(error) => write!(f, "{error}"),
            LoadError::Log(error) => write!(f, "{error}"),
        }
    }
}

impl std::error::Error for LoadError {}

/// What an import did.
///
/// Carries the ops it actually took rather than only a count, because a surface
/// that persists the log has to write exactly those - and because "imported 400
/// ops, 397 of which you already had" is the sentence a user needs after
/// restoring the wrong file.
#[derive(Clone, PartialEq, Debug)]
pub struct Imported {
    /// What the archive said about itself.
    pub manifest: Manifest,
    /// Ops new to this log, committed at their new positions.
    pub added: Vec<Op>,
    /// Ops the log already held, and left untouched.
    pub already_had: usize,
}

/// Everything the phone may hand the core about today, as arguments: read,
/// used, dropped (ADR-0073, ADR-0103, ADR-0141). Never an op.
#[derive(Clone, Default, Debug)]
pub struct Phone {
    /// The nights the health store reported.
    pub nights: Vec<crate::rest::Night>,
    /// Today's screen time in minutes.
    pub screen: Option<u32>,
    /// The apps it went to, the top few.
    pub apps: Vec<crate::day::AppUse>,
    /// Today's steps.
    pub steps: Option<u32>,
    /// When the phone's calendar says the reader is busy, this week: start
    /// and end (ADR-0146), and the event's title when the phone read one
    /// (ADR-0192). Used only with `SignalAllowed { calendar }`; a title only
    /// with `SignalAllowed { meeting_titles }` too - see
    /// [`Session::meetings`], the one place that decides.
    pub busy: Vec<crate::day::BusyTime>,
    /// The workouts the health store recorded this week (ADR-0174). Used
    /// only with `SignalAllowed { workouts }`.
    pub workouts: Vec<crate::life::Workout>,
    /// Time a commitment the reader is weighing would take (ADR-0173):
    /// planned around like a busy time, and never sent by a phone - only
    /// [`Session::what_if`] fills it, from words the reader typed, so it
    /// needs no grant. Never kept.
    pub weighing: Vec<(Timestamp, Timestamp)>,
}

impl Phone {
    /// The same phone with every calendar title dropped (ADR-0192), for what
    /// is kept or leaves: the connector's copy of the day, and the
    /// home-screen widget's, which is kept on disk and seen without
    /// choosing to. A reader with names on lends the same day, byte for
    /// byte, as one with names off.
    pub fn untitled(&self) -> Phone {
        let mut phone = self.clone();
        for busy in &mut phone.busy {
            busy.title = None;
        }
        phone
    }
}

/// A change the reader said, offered for one tap (ADR-0165). Nothing in the
/// log changes until the surface appends [`Proposed::kind`].
#[derive(Clone, PartialEq, Debug)]
pub struct Proposed {
    /// What will happen, as a question: "Mark Physics as attended today?"
    pub said: String,
    /// The one button's words.
    pub go: &'static str,
    /// What to say once it is written.
    pub done: &'static str,
    /// The op the tap writes.
    pub kind: OpKind,
}

/// What the phone's own model understood, answered the way the rules answer
/// (ADR-0180). Nothing in it is written until the reader taps.
#[derive(Clone, PartialEq, Debug)]
pub enum Understanding {
    /// A change to the day, offered for one tap.
    Offer(Proposed),
    /// An answer about the day.
    Told(crate::about::Told),
    /// Something to remember, offered for the list.
    Remember(crate::intentions::Intention),
}

/// How many of the concepts closest to gone are looked through for one of
/// the reader's own things to bring back (ADR-0130).
const RESURFACE_FADING: usize = 3;

/// What kind of thing is brought back.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum ResurfacedKind {
    /// A save (a page, a video, a screenshot kept).
    Saved,
    /// A note the reader wrote.
    Note,
}

/// One of the reader's own things, back when it matters (ADR-0130).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Resurfaced {
    /// A save or a note.
    pub kind: ResurfacedKind,
    /// Its id: a capture's or a note's.
    pub id: String,
    /// What it is called.
    pub title: String,
    /// The concept it is about.
    pub concept: ConceptId,
    /// Why now, in the core's words.
    pub why: String,
}

/// One thing coming up, as [`Session::coming_up`] orders them.
#[derive(Debug)]
pub enum Coming<'a> {
    /// A date found in a note.
    Date(&'a crate::projection::notes::Page, crate::dates::FoundDate),
    /// A task the reader gave a time or a deadline.
    Task(&'a crate::projection::tasks::Task),
}

/// Everything one user's state, in one place.
#[derive(Debug)]
pub struct Session {
    log: MemoryLog,
    projections: Projections,
    /// The newest op the projections have folded, by [`Op::fold_key`].
    ///
    /// An op sorting after it folds on its own. One sorting before it means the
    /// projections would have seen history out of order, so they are rebuilt.
    /// `None` until anything has been folded. See ADR-0067.
    folded_through: Option<(crate::time::Timestamp, u8, crate::ids::OpId)>,
    /// The graph every query reads: the curated one, plus the concepts this
    /// reader named for themselves (ADR-0090). Rebuilt from [`Self::curated`]
    /// and the `yours` projection whenever either changes, never edited.
    graph: ConceptGraph,
    /// The graph exactly as content shipped it.
    curated: ConceptGraph,
    deck: CardDeck,
    syllabus: SyllabusSet,
    /// What every concept is called, including the reader's own. Rebuilt the
    /// same way as [`Self::graph`].
    lexicon: Lexicon,
    /// The lexicon exactly as content shipped it.
    curated_lexicon: Lexicon,
    prose: Prose,
    studying: Vec<ExamId>,
    /// How many times [`Self::lexicon`] has been rebuilt. Part of the
    /// fingerprint a note's named concepts are remembered under, so a new
    /// lexicon reads every note again (ADR-0160).
    lexicon_rev: u64,
    /// The concepts each note names, kept until the note or the lexicon
    /// changes (ADR-0160). See [`crate::memo`].
    named: crate::memo::Memo<crate::ids::NoteId, Vec<ConceptId>>,
}

impl Default for Session {
    fn default() -> Self {
        Self::new()
    }
}

impl Session {
    /// An empty session: no ops, no syllabus, no graph.
    pub fn new() -> Self {
        Self {
            log: MemoryLog::new(),
            projections: Projections::default(),
            folded_through: None,
            // `build` fails on exactly one condition, a cycle, and a graph with
            // no edges has none. Nothing about this depends on input: it is the
            // empty graph, constructed here.
            #[allow(clippy::expect_used)]
            graph: ConceptGraph::builder().build().expect("an empty graph is acyclic"),
            #[allow(clippy::expect_used)]
            curated: ConceptGraph::builder().build().expect("an empty graph is acyclic"),
            deck: CardDeck::new(),
            syllabus: SyllabusSet::new(),
            lexicon: Lexicon::new(),
            curated_lexicon: Lexicon::new(),
            prose: Prose::new(),
            studying: Vec::new(),
            lexicon_rev: 0,
            named: crate::memo::Memo::default(),
        }
    }

    /// Attaches the concept graph.
    ///
    /// Content, not user data - it arrives with the app rather than through the
    /// log. Replacing it is how a syllabus update reaches an existing user.
    pub fn with_graph(mut self, graph: ConceptGraph) -> Self {
        self.curated = graph;
        self.merge_own();
        self
    }

    /// Attaches the curated deck.
    ///
    /// Content, like the graph, and for the same reason - see [`crate::deck`].
    /// A session with no deck can only ever review cards the reader wrote
    /// themselves, which is where all three surfaces were until this existed.
    pub fn with_deck(mut self, deck: CardDeck) -> Self {
        self.deck = deck;
        self
    }

    /// Attaches the syllabus set.
    pub fn with_syllabus(mut self, syllabus: SyllabusSet) -> Self {
        self.syllabus = syllabus;
        self
    }

    /// Attaches what every concept is called, and answers to.
    ///
    /// Content, like the graph and the deck. Without it a session still works:
    /// every concept falls back to a readable form of its own id and nothing
    /// matches in prose. See [`crate::lexicon`] and ADR-0026.
    pub fn with_lexicon(mut self, lexicon: Lexicon) -> Self {
        self.curated_lexicon = lexicon;
        self.merge_own();
        self
    }

    /// Attaches the authored explanations.
    ///
    /// Content, like the three above. Without it every concept is a name with
    /// no paragraph behind it, which is what every published bundle was until
    /// the format grew a place to put one. See [`crate::prose`].
    pub fn with_prose(mut self, prose: Prose) -> Self {
        self.prose = prose;
        self
    }

    /// Sets exams to study on top of whatever the log says.
    ///
    /// The log is the normal source - see [`Session::exams`]. This exists for
    /// a caller holding the choice somewhere else, and for tests that would
    /// rather state the scope than write two ops to arrive at it.
    pub fn studying(mut self, exams: Vec<ExamId>) -> Self {
        self.studying = exams;
        self
    }

    // ---- writing ----

    /// Records something that happened.
    ///
    /// Appends to the log and updates every projection. The returned op carries
    /// its sequence number, for a caller that persists it.
    pub fn record(&mut self, pending: PendingOp) -> Result<Op, LogError> {
        let appended = self.log.append(pending)?;

        // Only a genuinely new op moves the projections. A replayed one is
        // already folded in, and applying it twice would double a review.
        if appended.is_new() {
            self.fold(&[appended.seq()]);
        }

        self.log
            .get(appended.seq())
            .cloned()
            .ok_or_else(|| LogError::Storage("op vanished after append".into()))
    }

    /// Replays a stored log, migrating it forward first.
    ///
    /// The single entry point for loading persisted data - it ties migration to
    /// replay so no caller can accidentally skip the migration and silently get
    /// a half-decoded log.
    ///
    /// Stored ops go back into the log at the positions they already hold, not
    /// just into the projections. That distinction was a live data-loss bug: a
    /// session that replayed only into projections had an empty log, so the
    /// next [`Session::record`] handed out sequence 1 again, and a store keyed
    /// by sequence overwrote its own oldest op. See I-3 and the test named for
    /// it below.
    ///
    /// **Decodes straight from the text**, without building a
    /// `serde_json::Value` of the whole log first. See [`crate::migrate::decode`].
    pub fn load_stored_json(
        &mut self,
        stored_version: u32,
        ops_json: &str,
    ) -> Result<usize, LoadError> {
        let ops = crate::migrate::decode(stored_version, ops_json)?;
        self.replay_stored(ops)
    }

    /// Replays a stored log that has already been parsed into a tree.
    ///
    /// [`Self::load_stored_json`] is the one a surface wants; this stays for
    /// callers that hold a `Value` for some other reason.
    pub fn load_stored(
        &mut self,
        stored_version: u32,
        payload: &serde_json::Value,
    ) -> Result<usize, LoadError> {
        let ops = migrate(stored_version, payload)?;
        self.replay_stored(ops)
    }

    /// Puts already-decoded stored ops back into the log and the projections.
    fn replay_stored(&mut self, ops: Vec<Op>) -> Result<usize, LoadError> {
        Ok(self.absorb(ops)?)
    }

    /// Replays already-typed ops. Used by sync, which has decoded them already.
    ///
    /// Ops keep the positions the server gave them, and one already held is
    /// skipped rather than folded in twice - so an overlapping pull is free
    /// rather than a corrupted projection.
    ///
    /// The whole batch enters the log before anything folds, so a cold load of
    /// a hundred thousand ops is one fold rather than a refold per late op.
    pub fn absorb(&mut self, ops: Vec<Op>) -> Result<usize, LogError> {
        let mut fresh = Vec::new();
        let mut refused = None;
        for op in ops {
            match self.log.reinstate(op) {
                Ok(Some(stored)) => fresh.push(stored.seq),
                Ok(None) => {}
                Err(error) => {
                    refused = Some(error);
                    break;
                }
            }
        }

        // Folded even when the batch was refused part-way. What entered the log
        // is in it for good, and a log holding ops its projections never saw is
        // the shape of the worst bug this crate has had.
        self.fold(&fresh);
        match refused {
            Some(error) => Err(error),
            None => Ok(fresh.len()),
        }
    }

    /// Takes another device's ops, keeping the ones this log does not hold.
    ///
    /// Each new op is committed at a fresh local position - its id is its
    /// identity and its position is this device's bookkeeping (ADR-0018) - and
    /// an op already held is left exactly as it is. The batch folds once, in
    /// the order things happened, so two devices that take each other's ops in
    /// either order give the same answers afterwards (I-50).
    ///
    /// Returns the ops it took, committed, because a surface persisting the log
    /// must write exactly those and nothing else.
    pub fn merge(&mut self, ops: Vec<Op>) -> Result<Vec<Op>, LogError> {
        let mut fresh = Vec::new();
        let mut refused = None;
        for op in ops {
            match self.log.append(PendingOp::new(op.id, op.at, op.kind)) {
                Ok(Appended::Committed(seq)) => fresh.push(seq),
                Ok(Appended::AlreadyPresent(_)) => {}
                Err(error) => {
                    refused = Some(error);
                    break;
                }
            }
        }

        self.fold(&fresh);
        if let Some(error) = refused {
            return Err(error);
        }
        Ok(fresh.iter().filter_map(|seq| self.log.get(*seq).cloned()).collect())
    }

    // ---- folding: the order things happened (ADR-0067) ----

    /// Folds ops that have just entered the log into every projection.
    ///
    /// When they all sort after everything already folded - every op a device
    /// records for itself - they fold one at a time and nothing is rebuilt.
    /// Anything sorting earlier would show the projections history out of
    /// order, so they are rebuilt from the whole log instead.
    fn fold(&mut self, fresh: &[Seq]) {
        let mut arriving: Vec<&Op> =
            fresh.iter().filter_map(|seq| self.log.get(*seq)).collect();
        arriving.sort_unstable_by(|a, b| a.fold_key().cmp(&b.fold_key()));

        let in_order = match (arriving.first(), &self.folded_through) {
            (Some(first), Some((at, rank, id))) => first.fold_key() > (*at, *rank, id),
            _ => true,
        };
        if !in_order {
            self.refold();
            return;
        }

        let named = arriving.iter().any(|op| matches!(op.kind, OpKind::ConceptDeclared { .. }));
        for op in &arriving {
            self.projections.apply(op);
        }
        if let Some(last) = arriving.last() {
            self.folded_through = Some((last.at, last.kind.fold_rank(), last.id.clone()));
        }
        if named {
            self.merge_own();
        }
    }

    /// Rebuilds every projection from the whole log, in fold order.
    ///
    /// **Keeps the fitted forgetting curve.** [`Session::refit`] chose it and no
    /// op records it, so a rebuild starting from `Default` would quietly hand
    /// every reader the population's curve back on their first merge - and
    /// nothing would fail.
    fn refold(&mut self) {
        let params = self.projections.knowledge.params();
        let mut rebuilt =
            Projections { knowledge: Knowledge::with_params(params), ..Projections::default() };

        let ordered = in_fold_order(&self.log);
        for op in &ordered {
            rebuilt.apply(op);
        }
        let through = ordered.last().map(|op| (op.at, op.kind.fold_rank(), op.id.clone()));

        self.projections = rebuilt;
        self.folded_through = through;
        self.merge_own();
    }

    // ---- getting the log out and back in ----

    /// Packs the whole log into a portable archive.
    ///
    /// The one operation in the system that deliberately touches every op. See
    /// [`crate::archive`] for the format and ADR-0018 for why it is plain JSON.
    pub fn export(&self, now: Now) -> serde_json::Value {
        let ops: Vec<Op> = self.log.iter().cloned().collect();
        archive::write(&ops, now.instant())
    }

    /// Merges an archive into this session.
    ///
    /// Never destroys anything. Ops are offered to the log as pending, so the
    /// log mints fresh positions and skips any id it already holds - which
    /// makes restoring into an empty session, merging another device's export,
    /// and importing the same file twice all the same operation.
    ///
    /// The ops it actually took come back committed, because a surface that
    /// persists the log needs to write exactly those and nothing else.
    pub fn import(&mut self, payload: &serde_json::Value) -> Result<Imported, ArchiveError> {
        let (manifest, ops) = archive::read(payload)?;

        // An import is a merge from a device that happens to be a file.
        let offered = ops.len();
        let added = self.merge(ops).map_err(|e| ArchiveError::Malformed(e.to_string()))?;
        let already_had = offered.saturating_sub(added.len());

        Ok(Imported { manifest, added, already_had })
    }

    // ---- reading ----

    /// What the user knows.
    pub fn knowledge(&self) -> &Knowledge {
        &self.projections.knowledge
    }

    /// What the user has saved.
    /// Notes, their blocks, and the links between them.
    ///
    /// **Folded on every op since the projection was written, and reachable
    /// from nowhere until 6 Sep 2026.** `Notes` answers backlinks, unresolved
    /// `[[links]]` and lookup by title - the whole second-brain half of this
    /// product - and no accessor existed, so no wire function could exist, so
    /// no surface could ask. See ADR-0048.
    pub fn notes(&self) -> &Notes {
        &self.projections.notes
    }

    /// Captures, their triage state and their highlights.
    pub fn library(&self) -> &Library {
        &self.projections.library
    }

    /// The numbers that were constants until this person had a history.
    pub fn calibration(&self) -> &Calibration {
        &self.projections.calibration
    }

    /// What has been spent on models.
    pub fn meter(&self) -> &Meter {
        &self.projections.meter
    }

    /// Who else is here, and what they may see.
    pub fn party(&self) -> &Party {
        &self.projections.party
    }

    /// Which feature is worth volunteering.
    pub fn readiness(&self) -> &Readiness {
        &self.projections.readiness
    }

    /// What is worth saying, and when.
    pub fn companion(&self) -> &Companion {
        &self.projections.companion
    }

    /// What the reader allowed the app to notice about how they study.
    pub fn usage(&self) -> &crate::projection::Usage {
        &self.projections.usage
    }

    /// The shape the reader asked this app to take - what it may notice
    /// elsewhere on the phone (ADR-0080), and what Today draws (ADR-0081).
    pub fn shape(&self) -> &crate::projection::Shape {
        &self.projections.shape
    }

    /// The concept graph.
    pub fn graph(&self) -> &ConceptGraph {
        &self.graph
    }

    /// One explainer page, drawn at this reader's temperature.
    ///
    /// Lives here rather than on the projection because it is the one answer
    /// that needs both edge stores at once: the curated graph that ships with
    /// the content, and the edges this reader asserted as ops. A projection is a
    /// pure fold over the log (I-2) and cannot see the first; the graph knows
    /// nothing about anyone and cannot see the second. Only a `Session` holds
    /// both, so only a `Session` can join them.
    pub fn workings(&self, concept: &ConceptId, now: Now) -> Workings {
        self.projections.knowledge.workings(&self.graph, concept, now)
    }

    /// Replaces the concept graph on a session already in use.
    ///
    /// How a syllabus update reaches an existing reader, and how content gets
    /// in at all - it arrives with the app, never through the log. Nothing about
    /// the user is touched: no op is written, no projection is rebuilt, and the
    /// temperatures stay exactly as they were. New concepts simply begin unlit,
    /// which is the truth about them.
    pub fn set_graph(&mut self, graph: ConceptGraph) {
        self.curated = graph;
        self.merge_own();
    }

    /// The same, for the syllabus set.
    pub fn set_deck(&mut self, deck: CardDeck) {
        self.deck = deck;
    }

    /// The curated deck this session was loaded with.
    pub fn deck(&self) -> &CardDeck {
        &self.deck
    }

    /// Replaces the syllabus set from content.
    pub fn set_syllabus(&mut self, syllabus: SyllabusSet) {
        self.syllabus = syllabus;
    }

    /// Every syllabus known.
    pub fn syllabus(&self) -> &SyllabusSet {
        &self.syllabus
    }

    /// Replaces what concepts are called, as a syllabus update would.
    pub fn set_lexicon(&mut self, lexicon: Lexicon) {
        self.curated_lexicon = lexicon;
        self.merge_own();
    }

    /// Puts the reader's own concepts beside the curated ones (ADR-0090).
    ///
    /// Into the graph as concepts standing alone - anything they stand on is an
    /// `EdgeAsserted`, which [`Knowledge`] already folds - and into the lexicon
    /// under the title the reader gave them, so their own topic is found in
    /// their own notes the same way *Bayes' theorem* is.
    ///
    /// Rebuilt whole from the two content copies rather than patched, so a
    /// rename leaves no trace of the old title and a content reload cannot
    /// drop what the reader added.
    fn merge_own(&mut self) {
        // The one place the lexicon is replaced: whatever was read with the
        // old one is read again.
        self.lexicon_rev = self.lexicon_rev.wrapping_add(1);
        let yours = &self.projections.yours;
        if yours.is_empty() {
            // Nearly every reader, and every load before they name anything:
            // copies, not rebuilds.
            self.graph = self.curated.clone();
            self.lexicon = self.curated_lexicon.clone();
            return;
        }
        self.graph = self.curated.with_concepts(yours.all().map(|(concept, _)| concept));
        let mut lexicon = self.curated_lexicon.clone();
        for (concept, declared) in yours.all() {
            lexicon.insert(concept.clone(), declared.title.clone());
        }
        self.lexicon = lexicon;
    }

    /// What every concept is called, and how to find one in a sentence.
    pub fn lexicon(&self) -> &Lexicon {
        &self.lexicon
    }

    /// Replaces the authored explanations, as a syllabus update would.
    pub fn set_prose(&mut self, prose: Prose) {
        self.prose = prose;
    }

    /// What each concept means, for the concepts somebody has written about.
    pub fn prose(&self) -> &Prose {
        &self.prose
    }

    /// The explanation of one concept, if the loaded bundle carries one.
    ///
    /// The one answer, in the sense of ADR-0026: a surface asks here rather
    /// than reading a file of its own, so two surfaces cannot explain the same
    /// idea differently.
    pub fn explanation(&self, concept: &ConceptId) -> Option<&str> {
        self.prose.of(concept)
    }

    /// The op log.
    pub fn log(&self) -> &MemoryLog {
        &self.log
    }

    /// How many ops are held.
    ///
    /// Surfaced here so callers do not have to import [`OpLog`] just to show a
    /// count - a facade that leaks its traits is only half a facade.
    pub fn op_count(&self) -> usize {
        self.log.len()
    }

    /// The position of the newest op. A client's sync cursor.
    pub fn head(&self) -> Seq {
        self.log.head()
    }

    /// Which exams the reader is preparing for.
    ///
    /// The log first: every `ExamChosen` that has not since been dropped. Then
    /// anything a caller set directly through [`Session::studying`], which is
    /// how a surface that keeps the choice elsewhere still gets a scope.
    ///
    /// Reading it from the log is what makes the map fill on day one. Before
    /// this, choosing an exam wrote an op that fed a single ladder counter and
    /// changed nothing a reader could see: no scope, so no roadmap, so a Path
    /// screen that was correct and permanently blank.
    pub fn exams(&self) -> Vec<ExamId> {
        let mut exams: Vec<ExamId> = self.readiness().exams_chosen().cloned().collect();
        for exam in &self.studying {
            if !exams.contains(exam) {
                exams.push(exam.clone());
            }
        }
        exams
    }

    /// The combined scope of everything the user is preparing for.
    pub fn scope(&self) -> BTreeMap<ConceptId, Weight> {
        self.syllabus.merged_scope(&self.exams())
    }

    // ---- cross-feature answers ----

    /// What to do right now.
    ///
    /// The one call a home screen needs. Composed from all three projections
    /// plus the graph and syllabus, so nothing downstream has to know how the
    /// pieces fit.
    pub fn agenda(&self, now: Now) -> Agenda {
        let knowledge = self.knowledge();
        let due = self.due_now(now);

        let slipping: Vec<ConceptId> = knowledge
            .concepts()
            .filter(|concept| knowledge.temperature(concept, now) == Temperature::Cooling)
            .cloned()
            .collect();

        let mix = self.mix(now);
        let next_to_learn = if self.scope().is_empty() {
            Vec::new()
        } else {
            let roadmap = self.roadmap(now);
            let mut unlearned = roadmap.next(usize::MAX);
            // The lead path's concepts first, and the plan's own order inside
            // each half: `sort_by_key` is stable, so the mix moves whole groups
            // and never reshuffles what the roadmap ranked.
            if let Some(mix) = &mix {
                unlearned.sort_by_key(|step| !step.paths.contains(&mix.lead));
            }
            unlearned.into_iter().take(3).map(|step| step.concept.clone()).collect()
        };

        Agenda {
            review_minutes: minutes_for_cards(due.len()),
            due,
            slipping,
            next_to_learn,
            inbox: self.library().inbox().len(),
            inbox_minutes: self.library().minutes_in(TriageState::Inbox),
            offer: self.readiness().next_offer(knowledge, now),
            mix,
            pacing: self.pacing(now),
            sitting: self.sitting(),
        }
    }

    /// The one sentence a home screen leads with.
    ///
    /// # Why this is the core's job and not a screen's
    ///
    /// It would be four lines of string building on each surface, and that is
    /// exactly the problem: four surfaces would each pick their own threshold
    /// for "a few", their own word for a cooling concept, and their own
    /// opinion about which fact leads. Somebody moving between the phone and
    /// the extension would be told two different things about one morning
    /// (invariant I-9).
    ///
    /// The companion already writes sentences here for the same reason. This
    /// one differs from `CheckIn::said` in what it is *for*: `said` is an
    /// observation and is usually absent, this is a description of the day
    /// and is always present.
    ///
    /// # What it will not say
    ///
    /// No encouragement, no streak, no exclamation. A quiet day gets "nothing
    /// is due, everything you have learned is holding" - which is a fact, and
    /// is the sentence somebody needs in order to close the app without
    /// feeling they got away with something.
    pub fn headline(&self, now: Now) -> String {
        self.lead(now).said
    }

    /// The headline, and which kind of sentence it is (ADR-0058).
    ///
    /// # The most specific true thing, in order
    ///
    /// The headline used to be the queue whenever anything was due — "10 cards
    /// due." in the display face, directly above a button already carrying the
    /// same number. It is now the most specific true sentence the core has:
    ///
    /// 1. **Something slipping, by name.** What is about to be lost, first,
    ///    always — the product's rule, and the one fact a reader could not have
    ///    guessed. The most faded of them is the one named.
    /// 2. **The gateway.** The next concept on the plan, when at least
    ///    [`GATEWAY_OPENS`] others stand on it: *"Integers next: 38 concepts
    ///    stand on it."* This is the sentence only a prerequisite graph can
    ///    say, and on most early days it is the most useful thing on the screen.
    /// 3. **The queue, or what is waiting unread** — as it always was.
    ///
    /// `kind` travels with the sentence so a surface can state the queue's size
    /// exactly once — on the headline or on its own button, never both — without
    /// ever parsing the words.
    pub fn lead(&self, now: Now) -> Headline {
        let agenda = self.agenda(now);
        let due = agenda.due.len();
        let unread = agenda.inbox;
        let knowledge = self.knowledge();

        // Nothing at all. The rarest branch and the most carefully worded: a
        // reader who has done nothing yet must not be told they are finished.
        //
        // **"Your day is clear."** since ADR-0158. It said "Nothing here yet.
        // Everything starts with one thing you read." - written when reading
        // was the only way in. Since day one (ADR-0156) a reader arrives with
        // courses, a skill or a topic, and was told nothing was here.
        if due == 0 && agenda.slipping.is_empty() && unread == 0 {
            return if knowledge.concepts().next().is_none() {
                Headline {
                    kind: HeadlineKind::Empty,
                    said: "Your day is clear.".to_owned(),
                    about: None,
                }
            } else {
                Headline {
                    kind: HeadlineKind::Rest,
                    said: "Nothing is due. Everything you have learned is holding.".to_owned(),
                    about: None,
                }
            };
        }

        // -- 1. what is about to be lost, named --------------------------------
        if let Some(first) = agenda.slipping.iter().min_by(|a, b| {
            knowledge.recall(a, now).total_cmp(&knowledge.recall(b, now)).then_with(|| a.cmp(b))
        }) {
            let name = self.lexicon.title(first);
            let said = match agenda.slipping.len() {
                1 => format!("{name} is starting to fade."),
                2 => format!("{name} and one other thing you knew are starting to fade."),
                many => {
                    format!(
                        "{name} and {} other things you knew are starting to fade.",
                        many - 1
                    )
                }
            };
            return Headline { kind: HeadlineKind::Slipping, said, about: Some(first.clone()) };
        }

        // -- 2. the gateway ------------------------------------------------------
        if let Some(next) = agenda.next_to_learn.first() {
            let opens = self
                .roadmap(now)
                .next(usize::MAX)
                .into_iter()
                .find(|step| &step.concept == next)
                .map_or(0, |step| step.unlocks);
            if opens >= GATEWAY_OPENS {
                return Headline {
                    kind: HeadlineKind::Next,
                    said: format!(
                        "{} next: {opens} other topics build on it.",
                        self.lexicon.title(next)
                    ),
                    about: Some(next.clone()),
                };
            }
        }

        // -- 3. the queue, or what is waiting unread -----------------------------
        if due == 0 {
            let said = match unread {
                1 => "One thing waiting, unread.".to_owned(),
                many => format!("{many} things waiting, unread."),
            };
            return Headline { kind: HeadlineKind::Inbox, said, about: None };
        }
        let said = match due {
            1 => "1 card due.".to_owned(),
            many => format!("{many} cards due."),
        };
        Headline { kind: HeadlineKind::Queue, said, about: None }
    }

    /// Fits the forgetting curve to this user and rebuilds against it.
    ///
    /// **The one thing in this system that genuinely gets better with use.**
    /// Everything else the app learns is a threshold calibrated to someone;
    /// this is the memory model itself, refitted to the person it is modelling.
    /// A flatter curve means longer intervals for the same retention, felt as
    /// fewer reviews for the same result.
    ///
    /// Two passes, and deliberately so. Every stability already in `Knowledge`
    /// was computed with the *old* curve, so a fitted one only takes effect on a
    /// rebuild - which is exactly what projections are for (I-2). Replaying is
    /// the cheapest correct answer; patching stabilities in place would be a
    /// faster wrong one.
    ///
    /// Returns `None` and changes nothing when there is not enough history, or
    /// when the curve already in place was the best answer for this person -
    /// which happens often and is a fine outcome, not a failure.
    ///
    /// **Iterative.** Each rebuild recomputes every stability against the new
    /// curve, which changes the observations the next fit sees, which can move
    /// the curve again. Calling until it returns `None` converges in a handful
    /// of rounds; calling once gets most of the benefit. A caller on a phone
    /// should do one round per opportunity rather than looping, precisely
    /// because each round is a full replay.
    ///
    /// `budget` is in steps, never milliseconds: see [`Budget`]. A caller that
    /// only refits on a charging phone and one that refits on every load reach
    /// identical numbers, which is what keeps I-9 true across surfaces.
    pub fn refit(&mut self, budget: Budget) -> Option<Fitted> {
        let fitted = self.projections.knowledge.fit(budget)?;

        // Nothing to gain is a real answer. Rebuilding to land on the same
        // curve would spend the whole log's replay to change nothing.
        if fitted.w20 == self.projections.knowledge.params().w[20] {
            return None;
        }

        let params = self.projections.knowledge.params().with_shape(fitted);
        // In fold order, or the first refit after a merge would bring back the
        // bug ADR-0067 exists to fix.
        let mut rebuilt = Knowledge::with_params(params);
        for op in in_fold_order(&self.log) {
            rebuilt.apply(op);
        }
        self.projections.knowledge = rebuilt;

        Some(fitted)
    }

    /// Fits **all twenty-one weights** to this reader and rebuilds on them.
    ///
    /// [`Session::refit`] fits the shape of the forgetting curve - one weight,
    /// microseconds, and worth having early. This fits the rest of the model:
    /// how fast stability grows, what a lapse costs, how quickly difficulty
    /// reverts. Those are the weights that decide when every card comes back,
    /// and until a reader has one of these fits they are scheduled by the
    /// average of other people's memories.
    ///
    /// Much more expensive than `refit`, and deliberately a separate call for
    /// that reason: [`Effort`] says exactly how many model replays it will do,
    /// so a surface can run it on a charging phone at night and run the cheap
    /// one on every load. Both are steps rather than milliseconds, so they
    /// reach identical weights on a fast device and a slow one (I-24).
    ///
    /// Returns `None` and changes nothing when the history is thin, or when the
    /// fit did not beat the population default on chains it never saw. That is
    /// the common answer and the safe one: **the worst case of fitting is that
    /// nothing happens.**
    pub fn refit_all(&mut self, effort: Effort) -> Option<FitAll> {
        let fitted = self.projections.knowledge.fit_weights(effort)?;

        // Landing on the weights already in use would spend a whole replay to
        // change nothing.
        if fitted.w == self.projections.knowledge.params().w {
            return None;
        }

        let params = self.projections.knowledge.params().with_weights(fitted);
        // In fold order, or the first refit after a merge would bring back the
        // bug ADR-0067 exists to fix.
        let mut rebuilt = Knowledge::with_params(params);
        for op in in_fold_order(&self.log) {
            rebuilt.apply(op);
        }
        self.projections.knowledge = rebuilt;

        Some(fitted)
    }

    /// How many review outcomes are available to fit against, and how many are
    /// needed.
    ///
    /// For a surface that wants to answer "why has nothing been personalised
    /// yet?" with a number rather than a shrug.
    pub fn fit_progress(&self) -> (usize, usize) {
        (self.projections.knowledge.observations(), crate::fsrs::FIT_MINIMUM)
    }

    /// The same question for the full weight set: `(reviews, cards,
    /// reviews_needed, cards_needed)`.
    ///
    /// Two numbers rather than one, because four hundred reviews spread over
    /// five cards is not evidence about a memory and a surface should be able
    /// to say which half is missing.
    pub fn weight_fit_progress(&self) -> (usize, usize, usize, usize) {
        self.projections.knowledge.weight_fit_progress()
    }

    /// What the companion would say right now, and what to do with the time.
    ///
    /// One call, because the popup opens on a keystroke and a companion that
    /// arrives a beat after the screen is a companion that startles people.
    ///
    /// `minutes` is how long the user has - from their stated routine, from a
    /// control they just moved, or a default. It is a parameter rather than
    /// something read from the routine here, because "how long have I got right
    /// now" is a question only the person in front of the screen can answer.
    pub fn check_in(&self, now: Now, minutes: u32, utc_offset_minutes: i16) -> CheckIn {
        let companion = self.companion();
        let facts = self.facts(now, utc_offset_minutes);

        let notice = companion.notice(&facts, now);
        let plan = companion.plan(&facts, minutes, now);

        CheckIn {
            tone: companion.tone(),
            said: notice.as_ref().map(|n| n.say(companion.tone())),
            notice,
            plan,
            archetype: companion.archetype(&facts),
        }
    }

    /// Everything the companion reads, assembled.
    ///
    /// Lives here because it is the only place that can see the graph and the
    /// syllabus at the same time as the projections - which is exactly what
    /// "how much of the scope have you not touched" needs.
    fn facts(&self, now: Now, utc_offset_minutes: i16) -> Facts<'_> {
        let knowledge = self.knowledge();
        let scope = self.scope();

        let uncovered = scope
            .keys()
            .filter(|concept| knowledge.temperature(concept, now) == Temperature::Unlit)
            .count();

        let days_to_exam = self
            .companion()
            .exam_date()
            .map(|target| now.instant().days_until(target).floor() as i64);

        // The same total the review screen will show. A companion that said
        // nothing was due while the queue held ten first sights would be
        // wrong in the one place a reader can check it against.
        let settled = knowledge.due(now).len();
        let due = settled + self.fresh(settled, now).len();

        Facts {
            knowledge,
            library: self.library(),
            due,
            review_minutes: minutes_for_cards(due),
            days_to_exam,
            uncovered,
            utc_offset_minutes,
        }
    }

    /// Where this reader stands with the app.
    ///
    /// Rapport, how many days they have actually shown up, and the shape of how
    /// they study. All three already existed on [`Companion`] and none of them
    /// could be reached from outside this crate, so the one thing the core knew
    /// about how well it knows somebody was invisible to every surface that
    /// talks to them.
    ///
    /// Bundled into one call because they are read together and separately they
    /// tempt a caller into deriving the band from the count itself - which is
    /// how a threshold ends up written down in three places.
    pub fn standing(&self, now: Now, utc_offset_minutes: i16) -> Standing {
        let companion = self.companion();
        let facts = self.facts(now, utc_offset_minutes);
        Standing {
            rapport: companion.rapport(),
            active_days: self.readiness().active_days(),
            archetype: companion.archetype(&facts),
        }
    }

    /// The note a card was made from, when it was made from one (ADR-0117 §6).
    ///
    /// Read through the block the card names as its source, and through that
    /// block's note **even after the line was rewritten away**: Review says
    /// *From your note Ratios* for as long as the note exists.
    pub fn card_note(&self, card: &CardId) -> Option<&Page> {
        let block = self.knowledge().card(card)?.source.as_ref()?;
        self.notes().note_of(block)
    }

    /// The review queue, ready to be asked.
    ///
    /// [`Agenda::due`] answers *how many*; this answers *which, and what do
    /// they say*. Kept separate because Today needs the count on every open and
    /// the text on none of them.
    pub fn due_cards(&self, now: Now) -> Vec<DueCard> {
        let knowledge = self.knowledge();
        let mut queue = knowledge.due_cards(now);

        // Recall first, then first sights. Never the other way round: new
        // material at the front of a queue is how somebody runs out of
        // attention before reaching the thing they were about to lose, and
        // losing what you had in order to gain what you did not is the one
        // trade a spaced-repetition queue exists to prevent.
        for (card, entry) in self.fresh(queue.len(), now) {
            queue.push(knowledge.first_sight(&card, &entry));
        }

        queue
    }

    /// Which curated questions to introduce, given `waiting` already due.
    ///
    /// # Why new material is rationed by the backlog and not by the calendar
    ///
    /// The obvious rule is *n new cards a day*. It needs a local midnight,
    /// which means a timezone, which means every caller of the review queue
    /// grows an argument it has no reason to know - and it is the wrong rule
    /// anyway. Somebody who has not opened the app in a fortnight does not
    /// need twenty new questions on top of the two hundred they already owe.
    ///
    /// So: new questions arrive only while the backlog is short, and stop
    /// entirely once it is long. One sentence to a reader - *new material
    /// waits until you are on top of the old* - no clock, and self-limiting
    /// in exactly the case where a daily quota does the most harm.
    ///
    /// # The order they arrive in
    ///
    /// Prerequisites first, from the curated graph's own learning order, so
    /// nobody is asked about quadratics before they have been asked about
    /// factoring. Within that, concepts the reader has already met come
    /// before ones they have not: a question about something read yesterday
    /// is a review, and one about something never seen is a diagnostic. Both
    /// belong here, but the first is likelier to be answered right, and an
    /// opening run of failures is how somebody decides this is not for them.
    ///
    /// Concepts the graph has never heard of come last rather than being
    /// dropped. A deck may be published ahead of the syllabus that will hold
    /// it, and silently refusing those questions would hide the authoring
    /// mistake instead of showing it.
    ///
    /// # When new concepts wait
    ///
    /// Once this week's intake has reached the reader's own `weekly_intake`
    /// (see [`Session::pacing`]), questions about concepts they have never met
    /// wait. Questions about concepts already met still arrive - those are
    /// closer to review than to intake, and holding them back would slow the
    /// very consolidation the pause exists to make room for. ADR-0056.
    ///
    /// # The reader's own cards come first
    ///
    /// A card somebody wrote - by hand, or drafted by their own AI and kept -
    /// is in the log from the moment it is made, but it has never been
    /// answered, so it has no memory state and [`Knowledge::due`] cannot see
    /// it. Until ADR-0090 it could not see it here either, because this drew
    /// only from the curated deck: **a card a reader wrote was written and
    /// never asked.** They go first now, oldest id first, ahead of anything
    /// curated - they are the one new material somebody chose - and they are
    /// not held back by the weekly pacing, for the same reason. The backlog
    /// ration still applies to them: a card you wrote does not jump a queue of
    /// things you are about to lose.
    fn fresh(&self, waiting: usize, now: Now) -> Vec<(CardId, DeckCard)> {
        let room = NEW_CARD_CEILING.saturating_sub(waiting).min(NEW_CARDS_AT_ONCE);
        if room == 0 {
            return Vec::new();
        }

        let knowledge = self.knowledge();
        let mut chosen: Vec<(CardId, DeckCard)> = knowledge
            .unasked()
            .into_iter()
            .take(room)
            .map(|(card, state)| {
                (
                    card.clone(),
                    DeckCard {
                        concept: state.concept.clone(),
                        prompt: state.prompt.clone(),
                        answer: state.answer.clone(),
                    },
                )
            })
            .collect();
        let room = room - chosen.len();
        if room == 0 || self.deck.is_empty() {
            return chosen;
        }

        let order = self.learning_rank();
        let unplaced = order.len();
        let paced = self.pacing(now).is_some();
        let scope = self.scope();

        let mut candidates: Vec<(bool, usize, &CardId, &DeckCard)> = self
            .deck
            .iter()
            .filter(|(card, _)| !knowledge.holds(card))
            .map(|(card, entry)| {
                let met = knowledge.temperature(&entry.concept, now) != Temperature::Unlit;
                let rank = order.get(&entry.concept).copied().unwrap_or(unplaced);
                (!met, rank, card, entry)
            })
            .filter(|(unmet, ..)| !(paced && *unmet))
            // **Nothing is introduced from a path nobody chose** (ADR-0093).
            // The deck is everything loaded - the seed every phone carries
            // and each followed path's bundle - and ranking all of it put
            // `quant/...` ahead of `tech/...` for every reader on every path.
            // A concept the reader has already met stays askable wherever it
            // lives: that question is a review, not an introduction.
            //
            // **And with no path at all, nothing new** (ADR-0158). ADR-0093
            // let a reader with no path be asked anything, when no path meant
            // not having decided yet. Since day one (ADR-0156) a reader can
            // start with courses, a skill or a topic and no exam - and was
            // told "10 cards due" of GMAT arithmetic they never chose.
            .filter(|(unmet, _, _, entry)| !*unmet || scope.contains_key(&entry.concept))
            .collect();

        // Met-first, then learning order, then id. Every key is total, so the
        // queue comes out the same on every surface and on every rebuild,
        // which is invariant I-2 and I-9 in one sort.
        candidates.sort_unstable_by(|a, b| (a.0, a.1, a.2).cmp(&(b.0, b.1, b.2)));

        chosen.extend(
            candidates
                .into_iter()
                .take(room)
                .map(|(_, _, card, entry)| (card.clone(), entry.clone())),
        );
        chosen
    }

    /// Every concept's position in the curated learning order.
    ///
    /// `learning_order` fails only on a prerequisite cycle, which
    /// `ConceptGraph::build` already refuses. An empty ranking on failure
    /// keeps a deck askable even so - unordered questions beat no questions.
    fn learning_rank(&self) -> BTreeMap<ConceptId, usize> {
        self.graph
            .learning_order()
            .map(|concepts| concepts.into_iter().enumerate().map(|(r, c)| (c, r)).collect())
            .unwrap_or_default()
    }

    /// Chance of recalling `concept` on a future date.
    ///
    /// The forgetting view draws a curve by calling this across a range of
    /// days. Nothing new was needed for it: every projection query already
    /// takes the clock as an argument, so asking about a Tuesday next month is
    /// the same call as asking about today.
    pub fn recall_on(&self, concept: &ConceptId, when: Now) -> f64 {
        self.knowledge().recall(concept, when)
    }

    /// The plan through everything the user is preparing for.
    ///
    /// One order across every followed path, with each step saying which of
    /// them need it (ADR-0055).
    pub fn roadmap(&self, now: Now) -> Roadmap {
        Roadmap::build(&self.graph, &self.scope(), self.knowledge(), now)
            .for_paths(&self.syllabus, &self.exams())
    }

    /// Where the reader stands on each path they follow, one row per path.
    ///
    /// The merged plan answers "what next"; this answers "how far along each
    /// one am I", which a single spine cannot show. A followed path whose
    /// syllabus has not arrived yet - chosen offline, fetched later - has no
    /// row rather than an empty one: it tests nothing until it is here.
    pub fn paths(&self, now: Now) -> Vec<PathStanding> {
        let knowledge = self.knowledge();
        let due = knowledge.due(now);

        self.exams()
            .into_iter()
            .filter_map(|exam| {
                let syllabus = self.syllabus.get(&exam)?;
                let mut standing = PathStanding {
                    name: syllabus.name().to_owned(),
                    goal: self.projections.companion.goal_for(&exam),
                    exam,
                    total: syllabus.len(),
                    lit: 0,
                    held: 0,
                    due: 0,
                    last_touched: None,
                };

                for concept in syllabus.concepts() {
                    match knowledge.temperature(concept, now) {
                        Temperature::Unlit => {}
                        Temperature::Mastered => {
                            standing.lit += 1;
                            standing.held += 1;
                        }
                        _ => standing.lit += 1,
                    }
                    let last = knowledge
                        .cards_for(concept)
                        .iter()
                        .filter_map(|card| {
                            knowledge.card(card).and_then(|state| state.last_review)
                        })
                        .max();
                    standing.last_touched = standing.last_touched.max(last);
                }

                standing.due = due
                    .iter()
                    .filter(|card| {
                        knowledge
                            .card(card)
                            .is_some_and(|state| syllabus.covers(&state.concept))
                    })
                    .count();

                Some(standing)
            })
            .collect()
    }

    /// Which path leads today, for somebody following more than one - and why.
    ///
    /// # Silent unless there is a reason
    ///
    /// Three reasons, tried in order, and **each must be clear-cut** or it says
    /// nothing. A mix that flips between two paths on a one-card difference is
    /// noise with a sentence attached, and a reader who is told something
    /// different every morning stops reading it.
    ///
    /// 1. **A date.** A path whose exam is within [`LEAD_HORIZON_DAYS`] and at
    ///    least [`CLEARLY_NEARER_DAYS`] nearer than any other dated one.
    /// 2. **Waiting.** A path untouched for [`WAITING_DAYS`] while another was
    ///    worked in the last [`RECENT_DAYS`] - the neglect somebody following
    ///    two paths does not notice, because every session felt like study.
    /// 3. **More due.** At least [`MORE_DUE`] more cards due than the next.
    ///
    /// # What it changes, and what it never does
    ///
    /// It reorders *Next* so the lead path's concepts come first, and it says
    /// why in one sentence. It never touches a schedule: what is due is due
    /// whichever path leads, because the forgetting curve does not know about
    /// exams (ADR-0056).
    pub fn mix(&self, now: Now) -> Option<Mix> {
        if !self.projections.companion.may_adapt() {
            return None;
        }
        let paths = self.paths(now);
        if paths.len() < 2 {
            return None;
        }
        let today = now.instant();
        let days_to = |at: crate::time::Timestamp| today.days_until(at).ceil() as i64;

        // -- 1. a date, clearly the nearest -------------------------------------
        let mut dated: Vec<(i64, &PathStanding)> = paths
            .iter()
            .filter_map(|path| {
                let days = days_to(path.goal?);
                (days > 0 && days <= LEAD_HORIZON_DAYS).then_some((days, path))
            })
            .collect();
        dated.sort_by(|a, b| a.0.cmp(&b.0).then_with(|| a.1.exam.cmp(&b.1.exam)));

        if let Some(&(days, lead)) = dated.first() {
            let runner_up = dated.get(1).map(|(days, _)| *days);
            if runner_up.map_or(true, |next| next - days >= CLEARLY_NEARER_DAYS) {
                let others: Vec<&PathStanding> =
                    paths.iter().filter(|path| path.exam != lead.exam).collect();
                let tail = match others.as_slice() {
                    [other] => match other.goal.map(days_to) {
                        None => format!(", and {} has no date", other.name),
                        Some(left) if left > 0 => {
                            format!(", and {}'s is {left} days out", other.name)
                        }
                        Some(_) => format!(", and {}'s has passed", other.name),
                    },
                    _ if others.iter().all(|other| other.goal.is_none()) => {
                        ", and nothing else has a date".to_owned()
                    }
                    _ => ", the nearest of your dates".to_owned(),
                };
                return Some(Mix {
                    lead: lead.exam.clone(),
                    reason: MixReason::Dated { days },
                    said: format!(
                        "Mostly {} today: its exam is {days} days out{tail}.",
                        lead.name
                    ),
                });
            }
        }

        // -- 2. a path left waiting while another was worked --------------------
        let idle = |path: &PathStanding| {
            path.last_touched.map(|last| last.days_until(today).floor() as i64)
        };
        let worked: Vec<&PathStanding> = paths
            .iter()
            .filter(|path| idle(path).is_some_and(|days| days <= RECENT_DAYS))
            .collect();
        if !worked.is_empty() {
            let waiting = paths
                .iter()
                .filter_map(|path| {
                    idle(path).filter(|days| *days >= WAITING_DAYS).map(|d| (d, path))
                })
                .max_by(|a, b| a.0.cmp(&b.0).then_with(|| b.1.exam.cmp(&a.1.exam)));
            if let Some((days, lead)) = waiting {
                let on = match worked.as_slice() {
                    [one] => one.name.clone(),
                    _ => "the others".to_owned(),
                };
                return Some(Mix {
                    lead: lead.exam.clone(),
                    reason: MixReason::Waiting { days },
                    said: format!(
                        "Mostly {} today: it has waited {days} days while you worked on {on}.",
                        lead.name
                    ),
                });
            }
        }

        // -- 3. clearly more due -----------------------------------------------
        let mut by_due: Vec<&PathStanding> = paths.iter().collect();
        by_due.sort_by(|a, b| b.due.cmp(&a.due).then_with(|| a.exam.cmp(&b.exam)));
        let (lead, next) = (by_due[0], by_due[1]);
        (lead.due >= next.due + MORE_DUE).then(|| Mix {
            lead: lead.exam.clone(),
            reason: MixReason::MoreDue { due: lead.due },
            said: format!("Mostly {} today: {} of its cards are due.", lead.name, lead.due),
        })
    }

    /// Whether new concepts should wait today, and the sentence that says so.
    ///
    /// ADR-0029's `weekly_intake` has been computed since it was written and
    /// read by nothing. It is the number of new concepts a week past which
    /// *this person's* recall starts paying for the intake - so once this week
    /// has reached it, the next new concept costs something already learned.
    ///
    /// `None` until the calibration has its evidence (I-29), and `None` for a
    /// reader whose pace is simply not the limit. Only new *concepts* wait:
    /// reviews never do, and a first question about something already met is
    /// still asked. ADR-0056.
    pub fn pacing(&self, now: Now) -> Option<Pacing> {
        if !self.projections.companion.may_adapt() {
            return None;
        }
        let calibration = self.calibration();
        let limit = calibration.weekly_intake()?;
        let took_in = calibration.intake_this_week(now);
        (took_in >= limit).then(|| Pacing {
            took_in,
            limit,
            said: format!(
                "No new concepts today. You took in {took_in} this week, and past about {limit} \
                 your recall starts to pay for it."
            ),
        })
    }

    /// How many cards into a sitting this reader stays sharp, once known.
    ///
    /// ADR-0029's `session_length`, which was computed and read by nothing. A
    /// surface sizes the review it offers by this and still lets the reader
    /// keep going - it is where their accuracy falls off, not a wall.
    pub fn sitting(&self) -> Option<u32> {
        // The plain plan has no sized runs: a reader who switched adapting off
        // gets the whole queue, as before ADR-0056.
        if !self.projections.companion.may_adapt() {
            return None;
        }
        // Where accuracy falls off, and - once the reader allowed it to be
        // noticed - where they actually put a review down (ADR-0057). The
        // smaller of the two when both are known: a run that outlasts either
        // one is a run that ends badly.
        match (self.calibration().session_length(), self.usage().typical_stop()) {
            (Some(sharp), Some(stop)) => Some(sharp.min(stop)),
            (sharp, stop) => sharp.or(stop),
        }
    }

    /// Whether the plan may adapt to how this reader studies (ADR-0056).
    ///
    /// True until they switch it off. When false, [`Session::mix`],
    /// [`Session::pacing`] and [`Session::sitting`] are all `None` and the plan
    /// is exactly the one a reader with no history would get.
    pub fn may_adapt(&self) -> bool {
        self.projections.companion.may_adapt()
    }

    /// What the app has noticed about how this reader studies, in sentences.
    ///
    /// The receipt for observing (ADR-0057): somebody who allowed the app to
    /// watch is owed what it concluded, in words, on the same screen as the
    /// switch that stops it. Empty until something has its evidence, and empty
    /// for everybody who said no.
    pub fn noticed(&self) -> Vec<String> {
        let usage = self.usage();
        let mut said = Vec::new();

        if let Some(stop) = usage.typical_stop() {
            // The consequence is said only while it is true: with adapting
            // switched off, runs are not sized, and the receipt must not claim
            // they are.
            said.push(if self.projections.companion.may_adapt() {
                format!(
                    "You usually put a review down after about {stop} cards, so reviews \
                     are offered in runs that size."
                )
            } else {
                format!("You usually put a review down after about {stop} cards.")
            });
        }
        if let Some((concept, pause)) = usage.hesitant().first() {
            let seconds = (f64::from(*pause) / 1000.0).round() as u32;
            said.push(format!(
                "You pause about {seconds} seconds before checking {}, longer than on \
                 anything else.",
                self.lexicon.title(concept)
            ));
        }
        if let Some(share) = usage.voice_share() {
            said.push(format!(
                "You answer aloud {}% of the time.",
                (share * 100.0).round() as u32
            ));
        }
        if let Some((place, _)) = usage.favourite() {
            said.push(format!("You open {} more than anything else.", place_word(place)));
        }
        said
    }

    /// Why the repeatedly-failed cards are being failed.
    ///
    /// The product's best feature, and it is only possible because three parts
    /// meet here: readiness knows *which* cards keep failing, the graph knows
    /// what sits underneath them, and knowledge knows whether that foundation is
    /// warm. None of them can answer it alone.
    pub fn diagnose(&self, now: Now) -> Vec<Diagnosis> {
        self.readiness()
            .repeatedly_failed(DIAGNOSE_AFTER)
            .into_iter()
            .filter_map(|card| self.diagnose_card(&card, now))
            .collect()
    }

    /// What `concept` stands on that is not warm enough to stand on.
    ///
    /// **There are two edge stores and this reads both.** A prerequisite the
    /// user drew themselves is an op and lives in the knowledge projection; a
    /// prerequisite that shipped with the syllabus is a curated edge and the
    /// log has never seen it. Almost every real reader has only the second
    /// kind, so anything that consults the projection alone is silent for
    /// exactly the people it was built for - which is the bug
    /// `projection::knowledge` records `workings` having had.
    ///
    /// Asserted edges win when there are any, because a user who drew their own
    /// map of a concept has said something about it that the bundle did not.
    fn missing_under(&self, concept: &ConceptId, now: Now) -> Vec<ConceptId> {
        let asserted = self.knowledge().missing_prerequisites(concept, now);
        if !asserted.is_empty() || !self.graph.contains(concept) {
            return asserted;
        }
        self.graph
            .prerequisites_of(concept)
            .into_iter()
            .filter(|prerequisite| {
                matches!(
                    self.knowledge().temperature(prerequisite, now),
                    Temperature::Unlit | Temperature::Seen | Temperature::Cooling
                )
            })
            .collect()
    }

    /// Why one card keeps being failed.
    pub fn diagnose_card(&self, card: &CardId, now: Now) -> Option<Diagnosis> {
        let state = self.knowledge().card(card)?;
        let missing = self.missing_under(&state.concept, now);

        let verdict = if state.lapses < DIAGNOSE_AFTER {
            Verdict::NotStruggling
        } else if missing.is_empty() {
            Verdict::NeedsRepetition
        } else {
            Verdict::MissingFoundation
        };

        Some(Diagnosis {
            card: card.clone(),
            concept: state.concept.clone(),
            lapses: state.lapses,
            missing_prerequisites: missing,
            verdict,
        })
    }

    /// Everything one concept's sheet shows, in one answer.
    ///
    /// The screen behind a star on the map, and the only screen in the product
    /// that explains itself: a number, the date it stops being true, and the
    /// prerequisites underneath with their own temperatures - so a cold row
    /// under a warm one *is* the diagnosis, visible before anything says a
    /// word.
    ///
    /// Composed here rather than on a surface because it needs the graph, the
    /// syllabus and two projections at once, and three surfaces assembling that
    /// independently is three chances to give one person three different
    /// verdicts about the same concept.
    ///
    /// Answers for a concept nobody has touched and for one the graph has never
    /// heard of. An empty sheet is a truthful sheet; refusing would put a gate
    /// on curiosity, and arriving at an idea from outside the syllabus is
    /// something this product deliberately allows.
    pub fn concept_sheet(&self, concept: &ConceptId, now: Now) -> ConceptSheet {
        let knowledge = self.knowledge();

        // The curated graph when it has one, the log's own edges otherwise. A
        // reader can assert an edge the syllabus never shipped, and a sheet
        // that ignored those would be missing exactly the prerequisites that
        // person thought hardest about.
        let prerequisites = if self.graph.contains(concept) {
            self.graph.prerequisites_of(concept)
        } else {
            knowledge.prerequisites_of(concept)
        };

        let built_on: Vec<(ConceptId, Temperature)> = prerequisites
            .iter()
            .map(|prerequisite| {
                (prerequisite.clone(), knowledge.temperature(prerequisite, now))
            })
            .collect();

        let missing: Vec<ConceptId> = built_on
            .iter()
            .filter(|(_, temperature)| {
                matches!(
                    temperature,
                    Temperature::Unlit | Temperature::Seen | Temperature::Cooling
                )
            })
            .map(|(prerequisite, _)| prerequisite.clone())
            .collect();

        let cards = knowledge.cards_for(concept);
        let due: Vec<CardId> = knowledge.due(now);
        let due_here = cards.iter().filter(|card| due.contains(card)).count();

        // The worst verdict any card here has earned. A concept with one card
        // failed four times and nine answered cleanly is a concept with a
        // missing foundation, and averaging that away is how the single most
        // valuable thing this product can say gets lost.
        let verdict = cards
            .iter()
            .filter_map(|card| self.diagnose_card(card, now))
            .map(|diagnosis| diagnosis.verdict)
            .min_by_key(|verdict| match verdict {
                Verdict::MissingFoundation => 0,
                Verdict::NeedsRepetition => 1,
                Verdict::NotStruggling => 2,
            });

        // Days since the most recent answer, from the cards themselves - the
        // only record of when this concept was last actually tested.
        let last_seen = cards
            .iter()
            .filter_map(|card| knowledge.card(card))
            .filter_map(|state| state.last_review)
            .max();

        let examined_by: Vec<(ExamId, Weight)> = self
            .syllabus
            .exams()
            .filter_map(|exam| {
                self.syllabus
                    .get(exam)
                    .and_then(|syllabus| syllabus.node(concept))
                    .map(|node| (exam.clone(), node.weight))
            })
            .collect();

        ConceptSheet {
            concept: concept.clone(),
            temperature: knowledge.temperature(concept, now),
            // `Knowledge::recall` answers 1.0 for a concept with nothing to
            // recall, which is right for a caller asking "is anything being
            // lost" and exactly wrong for a dial captioned *chance you could
            // recall this right now*: it would read 100% for something the
            // reader has never met. None is the truthful answer, and the
            // surface has something else to say.
            recall: cards
                .iter()
                .filter_map(|card| knowledge.card(card))
                .any(|state| state.reps > 0)
                .then(|| knowledge.recall(concept, now)),
            days_since_seen: last_seen
                .map(|at| at.days_until(now.instant()).floor().max(0.0) as i64),
            unlocks: self.graph.downstream(concept).len(),
            cards: cards.len(),
            due: due_here,
            built_on,
            missing,
            examined_by,
            verdict,
        }
    }

    /// What to tell a reader who has spent `minutes` of one sitting on a place
    /// they said they drift to, or `None` (ADR-0099).
    ///
    /// **Nothing unless the reader named this host and allowed it** - the same
    /// question [`crate::projection::Shape::may_notice_drift`] answers - and
    /// nothing before the wait they chose. Then one sentence, leading with the
    /// concept slipping fastest and the due cards that would hold it; failing
    /// that, what is due; failing that, the time alone. `minutes` is an
    /// argument and goes nowhere: no op is written here or by the caller.
    pub fn drift_notice(&self, host: &str, minutes: u32, now: Now) -> Option<drift::Notice> {
        let shape = self.shape();
        let wait = shape.drifting()?.minutes;
        let place = shape.drift_place(host)?.to_owned();
        if minutes < wait {
            return None;
        }
        let worst = self.forgetting(now).into_iter().next().map(|(concept, _)| concept);
        let stake = match &worst {
            Some(concept) => drift::Stake::Slipping {
                name: self.lexicon().title(concept),
                cards: self
                    .due_cards(now)
                    .iter()
                    .filter(|card| &card.concept == concept && !card.is_new)
                    .count(),
            },
            None => {
                let agenda = self.agenda(now);
                if agenda.due.is_empty() {
                    drift::Stake::Nothing
                } else {
                    drift::Stake::Due {
                        cards: agenda.due.len(),
                        minutes: agenda.review_minutes,
                    }
                }
            }
        };
        Some(drift::Notice {
            said: drift::say(&place, minutes, &stake, self.companion().tone()),
            concept: worst,
            place,
        })
    }

    /// What is slipping, worst first.
    ///
    /// Ordered by how much has been lost rather than by when it was learned -
    /// the thing closest to gone is the thing worth an evening.
    pub fn forgetting(&self, now: Now) -> Vec<(ConceptId, f64)> {
        let knowledge = self.knowledge();
        let mut cooling: Vec<(ConceptId, f64)> = knowledge
            .concepts()
            .filter(|concept| knowledge.temperature(concept, now) == Temperature::Cooling)
            .map(|concept| (concept.clone(), knowledge.recall(concept, now)))
            .collect();

        cooling.sort_by(|a, b| a.1.total_cmp(&b.1).then_with(|| a.0.cmp(&b.0)));
        cooling
    }

    /// What is waiting on the reader today: fading, asked for, due, left a while.
    ///
    /// See [`crate::todo`] and ADR-0068. The review row counts exactly what
    /// [`Session::agenda`] counts, so Today and this list can never disagree
    /// about how much is due - they share [`Session::due_now`].
    pub fn to_do(&self, now: Now, utc_offset_minutes: i16) -> crate::todo::ToDo {
        let due = self.due_now(now).len();
        let fading = self.forgetting(now);
        let tasks = self.tasks().open();
        let owed = crate::todo::Owed {
            library: self.library(),
            due_cards: due,
            review_minutes: minutes_for_cards(due),
            fading: &fading,
            tasks: &tasks,
        };
        crate::todo::to_do(&owed, now, utc_offset_minutes)
    }

    /// What the reader means to do (ADR-0103).
    pub fn tasks(&self) -> &crate::projection::Tasks {
        &self.projections.tasks
    }

    /// Brings a task that could wait back into today (ADR-0169): the task
    /// written again whole with `planned` at `at`, the free time the plan's
    /// [`crate::day::Waiting::back`] named. `None` when the task is not open
    /// or the time has passed. Nothing is written here.
    pub fn bring_back(
        &self,
        task: &crate::ids::TaskId,
        at: Timestamp,
        now: Now,
    ) -> Option<OpKind> {
        let task = self.tasks().get(task).filter(|t| !t.done)?;
        if at <= now.instant() {
            return None;
        }
        Some(OpKind::TaskSet {
            task: task.task.clone(),
            title: task.title.clone(),
            due: task.due,
            planned: Some(at),
            minutes: task.minutes,
            concept: task.concept.clone(),
            source: task.source.clone(),
            repeat: None,
        })
    }

    /// The rest of today, planned by the core (ADR-0103).
    ///
    /// Composed here because only here can the routine, the tasks, the queue,
    /// what is slipping, the next concept and the exam be seen at once - the
    /// rules themselves are all in [`crate::day`].
    ///
    /// `nights` and `screen_minutes` are **arguments and nothing else**, for
    /// the reason `rested` gives: both are refetchable, and the log is
    /// permanent, exported and synced. Screen time is the reader's to give:
    /// without `WatchingAllowed` it is ignored here even if a surface sent it,
    /// so a surface that forgot to ask cannot make the core use it (rule 4).
    pub fn day(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        nights: &[crate::rest::Night],
        screen_minutes: Option<u32>,
    ) -> crate::day::Plan {
        let phone =
            Phone { nights: nights.to_vec(), screen: screen_minutes, ..Phone::default() };
        self.day_with(now, utc_offset_minutes, &phone)
    }

    /// The day, from everything the phone may hand the core (ADR-0141):
    /// what the reader did not allow is ignored here, whatever was sent.
    pub fn day_with(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> crate::day::Plan {
        let mut plan = self.planned_with(now, utc_offset_minutes, phone);
        plan.nudges = self.ward_nudges(&plan, now, utc_offset_minutes);
        plan.nudges.extend(self.life_nudges(&plan, now, utc_offset_minutes));
        plan.nudges.sort_by_key(|nudge| nudge.at);
        self.read_now(&mut plan, now, utc_offset_minutes, phone);
        plan.sections = self.sections(&plan, now, utc_offset_minutes, phone);
        plan
    }

    /// What Edit Today stands on (ADR-0195): the reader's own list, or the
    /// setup that follows what fills their days.
    pub fn today_in_force(&self) -> crate::today::InForce {
        crate::today::in_force(self.shape().today(), self.life().days())
    }

    /// Today's sections in the reader's order (ADR-0195): **only the wanted
    /// ones are computed**, and one with nothing to draw is left out.
    fn sections(
        &self,
        plan: &crate::day::Plan,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> Vec<crate::today::Section> {
        use crate::op::Band;
        use crate::today as t;
        let offset = utc_offset_minutes;
        let force = self.today_in_force();
        force
            .bands
            .iter()
            .copied()
            .filter_map(|band| match band {
                Band::GetBackTo => t::get_back(&plan.get_back_to),
                Band::DueSoon => t::due_soon(&plan.due_soon),
                Band::Timetable => t::timetable(&self.life_today(now, offset, phone)),
                Band::Goals => t::goals(&self.goals(now, offset)),
                Band::Money => {
                    let week = self.spending(now, offset);
                    let today = crate::butler::weekday_of(crate::butler::local_day(
                        now.instant(),
                        offset,
                    ));
                    t::money(&week, week.days[today], self.life().spends().next().is_some())
                }
                Band::FoodWater => {
                    let life = self.life();
                    let ever = !life.water().is_empty() || !life.meals().is_empty();
                    t::food_water(&crate::health::today(life, now, offset), ever)
                }
                Band::Practice => t::practice(
                    &crate::practice::read(self.life(), now, offset),
                    crate::butler::local_day(now.instant(), offset),
                ),
                Band::ComeBack => t::come_back(self.resurface(now).as_ref()),
                Band::Review => {
                    let agenda = self.agenda(now);
                    t::review(agenda.due.len(), agenda.review_minutes)
                }
                Band::Notes => t::notes(&self.notes().shelf(false, None)),
                Band::Next => {
                    let agenda = self.agenda(now);
                    let next = agenda.next_to_learn.first().map(|concept| {
                        let opens = self
                            .roadmap(now)
                            .next(usize::MAX)
                            .into_iter()
                            .find(|step| &step.concept == concept)
                            .map_or(0, |step| step.unlocks);
                        (concept, self.lexicon.title(concept), opens)
                    });
                    t::next(next)
                }
                Band::Noticed
                | Band::Missing
                | Band::Fading
                | Band::Day
                | Band::Asked
                | Band::Waiting
                | Band::Curiosity => None,
            })
            // The reader's look for each, rows or a tile (ADR-0195 §6).
            .map(|section| t::Section { look: force.look(section.band), ..section })
            // In its look, a section with nothing to draw is left out; a
            // tile always has its figure (ADR-0195 §4, §6).
            .filter(t::Section::draws)
            .collect()
    }

    /// What Today reads from the plan beside its blocks (ADR-0191): what
    /// today already held, the sentence for each stretch of what is left,
    /// the free stretches, and which tasks are due today.
    ///
    /// A class the reader marked once it began moves from the plan's blocks
    /// to what today held, as a done task does: it is no longer ahead.
    fn read_now(
        &self,
        plan: &mut crate::day::Plan,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) {
        let life = self.life();
        let fixed = crate::life::fixed_today(
            life,
            &self.life_today(now, utc_offset_minutes, phone),
            now,
            utc_offset_minutes,
        );
        let done = self.tasks().done();
        let exercise = life.exercise().map_or("Exercise", |p| crate::life::kind_word(p.kind));
        let past = crate::day::Past {
            done: &done,
            fixed: &fixed,
            marked: life
                .courses()
                .flat_map(|c| c.recent_marks.iter().map(|at| (c.course.clone(), *at)))
                .collect(),
            sessions: life.sessions(),
            exercise,
        };
        plan.earlier = crate::day::earlier(&past, now, utc_offset_minutes);
        let marked: Vec<(Timestamp, Option<crate::ids::CourseId>)> = plan
            .earlier
            .iter()
            .filter(|e| e.mark == crate::day::Mark::Marked)
            .map(|e| (e.block.starts, e.block.course.clone()))
            .collect();
        plan.blocks.retain(|b| {
            !(b.kind == crate::day::BlockKind::Class
                && marked.iter().any(|(at, course)| *at == b.starts && *course == b.course))
        });
        let tomorrow = crate::butler::local_instant(
            crate::butler::local_day(now.instant(), utc_offset_minutes) + 1,
            0,
            utc_offset_minutes,
        );
        plan.due_today = self
            .tasks()
            .open()
            .iter()
            .filter(|t| t.due.is_some_and(|d| d < tomorrow))
            .map(|t| t.task.clone())
            .collect();
        let placed: std::collections::BTreeSet<crate::ids::TaskId> =
            plan.blocks.iter().filter_map(|b| b.task.clone()).collect();
        // Named as the week names it in a sentence: the one exam chosen, in
        // capitals, or none, and the row says "Your exam".
        let exams = self.exams();
        let name = match exams.as_slice() {
            [one] => one.as_str().to_uppercase(),
            _ => String::new(),
        };
        let exam = self.companion().exam_date().map(|on| (on, name));
        // People to get back to are their own group, never a deadline
        // (ADR-0194).
        let deadlines: Vec<&crate::projection::Task> =
            self.tasks().open().into_iter().filter(|t| !crate::get_back::is_reply(t)).collect();
        plan.due_soon =
            crate::life::due_soon(&deadlines, &placed, exam, now, utc_offset_minutes);
        // Each deadline's sheet says when the phone will ring for it
        // (ADR-0193): its own time, or the evening before and the morning of.
        for row in &mut plan.due_soon {
            let Some(task) = &row.task else { continue };
            let rings: Vec<Timestamp> = plan
                .nudges
                .iter()
                .filter(|n| n.task.as_ref() == Some(task))
                .map(|n| n.at)
                .collect();
            row.reminds = crate::life::reminds_said(&rings, now, utc_offset_minutes);
        }
        plan.next_from = crate::day::next_from(&plan.blocks, now);
        if let (false, Some(quiet)) = (plan.quiet, plan.quiet_from) {
            let work = &plan.work_hours;
            plan.said_from =
                crate::day::now_and_next(&plan.blocks, work, now, quiet, utc_offset_minutes);
            plan.free =
                crate::day::free_stretches(&plan.blocks, work, now, quiet, utc_offset_minutes);
        }
    }

    /// Your things (ADR-0159): what was kept, counted by kind, the dates
    /// found across it that are still ahead, and the most recent.
    pub fn things(&self, now: Now, utc_offset_minutes: i16) -> crate::things::Things {
        crate::things::read(self.notes(), self.library(), now, utc_offset_minutes)
    }

    /// The week ahead (ADR-0159): today and the six days after it, each
    /// planned by the same planner as Today from its own midnight, with what
    /// falls due on each, read into a strip, a line a day and a sentence.
    ///
    /// Today uses everything the phone said; a later day uses only what is
    /// true of later days - the nights (for the sleeping hours) and the
    /// calendar's busy times, which the phone sends for the week.
    pub fn week_ahead(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> crate::ahead::WeekAhead {
        self.week_ahead_with(now, utc_offset_minutes, phone, true)
    }

    /// The week ahead, with the exam among what falls due or not: the
    /// connector lending the day leaves it out (ADR-0175, ADR-0089).
    pub(crate) fn week_ahead_with(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
        with_exam: bool,
    ) -> crate::ahead::WeekAhead {
        use crate::butler::{local_day, local_instant};
        let today = local_day(now.instant(), utc_offset_minutes);
        let later = Phone {
            nights: phone.nights.clone(),
            busy: phone.busy.clone(),
            workouts: phone.workouts.clone(),
            ..Phone::default()
        };
        let plans: Vec<(i64, crate::day::Plan)> = (0..7)
            .map(|d| {
                let day = today + d;
                let plan = if d == 0 {
                    self.planned_with(now, utc_offset_minutes, phone)
                } else {
                    let morning = Now::at(local_instant(day, 1, utc_offset_minutes));
                    self.planned_with(morning, utc_offset_minutes, &later)
                };
                (day, plan)
            })
            .collect();
        let in_week = |day: i64| (today..today + 7).contains(&day);
        let mut due: Vec<(i64, String, Option<i64>)> = self
            .tasks()
            .open()
            .iter()
            .filter_map(|t| {
                t.due.map(|at| {
                    let minute = crate::life::due_minute(at, utc_offset_minutes);
                    (local_day(at, utc_offset_minutes), t.title.clone(), minute)
                })
            })
            .filter(|(day, _, _)| in_week(*day))
            .collect();
        if let Some(exam) = self.companion().exam_date().filter(|_| with_exam) {
            let day = local_day(exam, utc_offset_minutes);
            if in_week(day) {
                due.push((day, "the exam".to_owned(), None));
            }
        }
        due.sort();
        let work = self.life().work_hours().unwrap_or_default();
        crate::ahead::read(&plans, &due, today, utc_offset_minutes, work)
    }

    /// A letter from Saekhi about a month of the reader's own record
    /// (ADR-0170): the last whole month, or this one so far.
    pub fn letter(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        which: crate::letter::Month,
    ) -> crate::letter::Letter {
        let record = crate::letter::Record {
            life: self.life(),
            done: self.tasks().done().iter().filter_map(|t| t.done_at).collect(),
            tone: self.companion().tone(),
            name: self.butler().name(),
            currency: self.currency(),
            kept: self.library().items().iter().map(|item| item.saved_at).collect(),
        };
        crate::letter::write(&record, now, utc_offset_minutes, which)
    }

    /// Today's food and water, and the week's (ADR-0171).
    pub fn health(
        &self,
        now: Now,
        utc_offset_minutes: i16,
    ) -> (crate::health::Today, crate::health::Week) {
        (
            crate::health::today(self.life(), now, utc_offset_minutes),
            crate::health::week(self.life(), now, utc_offset_minutes),
        )
    }

    /// This week's spending (ADR-0168).
    pub fn spending(&self, now: Now, utc_offset_minutes: i16) -> crate::money::Week {
        crate::money::read(self.life(), now, utc_offset_minutes)
    }

    /// The currency the reader keeps their spending in: the budget's, else
    /// the last one they logged in, else rupees.
    pub fn currency(&self) -> String {
        if let Some((_, code)) = self.life().budget() {
            return code.to_owned();
        }
        self.life()
            .spends()
            .max_by(|a, b| (a.at, &a.id).cmp(&(b.at, &b.id)))
            .map_or_else(|| "INR".to_owned(), |s| s.currency.clone())
    }

    /// The reader's goals this week (ADR-0167), each measured from what the
    /// log holds, with next week's size where the weeks behind it suggest one.
    pub fn goals(&self, now: Now, utc_offset_minutes: i16) -> Vec<crate::goals::Standing> {
        crate::goals::read(self.life(), now, utc_offset_minutes)
    }

    /// A question about the reader's own day, answered in a sentence
    /// (ADR-0163), or `None` when the words are not one - then they are a
    /// job, a thing to do, or a question for what was kept, as before.
    ///
    /// Every fact is one the core already had: the day's plan, the week
    /// ahead, the list, the timetable, the standings, the practice. Nothing
    /// is written and no model is asked.
    pub fn about(
        &self,
        question: &str,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> Option<crate::about::Told> {
        use crate::about::{self, Topic, Which};
        use crate::butler::{local_day, weekday_name, weekday_of};
        let asked = about::read(question)?;
        let offset = utc_offset_minutes;
        let today = local_day(now.instant(), offset);
        let today_weekday = weekday_of(today);
        // Days from today the question names: tomorrow, or the next such
        // weekday (today's own name is today).
        let in_days = |which: Which| match which {
            Which::Today => 0,
            Which::Tomorrow => 1,
            Which::Weekday(day) => (day as i64 - today_weekday as i64).rem_euclid(7),
        };
        Some(match asked.topic {
            Topic::Next => about::next(&self.planned_with(now, offset, phone), now, offset),
            Topic::Wait => about::wait(&self.planned_with(now, offset, phone)),
            Topic::Month => about::month(&self.letter(
                now,
                offset,
                if asked.words.iter().any(|w| w == "this") {
                    crate::letter::Month::This
                } else {
                    crate::letter::Month::Last
                },
            )),
            Topic::Today => {
                let week = self.week_ahead(now, offset, phone);
                about::today(
                    &self.planned_with(now, offset, phone),
                    week.days.first(),
                    now,
                    offset,
                )
            }
            Topic::Day => {
                let days = asked.which.map_or(1, in_days);
                let week = self.week_ahead(now, offset, phone);
                let name = match days {
                    0 => "Today".to_owned(),
                    1 => "Tomorrow".to_owned(),
                    _ => weekday_name(weekday_of(today + days)).to_owned(),
                };
                let classes: Vec<(String, i64)> =
                    crate::life::classes_on(self.life(), today + days)
                        .into_iter()
                        .map(|(course, slot)| (course.name.clone(), i64::from(slot.start)))
                        .collect();
                about::day(week.days.get(days as usize), &name, &classes)
            }
            Topic::Week => about::week(&self.week_ahead(now, offset, phone)),
            Topic::Due => {
                let overdue: Vec<String> = self
                    .tasks()
                    .open()
                    .iter()
                    .filter(|t| t.due.is_some_and(|due| local_day(due, offset) < today))
                    .map(|t| t.title.clone())
                    .collect();
                about::due(&overdue, &self.week_ahead(now, offset, phone))
            }
            Topic::Free => {
                about::free(&self.planned_with(now, offset, phone), now, offset, asked.time)
            }
            Topic::Classes => {
                let life = self.life();
                let classes: Vec<about::Class> = (0..7)
                    .flat_map(|d| {
                        crate::life::classes_on(life, today + d).into_iter().map(
                            move |(course, slot)| about::Class {
                                in_days: d,
                                weekday: weekday_of(today + d),
                                start: i64::from(slot.start),
                                name: course.name.clone(),
                            },
                        )
                    })
                    .collect();
                let any_set = life.courses().any(|course| !course.slots.is_empty());
                about::classes(
                    &classes,
                    any_set,
                    asked.which,
                    today_weekday,
                    crate::life::local_minute_of(now.instant(), offset),
                )
            }
            Topic::Attendance => {
                let standings: Vec<crate::life::Standing> =
                    self.life().courses().map(crate::life::standing).collect();
                about::attendance(&standings, &asked.words)
            }
            Topic::Marks => {
                let standings: Vec<crate::life::Standing> =
                    self.life().courses().map(crate::life::standing).collect();
                about::marks(&standings, crate::life::sgpa(&standings), &asked.words)
            }
            Topic::Replies => {
                about::replies(&self.planned_with(now, offset, phone).get_back_to)
            }
            Topic::Owed => {
                let mut owed: Vec<about::Owed> = self
                    .tasks()
                    .open()
                    .into_iter()
                    .filter_map(|task| match &task.source {
                        Some(crate::op::TaskSource::Owed { person }) => Some(about::Owed {
                            person: person.clone(),
                            title: task.title.clone(),
                            due: task.due,
                        }),
                        _ => None,
                    })
                    .collect();
                // Soonest due first; those with no day said last.
                owed.sort_by_key(|o| (o.due.is_none(), o.due));
                about::owed(&owed, now, offset)
            }
            Topic::Exam => {
                let outlook = self.outlook(now);
                // By name: the exam whose date it is, or with no date the
                // one exam chosen. A path (a role, a skill) is never named
                // as an exam.
                let chosen: Vec<ExamId> = self.readiness().exams_chosen().cloned().collect();
                let named = match outlook.day {
                    Some(day) => {
                        chosen.iter().find(|e| self.companion().goal_for(e) == Some(day))
                    }
                    None => match chosen.as_slice() {
                        [one] => Some(one),
                        _ => None,
                    },
                };
                let name = named.map(|e| e.as_str().to_uppercase()).unwrap_or_default();
                let days = outlook.day.map(|on| local_day(on, offset) - today);
                // A course's exam ahead (ADR-0201), soonest first: with no
                // competitive exam's date set, these are the answer; with
                // one, they follow it.
                let mut courses: Vec<(String, i64)> = self
                    .life()
                    .courses()
                    .filter_map(|c| Some((c.name.clone(), local_day(c.exam?, offset))))
                    .filter(|(_, day)| *day >= today)
                    .collect();
                courses.sort_by(|a, b| a.1.cmp(&b.1).then(a.0.cmp(&b.0)));
                if courses.is_empty() {
                    about::exam(&name, !self.exams().is_empty(), days, &outlook)
                } else if days.is_some_and(|d| d >= 0) {
                    let mut told = about::exam(&name, true, days, &outlook);
                    told.lines.extend(about::course_exam_lines(&courses, today));
                    told
                } else {
                    about::course_exams(&courses, today)
                }
            }
            Topic::List => {
                let open: Vec<String> =
                    self.tasks().open().iter().map(|t| t.title.clone()).collect();
                about::list(&open)
            }
            Topic::Practice => {
                about::practice(&crate::practice::read(self.life(), now, offset), &asked.words)
            }
            Topic::Review => about::review(&self.planned_with(now, offset, phone)),
            Topic::Goals => about::goals(&crate::goals::read(self.life(), now, offset)),
            Topic::Money => about::money(&crate::money::read(self.life(), now, offset)),
            Topic::Health => {
                let (today, week) = self.health(now, offset);
                about::health(&today, &week)
            }
            Topic::WhatIf => {
                let weighed = match crate::whatif::read(question, today) {
                    Some(proposal) if proposal.minutes.is_some() => {
                        self.what_if(&proposal, &asked.words, now, offset, phone)
                    }
                    Some(proposal) => crate::whatif::incomplete(&proposal),
                    None => return None,
                };
                about::Told { topic: Topic::WhatIf, said: weighed.said, lines: weighed.lines }
            }
        })
    }

    /// What a commitment the reader is weighing would change (ADR-0173,
    /// plan step M52): the seven days from when it starts (from tomorrow at
    /// the earliest) planned twice by the same planner as Today - as things
    /// are, and with its time taken like a busy time - and read into the
    /// study a week, the gym, practice, the classes it clashes with and what
    /// attendance can absorb, and the study left before the exam. `words`
    /// are the question's, for naming the exam it asks about. **Nothing is
    /// written.**
    pub fn what_if(
        &self,
        proposal: &crate::whatif::Proposal,
        words: &[String],
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> crate::whatif::Weighed {
        use crate::butler::{local_day, local_instant, weekday_of};
        use crate::whatif::{read_plan, Clash, Day, Facts};
        let offset = utc_offset_minutes;
        let today = local_day(now.instant(), offset);
        let first = proposal.from.map_or(today + 1, |from| from.max(today + 1));
        let as_is = Phone {
            nights: phone.nights.clone(),
            busy: phone.busy.clone(),
            workouts: phone.workouts.clone(),
            ..Phone::default()
        };
        let life = self.life();
        // The gym's week, read once from the Monday it begins (the first on
        // or after `first`), as things are and with the commitment's time
        // taken on each of its days: a future day planned alone would
        // believe nothing was done earlier in its week.
        let monday = first + (7 - weekday_of(first) as i64) % 7;
        let gym_week = |phone: &Phone| {
            self.life_today(Now::at(local_instant(monday, 1, offset)), offset, phone).exercise
        };
        let gym_before = gym_week(&as_is);
        let gym_after = gym_week(&Phone {
            weighing: (monday..monday + 7).filter_map(|day| proposal.on(day, offset)).collect(),
            ..as_is.clone()
        });
        let session_on = |week: &Option<crate::life::ExerciseWeek>, day: i64| {
            let week = week.as_ref()?;
            let planned = week.days.get(weekday_of(day))?;
            (planned.state == crate::life::DayState::Planned)
                .then_some(planned.start)
                .flatten()
                .map(|start| (i64::from(start), i64::from(start) + i64::from(week.minutes)))
        };
        // Per course, how many of its classes the commitment overlaps on each
        // weekday - the same every week, so a week is enough to count.
        let mut clashing: BTreeMap<crate::ids::CourseId, [u32; 7]> = BTreeMap::new();
        let days: Vec<Day> = (0..7)
            .map(|d| {
                let day = first + d;
                let morning = Now::at(local_instant(day, 1, offset));
                let before = self.planned_with(morning, offset, &as_is);
                let taken = proposal.on(day, offset);
                let after = match taken {
                    Some(span) => {
                        let with = Phone { weighing: vec![span], ..as_is.clone() };
                        read_plan(
                            &self.planned_with(morning, offset, &with),
                            day,
                            offset,
                            session_on(&gym_after, day),
                        )
                    }
                    None => read_plan(&before, day, offset, session_on(&gym_before, day)),
                };
                if let Some((from, to)) = taken {
                    for (course, slot) in crate::life::classes_on(life, day) {
                        let (start, end) = crate::life::slot_span(day, slot, offset);
                        if start < to && from < end {
                            clashing.entry(course.course.clone()).or_default()
                                [weekday_of(day)] += 1;
                        }
                    }
                }
                Day {
                    day,
                    before: read_plan(&before, day, offset, session_on(&gym_before, day)),
                    after,
                    runs: taken.is_some(),
                }
            })
            .collect();
        let clashes: Vec<Clash> = clashing
            .iter()
            .filter_map(|(id, per_day)| {
                let course = life.courses().find(|c| &c.course == id)?;
                let standing = crate::life::standing(course);
                let week: u32 = per_day.iter().sum();
                let lost = match proposal.until {
                    Some(until) => (first..=until)
                        .filter(|day| proposal.runs(*day))
                        .map(|day| per_day[weekday_of(day)])
                        .sum(),
                    None => week,
                };
                Some(Clash {
                    name: course.name.clone(),
                    days: (0..7).filter(|d| per_day[*d] > 0).collect(),
                    lost,
                    whole: proposal.until.is_some(),
                    safe: standing.safe_misses.filter(|_| course.kind.is_class()),
                    line: course.min_attendance,
                    class: course.kind.is_class(),
                })
            })
            .collect();
        let exam = self
            .companion()
            .exam_date()
            .map(|at| local_day(at, offset))
            .filter(|day| *day > today)
            .map(|day| (self.exam_called(words), day));
        let exam_minutes = exam.as_ref().map(|(_, exam_day)| {
            let typical = |day: i64| &days[(day - first).rem_euclid(7) as usize];
            (today + 1..*exam_day).fold((0, 0), |(before, after), day| {
                let d = typical(day);
                let with = if proposal.runs(day) { d.after.room } else { d.before.room };
                (before + d.before.room, after + with)
            })
        });
        crate::whatif::weigh(&Facts {
            proposal: proposal.clone(),
            days,
            clashes,
            exam,
            exam_minutes,
            gym: gym_before.as_ref().map(|week| {
                let planned = |week: &Option<crate::life::ExerciseWeek>| {
                    week.as_ref().map_or(0, |w| {
                        w.days
                            .iter()
                            .filter(|d| d.state == crate::life::DayState::Planned)
                            .count() as u32
                    })
                };
                (u32::from(week.target), planned(&gym_before), planned(&gym_after))
            }),
        })
    }

    /// What the exam is called in a sentence: the one the words name, else
    /// the only one chosen, else "your exam". Exam ids are short names
    /// ("cat", "gmat"), said in capitals.
    fn exam_called(&self, words: &[String]) -> String {
        let exams = self.exams();
        exams
            .iter()
            .find(|exam| words.iter().any(|w| w == &exam.as_str().to_lowercase()))
            .or_else(|| (exams.len() == 1).then(|| &exams[0]))
            .map_or_else(|| "your exam".to_owned(), |exam| exam.as_str().to_uppercase())
    }

    /// Focus time (plan `2026-12-08-goldmine` step 2): *"Focus on the deck
    /// for 2 hours"* as the deck held in the longest free stretch left today
    /// inside work hours, or before bed on a day without work - read from
    /// the same plan Today draws, so a meeting, a class, the gym and a time
    /// the reader chose are never moved. `task` is the new task's id, minted
    /// by the surface (ADR-0005). `None` when the words are not that, or no
    /// stretch of half an hour is left: Ask's reading then offers it as a
    /// plain task. **Nothing is written here.**
    pub fn focus(
        &self,
        text: &str,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
        task: crate::ids::TaskId,
    ) -> Option<Proposed> {
        let asked = crate::focus::read(text)?;
        let plan = self.planned_with(now, utc_offset_minutes, phone);
        let held = crate::focus::hold(&plan, &asked, now, utc_offset_minutes)?;
        Some(Proposed {
            said: crate::focus::said(&asked, &held, utc_offset_minutes),
            go: "Hold it",
            done: "Done. It's on Today, and that time is yours.",
            kind: OpKind::TaskSet {
                task,
                title: asked.what,
                due: None,
                planned: Some(held.starts),
                minutes: u16::try_from(held.minutes).ok(),
                concept: None,
                source: None,
                repeat: None,
            },
        })
    }

    /// Something said to be done to the day (ADR-0165), as the one change it
    /// asks for and the words that offer it - or `None` when the words are
    /// not that, or name nothing the log holds. **Nothing is written here**:
    /// the surface shows the offer, and appends the op only on a tap.
    pub fn deed(&self, text: &str, now: Now, utc_offset_minutes: i16) -> Option<Proposed> {
        use crate::deed::read;
        // Work hours (ADR-0192, plan Part 6c): "I work 9 to 6", "mera
        // office 9 se 6", "night shift 10 pm to 6 am". First, because the
        // reader is saying how every working day goes, and two clock numbers
        // are not a spend. The same `WorkHoursSet` Settings writes, so the
        // day is planned around it the moment the reader taps.
        if let Some(slots) = crate::hours::heard(text) {
            return Some(if slots.is_empty() {
                Proposed {
                    said: "No fixed work hours?".to_owned(),
                    go: "Set it",
                    done: "Done. Your days are planned without work hours.",
                    kind: OpKind::WorkHoursSet { slots },
                }
            } else {
                Proposed {
                    said: format!("Set your work hours to {}?", crate::life::work_said(&slots)),
                    go: "Set work hours",
                    done: "Done. Study, practice and the gym go around work from today.",
                    kind: OpKind::WorkHoursSet { slots },
                }
            });
        }
        // A course's exam date (ADR-0201): "Physics exam on 12 Jan". Only
        // for a course the reader has, named by its own words, so "Physics
        // test series registration on 12 Jan" stays a reminder.
        let courses: Vec<&crate::projection::life::Course> =
            self.life().courses().filter(|c| c.kind.is_class()).collect();
        if let Some(heard) = crate::revision::heard(text, &courses, now, utc_offset_minutes) {
            let course = courses.iter().find(|c| c.course == heard.course)?;
            let day = crate::butler::local_day(heard.at, utc_offset_minutes);
            let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
            let starts = day - crate::revision::window_for(course);
            let name = &course.name;
            let first = if heard.days == 0 {
                String::new()
            } else if starts <= today {
                " Revision starts today.".to_owned()
            } else {
                format!(" Revision starts on {}.", crate::butler::date_words(starts))
            };
            return Some(Proposed {
                said: format!("{name} exam on {}?{first}", crate::butler::date_words(day)),
                go: "Set the date",
                done: "Done. Revision is spread back from the exam on Today.",
                kind: OpKind::CourseExamSet {
                    course: course.course.clone(),
                    at: Some(heard.at),
                },
            });
        }
        // A day off on one date (ADR-0203): "I'm off tomorrow", "holiday on
        // Friday", "kal chhutti hai". Its words are a closed list, so
        // "apply for leave on Monday" stays a reminder.
        if let Some(day) = crate::off::heard(text, now, utc_offset_minutes) {
            if self.life().is_off(day) {
                return None;
            }
            let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
            let named = match day - today {
                0 => "Today".to_owned(),
                1 => "Tomorrow".to_owned(),
                _ => crate::butler::date_words(day),
            };
            return Some(Proposed {
                said: format!("{named} off? No work, classes or study planned that day."),
                go: "Take the day off",
                done: "Done. Nothing is planned that day but what you timed yourself.",
                kind: OpKind::DayOffSet {
                    date: day,
                    off: true,
                    utc_offset_minutes: Some(utc_offset_minutes),
                },
            });
        }
        // A spend (ADR-0168): "spent 120 on lunch". Read first, because it
        // says a number and a thing, as practice does; the money reader
        // refuses a number followed by a length of time.
        if let Some(spend) = crate::money::heard(text) {
            let currency = spend.currency.map_or_else(|| self.currency(), str::to_owned);
            let amount = crate::money::money(u64::from(spend.minor), &currency);
            return Some(Proposed {
                said: if spend.on.is_empty() {
                    format!("Log {amount} spent?")
                } else {
                    format!("Log {amount} on {}?", spend.on)
                },
                go: "Log it",
                done: "Logged in this week's spending.",
                kind: OpKind::Spent {
                    minor: spend.minor,
                    currency,
                    on: spend.on,
                    kind: spend.kind,
                },
            });
        }
        // Food and water (ADR-0171): "had 2 glasses of water", "skipped
        // breakfast". After money, so "spent 20 on water" stays a spend.
        if let Some(said) = crate::health::heard(text) {
            return Some(match said {
                crate::health::Heard::Water(glasses) => Proposed {
                    said: if glasses == 1 {
                        "Log a glass of water?".to_owned()
                    } else {
                        format!("Log {glasses} glasses of water?")
                    },
                    go: "Log it",
                    done: "Logged.",
                    kind: OpKind::WaterLogged { glasses },
                },
                crate::health::Heard::Meal(meal, ate) => Proposed {
                    said: format!(
                        "Log {} as {} today?",
                        meal.word(),
                        if ate { "eaten" } else { "skipped" }
                    ),
                    go: "Log it",
                    done: "Logged.",
                    kind: OpKind::MealLogged { meal, ate },
                },
            });
        }
        self.offer(read(text)?, text, now, utc_offset_minutes)
    }

    /// The offer for something said to be done to the day, already read:
    /// the task, course or skill its words name, looked up in the log, and
    /// the op a tap would write - or `None` when the words name nothing the
    /// log holds. `text` is read again only for a move's time. Shared by the
    /// rules (`deed`) and the phone's model (`understood`, ADR-0180), so
    /// both offer exactly the same change for the same thing.
    fn offer(
        &self,
        heard: crate::deed::Heard,
        text: &str,
        now: Now,
        utc_offset_minutes: i16,
    ) -> Option<Proposed> {
        use crate::deed::{best_match, Heard};
        let quoted = |title: &str| format!("\u{201c}{title}\u{201d}");
        match heard {
            heard @ (Heard::Done(_) | Heard::Drop(_)) => {
                let dropping = matches!(heard, Heard::Drop(_));
                let (Heard::Done(words) | Heard::Drop(words)) = heard else {
                    return None;
                };
                let open = self.tasks().open();
                let titles: Vec<&str> = open.iter().map(|t| t.title.as_str()).collect();
                let Some(found) = best_match(&words, &titles) else {
                    // Not a task: perhaps a goal of the reader's own
                    // (ADR-0167) - "done with my reading" ticks it once.
                    if dropping {
                        return None;
                    }
                    let own: Vec<&crate::projection::life::WeeklyGoal> = self
                        .life()
                        .goals()
                        .filter(|g| g.toward == crate::op::GoalToward::Own)
                        .collect();
                    let names: Vec<&str> = own.iter().map(|g| g.title.as_str()).collect();
                    let goal = own[best_match(&words, &names)?];
                    return Some(Proposed {
                        said: format!("Count {} done once this week?", quoted(&goal.title)),
                        go: "Count it",
                        done: "Counted toward this week.",
                        kind: OpKind::WeeklyGoalLogged { goal: goal.goal.clone() },
                    });
                };
                let task = open[found];
                Some(if dropping {
                    Proposed {
                        said: format!("Take {} off To do?", quoted(&task.title)),
                        go: "Take it off",
                        done: "Taken off To do.",
                        kind: OpKind::TaskDropped { task: task.task.clone() },
                    }
                } else {
                    Proposed {
                        said: format!("Mark {} as done?", quoted(&task.title)),
                        go: "Mark done",
                        done: "Done. It is off To do.",
                        kind: OpKind::TaskDone {
                            task: task.task.clone(),
                            done: true,
                            occurrence: None,
                        },
                    }
                })
            }
            Heard::Move(words) => {
                let open = self.tasks().open();
                let titles: Vec<&str> = open.iter().map(|t| t.title.as_str()).collect();
                let task = open[best_match(&words, &titles)?];
                // When to: read from the whole sentence by the same reader
                // that reads "remind me tomorrow at 6". No time said, or one
                // already gone, is no offer: a move to nowhere is not one.
                let when = crate::intentions::read(text, now.instant(), utc_offset_minutes)?;
                let planned = when.planned(now)?;
                let offset = utc_offset_minutes;
                let today = crate::butler::local_day(now.instant(), offset);
                let day = crate::butler::local_day(planned, offset);
                let clock = crate::life::clock(crate::life::local_minute_of(planned, offset));
                let on = match day - today {
                    0 => format!("today at {clock}"),
                    1 => format!("tomorrow at {clock}"),
                    n if n < 7 => format!(
                        "{} at {clock}",
                        crate::butler::weekday_name(crate::butler::weekday_of(day))
                    ),
                    _ => return None,
                };
                Some(Proposed {
                    said: format!("Move {} to {on}?", quoted(&task.title)),
                    go: "Move it",
                    done: "Moved. Your day is planned around it.",
                    kind: OpKind::TaskSet {
                        task: task.task.clone(),
                        title: task.title.clone(),
                        due: task.due,
                        planned: Some(planned),
                        minutes: task.minutes,
                        concept: task.concept.clone(),
                        source: task.source.clone(),
                        repeat: None,
                    },
                })
            }
            Heard::Class { attended, words } => {
                let course = self
                    .life()
                    .courses()
                    .filter(|c| c.kind.is_class())
                    .find(|c| crate::about::named(&c.name, &words))?;
                Some(Proposed {
                    said: if attended {
                        format!("Mark {} as attended today?", course.name)
                    } else {
                        format!("Mark {} as missed today?", course.name)
                    },
                    go: if attended { "I was there" } else { "Missed it" },
                    done: if attended { "Marked as attended." } else { "Marked as missed." },
                    kind: OpKind::ClassMarked { course: course.course.clone(), attended },
                })
            }
            Heard::Exercised => {
                let plan = self.life().exercise()?;
                Some(Proposed {
                    said: format!(
                        "Log today's session, {}?",
                        crate::about::span(u64::from(plan.minutes))
                    ),
                    go: "Log it",
                    done: "Logged.",
                    kind: OpKind::ExerciseLogged { minutes: plan.minutes },
                })
            }
            Heard::SkipExercise => {
                self.life().exercise()?;
                Some(Proposed {
                    said: "Skip today's session? It is placed again later in the week."
                        .to_owned(),
                    go: "Skip today",
                    done: "Skipped. Nothing is owed.",
                    kind: OpKind::ExerciseSkipped,
                })
            }
            Heard::Practised { minutes, words } => {
                let skill =
                    self.life().skills().find(|s| crate::about::named(&s.name, &words))?;
                let minutes = minutes.unwrap_or(skill.minutes).max(1);
                Some(Proposed {
                    said: format!(
                        "Log {} of {}?",
                        crate::about::span(u64::from(minutes)),
                        skill.name
                    ),
                    go: "Log it",
                    done: "Logged.",
                    kind: OpKind::Practised {
                        skill: skill.skill.clone(),
                        minutes,
                        focus: None,
                        next: None,
                        lesson: None,
                    },
                })
            }
        }
    }

    /// When the reader is busy from now, and what a busy reply says
    /// (ADR-0182): today's classes, exercise and calendar-busy blocks, and
    /// the sleep hours they said, each with the reader's `template` worded
    /// for it. The phone decides nothing about either.
    pub fn busy_replies(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
        template: &str,
    ) -> crate::busy::Busy {
        crate::busy::windows(
            &self.planned_with(now, utc_offset_minutes, phone),
            self.life().sleep(),
            template,
            now,
            utc_offset_minutes,
        )
    }

    /// What the phone's own model understood of what the reader `said`
    /// (ADR-0180), answered as the rules answer the same thing said their way: an offer for one tap, an
    /// answer about the day, or something to remember, with the model's
    /// reading in plain words. `None` when the model's call is unreadable or
    /// names nothing the log holds. **Nothing is written here**, as with
    /// [`Session::deed`]: the model names, the core decides, the tap writes.
    pub fn understood(
        &self,
        said: &str,
        output: &str,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> Option<(String, Understanding)> {
        use crate::understood::{read, Reading};
        let understood = read(output, said)?;
        let offset = utc_offset_minutes;
        let answer = match understood.reading {
            Reading::Deed(heard) => {
                Understanding::Offer(self.offer(heard, &understood.read_as, now, offset)?)
            }
            Reading::Logged(said) => Understanding::Offer(self.deed(&said, now, offset)?),
            Reading::Remember(said) => {
                Understanding::Remember(crate::intentions::read(&said, now.instant(), offset)?)
            }
            Reading::Question(asked) => {
                Understanding::Told(self.about(&asked, now, offset, phone)?)
            }
        };
        Some((understood.read_as, answer))
    }

    /// The day as ADR-0103 plans it, before Ward adds what it says and the
    /// limit takes away what the reader stopped answering.
    fn planned(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        nights: &[crate::rest::Night],
        screen_minutes: Option<u32>,
    ) -> crate::day::Plan {
        let phone =
            Phone { nights: nights.to_vec(), screen: screen_minutes, ..Phone::default() };
        self.planned_with(now, utc_offset_minutes, &phone)
    }

    pub(crate) fn planned_with(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> crate::day::Plan {
        let companion = self.companion();
        let agenda = self.agenda(now);
        // People to get back to are never placed (ADR-0194): they have their
        // own group and their own ring. Nor is what someone owes the reader
        // (ADR-0202): it is theirs to do, and it is asked about on its day.
        let (replies, open): (Vec<&crate::projection::Task>, Vec<&crate::projection::Task>) =
            self.tasks().open().into_iter().partition(|t| crate::get_back::is_reply(t));
        let (owed, open): (Vec<&crate::projection::Task>, Vec<&crate::projection::Task>) =
            open.into_iter().partition(|t| crate::get_back::is_owed(t));
        let lexicon = self.lexicon();
        let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
        // Yesterday evening, and the small hours after it: a mood tapped at
        // half past midnight is still about the day before.
        let low_evening = self
            .butler()
            .mood_between(
                crate::butler::local_instant(today - 1, 0, utc_offset_minutes),
                crate::butler::local_instant(today, 5 * 60, utc_offset_minutes),
            )
            .is_some_and(|mood| mood == crate::op::Mood::Low);
        let known = crate::day::Known {
            routine: companion.routine(),
            tasks: &open,
            replies: &replies,
            owed: &owed,
            off_today: self.life().is_off(today),
            due_cards: agenda.due.len(),
            review_minutes: agenda.review_minutes,
            slipping: self.forgetting(now).first().map(|(concept, _)| lexicon.title(concept)),
            next: agenda
                .next_to_learn
                .first()
                .map(|concept| (concept.clone(), lexicon.title(concept))),
            days_to_exam: companion
                .exam_date()
                .map(|target| now.instant().days_until(target).floor() as i64),
            tone: companion.tone(),
            low_evening,
            sizing: crate::life::sizing(
                self.life(),
                &self.tasks().done(),
                self.slept(&phone.nights),
                now,
                utc_offset_minutes,
            ),
            fixed: crate::life::fixed_today(
                self.life(),
                &self.life_today(now, utc_offset_minutes, phone),
                now,
                utc_offset_minutes,
            ),
            sleep: self.sleep_hours(&phone.nights, utc_offset_minutes),
            practice: crate::practice::due_today(self.life(), now, utc_offset_minutes),
            revision: crate::revision::due_today(self.life(), now, utc_offset_minutes),
            limits: crate::day::Limits::of(self.life().rules().map(|(_, _, rule)| rule)),
            work_hours: crate::life::work_stretches(self.life(), today, utc_offset_minutes),
        };
        let shape = self.shape();
        let watching = companion.may_watch();
        let signals = crate::day::Signals {
            slept: crate::day::last_night(self.slept(&phone.nights), now, utc_offset_minutes),
            screen: phone.screen.filter(|_| watching),
            // Which apps is the total broken down: both grants, or nothing.
            apps: if watching && shape.may_read(crate::op::Signal::Apps) {
                phone.apps.clone()
            } else {
                Vec::new()
            },
            steps: phone.steps.filter(|_| shape.may_read(crate::op::Signal::Steps)),
            busy: self.meetings(phone),
        };
        let mut plan = crate::day::plan(&known, signals, now, utc_offset_minutes);
        // Which tasks came from a note, so their blocks can say so (ADR-0157).
        plan.from_notes = open
            .iter()
            .filter(|t| matches!(t.source, Some(crate::op::TaskSource::Note { .. })))
            .map(|t| t.task.clone())
            .collect();
        // Whether a study block may offer Study mode is the log's answer
        // (ADR-0128); starting it is always the reader's tap.
        plan.focus = shape.may_focus();
        plan
    }

    /// A job read from what was typed (ADR-0157): a draft message, an event
    /// or the plan, with a receipt of what was done. `None` for words that
    /// are not a job.
    pub fn job(
        &self,
        text: &str,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> Option<crate::jobs::Job> {
        use crate::day::BlockKind;
        let plan = self.planned_with(now, utc_offset_minutes, phone);
        let week_end = now.instant().as_millis() + 7 * 86_400_000;
        let hours = self.sleep_hours(&phone.nights, utc_offset_minutes);
        let gym = self
            .life_today(now, utc_offset_minutes, phone)
            .exercise
            .map_or(0, |w| usize::from(w.target));
        let facts = crate::jobs::PlanFacts {
            due_this_week: self
                .tasks()
                .open()
                .iter()
                .filter(|t| t.due.is_some_and(|d| d.as_millis() <= week_end))
                .count(),
            classes_today: plan.blocks.iter().filter(|b| b.kind == BlockKind::Class).count(),
            placed_today: plan
                .blocks
                .iter()
                .filter(|b| {
                    matches!(b.kind, BlockKind::Task | BlockKind::Review | BlockKind::Learn)
                })
                .count(),
            gym_this_week: gym,
            bed: hours.bed,
            wake: hours.wake,
        };
        crate::jobs::read(text, now, utc_offset_minutes, facts)
    }

    /// Everything ready for the reader's go-ahead (ADR-0157): classes just
    /// ended, lines in notes that say "I will", a task stuck on Later, a
    /// skill behind its week, the hours the nights suggest.
    pub fn ready(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        nights: &[crate::rest::Night],
    ) -> Vec<crate::ready::Offer> {
        let open = self.tasks().open();
        let life = self.life();
        let practice = crate::practice::read(life, now, utc_offset_minutes);
        let inputs = crate::ready::Inputs {
            notes: self.notes(),
            tasks: self.tasks(),
            life,
            in_the_way: crate::life::ask(life, &open, now)
                .into_iter()
                .map(|a| (a.task, a.title))
                .collect(),
            skills: practice
                .skills
                .iter()
                .map(|s| {
                    (
                        s.skill.clone(),
                        s.name.clone(),
                        s.per_week,
                        s.week_days,
                        s.session_minutes,
                        s.last,
                    )
                })
                .collect(),
            hours: self.sleep_hours(nights, utc_offset_minutes),
            day: self.day_stretches(now, utc_offset_minutes, nights),
        };
        crate::ready::offers(&inputs, now, utc_offset_minutes)
    }

    /// Today's plan as `(start, end, word)` in local minutes past midnight,
    /// rests and breaks left out, for fitting a session into a gap
    /// (ADR-0159). The word is what a reader calls the block: "the gym", a
    /// class's own name, "study".
    fn day_stretches(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        nights: &[crate::rest::Night],
    ) -> Vec<(i64, i64, String)> {
        use crate::day::BlockKind;
        let phone = Phone { nights: nights.to_vec(), ..Phone::default() };
        self.planned_with(now, utc_offset_minutes, &phone)
            .blocks
            .iter()
            .filter(|b| !matches!(b.kind, BlockKind::Rest | BlockKind::Break))
            .map(|b| {
                let start = (b.starts.as_millis().div_euclid(60_000)
                    + i64::from(utc_offset_minutes))
                .rem_euclid(24 * 60);
                let word = match b.kind {
                    BlockKind::Exercise => "the gym".to_owned(),
                    BlockKind::Learn | BlockKind::Review => "study".to_owned(),
                    BlockKind::Busy => "something in your calendar".to_owned(),
                    BlockKind::Practice => format!("{} practice", b.title),
                    _ => b.title.clone(),
                };
                (start, start + i64::from(b.minutes), word)
            })
            .collect()
    }

    /// A new reader's first steps on Today (ADR-0176): add a timetable,
    /// keep one thing, start improving. Empty once all are done, or once
    /// the reader said *Not now*.
    pub fn first_steps(&self, now: Now) -> Vec<crate::start::Step> {
        let next = self.agenda(now).next_to_learn.first().map(|next| {
            let opens = self
                .roadmap(now)
                .next(usize::MAX)
                .into_iter()
                .find(|step| &step.concept == next)
                .map_or(0, |step| step.unlocks);
            (next.clone(), self.lexicon.title(next), opens)
        });
        let life = self.life();
        // The first skill they named: by when it was made, then its id.
        let skill = life
            .skills()
            .min_by(|a, b| (a.made, &a.skill).cmp(&(b.made, &b.skill)))
            .map(|s| (s.skill.clone(), s.name.clone()));
        crate::start::first_steps(&crate::start::Firsts {
            declined: life.declined(crate::start::FIRST_STEPS_OFFER),
            courses: life.courses().next().is_some(),
            timetable: life.courses().any(|course| !course.slots.is_empty()),
            kept: !self.notes().pages().is_empty() || !self.library().items().is_empty(),
            met: self.progress(now).touched,
            practised: !life.practice().is_empty(),
            next,
            skill,
            days: life.days(),
            work_hours: life.work_hours().is_some(),
        })
    }

    /// Day one, answered (ADR-0156): whether the reader has said what they
    /// are working towards, and which of the first questions they answered.
    pub fn start(
        &self,
        nights: &[crate::rest::Night],
        utc_offset_minutes: i16,
    ) -> crate::start::Start {
        let life = self.life();
        crate::start::start(
            life.days(),
            self.exams().len(),
            life.courses().count(),
            life.skills().count(),
            self.yours().len(),
            life.exercise().is_some(),
            life.sleep(),
            self.sleep_hours(nights, utc_offset_minutes),
        )
    }

    /// What Saekhi will do with day one's answers, in three lines (ADR-0209):
    /// the courses, a roadmap, a fixed night, the exercise plan and the
    /// skills, as the log holds them now.
    pub fn start_lines(&self) -> Vec<String> {
        let life = self.life();
        crate::start::lines(&crate::start::Answered {
            courses: life.courses().map(|c| c.name.clone()).collect(),
            roadmap: !self.exams().is_empty(),
            topics: !self.yours().is_empty(),
            quiet: life.sleep().filter(|s| s.fixed).map(|s| (s.bed, s.wake)),
            exercise: life.exercise().map(|plan| (plan.kind, plan.from)),
            skills: life.skills().map(|s| s.name.clone()).collect(),
        })
    }

    /// When the reader sleeps (ADR-0156): what they said when it is fixed,
    /// else what the nights the phone reported say, else 23:00 to 07:00.
    pub fn sleep_hours(
        &self,
        nights: &[crate::rest::Night],
        utc_offset_minutes: i16,
    ) -> crate::rest::Hours {
        crate::rest::hours(self.life().sleep(), self.slept(nights), utc_offset_minutes)
    }

    /// What one notification holds for the reader's day (ADR-0212): a date,
    /// a change or an ask, matched against their courses and open tasks.
    /// A query: it reads only the words handed to it and writes nothing.
    pub fn caught(
        &self,
        notification: &crate::catch::Notification<'_>,
        utc_offset_minutes: i16,
    ) -> Option<crate::catch::Catch> {
        crate::catch::caught(notification, self.life(), self.tasks(), utc_offset_minutes)
    }

    /// Life around the studying (ADR-0145): exercise, courses, what is in
    /// the way, the light day.
    pub fn life(&self) -> &crate::projection::Life {
        &self.projections.life
    }

    /// What the home screen's calendar widget shows (ADR-0146): what is left
    /// of today's plan and the dated things in the week ahead.
    pub fn calendar(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> crate::calendar::Calendar {
        // The widget's copy is kept on disk and seen without choosing to: it
        // says Busy, whatever the reader allowed (ADR-0192, I-87).
        let plan = self.planned_with(now, utc_offset_minutes, &phone.untitled());
        // A person to get back to is no deadline (ADR-0194 §3), whatever
        // day was said with them: Today keeps them out of Due soon, and so
        // does the widget's week.
        let open: Vec<&crate::projection::Task> = self
            .tasks()
            .open()
            .into_iter()
            .filter(|task| !crate::get_back::is_reply(task))
            .collect();
        let found: Vec<(String, Timestamp)> =
            crate::dates::coming(self.notes(), now, utc_offset_minutes, None)
                .into_iter()
                .map(|(_, found)| (found.title.clone(), found.start()))
                .collect();
        crate::calendar::calendar(&plan, &open, &found, now, utc_offset_minutes)
    }

    /// What moved in today's plan since `before` was shown, in one line
    /// (ADR-0146), and which part of the day it is: a surface keeps the plan
    /// it showed first in each part, and asks against that.
    pub fn moved(
        &self,
        before: &[crate::day::Shown],
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> (Option<String>, Vec<crate::day::Shown>) {
        let plan = self.planned_with(now, utc_offset_minutes, phone);
        (crate::day::moved(before, &plan, now, utc_offset_minutes), crate::day::shown(&plan))
    }

    /// The calendar's busy times the phone handed in, when the reader allowed
    /// the calendar to be read (ADR-0146); nothing otherwise, whatever was
    /// sent (rule 4).
    pub fn busy(&self, phone: &Phone) -> Vec<(Timestamp, Timestamp)> {
        self.meetings(phone).into_iter().map(|b| (b.from, b.to)).collect()
    }

    /// The calendar's busy times as the day plans them (ADR-0192): none
    /// without `SignalAllowed { calendar }`, and each title kept - cleaned
    /// by [`crate::day::clean_title`] - only with `SignalAllowed {
    /// meeting_titles }` as well. Whatever the phone sent, this is the only
    /// place a title gets past. Never written anywhere.
    pub fn meetings(&self, phone: &Phone) -> Vec<crate::day::BusyTime> {
        let mut busy = self.calendar_busy(phone);
        // What the reader is weighing is their own words, not a signal read
        // (ADR-0173): it takes no grant.
        busy.extend(
            phone.weighing.iter().map(|(from, to)| crate::day::BusyTime::untitled(*from, *to)),
        );
        busy
    }

    /// The calendar's own busy times, without what the reader is weighing:
    /// what [`Session::meetings`] holds before that is added.
    fn calendar_busy(&self, phone: &Phone) -> Vec<crate::day::BusyTime> {
        let shape = self.shape();
        let names = shape.may_read(crate::op::Signal::MeetingTitles);
        if shape.may_read(crate::op::Signal::Calendar) {
            phone
                .busy
                .iter()
                .map(|b| crate::day::BusyTime {
                    from: b.from,
                    to: b.to,
                    title: b
                        .title
                        .as_deref()
                        .filter(|_| names)
                        .and_then(crate::day::clean_title),
                })
                .collect()
        } else {
            Vec::new()
        }
    }

    /// The nights the phone handed in, when the reader allowed sleep to be
    /// read (ADR-0174); none otherwise, whatever was sent (rule 4).
    pub fn slept<'a>(&self, nights: &'a [crate::rest::Night]) -> &'a [crate::rest::Night] {
        if self.shape().may_read(crate::op::Signal::Sleep) {
            nights
        } else {
            &[]
        }
    }

    /// Life around the studying, answered for this moment (ADR-0145).
    pub fn life_today(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> crate::life::Today {
        let open = self.tasks().open();
        let done = self.tasks().done();
        let companion = self.companion();
        let busy = self.busy(phone);
        let workouts: &[crate::life::Workout] =
            if self.shape().may_read(crate::op::Signal::Workouts) {
                &phone.workouts
            } else {
                &[]
            };
        let inputs = crate::life::Inputs {
            life: self.life(),
            open: &open,
            done: &done,
            routine: companion.routine(),
            days_to_exam: companion
                .exam_date()
                .map(|target| now.instant().days_until(target).floor() as i64),
            nights: self.slept(&phone.nights),
            busy: &busy,
            workouts,
        };
        let mut today = crate::life::today(&inputs, now, utc_offset_minutes);
        // Only the calendar itself, never what the reader is weighing: a
        // plan they are trying out is not yet over anything (ADR-0213).
        today.clashes = crate::life::clashes(
            self.life(),
            &self.calendar_busy(phone),
            now,
            utc_offset_minutes,
        );
        today
    }

    /// Ward, the butler (ADR-0138): its setting, the moods noted, what it sent.
    pub fn butler(&self) -> &crate::projection::Butler {
        &self.projections.butler
    }

    /// The greeting for this moment, on the reader's clock.
    pub fn greeting(&self, now: Now, utc_offset_minutes: i16) -> crate::butler::Greeting {
        crate::butler::greeting(now, utc_offset_minutes)
    }

    /// The soonest dated thing in the reader's notes, within a week.
    pub fn soon(&self, now: Now, utc_offset_minutes: i16) -> Option<crate::butler::Soon> {
        let horizon = now.instant().as_millis() + crate::butler::SOON_DAYS * 86_400_000;
        crate::dates::coming(self.notes(), now, utc_offset_minutes, None)
            .into_iter()
            .find(|(_, found)| found.start().as_millis() <= horizon)
            .map(|(page, found)| crate::butler::Soon {
                title: found.title.clone(),
                said: found.said.clone(),
                note: page.title.clone(),
            })
    }

    /// You's one line (ADR-0139): the soonest dated thing, then what waits to
    /// be read and done.
    pub fn you_brief(&self, now: Now, utc_offset_minutes: i16) -> String {
        crate::butler::you_brief(
            self.soon(now, utc_offset_minutes).as_ref(),
            self.library().inbox().len(),
            self.tasks().open().len(),
        )
    }

    /// The morning brief, from everything the phone may hand the core.
    pub fn morning_with(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        phone: &Phone,
    ) -> crate::butler::Morning {
        let plan = self.planned_with(now, utc_offset_minutes, phone);
        let brief = crate::butler::morning(
            &plan,
            self.soon(now, utc_offset_minutes).as_ref(),
            self.greeting(now, utc_offset_minutes),
        );
        self.with_goal(brief, now, utc_offset_minutes)
    }

    /// The brief, with the week's goal furthest behind tied to the day
    /// (ADR-0167, plan step M37) when there is room for one more line. A
    /// goal already met for the week, or none set, adds nothing.
    fn with_goal(
        &self,
        mut brief: crate::butler::Morning,
        now: Now,
        utc_offset_minutes: i16,
    ) -> crate::butler::Morning {
        if brief.lines.len() >= crate::butler::BRIEF_LINES {
            return brief;
        }
        let behind = crate::goals::read(self.life(), now, utc_offset_minutes)
            .into_iter()
            .filter(|g| g.done < g.per_week)
            .min_by(|a, b| {
                let share =
                    |g: &crate::goals::Standing| f64::from(g.done) / f64::from(g.per_week);
                share(a).total_cmp(&share(b))
            });
        if let Some(goal) = behind {
            brief.lines.push(crate::butler::Line {
                said: goal.said.trim_end_matches('.').to_owned(),
                why: "Your goal for the week".to_owned(),
            });
        }
        brief
    }

    /// The morning brief for the day planned now.
    pub fn morning(
        &self,
        now: Now,
        utc_offset_minutes: i16,
        nights: &[crate::rest::Night],
        screen_minutes: Option<u32>,
    ) -> crate::butler::Morning {
        let plan = self.planned(now, utc_offset_minutes, nights, screen_minutes);
        let brief = crate::butler::morning(
            &plan,
            self.soon(now, utc_offset_minutes).as_ref(),
            self.greeting(now, utc_offset_minutes),
        );
        self.with_goal(brief, now, utc_offset_minutes)
    }

    /// The evening look-back for today.
    pub fn look_back(&self, now: Now, utc_offset_minutes: i16) -> crate::butler::LookBack {
        let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
        let midnight = crate::butler::local_instant(today, 0, utc_offset_minutes);
        let tomorrow = crate::butler::local_instant(today + 1, 0, utc_offset_minutes);
        let lexicon = self.lexicon();
        let mut reviewed: Vec<String> = Vec::new();
        for card in self.butler().reviewed_between(midnight, tomorrow) {
            if let Some(state) = self.knowledge().card(card) {
                let name = lexicon.title(&state.concept);
                if !reviewed.contains(&name) {
                    reviewed.push(name);
                }
            }
        }
        let tasks = self.tasks();
        let done: Vec<String> = tasks
            .done()
            .into_iter()
            .filter(|task| task.done_at.is_some_and(|at| at >= midnight && at < tomorrow))
            .map(|task| task.title.clone())
            .collect();
        let moves: Vec<(crate::ids::TaskId, String)> = tasks
            .open()
            .into_iter()
            .filter(|task| {
                task.due.is_some_and(|due| due < tomorrow)
                    || task.planned.is_some_and(|at| at < tomorrow)
            })
            .map(|task| (task.task.clone(), task.title.clone()))
            .collect();
        crate::butler::look_back(crate::butler::Evening {
            done,
            reviewed,
            moves,
            mood_noted: self.butler().mood_between(midnight, tomorrow).is_some(),
            tone: self.companion().tone(),
            greeting: self.greeting(now, utc_offset_minutes),
        })
    }

    /// Whether the reader turned the week's look back on (ADR-0131).
    pub fn week_is_on(&self) -> bool {
        self.readiness().is_on(crate::op::Feature::WeeklyReview)
    }

    /// Whether to offer the week, once (ADR-0131, the owner's 25 Oct answer):
    /// after [`crate::butler::WEEK_OFFER_DAYS`] days of use, and never again
    /// once it was turned on, or turned down.
    pub fn week_offered(&self) -> bool {
        let readiness = self.readiness();
        !readiness.already_handled(crate::op::Feature::WeeklyReview)
            && readiness.active_days() >= crate::butler::WEEK_OFFER_DAYS
    }

    /// The weekday the week is looked back on, Monday as 0 (ADR-0131).
    pub fn review_weekday(&self) -> usize {
        crate::butler::review_weekday(
            self.companion().routine().map_or(&[][..], |routine| &routine.days[..]),
        )
    }

    /// Whether a local day is the review day, with the week turned on.
    fn reviews_on(&self, day: i64) -> bool {
        self.week_is_on() && crate::butler::weekday_of(day) == self.review_weekday()
    }

    /// The week, looked back on: the seven local days ending today
    /// (ADR-0131). Asked for on any day; the review day is when it is offered.
    pub fn week(&self, now: Now, utc_offset_minutes: i16) -> crate::butler::Week {
        let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
        let from = crate::butler::local_instant(today - 6, 0, utc_offset_minutes);
        let until = crate::butler::local_instant(today + 1, 0, utc_offset_minutes);
        let once = |names: &mut Vec<String>, name: String| {
            if !names.contains(&name) {
                names.push(name);
            }
        };

        let mut kept: Vec<(crate::time::Timestamp, String)> = self
            .library()
            .saved_between(from, until)
            .into_iter()
            .map(|item| (item.saved_at, item.title.clone()))
            .collect();
        for page in self.notes().pages() {
            if page.created >= from && page.created < until {
                let title = page.title.clone().unwrap_or_else(|| "A note".to_owned());
                kept.push((page.created, title));
            }
        }
        kept.sort();
        let mut kept_names: Vec<String> = Vec::new();
        for (_, title) in kept {
            once(&mut kept_names, title);
        }

        let tasks = self.tasks();
        let mut done: Vec<_> = tasks
            .done()
            .into_iter()
            .filter_map(|task| {
                task.done_at.filter(|at| *at >= from && *at < until).map(|at| (at, task))
            })
            .collect();
        done.sort_by(|a, b| a.0.cmp(&b.0).then_with(|| a.1.task.cmp(&b.1.task)));
        let open: Vec<(crate::ids::TaskId, String)> = tasks
            .open()
            .into_iter()
            .filter(|task| {
                task.due.is_some_and(|due| due < until)
                    || task.planned.is_some_and(|at| at < until)
            })
            .map(|task| (task.task.clone(), task.title.clone()))
            .collect();

        let lexicon = self.lexicon();
        let mut practised: Vec<String> = Vec::new();
        for card in self.butler().reviewed_between(from, until) {
            if let Some(state) = self.knowledge().card(card) {
                once(&mut practised, lexicon.title(&state.concept));
            }
        }

        crate::butler::week(crate::butler::WeekHeld {
            kept: kept_names,
            done: done.into_iter().map(|(_, task)| task.title.clone()).collect(),
            open,
            practised,
            tone: self.companion().tone(),
        })
    }

    /// What is coming, soonest first: the dates found in the reader's notes
    /// and the tasks they gave a time, in one order (plan step M10, the
    /// Desk's *Coming up*). A task made from a found date is the same
    /// appointment, so it is not shown twice: the date stands for both.
    pub fn coming_up(&self, now: Now, utc_offset_minutes: i16) -> Vec<Coming<'_>> {
        let dates = crate::dates::coming(self.notes(), now, utc_offset_minutes, None);
        let from_dates: Vec<(crate::ids::NoteId, String)> =
            dates.iter().map(|(page, found)| (page.note.clone(), found.line.clone())).collect();
        let mut out: Vec<(i64, u8, String, Coming<'_>)> = Vec::new();
        for (page, found) in dates {
            let at = found.start().as_millis();
            let key = format!("{}#{}", page.note.as_str(), found.block.as_str());
            out.push((at, 0, key, Coming::Date(page, found)));
        }
        for task in self.tasks().open() {
            let Some(at) = task.planned.or(task.due) else { continue };
            let made_from_a_date = task.source.as_ref().is_some_and(|source| match source {
                crate::op::TaskSource::Note { note, line } => {
                    from_dates.iter().any(|(n, l)| n == note && l == line)
                }
                crate::op::TaskSource::Reply { .. } | crate::op::TaskSource::Owed { .. } => {
                    false
                }
            });
            if made_from_a_date {
                continue;
            }
            out.push((at.as_millis(), 1, task.task.as_str().to_owned(), Coming::Task(task)));
        }
        out.sort_by(|a, b| a.0.cmp(&b.0).then(a.1.cmp(&b.1)).then_with(|| a.2.cmp(&b.2)));
        out.into_iter().map(|(_, _, _, coming)| coming).collect()
    }

    /// One of the reader's own things, back when it matters (ADR-0130): a
    /// save or a note about today's next concept, or about one that is
    /// fading, with the reason. At most one, never something put away, and
    /// nothing is kept - it is found again each time, as dates are.
    pub fn resurface(&self, now: Now) -> Option<Resurfaced> {
        let agenda = self.agenda(now);
        let lexicon = self.lexicon();
        let mut asked: Vec<(ConceptId, bool)> = Vec::new();
        if let Some(next) = agenda.next_to_learn.first() {
            asked.push((next.clone(), false));
        }
        for (concept, _) in self.forgetting(now).into_iter().take(RESURFACE_FADING) {
            if !asked.iter().any(|(c, _)| *c == concept) {
                asked.push((concept, true));
            }
        }
        for (concept, fading) in asked {
            let sources = self.sources_of(&concept);
            let name = lexicon.title(&concept);
            let why = if fading {
                format!("About {name}, which is fading")
            } else {
                format!("About {name}, next on your path")
            };
            let saved = sources
                .saved
                .iter()
                .filter(|item| item.state != crate::op::TriageState::Archived)
                .max_by(|a, b| {
                    a.saved_at.cmp(&b.saved_at).then_with(|| b.capture.cmp(&a.capture))
                });
            if let Some(item) = saved {
                return Some(Resurfaced {
                    kind: ResurfacedKind::Saved,
                    id: item.capture.as_str().to_owned(),
                    title: item.title.clone(),
                    concept: concept.clone(),
                    why,
                });
            }
            let note = sources.notes.iter().find(|source| {
                self.notes().page(&source.note).is_some_and(|page| !page.archived)
            });
            if let Some(note) = note {
                return Some(Resurfaced {
                    kind: ResurfacedKind::Note,
                    id: note.note.as_str().to_owned(),
                    title: note
                        .title
                        .clone()
                        .or_else(|| note.opening.clone())
                        .unwrap_or_else(|| "A note of yours".to_owned()),
                    concept: concept.clone(),
                    why,
                });
            }
        }
        None
    }

    /// Which nudges the reader's answers allow (ADR-0138 section 4).
    pub fn allowance(&self) -> crate::butler::Allowance {
        crate::butler::allowance(self.butler())
    }

    /// What the reader's own week asks to hear (ADR-0146): today's exercise
    /// session, ten minutes before it starts, with *Done* and *Skip*; and the
    /// end of each class in the timetable, with *Attended* and *Missed*.
    /// Since ADR-0210, also a line ten minutes before a class, when its
    /// attendance, its exam or today's revision gives one, with no buttons.
    /// Never limited and never in quiet hours: the reader set the plan and
    /// gave the timetable.
    fn life_nudges(
        &self,
        plan: &crate::day::Plan,
        now: Now,
        utc_offset_minutes: i16,
    ) -> Vec<crate::day::Nudge> {
        use crate::day::{BlockKind, Nudge};
        use crate::op::NudgeKind;
        const BEFORE_SESSION: i64 = 10 * 60_000;
        const AFTER_CLASS: i64 = 5 * 60_000;
        let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
        // The reader's own bedtime (ADR-0156), as the plan worked it out.
        let quiet = plan.quiet_from.unwrap_or_else(|| {
            crate::butler::local_instant(today, crate::day::QUIET_FROM, utc_offset_minutes)
        });
        let mut out = Vec::new();
        for block in &plan.blocks {
            match block.kind {
                BlockKind::Exercise => {
                    let at = Timestamp::from_millis(block.starts.as_millis() - BEFORE_SESSION);
                    if at > now.instant() && at < quiet {
                        out.push(Nudge {
                            kind: NudgeKind::Exercise,
                            at,
                            title: format!(
                                "{} at {}",
                                block.title,
                                crate::life::clock(crate::life::local_minute_of(
                                    block.starts,
                                    utc_offset_minutes
                                ))
                            ),
                            said: format!("{} minutes. {}", block.minutes, block.why),
                            task: None,
                            exact: false,
                            later: None,
                            course: None,
                            minutes: u16::try_from(block.minutes).ok(),
                        });
                    }
                }
                BlockKind::Class => {
                    // Only a class is spoken about: something done every
                    // week is planned around and never marked (ADR-0146).
                    let Some(course) = self
                        .life()
                        .courses()
                        .find(|c| c.name == block.title && c.kind.is_class())
                    else {
                        continue;
                    };
                    // Ten minutes before, a line - only when its attendance,
                    // its exam or today's revision gives one (ADR-0210). It
                    // carries no course, so it carries no buttons: there is
                    // nothing to mark before a class.
                    let before =
                        Timestamp::from_millis(block.starts.as_millis() - BEFORE_SESSION);
                    let revise_at = plan
                        .blocks
                        .iter()
                        .find(|b| {
                            b.kind == BlockKind::Revise
                                && b.course.as_ref() == Some(&course.course)
                                && b.starts >= block.ends()
                        })
                        .map(|b| b.starts);
                    let said = (before > now.instant() && before < quiet)
                        .then(|| {
                            crate::life::before_class(
                                course,
                                block.starts,
                                revise_at,
                                utc_offset_minutes,
                            )
                        })
                        .flatten();
                    if let Some(said) = said {
                        out.push(Nudge {
                            kind: NudgeKind::Class,
                            at: before,
                            title: format!(
                                "{} at {}",
                                block.title,
                                crate::life::clock(crate::life::local_minute_of(
                                    block.starts,
                                    utc_offset_minutes
                                ))
                            ),
                            said,
                            task: None,
                            exact: false,
                            later: None,
                            course: None,
                            minutes: None,
                        });
                    }
                    let at = Timestamp::from_millis(block.ends().as_millis() + AFTER_CLASS);
                    if at > now.instant() && at < quiet {
                        out.push(Nudge {
                            kind: NudgeKind::Class,
                            at,
                            title: block.title.clone(),
                            said: "Were you there? One tap keeps your attendance right."
                                .to_owned(),
                            task: None,
                            exact: false,
                            later: None,
                            course: Some(course.course.clone()),
                            minutes: None,
                        });
                    }
                }
                _ => {}
            }
        }
        out
    }

    /// Everything Android is to set: the plan's own nudges, then what Ward
    /// says when the reader set it up to speak, all through the limit.
    fn ward_nudges(
        &self,
        plan: &crate::day::Plan,
        now: Now,
        utc_offset_minutes: i16,
    ) -> Vec<crate::day::Nudge> {
        use crate::day::Nudge;
        use crate::op::NudgeKind;
        let mut nudges = plan.nudges.clone();
        if let Some(setting) = self.butler().setting() {
            if !setting.speaks {
                // Quiet means quiet, except for the times the reader chose:
                // those were asked for one by one.
                nudges.retain(|nudge| nudge.kind == NudgeKind::Task);
            } else {
                let tone = self.companion().tone();
                let name = setting.name.clone();
                let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
                let after = |at: crate::time::Timestamp| at > now.instant();
                if let Some(minute) = setting.morning {
                    // Never in quiet hours (ADR-0103 section 5): a brief set
                    // before seven arrives at seven.
                    let minute = i64::from(minute).max(crate::day::QUIET_UNTIL);
                    for day in [today, today + 1] {
                        let at = crate::butler::local_instant(day, minute, utc_offset_minutes);
                        if !after(at) {
                            continue;
                        }
                        let brief = self.morning(Now::at(at), utc_offset_minutes, &[], None);
                        if brief.is_empty() {
                            continue;
                        }
                        nudges.push(Nudge {
                            kind: NudgeKind::Morning,
                            at,
                            title: name.clone(),
                            said: brief.body(),
                            task: None,
                            exact: false,
                            later: None,
                            course: None,
                            minutes: None,
                        });
                    }
                }
                if let Some(minute) = setting.evening.map(i64::from) {
                    let at = crate::butler::local_instant(today, minute, utc_offset_minutes);
                    if after(at) && minute < crate::day::QUIET_FROM {
                        nudges.push(Nudge {
                            kind: NudgeKind::Evening,
                            at,
                            title: name.clone(),
                            said: crate::butler::evening_body(tone),
                            task: None,
                            exact: false,
                            later: None,
                            course: None,
                            minutes: None,
                        });
                    }
                }
                let midnight = crate::butler::local_instant(today, 0, utc_offset_minutes);
                let reviewed_today =
                    !self.butler().reviewed_between(midnight, now.instant()).is_empty();
                let lexicon = self.lexicon();
                if let (false, Some((concept, _))) =
                    (reviewed_today, self.forgetting(now).first())
                {
                    if let Some(at) = crate::butler::fading_at(plan, now, utc_offset_minutes) {
                        nudges.push(Nudge {
                            kind: NudgeKind::Fading,
                            at,
                            title: lexicon.title(concept),
                            said: crate::butler::fading_body(tone),
                            task: None,
                            exact: false,
                            later: None,
                            course: None,
                            minutes: None,
                        });
                    }
                }
            }
        }
        self.week_nudges(&mut nudges, now, utc_offset_minutes);
        crate::butler::limit(nudges, &self.allowance(), utc_offset_minutes)
    }

    /// The week's nudge on the review day, today or tomorrow, standing in for
    /// that day's evening and helpful nudges (ADR-0131 section 4). Nothing
    /// when Ward was told to stay quiet.
    fn week_nudges(
        &self,
        nudges: &mut Vec<crate::day::Nudge>,
        now: Now,
        utc_offset_minutes: i16,
    ) {
        use crate::op::NudgeKind;
        let setting = self.butler().setting();
        if setting.is_some_and(|s| !s.speaks) {
            return;
        }
        let minute = crate::butler::week_minute(
            setting.and_then(|s| s.evening),
            self.companion().routine().filter(|r| !r.days.is_empty()).map(|r| r.hour),
        );
        let today = crate::butler::local_day(now.instant(), utc_offset_minutes);
        for day in [today, today + 1] {
            if !self.reviews_on(day) {
                continue;
            }
            nudges.retain(|nudge| {
                !(matches!(
                    nudge.kind,
                    NudgeKind::Evening | NudgeKind::Study | NudgeKind::Fading
                ) && crate::butler::local_day(nudge.at, utc_offset_minutes) == day)
            });
            let at = crate::butler::local_instant(day, minute, utc_offset_minutes);
            if at <= now.instant() {
                continue;
            }
            nudges.push(crate::day::Nudge {
                kind: NudgeKind::Week,
                at,
                title: self.butler().name().to_owned(),
                said: crate::butler::week_body(self.companion().tone()),
                task: None,
                exact: false,
                later: None,
                course: None,
                minutes: None,
            });
        }
    }

    /// The lines of `text` that hold the reader's words (ADR-0104) - a
    /// transcript before or after it is kept.
    pub fn keyword_hits(&self, text: &str) -> Vec<crate::keywords::Hit> {
        crate::keywords::hits(text, self.shape().keywords())
    }

    /// The same search across every kept note, most recently edited first,
    /// leaving out notes with no hit.
    pub fn keywords_in_notes(&self) -> Vec<(crate::ids::NoteId, Vec<crate::keywords::Hit>)> {
        let words = self.shape().keywords();
        if words.is_empty() {
            return Vec::new();
        }
        self.notes()
            .pages()
            .into_iter()
            .filter_map(|page| {
                let hits = crate::keywords::hits(&page.plain(), words);
                (!hits.is_empty()).then(|| (page.note.clone(), hits))
            })
            .collect()
    }

    /// Every card due now: what is scheduled, then the fresh ones the deck offers.
    ///
    /// One definition for every answer that counts the queue.
    pub(crate) fn due_now(&self, now: Now) -> Vec<CardId> {
        let mut due = self.knowledge().due(now);
        due.extend(self.fresh(due.len(), now).into_iter().map(|(card, _)| card));
        due
    }

    /// How far through the chosen exams the user is.
    pub fn progress(&self, now: Now) -> Progress {
        let roadmap = self.roadmap(now);
        let census = self.knowledge().census(now);

        Progress {
            in_scope: roadmap.len(),
            mastered: roadmap.mastery_fraction(),
            touched: census.values().sum(),
            cooling: census.get("cooling").copied().unwrap_or(0),
        }
    }

    /// The scheduler's parameters, for a surface that wants to show intervals.
    ///
    /// Delegates rather than constructing a default, so this can never disagree
    /// with the weights the knowledge projection actually used.
    pub fn scheduling(&self) -> Params {
        self.projections.knowledge.params()
    }

    /// What the party may see, or `None` when they may see nothing.
    ///
    /// The **second** of the two functions that decide what leaves the device,
    /// and the reason it is not part of [`Session::brief`] is that the two go
    /// to different kinds of recipient: a brief goes to a model, this goes to a
    /// person the reader knows, and almost nothing is safe in both. See
    /// `shared.rs` for the whole specification of what is left out.
    ///
    /// The grain comes from the log, so withdrawing consent needs no cache to
    /// be cleared anywhere: the next call simply answers `None`.
    pub fn shared(&self, now: Now) -> Option<Shared> {
        crate::shared::shared(self.party().grain(), self.knowledge(), self.graph(), now)
    }

    /// What an AI app the reader connected may read about what they studied,
    /// or `None` until they allowed it. The third door; see `connect.rs` for
    /// what is deliberately left out, and ADR-0089.
    pub fn studied(&self, now: Now) -> Option<crate::connect::Studied> {
        crate::connect::studied(self, now)
    }

    /// What an AI app the reader connected may read of what they wrote and
    /// saved, or `None` until they allowed it - a separate grant from
    /// [`Session::studied`], and neither opens the other.
    pub fn written(&self) -> Option<crate::connect::Written> {
        crate::connect::written(self)
    }

    /// What a model should be told about this learner, and nothing more.
    ///
    /// The one call that crosses the AI port. `about` narrows it to a concept
    /// when the question is about one - *explain this*, *draft cards for this*,
    /// *mark this recall attempt* - and is `None` for a question about the
    /// person rather than a topic.
    ///
    /// # Why this is a method on `Session` and not a constructor on `Brief`
    ///
    /// It needs the graph, the syllabus and four projections at once, and
    /// `Session` is the only thing that holds all of them. Putting it here also
    /// means there is exactly **one** function in the codebase that decides
    /// what leaves the device, which is the property worth having: a reviewer
    /// asking "what do we send?" has one place to read rather than a habit to
    /// audit.
    ///
    /// See `brief.rs` for what is deliberately absent from it.
    pub fn brief(&self, about: Option<&ConceptId>, now: Now) -> Brief {
        let knowledge = self.knowledge();
        let companion = self.companion();
        let scope = self.scope();

        let days_to_exam = companion
            .exam_date()
            .map(|target| now.instant().days_until(target).floor() as i64)
            .filter(|days| *days >= 0);

        let mut brief = Brief {
            exams: self.exams(),
            days_to_exam,
            archetype: companion.archetype(&self.facts(now, 0)),
            rapport: companion.rapport(),
            covered: self.outlook(now).covered(),
            ..Brief::default()
        };

        let Some(concept) = about else {
            return brief;
        };

        brief.concept = Some(concept.clone());
        brief.temperature = Some(knowledge.temperature(concept, now));
        brief.recall = Some(knowledge.recall(concept, now));
        brief.missing = self.missing_under(concept, now);
        brief.lapses = knowledge
            .cards_for(concept)
            .iter()
            .filter_map(|card| knowledge.card(card))
            .map(|state| state.lapses)
            .sum();

        // The verdict comes from whichever of this concept's cards is going
        // worst, because that is the one the reader is actually stuck on. A
        // concept with nine easy cards and one that has beaten them four times
        // is not "fine on average".
        brief.verdict = self
            .diagnose(now)
            .into_iter()
            .filter(|found| found.concept == *concept)
            .max_by_key(|found| found.lapses)
            .map(|found| found.verdict.word().to_string());

        // What an explanation is allowed to stand on. In-scope first, because
        // an analogy drawn from the syllabus is one the reader will meet again;
        // then by id, so two surfaces send the same twelve.
        let mut held: Vec<ConceptId> = knowledge
            .concepts()
            .filter(|other| *other != concept)
            .filter(|other| knowledge.temperature(other, now) == Temperature::Mastered)
            .cloned()
            .collect();
        held.sort_by(|a, b| {
            scope.contains_key(b).cmp(&scope.contains_key(a)).then_with(|| a.cmp(b))
        });
        held.truncate(LEAN_ON);
        brief.can_lean_on = held;

        brief
    }

    /// What this reader's nights did to what they remembered.
    ///
    /// `nights` comes from the phone's health store and is **handed in, never
    /// stored**: it is refetchable, and the op log is permanent, exported and
    /// synced (see `rest.rs`). `None` until there is enough of both kinds of
    /// night to compare, which for most readers is always.
    pub fn rested(
        &self,
        nights: &[crate::rest::Night],
        utc_offset_minutes: i16,
    ) -> Option<crate::rest::Rested> {
        let reviews = in_fold_order(self.log()).into_iter().filter_map(|op| match &op.kind {
            OpKind::CardReviewed { grade, .. } => Some((op.at, *grade)),
            _ => None,
        });
        crate::rest::rested(reviews, self.slept(nights), utc_offset_minutes)
    }

    /// Whether another call of this purpose is inside the account's allowance.
    ///
    /// `allowance` comes from the server, never from the log - see
    /// `projection::meter`. This is a courtesy so a surface can grey out a
    /// button rather than making a call it knows will be refused; the server
    /// is the enforcement point.
    pub fn may_call(&self, purpose: AiPurpose, now: Now, allowance: Option<u32>) -> bool {
        self.projections.meter.within(purpose, now, allowance)
    }

    /// The reader's study as a landscape, for the top of Today (ADR-0094).
    /// See [`crate::scene`] for what each element is.
    pub fn scene(&self, now: Now, utc_offset_minutes: i16) -> crate::scene::Scene {
        crate::scene::scene(self, now, utc_offset_minutes)
    }

    /// How much of what the chosen paths cover could be recalled right now,
    /// 0 to 1 - the moon on Today (ADR-0092).
    ///
    /// The mean probability of recall across the whole scope, weighted by
    /// exam weight for the reason [`Outlook::covered`] is: an exam does not
    /// test its topics equally, and an unweighted share is wrong in the
    /// reassuring direction. It is the outlook's own sum asked at `now`
    /// rather than on the day, so it needs no exam date - a roadmap with no
    /// sitting still has a moon.
    ///
    /// **Only what the forgetting curve can speak for counts.** A concept
    /// adds its recall once a card about it has been answered, and nothing
    /// before that ([`Knowledge::recalled`]). A page saved about it is
    /// exposure; the reader cannot yet be said to recall any of it, and a
    /// moon that waxed because somebody kept a link would be a moon that lies.
    ///
    /// Moves on both sides of the clock: a review raises it, and every hour
    /// without one lowers it, because that is what memory does. Nothing about
    /// it is consecutive, so there is nothing in it to break.
    ///
    /// `None` with nothing in scope - a moon over no path is about nothing.
    pub fn within_recall(&self, now: Now) -> Option<f64> {
        let scope = self.scope();
        let knowledge = self.knowledge();
        let mut total = 0.0;
        let mut recalled = 0.0;
        for (concept, weight) in &scope {
            let factor = weight.factor();
            total += factor;
            recalled += factor * knowledge.recalled(concept, now).unwrap_or(0.0);
        }
        if total <= 0.0 {
            return None;
        }
        Some((recalled / total).clamp(0.0, 1.0))
    }

    /// What the exam looks like from here.
    ///
    /// # It projects decay, and refuses to predict behaviour
    ///
    /// This is the question every candidate actually has - *am I going to be
    /// ready* - and it is one sentence away from being the most dishonest thing
    /// in the product. A number that says **you will be 84% ready** has to
    /// assume how much studying happens between now and then, and the moment it
    /// assumes that it is a horoscope: right for the person it flattered,
    /// devastating for the person it did not, and unfalsifiable until the day
    /// it stops mattering.
    ///
    /// So this answers a narrower question it can actually answer. Every number
    /// below is **what the forgetting curve says about what is already in
    /// there, if nothing further is done.** No study is assumed, no rate is
    /// extrapolated, nothing is predicted about the person. It is a floor, and
    /// a floor is the only honest thing to give somebody who is about to plan
    /// around it - every hour of work between now and the exam moves it up.
    ///
    /// The one that motivates is [`Outlook::at_risk`]: concepts held **now**
    /// that the curve says will be cold on the day. Those are hours that have
    /// already been paid for and are about to be lost, which is a far better
    /// reason to open the app than a streak.
    pub fn outlook(&self, now: Now) -> Outlook {
        let scope = self.scope();
        let knowledge = self.knowledge();
        let Some(sits_on) = self.projections.companion.exam_date() else {
            return Outlook { day: None, ..Outlook::default() };
        };

        let days = now.instant().days_until(sits_on);
        // An exam already sat is not an exam. Reporting decay towards a date in
        // the past would give a rising "at risk" count for ever after it.
        let then = Now::at(if days > 0.0 { sits_on } else { now.instant() });

        let mut outlook =
            Outlook { day: Some(sits_on), days_left: days.max(0.0), ..Outlook::default() };

        // The fade line: the same floor asked at evenly spaced dates between now
        // and the day, rather than at the two ends only. Empty once the exam has
        // passed - a line towards a date behind you is not a line.
        let instants: Vec<(f64, Now)> = if days > 0.0 {
            (0..=CURVE_STEPS)
                .map(|step| {
                    let ahead = days * f64::from(step) / f64::from(CURVE_STEPS);
                    (ahead, Now::at(now.instant().plus_days(ahead)))
                })
                .collect()
        } else {
            Vec::new()
        };
        let mut still_held = vec![0_usize; instants.len()];

        for (concept, weight) in &scope {
            let factor = weight.factor();
            outlook.weight_total += factor;

            // `recalled` is the mean retrievability of the concept's answered
            // cards, so asking it at the exam date is the decay curve run
            // forward with no reviews in between - exactly the floor.
            //
            // **Nothing answered is nothing held** (ADR-0092). This read
            // `recall`, which answers 1.0 for a concept with no answered card:
            // a page saved about a concept, or its Workings opened, counted as
            // held today *and on the day*, for ever. Harmless while the only
            // such touch was opening Workings; since saves are filed against
            // the syllabus (ADR-0090) it would have told a reader who kept
            // three pages that they hold six things.
            let (Some(held_now), Some(held_then)) =
                (knowledge.recalled(concept, now), knowledge.recalled(concept, then))
            else {
                outlook.untouched += 1;
                continue;
            };
            outlook.weight_holding += factor * held_then;

            if held_now >= HOLDING {
                for ((_, when), count) in instants.iter().zip(still_held.iter_mut()) {
                    if knowledge.recall(concept, *when) >= HOLDING {
                        *count += 1;
                    }
                }
            }

            let warm_now = held_now >= HOLDING;
            let warm_then = held_then >= HOLDING;
            match (warm_now, warm_then) {
                (true, true) => outlook.holding += 1,
                (true, false) => {
                    outlook.at_risk += 1;
                    outlook.at_risk_weight += factor;
                }
                // Already below the line today. Not *at risk* - already gone,
                // and counted by `cooling` on every other screen. Saying it
                // twice under a second name would double the bad news.
                (false, _) => outlook.cold += 1,
            }
        }

        outlook.curve = instants.iter().map(|(ahead, _)| *ahead).zip(still_held).collect();
        outlook
    }

    /// The due queue, ordered by what each card is worth **on exam day**.
    ///
    /// The queue is otherwise ordered by what is due, which is the scheduler's
    /// opinion and a good one. It is not the same question as *what is the best
    /// use of the twenty minutes I have*, and for somebody with a date and a
    /// syllabus those two answers separate sharply: a card in a Core concept
    /// that will be cold by the exam is worth several in a Rare one that will
    /// still be warm without any help.
    ///
    /// The score is a product of three things the core already knows, and no
    /// weights were tuned to get it:
    ///
    /// 1. **How heavily the exam tests this**, from the syllabus - `Weight`
    ///    already spreads Core to Rare across a factor of eight.
    /// 2. **What reviewing it buys by exam day**: retrievability then if it is
    ///    reviewed now, less retrievability then if it is not. A card that will
    ///    be fine either way scores zero, which is correct and is the part a
    ///    due-date ordering cannot express.
    /// 3. **How much it unlocks**, from the graph, so a prerequisite outranks a
    ///    leaf worth the same on its own.
    ///
    /// With no exam date it returns the queue untouched. There is no such thing
    /// as exam value without an exam, and inventing a horizon - "assume ninety
    /// days" - would silently reorder the queue of somebody who never asked for
    /// one.
    pub fn worth_doing(&self, now: Now) -> Vec<DueCard> {
        let mut queue = self.due_cards(now);
        let Some(sits_on) = self.projections.companion.exam_date() else {
            return queue;
        };
        if now.instant().days_until(sits_on) <= 0.0 {
            return queue;
        }

        let scope = self.scope();
        let params = self.scheduling();
        let knowledge = self.knowledge();

        let mut scored: Vec<(f64, DueCard)> = queue
            .drain(..)
            .map(|card| {
                let weight =
                    scope.get(&card.concept).map_or(Weight::Rare.factor(), |w| w.factor());

                // What it is worth is the difference the review makes *at the
                // exam*, not now. A new card has no memory state to project
                // from, so it is scored on the whole of what it would establish.
                let gain = match knowledge.card(&card.card).and_then(|state| state.memory) {
                    Some(memory) => {
                        let elapsed = knowledge
                            .card(&card.card)
                            .and_then(|state| state.last_review)
                            .map_or(0.0, |last| last.days_until(sits_on))
                            .max(0.0);
                        let without = params.retrievability(elapsed, memory.stability);
                        // Grade::Good is the honest assumption: it is what the
                        // scheduler itself treats as the ordinary outcome, and
                        // scoring on Easy would rank every card by how well it
                        // might go rather than by how much it is worth.
                        let good = card.schedule[2].memory;
                        let with = params
                            .retrievability(now.instant().days_until(sits_on), good.stability);
                        (with - without).max(0.0)
                    }
                    None => 1.0 - card.recall,
                };

                let unlocks = self
                    .graph
                    .downstream(&card.concept)
                    .into_iter()
                    .filter(|onward| scope.contains_key(onward))
                    .count();

                (weight * gain * (1.0 + unlocks as f64), card)
            })
            .collect();

        // Descending by score, then by card id. The id is the tie-break rather
        // than the queue's original order because a total, value-independent
        // key is what keeps two surfaces agreeing (I-9) when two cards score
        // identically - which they do constantly, since a great many cards are
        // worth exactly nothing by exam day.
        scored.sort_by(|a, b| b.0.total_cmp(&a.0).then_with(|| a.1.card.cmp(&b.1.card)));
        scored.into_iter().map(|(_, card)| card).collect()
    }

    /// What just arrived, and what it means for *this* reader.
    ///
    /// The butler's half of the share sheet. [`Shot`] took the app furniture
    /// off the screenshot and [`Sort`] said what shape the text is; this is the
    /// part that could only be answered by something that knows the person -
    /// which concept they just handed it, whether they have ever studied it,
    /// whether it stands on something they never learned.
    ///
    /// **It writes nothing.** Reading a screenshot is not saving one. The op is
    /// written when the person presses the button, the same as every other
    /// capture path, and this exists so that the button is not a shot in the
    /// dark (rule 4 of `AGENTS.md`, and the reason `CaptureSheet` shows what a
    /// page touches before it commits).
    pub fn arrival(&self, shot: &Shot, now: Now) -> Arrival {
        let lexicon = self.lexicon();
        let text = shot.text();
        let knowledge = self.knowledge();

        let mut arrival = Arrival {
            sort: Sort::of(&text),
            words: text.split_whitespace().count(),
            furniture: shot.furniture().len(),
            suggestions: lexicon
                .near_misses(&text)
                .into_iter()
                .map(|near| Alias {
                    said: near.said,
                    title: lexicon.title(&near.concept),
                    concept: near.concept,
                    why: near.why,
                })
                .collect(),
            ..Arrival::default()
        };

        // Strongest by total matched words, not by count: one three-word name
        // is better evidence of what a page is about than three glancing
        // one-word hits, and a long question mentions its subject once and its
        // furniture repeatedly.
        //
        // A tie goes to whichever was **named first**, because a page tends to
        // say what it is about before it says anything else - a heading, a
        // stem, a first sentence. The id breaks a remaining tie only so that
        // two surfaces reading one screenshot cannot disagree (I-9); it is a
        // determinism device and not an opinion, and reaching it means the two
        // concepts were named equally often at the same character.
        let mut weight: BTreeMap<ConceptId, (usize, usize)> = BTreeMap::new();
        for mention in lexicon.scan(&text) {
            let seen = weight.entry(mention.concept).or_insert((0, mention.start));
            seen.0 += mention.words;
            seen.1 = seen.1.min(mention.start);
        }
        let named = |concept: ConceptId| Named { title: lexicon.title(&concept), concept };
        arrival.touched = weight.keys().cloned().map(named).collect();
        arrival.about = weight
            .iter()
            .max_by(|a, b| {
                a.1 .0.cmp(&b.1 .0).then_with(|| b.1 .1.cmp(&a.1 .1)).then_with(|| b.0.cmp(a.0))
            })
            .map(|(concept, _)| named(concept.clone()));

        let Some(concept) = arrival.about.as_ref().map(|about| about.concept.clone()) else {
            return arrival;
        };

        // `None` rather than `false` when no exam has been chosen. "Not in
        // what you are preparing for" is a false statement to somebody who is
        // not yet preparing for anything, and it is the sort of false
        // statement that reads as the app being broken.
        let scope = self.scope();
        arrival.in_scope = (!scope.is_empty()).then(|| scope.contains_key(&concept));
        arrival.missing = self.missing_under(&concept, now).into_iter().map(named).collect();

        let temperature = knowledge.temperature(&concept, now);
        arrival.temperature = Some(temperature);
        // A recall probability for something never studied is 0.0, and 0.0
        // shown to a reader says "you have forgotten this". They have not; they
        // have never met it. The absence is the honest value.
        arrival.recall =
            (temperature != Temperature::Unlit).then(|| knowledge.recall(&concept, now));

        arrival
    }

    // ---- what speaks of what (ADR-0090) ------------------------------------

    /// The concepts a stretch of text speaks of, strongest first, at most
    /// [`SPOKEN_OF`].
    ///
    /// What a save is filed against. Strongest by total matched words, then by
    /// which was named first, then by id - the same order [`Session::arrival`]
    /// picks a screenshot's subject by, so a page and a photograph of it are
    /// filed the same way. Exact names only: a near miss is a suggestion for
    /// the bundle and never a match (ADR-0031).
    ///
    /// **Capped, and on purpose.** A long article names dozens of things in
    /// passing, and filing it against every one of them would light a
    /// constellation from a single save - a map that says you have met forty
    /// ideas because you kept one page is a map that lies.
    pub fn spoken_of(&self, text: &str) -> Vec<ConceptId> {
        let mut weight: BTreeMap<ConceptId, (usize, usize)> = BTreeMap::new();
        for mention in self.lexicon.scan(text) {
            let seen = weight.entry(mention.concept).or_insert((0, mention.start));
            seen.0 += mention.words;
            seen.1 = seen.1.min(mention.start);
        }
        let mut ranked: Vec<(ConceptId, (usize, usize))> = weight.into_iter().collect();
        ranked.sort_by(|a, b| {
            b.1 .0.cmp(&a.1 .0).then_with(|| a.1 .1.cmp(&b.1 .1)).then_with(|| a.0.cmp(&b.0))
        });
        ranked.into_iter().take(SPOKEN_OF).map(|(concept, _)| concept).collect()
    }

    /// Everything the reader kept or wrote that speaks of `concept`.
    ///
    /// Saves are what was filed against it when they were kept; notes are read
    /// **now**, against today's names, because a note's text is in the log and
    /// can be read again - so a note written before a bundle named the concept
    /// is found the day the bundle arrives, and nothing had to be written to
    /// make that true.
    pub fn sources_of(&self, concept: &ConceptId) -> Sources {
        let saved = self.library().about(concept).into_iter().cloned().collect();
        let mut notes: Vec<NoteSource> = self
            .notes()
            .pages()
            .into_iter()
            .filter(|page| self.names_in_note(page).contains(concept))
            .map(|page| NoteSource {
                note: page.note.clone(),
                title: page.title.clone(),
                opening: page.opening(NOTE_OPENING),
                edited: page.edited,
            })
            .collect();
        notes.sort_by(|a, b| b.edited.cmp(&a.edited).then_with(|| a.note.cmp(&b.note)));
        Sources { saved, notes }
    }

    /// How many saves and notes speak of each concept any of them speaks of.
    ///
    /// One pass for the whole map, so the Atlas can mark every place that has
    /// something of the reader's behind it without asking once per place.
    pub fn source_counts(&self) -> BTreeMap<ConceptId, SourceCount> {
        let mut counts: BTreeMap<ConceptId, SourceCount> = BTreeMap::new();
        for (concept, n) in self.library().about_counts() {
            counts.entry(concept.clone()).or_default().saved = n;
        }
        for page in self.notes().pages() {
            for concept in self.names_in_note(page) {
                counts.entry(concept).or_default().notes += 1;
            }
        }
        counts
    }

    /// The concepts one note names, in id order - its title and its text.
    pub fn concepts_in_note(&self, note: &crate::ids::NoteId) -> Vec<ConceptId> {
        self.notes().page(note).map(|page| self.names_in_note(page)).unwrap_or_default()
    }

    /// Read once per note and remembered until the note's words or the
    /// lexicon change (ADR-0160): scanning every note against every phrase
    /// was a fifth of a refresh on a year of notes, and the map, the
    /// go-ahead list and *back when it matters* all ask.
    fn names_in_note(&self, page: &Page) -> Vec<ConceptId> {
        let fingerprint = crate::memo::print(&[
            &page.fingerprint().to_le_bytes(),
            &self.lexicon_rev.to_le_bytes(),
        ]);
        self.named.get(page.note.clone(), fingerprint, || {
            let mut text = page.title.clone().unwrap_or_default();
            text.push('\n');
            text.push_str(&page.plain());
            let mut named = self.lexicon.concepts_in(&text);
            named.sort();
            named.dedup();
            named
        })
    }

    /// The concepts this reader named for themselves, oldest first.
    pub fn yours(&self) -> Vec<(ConceptId, crate::projection::Declared)> {
        let mut all: Vec<(ConceptId, crate::projection::Declared)> = self
            .projections
            .yours
            .all()
            .map(|(concept, declared)| (concept.clone(), declared.clone()))
            .collect();
        all.sort_by(|a, b| a.1.since.cmp(&b.1.since).then_with(|| a.0.cmp(&b.0)));
        all
    }

    /// Whether this is a concept anything here knows: shipped or declared.
    pub fn knows(&self, concept: &ConceptId) -> bool {
        self.graph.contains(concept)
    }

    // ---- finding things again ----------------------------------------------

    /// Search everything the reader has saved, written or marked.
    ///
    /// The index ranks; this is the part that makes it *this* product's search.
    /// Every result comes back knowing **which concepts the text names and how
    /// warm each of them is for this reader** - so a row can say "you are
    /// forgetting this" beside a note from March, and a search box can be
    /// sorted by what is going cold rather than only by what is relevant.
    ///
    /// That annotation is the whole reason this lives on `Session` rather than
    /// on [`Index`]: the index folds ops and knows nothing, the lexicon is
    /// content and not in the log, and the temperature needs a clock. Three
    /// things that must not be in one place, joined in the one place that has
    /// all three.
    ///
    /// `limit` is applied by the index, before annotation, because annotating a
    /// thousand hits to show ten is work nobody asked for.
    pub fn search(&self, query: &str, scope: Scope, limit: usize, now: Now) -> Vec<Found> {
        self.projections
            .index
            .look(query, scope, limit)
            .into_iter()
            .map(|hit| self.dress(hit, now))
            .collect()
    }

    /// The same search, ordered by what is going coldest rather than by what
    /// matches best.
    ///
    /// The query a library cannot answer and a second brain should: *of the
    /// things I have about ratios, which am I closest to losing?* Relevance
    /// still decides who is in the list - a cold note about something else is
    /// not an answer - and warmth decides the order within it.
    ///
    /// Rows naming no concept at all sort last. They are not cold; they are
    /// unmeasured, and putting them at the top would be the map claiming
    /// knowledge of something it has never seen.
    pub fn search_coldest(
        &self,
        query: &str,
        scope: Scope,
        limit: usize,
        now: Now,
    ) -> Vec<Found> {
        let mut found = self.search(query, scope, limit, now);
        found.sort_by(|left, right| {
            left.warmth()
                .total_cmp(&right.warmth())
                .then_with(|| right.score.total_cmp(&left.score))
                .then_with(|| left.at.cmp(&right.at))
        });
        found
    }

    /// A question answered from the reader's own notes and saved pages
    /// (ADR-0129): at most [`crate::ask::MOST_CITED`] of them, each with the
    /// passage that holds the answer, best first. **No model**: the index
    /// finds, and an answer is the reader's own words with where they came
    /// from. Empty when nothing kept says it - never filled in.
    pub fn ask(&self, question: &str, now: Now) -> Vec<Cited> {
        let terms = crate::ask::terms(question);
        if terms.is_empty() {
            return Vec::new();
        }
        let mut cited: Vec<Cited> = Vec::new();
        for found in self.search(&terms.join(" "), Scope::everything(), 40, now) {
            if found.how == Match::Near {
                continue;
            }
            let owner = match &found.at {
                Where::Capture(capture)
                | Where::Page(capture)
                | Where::Highlight(capture, _) => Owner::Capture(capture.clone()),
                Where::Note(note) | Where::Block(note, _) => Owner::Note(note.clone()),
            };
            if cited.iter().any(|c| c.owner == owner) {
                continue;
            }
            let passage = if found.excerpt.trim().is_empty() {
                self.owner_text(&owner)
                    .split_whitespace()
                    .take(40)
                    .collect::<Vec<_>>()
                    .join(" ")
            } else {
                found.excerpt.clone()
            };
            cited.push(Cited { title: self.owner_title(&owner), owner, passage });
            if cited.len() == crate::ask::MOST_CITED {
                break;
            }
        }
        cited
    }

    /// What else the reader has that is about the same thing as `of`: their
    /// notes and their saved pages, each with why, most related first.
    ///
    /// **Asked of the index, not of a model** (ADR-0115's search, and
    /// `search.rs`'s reasons): the subject's own most distinctive words are
    /// the query, so a note about base rates finds the page that explained
    /// them - and the reason said is the strongest one the core can prove: a
    /// concept both name, else a `#tag` both carry, else the words both use.
    /// Nothing is stored; it is asked again whenever it is drawn.
    pub fn related(&self, of: &Owner, limit: usize) -> Vec<Related> {
        let subject = self.owner_text(of);
        if subject.trim().is_empty() || limit == 0 {
            return Vec::new();
        }
        let index = &self.projections.index;
        let words = index.distinctive(&subject, RELATED_WORDS);
        if words.is_empty() {
            return Vec::new();
        }

        // Every hit, gathered by what holds it: a note's blocks are the note,
        // a page's words and its highlights are the page.
        let mut held: BTreeMap<Owner, (f64, BTreeSet<String>)> = BTreeMap::new();
        for hit in index.look(&words.join(" "), Scope::everything(), RELATED_HITS) {
            let owner = match hit.at {
                Where::Capture(capture)
                | Where::Page(capture)
                | Where::Highlight(capture, _) => Owner::Capture(capture),
                Where::Note(note) | Where::Block(note, _) => Owner::Note(note),
            };
            if &owner == of {
                continue;
            }
            let entry = held.entry(owner).or_insert_with(|| (0.0, BTreeSet::new()));
            entry.0 += hit.score;
            entry.1.extend(hit.matched);
        }
        let mut ranked: Vec<(Owner, f64, BTreeSet<String>)> =
            held.into_iter().map(|(owner, (score, matched))| (owner, score, matched)).collect();
        ranked.sort_by(|(a, x, _), (b, y, _)| y.total_cmp(x).then_with(|| a.cmp(b)));

        let lexicon = self.lexicon();
        let named: BTreeSet<ConceptId> = lexicon.concepts_in(&subject).into_iter().collect();
        let tagged: BTreeSet<String> = self.owner_tags(of);
        ranked
            .into_iter()
            .filter(|(owner, _, _)| !self.owner_text(owner).trim().is_empty())
            .take(limit)
            .map(|(owner, score, matched)| {
                let text = self.owner_text(&owner);
                let both: Vec<String> = lexicon
                    .concepts_in(&text)
                    .into_iter()
                    .filter(|concept| named.contains(concept))
                    .map(|concept| lexicon.title(&concept))
                    .take(2)
                    .collect();
                let tags: Vec<String> =
                    self.owner_tags(&owner).intersection(&tagged).take(2).cloned().collect();
                let why = if !both.is_empty() {
                    format!("Both about {}", both.join(" and "))
                } else if !tags.is_empty() {
                    let tags: Vec<String> = tags.iter().map(|tag| format!("#{tag}")).collect();
                    format!("Both tagged {}", tags.join(" and "))
                } else {
                    let words: Vec<&str> = matched.iter().map(String::as_str).take(3).collect();
                    format!("Both mention {}", words.join(", "))
                };
                Related { title: self.owner_title(&owner), owner, why, score }
            })
            .collect()
    }

    /// Everything a note or a saved page says, plain.
    fn owner_text(&self, owner: &Owner) -> String {
        match owner {
            Owner::Note(note) => {
                self.projections.notes.page(note).map_or_else(String::new, |page| {
                    format!("{} {}", page.title.clone().unwrap_or_default(), page.plain())
                })
            }
            Owner::Capture(capture) => {
                self.library().item(capture).map_or_else(String::new, |item| {
                    format!("{} {}", item.title, item.page.clone().unwrap_or_default())
                })
            }
        }
    }

    /// What to call it: its title, or a note's opening words.
    fn owner_title(&self, owner: &Owner) -> String {
        match owner {
            Owner::Note(note) => self
                .projections
                .notes
                .page(note)
                .and_then(|page| page.title.clone().or_else(|| page.opening(48)))
                .unwrap_or_default(),
            Owner::Capture(capture) => {
                self.library().item(capture).map(|item| item.title.clone()).unwrap_or_default()
            }
        }
    }

    /// A note's `#tags`, folded; a saved page has none.
    fn owner_tags(&self, owner: &Owner) -> BTreeSet<String> {
        match owner {
            Owner::Note(note) => self
                .projections
                .notes
                .page(note)
                .map(|page| page.tags().into_iter().map(|tag| tag.to_lowercase()).collect())
                .unwrap_or_default(),
            Owner::Capture(_) => BTreeSet::new(),
        }
    }

    /// Puts a title, an excerpt and the reader's own temperatures on a hit.
    fn dress(&self, hit: Ranked, now: Now) -> Found {
        let library = self.library();
        let notes = &self.projections.notes;

        let (title, text) = match &hit.at {
            Where::Capture(capture) => (
                library.item(capture).map(|item| item.title.clone()).unwrap_or_default(),
                String::new(),
            ),
            Where::Page(capture) => (
                library.item(capture).map(|item| item.title.clone()).unwrap_or_default(),
                library.item(capture).and_then(|item| item.page.clone()).unwrap_or_default(),
            ),
            Where::Note(note) => (
                notes.page(note).and_then(|page| page.title.clone()).unwrap_or_default(),
                notes.page(note).map(Page::plain).unwrap_or_default(),
            ),
            Where::Block(note, block) => (
                notes
                    .page(note)
                    .and_then(|page| page.title.clone())
                    .or_else(|| notes.page(note).and_then(|page| page.opening(48)))
                    .unwrap_or_default(),
                notes
                    .page(note)
                    .and_then(|page| page.block(block))
                    .map(|held| held.text.clone())
                    .unwrap_or_default(),
            ),
            Where::Highlight(capture, highlight) => (
                library.item(capture).map(|item| item.title.clone()).unwrap_or_default(),
                library
                    .highlight(highlight)
                    .map(|mark| mark.anchor.exact.clone())
                    .unwrap_or_default(),
            ),
        };

        // A title match has no excerpt - it would repeat the title underneath
        // itself. A match in a page's words (ADR-0115) is shown where it is.
        let excerpt = if text.is_empty() {
            String::new()
        } else {
            crate::search::excerpt(&text, &hit.matched, EXCERPT)
        };

        let knowledge = self.knowledge();
        let named: Vec<(ConceptId, Temperature)> = self
            .lexicon()
            .concepts_in(&format!("{title} {text}"))
            .into_iter()
            .map(|concept| {
                let temperature = knowledge.temperature(&concept, now);
                (concept, temperature)
            })
            .collect();

        Found { at: hit.at, score: hit.score, how: hit.how, title, excerpt, names: named }
    }
}

/// How many characters of a result's own text to show under it.
///
/// Two lines on a phone. Long enough that the matched word has context around
/// it, short enough that a row stays a row.
const EXCERPT: usize = 128;

/// Something the reader has: one of their notes, or one of their saved pages.
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Owner {
    /// A note.
    Note(NoteId),
    /// A saved page.
    Capture(CaptureId),
}

/// One thing an answer cites (ADR-0129).
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Cited {
    /// The note or saved page it came from - always one that exists.
    pub owner: Owner,
    /// What it is called.
    pub title: String,
    /// The passage that holds the answer, in the reader's own words.
    pub passage: String,
}

/// One answer to [`Session::related`].
#[derive(Clone, PartialEq, Debug)]
pub struct Related {
    /// Which note or page.
    pub owner: Owner,
    /// What to call it.
    pub title: String,
    /// Why it is related, in a sentence the log proves.
    pub why: String,
    /// How strongly, for ordering.
    pub score: f64,
}

/// How many of a subject's own words are asked with, and how many hits are
/// gathered before they are grouped by what holds them.
const RELATED_WORDS: usize = 12;
const RELATED_HITS: usize = 80;

/// One search result, with everything a row needs on it.
#[derive(Clone, PartialEq, Debug)]
pub struct Found {
    /// Where it is.
    pub at: Where,
    /// How well it matched.
    pub score: f64,
    /// Whether the match was the reader's own word or a guess at it.
    pub how: Match,
    /// What to call it.
    pub title: String,
    /// A passage around the matched word. Empty for a match on a title, which
    /// the row already shows.
    pub excerpt: String,
    /// The concepts this text names, and how warm each is for this reader.
    ///
    /// The thing a library index cannot say. Empty is a real answer and a
    /// common one: most of what somebody saves is not on the syllabus.
    pub names: Vec<(ConceptId, Temperature)>,
}

impl Found {
    /// How warm this result is, as a number, for ordering.
    ///
    /// The **coldest** concept it names, because a passage is at risk as soon
    /// as any part of it is. A result naming nothing scores warmest, so it
    /// sorts last in a coldest-first list rather than pretending to be at risk.
    pub fn warmth(&self) -> f64 {
        self.names
            .iter()
            .map(|(_, temperature)| match temperature {
                Temperature::Unlit => 0.0,
                Temperature::Cooling => 1.0,
                Temperature::Seen => 2.0,
                Temperature::Encoded => 3.0,
                Temperature::Mastered => 4.0,
            })
            .fold(f64::MAX, f64::min)
    }

    /// Whether anything here is going cold.
    ///
    /// What a surface reads to decide whether the row gets a mark on it. Only
    /// `Cooling` counts: `Unlit` means never studied, which is a different
    /// thing and must not be drawn as forgetting.
    pub fn is_cooling(&self) -> bool {
        self.names.iter().any(|(_, temperature)| *temperature == Temperature::Cooling)
    }
}

/// A concept and what this user's syllabus calls it.
///
/// Every surface that lists concepts needs both halves, and looking the title
/// up separately is how one surface ends up showing an id.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Named {
    /// The concept.
    pub concept: ConceptId,
    /// Its name, from the lexicon.
    pub title: String,
}

/// A phrase that nearly named a concept: a candidate alias for the bundle.
///
/// [`crate::lexicon::NearMiss`] with the title attached, because the whole
/// value of a near miss is being able to show both spellings side by side and
/// let a person judge (ADR-0031). One without the title cannot be shown.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Alias {
    /// What the text actually said.
    pub said: String,
    /// The concept it nearly named.
    pub concept: ConceptId,
    /// What the syllabus calls that concept.
    pub title: String,
    /// Which rule nearly fired.
    pub why: Why,
}

/// Everything the reader kept or wrote that speaks of one concept (ADR-0090).
#[derive(Clone, Default, PartialEq, Debug)]
pub struct Sources {
    /// Saves filed against the concept, newest first.
    pub saved: Vec<crate::projection::Item>,
    /// Notes whose title or text names it, most recently edited first.
    pub notes: Vec<NoteSource>,
}

/// One note that speaks of a concept.
#[derive(Clone, PartialEq, Debug)]
pub struct NoteSource {
    /// Which note.
    pub note: crate::ids::NoteId,
    /// Its title, if it has one.
    pub title: Option<String>,
    /// Its first words, for a row with no title.
    pub opening: Option<String>,
    /// When it last changed.
    pub edited: crate::time::Timestamp,
}

/// How much of the reader's own material stands behind one concept.
#[derive(Clone, Copy, Default, PartialEq, Eq, Debug)]
pub struct SourceCount {
    /// Saves filed against it.
    pub saved: usize,
    /// Notes that name it.
    pub notes: usize,
}

/// What a captured screenshot or photograph is, for this reader.
///
/// Facts only, and every one of them traceable to something already in the log:
/// the concepts are the lexicon's, the temperature and the recall are the
/// knowledge projection's, the missing prerequisites are the graph's. Nothing
/// here is inferred by a model and nothing here is written down.
#[derive(Clone, Default, PartialEq, Debug)]
pub struct Arrival {
    /// Whether this is something to attempt or something to read.
    pub sort: Sort,
    /// How many words survived the furniture.
    pub words: usize,
    /// How many lines of app chrome were taken off. Shown so the person can
    /// see that something was removed and check that it should have been.
    pub furniture: usize,
    /// The concept this is most about, if any.
    pub about: Option<Named>,
    /// Every concept named, in id order.
    pub touched: Vec<Named>,
    /// How well [`Arrival::about`] is known.
    pub temperature: Option<Temperature>,
    /// Chance of recalling it right now. `None` when it has never been
    /// studied, because zero would read as forgetting rather than as never
    /// having met it.
    pub recall: Option<f64>,
    /// Whether it is in what the user is preparing for. `None` when no exam
    /// has been chosen, because then there is nothing for it to be outside of.
    pub in_scope: Option<bool>,
    /// What it stands on that has not been learned.
    pub missing: Vec<Named>,
    /// Phrases that nearly named something. Suggestions, never matches.
    pub suggestions: Vec<Alias>,
}

impl Arrival {
    /// The one line a surface leads with.
    ///
    /// Built here rather than on each surface so that a phone and a browser
    /// say the same sentence about the same screenshot (I-9). It is plain and
    /// factual; the styling is the surface's business.
    ///
    /// The order of the branches is the order of what a reader most needs to
    /// know, and the **missing foundation comes before everything else**. It is
    /// the one thing a person cannot work out by looking at the screenshot they
    /// just took, and it is the sentence this whole product exists to be able
    /// to say.
    pub fn note(&self) -> String {
        if self.words == 0 {
            return "Nothing readable in that.".to_string();
        }

        let Some(about) = self.about.as_ref() else {
            return match self.suggestions.first() {
                Some(near) => format!(
                    "Nothing matched. That says \u{201c}{}\u{201d}; the syllabus says \u{201c}{}\u{201d}.",
                    near.said, near.title
                ),
                None if self.sort == Sort::Slight => {
                    "Not enough text here to place it.".to_string()
                }
                None => "Nothing here matches your syllabus.".to_string(),
            };
        };

        let opening = match self.sort {
            Sort::Question => format!("A question on {}", about.title),
            Sort::Passage => format!("A passage on {}", about.title),
            Sort::Slight => about.title.clone(),
        };

        if let Some(under) = self.missing.first() {
            return format!("{opening}. You have not learned {} underneath it.", under.title);
        }
        if self.in_scope == Some(false) {
            return format!("{opening} — not in what you are preparing for.");
        }
        match self.temperature {
            Some(Temperature::Unlit) => format!("{opening}, which you have not started."),
            Some(Temperature::Cooling) => format!("{opening}, which is slipping."),
            Some(Temperature::Mastered) => format!("{opening}. You know this one."),
            _ => format!("{opening}."),
        }
    }

    /// Whether anything at all was read off the image.
    pub fn is_empty(&self) -> bool {
        self.words == 0
    }
}

/// Where the line between *held* and *lost* is drawn.
///
/// 0.9 is the scheduler's own `desired_retention`: it is the probability every
/// interval in the system is chosen to land on, so a concept below it is one
/// the scheduler would already consider overdue. Picking a different number
/// here would give the exam screen an opinion about retention that the rest of
/// the app does not share.
const HOLDING: f64 = 0.9;

/// What the exam looks like from here, assuming no further study.
///
/// A floor, never a forecast - see [`Session::outlook`]. Every field is what
/// the forgetting curve says about what is already in there.
#[derive(Clone, Default, PartialEq, Debug)]
pub struct Outlook {
    /// When the exam is, if one has been named. Everything else is zero
    /// without it - not because the numbers are unavailable, but because
    /// "cold by the exam" is meaningless with no exam.
    pub day: Option<crate::time::Timestamp>,
    /// Days from now until then. Never negative.
    pub days_left: f64,
    /// In-scope concepts held now that will still be held on the day.
    pub holding: usize,
    /// **Held now, cold by then.** The number worth acting on: hours already
    /// paid for that are about to be lost.
    pub at_risk: usize,
    /// Already below the line today.
    pub cold: usize,
    /// In scope with nothing answered yet: never started, or only seen - a
    /// page saved about it, its Workings read. Nothing the curve can speak for.
    pub untouched: usize,
    /// Exam weight of everything at risk, so a surface can say whether what is
    /// slipping is the part that matters.
    pub at_risk_weight: f64,
    /// Weighted retrievability across the whole scope on the day.
    pub weight_holding: f64,
    /// What that is out of.
    pub weight_total: f64,
    /// The fade line: what would still be held at evenly spaced dates from now
    /// to the day, as `(days from now, concepts held)`.
    ///
    /// The first point is everything held now and the last is
    /// [`Outlook::holding`], so the line says in one picture what the two
    /// numbers say apart. Never rises - there is no study in it to make it
    /// rise. Empty without a date ahead.
    pub curve: Vec<(f64, usize)>,
}

impl Outlook {
    /// Weighted fraction of the exam still held on the day, 0 to 1.
    ///
    /// Weighted rather than counted, because an exam does not test its topics
    /// equally and a percentage that pretends it does is the wrong number in
    /// the most reassuring direction.
    pub fn covered(&self) -> f64 {
        if self.weight_total <= 0.0 {
            return 0.0;
        }
        self.weight_holding / self.weight_total
    }

    /// Whether there is an exam to be ready for at all.
    pub fn has_date(&self) -> bool {
        self.day.is_some()
    }
}

/// The companion's whole answer: one observation, and a plan for the time.
///
/// `said` is the observation already in words, at the user's chosen tone. It is
/// pre-rendered here rather than left to a surface for the reason in
/// `companion.rs`: a notice is a claim about the user's data, and three
/// surfaces must not be free to disagree about what that data says.
///
/// A model can rewrite `said` to sound like someone. Nothing waits on it - if
/// that call never happens, or the free tier is spent, this sentence is what
/// ships, and it is a real sentence.
#[derive(Clone, PartialEq, Debug)]
pub struct CheckIn {
    /// The one thing worth saying, if anything is.
    pub notice: Option<Notice>,
    /// That observation in words, at the chosen tone.
    pub said: Option<String>,
    /// What to do with the time available, best first.
    pub plan: Vec<Suggestion>,
    /// The voice this was written in.
    pub tone: Tone,
    /// How this person appears to study, right now.
    ///
    /// Derived, never stored, and it changes the moment the behaviour does. It
    /// shapes what gets offered and which tone the setup screen leads with -
    /// never what is true, and never which notice fires.
    pub archetype: Archetype,
}

/// Where a reader stands with the app, as one value.
///
/// Not persisted and never an op: it is a reading of behaviour that must change
/// the moment the behaviour does. Storing it would freeze a label onto somebody
/// who has since stopped deserving it.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Standing {
    /// How well the app can claim to know this person.
    pub rapport: Rapport,
    /// Days they actually did something. Never days since install.
    pub active_days: usize,
    /// The shape of how they study.
    pub archetype: Archetype,
}

/// What to do right now.
#[derive(Clone, PartialEq, Debug)]
pub struct Agenda {
    /// Cards due, worst recall first.
    pub due: Vec<CardId>,
    /// Roughly how long clearing them takes.
    pub review_minutes: u32,
    /// Concepts measurably slipping.
    pub slipping: Vec<ConceptId>,
    /// The next few things worth learning, skipping anything blocked.
    pub next_to_learn: Vec<ConceptId>,
    /// How much is saved and unread.
    pub inbox: usize,
    /// How long the backlog would take.
    pub inbox_minutes: u32,
    /// The one feature worth volunteering, if any.
    pub offer: Option<Feature>,
    /// Which followed path leads today, and why. See [`Session::mix`].
    pub mix: Option<Mix>,
    /// Why new concepts wait today, if they do. See [`Session::pacing`].
    pub pacing: Option<Pacing>,
    /// How many cards into a sitting this reader stays sharp, once known.
    pub sitting: Option<u32>,
}

impl Agenda {
    /// Whether there is anything at all to do.
    pub fn is_quiet(&self) -> bool {
        self.due.is_empty()
            && self.slipping.is_empty()
            && self.inbox == 0
            && self.next_to_learn.is_empty()
    }

    /// Whether the reader is genuinely ahead and owed a day off.
    ///
    /// Deliberately **not** [`is_quiet`](Self::is_quiet), and the difference is
    /// the whole point. `is_quiet` also requires that there is nothing left to
    /// learn, which is true only for somebody who has finished an entire
    /// syllabus - so it is nearly never true and cannot drive a screen.
    ///
    /// Being at rest means the *maintenance* is clear: nothing due, nothing
    /// slipping, nothing unread. There is always more to learn, and having
    /// more to learn is not a reason to deny somebody the day they earned.
    /// A product that treats an empty queue as a failure of engagement is one
    /// that cannot be believed later when it says something is urgent.
    pub fn is_at_rest(&self) -> bool {
        self.due.is_empty() && self.slipping.is_empty() && self.inbox == 0
    }
}

/// A place, as a sentence says it.
fn place_word(place: crate::op::Place) -> &'static str {
    use crate::op::Place;
    match place {
        Place::Today => "Today",
        Place::Path => "the Path",
        Place::Map => "the Map",
        Place::You => "your settings",
        Place::Review => "reviews",
        Place::Library => "the Library",
        Place::Notes => "your notes",
        Place::Roadmaps => "the roadmap list",
        Place::Concept => "concept pages",
        Place::Note => "notes",
    }
}

/// How near an exam must be before its date decides which path leads.
///
/// Four months. Further out than that a date is a plan rather than a pressure,
/// and letting it lead would hand the whole mix to whichever exam somebody
/// happened to date first.
const LEAD_HORIZON_DAYS: i64 = 120;

/// How much nearer one date must be than the next before it leads alone.
///
/// Two weeks. Two exams a few days apart are one crunch, not a ranking, and a
/// mix that picked between them on a three-day difference would be claiming
/// precision the reader's own plans do not have.
const CLEARLY_NEARER_DAYS: i64 = 14;

/// Days untouched before a followed path counts as waiting.
///
/// Four. Long enough that an ordinary weekend is not neglect; short enough
/// that a path somebody has quietly stopped opening is named inside a week.
const WAITING_DAYS: i64 = 4;

/// How recently another path must have been worked for the waiting one to be
/// named. Without it, a reader away from the app entirely would be told one
/// path waited - which is the companion's absence notice, not a mix.
const RECENT_DAYS: i64 = 2;

/// How many concepts must stand on the next one before the headline leads with
/// it (ADR-0058).
///
/// Five — the same threshold every surface uses before it says "opens N" on a
/// row, so the headline and the rows below it never disagree about what counts
/// as a gateway. Below it, most concepts in a syllabus open two or three
/// things, and a headline that named one of those would be a list item in the
/// display face.
pub const GATEWAY_OPENS: usize = 5;

/// What a home screen leads with. See [`Session::lead`].
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Headline {
    /// Which of the sentences it is.
    pub kind: HeadlineKind,
    /// The sentence, already worded.
    pub said: String,
    /// The concept the sentence names, when it names one.
    ///
    /// **So a surface can avoid saying it twice without reading the words.**
    /// Today draws the headline and a list of what to learn next, and on a
    /// reader's first morning both led with the same concept: the gateway
    /// sentence said *"Integers next: 38 concepts stand on it"* (now "other
    /// topics build on it", ADR-0176) and the first
    /// row under it said *"Integers - opens 38"*. Which concept a sentence is
    /// about is the core's to say, for the same reason [`HeadlineKind`] is: the
    /// alternative is a screen parsing prose it did not write.
    pub about: Option<ConceptId>,
}

/// Which kind of sentence [`Session::lead`] chose.
///
/// **Only so a surface can say the queue's size exactly once** — on the
/// headline when the headline is the queue, on the review button otherwise —
/// without learning which by parsing the words.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum HeadlineKind {
    /// Nothing has happened yet.
    Empty,
    /// Nothing is due, nothing is slipping, nothing is waiting.
    Rest,
    /// Something known is starting to fade, named.
    Slipping,
    /// The next concept, which many others stand on.
    Next,
    /// How many cards are due.
    Queue,
    /// Nothing due; something saved and unread.
    Inbox,
}

impl HeadlineKind {
    /// The word a surface reads.
    pub fn word(self) -> &'static str {
        match self {
            HeadlineKind::Empty => "empty",
            HeadlineKind::Rest => "rest",
            HeadlineKind::Slipping => "slipping",
            HeadlineKind::Next => "next",
            HeadlineKind::Queue => "queue",
            HeadlineKind::Inbox => "inbox",
        }
    }
}

/// How many more cards due before one path leads on the queue alone.
const MORE_DUE: usize = 5;

/// Segments in the fade line. Eight is smooth at the size it is drawn and
/// costs eight extra recall calls per held concept.
const CURVE_STEPS: u32 = 8;

/// Where the reader stands on one followed path.
#[derive(Clone, PartialEq, Debug)]
pub struct PathStanding {
    /// Which path.
    pub exam: ExamId,
    /// What a reader calls it.
    pub name: String,
    /// How many concepts it tests.
    pub total: usize,
    /// How many of those have been touched at all.
    pub lit: usize,
    /// How many are mastered.
    pub held: usize,
    /// Cards due now in concepts it tests.
    pub due: usize,
    /// When anything in it was last reviewed.
    pub last_touched: Option<crate::time::Timestamp>,
    /// The exam date named for it, if any.
    pub goal: Option<crate::time::Timestamp>,
}

/// Which followed path leads today, and the sentence that says why.
#[derive(Clone, PartialEq, Debug)]
pub struct Mix {
    /// The path whose concepts come first today.
    pub lead: ExamId,
    /// Why, as data - for a test or a surface that wants more than the words.
    pub reason: MixReason,
    /// Why, in words. Written here so every surface says it the same way (I-9).
    pub said: String,
}

/// The three reasons a path may lead.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum MixReason {
    /// Its exam is this many days away, clearly nearer than any other.
    Dated {
        /// Days until it.
        days: i64,
    },
    /// Untouched this many days while another path was worked.
    Waiting {
        /// Days since anything in it was reviewed.
        days: i64,
    },
    /// Clearly more of it due.
    MoreDue {
        /// Cards due in it.
        due: usize,
    },
}

/// Why new concepts wait today.
#[derive(Clone, PartialEq, Debug)]
pub struct Pacing {
    /// New concepts taken in over the last seven days.
    pub took_in: u32,
    /// This reader's own weekly intake, past which recall pays for it.
    pub limit: u32,
    /// The sentence a surface shows.
    pub said: String,
}

/// Why a card keeps being failed.
#[derive(Clone, PartialEq, Debug)]
pub struct Diagnosis {
    /// The card.
    pub card: CardId,
    /// What it tests.
    pub concept: ConceptId,
    /// How many times it has been failed.
    pub lapses: u32,
    /// Prerequisites not warm enough to build on.
    pub missing_prerequisites: Vec<ConceptId>,
    /// What to do about it.
    pub verdict: Verdict,
}

/// What a repeated failure actually means.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Verdict {
    /// Something underneath is missing. Go there instead - repeating this card
    /// will not work, and telling someone to try harder at something they are
    /// not ready for is how people quit.
    MissingFoundation,
    /// The foundation is solid; it just has not stuck yet. Keep going.
    NeedsRepetition,
    /// Not actually struggling.
    NotStruggling,
}

impl Verdict {
    /// The verdict as a word, for a [`Brief`].
    ///
    /// Named rather than derived through `Debug`, which is a rendering for
    /// programmers and is free to change. This string crosses to a model and
    /// may end up inside a cached prompt prefix, so it is a decision and not an
    /// accident.
    pub const fn word(self) -> &'static str {
        match self {
            Verdict::MissingFoundation => "missing_foundation",
            Verdict::NeedsRepetition => "needs_repetition",
            Verdict::NotStruggling => "not_struggling",
        }
    }
}

/// Everything one concept's sheet shows.
#[derive(Clone, PartialEq, Debug)]
pub struct ConceptSheet {
    /// The concept this is about.
    pub concept: ConceptId,
    /// How well it is known now.
    pub temperature: Temperature,
    /// The chance of recalling it at this instant, 0.0 to 1.0.
    ///
    /// `None` when no card here has ever been answered - there is nothing to
    /// have forgotten, and reporting full recall for something never met would
    /// put a 100% on a screen about a concept the reader has not seen.
    pub recall: Option<f64>,
    /// Days since the last answer about it. `None` if never tested.
    pub days_since_seen: Option<i64>,
    /// How many concepts it opens up.
    pub unlocks: usize,
    /// Cards testing it.
    pub cards: usize,
    /// How many of those are due now.
    pub due: usize,
    /// What it is built on, each with its own temperature. Order is the
    /// graph's, which is stable, so the rows do not reshuffle between opens.
    pub built_on: Vec<(ConceptId, Temperature)>,
    /// The subset of `built_on` not warm enough to build on.
    pub missing: Vec<ConceptId>,
    /// Which exams test it, and how heavily.
    pub examined_by: Vec<(ExamId, Weight)>,
    /// The worst verdict any card here has earned, if any card has.
    pub verdict: Option<Verdict>,
}

/// How far through.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Progress {
    /// Concepts the chosen exams cover.
    pub in_scope: usize,
    /// Fraction mastered, 0.0 to 1.0. Cooling does not count.
    pub mastered: f64,
    /// Concepts engaged with at all.
    pub touched: usize,
    /// Concepts currently slipping.
    pub cooling: usize,
}

/// Roughly how long one review takes, in seconds.
const SECONDS_PER_CARD: u32 = 30;

fn minutes_for_cards(count: usize) -> u32 {
    if count == 0 {
        return 0;
    }
    (count as u32 * SECONDS_PER_CARD).div_ceil(60).max(1)
}

/// Every op in the log, in the order projections fold them (ADR-0067).
///
/// Position order is arrival order. A log recorded on one device with a clock
/// that never went backwards is already sorted, and sorting it costs a single
/// pass.
fn in_fold_order(log: &MemoryLog) -> Vec<&Op> {
    let mut ops: Vec<&Op> = log.iter().collect();
    ops.sort_unstable_by(|a, b| a.fold_key().cmp(&b.fold_key()));
    ops
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fsrs::Grade;
    use crate::ids::{CaptureId, OpId};
    use crate::ingest::{Line, Scan};
    use crate::op::{CaptureKind, EdgeKind, OpKind, TouchDepth, TouchSource};
    use crate::syllabus::{Syllabus, SyllabusNode};
    use crate::time::Timestamp;

    const DAY: i64 = 86_400_000;

    fn c(name: &str) -> ConceptId {
        ConceptId::new(name)
    }

    fn now(day: i64) -> Now {
        Now::at(Timestamp::from_millis(day * DAY))
    }

    fn graph() -> ConceptGraph {
        let mut builder = ConceptGraph::builder();
        builder.edge(c("fractions"), EdgeKind::Requires, c("ratio")).edge(
            c("ratio"),
            EdgeKind::Requires,
            c("speed"),
        );
        builder.build().expect("acyclic")
    }

    fn syllabus() -> SyllabusSet {
        SyllabusSet::new().with(
            Syllabus::new(ExamId::new("gmat"))
                .with(SyllabusNode::new(c("fractions"), Weight::Core))
                .with(SyllabusNode::new(c("ratio"), Weight::Core))
                .with(SyllabusNode::new(c("speed"), Weight::Common)),
        )
    }

    struct Fixture {
        session: Session,
        next: u64,
    }

    impl Fixture {
        fn new() -> Self {
            Self {
                session: Session::new()
                    .with_graph(graph())
                    .with_syllabus(syllabus())
                    .studying(vec![ExamId::new("gmat")]),
                next: 0,
            }
        }

        fn on(mut self, day: i64, kind: OpKind) -> Self {
            self.next += 1;
            self.session
                .record(PendingOp::new(
                    OpId::new(format!("op-{}", self.next)),
                    Timestamp::from_millis(day * DAY),
                    kind,
                ))
                .expect("records");
            self
        }
    }

    fn card(id: &str, concept: &str) -> OpKind {
        OpKind::CardCreated {
            card: CardId::new(id),
            concept: c(concept),
            source: None,
            prompt: "q".into(),
            answer: "a".into(),
        }
    }

    fn review(id: &str, grade: Grade) -> OpKind {
        OpKind::CardReviewed {
            card: CardId::new(id),
            grade,
            took_ms: 5_000,
            revealed_ms: None,
            via: None,
        }
    }

    // ---- Several paths (ADR-0055) and the mix (ADR-0056) -------------------

    fn two_paths() -> Fixture {
        Fixture {
            session: Session::new()
                .with_graph(graph())
                .with_syllabus(
                    SyllabusSet::new()
                        .with(
                            Syllabus::new(ExamId::new("gmat"))
                                .named("GMAT Focus")
                                .with(SyllabusNode::new(c("fractions"), Weight::Core))
                                .with(SyllabusNode::new(c("ratio"), Weight::Core))
                                .with(SyllabusNode::new(c("speed"), Weight::Common)),
                        )
                        .with(
                            Syllabus::new(ExamId::new("gre"))
                                .named("GRE Quant")
                                .with(SyllabusNode::new(c("percentages"), Weight::Common)),
                        ),
                )
                .studying(vec![ExamId::new("gmat"), ExamId::new("gre")]),
            next: 0,
        }
    }

    fn goal(exam: &str, day: i64) -> OpKind {
        OpKind::GoalSet { exam: ExamId::new(exam), target: Timestamp::from_millis(day * DAY) }
    }

    #[test]
    fn one_path_has_no_mix_because_there_is_nothing_to_choose_between() {
        let session = Fixture::new().on(0, goal("gmat", 30)).session;
        assert_eq!(session.mix(now(0)), None);
    }

    #[test]
    fn the_path_with_the_near_exam_leads_and_says_why_in_its_own_name() {
        let session = two_paths().on(0, goal("gre", 38)).session;
        let mix = session.mix(now(0)).expect("a clear-cut date");

        assert_eq!(mix.lead, ExamId::new("gre"));
        assert_eq!(mix.reason, MixReason::Dated { days: 38 });
        assert_eq!(
            mix.said,
            "Mostly GRE Quant today: its exam is 38 days out, and GMAT Focus has no date."
        );
    }

    #[test]
    fn two_dates_close_together_decide_nothing() {
        // Thirty and thirty-five days are one crunch, not a ranking - and with
        // nothing waiting and nothing due either, the honest answer is silence.
        let session = two_paths().on(0, goal("gmat", 30)).on(0, goal("gre", 35)).session;
        assert_eq!(session.mix(now(0)), None);
    }

    #[test]
    fn a_date_months_away_is_a_plan_and_does_not_lead() {
        let session = two_paths().on(0, goal("gre", 300)).session;
        assert_eq!(session.mix(now(0)), None);
    }

    #[test]
    fn a_path_left_waiting_leads_once_another_was_worked() {
        let session = two_paths()
            .on(0, card("g1", "fractions"))
            .on(0, card("r1", "percentages"))
            .on(3, review("r1", Grade::Good))
            .on(10, review("g1", Grade::Good))
            .session;
        let mix = session.mix(now(10)).expect("GRE waited a week");

        assert_eq!(mix.lead, ExamId::new("gre"));
        assert_eq!(mix.reason, MixReason::Waiting { days: 7 });
        assert_eq!(
            mix.said,
            "Mostly GRE Quant today: it has waited 7 days while you worked on GMAT Focus."
        );
    }

    #[test]
    fn the_plain_plan_has_no_lead_path_and_switching_back_restores_it() {
        // The same clear-cut date as above, which leads when adapting is on.
        assert!(two_paths().session.may_adapt(), "on until the reader says otherwise");

        let plain = two_paths()
            .on(0, goal("gre", 38))
            .on(0, OpKind::AdaptingAllowed { granted: false })
            .session;
        assert!(!plain.may_adapt());
        assert_eq!(plain.mix(now(0)), None, "the plain plan names no lead path");
        assert_eq!(plain.agenda(now(0)).mix, None);
        assert_eq!(plain.sitting(), None, "and sizes no runs");

        let back = two_paths()
            .on(0, goal("gre", 38))
            .on(0, OpKind::AdaptingAllowed { granted: false })
            .on(0, OpKind::AdaptingAllowed { granted: true })
            .session;
        assert_eq!(back.mix(now(0)).map(|mix| mix.lead), Some(ExamId::new("gre")));
    }

    #[test]
    fn a_reader_away_from_everything_is_not_told_one_path_waited() {
        // Both untouched for a week: that is an absence, and the companion has
        // its own notice for it. The mix only names neglect *relative* to work.
        let session = two_paths()
            .on(0, card("g1", "fractions"))
            .on(0, card("r1", "percentages"))
            .on(1, review("r1", Grade::Good))
            .on(1, review("g1", Grade::Good))
            .session;
        assert_eq!(session.mix(now(9)), None);
    }

    #[test]
    fn next_puts_the_lead_paths_concepts_first_without_reshuffling_the_rest() {
        let plain = two_paths().session;
        let led = two_paths().on(0, goal("gre", 38)).session;

        // Without a lead, the roadmap's own order: Core fractions first.
        assert_eq!(plain.agenda(now(0)).next_to_learn.first(), Some(&c("fractions")));
        // With GRE leading, its concept comes first and fractions still follows.
        let next = led.agenda(now(0)).next_to_learn;
        assert_eq!(next, vec![c("percentages"), c("fractions")]);
    }

    #[test]
    fn each_followed_path_reports_its_own_standing() {
        let session = two_paths()
            .on(0, card("g1", "fractions"))
            .on(1, review("g1", Grade::Good))
            .on(1, goal("gre", 40))
            .session;
        let paths = session.paths(now(2));

        assert_eq!(paths.len(), 2);
        let gmat = &paths[0];
        assert_eq!((gmat.exam.as_str(), gmat.name.as_str()), ("gmat", "GMAT Focus"));
        assert_eq!((gmat.total, gmat.lit), (3, 1));
        assert_eq!(gmat.last_touched, Some(Timestamp::from_millis(DAY)));
        assert_eq!(gmat.goal, None);

        let gre = &paths[1];
        assert_eq!((gre.total, gre.lit, gre.held), (1, 0, 0));
        assert_eq!(gre.last_touched, None);
        assert_eq!(gre.goal, Some(Timestamp::from_millis(40 * DAY)));
    }

    #[test]
    fn a_followed_path_whose_content_has_not_arrived_has_no_row() {
        let session =
            Fixture::new().session.studying(vec![ExamId::new("gmat"), ExamId::new("rust")]);
        let paths = session.paths(now(0));
        assert_eq!(paths.iter().map(|p| p.exam.as_str()).collect::<Vec<_>>(), vec!["gmat"]);
    }

    #[test]
    fn pacing_and_sitting_are_silent_until_the_calibration_has_evidence() {
        let session = Fixture::new()
            .on(0, card("f1", "fractions"))
            .on(0, review("f1", Grade::Good))
            .session;
        assert_eq!(session.pacing(now(1)), None);
        assert_eq!(session.sitting(), None);
        assert_eq!(session.agenda(now(1)).pacing, None);
    }

    #[test]
    fn the_fade_line_runs_from_everything_held_now_to_what_is_left_on_the_day() {
        let session = Fixture::new()
            .on(0, goal("gmat", 60))
            .on(0, card("f1", "fractions"))
            .on(0, card("r1", "ratio"))
            .on(0, review("f1", Grade::Good))
            .on(1, review("f1", Grade::Easy))
            .on(1, review("r1", Grade::Good))
            .session;
        let outlook = session.outlook(now(2));
        let curve = &outlook.curve;

        assert_eq!(curve.len(), CURVE_STEPS as usize + 1);
        assert_eq!(curve[0], (0.0, outlook.holding + outlook.at_risk));
        assert_eq!(curve.last().map(|p| p.1), Some(outlook.holding));
        assert!((curve.last().expect("points").0 - outlook.days_left).abs() < 1e-9);
        assert!(
            curve.windows(2).all(|pair| pair[1].1 <= pair[0].1),
            "with no study in it, the line can only fall: {curve:?}"
        );
    }

    #[test]
    fn there_is_no_fade_line_without_a_date_ahead() {
        let none = Fixture::new().session.outlook(now(0));
        assert!(none.curve.is_empty());
        let passed = Fixture::new().on(0, goal("gmat", 5)).session.outlook(now(9));
        assert!(passed.curve.is_empty(), "a line towards a date behind you is not a line");
    }

    // ---- What Today leads with (ADR-0058) ---------------------------------

    /// One concept five others stand on, all of them in scope.
    fn gateway() -> Fixture {
        let leaves = ["a", "b", "c", "d", "e"];
        let mut builder = ConceptGraph::builder();
        for leaf in leaves {
            builder.edge(c("base"), EdgeKind::Requires, c(leaf));
        }
        let mut exam =
            Syllabus::new(ExamId::new("gmat")).with(SyllabusNode::new(c("base"), Weight::Core));
        for leaf in leaves {
            exam = exam.with(SyllabusNode::new(c(leaf), Weight::Core));
        }
        Fixture {
            session: Session::new()
                .with_graph(builder.build().expect("acyclic"))
                .with_syllabus(SyllabusSet::new().with(exam))
                .studying(vec![ExamId::new("gmat")]),
            next: 0,
        }
    }

    #[test]
    fn a_concept_many_others_stand_on_leads_when_nothing_is_slipping() {
        // A first question on the base is due and nothing has been answered,
        // so nothing can be fading — see the queue test below for why a
        // missed card would not do.
        use crate::deck::{CardDeck, DeckCard};
        let mut deck = CardDeck::new();
        deck.insert(
            CardId::new("k-base"),
            DeckCard { concept: c("base"), prompt: "q".into(), answer: "a".into() },
        );
        let session = gateway().session.with_deck(deck);
        assert!(!session.agenda(now(0)).due.is_empty(), "a first question is due");
        let lead = session.lead(now(0));
        assert_eq!(lead.kind, HeadlineKind::Next, "{}", lead.said);
        assert!(lead.said.ends_with(" next: 5 other topics build on it."), "{}", lead.said);
    }

    #[test]
    fn a_headline_that_names_a_concept_says_which_one() {
        // **So the screen under it does not say the same thing twice.** Today
        // draws the headline and then what to learn next, and on a reader's
        // first morning both led with the gateway concept - "Integers next: 38
        // concepts stand on it" with "Integers, opens 38" directly beneath.
        // The surface cannot drop the duplicate without knowing which concept
        // the sentence is about, and reading the words is not knowing.
        use crate::deck::{CardDeck, DeckCard};
        let mut deck = CardDeck::new();
        deck.insert(
            CardId::new("k-base"),
            DeckCard { concept: c("base"), prompt: "q".into(), answer: "a".into() },
        );
        let session = gateway().session.with_deck(deck);
        let lead = session.lead(now(0));
        assert_eq!(lead.kind, HeadlineKind::Next);
        assert_eq!(lead.about, Some(c("base")), "the gateway names its concept");
        assert!(lead.said.starts_with(&session.lexicon.title(&c("base"))), "{}", lead.said);
    }

    #[test]
    fn a_headline_that_names_nothing_says_so() {
        // The other half, and the one that rots quietly: a queue headline that
        // claimed a concept would delete a real row from `Next` on every
        // ordinary day of the product's life.
        let session = Session::new();
        let lead = session.lead(now(0));
        assert_eq!(lead.about, None, "{}", lead.said);
    }

    #[test]
    fn with_no_gateway_and_nothing_slipping_the_lead_is_the_queue() {
        // **Only new questions can be due without something fading.** A card
        // that has been answered is due precisely because its recall has
        // fallen, so the slipping headline outranks it — which is the rule
        // working, not a gap. The plain queue is what a reader sees when the
        // bundled deck offers first questions, nothing is known yet, and the
        // next concept opens too little to lead with: Fractions opens two.
        use crate::deck::{CardDeck, DeckCard};
        let mut deck = CardDeck::new();
        deck.insert(
            CardId::new("k-fractions"),
            DeckCard { concept: c("fractions"), prompt: "q".into(), answer: "a".into() },
        );
        let session = Session::new()
            .with_graph(graph())
            .with_syllabus(syllabus())
            .studying(vec![ExamId::new("gmat")])
            .with_deck(deck);
        assert!(!session.agenda(now(0)).due.is_empty(), "a first question is due");
        let lead = session.lead(now(0));
        assert_eq!(lead.kind, HeadlineKind::Queue, "{}", lead.said);
        assert_eq!(lead.said, "1 card due.");
    }

    #[test]
    fn something_slipping_is_named_and_leads_over_everything_else() {
        let session = Fixture::new()
            .on(0, card("f1", "fractions"))
            .on(0, review("f1", Grade::Good))
            .on(1, review("f1", Grade::Good))
            .session;
        let later = now(400);
        assert!(!session.agenda(later).slipping.is_empty(), "fractions has had time to fade");
        let lead = session.lead(later);
        assert_eq!(lead.kind, HeadlineKind::Slipping, "{}", lead.said);
        assert!(lead.said.ends_with(" is starting to fade."), "{}", lead.said);
    }

    // ---- Reading a screenshot --------------------------------------------

    fn lexicon() -> Lexicon {
        let mut lexicon = Lexicon::new();
        lexicon.insert(c("fractions"), "Fractions");
        lexicon.insert(c("ratio"), "Ratio");
        lexicon.insert(c("speed"), "Speed");
        lexicon
    }

    /// A screenshot on a 10-unit grid: a status bar, then lines of body text.
    fn shot(body: &[&str]) -> Shot {
        let mut lines = vec![
            Line::new("9:41", 0.0, 0.0, 30.0, 8.0),
            Line::new("87%", 285.0, 0.0, 320.0, 8.0),
        ];
        for (index, text) in body.iter().enumerate() {
            let top = (index as f32 + 8.0) * 10.0;
            lines.push(Line::new(*text, 0.0, top, 300.0, top + 8.0));
        }
        Shot::read(Scan::new(lines))
    }

    #[test]
    fn a_screenshot_is_read_as_a_question_with_the_phone_taken_off_it() {
        let session = Fixture::new().session.with_lexicon(lexicon());
        let read = session.arrival(
            &shot(&[
                "A car covers a fixed distance and the",
                "speed is increased by a fifth. By what",
                "fraction does the time taken fall?",
            ]),
            now(0),
        );

        assert_eq!(read.sort, Sort::Question);
        assert_eq!(read.furniture, 2, "the clock and the battery");
        assert_eq!(read.words, 22, "the clock and the battery are not words of the question");
        assert!(read.touched.iter().any(|named| named.concept == c("speed")));
    }

    #[test]
    fn the_note_leads_with_the_foundation_that_was_never_learned() {
        // The sentence the whole product exists to be able to say, arriving in
        // a new place: the reader photographed a question about fractions, and
        // the thing to tell them is not about fractions.
        let session = Fixture::new().session.with_lexicon(lexicon());
        let read = session.arrival(
            &shot(&[
                "Express the ratio in its simplest form and",
                "then give the answer as a decimal, correct",
                "to two places.",
            ]),
            now(0),
        );

        assert_eq!(read.about.as_ref().map(|about| about.concept.clone()), Some(c("ratio")));
        assert_eq!(
            read.missing.first().map(|under| under.title.clone()),
            Some("Fractions".into())
        );
        assert_eq!(
            read.note(),
            "A passage on Ratio. You have not learned Fractions underneath it."
        );
    }

    #[test]
    fn the_brief_names_a_foundation_only_the_syllabus_knows_about() {
        // The fix that fell out of building the butler. `ratio` requires
        // `fractions` as a *curated* edge - it shipped with the content and the
        // log has never seen it - and a reader who has never drawn their own
        // map has no other kind. Reading only the projection meant the rails
        // sent a model no foundation at all for almost everybody, and the one
        // sentence the rails exist to enable is the one about the foundation.
        let session = Fixture::new().session;
        assert!(
            session.log().iter().next().is_none(),
            "no link op: the edge exists only in the curated graph"
        );

        assert_eq!(session.brief(Some(&c("ratio")), now(0)).missing, vec![c("fractions")]);
    }

    #[test]
    fn a_concept_never_studied_is_reported_with_no_recall_number() {
        // Zero would read as "you have forgotten this". They have not met it.
        let session = Fixture::new().session.with_lexicon(lexicon());
        let read =
            session.arrival(&shot(&["Speed, distance and time are related by one"]), now(0));

        assert_eq!(read.temperature, Some(Temperature::Unlit));
        assert_eq!(read.recall, None);
    }

    #[test]
    fn something_already_known_is_said_to_be_known() {
        // Fractions, because it is the root of the fixture graph and so has no
        // prerequisite that could out-rank the good news.
        let fixture = Fixture::new()
            .on(1, card("f1", "fractions"))
            .on(1, review("f1", Grade::Good))
            .on(3, review("f1", Grade::Good))
            .on(8, review("f1", Grade::Good));
        let session = fixture.session.with_lexicon(lexicon());

        let read = session.arrival(
            &shot(&[
                "Fractions are compared by putting them over a",
                "common denominator before you add or subtract",
                "them at all.",
            ]),
            now(9),
        );

        assert_eq!(read.temperature, Some(Temperature::Mastered));
        assert!(read.recall.is_some_and(|chance| chance > 0.5));
        assert_eq!(read.note(), "A passage on Fractions. You know this one.");
    }

    #[test]
    fn a_screenshot_of_nothing_on_the_syllabus_says_so() {
        let session = Fixture::new().session.with_lexicon(lexicon());
        let read = session.arrival(
            &shot(&[
                "Dinner tonight is at eight, and they have",
                "asked us to bring the wine.",
            ]),
            now(0),
        );

        assert!(read.about.is_none());
        assert_eq!(read.note(), "Nothing here matches your syllabus.");
    }

    #[test]
    fn a_near_miss_is_offered_as_a_spelling_and_never_as_a_match() {
        // ADR-0031, reaching a reader for the first time. The concept does not
        // light; the difference in wording is shown so a person can judge it.
        let mut lex = lexicon();
        lex.insert(c("factorisation"), "Factorisation");
        let session = Fixture::new().session.with_lexicon(lex);

        let read = session.arrival(
            &shot(&[
                "Write 84 as a product using prime",
                "factorization, then compare the two.",
            ]),
            now(0),
        );

        assert!(read.about.is_none(), "an American spelling is not a match");
        let offered = read.suggestions.first().expect("a suggestion");
        assert_eq!(offered.said, "factorization");
        assert_eq!(offered.title, "Factorisation");
        assert_eq!(
            read.note(),
            "Nothing matched. That says \u{201c}factorization\u{201d}; the syllabus says \u{201c}Factorisation\u{201d}."
        );
    }

    #[test]
    fn the_longest_name_matched_decides_what_it_is_about() {
        // Two glancing one-word hits do not outweigh one three-word name.
        let mut lex = lexicon();
        lex.insert(c("hcf"), "Highest common factor");
        let session = Fixture::new().session.with_lexicon(lex);

        let read = session.arrival(
            &shot(&[
                "Find the highest common factor of the two",
                "numbers, then give the ratio in its simplest",
                "form and state the ratio the other way round.",
            ]),
            now(0),
        );

        assert_eq!(read.about.map(|about| about.concept), Some(c("hcf")));
    }

    #[test]
    fn reading_a_screenshot_writes_nothing() {
        // Rule 4 of AGENTS.md. Looking at what arrived is not saving it, and
        // the op is written by the button, not by the read.
        let session = Fixture::new().session.with_lexicon(lexicon());
        let before = session.op_count();
        session.arrival(&shot(&["Fractions, ratio and speed all at once here now"]), now(0));
        assert_eq!(session.op_count(), before);
    }

    #[test]
    fn two_reads_of_one_screenshot_agree() {
        let session = Fixture::new().session.with_lexicon(lexicon());
        let shot =
            shot(&["The ratio of the speeds is three to two,", "so the times are inverse."]);
        assert_eq!(session.arrival(&shot, now(0)), session.arrival(&shot, now(0)));
    }

    #[test]
    fn a_screenshot_with_no_text_left_on_it_is_empty_rather_than_wrong() {
        let session = Fixture::new().session.with_lexicon(lexicon());
        let read = session.arrival(&Shot::read(Scan::default()), now(0));

        assert!(read.is_empty());
        assert_eq!(read.note(), "Nothing readable in that.");
    }

    #[test]
    fn a_refit_needs_a_history_and_changes_nothing_without_one() {
        // Silence on a thin log, and no wasted replay. The population average
        // is the right answer until there is evidence against it.
        let mut session = Session::new();
        assert!(session.refit(Budget::default()).is_none());

        let (have, need) = session.fit_progress();
        assert_eq!(have, 0);
        assert!(need > 0, "a surface can say '0 of {need}' rather than shrugging");
    }

    #[test]
    fn a_refit_rebuilds_the_schedule_against_the_fitted_curve() {
        // Somebody who forgets faster than the population average: reviewed
        // every fortnight, failing most of the time. The fit should notice, and
        // the schedule they get afterwards should differ from the one they had.
        let mut ops = Fixture::new().on(0, card("card-1", "ratio"));

        let mut day = 0;
        for n in 0..260 {
            day += 14;
            // Fails twice as often as it passes at this spacing.
            let grade = if n % 3 == 0 { Grade::Good } else { Grade::Again };
            ops = ops.on(day, review("card-1", grade));
        }

        let mut session = ops.session;
        let before = session.scheduling();
        let observations = session.knowledge().observations();
        assert!(observations >= brain_core_minimum(), "{observations} observations");

        let fitted = session.refit(Budget::default()).expect("enough history to fit");
        let after = session.scheduling();

        assert_ne!(before.w[20], after.w[20], "the fitted curve is in place");
        assert_eq!(after.w[20], fitted.w20);
        assert!(fitted.loss <= fitted.baseline, "a fit is never worse than the default");

        // The point of the whole thing: the intervals this person gets are not
        // the intervals the population average would have given them.
        assert_ne!(before.days_until(10.0, 0.8), after.days_until(10.0, 0.8));

        // Refitting is iterative and it settles. Each rebuild changes the
        // stabilities, which changes the observations, which can move the curve
        // again - so the honest guarantee is convergence, not one-and-done.
        // Left unbounded this would be a loop with no stopping condition, and
        // the test is what says how few rounds "settles" actually means.
        let mut rounds = 1;
        while session.refit(Budget::default()).is_some() {
            rounds += 1;
            assert!(rounds < 10, "refitting should settle, not oscillate");
        }
    }

    #[test]
    fn a_refit_is_deterministic_across_two_sessions_of_the_same_log() {
        // I-9: two devices replaying the same log with the same budget must
        // land on the same curve, or they will disagree about what is due.
        let build = || {
            let mut ops = Fixture::new().on(0, card("card-1", "ratio"));
            let mut day = 0;
            for n in 0..260 {
                day += 9;
                let grade = if n % 4 == 0 { Grade::Again } else { Grade::Good };
                ops = ops.on(day, review("card-1", grade));
            }
            ops.session
        };

        let mut one = build();
        let mut two = build();

        let left = one.refit(Budget { steps: 96 });
        let right = two.refit(Budget { steps: 96 });

        assert_eq!(left, right);
        assert_eq!(one.scheduling().w[20], two.scheduling().w[20]);
    }

    fn brain_core_minimum() -> usize {
        crate::fsrs::FIT_MINIMUM
    }

    /// The cross-target parity fixture (invariant I-9).
    ///
    /// A fixed review history whose answer depends on `exp`, `ln` and `powf` -
    /// the three functions whose implementations differ between a native target
    /// and `wasm32-unknown-unknown`. Native pins the number here;
    /// `extension/test/smoke.cjs` drives the identical ops through the WASM
    /// build and compares. If the two ever disagree, the extension and the
    /// Flutter app disagree about a user's review queue, and nothing else in
    /// the suite would notice.
    ///
    /// **Keep the two in step.** Changing the chain here without changing
    /// smoke.cjs makes the parity check compare two different things and pass
    /// for the wrong reason.
    fn parity_chain() -> Fixture {
        Fixture::new()
            .on(0, card("card-p", "ratio"))
            .on(0, review("card-p", Grade::Good))
            .on(1, review("card-p", Grade::Hard))
            .on(4, review("card-p", Grade::Good))
            .on(12, review("card-p", Grade::Again))
            .on(13, review("card-p", Grade::Good))
    }

    fn touch(concept: &str, depth: TouchDepth) -> OpKind {
        OpKind::ConceptTouched {
            concept: c(concept),
            depth,
            via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
        }
    }

    /// An op ready to record, with a predictable id so a test can look for it.
    fn pending(n: u64, kind: OpKind) -> PendingOp {
        PendingOp::new(
            OpId::new(format!("op-{n}")),
            Timestamp::from_millis(n as i64 * DAY),
            kind,
        )
    }

    fn saved(n: u64) -> OpKind {
        OpKind::CaptureSaved {
            capture: CaptureId::new(format!("cap-{n}")),
            url: format!("https://example.test/{n}"),
            title: format!("Item {n}"),
            kind: CaptureKind::Article,
            content_hash: format!("hash-{n}"),
            words: 440,
            seconds: None,
        }
    }

    #[test]
    fn a_new_session_has_a_quiet_agenda() {
        let agenda = Session::new().agenda(now(0));
        assert!(agenda.is_quiet());
        assert_eq!(agenda.offer, None);
    }

    #[test]
    fn recording_updates_every_projection_at_once() {
        // The registry doing its job: one call, three projections moved.
        let fixture =
            Fixture::new().on(0, saved(1)).on(0, touch("fractions", TouchDepth::Encoded));

        assert_eq!(fixture.session.library().inbox().len(), 1);
        assert_eq!(fixture.session.knowledge().concepts().count(), 1);
        assert_eq!(fixture.session.readiness().inbox_size(), 1);
    }

    #[test]
    fn a_replayed_op_does_not_move_projections_twice() {
        let mut session = Session::new();
        let op = PendingOp::new(OpId::new("op-1"), Timestamp::from_millis(0), saved(1));

        session.record(op.clone()).expect("records");
        session.record(op).expect("records");

        assert_eq!(session.library().inbox().len(), 1);
        assert_eq!(session.log().len(), 1);
    }

    #[test]
    fn the_agenda_composes_every_part() {
        let fixture = Fixture::new()
            .on(0, saved(1))
            .on(0, saved(2))
            .on(0, card("card-1", "fractions"))
            .on(0, review("card-1", Grade::Again));

        let agenda = fixture.session.agenda(now(20));

        assert!(!agenda.is_quiet());
        assert_eq!(agenda.due, vec![CardId::new("card-1")]);
        assert_eq!(agenda.review_minutes, 1);
        assert_eq!(agenda.inbox, 2);
        assert_eq!(agenda.inbox_minutes, 4);
        assert_eq!(agenda.next_to_learn.first(), Some(&c("fractions")));
    }

    #[test]
    fn diagnosis_blames_the_missing_foundation_not_the_learner() {
        // ratio requires fractions. The card is on ratio; fractions is cold.
        let mut fixture = Fixture::new().on(0, card("card-1", "ratio"));
        for day in 0..3 {
            fixture = fixture.on(day, review("card-1", Grade::Again));
        }

        let diagnoses = fixture.session.diagnose(now(3));
        assert_eq!(diagnoses.len(), 1);

        let diagnosis = &diagnoses[0];
        assert_eq!(diagnosis.verdict, Verdict::MissingFoundation);
        assert_eq!(diagnosis.missing_prerequisites, vec![c("fractions")]);
        assert_eq!(diagnosis.lapses, 3);
    }

    #[test]
    fn a_warm_foundation_means_it_just_needs_repetition() {
        let mut fixture = Fixture::new()
            .on(0, touch("fractions", TouchDepth::Encoded))
            .on(0, card("card-1", "ratio"));
        for day in 0..3 {
            fixture = fixture.on(day, review("card-1", Grade::Again));
        }

        let diagnoses = fixture.session.diagnose(now(3));
        assert_eq!(diagnoses[0].verdict, Verdict::NeedsRepetition);
        assert!(diagnoses[0].missing_prerequisites.is_empty());
    }

    #[test]
    fn two_failures_are_not_yet_worth_diagnosing() {
        let mut fixture = Fixture::new().on(0, card("card-1", "ratio"));
        for day in 0..2 {
            fixture = fixture.on(day, review("card-1", Grade::Again));
        }
        assert!(fixture.session.diagnose(now(2)).is_empty());
    }

    #[test]
    fn forgetting_puts_the_worst_first() {
        let fixture = Fixture::new()
            .on(0, card("card-1", "fractions"))
            .on(0, review("card-1", Grade::Good))
            .on(1, review("card-1", Grade::Good))
            .on(0, card("card-2", "ratio"))
            .on(0, review("card-2", Grade::Easy))
            .on(1, review("card-2", Grade::Easy))
            .on(4, review("card-2", Grade::Easy));

        let forgetting = fixture.session.forgetting(now(4_000));
        assert!(!forgetting.is_empty());
        // Weaker memory first: the Good-graded card decays faster than the Easy one.
        assert_eq!(forgetting[0].0, c("fractions"));
        assert!(forgetting[0].1 <= forgetting[forgetting.len() - 1].1);
    }

    #[test]
    fn progress_does_not_count_what_is_slipping() {
        let fixture = Fixture::new()
            .on(0, card("card-1", "fractions"))
            .on(0, review("card-1", Grade::Good))
            .on(1, review("card-1", Grade::Good))
            .on(4, review("card-1", Grade::Good));

        let fresh = fixture.session.progress(now(4));
        assert_eq!(fresh.in_scope, 3);
        assert!(fresh.mastered > 0.0);

        let stale = fixture.session.progress(now(3_000));
        assert_eq!(stale.mastered, 0.0, "a cooling concept is not mastered");
        assert_eq!(stale.cooling, 1);
    }

    #[test]
    fn loading_a_stored_v1_log_migrates_and_replays_in_one_call() {
        // The whole point of tying migration to load: no caller can skip it.
        let stored = serde_json::json!([{
            "id": "op-1", "seq": 1, "at": 0,
            "kind": {
                "op": "capture_saved", "capture": "cap-1",
                "url": "https://example.test/1", "title": "Old article",
                "kind": "article", "content_hash": "hash-1"
            }
        }]);

        let mut session = Session::new();
        let count = session.load_stored(1, &stored).expect("migrates and loads");

        assert_eq!(count, 1);
        assert_eq!(session.library().inbox().len(), 1);
        // Unmeasured, because v1 never counted words - not invented.
        assert_eq!(session.library().inbox()[0].minutes(), None);
    }

    /// I-3, at the seam where it was actually being broken.
    ///
    /// Every other I-3 test drives one session from empty. The real system
    /// never does that: an MV3 worker is killed every thirty seconds and each
    /// wake builds a new `Session` and replays the store into it. For a while
    /// `load_stored` replayed into the projections only, so the log came back
    /// up empty, the next `record` handed out sequence 1 again, and a store
    /// keyed by sequence overwrote its own oldest op. Two hundred and fifty
    /// three tests passed throughout.
    #[test]
    fn a_reloaded_session_keeps_counting_where_the_stored_log_stopped() {
        let mut first = Session::new();
        for n in 1..=3 {
            first.record(pending(n, saved(n))).expect("records");
        }
        assert_eq!(first.head().get(), 3);

        let stored =
            serde_json::to_value(first.log().iter().collect::<Vec<_>>()).expect("encodes");

        let mut woken = Session::new();
        assert_eq!(woken.load_stored(crate::SCHEMA_VERSION, &stored).expect("loads"), 3);
        assert_eq!(woken.op_count(), 3, "the log came back, not just the projections");
        assert_eq!(woken.head().get(), 3);

        let next = woken.record(pending(4, saved(4))).expect("records");
        assert_eq!(next.seq.get(), 4, "a new op must never reuse a stored position");
    }

    #[test]
    fn replaying_the_same_stored_log_twice_changes_nothing() {
        // A retried wake, or a store read twice. Idempotence here is what keeps
        // a projection from double-counting a review it already folded in.
        let mut first = Session::new();
        for n in 1..=3 {
            first.record(pending(n, saved(n))).expect("records");
        }
        let stored =
            serde_json::to_value(first.log().iter().collect::<Vec<_>>()).expect("encodes");

        let mut woken = Session::new();
        assert_eq!(woken.load_stored(crate::SCHEMA_VERSION, &stored).expect("loads"), 3);
        assert_eq!(woken.load_stored(crate::SCHEMA_VERSION, &stored).expect("loads"), 0);
        assert_eq!(woken.op_count(), 3);
        assert_eq!(woken.library().inbox().len(), 3, "captures were not doubled");
    }

    /// The property that makes an export a backup rather than a file.
    ///
    /// Not "the ops came back" - that is `archive`'s own test. This is the one
    /// that matters to a person: everything the app *knew* about them came
    /// back. Projections are folds of the log (I-2), so if the log survives
    /// intact the answers must be identical, and asserting on the answers
    /// rather than the ops is what would catch a fold that quietly depends on
    /// something outside the log.
    #[test]
    fn exporting_and_importing_restores_every_answer_not_merely_every_op() {
        let original = Fixture::new()
            .on(0, card("card-1", "fractions"))
            .on(0, card("card-2", "ratios"))
            .on(1, review("card-1", Grade::Good))
            .on(3, review("card-1", Grade::Easy))
            .on(3, review("card-2", Grade::Again))
            .on(4, saved(1))
            .on(4, saved(2))
            .session;

        let archive = original.export(now(5));

        // Rebuilt the way a fresh install is: the graph and syllabus arrive
        // with the *build*, not with the backup. An archive carries what the
        // user did, and content is not something they did.
        let mut restored = Session::new()
            .with_graph(graph())
            .with_syllabus(syllabus())
            .studying(vec![ExamId::new("gmat")]);
        let outcome = restored.import(&archive).expect("imports");
        assert_eq!(outcome.added.len(), 7);
        assert_eq!(outcome.already_had, 0);
        assert_eq!(outcome.manifest.schema, crate::SCHEMA_VERSION);

        assert_eq!(restored.op_count(), original.op_count());
        assert_eq!(
            restored.due_cards(now(30)).len(),
            original.due_cards(now(30)).len(),
            "the review queue must be the one the user left behind"
        );
        assert_eq!(restored.progress(now(5)), original.progress(now(5)));
        assert_eq!(restored.library().inbox().len(), original.library().inbox().len());
        assert_eq!(
            restored.recall_on(&ConceptId::new("fractions"), now(30)),
            original.recall_on(&ConceptId::new("fractions"), now(30)),
            "forgetting must resume where it was, not restart"
        );
    }

    #[test]
    fn importing_the_same_archive_twice_adds_nothing_the_second_time() {
        let original = Fixture::new().on(0, saved(1)).on(0, saved(2)).session;
        let archive = original.export(now(1));

        let mut restored = Session::new();
        assert_eq!(restored.import(&archive).expect("first").added.len(), 2);

        let again = restored.import(&archive).expect("second");
        assert!(again.added.is_empty(), "nothing new");
        assert_eq!(again.already_had, 2);
        assert_eq!(restored.op_count(), 2);
        assert_eq!(restored.library().inbox().len(), 2, "captures were not doubled");
    }

    #[test]
    fn importing_into_a_used_session_merges_rather_than_replaces() {
        // Someone restores a laptop backup onto a phone that already has a
        // week of its own work on it. Losing either side would be a disaster,
        // and "which one wins" is the wrong question - both are true.
        let laptop = Fixture::new().on(0, saved(1)).on(0, saved(2)).session;
        let archive = laptop.export(now(1));

        // Recorded by hand rather than through `Fixture`, whose ids restart at
        // op-1 for every fixture. Real ids are ULIDs and never collide across
        // devices; a fixture that pretends otherwise would have this test
        // asserting that a merge silently drops half of one side.
        let mut phone = Session::new();
        phone.record(pending(90, saved(90))).expect("records");
        let outcome = phone.import(&archive).expect("imports");

        assert_eq!(outcome.added.len(), 2);
        assert_eq!(phone.op_count(), 3, "its own op plus both imported");
        assert_eq!(phone.library().inbox().len(), 3);
        assert_eq!(phone.head().get(), 3, "imported ops took fresh positions");
    }

    #[test]
    fn an_export_of_an_empty_session_is_a_valid_archive_of_nothing() {
        // Day one, before anything has happened. An export button that throws
        // on an empty log is an export button that fails exactly when a nervous
        // new user first presses it.
        let session = Session::new();
        let archive = session.export(now(0));

        let mut restored = Session::new();
        let outcome = restored.import(&archive).expect("reads an empty archive");
        assert!(outcome.added.is_empty());
        assert_eq!(outcome.manifest.ops, 0);
    }

    #[test]
    fn a_refused_archive_leaves_the_session_exactly_as_it_was() {
        let mut session = Fixture::new().on(0, saved(1)).session;
        let before = session.op_count();

        let theirs = serde_json::json!({"app": "notion", "format": 1, "schema": 1,
            "exported_at": 0, "ops": []});
        assert!(session.import(&theirs).is_err());

        assert_eq!(session.op_count(), before);
        assert_eq!(session.library().inbox().len(), 1);
    }

    #[test]
    fn two_ops_claiming_one_position_are_refused_rather_than_half_kept() {
        let mut session = Session::new();
        let corrupt = serde_json::json!([
            {"id": "op-a", "seq": 1, "at": 0, "kind": {"op": "session_started"}},
            {"id": "op-b", "seq": 1, "at": 1, "kind": {"op": "session_started"}}
        ]);

        let error = session.load_stored(crate::SCHEMA_VERSION, &corrupt).expect_err("refuses");
        assert!(error.to_string().contains("position 1"), "got {error}");
    }

    // ---- the order things happened (ADR-0067, I-50) -----------------------

    const HOUR: i64 = 3_600_000;

    /// Every projection, as text.
    ///
    /// No projection holds a log position, so two sessions holding the same
    /// ops have no honest reason to print differently - which makes this the
    /// literal form of I-50 rather than a sample of a few answers.
    fn fingerprint(session: &Session) -> String {
        format!("{:?}", session.projections)
    }

    /// One device's own log: its own ids, recorded at its own times.
    fn device(name: &str, ops: Vec<(i64, OpKind)>) -> Session {
        let mut session = Session::new();
        for (n, (hour, kind)) in ops.into_iter().enumerate() {
            session
                .record(PendingOp::new(
                    OpId::new(format!("{name}-{n}")),
                    Timestamp::from_millis(hour * HOUR),
                    kind,
                ))
                .expect("records");
        }
        session
    }

    fn ops_of(session: &Session) -> Vec<Op> {
        session.log().iter().cloned().collect()
    }

    /// Three devices that each touched the same card, capture and consent.
    ///
    /// Every "latest one wins" fold is in here - consent, triage, a reminder
    /// set, moved and cleared - and so is the review chain, where order changes
    /// the arithmetic rather than just the winner.
    fn three_devices() -> [Vec<Op>; 3] {
        let day = 24;
        let cap = || CaptureId::new("cap-1");
        let at = |hour: i64| Timestamp::from_millis(hour * HOUR);

        let laptop = device(
            "laptop",
            vec![
                (0, card("card-1", "ratio")),
                (day, review("card-1", Grade::Good)),
                (30, saved(1)),
                (31, OpKind::ReminderSet { capture: cap(), at: at(60) }),
                (40, OpKind::WatchingAllowed { granted: true }),
                (9 * day, review("card-1", Grade::Good)),
            ],
        );
        let phone = device(
            "phone",
            vec![
                (
                    35,
                    OpKind::CaptureTriaged {
                        capture: cap(),
                        state: crate::op::TriageState::Later,
                    },
                ),
                (45, OpKind::WatchingAllowed { granted: false }),
                (50, OpKind::ReminderSet { capture: cap(), at: at(80) }),
                (4 * day, review("card-1", Grade::Again)),
            ],
        );
        let tablet = device(
            "tablet",
            vec![
                (55, OpKind::ReminderCleared { capture: cap() }),
                (
                    70,
                    OpKind::CaptureTriaged {
                        capture: cap(),
                        state: crate::op::TriageState::Archived,
                    },
                ),
                (6 * day, review("card-1", Grade::Hard)),
            ],
        );

        [ops_of(&laptop), ops_of(&phone), ops_of(&tablet)]
    }

    #[test]
    fn a_late_grant_does_not_overturn_a_newer_revocation_on_either_device() {
        // The case ADR-0067 was written from. Each device takes the other's
        // log. Before the fix the phone ended up allowing what the reader had
        // just withdrawn, and the extension did not.
        let mut extension =
            device("ext", vec![(13, OpKind::WatchingAllowed { granted: true })]);
        let mut phone = device("phone", vec![(15, OpKind::WatchingAllowed { granted: false })]);

        let from_extension = ops_of(&extension);
        let from_phone = ops_of(&phone);
        phone.merge(from_extension).expect("merges");
        extension.merge(from_phone).expect("merges");

        assert!(!phone.companion().may_watch(), "the 3pm revocation stands on the phone");
        assert!(!extension.companion().may_watch(), "and on the extension");
        assert_eq!(fingerprint(&phone), fingerprint(&extension));
    }

    #[test]
    fn sessions_holding_the_same_ops_agree_whatever_order_they_arrived_in() {
        // I-50. Every order of merging three devices, and one session fed a
        // single op at a time newest first, which is the worst order there is.
        let logs = three_devices();
        let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]];

        let mut prints = Vec::new();
        for order in orders {
            let mut session = Session::new();
            for index in order {
                session.merge(logs[index].clone()).expect("merges");
            }
            prints.push(fingerprint(&session));
        }

        let mut newest_first: Vec<Op> = logs.iter().flatten().cloned().collect();
        newest_first.sort_by(|a, b| b.fold_key().cmp(&a.fold_key()));
        let mut trickle = Session::new();
        for op in newest_first {
            trickle.merge(vec![op]).expect("merges");
        }
        prints.push(fingerprint(&trickle));

        assert!(
            prints.windows(2).all(|pair| pair[0] == pair[1]),
            "every arrival order must reach the same projections"
        );
        assert_eq!(trickle.op_count(), 13);
        assert!(!trickle.companion().may_watch(), "the newest word on consent was no");
    }

    #[test]
    fn the_orders_in_that_test_really_do_arrive_out_of_order() {
        // A convergence test whose fixture happened to arrive in time order
        // would pass with the bug still in. Folding one of its sessions the old
        // way, by position, has to give a different answer.
        let logs = three_devices();
        let mut session = Session::new();
        for index in [2, 1, 0] {
            session.merge(logs[index].clone()).expect("merges");
        }

        let by_position = Projections::rebuild(session.log().iter());
        assert_ne!(format!("{by_position:?}"), fingerprint(&session));
    }

    #[test]
    fn a_log_recorded_in_time_order_folds_exactly_as_it_did_before() {
        // ADR-0067's promise to every log that exists today: a log whose clock
        // never went backwards folds by time exactly as it folded by position.
        let mut in_time: Vec<Op> = three_devices().into_iter().flatten().collect();
        in_time.sort_by(|a, b| a.fold_key().cmp(&b.fold_key()));

        let mut session = Session::new();
        for op in in_time {
            session.record(PendingOp::new(op.id, op.at, op.kind)).expect("records");
        }

        let by_position = Projections::rebuild(session.log().iter());
        assert_eq!(format!("{by_position:?}"), fingerprint(&session));
    }

    #[test]
    fn a_session_reloaded_after_an_out_of_order_merge_gives_the_same_answers() {
        // The store keeps positions, which are arrival order. A worker woken the
        // next morning has to fold that store the way the merge did.
        let logs = three_devices();
        let mut phone = Session::new();
        for index in [2, 1, 0] {
            phone.merge(logs[index].clone()).expect("merges");
        }

        let stored =
            serde_json::to_value(phone.log().iter().collect::<Vec<_>>()).expect("encodes");
        let mut woken = Session::new();
        woken.load_stored(crate::SCHEMA_VERSION, &stored).expect("loads");

        assert_eq!(fingerprint(&woken), fingerprint(&phone));
        assert_eq!(woken.head(), phone.head(), "and it keeps counting where the store stopped");
    }

    #[test]
    fn a_card_created_and_answered_in_one_instant_keeps_its_answer_through_a_refold() {
        // What `review_ops` writes for a curated card: its creation and its first
        // review at one instant, as `x~new` and `x`. Ordered by id alone the
        // review folded first, for a card that did not exist yet, and the
        // reader's answer was dropped on the first refold or cold load.
        let mut session = Session::new();
        let at = Timestamp::from_millis(10 * DAY);
        session
            .record(PendingOp::new(OpId::new("op-1~new"), at, card("card-1", "ratio")))
            .expect("records");
        session
            .record(PendingOp::new(OpId::new("op-1"), at, review("card-1", Grade::Good)))
            .expect("records");

        // Something older from another device, so everything refolds.
        let late = device("phone", vec![(24, saved(1))]);
        session.merge(ops_of(&late)).expect("merges");

        let held = session.knowledge().card(&CardId::new("card-1")).expect("the card exists");
        assert_eq!(held.reps, 1, "the first answer survived the refold");
    }

    /// A reader who forgets faster than the population, with enough history
    /// for a fit to find it.
    fn a_fast_forgetter() -> Fixture {
        let mut ops = Fixture::new().on(0, card("card-1", "ratio"));
        let mut day = 0;
        for n in 0..260 {
            day += 14;
            let grade = if n % 3 == 0 { Grade::Good } else { Grade::Again };
            ops = ops.on(day, review("card-1", grade));
        }
        ops
    }

    #[test]
    fn a_merge_that_refolds_keeps_the_readers_fitted_curve() {
        // The curve is chosen by refit and recorded by no op. A refold starting
        // from the default would give it back to the population on the first
        // late op, and nothing anywhere would fail.
        let mut session = a_fast_forgetter().session;
        session.refit(Budget::default()).expect("enough history to fit");
        let fitted = session.scheduling();
        assert_ne!(fitted.w, Params::default().w, "the fixture really was fitted");

        // Saved on another device on day one, long before most of that history,
        // so taking it rebuilds everything.
        let late = device("phone", vec![(24, saved(1))]);
        session.merge(ops_of(&late)).expect("merges");

        assert_eq!(session.library().inbox().len(), 1);
        assert_eq!(session.scheduling().w, fitted.w, "the fitted curve survived the refold");
    }

    #[test]
    fn a_refit_after_an_out_of_order_merge_lands_where_one_in_order_does() {
        // refit rebuilds knowledge by itself. Left folding by position, it would
        // bring the arrival-order bug back the first time it ran after a merge.
        let history = ops_of(&a_fast_forgetter().session);
        let (older, newer) = history.split_at(history.len() / 2);

        let mut in_order = Session::new();
        in_order.merge(history.clone()).expect("merges");

        let mut newer_first = Session::new();
        newer_first.merge(newer.to_vec()).expect("merges");
        newer_first.merge(older.to_vec()).expect("merges");

        let left = in_order.refit(Budget { steps: 96 });
        let right = newer_first.refit(Budget { steps: 96 });

        assert!(left.is_some(), "the history is long enough to fit");
        assert_eq!(left, right);
        assert_eq!(fingerprint(&in_order), fingerprint(&newer_first));
    }

    #[test]
    fn the_list_of_what_is_waiting_counts_the_queue_exactly_as_today_does() {
        // ADR-0068. Two numbers for "how much is due" would be the most visible
        // disagreement the app could have.
        let session = Fixture::new()
            .on(0, card("card-1", "fractions"))
            .on(0, card("card-2", "ratios"))
            .on(1, review("card-1", Grade::Again))
            .on(1, saved(1))
            .session;

        let list = session.to_do(now(30), 0);
        let agenda = session.agenda(now(30));

        let review = list
            .items
            .iter()
            .find(|item| item.kind == crate::todo::ToDoKind::Review)
            .expect("cards are due a month on");
        assert_eq!(review.count, agenda.due.len());
        assert_eq!(review.minutes, Some(agenda.review_minutes));
        assert!(
            list.items.iter().any(|item| item.kind == crate::todo::ToDoKind::Waiting),
            "a save left since day one has waited a while"
        );
    }

    #[test]
    fn screen_time_changes_the_day_only_once_the_reader_allowed_watching() {
        // ADR-0103 section 4 and rule 4: a surface that forgot to ask, or a
        // reader who withdrew, must not get a plan shaped by a signal they did
        // not agree to - so the core drops it, whatever was sent.
        let task = OpKind::TaskSet {
            task: crate::ids::TaskId::new("t1"),
            title: "Hand in the essay".to_owned(),
            due: Some(Timestamp::from_millis(2 * DAY + 20 * 3_600_000)),
            planned: None,
            minutes: Some(30),
            concept: None,
            source: None,
            repeat: None,
        };
        let mut session = Fixture::new().on(1, task).session;
        let at = Now::at(Timestamp::from_millis(2 * DAY + 10 * 3_600_000));
        let rested = |kinds: &crate::day::Plan| {
            kinds.blocks.iter().any(|block| block.kind == crate::day::BlockKind::Rest)
        };

        let unasked = session.day(at, 0, &[], Some(300));
        assert!(!rested(&unasked), "five hours sent, never allowed: ignored");
        assert_eq!(unasked, session.day(at, 0, &[], None), "as if nothing had been sent");

        session
            .record(pending(2, OpKind::WatchingAllowed { granted: true }))
            .expect("recorded");
        assert!(rested(&session.day(at, 0, &[], Some(300))), "allowed: a rest comes first");

        session
            .record(pending(3, OpKind::WatchingAllowed { granted: false }))
            .expect("recorded");
        assert!(!rested(&session.day(at, 0, &[], Some(300))), "withdrawn: ignored again");
    }

    #[test]
    fn the_agenda_carries_the_next_disclosure_offer() {
        let mut fixture = Fixture::new();
        for n in 1..=5 {
            fixture = fixture.on(0, saved(n));
        }
        assert_eq!(fixture.session.agenda(now(0)).offer, Some(Feature::Highlighting));
    }

    #[test]
    fn an_outlook_says_nothing_at_all_without_a_date() {
        // There is no such thing as "ready by then" with no then. Every number
        // stays zero rather than being computed against an invented horizon,
        // because a horizon nobody asked for is a deadline nobody agreed to.
        let session = Fixture::new()
            .on(0, card("card-1", "ratio"))
            .on(1, review("card-1", Grade::Good))
            .session;

        let outlook = session.outlook(now(2));
        assert!(!outlook.has_date());
        assert_eq!(outlook.at_risk, 0);
        assert_eq!(outlook.untouched, 0);
        assert_eq!(outlook.covered(), 0.0);
    }

    #[test]
    fn an_outlook_counts_what_is_held_now_and_cold_by_the_day() {
        // The one number worth acting on: reviewed today, gone by the exam.
        // Everything here is decay on what already exists - no study is
        // assumed between now and the date.
        let session = Fixture::new()
            .on(
                0,
                OpKind::GoalSet {
                    exam: ExamId::new("gmat"),
                    target: Timestamp::from_millis(200 * DAY),
                },
            )
            .on(1, card("card-1", "ratio"))
            .on(1, review("card-1", Grade::Good))
            .session;

        let outlook = session.outlook(now(2));
        assert!(outlook.has_date());
        assert!((outlook.days_left - 198.0).abs() < 1.0, "{} days", outlook.days_left);

        // `ratio` was reviewed yesterday and will not survive six months
        // untouched. `fractions` and `speed` were never started.
        assert_eq!(outlook.at_risk, 1, "held now, cold by the day");
        assert_eq!(outlook.untouched, 2);
        assert!(outlook.at_risk_weight > 0.0);
        assert!(outlook.covered() < 0.5, "most of the exam is not held: {}", outlook.covered());
    }

    #[test]
    fn an_exam_already_sat_stops_generating_bad_news() {
        // Left unguarded, a date in the past means an ever-growing "at risk"
        // count for somebody whose exam is over - the app nagging about a
        // deadline that has already happened.
        let session = Fixture::new()
            .on(
                0,
                OpKind::GoalSet {
                    exam: ExamId::new("gmat"),
                    target: Timestamp::from_millis(10 * DAY),
                },
            )
            .on(1, card("card-1", "ratio"))
            .on(1, review("card-1", Grade::Good))
            .session;

        let outlook = session.outlook(now(400));
        assert_eq!(outlook.days_left, 0.0);
        assert_eq!(outlook.at_risk, 0, "nothing is at risk from an exam already sat");
    }

    // ---- The moon (ADR-0092) ------------------------------------------------

    #[test]
    fn the_moon_is_new_before_anything_is_answered_and_absent_with_no_path() {
        assert_eq!(Fixture::new().session.within_recall(now(0)), Some(0.0));
        let nowhere = Session::new().with_graph(graph()).with_syllabus(syllabus());
        assert_eq!(nowhere.within_recall(now(0)), None, "no path, no moon");
    }

    #[test]
    fn a_saved_page_or_an_opened_page_does_not_light_the_moon() {
        // `Knowledge::recall` answers 1.0 for a concept with nothing answered,
        // which is right for "is it slipping" and exactly wrong here: this
        // reader saved a page on ratio and read the Workings for fractions,
        // and cannot yet be said to recall either.
        let session = Fixture::new()
            .on(
                0,
                OpKind::ConceptTouched {
                    concept: c("ratio"),
                    depth: TouchDepth::Seen,
                    via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
                },
            )
            .on(
                0,
                OpKind::ConceptTouched {
                    concept: c("fractions"),
                    depth: TouchDepth::Seen,
                    via: TouchSource::Workings,
                },
            )
            .session;
        assert_eq!(session.within_recall(now(0)), Some(0.0));
    }

    #[test]
    fn a_saved_page_is_not_held_now_or_on_the_day() {
        // The same flaw in the outlook, where it was a sentence: "you hold 1
        // thing now, 1 on the day" for a reader who had only kept a link.
        let session = Fixture::new()
            .on(0, goal("gmat", 200))
            .on(
                1,
                OpKind::ConceptTouched {
                    concept: c("ratio"),
                    depth: TouchDepth::Seen,
                    via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
                },
            )
            .session;
        let outlook = session.outlook(now(2));
        assert_eq!((outlook.holding, outlook.at_risk), (0, 0));
        assert_eq!(outlook.untouched, 3, "seen is not held");
        assert_eq!(outlook.covered(), 0.0);
        assert!(outlook.curve.iter().all(|(_, held)| *held == 0), "{:?}", outlook.curve);
    }

    #[test]
    fn the_moon_waxes_with_an_answer_wanes_with_time_and_weighs_by_the_exam() {
        let session = Fixture::new()
            .on(1, card("card-1", "ratio"))
            .on(1, review("card-1", Grade::Good))
            .session;

        // Answered just now, so ratio counts nearly whole - and ratio is Core
        // (8) out of Core + Core + Common (20), not one concept in three.
        let fresh = session.within_recall(now(1)).expect("a path");
        assert!((fresh - 8.0 / 20.0).abs() < 0.01, "weighted by the exam: {fresh}");

        // Nothing studied for two months: the same answer has faded.
        let later = session.within_recall(now(60)).expect("a path");
        assert!(later < fresh, "memory decays and the moon with it: {later} < {fresh}");
        assert!(later > 0.0, "faded, not gone");
    }

    #[test]
    fn the_queue_is_left_alone_when_there_is_no_exam_to_value_it_against() {
        // Reordering somebody's queue by a horizon they never named would be
        // the app quietly deciding what their study is for.
        let session = Fixture::new()
            .on(0, card("card-1", "ratio"))
            .on(0, card("card-2", "speed"))
            .on(1, review("card-1", Grade::Good))
            .on(1, review("card-2", Grade::Good))
            .session;

        let plain: Vec<CardId> =
            session.due_cards(now(90)).into_iter().map(|card| card.card).collect();
        let valued: Vec<CardId> =
            session.worth_doing(now(90)).into_iter().map(|card| card.card).collect();

        assert_eq!(plain, valued);
    }

    #[test]
    fn what_the_exam_tests_heavily_comes_before_what_it_does_not() {
        // Two cards, both due, both equally forgotten. `ratio` is Core and
        // unlocks `speed`; `speed` is Common and unlocks nothing. The due-date
        // ordering cannot tell them apart and this can.
        let session = Fixture::new()
            .on(
                0,
                OpKind::GoalSet {
                    exam: ExamId::new("gmat"),
                    target: Timestamp::from_millis(120 * DAY),
                },
            )
            .on(0, card("card-speed", "speed"))
            .on(0, card("card-ratio", "ratio"))
            .on(1, review("card-speed", Grade::Good))
            .on(1, review("card-ratio", Grade::Good))
            .session;

        let order: Vec<String> = session
            .worth_doing(now(60))
            .into_iter()
            .map(|card| card.card.as_str().to_string())
            .collect();

        assert_eq!(
            order.first().map(String::as_str),
            Some("card-ratio"),
            "core and unlocking outranks common and terminal: {order:?}"
        );
    }

    #[test]
    fn valuing_the_queue_keeps_every_card_that_was_in_it() {
        // A ranking, never a filter. Dropping a card because it scored zero
        // would mean the queue silently stopped offering work the scheduler
        // said was due, which is the scheduler's call and not this function's.
        let session = Fixture::new()
            .on(
                0,
                OpKind::GoalSet {
                    exam: ExamId::new("gmat"),
                    target: Timestamp::from_millis(120 * DAY),
                },
            )
            .on(0, card("card-1", "ratio"))
            .on(0, card("card-2", "speed"))
            .on(1, review("card-1", Grade::Good))
            .on(1, review("card-2", Grade::Good))
            .session;

        let mut plain: Vec<CardId> =
            session.due_cards(now(60)).into_iter().map(|card| card.card).collect();
        let mut valued: Vec<CardId> =
            session.worth_doing(now(60)).into_iter().map(|card| card.card).collect();
        plain.sort();
        valued.sort();

        assert_eq!(plain, valued, "the same cards, in a different order");
    }

    #[test]
    fn valuing_the_queue_is_the_same_on_every_surface() {
        // I-9. A great many cards are worth exactly nothing by exam day, so
        // ties are the common case rather than the edge one, and an unstable
        // tie-break would put two devices in a different order most of the time.
        let build = || {
            Fixture::new()
                .on(
                    0,
                    OpKind::GoalSet {
                        exam: ExamId::new("gmat"),
                        target: Timestamp::from_millis(120 * DAY),
                    },
                )
                .on(0, card("card-a", "ratio"))
                .on(0, card("card-b", "ratio"))
                .on(0, card("card-c", "ratio"))
                .on(1, review("card-a", Grade::Good))
                .on(1, review("card-b", Grade::Good))
                .on(1, review("card-c", Grade::Good))
                .session
        };

        let one: Vec<CardId> =
            build().worth_doing(now(60)).into_iter().map(|c| c.card).collect();
        let two: Vec<CardId> =
            build().worth_doing(now(60)).into_iter().map(|c| c.card).collect();
        assert_eq!(one, two);
    }

    #[test]
    fn a_session_without_a_syllabus_still_answers() {
        // A user who has not chosen an exam yet must not hit an empty roadmap
        // panic on the home screen.
        let mut session = Session::new();
        session
            .record(PendingOp::new(OpId::new("op-1"), Timestamp::from_millis(0), saved(1)))
            .expect("records");

        let agenda = session.agenda(now(0));
        assert_eq!(agenda.inbox, 1);
        assert!(agenda.next_to_learn.is_empty());
        assert_eq!(session.progress(now(0)).in_scope, 0);
    }

    #[test]
    fn cross_target_parity_fixture() {
        // Printed rather than only asserted so the value is recoverable when it
        // needs regenerating: `cargo test cross_target_parity -- --nocapture`.
        let session = parity_chain().session;
        let slipping = session.forgetting(now(60));
        assert_eq!(slipping.len(), 1, "expected exactly one cooling concept");

        let (concept, recall) = &slipping[0];
        assert_eq!(concept.as_str(), "ratio");
        println!("PARITY recall = {recall:.17}");

        // The constant smoke.cjs compares against. Not round - that is the
        // point; a value this specific cannot match by coincidence.
        assert!(
            (recall - 0.652_932_796_379_620_8).abs() < 1e-15,
            "parity fixture moved: {recall:.17}. If this was deliberate, update              the expected value in extension/test/smoke.cjs in the same change."
        );
    }

    // ---- What the reader adds, and what speaks of what (ADR-0090) -----------

    fn declared(concept: &str, title: &str) -> OpKind {
        OpKind::ConceptDeclared { concept: c(concept), title: title.into() }
    }

    fn deck_of(ids: &[(&str, &str)]) -> crate::deck::CardDeck {
        let mut deck = crate::deck::CardDeck::new();
        for (id, concept) in ids {
            deck.insert(
                CardId::new(*id),
                crate::deck::DeckCard {
                    concept: c(concept),
                    prompt: "q".into(),
                    answer: "a".into(),
                },
            );
        }
        deck
    }

    #[test]
    fn a_card_the_reader_wrote_is_asked() {
        // The defect this fixes: a `CardCreated` with no review has no memory
        // state, so `Knowledge::due` skipped it, and the fresh-card path drew
        // only from the curated deck. A card somebody wrote was written and
        // never asked, forever, with every test green.
        let fixture = Fixture::new().on(0, card("mine-1", "ratio"));
        let queue = fixture.session.due_cards(now(0));
        assert_eq!(queue.len(), 1, "{queue:?}");
        assert_eq!(queue[0].card, CardId::new("mine-1"));
        assert!(queue[0].is_new);
        assert_eq!(fixture.session.agenda(now(0)).due.len(), 1, "and Today counts it");
    }

    #[test]
    fn a_card_the_reader_wrote_comes_before_curated_first_sights() {
        let mut fixture = Fixture::new().on(0, card("mine-1", "speed"));
        fixture.session.set_deck(deck_of(&[("k-fractions", "fractions")]));
        let queue = fixture.session.due_cards(now(0));
        let order: Vec<&str> = queue.iter().map(|d| d.card.as_str()).collect();
        assert_eq!(order, vec!["mine-1", "k-fractions"]);
    }

    // ---- New questions come from the paths followed (ADR-0093) -------------

    #[test]
    fn a_path_is_never_introduced_to_questions_from_a_path_nobody_chose() {
        // Found on the phone on 26 Sep 2026: a reader following Frontend was
        // asked "Is zero even, odd, or neither?" ten times over, because the
        // intake ranked the whole loaded deck and `quant/...` sorts before
        // `tech/...`. Every one of the fifty paths that is not GMAT got GMAT.
        let mut fixture = Fixture::new();
        fixture
            .session
            .set_deck(deck_of(&[("k-fractions", "fractions"), ("k-elsewhere", "elsewhere")]));
        let queue = fixture.session.due_cards(now(0));
        let asked: Vec<&str> = queue.iter().map(|d| d.card.as_str()).collect();
        assert_eq!(asked, vec!["k-fractions"], "gmat covers fractions, not `elsewhere`");
    }

    #[test]
    fn something_already_met_off_the_path_is_still_asked_after_the_path() {
        // Reading about it yesterday makes a question about it a review, not
        // an introduction - so the rule is "never met and not on a path",
        // not "not on a path".
        let mut fixture = Fixture::new().on(
            0,
            OpKind::ConceptTouched {
                concept: c("elsewhere"),
                depth: TouchDepth::Seen,
                via: TouchSource::Workings,
            },
        );
        fixture
            .session
            .set_deck(deck_of(&[("k-fractions", "fractions"), ("k-elsewhere", "elsewhere")]));
        let asked: Vec<String> = fixture
            .session
            .due_cards(now(0))
            .into_iter()
            .map(|d| d.card.as_str().to_owned())
            .collect();
        assert!(asked.contains(&"k-elsewhere".to_owned()), "{asked:?}");
        assert!(asked.contains(&"k-fractions".to_owned()), "{asked:?}");
    }

    #[test]
    fn with_no_path_chosen_nothing_new_is_introduced() {
        // ADR-0158: a reader who started with courses or a skill and no exam
        // is not handed the seed deck's questions. Found walking the app as
        // a student on 9 Nov 2026: "10 cards due" for Physics and Chemistry.
        let session = Session::new()
            .with_graph(graph())
            .with_syllabus(syllabus())
            .with_deck(deck_of(&[("k-elsewhere", "elsewhere")]));
        assert!(session.due_cards(now(0)).is_empty());
    }

    #[test]
    fn a_card_the_reader_wrote_leaves_the_new_pile_once_answered() {
        let fixture =
            Fixture::new().on(0, card("mine-1", "ratio")).on(0, review("mine-1", Grade::Good));
        let queue = fixture.session.due_cards(now(0));
        assert!(queue.is_empty(), "answered today, due later: {queue:?}");
        assert!(fixture.session.knowledge().unasked().is_empty());
    }

    #[test]
    fn a_suspended_card_is_not_asked_even_if_never_answered() {
        let fixture = Fixture::new()
            .on(0, card("mine-1", "ratio"))
            .on(0, OpKind::CardSuspended { card: CardId::new("mine-1") });
        assert!(fixture.session.due_cards(now(0)).is_empty());
    }

    #[test]
    fn a_declared_concept_joins_the_graph_and_the_lexicon() {
        let fixture = Fixture::new().on(0, declared("yours/topics/venn-k1", "Three-set Venn"));
        let session = &fixture.session;
        let venn = c("yours/topics/venn-k1");
        assert!(session.knows(&venn));
        assert_eq!(session.lexicon().title(&venn), "Three-set Venn");
        // Found in prose by the name the reader gave it, the same way a curated
        // title is - which is what files their own notes against it.
        assert_eq!(session.spoken_of("tonight: three-set venn, then ratios"), vec![venn]);
    }

    #[test]
    fn a_declared_concept_survives_a_content_reload() {
        // Content arrives with the app and is replaced wholesale on update. The
        // reader's own concepts come from the log, so a reload must put them
        // back beside whatever the new bundle holds.
        let mut fixture = Fixture::new().on(0, declared("yours/topics/venn-k1", "Venn"));
        fixture.session.set_graph(graph());
        fixture.session.set_lexicon(Lexicon::new());
        assert!(fixture.session.knows(&c("yours/topics/venn-k1")));
        assert_eq!(fixture.session.lexicon().title(&c("yours/topics/venn-k1")), "Venn");
    }

    #[test]
    fn renaming_a_declared_concept_forgets_the_old_name() {
        let fixture = Fixture::new()
            .on(0, declared("yours/topics/venn-k1", "Venn"))
            .on(1, declared("yours/topics/venn-k1", "Euler diagrams"));
        let session = &fixture.session;
        assert_eq!(session.lexicon().title(&c("yours/topics/venn-k1")), "Euler diagrams");
        assert!(session.spoken_of("a venn diagram").is_empty(), "the old name still matched");
        assert_eq!(session.yours().len(), 1);
    }

    #[test]
    fn a_declaration_outside_the_prefix_changes_nothing() {
        let mut lexicon = Lexicon::new();
        lexicon.insert(c("ratio"), "Ratio");
        let fixture =
            Fixture { session: Fixture::new().session.with_lexicon(lexicon), next: 0 }
                .on(0, declared("ratio", "Something the curator never wrote"));
        assert_eq!(fixture.session.lexicon().title(&c("ratio")), "Ratio");
        assert!(fixture.session.yours().is_empty());
    }

    #[test]
    fn a_save_filed_against_a_concept_is_found_from_it() {
        let fixture = Fixture::new()
            .on(
                0,
                OpKind::CaptureSaved {
                    capture: CaptureId::new("cap-1"),
                    url: "https://example.com/ratios".into(),
                    title: "Ratios, properly".into(),
                    kind: CaptureKind::Article,
                    content_hash: "h".into(),
                    words: 900,
                    seconds: None,
                },
            )
            .on(
                0,
                OpKind::ConceptTouched {
                    concept: c("ratio"),
                    depth: TouchDepth::Seen,
                    via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
                },
            );
        let sources = fixture.session.sources_of(&c("ratio"));
        assert_eq!(sources.saved.len(), 1);
        assert_eq!(sources.saved[0].title, "Ratios, properly");
        assert!(fixture.session.sources_of(&c("speed")).saved.is_empty());
        assert_eq!(fixture.session.source_counts().get(&c("ratio")).map(|n| n.saved), Some(1));
        assert_eq!(
            fixture.session.knowledge().temperature(&c("ratio"), now(0)),
            Temperature::Seen,
            "saving something about a concept is exposure, which is Seen"
        );
    }

    #[test]
    fn spoken_of_ranks_by_weight_and_stops_at_the_cap() {
        let mut lexicon = Lexicon::new();
        for (id, title) in [
            ("a", "alpha"),
            ("b", "beta"),
            ("g", "gamma"),
            ("d", "delta"),
            ("e", "epsilon"),
            ("z", "zeta"),
            ("h", "eta"),
            ("t", "theta"),
        ] {
            lexicon.insert(c(id), title);
        }
        let session = Session::new().with_lexicon(lexicon);
        let said = session.spoken_of("theta alpha beta gamma delta epsilon zeta eta theta");
        assert_eq!(said.len(), SPOKEN_OF);
        assert_eq!(said[0], c("t"), "named twice, so strongest: {said:?}");
        assert_eq!(said[1], c("a"), "then whichever was named first");
    }
}
