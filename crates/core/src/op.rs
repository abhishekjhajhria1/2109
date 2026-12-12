//! The op schema - see ADR-0005.
//!
//! Ops are the only truth in the system. Everything else is a projection that
//! can be deleted and rebuilt from these.
//!
//! Four rules govern every variant:
//!
//! 1. **Self-contained.** Applying an op must never require looking anything up
//!    outside the log.
//! 2. **Past tense, domain language.** `HighlightAdded`, never `AddHighlight`
//!    and never `ClickedHighlightButton`. Ops record what happened, not what a
//!    surface was asked to do.
//! 3. **No ids minted here.** They arrive from the edge.
//! 4. **No wall clock.** Every op carries its own `at`.
//!
//! There is no edit and no delete. `HighlightRemoved` supersedes
//! `HighlightAdded`; the original stays in the log forever. That is what makes
//! undo, history, and "what did you know last month" fall out for free instead
//! of being features.

use crate::fsrs::Grade;
use crate::ids::{
    BlockId, CaptureId, CardId, ConceptId, CourseId, ExamId, GoalId, HighlightId, NoteId, OpId,
    PartnerId, RuleId, Seq, SkillId, TaskId,
};
use crate::time::Timestamp;
use serde::{Deserialize, Serialize};

/// An op authored by a surface, before a log has given it a place in the order.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct PendingOp {
    /// Client-generated, and the idempotency key: the same id arriving twice is
    /// applied once.
    pub id: OpId,
    /// When the surface says this happened.
    pub at: Timestamp,
    /// What happened.
    pub kind: OpKind,
}

impl PendingOp {
    /// Builds a pending op.
    pub fn new(id: OpId, at: Timestamp, kind: OpKind) -> Self {
        Self { id, at, kind }
    }

    /// Stamps this op with the position a log assigned it.
    pub fn commit(self, seq: Seq) -> Op {
        Op { id: self.id, seq, at: self.at, kind: self.kind }
    }
}

/// An op committed to a log.
///
/// Immutable. Never mutated, never deleted - invariant I-1.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Op {
    /// Idempotency key.
    pub id: OpId,
    /// Position in this user's log. Strictly monotonic, no gaps (I-3).
    ///
    /// Arrival order on this device - not the order projections fold in, which
    /// is [`Op::fold_key`]. See ADR-0067.
    pub seq: Seq,
    /// When the surface says this happened.
    pub at: Timestamp,
    /// What happened.
    pub kind: OpKind,
}

impl Op {
    /// Where this op sits in the order projections fold in.
    ///
    /// **When it happened, not when it arrived.** `seq` is arrival order, and
    /// after a merge another device's older op can sit after a newer one of
    /// ours. Folding in that order let a 1pm consent grant, merged late,
    /// overturn a 3pm revocation - on one device and not the other (ADR-0067).
    ///
    /// Ops sharing a millisecond fold by [`OpKind::fold_rank`] next, because a
    /// surface records a thing coming into being and something done to it in
    /// one gesture, and the thing has to exist first. Then the id, so any tie
    /// left folds the same way on every device. Ids are minted at the edge and
    /// never collide across devices, so the order is total.
    pub fn fold_key(&self) -> (Timestamp, u8, &OpId) {
        (self.at, self.kind.fold_rank(), &self.id)
    }
}

/// Everything that can happen.
///
/// Adding a variant requires an ADR and a schema version bump. The count is
/// deliberately small; if it passes roughly forty, the domain has outgrown one
/// log.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
#[serde(tag = "op", rename_all = "snake_case")]
pub enum OpKind {
    // ---- Captures: source material the user explicitly saved ----
    /// Source material was saved. Captures are immutable once saved.
    CaptureSaved {
        /// The new capture.
        capture: CaptureId,
        /// Where it came from.
        url: String,
        /// Title as found, before any user edit.
        title: String,
        /// What kind of thing it is.
        kind: CaptureKind,
        /// Hash of the stored content, so a re-save is recognisable as one.
        content_hash: String,
        /// Word count of the extracted content at save time.
        ///
        /// Zero means unmeasured - a bookmark kept without its body. Reading
        /// time is derived from this rather than stored, so the words-per-minute
        /// constant stays tunable. See ADR-0006.
        words: u32,
        /// How long the thing actually runs, in seconds.
        ///
        /// Present for a video and absent for everything else, because a video
        /// is the one kind whose true length is on the page and was never
        /// carried. `words` on a lecture is its description and channel name,
        /// so deriving a reading time from it files forty-five minutes as six -
        /// and the inbox's waiting total is wrong by hours without anything
        /// failing.
        ///
        /// Seconds rather than minutes: a ninety second video is a real thing,
        /// and rounding at capture time would throw away a fact to save four
        /// bits. Absent rather than `null`, so an article saved after this field
        /// existed is byte-identical to one saved before it. ADR-0066.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        seconds: Option<u32>,
    },
    /// A capture moved through the queue.
    CaptureTriaged {
        /// The capture.
        capture: CaptureId,
        /// Where it moved to.
        state: TriageState,
    },
    /// The reader asked to be brought back to this capture at a given time.
    ///
    /// One per capture. Setting it again moves it, because the log is ordered
    /// and the last one wins - so there is no state to reconcile and no
    /// reminder id to invent.
    ///
    /// **It names a capture, never a bare url.** Reminding somebody about a page
    /// they never saved would put that page's address and title into the log
    /// through a second door, and the capture flow is deliberately the only one.
    ///
    /// **Firing is not an op.** That a reminder came due is delivery, and lives
    /// in the surface's own storage beside the "already spoke today" flag, for
    /// the reason written next to that one: a log that fills with scheduling
    /// exhaust stops being a log anybody reads. What belongs here is the intent,
    /// which is a fact about the reader. ADR-0066.
    ReminderSet {
        /// What to come back to.
        capture: CaptureId,
        /// When the reader asked to be brought back.
        at: Timestamp,
    },
    /// The reader no longer wants to be brought back to this capture.
    ///
    /// A later fact rather than an erasure, because nothing is ever removed
    /// from the log (ADR-0001). Clearing a capture that has no reminder is not
    /// an error - it is a statement that ends up true either way.
    ReminderCleared {
        /// What to stop asking about.
        capture: CaptureId,
    },
    /// The readable words of a saved page, read on the device that kept it
    /// (ADR-0115).
    ///
    /// **The only place a page's words are kept.** Until 18 Oct 2026 nothing
    /// kept them anywhere, so search, length and filing saw a saved page only
    /// by its title. The text is what `page::read` found in the page's HTML,
    /// at most `page::LONGEST` characters, cut at a paragraph. The last one
    /// for a capture is its text: reading a page again replaces what it said.
    CaptureRead {
        /// The capture it is the words of.
        capture: CaptureId,
        /// The words, in paragraphs separated by blank lines.
        text: String,
    },
    /// A range inside a capture was marked.
    HighlightAdded {
        /// The new highlight.
        highlight: HighlightId,
        /// The capture it lives in.
        capture: CaptureId,
        /// How to find the range again after a re-render.
        anchor: TextAnchor,
        /// What the colour means to this user.
        colour: HighlightColour,
        /// An optional note attached at the moment of marking.
        note: Option<String>,
    },
    /// A highlight was taken back. Supersedes; does not erase.
    HighlightRemoved {
        /// The highlight being superseded.
        highlight: HighlightId,
    },

    // ---- Notes: what the user writes ----
    /// A note was started.
    NoteCreated {
        /// The new note.
        note: NoteId,
    },
    /// A note was retitled.
    NoteTitled {
        /// The note.
        note: NoteId,
        /// Its new title.
        title: String,
    },
    /// A block was written or rewritten.
    ///
    /// Upsert rather than separate create and update, because a block's identity
    /// is its id and a surface should not have to know whether one exists yet.
    BlockUpserted {
        /// The note it belongs to.
        note: NoteId,
        /// The block. Stable across edits to its neighbours - invariant I-7.
        block: BlockId,
        /// Its parent, or `None` at the top level.
        parent: Option<BlockId>,
        /// Position among siblings.
        order: u32,
        /// The markdown source.
        text: String,
    },
    /// A block was removed from its note.
    BlockRemoved {
        /// The block being superseded.
        block: BlockId,
    },
    /// A note was pinned to the top of the shelf, or let go of (ADR-0110).
    ///
    /// **The state, not the gesture**: the last one for a note is whether it
    /// is pinned, as [`OpKind::TaskDone`] is whether a task is done, so two
    /// devices disagreeing is the later op with nothing to merge. Pinning is
    /// not writing, so it never moves when a note was last edited.
    NotePinned {
        /// The note.
        note: NoteId,
        /// Pinned, or let go of.
        pinned: bool,
    },
    /// A note was put away, or brought back (ADR-0110).
    ///
    /// **About the shelf and nothing else.** An archived note leaves Today and
    /// the grid's main shelf; it is still searched and linked, and its cards
    /// stay due - putting a note away is not forgetting what it taught (I-81).
    /// Nothing is erased: in an append-only log this is the only delete a note
    /// has, and it says so rather than pretending to be one.
    NoteArchived {
        /// The note.
        note: NoteId,
        /// Put away, or brought back.
        archived: bool,
    },
    /// The reader said a date found in a note is not one to offer, or took
    /// that back (ADR-0111).
    ///
    /// **The only thing about a found date that is stored.** The date itself
    /// is read from the note's words every time (`dates::find`) and is
    /// never an op: it would be wrong the moment the note was edited. What
    /// cannot be read from the words is the reader saying *not this one*.
    /// Known by the note, the block and the words that said it, so editing
    /// `6 pm` to `7 pm` offers it again - a different appointment.
    DateHidden {
        /// The note it was found in.
        note: NoteId,
        /// The block it was found in.
        block: BlockId,
        /// The words that said it, exactly as found.
        said: String,
        /// Hidden, or offered again.
        hidden: bool,
    },

    // ---- Knowledge: the graph ----
    /// A concept was engaged with.
    ///
    /// This is what lights a node. `Seen` and `Encoded` come from here;
    /// mastery is earned through [`OpKind::CardReviewed`], and cooling is
    /// computed rather than recorded.
    ConceptTouched {
        /// The concept.
        concept: ConceptId,
        /// How deeply.
        depth: TouchDepth,
        /// What caused it.
        via: TouchSource,
    },
    /// The user asserted a relationship between two concepts.
    ///
    /// Curated edges arrive with the syllabus content, not through the log -
    /// only user-authored and accepted-suggestion edges appear here.
    EdgeAsserted {
        /// The concept the edge starts at.
        from: ConceptId,
        /// The concept it points to.
        to: ConceptId,
        /// What kind of relationship. Untyped edges are not permitted; an
        /// untyped graph is what makes a knowledge view decorative.
        kind: EdgeKind,
    },
    /// An asserted edge was taken back.
    EdgeRetracted {
        /// Start of the edge.
        from: ConceptId,
        /// End of the edge.
        to: ConceptId,
        /// Which relationship is being retracted.
        kind: EdgeKind,
    },
    /// The reader named a concept of their own (ADR-0090).
    ///
    /// Something they are studying that no syllabus holds - a coaching class's
    /// chapter, a topic from a book - so the cards they write about it have
    /// somewhere to live. **Only under [`OWN_CONCEPTS`]**: a declaration of any
    /// other id is ignored by every projection, because a reader renaming a
    /// curated concept would be editing content through their log, and content
    /// is loaded, never logged (ADR-0021).
    ///
    /// Declaring an id again renames it; the last declaration wins, and the
    /// first is kept forever like everything else.
    ConceptDeclared {
        /// The new concept, minted at the edge under [`OWN_CONCEPTS`].
        concept: ConceptId,
        /// What the reader called it.
        title: String,
    },

