//! The WASM boundary - what the browser extension talks to.
//!
//! This crate holds **no logic and no wire format**. It turns the functions in
//! `brain-wire` into JavaScript methods and does nothing else. If you find
//! yourself writing a rule here it belongs in `brain-core`; if you find
//! yourself shaping a reply, it belongs in `brain-wire`, where the phone and
//! the desktop will produce the identical bytes. See ADR-0002 and ADR-0019.
//!
//! # Who stores what
//!
//! The extension owns persistence; the core owns correctness.
//!
//! ```text
//!   IndexedDB  ──load(ops)──>  Session (WASM)  ──queries──>  popup UI
//!       ^                          │
//!       └────persist(op)───────────┘
//! ```
//!
//! On startup JavaScript reads every stored op and hands them here in one
//! [`Brain::load`] call, along with the schema version they were written at.
//! Migration happens inside, so no caller can skip it. From then on each user
//! action goes through [`Brain::append`], which returns the committed op for
//! JavaScript to write back.
//!
//! # Errors
//!
//! Every fallible method returns `Result<String, String>`, which wasm-bindgen
//! turns into a thrown JavaScript *string* rather than an `Error`. Callers wrap
//! it at the call site; see the note in `extension/src/background.js`.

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

use brain_core::session::Session;
use wasm_bindgen::prelude::*;

/// Everything the extension needs, in one object.
#[wasm_bindgen]
pub struct Brain {
    session: Session,
}

impl Default for Brain {
    fn default() -> Self {
        Self::new()
    }
}

#[wasm_bindgen]
impl Brain {
    /// An empty brain.
    #[wasm_bindgen(constructor)]
    pub fn new() -> Brain {
        Brain { session: Session::new() }
    }

    /// The op schema this build speaks.
    #[wasm_bindgen(js_name = schemaVersion)]
    pub fn schema_version() -> u32 {
        brain_core::SCHEMA_VERSION
    }

    /// What migrating a log from `stored_version` would do, one line per step.
    #[wasm_bindgen(js_name = migrationPlan)]
    pub fn migration_plan(stored_version: u32) -> Result<String, String> {
        brain_wire::migration_plan(stored_version)
    }

    /// Replays stored ops, migrating them forward first.
    ///
    /// A log from a *newer* build is refused, because guessing at a field this
    /// build has never heard of would corrupt it.
    pub fn load(&mut self, stored_version: u32, ops_json: &str) -> Result<usize, String> {
        brain_wire::load(&mut self.session, stored_version, ops_json)
    }

    /// Whether the user allowed activity signals to be used.
    ///
    /// Returns false until an op says otherwise. A surface that collects a
    /// signal without checking this is breaking rule 4 of `AGENTS.md`.
    #[wasm_bindgen(js_name = mayWatch)]
    pub fn may_watch(&self) -> bool {
        brain_wire::may_watch(&self.session)
    }

    /// Whether the reader allowed the app to notice how they study. ADR-0057.
    #[wasm_bindgen(js_name = mayObserve)]
    pub fn may_observe(&self) -> bool {
        brain_wire::may_observe(&self.session)
    }

    /// What the app has noticed. See `brain_wire::usage`.
    pub fn usage(&self) -> Result<String, String> {
        brain_wire::usage(&self.session)
    }

    /// What this app may notice elsewhere on the phone. See
    /// `brain_wire::catching`. ADR-0080.
    pub fn catching(&self) -> Result<String, String> {
        brain_wire::catching(&self.session)
    }

    /// Which connectors are open. See `brain_wire::connectors`. ADR-0089.
    pub fn connectors(&self) -> Result<String, String> {
        brain_wire::connectors(&self.session)
    }

    /// Where the reader drifts and when to say so. See
    /// `brain_wire::drifting`. ADR-0099.
    pub fn drifting(&self) -> Result<String, String> {
        brain_wire::drifting(&self.session)
    }

    /// Whether a tab on this host may be timed at all. **Ask before timing**:
    /// rule 4 of `AGENTS.md`, and I-75. ADR-0099.
    #[wasm_bindgen(js_name = mayNoticeDrift)]
    pub fn may_notice_drift(&self, host: &str) -> bool {
        brain_wire::may_notice_drift(&self.session, host)
    }

    /// What to say `minutes` into a sitting on `host`, or `null`. See
    /// `brain_wire::drift_notice`. ADR-0099.
    #[wasm_bindgen(js_name = driftNotice)]
    pub fn drift_notice(
        &self,
        host: &str,
        minutes: u32,
        now_ms: f64,
    ) -> Result<String, String> {
        brain_wire::drift_notice(&self.session, host, minutes, now_ms)
    }

    /// What a connected AI app may read about what was studied, or `null`.
    /// See `brain_wire::studied`. ADR-0089.
    pub fn studied(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::studied(&self.session, now_ms)
    }

    /// A new reader's first steps on Today. See `brain_wire::first_steps`.
    /// ADR-0176.
    #[wasm_bindgen(js_name = firstSteps)]
    pub fn first_steps(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::first_steps(&self.session, now_ms)
    }

    /// What a connected AI app may read about the reader's day, or `null`.
    /// See `brain_wire::day_copy`. ADR-0175.
    #[wasm_bindgen(js_name = dayCopy)]
    pub fn day_copy(
        &self,
        now_ms: f64,
        utc_offset_minutes: i16,
        phone_json: &str,
    ) -> Result<String, String> {
        brain_wire::day_copy(&self.session, now_ms, utc_offset_minutes, phone_json)
    }

    /// What a connected AI app may read of what was written and saved, or
    /// `null`. See `brain_wire::written`. ADR-0089.
    pub fn written(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::written(&self.session, now_ms)
    }

    /// What Today draws and what the composer offers. See
    /// `brain_wire::composition`. ADR-0081.
    pub fn composition(&self) -> Result<String, String> {
        brain_wire::composition(&self.session)
    }

    /// See `brain_wire::place_visited_op`. Refused unless observing is allowed.
    #[wasm_bindgen(js_name = placeVisitedOp)]
    pub fn place_visited_op(
        &self,
        op_id: &str,
        at_ms: f64,
        place: &str,
    ) -> Result<String, String> {
        brain_wire::place_visited_op(&self.session, op_id, at_ms, place)
    }

    /// See `brain_wire::review_left_op`. Refused unless observing is allowed.
    #[wasm_bindgen(js_name = reviewLeftOp)]
    pub fn review_left_op(
        &self,
        op_id: &str,
        at_ms: f64,
        answered: u32,
        left: u32,
    ) -> Result<String, String> {
        brain_wire::review_left_op(&self.session, op_id, at_ms, answered, left)
    }

    /// Chance of recalling a concept on a given date.
    #[wasm_bindgen(js_name = recallOn)]
    pub fn recall_on(&self, concept: &str, when_ms: f64) -> f64 {
        brain_wire::recall_on(&self.session, concept, when_ms)
    }

    /// How many ops are held.
    #[wasm_bindgen(js_name = opCount)]
    pub fn op_count(&self) -> usize {
        brain_wire::op_count(&self.session)
    }

    /// The position of the newest op.
    pub fn head(&self) -> u64 {
        brain_wire::head(&self.session)
    }

    /// Packs the whole log into a portable archive, ready to write to a file.
    ///
    /// See `brain_wire::export`.
    pub fn export(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::export(&self.session, now_ms)
    }

    /// Merges an archive back in. Never destroys anything.
    ///
    /// See `brain_wire::import`.
    pub fn import(&mut self, archive_json: &str) -> Result<String, String> {
        brain_wire::import(&mut self.session, archive_json)
    }

    /// Loads a syllabus bundle: which concepts exist, and how they relate.
    ///
    /// Content, not user data - nothing is written to the log and no
    /// temperature changes. Call it at startup, before anything is asked.
    /// Without it the core runs on an empty graph.
    ///
    /// See `brain_wire::load_content`.
    #[wasm_bindgen(js_name = loadContent)]
    pub fn load_content(&mut self, content_json: &str) -> Result<String, String> {
        brain_wire::load_content(&mut self.session, content_json)
    }

    /// Records something that happened, returning the committed op to persist.
    ///
    /// See `brain_wire::append`.
    pub fn append(&mut self, pending_json: &str) -> Result<String, String> {
        brain_wire::append(&mut self.session, pending_json)
    }

    /// Everything a home screen needs, in one call.
    ///
    /// See `brain_wire::today`.
    pub fn today(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::today(&self.session, now_ms)
    }

    /// The inbox, newest first.
    ///
    /// See `brain_wire::inbox`.
    pub fn inbox(&self) -> Result<String, String> {
        brain_wire::inbox(&self.session)
    }

    /// Everything already saved carrying this exact content.
    ///
    /// See `brain_wire::duplicates_of_hash`.
    #[wasm_bindgen(js_name = duplicatesOfHash)]
    pub fn duplicates_of_hash(&self, content_hash: &str) -> Result<String, String> {
        brain_wire::duplicates_of_hash(&self.session, content_hash)
    }

    /// What a share from another app becomes. See `brain_wire::keep_shared`.
    /// ADR-0102.
    #[wasm_bindgen(js_name = keepShared)]
    pub fn keep_shared(
        &self,
        op_id: &str,
        at_ms: f64,
        capture_id: &str,
        text: &str,
        subject: &str,
    ) -> Result<String, String> {
        brain_wire::keep_shared(&self.session, op_id, at_ms, capture_id, text, subject)
    }