    // ---- Learning ----
    /// A review item was created.
    CardCreated {
        /// The new card.
        card: CardId,
        /// What it tests.
        concept: ConceptId,
        /// Where it came from, when it came from a block.
        source: Option<BlockId>,
        /// The prompt shown.
        prompt: String,
        /// The expected recall.
        answer: String,
    },
    /// A card was reviewed.
    ///
    /// The single most important op in the system: mastery is computed from
    /// these and nothing else.
    CardReviewed {
        /// The card.
        card: CardId,
        /// How it went.
        grade: Grade,
        /// How long the answer took, for later difficulty analysis.
        took_ms: u32,
        /// How long the question was on screen before the answer was revealed.
        ///
        /// Hesitation: the pause before somebody checks. A fast *Good* and a
        /// slow *Good* are different evidence about the same card. Recorded
        /// only once the reader allowed observing ([`OpKind::ObservingAllowed`]),
        /// so `None` for every review before that and for every reader who said
        /// no - and absent from the stored JSON rather than `null`, so an op
        /// written before this field existed is byte-identical to one written
        /// after it without the observation. ADR-0057.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        revealed_ms: Option<u32>,
        /// Whether the answer was said aloud or tapped. Same consent, same
        /// absence. ADR-0057.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        via: Option<AnswerVia>,
    },
    /// A card was taken out of rotation without being deleted.
    CardSuspended {
        /// The card.
        card: CardId,
    },

    // ---- Intent ----
    /// The user chose what they are preparing for.
    ///
    /// This is the op that fills the map on day one: the exam's whole syllabus
    /// loads, unlit.
    ExamChosen {
        /// Which exam.
        exam: ExamId,
    },
    /// The user took an exam back out.
    ///
    /// Chosen and dropped are two ops rather than one op with a flag, because
    /// the log is a record of what somebody did and "I am also sitting the GRE"
    /// and "actually I am not" are two different things that happened. It also
    /// keeps `ExamChosen` the shape every earlier build already reads.
    ///
    /// The concepts a dropped exam contributed stay lit. Nothing about what was
    /// learned becomes untrue because the reason for learning it changed - only
    /// the scope narrows, and with it the roadmap and the census.
    ExamDropped {
        /// Which exam.
        exam: ExamId,
    },
    /// The user set a date to be ready by.
    GoalSet {
        /// Which exam.
        exam: ExamId,
        /// When they sit it.
        target: Timestamp,
    },

    // ---- Progressive disclosure ----
    /// A feature was offered, because a rule detected the user hitting the
    /// problem it solves.
    FeatureOffered {
        /// Which feature.
        feature: Feature,
    },
    /// The user declined a feature. Never offered again.
    FeatureDismissed {
        /// Which feature.
        feature: Feature,
    },
    /// A feature was turned on - by accepting an offer, or from settings.
    FeatureEnabled {
        /// Which feature.
        feature: Feature,
    },

    // ---- The companion ----
    /// The user said when they intend to work.
    ///
    /// The whole of the companion's right to speak first. Without this op it
    /// waits to be opened; with it, it knows when showing up is welcome. Asked
    /// for once, in the user's own words, and changeable - a later `RoutineSet`
    /// supersedes an earlier one the way every correction in this log does.
    RoutineSet {
        /// Days they mean to work.
        days: Vec<Weekday>,
        /// Hour of the day, 0-23, in the user's local time.
        ///
        /// Local, not UTC, and deliberately: "evenings" is a fact about a
        /// person's life, not about a moment, and storing it as an instant
        /// would make it wrong the first time they travelled.
        hour: u8,
        /// Minutes they can give it.
        minutes: u16,
    },
    /// The user chose how the companion talks to them.
    ToneChosen {
        /// Which voice.
        tone: Tone,
    },
    /// The user allowed, or withdrew, the companion's use of activity signals.
    ///
    /// Defaults to *not granted* and is never assumed. Rule 4 in `AGENTS.md`
    /// is the reason this is an op at all rather than a setting: consent that
    /// is not in the log is consent nobody can audit.
    WatchingAllowed {
        /// Whether the companion may use them.
        granted: bool,
    },
    /// The user allowed, or withdrew, the app noticing how they study.
    ///
    /// **Separate from [`OpKind::WatchingAllowed`] on purpose.** That grant is
    /// about signals from outside the app - screen time, other apps - which
    /// also need a system permission. This one is about the app's own screens:
    /// the pause before a reveal, where a review was put down, which places are
    /// opened, whether answers are said aloud. Asked on first start, off until
    /// then, and withdrawing it makes the core forget what it concluded.
    /// Folding one grant into the other would mean that saying yes to the
    /// modest question also said yes to the invasive one. ADR-0057.
    ObservingAllowed {
        /// Whether the app may notice.
        granted: bool,
    },
    /// The user switched the app's adaptations to how they study on or off.
    ///
    /// **A preference, not a consent**, and so it defaults the other way from
    /// [`OpKind::ObservingAllowed`]: with no op the adaptations are on, because
    /// each is a fold over the log the reader already has, is silent until it
    /// has evidence, and says why in a sentence (ADR-0056). `false` returns the
    /// plain plan - no lead path, no pacing of new concepts, no sized runs -
    /// and changes nothing that is true, only what is offered first. In the log
    /// rather than on one phone, so the extension and a second phone offer the
    /// same plan.
    AdaptingAllowed {
        /// Whether the plan may adapt.
        granted: bool,
    },
    /// The user took the companion up on something it offered.
    ///
    /// The only feedback signal in the system, and it is deliberately not a
    /// question. "Was this helpful?" is its own kind of nagging and it measures
    /// politeness as much as usefulness; *what someone actually clicks* is free
    /// to collect, impossible to answer dishonestly, and is the thing the plan
    /// needs in order to stop leading with the kind of thing this person never
    /// picks. See ADR-0016.
    SuggestionFollowed {
        /// Which kind of offer was taken.
        kind: SuggestionKind,
    },
    /// The companion said something. Recorded so it never says it twice.
    ///
    /// Exactly the role [`OpKind::FeatureOffered`] plays for the ladder. An
    /// observation is worth hearing once; the second time it is nagging.
    NoticeShown {
        /// Which observation.
        notice: NoticeKind,
    },

    // ---- Company: the first ops about somebody other than the author ----
    /// Somebody was added to the party.
    ///
    /// The roster is in the log rather than in a setting for the reason
    /// [`OpKind::WatchingAllowed`] is: it is durable, it has to reach this
    /// person's other devices, and "who could see me in March" has to be
    /// answerable a year later. See ADR-0100 §7.
    PartnerPinned {
        /// Who. The account id they are known by on the server.
        partner: PartnerId,
        /// What *this* reader calls them.
        ///
        /// Carried here rather than looked up, because applying an op may never
        /// require a lookup outside the log - the row has to draw with the
        /// server unreachable.
        name: String,
    },
    /// Somebody was taken out of the party.
    ///
    /// A retraction, not an erasure: the pinning stays in the log forever
    /// (I-1). The projection stops carrying them, and the server stops
    /// answering about them once either side has released the other.
    PartnerReleased {
        /// Who is no longer in the party.
        partner: PartnerId,
    },
    /// The user chose how much of their graph the party may see, or took it
    /// back.
    ///
    /// One switch for the whole party; the per-person control is removing the
    /// person. **The safe state is the absence of this op** - a log that has
    /// never carried one shares nothing - so nothing has to be written on first
    /// run to make the default true. ADR-0100 §7.
    SharingAllowed {
        /// How much a partner may see.
        grain: ShareGrain,
    },

    // ---- Sessions: the auto-log ----
    /// The user opened the app.
    SessionStarted,
    /// The user put it down.
    SessionEnded,
    /// A place in the app was opened. Recorded only while observing is
    /// allowed, and refused at the boundary otherwise. ADR-0057.
    PlaceVisited {
        /// Which place.
        place: Place,
    },
    /// A review was put down before its queue ran out.
    ///
    /// Where somebody stops is the most honest measure of how long a session
    /// should be - better than any number the app could choose. Recorded only
    /// while observing is allowed. A review that ran to the end is not one of
    /// these. ADR-0057.
    ReviewLeft {
        /// Cards answered before putting it down.
        answered: u32,
        /// Cards still in the queue. Never zero.
        left: u32,
    },

    // ---- What the phone makes elsewhere (ADR-0080) ----
    /// The reader allowed, or withdrew, this app noticing something they made
    /// somewhere else on their phone.
    ///
    /// **Per source, and never folded into [`OpKind::WatchingAllowed`].** That
    /// op already means "signals from outside the app that also need a system
    /// permission", which is close enough that folding was tempting and is
    /// exactly the mistake ADR-0057 named: a reader who granted watching in
    /// August would have silently granted their photo library in September. A
    /// grant must never widen under somebody who is not looking, and the two
    /// sources here are different intrusions - one wants the photo library,
    /// the other sees what people paste.
    ///
    /// Absence is `false` for both, as with every consent in this log.
    ///
    /// **Granting this does not authorise recording anything.** It authorises
    /// *noticing*, so that the app may offer. Nothing is read, hashed or
    /// written until the reader taps Keep - see ADR-0080 section 1, which is
    /// the whole reason this is compatible with rule 4 of `AGENTS.md`.
    CatchingAllowed {
        /// Which source.
        source: Catch,
        /// Whether the app may notice it.
        granted: bool,
    },

    // ---- What an AI app of the reader's choosing may read (ADR-0089) ----
    /// The reader allowed, or withdrew, an AI app they connected reading one
    /// part of what is here.
    ///
    /// **Per connector, and neither opens the other.** What somebody studied
    /// and what somebody wrote are different disclosures: a grant given so an
    /// assistant can plan tonight's revision must not quietly hand it their
    /// notes. The same rule as [`OpKind::CatchingAllowed`] and ADR-0057 — a
    /// grant never widens under somebody who is not looking.
    ///
    /// Absence is `false`, as with every consent in this log. What each
    /// connector may say is decided in one place, `connect.rs`, and nowhere
    /// else.
    ConnectorAllowed {
        /// Which connector.
        connector: Connector,
        /// Whether a connected app may read it.
        granted: bool,
    },

    // ---- What the reader means to do (ADR-0103) ----
    /// A task, whole: set when it is written and again whenever it changes.
    ///
    /// **Supersedes the last `TaskSet` for the same id**, as
    /// [`OpKind::RoutineSet`] supersedes a routine - an edited task is one
    /// op, and two devices editing it are the last op in the log, with nothing
    /// to merge. Being done is separate ([`OpKind::TaskDone`]), so marking a
    /// task done on one device and renaming it on another cannot undo either.
    TaskSet {
        /// Which task.
        task: TaskId,
        /// What it is, as the reader wrote it.
        title: String,
        /// When it must be done by, if it must.
        due: Option<Timestamp>,
        /// When the reader means to do it, if they said.
        planned: Option<Timestamp>,
        /// Their estimate of how long it takes, in minutes.
        minutes: Option<u16>,
        /// A concept it is about, when it is about the syllabus.
        concept: Option<ConceptId>,
        /// What it came from, when it came from something (ADR-0104).
        source: Option<TaskSource>,
        /// How it comes round again, when it does (ADR-0211): rent on the
        /// 1st, a recharge every 28 days, medicine three times a day for
        /// five days. Its first time is `due`, or `planned` when it has no
        /// due. **Absent keeps what the task had**: surfaces older than
        /// schema 43 write `TaskSet` without it, and an edit there must not
        /// quietly turn a series into one task. A series is ended by its own
        /// `ends`, or by `TaskDropped`.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        repeat: Option<Repeat>,
    },
    /// A task was done, or turned out not to be. On a repeating task, one
    /// time of it was done, and the next comes round (ADR-0211).
    TaskDone {
        /// Which task.
        task: TaskId,
        /// Done, or not done after all.
        done: bool,
        /// Which time of a repeating task this was for: the due (or planned)
        /// time the surface showed. Two devices ticking the same time are one
        /// tick, not two, because the second names a time that has already
        /// moved on. Absent from surfaces older than schema 43, and then the
        /// tick is for whichever time is current (ADR-0211).
        #[serde(default, skip_serializing_if = "Option::is_none")]
        occurrence: Option<Timestamp>,
    },
    /// A task was taken off the list. A retraction: its history stays.
    TaskDropped {
        /// Which task.
        task: TaskId,
    },