    /// Concepts and their temperatures, for drawing the map.
    ///
    /// See `brain_wire::map_nodes`.
    #[wasm_bindgen(js_name = mapNodes)]
    pub fn map_nodes(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::map_nodes(&self.session, now_ms)
    }

    /// Why the repeatedly-failed cards are being failed.
    ///
    /// See `brain_wire::diagnose`.
    pub fn diagnose(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::diagnose(&self.session, now_ms)
    }

    /// What is slipping, worst first.
    ///
    /// See `brain_wire::forgetting`.
    pub fn forgetting(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::forgetting(&self.session, now_ms)
    }

    /// See `brain_wire::scene`: the landscape on Today (ADR-0094).
    pub fn scene(&self, now_ms: f64, utc_offset_minutes: i16) -> Result<String, String> {
        brain_wire::scene(&self.session, now_ms, utc_offset_minutes)
    }

    /// See `brain_wire::party::partner_scene`: a partner's landscape from what
    /// they shared, in this reader's light (ADR-0096).
    #[wasm_bindgen(js_name = partnerScene)]
    pub fn partner_scene(
        &self,
        shared_json: &str,
        now_ms: f64,
        utc_offset_minutes: i16,
    ) -> Result<String, String> {
        brain_wire::party::partner_scene(&self.session, shared_json, now_ms, utc_offset_minutes)
    }

    /// What is waiting on the reader today: fading, asked for, due, left a while.
    ///
    /// See `brain_wire::to_do`. The browser asks this of its own log rather than
    /// being sent a list by the phone (ADR-0068).
    #[wasm_bindgen(js_name = toDo)]
    pub fn to_do(&self, now_ms: f64, utc_offset_minutes: i16) -> Result<String, String> {
        brain_wire::to_do(&self.session, now_ms, utc_offset_minutes)
    }

    /// What the reader's nights did to their recall. See `brain_wire::rested`.
    #[wasm_bindgen(js_name = rested)]
    pub fn rested(&self, nights_json: &str, utc_offset_minutes: i16) -> Result<String, String> {
        brain_wire::rested(&self.session, nights_json, utc_offset_minutes)
    }

    /// Every task, open and recently done. See `brain_wire::tasks::tasks`.
    #[wasm_bindgen(js_name = tasks)]
    pub fn tasks(&self) -> Result<String, String> {
        brain_wire::tasks::tasks(&self.session)
    }

    /// The rest of today, planned by the core (ADR-0103). The browser has no
    /// nights and no screen time, and passes `"[]"` and `-1`. See
    /// `brain_wire::tasks::day`.
    #[wasm_bindgen(js_name = day)]
    pub fn day(
        &self,
        now_ms: f64,
        utc_offset_minutes: i16,
        nights_json: &str,
        screen_minutes: i32,
    ) -> Result<String, String> {
        brain_wire::tasks::day(
            &self.session,
            now_ms,
            utc_offset_minutes,
            nights_json,
            screen_minutes,
        )
    }

    /// Which signals the reader allowed (ADR-0141).
    #[wasm_bindgen(js_name = signals)]
    pub fn signals(&self) -> Result<String, String> {
        brain_wire::signals::signals(&self.session)
    }

    /// The day from everything the phone read (ADR-0141).
    #[wasm_bindgen(js_name = dayWith)]
    pub fn day_with(
        &self,
        now_ms: f64,
        utc_offset_minutes: i16,
        phone_json: &str,
    ) -> Result<String, String> {
        brain_wire::signals::day_with(&self.session, now_ms, utc_offset_minutes, phone_json)
    }

    /// Ward from everything the phone read (ADR-0141).
    #[wasm_bindgen(js_name = wardWith)]
    pub fn ward_with(
        &self,
        now_ms: f64,
        utc_offset_minutes: i16,
        phone_json: &str,
    ) -> Result<String, String> {
        brain_wire::butler::ward_with(&self.session, now_ms, utc_offset_minutes, phone_json)
    }

    /// One of the reader's own things, back when it matters (ADR-0130).
    #[wasm_bindgen(js_name = resurface)]
    pub fn resurface(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::sources::resurface(&self.session, now_ms)
    }

    /// A question answered from the reader's own things (ADR-0129). See
    /// `brain_wire::finding::ask`.
    #[wasm_bindgen(js_name = ask)]
    pub fn ask(&self, question: &str, now_ms: f64) -> Result<String, String> {
        brain_wire::finding::ask(&self.session, question, now_ms)
    }

    /// A bookmark export, read (ADR-0127). See `brain_wire::bookmark_import`.
    #[wasm_bindgen(js_name = bookmarkImport)]
    pub fn bookmark_import(
        &self,
        text: &str,
        op_id_prefix: &str,
        capture_id_prefix: &str,
        at_ms: f64,
    ) -> Result<String, String> {
        brain_wire::bookmark_import(&self.session, text, op_id_prefix, capture_id_prefix, at_ms)
    }

    /// The week, looked back on (ADR-0131). See `brain_wire::butler::week`.
    #[wasm_bindgen(js_name = week)]
    pub fn week(&self, now_ms: f64, utc_offset_minutes: i16) -> Result<String, String> {
        brain_wire::butler::week(&self.session, now_ms, utc_offset_minutes)
    }

    /// What is coming, dates and timed tasks in one order. See
    /// `brain_wire::found_dates::coming_up`.
    #[wasm_bindgen(js_name = comingUp)]
    pub fn coming_up(
        &self,
        now_ms: f64,
        utc_offset_minutes: i16,
        limit: u32,
    ) -> Result<String, String> {
        brain_wire::found_dates::coming_up(&self.session, now_ms, utc_offset_minutes, limit)
    }

    /// Concepts whose name is being typed (ADR-0140). See
    /// `brain_wire::find_concepts`.
    #[wasm_bindgen(js_name = findConcepts)]
    pub fn find_concepts(
        &self,
        now_ms: f64,
        query: &str,
        limit: u32,
    ) -> Result<String, String> {
        brain_wire::find_concepts(&self.session, now_ms, query, limit)
    }

    /// Everything about Ward, the butler (ADR-0138). See
    /// `brain_wire::butler::ward`.
    #[wasm_bindgen(js_name = ward)]
    pub fn ward(
        &self,
        now_ms: f64,
        utc_offset_minutes: i16,
        nights_json: &str,
        screen_minutes: i32,
    ) -> Result<String, String> {
        brain_wire::butler::ward(
            &self.session,
            now_ms,
            utc_offset_minutes,
            nights_json,
            screen_minutes,
        )
    }

    /// The words to listen for (ADR-0104).
    #[wasm_bindgen(js_name = keywords)]
    pub fn keywords(&self) -> Result<String, String> {
        brain_wire::tasks::keywords(&self.session)
    }

    /// The lines of a text holding them. See `brain_wire::tasks::keyword_hits`.
    #[wasm_bindgen(js_name = keywordHits)]
    pub fn keyword_hits(&self, text: &str) -> Result<String, String> {
        brain_wire::tasks::keyword_hits(&self.session, text)
    }

    /// The same across every kept note.
    #[wasm_bindgen(js_name = keywordsInNotes)]
    pub fn keywords_in_notes(&self) -> Result<String, String> {
        brain_wire::tasks::keywords_in_notes(&self.session)
    }

    /// The notes on one shelf, each with a glimpse, and its labels
    /// (ADR-0110). See `brain_wire::note_shelf`.
    #[wasm_bindgen(js_name = noteShelf)]
    pub fn note_shelf(
        &self,
        archived: bool,
        label: &str,
        limit: u32,
        lines: u32,
    ) -> Result<String, String> {
        brain_wire::note_shelf(&self.session, archived, label, limit, lines)
    }

    /// The ops that tick or untick one box (ADR-0110). See
    /// `brain_wire::note_check_ops`.
    #[wasm_bindgen(js_name = noteCheckOps)]
    pub fn note_check_ops(
        &self,
        op_id_prefix: &str,
        at_ms: f64,
        note_id: &str,
        block_id: &str,
        done: bool,
    ) -> Result<String, String> {
        brain_wire::note_check_ops(&self.session, op_id_prefix, at_ms, note_id, block_id, done)
    }

    /// Searches everything kept (ADR-0115). See `brain_wire::finding::search`.
    #[wasm_bindgen(js_name = search)]
    pub fn search(
        &self,
        query: &str,
        captures: bool,
        notes: bool,
        highlights: bool,
        limit: u32,
        now_ms: f64,
    ) -> Result<String, String> {
        brain_wire::finding::search(
            &self.session,
            query,
            captures,
            notes,
            highlights,
            limit,
            now_ms,
        )
    }

    /// What else is about the same thing (ADR-0115). See
    /// `brain_wire::finding::related`.
    #[wasm_bindgen(js_name = related)]
    pub fn related(&self, kind: &str, id: &str, limit: u32) -> Result<String, String> {
        brain_wire::finding::related(&self.session, kind, id, limit)
    }

    /// The intentions in the reader's notes (ADR-0116). See
    /// `brain_wire::intentions::note_intentions`.
    #[wasm_bindgen(js_name = noteIntentions)]
    pub fn note_intentions(
        &self,
        now_ms: f64,
        utc_offset_minutes: i16,
        note_id: &str,
        limit: u32,
    ) -> Result<String, String> {
        brain_wire::intentions::note_intentions(
            &self.session,
            now_ms,
            utc_offset_minutes,
            note_id,
            limit,
        )
    }

    /// What one notification holds for the reader's day (ADR-0212). See
    /// `brain_wire::catch::caught`.
    #[wasm_bindgen(js_name = caught)]
    pub fn caught(
        &self,
        app: &str,
        title: &str,
        text: &str,
        at_ms: f64,
        utc_offset_minutes: i16,
    ) -> Result<String, String> {
        brain_wire::catch::caught(&self.session, app, title, text, at_ms, utc_offset_minutes)
    }