    // ---- Words to listen for (ADR-0104) ----
    /// The words and short phrases the reader wants found in what they
    /// record and keep. The whole list, superseding the last; absence is no
    /// words.
    KeywordsSet {
        /// The words, as the reader wrote them.
        words: Vec<String>,
    },

    // ---- Where the reader says they drift (ADR-0099) ----
    /// The reader allowed, changed or withdrew the browser noticing time spent
    /// on the places they named as where they drift.
    ///
    /// **Its own grant, never [`OpKind::WatchingAllowed`].** The browser asks
    /// for that one in the words "idle to active, nothing else", and letting it
    /// also mean "which sites you are on" is the widening ADR-0057 forbids.
    ///
    /// **The whole setting, superseding the last**, as [`OpKind::RoutineSet`]
    /// is: which places, and after how long. Absence is off, as with every
    /// consent here. The time spent on a place is never an op - it lives in the
    /// browser for one sitting and then is gone (ADR-0099 section 3).
    DriftingAllowed {
        /// Whether the browser may notice at all.
        granted: bool,
        /// Hosts the reader named, as the core normalised them
        /// (`youtube.com`): lowercase, no scheme, no path, no `www.`. A host
        /// matches its own subdomains. At most twelve.
        places: Vec<String>,
        /// Minutes on those places in one sitting before a notice may come.
        minutes: u32,
    },

    // ---- Signals, one by one (ADR-0141) ----
    /// The reader allowed, or withdrew, the reading of one signal.
    ///
    /// One op for every signal past the first two (`WatchingAllowed` for the
    /// screen's total, sleep through the phone's own grant): each is off until
    /// this says yes, can be taken back, and is auditable a year later (rule
    /// 4). What is read is an argument to a query and never an op.
    SignalAllowed {
        /// Which signal.
        signal: Signal,
        /// Whether it may be read.
        allowed: bool,
    },
    /// The reader allowed, or withdrew, something Saekhi does for them
    /// (ADR-0182): telling the people they picked that they are busy, or
    /// sending a text they asked for. What is sent, and to whom, is never an
    /// op: the names are other people's, and an append-only log would keep
    /// them forever.
    ActingAllowed {
        /// What it may do.
        act: Act,
        /// Whether it may.
        allowed: bool,
    },
    /// The reader set a rule for their days, or changed one (ADR-0183): the
    /// last `RuleSet` for a rule is the rule.
    RuleSet {
        /// Which rule.
        rule: RuleId,
        /// The reader's own words for it, to show back to them.
        said: String,
        /// What it asks of the plan.
        kind: Rule,
    },
    /// The reader took a rule away (ADR-0183).
    RuleDropped {
        /// Which rule.
        rule: RuleId,
    },
    /// The reader allowed, or withdrew, Study mode (ADR-0128): Saekhi may
    /// make the phone quiet for a study block the reader planned, **when they
    /// tap Start** - never unplanned, never on its own - until the block ends
    /// or they end it from the notification it always shows.
    ///
    /// Android's Do Not Disturb access is the phone's half; this is the
    /// reader's, so it defaults to no, can be taken back, and is in the log.
    FocusAllowed {
        /// Whether Study mode may be offered.
        granted: bool,
    },
    /// The reader allowed, or withdrew, their own AI wording an answer to a
    /// question asked of what they kept (ADR-0143): only the passages the
    /// answer cites are sent, to the provider whose key they saved, and only
    /// when they tap. Defaults to no; the retrieval answer needs no grant.
    AskingAllowed {
        /// Whether cited passages may be lent to the reader's own AI.
        granted: bool,
    },

    // ---- The shape of Today (ADR-0081) ----
    /// The reader said which bands they want on Today, in which order.
    ///
    /// **The whole composition, not one band.** A layout is one decision, so a
    /// later op supersedes an earlier one entirely - the same shape as
    /// [`OpKind::RoutineSet`]. One op per band would mean reading "what is on
    /// Today" required folding an on/off history *and* an order, and two
    /// devices reordering independently would be a merge with no right answer.
    ///
    /// Absence is the default composition, which is what Today has always
    /// drawn. The hero, the lead and the foot are never in this list: they are
    /// the screen's spine and cannot be turned off (ADR-0081 section 2).
    ///
    /// **Since ADR-0195 an op carries the setup it started from**, and only an
    /// op with one shapes the new Today: an op without one was written for
    /// the old Today's bands and is ignored, so a reader who touched the old
    /// switch in September does not get a strange new Today.
    TodayComposed {
        /// The bands wanted, in draw order.
        bands: Vec<Band>,
        /// The setup the list started from (ADR-0195): a tap on a setup
        /// writes its bands, and a switch or a drag writes the whole list
        /// again with the same setup. Left out of the encoding when absent,
        /// so an op written before schema 39 re-encodes byte for byte.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        setup: Option<Setup>,
        /// The sections drawn as tiles (ADR-0195 §6), each one also in
        /// `bands`; every other section draws as rows. Written whole with
        /// the list every time, so a tap on a setup writes the setup's own
        /// tiles. Left out of the encoding when empty, so an op written
        /// before schema 39 re-encodes byte for byte.
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        tiles: Vec<Band>,
    },

    // ---- Ward, the butler (ADR-0138) ----
    /// How the butler is to be: its name, whether it speaks first, and when.
    ///
    /// **The whole setting, superseding the last**, as [`OpKind::RoutineSet`]
    /// is. Until the first one, the butler never speaks first - a reader who
    /// never said when hears nothing (ADR-0103 section 5).
    ButlerSet {
        /// What the reader calls it. `Ward` until they rename it.
        name: String,
        /// Whether it may speak first at all. False keeps the brief on Today
        /// and sends nothing.
        speaks: bool,
        /// The morning brief, in local minutes past midnight; `None` is off.
        ///
        /// Local for the reason [`OpKind::RoutineSet::hour`] is: "half past
        /// seven" is a fact about a life, not an instant.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        morning: Option<u16>,
        /// The evening look-back, likewise.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        evening: Option<u16>,
    },
    /// The reader said how the day felt, with one tap.
    ///
    /// Their own answer, never inferred. Read for one thing only - the next
    /// day's size (ADR-0138 section 3) - and never drawn as a chart, an
    /// average or a streak.
    MoodNoted {
        /// The answer.
        mood: Mood,
    },
    /// A nudge the butler sent has been and gone, and whether the reader came.
    ///
    /// **About the app, not the person** (ADR-0138 section 5): nothing is read
    /// from the phone to write it, it carries no content, and it exists only
    /// for nudges the reader turned on. It is what the learning limit counts.
    NudgeHeard {
        /// Which kind of nudge.
        kind: NudgeKind,
        /// When it fired.
        sent: Timestamp,
        /// Whether the reader opened the app from it.
        opened: bool,
    },

    // ---- Life around the studying (ADR-0145) ----
    /// The reader's exercise plan: what kind, how many sessions a week, how
    /// long each is, and the local window sessions may sit in (the gym's
    /// hours, or the reader's own).
    ///
    /// **The whole plan, superseding the last**, as [`OpKind::RoutineSet`]
    /// is. `per_week` of 0 clears it. Where in the week each session goes is
    /// never stored: it is the core's answer, re-placed when one is missed.
    ExercisePlanSet {
        /// What kind of exercise.
        kind: ExerciseKind,
        /// Sessions a week.
        per_week: u8,
        /// Minutes a session.
        minutes: u16,
        /// The earliest local minute a session may start.
        from: u16,
        /// The latest local minute a session may end.
        until: u16,
        /// Whether sessions are hard (strength or vigorous): kept a day apart
        /// and ended an hour before sleep.
        hard: bool,
    },
    /// The reader did a session, on the local day this op's `at` falls on.
    ExerciseLogged {
        /// How long it was, in minutes.
        minutes: u16,
    },
    /// The reader said today's session will not happen. The core re-places
    /// it; nothing is owed.
    ExerciseSkipped,
    /// A course the reader takes: its name, credits, the attendance it
    /// needs, the final percent aimed for, and the grade point once known.
    ///
    /// **The whole course, superseding the last for its id.** `dropped`
    /// takes it off the list; its classes and marks stay in the log.
    CourseSet {
        /// Which course.
        course: CourseId,
        /// What it is called.
        name: String,
        /// Its credits, for the semester's grade point average.
        credits: u8,
        /// The attendance it needs, in percent (75 is common; colleges differ).
        min_attendance: u8,
        /// The final percent the reader aims for, if they said.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        target: Option<u8>,
        /// The grade point received, out of 10, once known.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        points: Option<u8>,
        /// Whether the reader took it off the list.
        #[serde(default)]
        dropped: bool,
        /// When its classes are in a week, as the reader gave them or kept
        /// them from a timetable (ADR-0146). Empty for a course with no
        /// timetable, which is every course written before schema 25.
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        slots: Vec<ClassSlot>,
        /// Whether it is a class, whose attendance is kept, or something else
        /// the reader does every week - a shift, a standup, coaching, team
        /// practice - that the day is planned around and nobody marks
        /// (ADR-0146). A class for every course written before schema 25.
        #[serde(default, skip_serializing_if = "CourseKind::is_class")]
        kind: CourseKind,
    },
    /// One class of a course, attended or missed, in the reader's own tap.
    ClassMarked {
        /// Which course.
        course: CourseId,
        /// Whether they were there.
        attended: bool,
    },
    /// A mark in one assessment of a course.
    MarkRecorded {
        /// Which course.
        course: CourseId,
        /// What it was: `Mid-sem`, `Quiz 2`.
        label: String,
        /// What was got.
        got: u16,
        /// Out of what.
        out_of: u16,
        /// Its weight in the course's final percent.
        weight: u8,
    },
    /// When a course's next exam is (ADR-0201), so revision can be spread
    /// back from it. Its own op rather than a field on [`OpKind::CourseSet`],
    /// which four writers rewrite whole and any of them would clear. A course
    /// the log does not know ignores it, as a mark does.
    CourseExamSet {
        /// Which course.
        course: CourseId,
        /// When the exam begins: the time said, or local midnight of its
        /// day. `None` clears it.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        at: Option<Timestamp>,
    },
    /// A day the reader is off (ADR-0203): a holiday, a day of leave, a
    /// college closed. On it there are no work hours, no classes kept as
    /// `class` and no study; a weekly slot (the gym, coaching) still stands.
    DayOffSet {
        /// The day, in the reader's own calendar, counted in days from 1
        /// January 1970. Not an instant: Friday 11 December stays that
        /// Friday if the reader's time zone changes.
        date: i64,
        /// Whether it is off. `false` takes it back.
        off: bool,
        /// The reader's offset from UTC, in minutes, when it was said
        /// (ADR-0214): what says when the day begins and ends, so a review
        /// due on it can be asked the day before. `None` on a day off said
        /// before schema 44, which leaves reviews where they fall.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        utc_offset_minutes: Option<i16>,
    },
    // ---- Practice (ADR-0153) ----
    /// A skill the reader practises - guitar, speaking, drawing, a sport -
    /// and how: the hours they are working towards, and the sessions a week
    /// they mean to put in.
    ///
    /// **The whole skill, superseding the last for its id**, as
    /// [`OpKind::CourseSet`] is. `dropped` takes it off the list; its practice
    /// stays in the log, and comes back with it.
    SkillSet {
        /// Which skill.
        skill: SkillId,
        /// What it is called.
        name: String,
        /// The hours worked towards; 0 is the ten thousand hours of mastery.
        target_hours: u32,
        /// Sessions a week the reader means to put in; 0 is none planned.
        per_week: u8,
        /// Minutes a session.
        minutes: u16,
        /// Whether it is off the list.
        dropped: bool,
    },
    /// The reader practised a skill: how long, and what they worked on. `at`
    /// is when the session ended.
    ///
    /// **Hours are never taken away.** A session is a fact; a quiet week cools
    /// the skill's heat, which is read from these, and the hours stay.
    Practised {
        /// Which skill.
        skill: SkillId,
        /// How long, in minutes.
        minutes: u16,
        /// What the session worked on, in the reader's words.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        focus: Option<String>,
        /// What to work on next time, offered when the next session starts.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        next: Option<String>,
        /// A saved lesson - a video or a reel - this time was spent on, when
        /// the reader counted it as practice.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        lesson: Option<CaptureId>,
    },
    /// The reader's answer to "What's in the way?" for a task that keeps
    /// being put off (ADR-0145). Their answer, never inferred.
    ObstacleNoted {
        /// Which task.
        task: TaskId,
        /// What they said is in the way.
        obstacle: Obstacle,
    },
    /// The weekday the reader keeps light, or none.
    LightDaySet {
        /// The day, when there is one.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        day: Option<Weekday>,
    },
    /// When the reader sleeps, in their own answer (ADR-0156): asked on day
    /// one, changeable in Settings.
    ///
    /// **`fixed: false` is an answer too**: "not at a fixed time" asks the
    /// core to work their hours out from the nights the phone reports, which
    /// it also does when nothing was said. `bed` and `wake` are local minutes
    /// past midnight, as `RoutineSet`'s hour is: a fact about a person's life,
    /// not a moment. Ignored when `fixed` is false. **The whole answer,
    /// superseding the last.**
    SleepSet {
        /// Whether they go to bed and wake around the same time most days.
        fixed: bool,
        /// When they go to bed, local minutes past midnight (0-1439).
        bed: u16,
        /// When they wake, local minutes past midnight (0-1439).
        wake: u16,
    },
    /// What fills the reader's days, in their own answer to day one's first
    /// question (ADR-0185): studying, working, both, or something else.
    ///
    /// **The whole answer, superseding the last**, changeable in You. It
    /// starts the app on its own - nobody is turned away for having nothing
    /// to study - and picks the words a surface uses for the reader's day.
    /// Never inferred: a reader who did not answer has no `DaysSaid`.
    DaysSaid {
        /// What fills them.
        days: Days,
    },
    /// When the reader works, in their own answer (ADR-0192): every stretch of
    /// their working week.
    ///
    /// **The whole answer, superseding the last.** An empty list is an
    /// answer too - "no fixed hours" - and a log with no `WorkHoursSet` was
    /// never asked. A slot may run past midnight, so a night shift is one
    /// slot; a day may hold several, so a split shift is two. Work hours are
    /// a stretch the day is planned around, never a block, and never a busy
    /// stretch for messages (ADR-0182).
    WorkHoursSet {
        /// Each stretch of the working week.
        slots: Vec<WorkSlot>,
    },
    /// The reader said "Not now" to something Saekhi prepared for their
    /// go-ahead (ADR-0157). It is not offered again: a refusal is
    /// remembered, as every curated suggestion's is.
    OfferDeclined {
        /// The offer's key, as the core made it: `note:<id>:<line>`,
        /// `class:<course>:<day>`, `practise:<skill>:<monday>`, `sleep:..`.
        offer: String,
    },
    /// The reader allowed, changed or stopped a nudge after a stretch in one
    /// app (ADR-0157, "stop the scroll"). A consent as much as a setting
    /// (rule 4): off until this says otherwise, and the apps are theirs to
    /// name. `minutes` of 0 is off.
    ScrollWatchSet {
        /// Minutes in one app before the nudge.
        minutes: u16,
        /// The apps watched, by the name the phone gives them.
        apps: Vec<String>,
    },