    /// The task for one intention found in a note (ADR-0116). See
    /// `brain_wire::intentions::note_intention_task_op`.
    #[wasm_bindgen(js_name = noteIntentionTaskOp)]
    #[allow(clippy::too_many_arguments)]
    pub fn note_intention_task_op(
        &self,
        op_id: &str,
        at_ms: f64,
        task_id: &str,
        note_id: &str,
        block_id: &str,
        line: &str,
        utc_offset_minutes: i16,
    ) -> Result<String, String> {
        brain_wire::intentions::note_intention_task_op(
            &self.session,
            op_id,
            at_ms,
            task_id,
            note_id,
            block_id,
            line,
            utc_offset_minutes,
        )
    }

    /// Dates still ahead in the reader's notes (ADR-0111). See
    /// `brain_wire::found_dates::found_dates`.
    #[wasm_bindgen(js_name = foundDates)]
    pub fn found_dates(
        &self,
        now_ms: f64,
        utc_offset_minutes: i16,
        note_id: &str,
        limit: u32,
    ) -> Result<String, String> {
        brain_wire::found_dates::found_dates(
            &self.session,
            now_ms,
            utc_offset_minutes,
            note_id,
            limit,
        )
    }

    /// The task that reminds the reader of a found date (ADR-0111). See
    /// `brain_wire::found_dates::date_task_op`.
    #[wasm_bindgen(js_name = dateTaskOp)]
    #[allow(clippy::too_many_arguments)]
    pub fn date_task_op(
        &self,
        op_id: &str,
        at_ms: f64,
        task_id: &str,
        note_id: &str,
        block_id: &str,
        said: &str,
        remind_ms: f64,
        utc_offset_minutes: i16,
    ) -> Result<String, String> {
        brain_wire::found_dates::date_task_op(
            &self.session,
            op_id,
            at_ms,
            task_id,
            note_id,
            block_id,
            said,
            remind_ms,
            utc_offset_minutes,
        )
    }

    /// A call that explains a concept. See `brain_wire::ai::explain`. The key
    /// is attached by the caller and never crosses this boundary.
    #[wasm_bindgen(js_name = aiExplain)]
    pub fn ai_explain(
        &self,
        concept: &str,
        endpoint_json: &str,
        now_ms: f64,
    ) -> Result<String, String> {
        brain_wire::ai::explain(&self.session, concept, endpoint_json, now_ms)
    }

    /// A call that words an answer from cited passages (ADR-0143). See
    /// `brain_wire::ai::ask`.
    #[wasm_bindgen(js_name = aiAsk)]
    pub fn ai_ask(
        &self,
        question: &str,
        endpoint_json: &str,
        now_ms: f64,
    ) -> Result<String, String> {
        brain_wire::ai::ask(&self.session, question, endpoint_json, now_ms)
    }

    /// A call for a note on a capture. See `brain_wire::ai::capture_note`.
    #[wasm_bindgen(js_name = aiCaptureNote)]
    pub fn ai_capture_note(
        &self,
        capture: &str,
        endpoint_json: &str,
        now_ms: f64,
    ) -> Result<String, String> {
        brain_wire::ai::capture_note(&self.session, capture, endpoint_json, now_ms)
    }

    /// A call drafting cards about a concept. See `brain_wire::ai::draft_cards`.
    /// `note` is `undefined` to draft from the syllabus's own explanation.
    #[wasm_bindgen(js_name = aiDraftCards)]
    pub fn ai_draft_cards(
        &self,
        concept: &str,
        note: Option<String>,
        endpoint_json: &str,
        now_ms: f64,
    ) -> Result<String, String> {
        brain_wire::ai::draft_cards(
            &self.session,
            concept,
            note.as_deref(),
            endpoint_json,
            now_ms,
        )
    }

    /// Reads drafted cards. See `brain_wire::ai::drafts`.
    #[wasm_bindgen(js_name = aiDrafts)]
    pub fn ai_drafts(
        &self,
        concept: &str,
        dialect: &str,
        status: u16,
        body: &str,
    ) -> Result<String, String> {
        brain_wire::ai::drafts(&self.session, concept, dialect, status, body)
    }

    /// The ops filing a save against what its text speaks of (ADR-0090). See
    /// `brain_wire::sources::capture_touched_ops`. The text is not kept.
    #[wasm_bindgen(js_name = captureTouchedOps)]
    pub fn capture_touched_ops(
        &self,
        op_id: &str,
        at_ms: f64,
        capture: &str,
        text: &str,
    ) -> Result<String, String> {
        brain_wire::sources::capture_touched_ops(&self.session, op_id, at_ms, capture, text)
    }

    /// A card made from one of the reader's notes (ADR-0117 §6). See
    /// `brain_wire::card_from_note_op`.
    #[wasm_bindgen(js_name = cardFromNoteOp)]
    #[allow(clippy::too_many_arguments)]
    pub fn card_from_note_op(
        &self,
        op_id: &str,
        at_ms: f64,
        card_id: &str,
        concept: &str,
        note_id: &str,
        prompt: &str,
        answer: &str,
    ) -> Result<String, String> {
        brain_wire::card_from_note_op(
            &self.session,
            op_id,
            at_ms,
            card_id,
            concept,
            note_id,
            prompt,
            answer,
        )
    }

    /// What the reader kept and wrote about one concept. See
    /// `brain_wire::sources::sources_of`.
    #[wasm_bindgen(js_name = sourcesOf)]
    pub fn sources_of(&self, concept: &str) -> Result<String, String> {
        brain_wire::sources::sources_of(&self.session, concept)
    }

    /// Saves and notes behind each concept. See `brain_wire::sources::source_counts`.
    #[wasm_bindgen(js_name = sourceCounts)]
    pub fn source_counts(&self) -> Result<String, String> {
        brain_wire::sources::source_counts(&self.session)
    }

    /// The concepts one note names. See `brain_wire::sources::concepts_in_note`.
    #[wasm_bindgen(js_name = conceptsInNote)]
    pub fn concepts_in_note(&self, note: &str) -> Result<String, String> {
        brain_wire::sources::concepts_in_note(&self.session, note)
    }

    /// The reader's own concepts. See `brain_wire::sources::yours`.
    pub fn yours(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::sources::yours(&self.session, now_ms)
    }

    /// Reads a provider's answer. See `brain_wire::ai::answer`.
    #[wasm_bindgen(js_name = aiAnswer)]
    pub fn ai_answer(
        &self,
        purpose: &str,
        dialect: &str,
        status: u16,
        body: &str,
    ) -> Result<String, String> {
        brain_wire::ai::answer(&self.session, purpose, dialect, status, body)
    }

    /// A sealed call to a paired device. See `brain_wire::link::call`.
    ///
    /// Returns `{"body", "ticket", "sending"}`: send `body`, and hand
    /// `JSON.stringify(ticket)` to [`Brain::link_take`] with the answer.
    ///
    /// Cursors cross as numbers rather than `u64`, which JavaScript would receive
    /// as a `BigInt` and every caller would then have to remember to convert. A
    /// log position will not reach 2^53.
    #[wasm_bindgen(js_name = linkCall)]
    pub fn link_call(
        &self,
        secret_hex: &str,
        listener_public_hex: &str,
        nonce_hex: &str,
        mine_after: f64,
        theirs_after: f64,
        limit: u32,
    ) -> Result<String, String> {
        brain_wire::link::call(
            &self.session,
            secret_hex,
            listener_public_hex,
            nonce_hex,
            mine_after as u64,
            theirs_after as u64,
            limit as usize,
        )
    }

    /// The listener's answer. See `brain_wire::link::answer`.
    ///
    /// Here for the browser's tests, which play the phone, and for any listener
    /// that runs JavaScript. The caller persists `taken`.
    #[wasm_bindgen(js_name = linkAnswer)]
    pub fn link_answer(
        &mut self,
        secret_hex: &str,
        caller_public_hex: &str,
        nonce_hex: &str,
        body: &str,
        limit: u32,
    ) -> Result<String, String> {
        brain_wire::link::answer(
            &mut self.session,
            secret_hex,
            caller_public_hex,
            nonce_hex,
            body,
            limit as usize,
        )
    }

    /// Takes the answer to one call. See `brain_wire::link::take`.
    ///
    /// `ticket_json` is the call's `ticket`, as JSON. The caller persists
    /// `taken` before it keeps the cursors.
    #[wasm_bindgen(js_name = linkTake)]
    pub fn link_take(
        &mut self,
        secret_hex: &str,
        listener_public_hex: &str,
        ticket_json: &str,
        body: &str,
    ) -> Result<String, String> {
        brain_wire::link::take(
            &mut self.session,
            secret_hex,
            listener_public_hex,
            ticket_json,
            body,
        )
    }

    /// The review queue, each card ready to be asked.
    ///
    /// See `brain_wire::due_cards`.
    #[wasm_bindgen(js_name = dueCards)]
    pub fn due_cards(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::due_cards(&self.session, now_ms)
    }

    /// One workings page: how a thing works, at this reader's temperature.
    ///
    /// See `brain_wire::workings`.
    pub fn workings(&self, concept: &str, now_ms: f64) -> Result<String, String> {
        brain_wire::workings(&self.session, concept, now_ms)
    }