    // ---- Goals (ADR-0167) ----
    /// A goal the reader set: what it is, what it is measured by, how much a
    /// week. Written whole each time, as a skill is; `dropped` takes it off.
    /// Not [`OpKind::GoalSet`], which is an exam's date (ADR-0002).
    WeeklyGoalSet {
        /// Which goal.
        goal: GoalId,
        /// What it is, in the reader's words: *Guitar, 50 hours by March*.
        title: String,
        /// What it is measured by - a skill's practice, the exercise plan's
        /// sessions, study days, or times the reader says they did it.
        toward: GoalToward,
        /// How much a week the reader means: minutes for a skill, sessions
        /// for exercise, days for study, times for their own.
        per_week: u16,
        /// When it is for, if it has a date.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        by: Option<Timestamp>,
        /// Whether it is off the list. What was done toward it stays.
        dropped: bool,
    },
    /// The reader did their own goal once (ADR-0167), in their own tap. Only
    /// for [`GoalToward::Own`]: the others are read from what the log
    /// already holds.
    WeeklyGoalLogged {
        /// Which goal.
        goal: GoalId,
    },

    // ---- Spending (ADR-0168) ----
    /// The reader spent money, in their own words or taps: *spent 120 on
    /// lunch*. Never read from a notification or a statement
    /// (`dec-spending-log`). The op's own id names the spend, for
    /// [`OpKind::SpendDropped`].
    Spent {
        /// How much, in the currency's smallest unit: paise for rupees.
        minor: u32,
        /// The currency, as its three-letter code: `INR`.
        currency: String,
        /// What it was on, in the reader's words: *lunch*.
        on: String,
        /// What kind of spending it is.
        kind: SpendKind,
    },
    /// A spend taken back - logged by mistake, or twice. What it names is
    /// the [`OpKind::Spent`] op's own id.
    SpendDropped {
        /// The id of the `Spent` op.
        spent: OpId,
    },
    // ---- Food and water (ADR-0171) ----
    /// The reader drank water, in their own tap or words: glasses of about
    /// 250 ml. A negative count takes glasses back - a tap too many - and a
    /// day's count never falls below zero. Never read from a device.
    WaterLogged {
        /// Glasses added, or taken back when negative.
        glasses: i8,
    },
    /// The reader ate a meal, or said they skipped it. The latest for that
    /// meal on that day is the one that stands.
    MealLogged {
        /// Which meal.
        meal: Meal,
        /// Whether it was eaten; false is skipped.
        ate: bool,
    },
    /// Glasses a day the reader means to drink, if they say; 0 is none.
    /// Saekhi sets no number of its own: what is right is the reader's to
    /// decide, not a rule the app imposes.
    WaterGoalSet {
        /// Glasses a day.
        glasses: u8,
    },

    /// How much the reader means to spend in a week, if they say (ADR-0168).
    /// `minor` of 0 is no budget.
    SpendBudgetSet {
        /// How much a week, in the currency's smallest unit.
        minor: u32,
        /// The currency, as its three-letter code.
        currency: String,
    },

    // ---- Metering ----
    /// An AI call was made on this user's behalf.
    ///
    /// Free-tier accounting rides on the op log rather than a separate ledger,
    /// so usage history and undo work the way everything else does.
    AiCallMade {
        /// What it was for.
        purpose: AiPurpose,
        /// Tokens sent.
        tokens_in: u32,
        /// Tokens returned.
        tokens_out: u32,
    },
}

/// What an op is *about*.
///
/// Exists to make the enum extensible safely. [`OpKind::category`] matches
/// exhaustively with no wildcard, so **adding a variant to [`OpKind`] will not
/// compile until it has been categorised** - which forces whoever adds it to
/// think about where it belongs, instead of it slipping in and being silently
/// ignored by every projection.
///
/// It also earns its keep at runtime: the activity log groups by this, undo
/// batches by it, and metering filters on it.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Category {
    /// Saving and triaging source material.
    Capture,
    /// Marking up something already saved.
    Annotation,
    /// Writing something of one's own.
    Authoring,
    /// Claims about how concepts relate.
    Knowledge,
    /// Review items and their history.
    Learning,
    /// What the user is preparing for.
    Intent,
    /// Which features have been volunteered.
    Disclosure,
    /// Showing up. The passive activity record.
    Activity,
    /// Who else is here, and what they may see. The only ops in the log that
    /// are about somebody other than its author. See ADR-0100 §7.
    Company,
    /// Resources spent on the user's behalf.
    Metering,
}

impl OpKind {
    /// What this op is about.
    ///
    /// **Deliberately has no wildcard arm.** That is the whole point: a new
    /// variant breaks this match, and the compiler error is the prompt to go
    /// and decide which projections should care. See ADR-0007.
    pub fn category(&self) -> Category {
        match self {
            // A reminder is about one saved thing and means nothing without it,
            // so it files with captures rather than with `Intent` - which is
            // what the reader is preparing for, at the scale of an exam, and
            // not which page they want back on Thursday.
            OpKind::CaptureSaved { .. }
            | OpKind::CaptureTriaged { .. }
            | OpKind::CaptureRead { .. }
            | OpKind::ReminderSet { .. }
            | OpKind::ReminderCleared { .. } => Category::Capture,

            OpKind::HighlightAdded { .. } | OpKind::HighlightRemoved { .. } => {
                Category::Annotation
            }

            // Pinning and archiving are the reader arranging what they wrote,
            // which is still authoring: nothing here is about what they know.
            OpKind::NoteCreated { .. }
            | OpKind::NoteTitled { .. }
            | OpKind::BlockUpserted { .. }
            | OpKind::BlockRemoved { .. }
            | OpKind::NotePinned { .. }
            | OpKind::NoteArchived { .. }
            // What the reader says their own words mean (ADR-0111).
            | OpKind::DateHidden { .. } => Category::Authoring,

            OpKind::ConceptTouched { .. }
            | OpKind::EdgeAsserted { .. }
            | OpKind::EdgeRetracted { .. }
            | OpKind::ConceptDeclared { .. } => Category::Knowledge,

            OpKind::CardCreated { .. }
            | OpKind::CardReviewed { .. }
            | OpKind::CardSuspended { .. } => Category::Learning,

            OpKind::ExamChosen { .. }
            | OpKind::ExamDropped { .. }
            | OpKind::GoalSet { .. }
            | OpKind::RoutineSet { .. }
            | OpKind::ToneChosen { .. }
            | OpKind::WatchingAllowed { .. }
            | OpKind::ObservingAllowed { .. }
            | OpKind::AdaptingAllowed { .. }
            // Both are the reader saying how they want to be treated, which is
            // what `Intent` is. `CatchingAllowed` sits beside the other three
            // consents; `TodayComposed` beside `ToneChosen`, which is also a
            // statement about how the app should present itself rather than
            // about anything the reader knows.
            | OpKind::CatchingAllowed { .. }
            // A consent, like the four above it: the reader saying what may
            // be done with what is theirs.
            | OpKind::ConnectorAllowed { .. }
            // And so is this: where the reader says they drift, and that the
            // browser may tell them.
            | OpKind::DriftingAllowed { .. }
            // A consent, beside the others (ADR-0141).
            | OpKind::SignalAllowed { .. }
            // Consent to act on the reader's behalf (ADR-0182).
            | OpKind::ActingAllowed { .. }
            // How the reader wants their days treated (ADR-0183).
            | OpKind::RuleSet { .. }
            | OpKind::RuleDropped { .. }
            | OpKind::FocusAllowed { .. }
            | OpKind::AskingAllowed { .. }
            // A consent and its setting (ADR-0157).
            | OpKind::ScrollWatchSet { .. }
            // What the reader means to do, and the words they want found:
            // both are the reader saying how their time and their attention
            // should be treated.
            | OpKind::TaskSet { .. }
            | OpKind::TaskDone { .. }
            | OpKind::TaskDropped { .. }
            | OpKind::KeywordsSet { .. }
            | OpKind::TodayComposed { .. }
            // How the reader wants the butler to be, and their answer to it:
            // both statements about how they want to be treated.
            | OpKind::ButlerSet { .. }
            | OpKind::MoodNoted { .. }
            // How the reader wants their week treated (ADR-0145).
            | OpKind::ExercisePlanSet { .. }
            | OpKind::CourseSet { .. }
            | OpKind::CourseExamSet { .. }
            | OpKind::DayOffSet { .. }
            | OpKind::SkillSet { .. }
            | OpKind::ObstacleNoted { .. }
            | OpKind::LightDaySet { .. }
            | OpKind::SleepSet { .. }
            | OpKind::DaysSaid { .. }
            | OpKind::WorkHoursSet { .. }
            | OpKind::WeeklyGoalSet { .. }
            | OpKind::SpendBudgetSet { .. }
            | OpKind::WaterGoalSet { .. }
            | OpKind::OfferDeclined { .. } => Category::Intent,

            OpKind::FeatureOffered { .. }
            | OpKind::FeatureDismissed { .. }
            | OpKind::FeatureEnabled { .. }
            | OpKind::NoticeShown { .. }
            | OpKind::SuggestionFollowed { .. }
            // What the app said and whether it was heard, as `NoticeShown`.
            | OpKind::NudgeHeard { .. } => Category::Disclosure,

            OpKind::PartnerPinned { .. }
            | OpKind::PartnerReleased { .. }
            | OpKind::SharingAllowed { .. } => Category::Company,

            OpKind::SessionStarted
            | OpKind::SessionEnded
            | OpKind::PlaceVisited { .. }
            | OpKind::ReviewLeft { .. }
            // What the reader did, in their own taps (ADR-0145).
            | OpKind::ExerciseLogged { .. }
            | OpKind::ExerciseSkipped
            | OpKind::ClassMarked { .. }
            | OpKind::MarkRecorded { .. }
            | OpKind::Practised { .. }
            | OpKind::WeeklyGoalLogged { .. }
            | OpKind::Spent { .. }
            | OpKind::SpendDropped { .. }
            | OpKind::WaterLogged { .. }
            | OpKind::MealLogged { .. } => Category::Activity,

            OpKind::AiCallMade { .. } => Category::Metering,
        }
    }

    /// Where this kind sits among ops that share a millisecond (ADR-0067).
    ///
    /// `0` brings something into being; `1` is everything else. `review_ops`
    /// writes a curated card's creation and its first review at one instant, as
    /// `x~new` and `x`, and ids alone sort `x` first. `Knowledge` drops a review
    /// of a card it has not seen, so ordered by id the reader's first answer to
    /// every curated card vanished on the first refold.
    ///
    /// **No wildcard arm**, for the reason [`OpKind::category`] has none: a new
    /// kind that brings something into being has to say so.
    pub fn fold_rank(&self) -> u8 {
        match self {
            // A concept of the reader's own is usually declared in the same
            // gesture as the first card about it. Both bring something into
            // being, so neither is ordered behind the other's follow-ups.
            OpKind::CaptureSaved { .. }
            | OpKind::NoteCreated { .. }
            | OpKind::CardCreated { .. }
            | OpKind::ConceptDeclared { .. }
            // Written in the same gesture as its first "done" when a reader
            // adds a thing they have already finished.
            | OpKind::TaskSet { .. }
            // A course is set in the same gesture as its first class, and a
            // goal of the reader's own as the first time they did it.
            | OpKind::CourseSet { .. }
            | OpKind::WeeklyGoalSet { .. }
            // A rule is taken away by naming it (ADR-0183).
            | OpKind::RuleSet { .. }
            // A spend is taken back by naming it, so it comes first.
            | OpKind::Spent { .. } => 0,

            // A highlight is created, but always inside a capture, so it ranks
            // with what acts on one. Adding and removing the same highlight in
            // one millisecond is not something a person does.
            OpKind::CaptureTriaged { .. }
            | OpKind::CaptureRead { .. }
            | OpKind::ReminderSet { .. }
            | OpKind::ReminderCleared { .. }
            | OpKind::HighlightAdded { .. }
            | OpKind::HighlightRemoved { .. }
            | OpKind::NoteTitled { .. }
            | OpKind::BlockUpserted { .. }
            | OpKind::BlockRemoved { .. }
            | OpKind::NotePinned { .. }
            | OpKind::NoteArchived { .. }
            | OpKind::DateHidden { .. }
            | OpKind::ConceptTouched { .. }
            | OpKind::EdgeAsserted { .. }
            | OpKind::EdgeRetracted { .. }
            | OpKind::CardReviewed { .. }
            | OpKind::CardSuspended { .. }
            | OpKind::ExamChosen { .. }
            | OpKind::ExamDropped { .. }
            | OpKind::GoalSet { .. }
            | OpKind::WeeklyGoalLogged { .. }
            | OpKind::SpendDropped { .. }
            | OpKind::SpendBudgetSet { .. }
            | OpKind::WaterLogged { .. }
            | OpKind::MealLogged { .. }
            | OpKind::WaterGoalSet { .. }
            | OpKind::RoutineSet { .. }
            | OpKind::ToneChosen { .. }
            | OpKind::WatchingAllowed { .. }
            | OpKind::ObservingAllowed { .. }
            | OpKind::AdaptingAllowed { .. }
            | OpKind::CatchingAllowed { .. }
            | OpKind::ConnectorAllowed { .. }
            | OpKind::DriftingAllowed { .. }
            | OpKind::SignalAllowed { .. }
            | OpKind::ActingAllowed { .. }
            | OpKind::RuleDropped { .. }
            | OpKind::FocusAllowed { .. }
            | OpKind::AskingAllowed { .. }
            | OpKind::TaskDone { .. }
            | OpKind::TaskDropped { .. }
            | OpKind::KeywordsSet { .. }
            | OpKind::TodayComposed { .. }
            | OpKind::ButlerSet { .. }
            | OpKind::MoodNoted { .. }
            | OpKind::NudgeHeard { .. }
            | OpKind::FeatureOffered { .. }
            | OpKind::FeatureDismissed { .. }
            | OpKind::FeatureEnabled { .. }
            | OpKind::NoticeShown { .. }
            | OpKind::SuggestionFollowed { .. }
            | OpKind::PartnerPinned { .. }
            | OpKind::PartnerReleased { .. }
            | OpKind::SharingAllowed { .. }
            | OpKind::SessionStarted
            | OpKind::SessionEnded
            | OpKind::PlaceVisited { .. }
            | OpKind::ReviewLeft { .. }
            | OpKind::ExercisePlanSet { .. }
            | OpKind::ExerciseLogged { .. }
            | OpKind::ExerciseSkipped
            | OpKind::ClassMarked { .. }
            | OpKind::MarkRecorded { .. }
            | OpKind::CourseExamSet { .. }
            | OpKind::DayOffSet { .. }
            | OpKind::SkillSet { .. }
            | OpKind::Practised { .. }
            | OpKind::ObstacleNoted { .. }
            | OpKind::LightDaySet { .. }
            | OpKind::SleepSet { .. }
            | OpKind::DaysSaid { .. }
            | OpKind::WorkHoursSet { .. }
            | OpKind::OfferDeclined { .. }
            | OpKind::ScrollWatchSet { .. }
            | OpKind::AiCallMade { .. } => 1,
        }
    }

    /// Whether this op stays on the device that recorded it, and never
    /// crosses the link to another of the reader's devices.
    ///
    /// The owner's rule, 5 Dec 2026 (`dec-consents-stay-on-device`): **a
    /// switch that lets a device read or act stays on the device; learning
    /// settings carry over.** A grant is given to one device, in front of what
    /// that device can do - screen time on this phone, the clipboard on this
    /// phone, Study mode on this phone, the sites in this browser - and a
    /// second phone joined later has asked for none of it. Carried across, a
    /// browser's "idle to active, nothing else" would have switched on a
    /// phone's screen-time reading, which is the widening ADR-0057 forbids.
    ///
    /// The op is still an op: it stays in its own device's log, auditable a
    /// year later (rule 4). Only the link leaves it out - `brain_wire::link`
    /// neither sends nor takes one. Observing, Adapting, Asking and Sharing
    /// are learning or disclosure settings about the reader, and carry over.
    ///
    /// Not a schema change: no op's shape moves, and an older build that sends
    /// one is simply not taken.
    ///
    /// **No wildcard arm**, for the reason [`OpKind::category`] has none: a new
    /// switch has to say whether it stays.
    pub fn stays_on_device(&self) -> bool {
        match self {
            // Signals from outside the app: screen time, other apps (I-20).
            OpKind::WatchingAllowed { .. }
            // Noticing what was made elsewhere on this phone (ADR-0080).
            | OpKind::CatchingAllowed { .. }
            // Each signal past the first two (ADR-0141).
            | OpKind::SignalAllowed { .. }
            // What Saekhi does on the reader's behalf (ADR-0182).
            | OpKind::ActingAllowed { .. }
            // Study mode makes this phone quiet (ADR-0128).
            | OpKind::FocusAllowed { .. }
            // The browser noticing time on named sites (ADR-0099).
            | OpKind::DriftingAllowed { .. }
            // An AI app connected to this device reading part of it (ADR-0089).
            | OpKind::ConnectorAllowed { .. } => true,

            OpKind::CaptureSaved { .. }
            | OpKind::CaptureTriaged { .. }
            | OpKind::ReminderSet { .. }
            | OpKind::ReminderCleared { .. }
            | OpKind::CaptureRead { .. }
            | OpKind::HighlightAdded { .. }
            | OpKind::HighlightRemoved { .. }
            | OpKind::NoteCreated { .. }
            | OpKind::NoteTitled { .. }
            | OpKind::BlockUpserted { .. }
            | OpKind::BlockRemoved { .. }
            | OpKind::NotePinned { .. }
            | OpKind::NoteArchived { .. }
            | OpKind::DateHidden { .. }
            | OpKind::ConceptTouched { .. }
            | OpKind::EdgeAsserted { .. }
            | OpKind::EdgeRetracted { .. }
            | OpKind::ConceptDeclared { .. }
            | OpKind::CardCreated { .. }
            | OpKind::CardReviewed { .. }
            | OpKind::CardSuspended { .. }
            | OpKind::ExamChosen { .. }
            | OpKind::ExamDropped { .. }
            | OpKind::GoalSet { .. }
            | OpKind::FeatureOffered { .. }
            | OpKind::FeatureDismissed { .. }
            | OpKind::FeatureEnabled { .. }
            | OpKind::RoutineSet { .. }
            | OpKind::ToneChosen { .. }
            // How the reader studies, noticed on the app's own screens; whether
            // the plan adapts to it; whether their own AI may word an answer;
            // what the party may see. Settings about the reader, not switches
            // on what one device may read or do: they carry over.
            | OpKind::ObservingAllowed { .. }
            | OpKind::AdaptingAllowed { .. }
            | OpKind::AskingAllowed { .. }
            | OpKind::SharingAllowed { .. }
            | OpKind::SuggestionFollowed { .. }
            | OpKind::NoticeShown { .. }
            | OpKind::PartnerPinned { .. }
            | OpKind::PartnerReleased { .. }
            | OpKind::SessionStarted
            | OpKind::SessionEnded
            | OpKind::PlaceVisited { .. }
            | OpKind::ReviewLeft { .. }
            | OpKind::TaskSet { .. }
            | OpKind::TaskDone { .. }
            | OpKind::TaskDropped { .. }
            | OpKind::KeywordsSet { .. }
            | OpKind::RuleSet { .. }
            | OpKind::RuleDropped { .. }
            | OpKind::TodayComposed { .. }
            | OpKind::ButlerSet { .. }
            | OpKind::MoodNoted { .. }
            | OpKind::NudgeHeard { .. }
            | OpKind::ExercisePlanSet { .. }
            | OpKind::ExerciseLogged { .. }
            | OpKind::ExerciseSkipped
            | OpKind::CourseSet { .. }
            | OpKind::CourseExamSet { .. }
            | OpKind::DayOffSet { .. }
            | OpKind::ClassMarked { .. }
            | OpKind::MarkRecorded { .. }
            | OpKind::SkillSet { .. }
            | OpKind::Practised { .. }
            | OpKind::ObstacleNoted { .. }
            | OpKind::LightDaySet { .. }
            | OpKind::SleepSet { .. }
            | OpKind::DaysSaid { .. }
            // When the reader works is a fact about their week, as their
            // timetable is: the laptop plans around it too (ADR-0192).
            | OpKind::WorkHoursSet { .. }
            | OpKind::OfferDeclined { .. }
            // A nudge after a stretch in one app (ADR-0157). It lets the phone
            // notice time spent in other apps, but the owner's list of seven
            // does not name it, so it carries over until they say otherwise:
            // whether it stays is their call, not this match's.
            | OpKind::ScrollWatchSet { .. }
            | OpKind::WeeklyGoalSet { .. }
            | OpKind::WeeklyGoalLogged { .. }
            | OpKind::Spent { .. }
            | OpKind::SpendDropped { .. }
            | OpKind::WaterLogged { .. }
            | OpKind::MealLogged { .. }
            | OpKind::WaterGoalSet { .. }
            | OpKind::SpendBudgetSet { .. }
            | OpKind::AiCallMade { .. } => false,
        }
    }