    /// The companion: one thing worth saying, and what to do with the time.
    ///
    /// See `brain_wire::check_in`.
    #[wasm_bindgen(js_name = checkIn)]
    pub fn check_in(
        &self,
        now_ms: f64,
        minutes: u32,
        utc_offset_minutes: i16,
    ) -> Result<String, String> {
        brain_wire::check_in(&self.session, now_ms, minutes, utc_offset_minutes)
    }

    /// When the user said they mean to work, and for how long.
    ///
    /// See `brain_wire::routine`.
    pub fn routine(&self) -> Result<String, String> {
        brain_wire::routine(&self.session)
    }

    /// What that routine came to - the promise joined to the record.
    ///
    /// See `brain_wire::kept`. Here as well as on the C boundary because I-9
    /// says both answer identically, and a query only one surface can ask is
    /// how the two drift.
    pub fn kept(&self, now_ms: f64, utc_offset_minutes: i16) -> Result<String, String> {
        brain_wire::kept(&self.session, now_ms, utc_offset_minutes)
    }

    /// Who is in the party, and how much of the graph they may see.
    ///
    /// Carries no liveness - that is a server answer the surface caches. See
    /// `brain_wire::party` and ADR-0100 §7.
    pub fn party(&self) -> Result<String, String> {
        brain_wire::party(&self.session)
    }

    /// Every highlight in one saved thing, oldest first.
    ///
    /// `brain_wire::highlights`.
    #[wasm_bindgen(js_name = highlights)]
    pub fn highlights(&self, capture: &str) -> Result<String, String> {
        brain_wire::highlights(&self.session, capture)
    }

    /// What actually leaves the device for the party, or `null`.
    ///
    /// `brain_wire::shared` and ADR-0077.
    #[wasm_bindgen(js_name = shared)]
    pub fn shared(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::shared(&self.session, now_ms)
    }

    /// Fits the forgetting curve to this user and rebuilds against it.
    ///
    /// See `brain_wire::refit`.
    pub fn refit(&mut self, steps: u32) -> Result<String, String> {
        brain_wire::refit(&mut self.session, steps)
    }

    /// What to learn, in three bands. See `brain_wire::roadmap`.
    pub fn roadmap(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::roadmap(&self.session, now_ms)
    }

    /// The whole disclosure policy. See `brain_wire::ladder`.
    pub fn ladder(&self, now_ms: f64) -> Result<String, String> {
        brain_wire::ladder(&self.session, now_ms)
    }

    /// Everything saved, in its three states. See `brain_wire::library`.
    pub fn library(&self) -> Result<String, String> {
        brain_wire::library(&self.session)
    }

    /// Everything one concept's sheet shows. See `brain_wire::concept`.
    pub fn concept(&self, concept: &str, now_ms: f64) -> Result<String, String> {
        brain_wire::concept(&self.session, concept, now_ms)
    }

    /// Every exam the content knows, and where the reader stands with each.
    ///
    /// What a picker is built from. See `brain_wire::exams`.
    pub fn exams(&self) -> Result<String, String> {
        brain_wire::exams(&self.session)
    }

    /// What every concept is called, by id. See `brain_wire::titles`.
    ///
    /// The phone has read this since it had screens; the popup made names from
    /// ids instead ("Factors multiples") until 24 Sep 2026, because the
    /// boundary it speaks through had no door to the lexicon (ADR-0026: names
    /// live in the core).
    pub fn titles(&self) -> Result<String, String> {
        brain_wire::titles(&self.session)
    }

    /// Everything after `after`, up to `limit` ops. See `brain_wire::ops_since`.
    #[wasm_bindgen(js_name = opsSince)]
    pub fn ops_since(&self, after: u64, limit: usize) -> Result<String, String> {
        brain_wire::ops_since(&self.session, after, limit)
    }

    /// Folds pulled ops in, by id. See `brain_wire::merge`.
    pub fn merge(&mut self, ops_json: &str) -> Result<String, String> {
        brain_wire::merge(&mut self.session, ops_json)
    }

    /// Every op answering one card writes: one, or two.
    ///
    /// See `brain_wire::review_ops`. A method rather than a free builder
    /// because it has to look in the loaded deck, and the reply is an array
    /// of pending ops for the caller to `append` in order.
    #[wasm_bindgen(js_name = reviewOps)]
    pub fn review_ops(
        &self,
        op_id: &str,
        at_ms: f64,
        card_id: &str,
        grade: u8,
        took_ms: u32,
    ) -> Result<String, String> {
        brain_wire::review_ops(&self.session, op_id, at_ms, card_id, grade, took_ms)
    }

    /// `reviewOps`, with what the reader allowed to be noticed. See
    /// `brain_wire::review_ops_observed`; the core drops both for a reader who
    /// has not allowed observing.
    #[wasm_bindgen(js_name = reviewOpsObserved)]
    #[allow(clippy::too_many_arguments)]
    pub fn review_ops_observed(
        &self,
        op_id: &str,
        at_ms: f64,
        card_id: &str,
        grade: u8,
        took_ms: u32,
        revealed_ms: Option<u32>,
        via: Option<String>,
    ) -> Result<String, String> {
        brain_wire::review_ops_observed(
            &self.session,
            op_id,
            at_ms,
            card_id,
            grade,
            took_ms,
            revealed_ms,
            via.as_deref(),
        )
    }

    /// How many review outcomes are available to fit against, and how many are needed.
    ///
    /// Fits the whole twenty-one weight set to this reader, and rebuilds.
    ///
    /// The expensive twin of [`Brain::refit`]. `steps` and `rounds` are the
    /// grid, in candidates and sweeps rather than milliseconds; 0 means the
    /// default for either. See `brain_wire::refit_all`.
    pub fn refit_all(&mut self, steps: u32, rounds: u32) -> Result<String, String> {
        brain_wire::refit_all(&mut self.session, steps, rounds)
    }

    /// How far this reader is from a full-weight fit, in reviews and in cards.
    ///
    /// See `brain_wire::weight_fit_progress`.
    pub fn weight_fit_progress(&self) -> Result<String, String> {
        brain_wire::weight_fit_progress(&self.session)
    }

    /// See `brain_wire::fit_progress`.
    #[wasm_bindgen(js_name = fitProgress)]
    pub fn fit_progress(&self) -> Result<String, String> {
        brain_wire::fit_progress(&self.session)
    }
}

/// Builds the op of the same name. See `brain_wire::capture_saved_op`.
#[wasm_bindgen(js_name = captureSavedOp)]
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
    seconds: Option<u32>,
) -> Result<String, String> {
    brain_wire::capture_saved_op(
        op_id,
        at_ms,
        capture_id,
        url,
        title,
        kind,
        content_hash,
        words,
        seconds,
    )
}

/// Builds the op of the same name. See `brain_wire::reminder_set_op`.
#[wasm_bindgen(js_name = reminderSetOp)]
pub fn reminder_set_op(
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
    remind_at_ms: f64,
) -> Result<String, String> {
    brain_wire::reminder_set_op(op_id, at_ms, capture_id, remind_at_ms)
}

/// Builds the op of the same name. See `brain_wire::reminder_cleared_op`.
#[wasm_bindgen(js_name = reminderClearedOp)]
pub fn reminder_cleared_op(
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
) -> Result<String, String> {
    brain_wire::reminder_cleared_op(op_id, at_ms, capture_id)
}

// ---- the phone on the same network (ADR-0069) ----
//
// Free functions: none of these needs a log. Hex and base64 cross as strings,
// so this boundary never passes bytes.

/// A PDF's words, as a note to keep (ADR-0127). See
/// `brain_wire::document_note`.
#[wasm_bindgen(js_name = documentNote)]
pub fn document_note(text: &str) -> Result<String, String> {
    brain_wire::document_note(text)
}

/// This device's public key. See `brain_wire::link::public_key`.
#[wasm_bindgen(js_name = linkPublic)]
pub fn link_public(secret_hex: &str) -> Result<String, String> {
    brain_wire::link::public_key(secret_hex)
}

/// Where a connector's copy is filed. See `brain_wire::link::lend_slot`.
/// ADR-0089.
#[wasm_bindgen(js_name = lendSlot)]
pub fn lend_slot(secret_hex: &str) -> Result<String, String> {
    brain_wire::link::lend_slot(secret_hex)
}

/// What the host keeps to recognise the phone's writes. See
/// `brain_wire::link::lend_proof`.
#[wasm_bindgen(js_name = lendProof)]
pub fn lend_proof(write_secret_hex: &str) -> Result<String, String> {
    brain_wire::link::lend_proof(write_secret_hex)
}

/// Seals a connector's copy. See `brain_wire::link::lend_seal`.
#[wasm_bindgen(js_name = lendSeal)]
pub fn lend_seal(secret_hex: &str, nonce_hex: &str, copy: &str) -> Result<String, String> {
    brain_wire::link::lend_seal(secret_hex, nonce_hex, copy)
}

/// Opens a connector's copy - the host's half. See
/// `brain_wire::link::lend_open`.
#[wasm_bindgen(js_name = lendOpen)]
pub fn lend_open(secret_hex: &str, body_base64: &str) -> Result<String, String> {
    brain_wire::link::lend_open(secret_hex, body_base64)
}

/// A reader's party key. See `brain_wire::party::party_key` (ADR-0096).
#[wasm_bindgen(js_name = partyKey)]
pub fn party_key(secret_hex: &str) -> Result<String, String> {
    brain_wire::party::party_key(secret_hex)
}

/// Seals for one partner. See `brain_wire::party::party_seal`.
#[wasm_bindgen(js_name = partySeal)]
pub fn party_seal(
    secret_hex: &str,
    their_public_hex: &str,
    nonce_hex: &str,
    text: &str,
) -> Result<String, String> {
    brain_wire::party::party_seal(secret_hex, their_public_hex, nonce_hex, text)
}