    /// Whether this op supersedes an earlier one rather than adding something.
    ///
    /// Nothing is ever deleted (invariant I-1), so "undo" means "find the op
    /// that took something back". Grouping these makes an undo stack possible
    /// without any new storage.
    pub fn is_retraction(&self) -> bool {
        matches!(
            self,
            OpKind::HighlightRemoved { .. }
                | OpKind::BlockRemoved { .. }
                | OpKind::EdgeRetracted { .. }
                | OpKind::CardSuspended { .. }
                | OpKind::ExamDropped { .. }
                | OpKind::FeatureDismissed { .. }
                | OpKind::PartnerReleased { .. }
                | OpKind::TaskDropped { .. }
        )
    }
}

/// What a task came from (ADR-0104).
#[derive(Clone, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case", tag = "from")]
pub enum TaskSource {
    /// A line of a note - a lecture transcript, usually - that the reader
    /// wants to come back to. The line is carried, not only pointed at, so
    /// the task still says what it was about after the note is edited.
    Note {
        /// The note.
        note: NoteId,
        /// The line, as it was when the task was made.
        line: String,
    },
    /// Someone the reader means to get back to (ADR-0194): who, and for the
    /// screens, which app and when they wrote. **Never what they wrote** -
    /// a message stays on the phone for a day (ADR-0182) - and kept only
    /// when the reader taps *Reply later* or says it to Ask.
    Reply {
        /// The name as the notification showed it, or as the reader typed or
        /// said it.
        person: String,
        /// The app they wrote on, as the phone names it, when Saekhi saw the
        /// message.
        #[serde(default)]
        app: Option<String>,
        /// When they wrote, when Saekhi saw the message.
        #[serde(default)]
        wrote: Option<Timestamp>,
        /// Where the reader added them from.
        #[serde(default)]
        via: ReplyVia,
    },
    /// Someone who owes the reader something (ADR-0202): *Arjun owes me the
    /// deck by Thursday*. The task's title is the question its day asks,
    /// *Did Arjun send the deck?*, and ticking it means it came. Never
    /// placed as the reader's own work, and rung once on its day.
    Owed {
        /// The name as the reader typed or said it. Nothing about them is
        /// read from anywhere else.
        person: String,
    },
}

/// How a task comes round again (ADR-0211).
///
/// The rule, not the dates: each time is derived from the task's first time,
/// the rule and the ticks so far, so a rebuild gives the same dates (I-2).
#[derive(Clone, PartialEq, Eq, Debug, Serialize, Deserialize)]
pub struct Repeat {
    /// The rhythm.
    pub every: Every,
    /// Whether the next time counts from when the last was done - a 28-day
    /// recharge, a daily habit, a dose of medicine, where a missed time is
    /// not owed twice - rather than from when it was due, as rent is: each
    /// month of it is owed, so a late tick moves on by one month only.
    #[serde(default)]
    pub from_done: bool,
    /// When the series stops, if it does.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub ends: Option<Ends>,
    /// The reader's offset from UTC when it was set, in minutes. The local
    /// calendar its days are counted in - the 1st, a Monday, 8 in the
    /// morning - is fixed by the op, so every replay reads the same days.
    pub utc_offset_minutes: i16,
}

/// The rhythm of a repeat (ADR-0211).
#[derive(Clone, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case", tag = "kind")]
pub enum Every {
    /// Every day, at these minutes after local midnight - several for
    /// medicine. Empty: at the time of day it was first due.
    Day {
        /// Minutes after local midnight, in any order.
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        at: Vec<u16>,
    },
    /// On these weekdays, one bit each: Monday 1, Tuesday 2, ... Sunday 64.
    /// None set: the weekday it was first due.
    Week {
        /// The weekdays, as bits.
        days: u8,
    },
    /// On one day of the month, every `months` months - 12 is yearly, for a
    /// birthday. A day the month lacks (the 31st in April) falls on its
    /// last day.
    Month {
        /// The day of the month, 1 to 31. 0: the day it was first due.
        day: u8,
        /// How many months apart, 1 to 12. 0 is read as 1.
        #[serde(default)]
        months: u8,
    },
    /// Every this many days.
    Days {
        /// Days apart, at least 1.
        n: u16,
    },
}

/// When a repeat stops (ADR-0211).
#[derive(Clone, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case", tag = "kind")]
pub enum Ends {
    /// After it has been done this many times.
    After {
        /// How many times in all.
        times: u16,
    },
    /// No time after this instant: *for five days*, *until 20 December*.
    On {
        /// The last instant a time may fall on.
        at: Timestamp,
    },
}

/// Where the reader added someone to get back to (ADR-0194).
#[derive(Clone, Copy, PartialEq, Eq, Debug, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ReplyVia {
    /// *While you were busy*: they wrote during a class, the gym, a busy
    /// hour or the sleep hours.
    Busy,
    /// The same, and Saekhi had already sent them the reader's busy reply.
    Told,
    /// A message the reader shared in.
    Shared,
    /// What the reader said to Ask: *"reply to Aman tonight"*.
    #[default]
    Said,
}

impl ReplyVia {
    /// The word both boundaries use for it.
    pub fn word(self) -> &'static str {
        match self {
            ReplyVia::Busy => "busy",
            ReplyVia::Told => "told",
            ReplyVia::Shared => "shared",
            ReplyVia::Said => "said",
        }
    }

    /// The `via` a word names, or `None` for a word that names none.
    pub fn of(word: &str) -> Option<ReplyVia> {
        match word {
            "busy" => Some(ReplyVia::Busy),
            "told" => Some(ReplyVia::Told),
            "shared" => Some(ReplyVia::Shared),
            "said" => Some(ReplyVia::Said),
            _ => None,
        }
    }
}

/// Where a reader's own concepts live (ADR-0090).
///
/// A prefix no syllabus uses, so a concept a reader declared can never collide
/// with one a bundle ships, and the Atlas files every one of them in one
/// district of their own: `yours/topics`.
pub const OWN_CONCEPTS: &str = "yours/";

/// Whether a concept is one a reader declared, rather than one content ships.
pub fn is_own_concept(concept: &ConceptId) -> bool {
    concept.as_str().starts_with(OWN_CONCEPTS)
}

/// What kind of thing a capture is.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CaptureKind {
    /// A readable web page.
    Article,
    /// A video, usually with a transcript.
    Video,
    /// A PDF.
    Pdf,
    /// A selected passage rather than a whole page.
    Selection,
    /// A link saved without its content.
    Bookmark,
    /// An image the user kept - a screenshot of a question, a page of a book.
    ///
    /// Has no word count and never will, so `Item::minutes` reports `None` for
    /// one rather than inventing a reading time. A companion suggesting one has
    /// to say "a couple of minutes" from the kind, not from the content.
    Screenshot,
}

/// Where a capture sits in the queue.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TriageState {
    /// Newly saved, not yet dealt with.
    Inbox,
    /// Deliberately deferred.
    Later,
    /// Done with, kept for reference.
    Archived,
}

/// How a range is found again after the page re-renders.
///
/// A character offset breaks the moment a page changes. Quoting the text with
/// its surrounding context survives, which is why the W3C annotation model
/// works this way.
#[derive(Clone, PartialEq, Eq, Debug, Serialize, Deserialize)]
pub struct TextAnchor {
    /// The marked text itself.
    pub exact: String,
    /// A little of what came before, to disambiguate repeats.
    pub prefix: String,
    /// A little of what came after.
    pub suffix: String,
    /// Where it was found last time, as a starting guess.
    pub start_hint: u32,
}

/// What a highlight colour means.
///
/// Colours carry meaning rather than decoration, so the same vocabulary can
/// drive scheduling later.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum HighlightColour {
    /// Worth remembering.
    Important,
    /// Not understood yet.
    Confusing,
    /// Already known.
    Known,
}

/// How deeply a concept was engaged with.
///
/// The first two states on the map. Ordering is meaningful: a deeper touch must
/// never be downgraded by a later shallow one.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TouchDepth {
    /// Read it, saved it. Exposure without effort.
    Seen,
    /// Wrote about it in their own words. The first state that predicts recall.
    Encoded,
}

/// What caused a concept to be touched.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
#[serde(tag = "source", rename_all = "snake_case")]
pub enum TouchSource {
    /// Something was saved about it.
    Capture {
        /// The capture.
        capture: CaptureId,
    },
    /// Something was marked in it.
    Highlight {
        /// The highlight.
        highlight: HighlightId,
    },
    /// Something was written about it.
    Block {
        /// The block.
        block: BlockId,
    },
    /// It was read about on a workings page.
    ///
    /// The one source with nothing to point at, deliberately: a workings page
    /// *is* the concept, so carrying an id here would be a field that always
    /// equalled the one beside it. See ADR-0013.
    ///
    /// Only ever `Seen`. Reading an explanation is exposure without effort,
    /// which is the definition of the shallowest touch - a page cannot promote
    /// you past what you did on it.
    Workings,
}

/// The kind of relationship between two concepts.
///
/// Every edge is typed. "These are related" carries no information, and an
/// untyped graph is a decoration rather than a tool.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum EdgeKind {
    /// `from` must be understood before `to`. The edges the roadmap walks.
    Requires,
    /// `from` is a component of `to`.
    PartOf,
    /// `from` illustrates `to`.
    ExampleOf,
    /// `from` and `to` are in tension - worth surfacing, not resolving.
    Contradicts,
}

/// A feature that can be unlocked by the disclosure ladder.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Feature {
    /// Marking passages inside a capture.
    Highlighting,
    /// Turning highlights into review items.
    Flashcards,
    /// The scheduled queue.
    ReviewQueue,
    /// The constellation.
    Map,
    /// The prerequisite-ordered lens on the map.
    RoadmapLens,
    /// "You keep missing this; you may be missing what's underneath it."
    PrerequisiteDiagnosis,
    /// What you are currently forgetting.
    DecayView,
    /// Bulk actions on a full inbox.
    TriageTools,
    /// Saved videos, with timestamped marks.
    WatchQueue,
    /// Links between notes.
    Linking,
    /// Links the system proposes.
    SuggestedLinks,
    /// What you knew a month ago against what you know now.
    ProgressOverTime,
    /// Filtering when more than one subject is live.
    SubjectFilters,
    /// Blank-page recall, graded.
    FreeRecall,
    /// What a second exam shares with the first.
    OverlapView,
    /// A quiet look back at the week, once a week (ADR-0131). Not on the
    /// ladder: a switch the reader turns on, and the latest of
    /// `FeatureEnabled` / `FeatureDismissed` for it decides.
    WeeklyReview,
}

/// Something the reader makes elsewhere on their phone. ADR-0080.
///
/// Three since ADR-0126, and there will not casually be a fourth. Each one is a separate
/// intrusion with a separate system permission and a separate grant, and the
/// bar for adding one is an ADR that says what it sees and what it cannot.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Catch {
    /// A screenshot, the moment it lands in the phone's pictures.
    ///
    /// **Android only, and not by choice**: iOS has no API by which an app can
    /// learn that a screenshot was taken outside itself. Not restricted -
    /// absent. An iPhone reader gets the in-app case and the share sheet.
    Screenshot,
    /// Whatever was last copied.
    ///
    /// **Read when this app comes to the front, and at no other time**, on
    /// both phones, because that is the only thing either operating system
    /// permits: Android 10 restricted the clipboard to the foreground app and
    /// the default keyboard, and iOS 16 made an unprompted read raise a system
    /// dialog. So the grant is real and the reach is the moment the reader
    /// opens us - which is still whatever they copied anywhere.
    Clipboard,
    /// New pictures in the one folder the reader linked - their Screenshots
    /// folder, picked in Android's own folder picker (ADR-0126).
    ///
    /// **Listed only while the app is open and in front**, by name and date;
    /// nothing in it is read, hashed or written until the reader taps Keep on
    /// one. The op never names the folder. Not [`Catch::Screenshot`]: that
    /// grant governed a watcher that no longer exists (ADR-0083), and is never
    /// read as this one.
    Folder,
}