/// Opens a partner's box. See `brain_wire::party::party_open`.
#[wasm_bindgen(js_name = partyOpen)]
pub fn party_open(
    secret_hex: &str,
    their_public_hex: &str,
    sealed_base64: &str,
) -> Result<String, String> {
    brain_wire::party::party_open(secret_hex, their_public_hex, sealed_base64)
}

/// A typed party code, read. See `brain_wire::party::party_code`.
#[wasm_bindgen(js_name = partyCode)]
pub fn party_code(typed: &str) -> Result<String, String> {
    brain_wire::party::party_code(typed)
}

/// A new party code: what the host mints. See
/// `brain_wire::party::party_code_mint`.
#[wasm_bindgen(js_name = partyCodeMint)]
pub fn party_code_mint(random_hex: &str) -> Result<String, String> {
    brain_wire::party::party_code_mint(random_hex)
}

/// A QR code's rows. See `brain_wire::party::qr`.
#[wasm_bindgen(js_name = qr)]
pub fn qr(text: &str) -> Result<String, String> {
    brain_wire::party::qr(text)
}

/// The phone's commitment. See `brain_wire::link::commit`.
#[wasm_bindgen(js_name = linkCommit)]
pub fn link_commit(
    listener_secret_hex: &str,
    caller_public_hex: &str,
    listener_nonce_hex: &str,
) -> Result<String, String> {
    brain_wire::link::commit(listener_secret_hex, caller_public_hex, listener_nonce_hex)
}

/// The six digits, unchecked. See `brain_wire::link::pairing_digits`.
#[wasm_bindgen(js_name = linkDigits)]
pub fn link_digits(
    caller_public_hex: &str,
    listener_public_hex: &str,
    caller_nonce_hex: &str,
    listener_nonce_hex: &str,
) -> Result<String, String> {
    brain_wire::link::pairing_digits(
        caller_public_hex,
        listener_public_hex,
        caller_nonce_hex,
        listener_nonce_hex,
    )
}

/// The six digits, after checking the phone kept its promise. See
/// `brain_wire::link::checked_digits`.
#[wasm_bindgen(js_name = linkCheckedDigits)]
pub fn link_checked_digits(
    commit_hex: &str,
    caller_public_hex: &str,
    listener_public_hex: &str,
    caller_nonce_hex: &str,
    listener_nonce_hex: &str,
) -> Result<String, String> {
    brain_wire::link::checked_digits(
        commit_hex,
        caller_public_hex,
        listener_public_hex,
        caller_nonce_hex,
        listener_nonce_hex,
    )
}

/// The code for an address. See `brain_wire::link::where_code`.
#[wasm_bindgen(js_name = linkWhere)]
pub fn link_where(host: &str, slot: u8) -> Result<String, String> {
    brain_wire::link::where_code(host, slot)
}

/// Where a typed code points. See `brain_wire::link::find`.
#[wasm_bindgen(js_name = linkFind)]
pub fn link_find(code: &str) -> Result<String, String> {
    brain_wire::link::find(code)
}

/// Checks an endpoint before a key is kept for it. See `brain_wire::ai::check`.
#[wasm_bindgen(js_name = aiCheck)]
pub fn ai_check(endpoint_json: &str) -> Result<String, String> {
    brain_wire::ai::check(endpoint_json)
}

/// The providers a surface can offer. See `brain_wire::ai::providers`.
#[wasm_bindgen(js_name = aiProviders)]
pub fn ai_providers() -> Result<String, String> {
    brain_wire::ai::providers()
}

/// The op for a call that reached a provider. See `brain_wire::ai::call_made_op`.
#[wasm_bindgen(js_name = aiCallMadeOp)]
pub fn ai_call_made_op(
    op_id: &str,
    at_ms: f64,
    purpose: &str,
    tokens_in: u32,
    tokens_out: u32,
) -> Result<String, String> {
    brain_wire::ai::call_made_op(op_id, at_ms, purpose, tokens_in, tokens_out)
}

/// Builds the op that marks a passage. See `brain_wire::highlight_added_op`.
///
/// The `prefix` and `suffix` are what let the passage be found again after the
/// page re-renders — a character offset alone does not survive a page that
/// changed (I-7). `means` is `important`, `confusing` or `known`: a meaning,
/// not a colour, because the vocabulary is what can drive scheduling later.
#[wasm_bindgen(js_name = highlightAddedOp)]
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
    means: &str,
    note: Option<String>,
) -> Result<String, String> {
    brain_wire::highlight_added_op(
        op_id,
        at_ms,
        highlight_id,
        capture,
        exact,
        prefix,
        suffix,
        start_hint,
        means,
        note.as_deref(),
    )
}

/// Builds the op of the same name. See `brain_wire::capture_triaged_op`.
#[wasm_bindgen(js_name = captureTriagedOp)]
pub fn capture_triaged_op(
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
    state: &str,
) -> Result<String, String> {
    brain_wire::capture_triaged_op(op_id, at_ms, capture_id, state)
}

/// Builds the op of the same name. See `brain_wire::card_reviewed_op`.
#[wasm_bindgen(js_name = cardReviewedOp)]
pub fn card_reviewed_op(
    op_id: &str,
    at_ms: f64,
    card_id: &str,
    grade: u8,
    took_ms: u32,
) -> Result<String, String> {
    brain_wire::card_reviewed_op(op_id, at_ms, card_id, grade, took_ms)
}

/// Builds the op of the same name. See `brain_wire::card_created_op`.
#[wasm_bindgen(js_name = cardCreatedOp)]
pub fn card_created_op(
    op_id: &str,
    at_ms: f64,
    card_id: &str,
    concept: &str,
    prompt: &str,
    answer: &str,
) -> Result<String, String> {
    brain_wire::card_created_op(op_id, at_ms, card_id, concept, prompt, answer)
}

/// Builds the op of the same name. See `brain_wire::sources::concept_declared_op`.
#[wasm_bindgen(js_name = conceptDeclaredOp)]
pub fn concept_declared_op(
    op_id: &str,
    at_ms: f64,
    concept: &str,
    title: &str,
) -> Result<String, String> {
    brain_wire::sources::concept_declared_op(op_id, at_ms, concept, title)
}

/// Builds the op of the same name. See `brain_wire::concept_read_op`.
#[wasm_bindgen(js_name = conceptReadOp)]
pub fn concept_read_op(op_id: &str, at_ms: f64, concept: &str) -> Result<String, String> {
    brain_wire::concept_read_op(op_id, at_ms, concept)
}

/// Builds the op of the same name. See `brain_wire::notice_shown_op`.
#[wasm_bindgen(js_name = noticeShownOp)]
pub fn notice_shown_op(op_id: &str, at_ms: f64, notice: &str) -> Result<String, String> {
    brain_wire::notice_shown_op(op_id, at_ms, notice)
}

/// Builds the op of the same name. See `brain_wire::tone_chosen_op`.
#[wasm_bindgen(js_name = toneChosenOp)]
pub fn tone_chosen_op(op_id: &str, at_ms: f64, tone: &str) -> Result<String, String> {
    brain_wire::tone_chosen_op(op_id, at_ms, tone)
}

/// Builds a `PartnerPinned` op.
#[wasm_bindgen(js_name = partnerPinnedOp)]
pub fn partner_pinned_op(
    op_id: &str,
    at_ms: f64,
    partner: &str,
    name: &str,
) -> Result<String, String> {
    brain_wire::partner_pinned_op(op_id, at_ms, partner, name)
}

/// Builds a `PartnerReleased` op.
#[wasm_bindgen(js_name = partnerReleasedOp)]
pub fn partner_released_op(op_id: &str, at_ms: f64, partner: &str) -> Result<String, String> {
    brain_wire::partner_released_op(op_id, at_ms, partner)
}

/// Builds a `SharingAllowed` op. `grain` is `"nothing"`, `"shape"` or
/// `"warmth"`; anything else is an error rather than a default.
#[wasm_bindgen(js_name = sharingAllowedOp)]
pub fn sharing_allowed_op(op_id: &str, at_ms: f64, grain: &str) -> Result<String, String> {
    brain_wire::sharing_allowed_op(op_id, at_ms, grain)
}

/// Builds the op of the same name. See `brain_wire::routine_set_op`.
#[wasm_bindgen(js_name = routineSetOp)]
pub fn routine_set_op(
    op_id: &str,
    at_ms: f64,
    days: &str,
    hour: u8,
    minutes: u16,
) -> Result<String, String> {
    brain_wire::routine_set_op(op_id, at_ms, days, hour, minutes)
}

/// Builds the op of the same name. See `brain_wire::watching_allowed_op`.
#[wasm_bindgen(js_name = watchingAllowedOp)]
pub fn watching_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    brain_wire::watching_allowed_op(op_id, at_ms, granted)
}

/// Builds the op of the same name. See `brain_wire::asking_allowed_op`.
#[wasm_bindgen(js_name = askingAllowedOp)]
pub fn asking_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    brain_wire::asking_allowed_op(op_id, at_ms, granted)
}

/// Builds the op of the same name. See `brain_wire::focus_allowed_op`.
#[wasm_bindgen(js_name = focusAllowedOp)]
pub fn focus_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    brain_wire::focus_allowed_op(op_id, at_ms, granted)
}

/// Builds the op of the same name. See `brain_wire::observing_allowed_op`.
#[wasm_bindgen(js_name = observingAllowedOp)]
pub fn observing_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    brain_wire::observing_allowed_op(op_id, at_ms, granted)
}

/// Builds the op of the same name. See `brain_wire::adapting_allowed_op`.
#[wasm_bindgen(js_name = adaptingAllowedOp)]
pub fn adapting_allowed_op(op_id: &str, at_ms: f64, granted: bool) -> Result<String, String> {
    brain_wire::adapting_allowed_op(op_id, at_ms, granted)
}

/// Builds the op of the same name. See `brain_wire::catching_allowed_op`.
#[wasm_bindgen(js_name = catchingAllowedOp)]
pub fn catching_allowed_op(
    op_id: &str,
    at_ms: f64,
    source: &str,
    granted: bool,
) -> Result<String, String> {
    brain_wire::catching_allowed_op(op_id, at_ms, source, granted)
}

/// Builds the op of the same name. See `brain_wire::connector_allowed_op`.
#[wasm_bindgen(js_name = connectorAllowedOp)]
pub fn connector_allowed_op(
    op_id: &str,
    at_ms: f64,
    connector: &str,
    granted: bool,
) -> Result<String, String> {
    brain_wire::connector_allowed_op(op_id, at_ms, connector, granted)
}

/// Builds the op of the same name. See `brain_wire::drifting_allowed_op`.
#[wasm_bindgen(js_name = driftingAllowedOp)]
pub fn drifting_allowed_op(
    op_id: &str,
    at_ms: f64,
    granted: bool,
    places_json: &str,
    minutes: u32,
) -> Result<String, String> {
    brain_wire::drifting_allowed_op(op_id, at_ms, granted, places_json, minutes)
}

/// Builds the op of the same name. See `brain_wire::tasks::task_set_op` for
/// how an optional field says it is absent.
#[wasm_bindgen(js_name = taskSetOp)]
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
    brain_wire::tasks::task_set_op(
        op_id, at_ms, task, title, due_ms, planned_ms, minutes, concept, note, line, person,
        app, wrote_ms, via,
    )
}

/// Builds the op of the same name. See `brain_wire::tasks::task_done_op`.
#[wasm_bindgen(js_name = taskDoneOp)]
pub fn task_done_op(op_id: &str, at_ms: f64, task: &str, done: bool) -> Result<String, String> {
    brain_wire::tasks::task_done_op(op_id, at_ms, task, done)
}

/// Builds the op of the same name. See `brain_wire::tasks::task_dropped_op`.
#[wasm_bindgen(js_name = taskDroppedOp)]
pub fn task_dropped_op(op_id: &str, at_ms: f64, task: &str) -> Result<String, String> {
    brain_wire::tasks::task_dropped_op(op_id, at_ms, task)
}

/// Builds the op of the same name. See `brain_wire::tasks::keywords_set_op`.
#[wasm_bindgen(js_name = keywordsSetOp)]
pub fn keywords_set_op(op_id: &str, at_ms: f64, words_json: &str) -> Result<String, String> {
    brain_wire::tasks::keywords_set_op(op_id, at_ms, words_json)
}

/// Builds the op of the same name. See `brain_wire::note_pinned_op`.
#[wasm_bindgen(js_name = notePinnedOp)]
pub fn note_pinned_op(
    op_id: &str,
    at_ms: f64,
    note_id: &str,
    pinned: bool,
) -> Result<String, String> {
    brain_wire::note_pinned_op(op_id, at_ms, note_id, pinned)
}

/// Builds the op of the same name. See `brain_wire::note_archived_op`.
#[wasm_bindgen(js_name = noteArchivedOp)]
pub fn note_archived_op(
    op_id: &str,
    at_ms: f64,
    note_id: &str,
    archived: bool,
) -> Result<String, String> {
    brain_wire::note_archived_op(op_id, at_ms, note_id, archived)
}

/// Builds the op of the same name from a page's HTML. See
/// `brain_wire::finding::capture_read_op`.
#[wasm_bindgen(js_name = captureReadOp)]
pub fn capture_read_op(
    op_id: &str,
    at_ms: f64,
    capture_id: &str,
    html: &str,
) -> Result<String, String> {
    brain_wire::finding::capture_read_op(op_id, at_ms, capture_id, html)
}

/// Reads typed or spoken words as an intention (ADR-0116). See
/// `brain_wire::intentions::intention_read`.
#[wasm_bindgen(js_name = intentionRead)]
pub fn intention_read(
    text: &str,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    brain_wire::intentions::intention_read(text, now_ms, utc_offset_minutes)
}

/// The task typed or spoken words ask for (ADR-0116). See
/// `brain_wire::intentions::intention_task_op`.
#[wasm_bindgen(js_name = intentionTaskOp)]
pub fn intention_task_op(
    op_id: &str,
    at_ms: f64,
    task_id: &str,
    text: &str,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    brain_wire::intentions::intention_task_op(op_id, at_ms, task_id, text, utc_offset_minutes)
}

/// Builds the op of the same name. See `brain_wire::found_dates::date_hidden_op`.
#[wasm_bindgen(js_name = dateHiddenOp)]
pub fn date_hidden_op(
    op_id: &str,
    at_ms: f64,
    note_id: &str,
    block_id: &str,
    said: &str,
    hidden: bool,
) -> Result<String, String> {
    brain_wire::found_dates::date_hidden_op(op_id, at_ms, note_id, block_id, said, hidden)
}

/// Builds the op of the same name. See `brain_wire::signals::signal_allowed_op`.
#[wasm_bindgen(js_name = signalAllowedOp)]
pub fn signal_allowed_op(
    op_id: &str,
    at_ms: f64,
    signal: &str,
    allowed: bool,
) -> Result<String, String> {
    brain_wire::signals::signal_allowed_op(op_id, at_ms, signal, allowed)
}

/// Builds the op of the same name. See `brain_wire::butler::butler_set_op`.
#[wasm_bindgen(js_name = butlerSetOp)]
pub fn butler_set_op(
    op_id: &str,
    at_ms: f64,
    name: &str,
    speaks: bool,
    morning: i32,
    evening: i32,
) -> Result<String, String> {
    brain_wire::butler::butler_set_op(op_id, at_ms, name, speaks, morning, evening)
}

/// Builds the op of the same name. See `brain_wire::butler::mood_noted_op`.
#[wasm_bindgen(js_name = moodNotedOp)]
pub fn mood_noted_op(op_id: &str, at_ms: f64, mood: &str) -> Result<String, String> {
    brain_wire::butler::mood_noted_op(op_id, at_ms, mood)
}

/// Builds the op of the same name. See `brain_wire::butler::nudge_heard_op`.
#[wasm_bindgen(js_name = nudgeHeardOp)]
pub fn nudge_heard_op(
    op_id: &str,
    at_ms: f64,
    kind: &str,
    sent_ms: f64,
    opened: bool,
) -> Result<String, String> {
    brain_wire::butler::nudge_heard_op(op_id, at_ms, kind, sent_ms, opened)
}

/// Builds the reader's Edit Today (ADR-0195). See `brain_wire::today_set_op`.
#[wasm_bindgen(js_name = todaySetOp)]
pub fn today_set_op(
    op_id: &str,
    at_ms: f64,
    setup: &str,
    bands: &str,
    tiles: &str,
) -> Result<String, String> {
    brain_wire::today_set_op(op_id, at_ms, setup, bands, tiles)
}

/// Builds the op of the same name. See `brain_wire::feature_enabled_op`.
#[wasm_bindgen(js_name = featureEnabledOp)]
pub fn feature_enabled_op(op_id: &str, at_ms: f64, feature: &str) -> Result<String, String> {
    brain_wire::feature_enabled_op(op_id, at_ms, feature)
}

/// Builds the op of the same name. See `brain_wire::feature_dismissed_op`.
#[wasm_bindgen(js_name = featureDismissedOp)]
pub fn feature_dismissed_op(op_id: &str, at_ms: f64, feature: &str) -> Result<String, String> {
    brain_wire::feature_dismissed_op(op_id, at_ms, feature)
}

/// Builds the op of the same name. See `brain_wire::exam_chosen_op`.
#[wasm_bindgen(js_name = examChosenOp)]
pub fn exam_chosen_op(op_id: &str, at_ms: f64, exam: &str) -> Result<String, String> {
    brain_wire::exam_chosen_op(op_id, at_ms, exam)
}

/// Builds the op of the same name. See `brain_wire::exam_dropped_op`.
#[wasm_bindgen(js_name = examDroppedOp)]
pub fn exam_dropped_op(op_id: &str, at_ms: f64, exam: &str) -> Result<String, String> {
    brain_wire::exam_dropped_op(op_id, at_ms, exam)
}

/// Builds the op of the same name. See `brain_wire::goal_set_op`.
#[wasm_bindgen(js_name = goalSetOp)]
pub fn goal_set_op(
    op_id: &str,
    at_ms: f64,
    exam: &str,
    sitting_on_ms: f64,
) -> Result<String, String> {
    brain_wire::goal_set_op(op_id, at_ms, exam, sitting_on_ms)
}

/// Builds the op of the same name. See `brain_wire::suggestion_followed_op`.
#[wasm_bindgen(js_name = suggestionFollowedOp)]
pub fn suggestion_followed_op(op_id: &str, at_ms: f64, kind: &str) -> Result<String, String> {
    brain_wire::suggestion_followed_op(op_id, at_ms, kind)
}

#[cfg(test)]
mod tests {
    use super::*;

    const CURRENT: u32 = brain_core::SCHEMA_VERSION;