/// A part of what is here that an AI app the reader connected may read.
/// ADR-0089.
///
/// **Two, and the line between them is whose words they are.** What somebody
/// studied is the core's reading of their log; what they wrote is theirs. A
/// third connector is a new disclosure and needs an ADR that says what it
/// carries and what it never does.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Connector {
    /// What the reader has studied: the paths they follow, the concepts they
    /// have met and how well each is held, what is next and what is missing -
    /// by name, and **never** an explanation, a card or any other syllabus
    /// prose. `connect::studied` is the whole specification.
    Studied,
    /// What the reader wrote and kept: their notes as typed, and what they
    /// saved by title and address - **never** the body of a saved page, which
    /// is somebody else's text and may carry instructions.
    Notes,
    /// The reader's day as Saekhi plans it (ADR-0175): today's blocks with
    /// their times, the week ahead a line a day, and what falls due in seven
    /// days - **never** a calendar event's name (Today may show one the
    /// reader allowed; the lent day is planned without it, ADR-0192, I-87)
    /// and never the exam's date, which ADR-0089 refuses as a countdown.
    Day,
}

/// One band on Today that the reader may keep or drop. ADR-0081.
///
/// **Not every section of Today is here.** The hero, the lead and the foot are
/// the screen's spine: the ground it is drawn on, the one display sentence
/// this product exists to say, and the way in. A reader who could hide the
/// capture key would have an app with no door, so they are not offered.
///
/// The order of this enum is the default draw order, and
/// `Composition::DEFAULT` depends on it being the order Today has always used.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Band {
    /// What the core noticed, under the finding.
    Noticed,
    /// The foundations under a diagnosis - what is missing underneath.
    Missing,
    /// What is about to be lost, when there is a date to lose it by.
    Fading,
    /// The rest of today as the core planned it: when, how long, what, and
    /// why (ADR-0103).
    Day,
    /// What is waiting on the reader: a capture that asked to come back.
    Asked,
    /// The inbox, and how long it would take.
    Waiting,
    /// What the reader wrote: pinned notes, then the newest, a few at most
    /// (ADR-0110). After the inbox because what was saved and what was
    /// written are the two halves of one second brain, read in that order.
    Notes,
    /// What to learn next, and why this order.
    Next,
    /// The way into the half nobody assigned.
    Curiosity,

    // ---- The new Today's sections (ADR-0195) ----
    //
    // Appended, so every variant above keeps its place. `Notes` and `Next`
    // above are reused; the other seven above decode and are never offered.
    /// The people the reader means to answer (ADR-0194).
    GetBackTo,
    /// What falls due in the week ahead, and the exam in it (ADR-0193).
    DueSoon,
    /// Attendance, marks and a crowded week coming (M51, M52).
    Timetable,
    /// The reader's goals this week (ADR-0167).
    Goals,
    /// What was spent today (ADR-0168).
    Money,
    /// Today's food and water (ADR-0171).
    FoodWater,
    /// The skills the reader practises (ADR-0153).
    Practice,
    /// One of the reader's own things, back when it matters (ADR-0130).
    ComeBack,
    /// The review queue: how many cards, and how long.
    Review,
}

/// Where Edit Today's list started from (ADR-0195): a preset, not a mode.
///
/// Recorded beside the bands so the screen can say *"Student, changed"* and
/// offer the way back. The bands, not the setup, are what Today draws.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Setup {
    /// Classes, deadlines and the review.
    Student,
    /// People to answer, deadlines, goals.
    Work,
    /// The review, what to learn next, practice.
    Learner,
    /// The day and nothing more: the Today of 7 Dec 2026.
    JustTheDay,
}

/// A place in the app, as far as observing is concerned. ADR-0057.
///
/// Coarse on purpose. "Which sheet, scrolled how far" is a record of somebody's
/// evening; "they open the map most days" is a fact the app can act on.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Place {
    /// What to do right now.
    Today,
    /// The syllabus as a spine.
    Path,
    /// The sky.
    Map,
    /// The person and the switches.
    You,
    /// A review session.
    Review,
    /// Everything saved.
    Library,
    /// The list of notes.
    Notes,
    /// The list of roadmaps.
    Roadmaps,
    /// One concept's page.
    Concept,
    /// One note, open.
    Note,
}

/// How an answer was given. ADR-0057.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AnswerVia {
    /// Revealed and graded by touch.
    Tap,
    /// Said aloud first, then graded.
    Voice,
}

/// What a goal is measured by (ADR-0167).
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum GoalToward {
    /// Minutes of practice toward a skill the reader keeps.
    Skill {
        /// Which skill.
        skill: SkillId,
    },
    /// Sessions of the exercise plan.
    Exercise,
    /// Days with any review or learning in them.
    Study,
    /// Times the reader says they did it ([`OpKind::WeeklyGoalLogged`]).
    Own,
}

/// A meal of the day (ADR-0171).
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Meal {
    /// The morning meal.
    Breakfast,
    /// The midday meal.
    Lunch,
    /// The evening meal.
    Dinner,
}

impl Meal {
    /// Every meal, in the order of a day.
    pub const ALL: [Meal; 3] = [Meal::Breakfast, Meal::Lunch, Meal::Dinner];

    /// The meal's word, as a reader sees it and as the wire spells it.
    pub fn word(self) -> &'static str {
        match self {
            Meal::Breakfast => "breakfast",
            Meal::Lunch => "lunch",
            Meal::Dinner => "dinner",
        }
    }
}

/// What kind of spending a spend is (ADR-0168), read from its words.
#[derive(
    Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Default, Serialize, Deserialize,
)]
#[serde(rename_all = "snake_case")]
pub enum SpendKind {
    /// Meals, snacks, chai, the canteen, a delivery.
    Food,
    /// Autos, cabs, buses, the metro, fuel.
    Travel,
    /// Books, prints, stationery, courses, fees.
    Study,
    /// Films, games, outings, subscriptions for fun.
    Fun,
    /// Clothes, shoes, things bought online.
    Shopping,
    /// Recharges, rent, Wi-Fi, electricity.
    Bills,
    /// Medicine, a doctor, the gym.
    Health,
    /// Anything else.
    #[default]
    Other,
}

impl SpendKind {
    /// Every kind, in the order they are shown.
    pub const ALL: [SpendKind; 8] = [
        SpendKind::Food,
        SpendKind::Travel,
        SpendKind::Study,
        SpendKind::Fun,
        SpendKind::Shopping,
        SpendKind::Bills,
        SpendKind::Health,
        SpendKind::Other,
    ];

    /// The kind's word, as a reader sees it and as the wire spells it.
    pub fn word(self) -> &'static str {
        match self {
            SpendKind::Food => "food",
            SpendKind::Travel => "travel",
            SpendKind::Study => "study",
            SpendKind::Fun => "fun",
            SpendKind::Shopping => "shopping",
            SpendKind::Bills => "bills",
            SpendKind::Health => "health",
            SpendKind::Other => "other",
        }
    }
}

/// What a course on the reader's timetable is (ADR-0146).
#[derive(
    Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Default, Serialize, Deserialize,
)]
#[serde(rename_all = "snake_case")]
pub enum CourseKind {
    /// A class: attendance is kept, and its end asks *were you there?*
    #[default]
    Class,
    /// Something else that happens every week: planned around, never marked.
    Weekly,
}

impl CourseKind {
    /// Whether this is the default, a class.
    pub fn is_class(&self) -> bool {
        *self == CourseKind::Class
    }
}

/// One class of a course in the week's timetable (ADR-0146).
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
pub struct ClassSlot {
    /// The day it is on.
    pub day: Weekday,
    /// When it starts, in local minutes past midnight.
    pub start: u16,
    /// How long it is, in minutes.
    pub minutes: u16,
}

/// One stretch of the reader's working week (ADR-0192).
///
/// The same shape as a [`ClassSlot`] and deliberately not the same type: a
/// class lives inside one day and a shift may not, and a class is marked
/// while work hours never are.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
pub struct WorkSlot {
    /// The day it starts on.
    pub day: Weekday,
    /// When it starts, in local minutes past midnight (0-1439).
    pub start: u16,
    /// How long it is, in minutes (1-960): it may run past midnight.
    pub minutes: u16,
}

/// A day of the week, in the user's own life.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Weekday {
    /// Monday.
    Mon,
    /// Tuesday.
    Tue,
    /// Wednesday.
    Wed,
    /// Thursday.
    Thu,
    /// Friday.
    Fri,
    /// Saturday.
    Sat,
    /// Sunday.
    Sun,
}

/// How the companion talks.
///
/// The user's choice, recorded, and never inferred. Tone changes only the
/// wording of a notice - never which notice fires, never what is true. That
/// separation is the whole reason a voice this sharp is safe to ship: at worst
/// a badly-worded true thing, never a confidently-worded false one.
#[derive(
    Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Default, Serialize, Deserialize,
)]
#[serde(rename_all = "snake_case")]
pub enum Tone {
    /// States the observation and stops. The default, because it is the only
    /// one that cannot land badly on a bad day.
    #[default]
    Plain,
    /// Kind about it. For people who are already being hard on themselves.
    Warm,
    /// Blunt, and allowed to be funny about it. Opt-in, obviously.
    Roast,
}

/// A signal from the phone that the reader may let the core read (ADR-0141).
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Signal {
    /// Which apps today's screen time went to: the top few, by name and
    /// minutes. Needs `WatchingAllowed` too.
    Apps,
    /// Today's steps, from Health Connect.
    Steps,
    /// When the phone's calendar says the reader is busy, this week: the
    /// start and end of each busy event - never a place or who else is there,
    /// and never a title unless [`Signal::MeetingTitles`] says yes too
    /// (ADR-0146, carrying out ADR-0108's `CalendarAllowed`; ADR-0192).
    Calendar,
    /// The nights Health Connect recorded: when the reader woke and how long
    /// they slept (ADR-0174). Read since ADR-0073 under Android's permission
    /// alone; since ADR-0174 the core also needs this grant, as rule 4 asks.
    Sleep,
    /// The workouts Health Connect recorded this week - from a watch or a
    /// fitness app - each its end, length and kind (ADR-0174). A workout
    /// that matches the reader's exercise plan counts as that day's session.
    Workouts,
    /// The nights the phone itself senses, for a reader with no watch
    /// (ADR-0181, plan M55): Google's Sleep API, from the phone's motion and
    /// light. The phone keeps the sleep times it is told for fourteen days,
    /// on the phone alone, and they reach the core as nights only beside
    /// `Sleep`, which is what lets the core use any night at all.
    SleepSensed,
    /// Messages that arrive while the reader is busy (ADR-0182): who wrote,
    /// in which app, and what the notification showed - read **only during
    /// a busy stretch** the core names, kept on the phone for a day to tell
    /// the reader afterwards, and never an op. Reading before a tap, said out
    /// loud, as AGENTS.md rule 4 requires.
    Messages,
    /// Each calendar event's title, beside its times (ADR-0192). Means
    /// nothing without [`Signal::Calendar`]. A title is shown on Today and
    /// in the sentence, read on the phone and never kept: never an op, never
    /// in the connector's copy, the home-screen widget, a busy window or a
    /// nudge, never parsed and never sent to a model.
    MeetingTitles,
}

/// Something the reader lets Saekhi do on their behalf (ADR-0182). Each is
/// off until `ActingAllowed` says yes, can be taken back, and is auditable a
/// year later - consent to act, as `SignalAllowed` is consent to read.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Act {
    /// While the reader is busy, tell the people they picked so, in the
    /// reader's own words, once per person per busy stretch. Needs
    /// `SignalAllowed { messages }` too: an answer is to a message read.
    BusyReplies,
    /// Send a text message the reader asked for, without opening the
    /// messaging app - only while Saekhi is the phone's assistant, which is
    /// what Play allows an SMS send for.
    SendSms,
}