    fn capture(n: u64) -> String {
        capture_saved_op(
            &format!("op-{n}"),
            (n as f64) * 1_000.0,
            &format!("cap-{n}"),
            &format!("https://example.test/{n}"),
            &format!("Item {n}"),
            "article",
            &format!("hash-{n}"),
            440,
            None,
        )
        .expect("builds")
    }

    #[derive(serde::Deserialize)]
    struct LitShape {
        concept: String,
        state: String,
    }

    #[derive(serde::Deserialize)]
    struct WorkingsShape {
        concept: String,
        state: String,
        rests_on: Vec<LitShape>,
        made_of: Vec<LitShape>,
        same_principles: Vec<LitShape>,
        same_principles_total: usize,
        gaps: Vec<String>,
    }

    fn names(lit: &[LitShape]) -> Vec<&str> {
        lit.iter().map(|one| one.concept.as_str()).collect()
    }

    fn states(lit: &[LitShape]) -> Vec<&str> {
        lit.iter().map(|one| one.state.as_str()).collect()
    }

    #[derive(serde::Deserialize)]
    struct TodayShape {
        inbox_count: usize,
        inbox_minutes: u32,
        offer: Option<String>,
    }

    #[derive(serde::Deserialize)]
    struct ImportShape {
        added: usize,
        already_had: usize,
        from_schema: u32,
        ops: Vec<serde_json::Value>,
    }

    #[test]
    fn a_log_survives_a_round_trip_through_a_file() {
        let mut brain = Brain::new();
        for n in 1..=3 {
            brain.append(&capture(n)).expect("appends");
        }
        let archive = brain.export(0.0).expect("exports");

        let mut restored = Brain::new();
        let outcome: ImportShape =
            serde_json::from_str(&restored.import(&archive).expect("imports"))
                .expect("decodes");

        assert_eq!(outcome.added, 3);
        assert_eq!(outcome.already_had, 0);
        assert_eq!(outcome.from_schema, CURRENT);
        assert_eq!(outcome.ops.len(), 3, "the caller gets exactly what to persist");
        assert_eq!(restored.op_count(), 3);
    }

    #[test]
    fn importing_a_file_that_is_not_an_archive_says_so_in_words() {
        let mut brain = Brain::new();

        let not_json = brain.import("this is a photo, actually").expect_err("refuses");
        assert!(not_json.contains("not JSON"), "got {not_json}");

        let not_ours = brain
            .import(r#"{"app":"notion","format":1,"schema":1,"exported_at":0,"ops":[]}"#)
            .expect_err("refuses");
        assert!(not_ours.contains("notion"), "got {not_ours}");

        assert_eq!(brain.op_count(), 0, "a refused import changed nothing");
    }

    /// The bug this whole seam exists to prevent, at the boundary the extension
    /// actually calls. A worker wakes, replays the store, and records one more
    /// thing: that op must not reuse a position the store already has, because
    /// IndexedDB is keyed by it and `put` would overwrite.
    #[test]
    fn recording_after_a_reload_does_not_reuse_a_stored_position() {
        let mut first = Brain::new();
        for n in 1..=3 {
            first.append(&capture(n)).expect("appends");
        }
        let stored = first.export(0.0).expect("exports");
        let ops =
            serde_json::from_str::<serde_json::Value>(&stored).expect("json")["ops"].clone();

        let mut woken = Brain::new();
        woken.load(CURRENT, &ops.to_string()).expect("loads");
        assert_eq!(woken.op_count(), 3, "the log came back, not just the projections");

        let next = woken.append(&capture(4)).expect("appends");
        assert!(next.contains("\"seq\":4"), "got {next}");
    }

    #[test]
    fn appending_returns_a_sequenced_op() {
        let mut brain = Brain::new();
        let committed = brain.append(&capture(1)).expect("appends");

        assert!(committed.contains("\"seq\":1"));
        assert_eq!(brain.op_count(), 1);
        assert_eq!(brain.head(), 1);
    }

    #[test]
    fn a_replayed_op_is_recognised_and_not_double_counted() {
        let mut brain = Brain::new();
        let op = capture(1);
        brain.append(&op).expect("appends");
        brain.append(&op).expect("appends");

        assert_eq!(brain.op_count(), 1, "the same op id must land once");
    }

    #[test]
    fn loading_stored_ops_rebuilds_everything() {
        let mut writer = Brain::new();
        let stored: Vec<String> =
            (1..=3).map(|n| writer.append(&capture(n)).expect("appends")).collect();

        let mut reader = Brain::new();
        let count = reader.load(CURRENT, &format!("[{}]", stored.join(","))).expect("loads");

        assert_eq!(count, 3);
        let today: TodayShape =
            serde_json::from_str(&reader.today(10_000.0).expect("today")).expect("json");
        assert_eq!(today.inbox_count, 3);
        assert_eq!(today.inbox_minutes, 6);
    }

    #[test]
    fn a_v1_log_is_migrated_on_the_way_in() {
        // The extensibility test that matters: yesterday's data still loads.
        let stored = r#"[{
            "id": "op-1", "seq": 1, "at": 0,
            "kind": {
                "op": "capture_saved", "capture": "cap-1",
                "url": "https://example.test/1", "title": "Old article",
                "kind": "article", "content_hash": "hash-1"
            }
        }]"#;

        let mut brain = Brain::new();
        assert_eq!(brain.load(1, stored).expect("migrates and loads"), 1);

        let today: TodayShape =
            serde_json::from_str(&brain.today(1_000.0).expect("today")).expect("json");
        assert_eq!(today.inbox_count, 1);
        // Unmeasured rather than invented - v1 never counted words.
        assert_eq!(today.inbox_minutes, 0);
    }

    #[test]
    fn a_log_from_a_newer_build_is_refused_with_a_readable_reason() {
        let mut brain = Brain::new();
        let error = brain.load(CURRENT + 1, "[]").expect_err("must refuse");
        assert!(error.contains("newer build"), "got {error}");
    }

    #[test]
    fn the_migration_plan_explains_itself() {
        let plan = Brain::migration_plan(1).expect("plans");
        assert!(plan.contains("words"), "got {plan}");
        assert_eq!(Brain::migration_plan(CURRENT).expect("plans"), "[]");
    }

    #[test]
    fn malformed_stored_ops_are_refused_whole() {
        let mut brain = Brain::new();
        assert!(brain.load(CURRENT, "[{\"nonsense\":true}]").is_err());
        assert_eq!(brain.op_count(), 0);
    }

    /// A zipper, its principles and its parts - the book's own example.
    fn a_zipper() -> Vec<String> {
        let edge = |n: u64, from: &str, kind: &str, to: &str| {
            format!(
                r#"{{"id":"op-e{n}","at":{n}000,"kind":{{"op":"edge_asserted","from":"{from}","to":"{to}","kind":"{kind}"}}}}"#
            )
        };

        vec![
            edge(1, "inclined-plane", "requires", "zipper"),
            edge(2, "friction", "requires", "zipper"),
            edge(3, "slider", "part_of", "zipper"),
            // The screw stands on the inclined plane too. That shared principle
            // is what puts it on the zipper's page.
            edge(4, "inclined-plane", "requires", "screw"),
        ]
    }

    #[test]
    fn a_workings_page_crosses_the_boundary_whole() {
        let mut brain = Brain::new();
        for op in a_zipper() {
            brain.append(&op).expect("appends");
        }

        let page: WorkingsShape =
            serde_json::from_str(&brain.workings("zipper", 0.0).expect("workings"))
                .expect("json");

        assert_eq!(page.concept, "zipper");
        assert_eq!(names(&page.rests_on), ["friction", "inclined-plane"]);
        assert_eq!(names(&page.made_of), ["slider"]);
        assert_eq!(names(&page.same_principles), ["screw"]);
        assert_eq!(page.same_principles_total, 1);
    }

    #[test]
    fn the_same_page_arrives_warmer_for_a_reader_who_has_been_here() {
        // The claim the whole feature rests on, asserted at the boundary this
        // time: two readers, one graph, two different pages.
        let mut stranger = Brain::new();
        for op in a_zipper() {
            stranger.append(&op).expect("appends");
        }

        let mut reader = Brain::new();
        for op in a_zipper() {
            reader.append(&op).expect("appends");
        }
        reader
            .append(&concept_read_op("op-r1", 1_000.0, "inclined-plane").expect("builds"))
            .expect("appends");

        let cold: WorkingsShape =
            serde_json::from_str(&stranger.workings("zipper", 2_000.0).expect("workings"))
                .expect("json");
        let warm: WorkingsShape =
            serde_json::from_str(&reader.workings("zipper", 2_000.0).expect("workings"))
                .expect("json");

        assert_eq!(states(&cold.rests_on), ["unlit", "unlit"]);
        assert_eq!(states(&warm.rests_on), ["unlit", "seen"], "friction cold, the plane lit");

        // Named, not gating: the page still arrives whole for both.
        assert_eq!(cold.gaps.len(), 2);
        assert_eq!(
            warm.gaps,
            ["friction", "inclined-plane"],
            "seen is exposure, not a foundation"
        );
        assert_eq!(warm.rests_on.len(), 2);
    }

    #[test]
    fn a_page_for_something_nobody_has_ever_touched_is_empty_not_an_error() {
        // Curiosity has to be able to arrive anywhere, including at a concept
        // the graph has never heard of. An error here would be a gate.
        let brain = Brain::new();
        let page: WorkingsShape =
            serde_json::from_str(&brain.workings("the-mammoth", 0.0).expect("workings"))
                .expect("json");

        assert_eq!(page.concept, "the-mammoth");
        assert_eq!(page.state, "unlit");
        assert!(page.rests_on.is_empty() && page.gaps.is_empty());
    }

    #[test]
    fn reading_a_page_lights_its_subject_and_nothing_else() {
        let mut brain = Brain::new();
        for op in a_zipper() {
            brain.append(&op).expect("appends");
        }
        brain
            .append(&concept_read_op("op-r1", 1_000.0, "zipper").expect("builds"))
            .expect("appends");

        let page: WorkingsShape =
            serde_json::from_str(&brain.workings("zipper", 2_000.0).expect("workings"))
                .expect("json");

        assert_eq!(page.state, "seen", "the subject lights");
        assert_eq!(
            states(&page.rests_on),
            ["unlit", "unlit"],
            "seeing a principle named on a page is not reading about it"
        );
    }

    #[derive(serde::Deserialize)]
    struct PlanStepShape {
        kind: String,
        said: String,
        url: Option<String>,
    }

    #[derive(serde::Deserialize)]
    struct CheckInShape {
        tone: String,
        said: Option<String>,
        notice: Option<String>,
        plan: Vec<PlanStepShape>,
    }

    #[test]
    fn the_companion_arrives_with_a_sentence_already_written() {
        // The point of the whole tier: no model ran, and it still speaks.
        let mut brain = Brain::new();
        for n in 1..=6 {
            brain.append(&capture(n)).expect("appends");
        }

        let check: CheckInShape =
            serde_json::from_str(&brain.check_in(10_000.0, 30, 0).expect("checks in"))
                .expect("json");

        assert_eq!(check.tone, "plain");
        assert_eq!(check.notice.as_deref(), Some("reading_without_reviewing"));
        let said = check.said.expect("a sentence");
        assert!(said.contains('6'), "the evidence travels with it: {said}");
    }

    #[test]
    fn a_chosen_tone_reaches_the_words() {
        let mut brain = Brain::new();
        for n in 1..=6 {
            brain.append(&capture(n)).expect("appends");
        }
        brain
            .append(&tone_chosen_op("op-tone", 5_000.0, "roast").expect("builds"))
            .expect("appends");

        let check: CheckInShape =
            serde_json::from_str(&brain.check_in(10_000.0, 30, 0).expect("checks in"))
                .expect("json");

        assert_eq!(check.tone, "roast");
        assert_eq!(
            check.notice.as_deref(),
            Some("reading_without_reviewing"),
            "tone changes the words, never the finding"
        );
    }

    #[test]
    fn a_heard_notice_does_not_come_back() {
        let mut brain = Brain::new();
        for n in 1..=6 {
            brain.append(&capture(n)).expect("appends");
        }
        brain
            .append(
                &notice_shown_op("op-heard", 6_000.0, "reading_without_reviewing")
                    .expect("builds"),
            )
            .expect("appends");

        let check: CheckInShape =
            serde_json::from_str(&brain.check_in(10_000.0, 30, 0).expect("checks in"))
                .expect("json");

        assert_ne!(check.notice.as_deref(), Some("reading_without_reviewing"));
    }

    #[test]
    fn a_plan_step_carries_what_it_takes_to_open_it() {
        // The surface must not have to join the plan against the inbox to find
        // a url - a join is where two lists quietly disagree.
        let mut brain = Brain::new();
        brain.append(&capture(1)).expect("appends");

        let check: CheckInShape =
            serde_json::from_str(&brain.check_in(10_000.0, 30, 0).expect("checks in"))
                .expect("json");

        let read =
            check.plan.iter().find(|step| step.kind == "read").expect("something to read");
        assert_eq!(read.url.as_deref(), Some("https://example.test/1"));
        assert!(read.said.contains("Item 1"), "{}", read.said);
    }

    #[test]
    fn a_routine_refuses_a_day_that_is_not_one() {
        let error = routine_set_op("op-1", 0.0, "mon,funday", 19, 40).expect_err("must refuse");
        assert!(error.contains("funday"), "the error names the bad value: {error}");

        assert!(routine_set_op("op-1", 0.0, "", 19, 40).is_err(), "a routine needs a day");
        assert!(routine_set_op("op-1", 0.0, "mon", 25, 40).is_err(), "25 is not an hour");
        assert!(
            routine_set_op("op-1", 0.0, "mon, wed ,fri", 19, 40).is_ok(),
            "spaces are fine"
        );
    }

    #[test]
    fn an_unknown_tone_or_notice_is_named_in_the_error() {
        let error = tone_chosen_op("op-1", 0.0, "sarcastic").expect_err("must refuse");
        assert!(error.contains("sarcastic"), "{error}");

        let error =
            notice_shown_op("op-1", 0.0, "you_are_doing_great").expect_err("must refuse");
        assert!(error.contains("you_are_doing_great"), "{error}");
    }

    #[test]
    fn an_unknown_capture_kind_is_named_in_the_error() {
        let error = capture_saved_op(
            "op-1",
            0.0,
            "cap-1",
            "https://x.test",
            "T",
            "podcast",
            "h",
            100,
            None,
        )
        .expect_err("unknown kind");
        assert!(error.contains("podcast"), "the error should name the bad value");
    }

    #[test]
    fn today_reports_an_offer_once_a_rung_is_earned() {
        let mut brain = Brain::new();
        for n in 1..=5 {
            brain.append(&capture(n)).expect("appends");
        }

        let today: TodayShape =
            serde_json::from_str(&brain.today(10_000.0).expect("today")).expect("json");
        assert_eq!(today.offer.as_deref(), Some("highlighting"));
    }

    #[test]
    fn the_new_endpoints_are_valid_json_when_empty() {
        let brain = Brain::new();
        assert_eq!(brain.diagnose(0.0).expect("diagnoses"), "[]");
        assert_eq!(brain.forgetting(0.0).expect("forgetting"), "[]");
        assert_eq!(brain.map_nodes(0.0).expect("nodes"), "[]");
        assert_eq!(brain.due_cards(0.0).expect("due cards"), "[]");
    }

    #[test]
    fn a_due_card_crosses_the_boundary_with_everything_needed_to_ask_it() {
        const DAY: f64 = 86_400_000.0;

        let mut brain = Brain::new();
        brain
            .append(
                r#"{"id":"op-c","at":0,"kind":{"op":"card_created","card":"card-1",
                    "concept":"quant/ratio","source":null,
                    "prompt":"a:b = 3:4, b:c = 6:5. a:c?","answer":"9:10"}}"#,
            )
            .expect("creates a card");
        brain
            .append(
                r#"{"id":"op-r","at":0,"kind":{"op":"card_reviewed","card":"card-1",
                    "grade":"good","took_ms":3200}}"#,
            )
            .expect("reviews it");

        let due: Vec<DueShape> =
            serde_json::from_str(&brain.due_cards(40.0 * DAY).expect("due cards"))
                .expect("json");

        assert_eq!(due.len(), 1);
        assert_eq!(due[0].card, "card-1");
        assert_eq!(due[0].prompt, "a:b = 3:4, b:c = 6:5. a:c?");
        assert_eq!(due[0].answer, "9:10");
        assert!(due[0].recall < 0.9);

        // Four buttons, worst first, each further out than the last. The UI
        // renders this array in order and must never have to sort it.
        let grades: Vec<u8> = due[0].schedule.iter().map(|s| s.grade).collect();
        assert_eq!(grades, vec![1, 2, 3, 4]);
        for pair in due[0].schedule.windows(2) {
            assert!(pair[1].interval_days >= pair[0].interval_days);
        }
    }

    #[test]
    fn recall_can_be_asked_about_a_future_date() {
        const DAY: f64 = 86_400_000.0;

        let mut brain = Brain::new();
        brain
            .append(
                r#"{"id":"op-c","at":0,"kind":{"op":"card_created","card":"card-1",
                    "concept":"quant/ratio","source":null,"prompt":"q","answer":"a"}}"#,
            )
            .expect("creates a card");
        brain
            .append(
                r#"{"id":"op-r","at":0,"kind":{"op":"card_reviewed","card":"card-1",
                    "grade":"good","took_ms":3200}}"#,
            )
            .expect("reviews it");

        // The forgetting curve is drawn by walking this forward. Memory only
        // decays, so the walk must be monotonically downward.
        let mut previous = 1.1;
        for day in [0.0, 5.0, 15.0, 40.0, 120.0] {
            let recall = brain.recall_on("quant/ratio", day * DAY);
            assert!(recall <= previous, "recall rose between samples at day {day}");
            assert!((0.0..=1.0).contains(&recall));
            previous = recall;
        }
    }

    #[test]
    fn a_review_op_refuses_a_grade_the_model_does_not_have() {
        assert!(card_reviewed_op("op-1", 0.0, "card-1", 3, 3200).is_ok());

        let refused = card_reviewed_op("op-1", 0.0, "card-1", 5, 3200).expect_err("refuses");
        assert!(refused.contains('5'), "the message must name the bad value: {refused}");
        assert!(card_reviewed_op("op-1", 0.0, "card-1", 0, 3200).is_err());
    }

    #[derive(serde::Deserialize)]
    struct DueShape {
        card: String,
        prompt: String,
        answer: String,
        recall: f64,
        schedule: Vec<ScheduledShape>,
    }

    #[derive(serde::Deserialize)]
    struct ScheduledShape {
        grade: u8,
        #[serde(rename = "intervalDays")]
        interval_days: f64,
    }

    #[test]
    fn schema_version_is_exposed_for_the_caller_to_check() {
        assert_eq!(Brain::schema_version(), brain_core::SCHEMA_VERSION);
    }
}