/// A rule the reader set for their days (ADR-0183), which the core follows
/// every day until they take it away. Said in their words, read by
/// `crate::rules::read`, offered for a tap.
#[derive(Clone, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[serde(tag = "rule", rename_all = "snake_case")]
pub enum Rule {
    /// No study block starts or runs past this time: "never study after 11".
    NoStudyAfter {
        /// Local minutes past midnight.
        minute: u16,
    },
    /// No study block starts before this time: "no study before 9".
    NoStudyBefore {
        /// Local minutes past midnight.
        minute: u16,
    },
    /// No study is planned on this weekday: "keep Sundays free". Classes,
    /// the gym and what the reader timed themselves still stand.
    DayOff {
        /// The day.
        day: Weekday,
    },
    /// Anything the reader keeps about these words is brought to Today:
    /// "bring anything about the Infosys drive to Today".
    Watch {
        /// The words, as the reader said them.
        words: String,
    },
}

/// How the day felt, in the reader's one tap (ADR-0138).
///
/// Three words, not a scale: a survey asks for five faces, a person answers
/// in one.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Mood {
    /// A low day.
    Low,
    /// An ordinary one.
    Okay,
    /// A good one.
    Good,
}

/// What kind of exercise a plan is for (ADR-0145).
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ExerciseKind {
    /// The gym.
    Gym,
    /// Running.
    Run,
    /// A sport.
    Sport,
    /// Yoga.
    Yoga,
    /// A workout at home or in the hostel.
    Home,
    /// A walk.
    Walk,
}

/// What fills a reader's days (ADR-0185), as they answered day one.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Days {
    /// College, school or an exam.
    Studying,
    /// A job.
    Working,
    /// Both at once: a job and a course, or study beside work.
    Both,
    /// Something else: a home, a search for work, a gap year. Theirs.
    Other,
}

impl Days {
    /// Every answer, in the order day one offers them.
    pub const ALL: [Days; 4] = [Days::Studying, Days::Working, Days::Both, Days::Other];

    /// The word the wire and the surfaces use: `studying`, `working`, `both`,
    /// `other`.
    pub fn word(self) -> &'static str {
        match self {
            Days::Studying => "studying",
            Days::Working => "working",
            Days::Both => "both",
            Days::Other => "other",
        }
    }

    /// Whether study fills some of the days: studying or both.
    pub fn studies(self) -> bool {
        matches!(self, Days::Studying | Days::Both)
    }

    /// Whether a job fills some of the days: working or both.
    pub fn works(self) -> bool {
        matches!(self, Days::Working | Days::Both)
    }
}

/// What the reader said is in the way of a task (ADR-0145).
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Obstacle {
    /// It is too big to start.
    TooBig,
    /// They are too tired.
    TooTired,
    /// They do not know where to start.
    NoStart,
    /// Something else, theirs to keep.
    Other,
}

/// What a nudge from the butler was for (ADR-0138).
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum NudgeKind {
    /// The morning brief.
    Morning,
    /// The evening look-back.
    Evening,
    /// The start of the routine's study.
    Study,
    /// Something closest to gone, on a day nothing was reviewed.
    Fading,
    /// A time the reader chose. Never limited.
    Task,
    /// The week's look back, on the review day (ADR-0131).
    Week,
    /// Today's exercise session, from the plan the reader made (ADR-0146).
    /// Never limited: the reader set the plan.
    Exercise,
    /// A class just ended: were you there? From the timetable the reader
    /// gave (ADR-0146). Never limited. Since ADR-0210 also the line ten
    /// minutes before a class, which carries no course and so no buttons;
    /// the kind is shared rather than new so the schema stays as it is.
    Class,
}

/// One thing the companion can notice.
///
/// The tag half of [`crate::companion::Notice`], which carries the evidence.
/// Split because this is what goes in the log - an op recording *that* an
/// observation was made must not carry a snapshot of the numbers behind it, or
/// the log would hold derived state and rule 2 would be broken.
///
/// **Every variant must be provable from the projections.** If you cannot write
/// the query that decides it, it is an opinion, and the companion does not have
/// opinions - see ADR-0015.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum NoticeKind {
    /// A concept answered right, and slowly, every time.
    ///
    /// The one these exams punish hardest and no other app measures. `took_ms`
    /// has been recorded on every review since v1 and this is the first thing
    /// that reads it.
    KnownButSlow,
    /// Things saved and never opened, piling up.
    SavedAndNeverOpened,
    /// Plenty of saving, no reviewing. The library is growing and the learner
    /// is not.
    ReadingWithoutReviewing,
    /// Concepts are cooling while new material keeps arriving.
    SlippingWhileSaving,
    /// Genuinely caught up. Rare, worth saying out loud, and the best possible
    /// moment to offer something from the second brain instead of work.
    NothingDue,
    /// Back after a stretch away, with the queue still standing.
    BackAfterAbsence,
    /// The exam is close and the scope is not covered.
    ExamPace,
    /// A principle they already hold turned up under something new.
    ///
    /// The only cheerful one that is not a milestone: it is the cross-reference
    /// from ADR-0013 noticed on the user's behalf, and it is the moment that
    /// makes learning a principle feel like it paid.
    PrincipleTravelled,

    // ---- Only available once there is enough history to be true ----
    //
    // These are the companion's character, and it is not a costume: each one is
    // a claim that *cannot be made* about a stranger, because the evidence for
    // it does not exist yet. They surface as the app gets to know someone. See
    // ADR-0016.
    /// This person is measurably better at one time of day.
    BestHour,
    /// They come back on a rhythm, and the app has learned what it is.
    KnownRhythm,
    /// They have never once taken a kind of suggestion they keep being offered.
    NeverTakesThese,
}

/// A kind of thing the companion can offer to do.
///
/// The tag half of `companion::Suggestion`. In the log so that "what does this
/// person actually pick" is a fold rather than a guess.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SuggestionKind {
    /// Work the review queue.
    Review,
    /// Watch something saved.
    Watch,
    /// Read something saved.
    Read,
    /// Look at something kept as an image.
    Look,
    /// Open a workings page, with no goal at all.
    Wander,
}

/// What an AI call was for. Drives free-tier metering.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AiPurpose {
    /// Summarising a capture.
    Summarise,
    /// Filing a capture against the syllabus.
    Tag,
    /// Pulling concepts out of saved material.
    ExtractConcepts,
    /// Writing review items.
    GenerateCards,
    /// Answering "explain this more deeply".
    ExplainDeeper,
    /// Marking a free-recall attempt.
    GradeRecall,
    /// Putting a companion's notice into words.
    ///
    /// The cheapest call in the system and the only one that is purely
    /// cosmetic: the core has already decided what is true and written a
    /// sentence for it. This one makes that sentence sound like someone. If it
    /// never runs, the app still speaks - see ADR-0015.
    Companion,
    /// Wording an answer from the passages a question cited (ADR-0143).
    Ask,
}

/// How much of a reader's graph the party may see.
///
/// Ordered least to most, and [`ShareGrain::Nothing`] is first so that
/// `default()` and the absence of a [`OpKind::SharingAllowed`] agree. Nothing
/// here carries a number, a total or a date: the anti-comparison rule in
/// ADR-0100 §1 and ADR-0100 §7 is what these variants are constrained by.
#[derive(
    Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Default, Serialize, Deserialize,
)]
#[serde(rename_all = "snake_case")]
pub enum ShareGrain {
    /// Nobody sees the graph. The default, and the state of a log that has
    /// never carried a [`OpKind::SharingAllowed`].
    #[default]
    Nothing,
    /// Which concepts have been met, and how they connect. One ink, no
    /// temperature - a dense graph means "has read widely", not "is ahead".
    Shape,
    /// The shape, plus how well each concept is held: the same temperature the
    /// Map draws, teal for mastered.
    Warmth,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_kind() -> OpKind {
        OpKind::ConceptTouched {
            concept: ConceptId::new("quant/arithmetic/ratio-proportion"),
            depth: TouchDepth::Seen,
            via: TouchSource::Capture { capture: CaptureId::new("cap-1") },
        }
    }

    #[test]
    fn a_thing_folds_before_what_is_done_to_it_when_both_share_a_millisecond() {
        // ADR-0067. Ids alone put `op-1` before `op-1~new`, which folded a
        // curated card's first review before the card existed.
        let at = Timestamp::from_millis(5);
        let created = PendingOp::new(
            OpId::new("op-1~new"),
            at,
            OpKind::CardCreated {
                card: crate::ids::CardId::new("k"),
                concept: crate::ids::ConceptId::new("c"),
                source: None,
                prompt: "q".into(),
                answer: "a".into(),
            },
        )
        .commit(Seq::new(1));
        let reviewed =
            PendingOp::new(OpId::new("op-1"), at, OpKind::SessionStarted).commit(Seq::new(2));
        let earlier = PendingOp::new(
            OpId::new("op-2"),
            Timestamp::from_millis(4),
            OpKind::SessionStarted,
        )
        .commit(Seq::new(3));

        assert!(created.fold_key() < reviewed.fold_key(), "the card exists before its review");
        assert!(earlier.fold_key() < created.fold_key(), "and time still comes first");
    }

    #[test]
    fn committing_preserves_identity_and_payload() {
        let pending =
            PendingOp::new(OpId::new("op-1"), Timestamp::from_millis(1_000), sample_kind());
        let committed = pending.clone().commit(Seq::new(7));

        assert_eq!(committed.id, pending.id);
        assert_eq!(committed.at, pending.at);
        assert_eq!(committed.kind, pending.kind);
        assert_eq!(committed.seq, Seq::new(7));
    }

    #[test]
    fn touch_depth_orders_shallow_before_deep() {
        // The knowledge projection depends on this: a deeper touch must never
        // be downgraded by a later shallow one.
        assert!(TouchDepth::Seen < TouchDepth::Encoded);
    }

    #[test]
    fn triage_states_are_distinct() {
        assert_ne!(TriageState::Inbox, TriageState::Later);
        assert_ne!(TriageState::Later, TriageState::Archived);
    }

    #[test]
    fn a_switch_that_lets_a_device_read_or_act_stays_on_it_and_settings_carry_over() {
        let stays = [
            OpKind::WatchingAllowed { granted: true },
            OpKind::CatchingAllowed { source: Catch::Clipboard, granted: true },
            OpKind::SignalAllowed { signal: Signal::Messages, allowed: true },
            OpKind::ActingAllowed { act: Act::BusyReplies, allowed: true },
            OpKind::FocusAllowed { granted: true },
            OpKind::DriftingAllowed {
                granted: true,
                places: vec!["youtube.com".to_owned()],
                minutes: 20,
            },
            OpKind::ConnectorAllowed { connector: Connector::Studied, granted: true },
        ];
        for kind in &stays {
            assert!(kind.stays_on_device(), "{kind:?}");
        }
        // Withdrawing stays where granting did, or the other device would be
        // told "no" about a grant it never had.
        assert!(OpKind::WatchingAllowed { granted: false }.stays_on_device());

        let carries = [
            OpKind::ObservingAllowed { granted: true },
            OpKind::AdaptingAllowed { granted: false },
            OpKind::AskingAllowed { granted: true },
            OpKind::SharingAllowed { grain: ShareGrain::Shape },
            sample_kind(),
            OpKind::SessionStarted,
        ];
        for kind in &carries {
            assert!(!kind.stays_on_device(), "{kind:?}");
        }
    }

    #[test]
    fn work_hours_cross_to_another_device_and_the_title_switch_does_not() {
        // When the reader works is a fact about their week, which the laptop
        // plans around (ADR-0192), as it does a timetable.
        let work = OpKind::WorkHoursSet {
            slots: vec![WorkSlot { day: Weekday::Mon, start: 540, minutes: 540 }],
        };
        assert!(!work.stays_on_device());
        assert!(
            !OpKind::WorkHoursSet { slots: Vec::new() }.stays_on_device(),
            "no fixed hours is an answer, and crosses with the rest"
        );
        assert_eq!(work.category(), Category::Intent);
        // A yes to meeting names is this phone's, like every signal: the
        // laptop reads no calendar of its own on it (ADR-0190).
        for allowed in [true, false] {
            let names = OpKind::SignalAllowed { signal: Signal::MeetingTitles, allowed };
            assert!(names.stays_on_device(), "{names:?}");
        }
    }
}
