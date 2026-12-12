/*
 * brain.h - the C ABI for the Constellation core.
 *
 * Hand-written, not generated. It is small enough that a generator would be
 * one more build step to break, and a header someone reads is worth more than
 * one someone regenerates. If you change `crates/ffi/src/lib.rs`, change this
 * in the same commit - `crates/ffi/tests/header.rs` fails if the two disagree
 * about which functions exist.
 *
 * ============================ THE THREE RULES ============================
 *
 * 1. EVERY non-NULL char* this library returns must be freed with
 *    brain_string_free(). No exceptions - payloads and error messages alike.
 *
 * 2. NULL means failure. Call brain_last_error() to find out why. It returns
 *    NULL when the last call succeeded, and the string it returns must also be
 *    freed (see rule 1).
 *
 * 3. Every pointer argument may be NULL. You get a failure, never a crash.
 *
 * =========================================================================
 *
 * Threading: a BrainHandle is not thread-safe and this library does no
 * locking. One handle per thread, or serialise access yourself. Two handles
 * over the same stored log is fine - that is just two replays of the same ops.
 *
 * Time: every `now_ms` is milliseconds since the Unix epoch, UTC. The core
 * holds no clock and no timezone, which is what makes replay reproducible - so
 * anything needing either takes it as an argument.
 *
 * Everything returned is JSON, UTF-8, without a byte-order mark.
 */

#ifndef BRAIN_H
#define BRAIN_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Opaque. Create with brain_open() (or brain_new()), destroy with brain_free(). */
typedef struct Brain BrainHandle;

/* ---- lifecycle ---- */

/* Opens a brain backed by a file, replaying whatever is already in it.
 *
 * THIS IS WHAT AN APP SHOULD CALL. It replaces brain_new() plus your own
 * storage plus brain_load(): the file and its parent directories are created
 * if missing, every op in it is replayed, and from then on each op is written
 * through and flushed before the call that made it returns.
 *
 * Pass a path inside your app's private directory - Application Support on
 * iOS, filesDir on Android. It is a text file with one op per line; `.jsonl`
 * by convention, and nothing stops you reading it.
 *
 * NULL if the file cannot be opened or is damaged beyond repair. There is no
 * handle to hang the reason on, so it goes to stderr - Logcat on Android, the
 * Xcode console on iOS. */
BrainHandle *brain_open(const char *path);

/* How many bytes an interrupted write cost when this handle was opened.
 *
 * Zero for a clean open, an in-memory handle, or a NULL one. Non-zero means
 * the app or the device stopped mid-append and the partial op was discarded -
 * usually the review someone was part-way through. Worth telling them. */
uint64_t brain_recovered(BrainHandle *handle);

/* Creates an empty brain that persists NOTHING.
 *
 * For tests and tools. An app wants brain_open(). NULL only if allocation
 * failed. */
BrainHandle *brain_new(void);

/* Destroys a brain. NULL is accepted and ignored. Never free twice. */
void brain_free(BrainHandle *handle);

/* Why the last call on this handle returned NULL, or NULL if it succeeded.
 * Caller frees. */
char *brain_last_error(BrainHandle *handle);

/* What every call on this handle has cost since it was opened or last reset
 * (ADR-0160): [{"call","calls","total_us","max_us"}], costliest first. "open"
 * is the replay. Caller frees. */
char *brain_costs(BrainHandle *handle);

/* Forgets what the meter measured. */
void brain_costs_reset(BrainHandle *handle);

/* Whether this handle has stopped: a caught panic (ADR-0084), or a call that
 * failed after taking ops into memory - a write to the log file that failed,
 * say, or a brain_load() refused part way. Memory then holds ops the caller
 * was told were not kept. True means every further call refuses and the
 * caller must open a new handle, which replays the log. There is no way to
 * un-poison a handle. */
bool brain_poisoned(BrainHandle *handle);

/* Frees a string this library returned. NULL is accepted and ignored. */
void brain_string_free(char *text);

/* The op schema this build speaks. Compare against what your store recorded
 * before loading it. */
uint32_t brain_schema_version(void);

/* ---- writing ---- */

/* Replays stored ops, migrating older ones forward first.
 *
 * Only for a handle from brain_new() with storage of your own. A handle from
 * brain_open() has already replayed its file; calling this as well would fold
 * every op in twice.
 * `ops_json` is a JSON array of committed ops.
 * Returns how many were replayed, or -1 on failure.
 *
 * A log from a NEWER schema than this build is refused rather than guessed at.
 * Call this once at launch, before anything else.
 *
 * A log refused part way - two ops claiming one position - has already taken
 * the ops before that one, so it also poisons the handle (brain_poisoned());
 * one refused before taking any leaves the handle as it was. */
int64_t brain_load(BrainHandle *handle, uint32_t stored_version, const char *ops_json);

/* Records something that happened. Takes a pending op as JSON; returns the
 * committed op, carrying the sequence number your store should key on.
 *
 * A handle from brain_open() has ALREADY written it to disk and flushed before
 * returning - you do not persist anything. Only a brain_new() handle with
 * storage of your own needs you to. Either way, persist what comes BACK: what
 * you sent in has no sequence number. */
char *brain_append(BrainHandle *handle, const char *pending_json);

/* ---- reading ---- */

/* Everything a home screen needs, in one call. */
char *brain_today(BrainHandle *handle, double now_ms);

/* Saved things awaiting triage, newest first. */
/**
 * Where the reader stands with the app, and how long they have stood there.
 *
 * The one call a surface needs to decide how much of itself to draw:
 * `{ rapport, active_days, archetype }`. Rapport is counted in days the
 * reader actually did something, never days since install.
 *
 * Takes the clock offset because "days you showed up" is a fact about a life
 * rather than about a moment.
 */
char *brain_phase(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes);

char *brain_inbox(BrainHandle *handle);

/* Everything already saved carrying this exact content, in the same shape
 * brain_inbox() answers. Ask before writing a CaptureSaved: the library has
 * matched on content hash since it was written, and until this existed nothing
 * could reach that, so the same article saved twice became two of it. */
char *brain_duplicates_of_hash(BrainHandle *handle, const char *content_hash);

/* What a share from another app becomes (ADR-0102): {"kind": "link", "op",
 * "capture", "title", "url", "video"} with a CaptureSaved op to append,
 * {"kind": "duplicate", "capture", "title"}, {"kind": "text", "text"} to keep
 * as a note, or {"kind": "nothing"}. subject may be null. Appends nothing. */
char *brain_keep_shared(BrainHandle *handle, const char *op_id, double at_ms,
                        const char *capture, const char *text, const char *subject);

/* Concepts and their temperatures, for drawing the map. Only concepts the user
 * has touched - the untouched remainder of a syllabus is yours to draw from
 * your own copy. */
char *brain_map_nodes(BrainHandle *handle, double now_ms);

/* Every curated edge, as {from, kind, to}. The other half of the map: the nodes
 * call answers only what has been touched, so the shape of the world comes from
 * here rather than from you parsing the content bundle a second time.
 *
 * Takes no clock, deliberately - the shape of a syllabus is not a fact about a
 * moment. */
char *brain_map_edges(BrainHandle *handle);

/* ---- notes, highlights and links: the second brain ---- */

/* Every note, newest work first: title, opening line, word count, and what
 * links to it. The `Notes` projection has been folded on every op since it was
 * written and had no door on this boundary until 6 Sep 2026. */
char *brain_notes(BrainHandle *handle);

/* One note opened: blocks in order, its [[links]], its #tags, and the notes
 * that point at it. Answers the JSON null for a note that does not exist. */
char *brain_note_page(BrainHandle *handle, const char *note_id);

/* Titles that are linked to and do not exist yet - unresolved links, and also
 * a writing prompt. */
char *brain_wanted_notes(BrainHandle *handle);

/* Turns an edited note into the ops that bring it up to date - the call an
 * editor is built on. The reader edits one piece of text and the core works out
 * which existing block each line IS, so an unchanged paragraph keeps its id and
 * every highlight and card anchored to it survives (I-7). Writing block ops
 * from your own diff breaks that on the first inserted paragraph, silently.
 *
 * `fresh_ids_json` is a JSON array of block ids you minted; only genuinely new
 * blocks draw from it. Returns a JSON array of ops to append, empty when
 * nothing changed. */
char *brain_note_save_ops(BrainHandle *handle, const char *op_id_prefix, double at_ms,
                          const char *note_id, const char *text,
                          const char *fresh_ids_json);

/* A new, empty, untitled note. The title and the first block are separate ops
 * so a surface can make the page before the reader has decided either. */
char *brain_note_created_op(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *note_id);

char *brain_note_titled_op(BrainHandle *handle, const char *op_id, double at_ms,
                           const char *note_id, const char *title);

/* The notes on one shelf, each with a glimpse, and the shelf's labels
 * (ADR-0110): one answer for Today's band and for the grid. `archived` picks
 * the shelf; `label` narrows it to one #tag, NULL or empty for all; `limit` is
 * how many notes, zero for all; `lines` is how much of each glimpse. */
char *brain_note_shelf(BrainHandle *handle, bool archived, const char *label,
                       uint32_t limit, uint32_t lines);

/* A note kept at the top of the shelf, or let go of (ADR-0110). */
char *brain_note_pinned_op(BrainHandle *handle, const char *op_id, double at_ms,
                           const char *note_id, bool pinned);

/* A note put away, or brought back. About the shelf only: its cards stay due
 * and its concepts stay lit (I-81). */
char *brain_note_archived_op(BrainHandle *handle, const char *op_id, double at_ms,
                             const char *note_id, bool archived);

/* Ticks or unticks one box in a note: the box's own block, rewritten in the one
 * character inside the box so it keeps its id (I-7). A JSON array of ops to
 * append, empty when the box was already in that state. */
char *brain_note_check_ops(BrainHandle *handle, const char *op_id_prefix, double at_ms,
                           const char *note_id, const char *block_id, bool done);

/* A CaptureRead op from a saved page's HTML (ADR-0115): the core reads the page,
 * the op keeps its words. Answers {op, words, title}; an error for a page with
 * no words, which stays a bookmark. */
char *brain_capture_read_op(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *capture_id, const char *html);

/* Searches notes, saved pages (titles and words) and marked passages, each
 * switched by its flag, all three when none is set. `limit` zero is fifty. */
char *brain_search(BrainHandle *handle, const char *query, bool captures, bool notes,
                   bool highlights, uint32_t limit, double now_ms);

/* What else is about the same thing as one note or saved page, most related
 * first, each with why. `kind` is "note" or "capture"; `limit` zero is five. */
char *brain_related(BrainHandle *handle, const char *kind, const char *id, uint32_t limit);

/* Reads typed or spoken words as an intention - what the reader said they
 * would do, and when (ADR-0116). Answers {title, said, due_ms, planned_ms,
 * all_day, deadline, marked}, or the JSON null for words that say when and
 * not what. */
char *brain_intention_read(BrainHandle *handle, const char *text, double now_ms,
                           int16_t utc_offset_minutes);

/* The TaskSet that typed or spoken words ask for: the core's title, due and
 * planned time. An error for words that are not an intention. */
char *brain_intention_task_op(BrainHandle *handle, const char *op_id, double at_ms,
                              const char *task_id, const char *text,
                              int16_t utc_offset_minutes);

/* The intentions in the reader's notes. `note_id` NULL or empty is what the
 * task list offers - not on the list, written lately, newest first; a note's
 * id is every one in it, each with the task made from it. `limit` zero is
 * all. */
char *brain_note_intentions(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                            const char *note_id, uint32_t limit);

/* The TaskSet for one intention found in a note, named by note, block and
 * line; its source is that line. */
char *brain_note_intention_task_op(BrainHandle *handle, const char *op_id, double at_ms,
                                   const char *task_id, const char *note_id,
                                   const char *block_id, const char *line,
                                   int16_t utc_offset_minutes);

/* What one notification holds for the reader's day (ADR-0212): a date, a
 * change or an ask matched against their courses and tasks, or `null`.
 * Reads only the words handed in; writes nothing. */
char *brain_caught(BrainHandle *handle, const char *app, const char *title, const char *text,
                   double at_ms, int16_t utc_offset_minutes);

/* Dates still ahead in the reader's notes, soonest first, each with what a
 * calendar entry and a reminder need (ADR-0111). `note_id` NULL or empty is
 * every note on the shelf; a note's id is that note alone, archived or not.
 * `limit` is how many, zero for all. */
char *brain_found_dates(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                     const char *note_id, uint32_t limit);

/* A found date the reader said not to offer, or took that back. Known by the
 * note, the block and the words that said it. */
char *brain_date_hidden_op(BrainHandle *handle, const char *op_id, double at_ms,
                              const char *note_id, const char *block_id,
                              const char *said, bool hidden);

/* The task that reminds the reader of a found date at `remind_ms`: the core
 * finds the date again in the note's words, titles the task with it, makes it
 * due when the date begins, and carries the note and the line as its source. */
char *brain_date_task_op(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *task_id, const char *note_id,
                            const char *block_id, const char *said, double remind_ms,
                            int16_t utc_offset_minutes);

/* A block written or rewritten. Upsert, so a surface never has to know whether
 * the block exists yet. `parent` may be NULL for a top-level block. The block
 * id is minted at the edge and is stable across edits to its neighbours (I-7),
 * which is what lets a card keep pointing at the right paragraph. */
char *brain_block_upserted_op(BrainHandle *handle, const char *op_id, double at_ms,
                              const char *note_id, const char *block_id,
                              const char *parent, uint32_t order, const char *text);

char *brain_block_removed_op(BrainHandle *handle, const char *op_id, double at_ms,
                             const char *block_id);

/* A highlight. The anchor is the marked text plus a little either side, NOT a
 * character range - an offset breaks the moment the extractor changes by a
 * word. `colour` is important, confusing or known, and carries meaning rather
 * than decoration. `note` may be NULL. */
char *brain_highlight_added_op(BrainHandle *handle, const char *op_id, double at_ms,
                               const char *highlight_id, const char *capture,
                               const char *exact, const char *prefix, const char *suffix,
                               uint32_t start_hint, const char *colour, const char *note);

/* A link the reader drew themselves. `kind` is requires, part_of, example_of or
 * contradicts; there is no untyped option, because an untyped "these are
 * related" link is what makes a knowledge graph decorative. An unrecognised
 * kind is refused rather than defaulted. */
char *brain_edge_asserted_op(BrainHandle *handle, const char *op_id, double at_ms,
                             const char *from, const char *kind, const char *to);

char *brain_edge_retracted_op(BrainHandle *handle, const char *op_id, double at_ms,
                              const char *from, const char *kind, const char *to);

/* Why the repeatedly-failed cards are being failed, with the missing
 * prerequisites NAMED.
 *
 * A verdict of "missing_foundation" is the sentence this whole product exists
 * to be able to say: not that the reader is failing a card, but that they never
 * learned the thing under it. Empty until something has been failed enough
 * times to be worth explaining, which is the usual answer. */
char *brain_diagnose(BrainHandle *handle, double now_ms);

/* The review queue, each card ready to be asked. One call for a whole session
 * rather than one per card. */
char *brain_due_cards(BrainHandle *handle, double now_ms);

/* The same queue, ordered by what each card is worth on exam day rather than
 * by what is due. Identical to brain_due_cards when no exam date is set. */
char *brain_worth_doing(BrainHandle *handle, double now_ms);

/* What the exam looks like from here, assuming no further study. Every number
 * is a floor from the forgetting curve, never a forecast about the person. */
char *brain_outlook(BrainHandle *handle, double now_ms);

/* The four calibrations - session length, leech threshold, weekly intake,
 * overall recall. Each null until there is enough history for it, and a
 * surface must draw the absence rather than a default. */
char *brain_calibration(BrainHandle *handle);

/* One workings page: how a thing works, drawn at this reader's temperature.
 * Answers for a concept nobody has touched, and for one not in the graph at
 * all - an empty page is a truthful page. */
char *brain_workings(BrainHandle *handle, const char *concept, double now_ms);

/* ---- prose in, knowledge out --------------------------------------------
 *
 * Speech, a photograph and a captured page are the same problem after the
 * first step. The platform turns signal into words - SFSpeechRecognizer,
 * Vision, ML Kit, all on-device - and everything after the words is here, so
 * that a phone and a browser cannot disagree about what a sentence named.
 *
 * None of these write an op. Matching is a question; keeping what was matched
 * is a separate, explicit act.
 */

/* What every concept is called: a JSON object of concept id to title. The one
 * answer - do not derive a name from an id yourself. See ADR-0026. */
char *brain_titles(BrainHandle *handle);

/* The concepts a stretch of prose names, and which of them are new.
 *
 * Call it on every partial transcript while the user is still speaking.
 * `known_json` is a JSON array of concept ids already lit; pass "[]" first.
 * Returns { named: [{id, title}], fresh: [{id, title}] }. */
char *brain_heard(BrainHandle *handle, const char *said, const char *known_json);

/* A transcript, cleaned up the way the speaker would have typed it: fillers
 * out, a repeated word collapsed, a concept's real spelling restored where the
 * difference is only spelling. Returns a JSON string. */
char *brain_polish(BrainHandle *handle, const char *said);

/* Reads a page of OCR lines into paragraphs, in reading order.
 *
 * `scan_json` is a JSON array of {text, left, top, right, bottom} - what both
 * platform recognisers hand back, in whatever order they found it, with y
 * increasing downward. Columns are resolved and hyphenated line breaks are
 * repaired. Returns { paragraphs, text, words, touched }. */
char *brain_read_scan(BrainHandle *handle, const char *scan_json);

/* A screenshot, read: the page with the app it was taken in removed, placed
   against what this reader knows. Writes nothing. */
char *brain_read_shot(BrainHandle *handle, const char *scan_json, double now_ms);

/* What a free-recall attempt about a concept expects to hear.
 * Returns { concept, title, expects }. */
char *brain_recall_prompt(BrainHandle *handle, const char *concept);

/* Marks a spoken free-recall attempt.
 *
 * Returns { covered, missed, extra, grade }, where grade is 1 Again to 4 Easy -
 * the same number brain_review takes. `missed` is the half that matters. */
char *brain_mark_recall(BrainHandle *handle, const char *concept, const char *said);

/* The companion: one thing worth saying, and what to do with `minutes`.
 *
 * `utc_offset_minutes` is the caller's own offset, positive east of UTC.
 * The sentence arrives already written. Nothing waits on a model. */
char *brain_check_in(BrainHandle *handle, double now_ms, uint32_t minutes,
                     int16_t utc_offset_minutes);

/* Builds a NoticeShown op for the notice brain_check_in() just returned.
 *
 * The other half of the check-in, and not optional. The core will not repeat
 * an observation it knows has been heard, and it learns that only from this
 * op. Draw `said` without recording `notice` and the same sentence arrives
 * every morning for ever, which turns a remark into nagging.
 *
 * Written when the notice is shown, not when it is dismissed: one hearing is
 * the rule, and somebody who scrolls past mid-sentence has still heard it. */
char *brain_notice_shown_op(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *notice);

/* Builds a ToneChosen op: "plain", "warm" or "roast".
 *
 * Recorded, never inferred. How somebody wants to be spoken to is a thing they
 * say, and it lives in the log rather than a settings blob so every change of
 * mind is auditable beside the sentences it changed. Tone changes the wording
 * and never which notice fires. */
char *brain_tone_chosen_op(BrainHandle *handle, const char *op_id, double at_ms,
                           const char *tone);

/* When the user said they mean to work, and for how long. Always answers; with
 * no routine set it returns the default, which has no days in it and therefore
 * means "never speak first". */
char *brain_routine(BrainHandle *handle);

/* What that routine came to, over the last four weeks: { asked, kept, by_day,
 * never }, or null when nothing was ever promised.
 *
 * `never` is the weekdays that came round at least three times and were never
 * once kept - the ones a surface offers to *remove* from the routine. A
 * promise made smaller is a promise made true, and it is the opposite of a
 * nag.
 *
 * Deliberately not a streak: no consecutive count, nothing that breaks, and
 * today is never counted as missed because today is not over. */
char *brain_kept(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes);

/* What is waiting on the reader today, in list order: fading, asked, review,
 * waiting (ADR-0068).
 *
 * Returns {"said": str|null, "more_waiting": N, "items": [...]}, each item
 * {kind, title, said, capture, url, concept, minutes, since, count}. `said` is
 * the whole list in one sentence and is null when there is nothing on it: say
 * nothing then, rather than announcing an empty list. */
char *brain_to_do(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes);

/* The reader's study as a landscape: a mountain per path, a tree per concept at
 * its temperature, mist for what is slipping, a lantern per piece of today's
 * work, and the season. ADR-0094. */
char *brain_scene(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes);

/* Who is in the party, alphabetically, and how much of the graph they may see.
 *
 * Carries no liveness. Whether somebody showed up today is a day-resolution
 * answer from the server, cached by the surface and never stored in the log -
 * see ADR-0100 §7. Draw the partners in the order given; do not re-sort. */
char *brain_party(BrainHandle *handle);

/* Every highlight in one saved thing, oldest first. */
char *brain_highlights(BrainHandle *handle, const char *capture);

/* What actually leaves the device for the party, or `null` (ADR-0077). */
char *brain_shared(BrainHandle *handle, double now_ms);

/* Builds a PartnerPinned op. `name` is what this reader calls them, and it is
 * required: the roster's only ordering is by name. */
char *brain_partner_pinned_op(BrainHandle *handle, const char *op_id,
                              double at_ms, const char *partner,
                              const char *name);

/* Builds a PartnerReleased op. A retraction, not an erasure. */
char *brain_partner_released_op(BrainHandle *handle, const char *op_id,
                                double at_ms, const char *partner);

/* Builds a SharingAllowed op. `grain` is "nothing", "shape" or "warmth"; an
 * unrecognised value is an error rather than a default, because the two
 * plausible defaults are wrong on opposite sides of a consent decision. */
char *brain_sharing_allowed_op(BrainHandle *handle, const char *op_id,
                               double at_ms, const char *grain);

/* Whether the user allowed activity signals to be used.
 *
 * Returns false until an op says otherwise, and false for a NULL handle. An OS
 * permission means the API *can* be called; only this says the user agreed it
 * *should* be. Check it before reading any activity signal. */
bool brain_may_watch(BrainHandle *handle);

/* Whether the reader allowed the app to notice how they study (ADR-0057).
 * False until an op says otherwise, and false for a NULL handle. */
bool brain_may_observe(BrainHandle *handle);

/* What the app has noticed, as JSON: {observing, adapting, noticed, sitting}. */
char *brain_usage(BrainHandle *handle);

/* What this app may notice elsewhere on the phone (ADR-0080), as JSON:
 * {screenshot, clipboard, screenshot_answered, clipboard_answered, folder,
 * folder_answered} (folder: ADR-0126). The "answered" fields are what tells a screen that says nothing apart from one
 * that was turned off. */
char *brain_catching(BrainHandle *handle);

/* Builds the CatchingAllowed op (ADR-0080). `source` is "screenshot" or
 * "clipboard", and they are separate grants: saying yes to one must never say
 * yes to the other. Authorises NOTICING, never recording - nothing is read
 * until the reader taps Keep. */
char *brain_catching_allowed_op(BrainHandle *handle, const char *op_id, double at_ms,
                                const char *source, bool granted);

/* Builds FocusAllowed (ADR-0128): whether Study mode may be offered. */
char *brain_focus_allowed_op(BrainHandle *handle, const char *op_id, double at_ms, bool granted);

/* Which connectors are open (ADR-0089, ADR-0175), as JSON: {studied, notes,
 * day}. */
char *brain_connectors(BrainHandle *handle);

/* Builds the ConnectorAllowed op (ADR-0089). `connector` is "studied",
 * "notes" or "day" (ADR-0175), and they are separate grants: saying yes to one
 * must never say yes to another. */
char *brain_connector_allowed_op(BrainHandle *handle, const char *op_id, double at_ms,
                                 const char *connector, bool granted);

/* What an AI app the reader connected may read about what they studied, as
 * JSON, or "null" while that connector is closed. Names and states only -
 * never an explanation, a card or any other syllabus prose. */
char *brain_studied(BrainHandle *handle, double now_ms);

/* A new reader's first steps on Today (ADR-0176), as JSON: [{key, title, said,
 * done, concept}], empty once all three are done. */
char *brain_first_steps(BrainHandle *handle, double now_ms);

/* What an AI app the reader connected may read about their day (ADR-0175), as
 * JSON, or "null" while that connector is closed: today's blocks, the week
 * ahead a line a day, what falls due. Never a calendar event's name, never the
 * exam's date. `phone_json` is what the phone read today. */
char *brain_day_copy(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                     const char *phone_json);

/* What an AI app the reader connected may read of what they wrote and saved,
 * as JSON, or "null" while that connector is closed. Notes as typed; saved
 * items by title and address only, never a page's body. */
char *brain_written(BrainHandle *handle, double now_ms);

/* What Edit Today shows (ADR-0195), as JSON: {setup, said, chosen, changed,
 * setups: [{key, name, sections, tiles}], sections: [{key, name, about, on,
 * tile}]} - the sections switched on in the reader's order, then the rest.
 * A setup carries its own sections and tiles, so a tap on it sends them back;
 * `tile` is whether a section is drawn as a tile, or would be once on. */
char *brain_composition(BrainHandle *handle);

/* Builds the reader's Edit Today (ADR-0195). `setup` is student, work,
 * learner or just_the_day; `bands` a comma-separated list in draw order from:
 * get_back_to, due_soon, timetable, review, goals, money, food_water,
 * practice, come_back, notes, next. An empty string is a legal list. Refuses
 * an unknown word, an old band and a band named twice. `tiles` is the
 * comma-separated sections of `bands` drawn as tiles (empty: all rows);
 * one not in `bands`, or named twice, is refused. */
char *brain_today_set_op(BrainHandle *handle, const char *op_id, double at_ms,
                         const char *setup, const char *bands,
                         const char *tiles);

/* Builds the AdaptingAllowed op (ADR-0056): false returns the plain plan -
 * no lead path, no pacing of new concepts, no sized runs. On with no op. */
char *brain_adapting_allowed_op(BrainHandle *handle, const char *op_id, double at_ms,
                                bool granted);

/* Builds the WatchingAllowed op: the reader allowing, or withdrawing, the use
 * of signals from outside the app - screen time, on the phone (ADR-0103). The
 * core ignores screen time without it, whatever a surface sends. */
char *brain_watching_allowed_op(BrainHandle *handle, const char *op_id, double at_ms,
                                bool granted);

/* Builds the ObservingAllowed op: the first-start answer, or a later change
 * of mind. Withdrawing makes the core forget what it had concluded. */
char *brain_observing_allowed_op(BrainHandle *handle, const char *op_id, double at_ms,
                                 bool granted);

/* Builds a PlaceVisited op. Refused unless observing is allowed. `place` is
 * today, path, map, you, review, library, notes, roadmaps, concept or note. */
char *brain_place_visited_op(BrainHandle *handle, const char *op_id, double at_ms,
                             const char *place);

/* Builds a ReviewLeft op. Refused unless observing is allowed, and refused
 * when `left` is zero - a finished review was not left. */
char *brain_review_left_op(BrainHandle *handle, const char *op_id, double at_ms,
                           uint32_t answered, uint32_t left);

/* How many ops are held, or -1 for a NULL handle. */
int64_t brain_op_count(BrainHandle *handle);

/* ---- the record, out and back in ---- */

/* Packs the whole log into a portable archive - plain JSON the user can open
 * in anything.
 *
 * The one call that is linear in the size of the log AND returns all of it.
 * Treat it as a file write, not a query: run it off the UI thread. */
char *brain_export(BrainHandle *handle, double now_ms);

/* Merges an archive back in. Never destroys anything: ops already held are
 * left alone, so restoring onto a device with its own work is a union and the
 * same file twice does nothing the second time.
 *
 * Returns what it did. A handle from brain_open() has already written the new
 * ops to disk; a brain_new() handle hands them to you in `ops` so you can
 * persist exactly those, rather than rewriting the whole log. */
char *brain_import(BrainHandle *handle, const char *archive_json);

/* ---- content ---- */

/* Loads a syllabus bundle: which concepts exist, and how they relate.
 *
 * Content, not user data. Nothing is written to the log, no projection is
 * rebuilt, and no temperature changes - the reader's history is untouched,
 * and concepts new to this bundle simply begin unlit.
 *
 * Call it at startup before the first screen asks anything, and again
 * whenever the content updates. Without it the core runs on an empty graph:
 * an empty map, no prerequisites, and explainer pages with nothing on them.
 *
 * Returns how many concepts and edges were taken. A cycle among `requires`
 * edges is refused rather than repaired - there would be no order to learn
 * them in, and silently dropping one edge would teach the wrong thing
 * forever. */
char *brain_load_content(BrainHandle *handle, const char *content_json);

/* What to learn, in three bands: slipping, ready, blocked - in that order,
 * which is not negotiable. Recovering something already known always beats
 * learning something new: it costs less and it protects what is built on it.
 *
 * Blocked steps are returned rather than filtered, so a surface can show the
 * shape of what is still ahead. Empty until an exam is chosen. */
char *brain_roadmap(BrainHandle *handle, double now_ms);

/* ---- reviewing ---- */

/* Answers one card. THIS IS WHAT A REVIEW SCREEN SHOULD CALL.
 *
 * `grade` is the model's own scale: 1 Again, 2 Hard, 3 Good, 4 Easy. An
 * off-by-one here corrupts every future interval without failing anything,
 * so pass the number the four buttons name, never an index.
 *
 * Writes one op, or two. A card that came from the loaded deck rather than
 * from this reader's own log has never been created in it, and a review of a
 * card the log has never heard of is dropped by every projection - so the
 * card is copied into the log first, prompt and answer included, and from
 * then on it is theirs. Both ops are flushed together before this returns.
 *
 * Returns the committed ops as a JSON array, in the order they were
 * recorded. NULL if the card is neither in the log nor in the deck. */
char *brain_review(BrainHandle *handle, const char *op_id, double at_ms,
                   const char *card_id, uint8_t grade, uint32_t took_ms);

/* brain_review, with what the reader allowed to be noticed (ADR-0057).
 *
 * `revealed_ms` below zero means not measured; `via` NULL or empty means not
 * known, otherwise "tap" or "voice". The core drops both for a reader who has
 * not allowed observing, so this is safe to call unconditionally. */
char *brain_review_observed(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *card_id, uint8_t grade, uint32_t took_ms,
                            int64_t revealed_ms, const char *via);

/* Builds a CardCreated op, for the caller to pass to brain_append().
 *
 * Making a card, as opposed to answering one - what a highlight or a note
 * turns into. `concept` may be one the syllabus has never heard of; arriving
 * at an idea from outside the syllabus is allowed on purpose.
 *
 * NULL if the prompt or the answer is blank. */
char *brain_card_created_op(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *card_id, const char *concept,
                            const char *prompt, const char *answer);

/* The same op for a card made from one of the reader's notes, naming the
 * note's first block as its source so Review can say which note it came from
 * (ADR-0117). A note with no words yet gives a card with no source.
 *
 * NULL if the prompt or the answer is blank. */
char *brain_card_from_note_op(BrainHandle *handle, const char *op_id, double at_ms,
                              const char *card_id, const char *concept,
                              const char *note_id, const char *prompt,
                              const char *answer);

/* The whole disclosure policy, as a JSON array in ladder order:
 * [{"feature", "position", "needs", "count", "met", "enabled", "handled"}].
 *
 * A system that decides what you can see owes you the list. `needs` is the
 * trigger as a name and `count` is its number, structural rather than a
 * sentence, because this library renders nothing. */
char *brain_ladder(BrainHandle *handle, double now_ms);

/* Builds a FeatureEnabled op, for the caller to pass to brain_append().
 *
 * Anything on the ladder can be switched on early by whoever wants it.
 * Nothing is held back as a reward. */
char *brain_feature_enabled_op(BrainHandle *handle, const char *op_id, double at_ms,
                               const char *feature);

/* Builds a FeatureDismissed op. Never offered again. */
char *brain_feature_dismissed_op(BrainHandle *handle, const char *op_id, double at_ms,
                                 const char *feature);

/* Everything saved, in the three states a capture can be in:
 * {"inbox": [...], "later": [...], "archived": [...]}.
 *
 * All three in one call, because the chips above the list carry counts.
 * brain_inbox() answers only the first of them and remains for the popup,
 * which never shows the other two. */
char *brain_library(BrainHandle *handle);

/* Everything one concept's sheet shows, in one call: the recall dial, what it
 * is built on with each prerequisite's own temperature, which exams test it,
 * the verdict if a card here keeps being failed, and the explanation the
 * content bundle carries - null when nobody has written one, which is the
 * ordinary answer (ADR-0034).
 *
 * One call rather than five, because the sheet opens on a tap. Answers for a
 * concept nobody has touched and for one not in the graph at all - an empty
 * sheet is a truthful sheet, and refusing would put a gate on curiosity. */
char *brain_concept(BrainHandle *handle, const char *concept, double now_ms);

/* ---- what you are preparing for ---- */

/* Every exam the loaded content knows, as a JSON array:
 * [{"id", "concepts", "chosen", "shares"}].
 *
 * This is what a first-launch picker is built from. `shares` counts the
 * concepts an exam has in common with everything already chosen - a set
 * intersection, not a similarity guess - so "you have already covered 40 of
 * these" is either true or the content is wrong.
 *
 * Empty when the bundle carries no syllabus, which is the honest answer: there
 * is genuinely nothing to pick. */
char *brain_exams(BrainHandle *handle);

/* Builds an ExamChosen op, for the caller to pass to brain_append().
 *
 * The most consequential op a reader writes. Every concept the exam covers
 * enters scope unlit, and with it the roadmap, the census denominator and the
 * map's untouched remainder. Before it there is a graph and no opinion about
 * any of it, which is why brain_roadmap() answers empty. */
char *brain_exam_chosen_op(BrainHandle *handle, const char *op_id, double at_ms,
                           const char *exam);

/* Builds an ExamDropped op, for the caller to pass to brain_append().
 *
 * Narrows the scope. Nothing learned is lost: what was studied stays lit and
 * stays in the log, because nothing about it became untrue when the reason for
 * studying it changed. */
char *brain_exam_dropped_op(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *exam);

/* Builds a GoalSet op naming when the exam is.
 *
 * The only thing that gives brain_outlook() a horizon: without one it answers
 * has_date false and every number in it is zero. That is correct rather than
 * empty - a horizon nobody named is not a horizon, and decay measured against
 * a date the reader never gave is a deadline the app invented for them.
 *
 * `sitting_on_ms` is an instant, unlike the local hour in
 * brain_routine_set_op(): a routine is a fact about a life and survives
 * travel, an exam sitting is a moment and does not move when the reader does. */
char *brain_goal_set_op(BrainHandle *handle, const char *op_id, double at_ms,
                        const char *exam, double sitting_on_ms);

/* A ReminderSet op: bring `capture` back at `remind_at_ms`, an instant. One per
 * capture - setting it again moves it (ADR-0066). */
char *brain_reminder_set_op(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *capture, double remind_at_ms);

/* A ReminderCleared op: stop asking about `capture`. The asking stays in the
 * log; only the reminder goes. */
char *brain_reminder_cleared_op(BrainHandle *handle, const char *op_id, double at_ms,
                                const char *capture);

/* A CaptureTriaged op. `state` is "inbox", "later" or "archived"; anything else
 * is refused by name rather than defaulted, because a default would quietly
 * archive something. */
char *brain_capture_triaged_op(BrainHandle *handle, const char *op_id, double at_ms,
                               const char *capture, const char *state);

/* ---- another of the reader's devices on the same network (ADR-0069, link v2) ----
 *
 * One device listens and shows a code; the other types it and calls. A phone
 * listens for a browser, and listens for or calls another phone. Keys, nonces
 * and commitments cross as lower-case hex; sealed bodies as base64. Secrets
 * and nonces come from the caller's CSPRNG - the core has no randomness, by
 * design. Every error says "the other device", never which kind it is. */

/* This device's public key, from its 32-byte secret. {"public": hex}. */
char *brain_link_public(BrainHandle *handle, const char *secret_hex);

/* A connector's copy (ADR-0089 §5): sealed on the phone so the host that keeps
 * it cannot read it. Secrets are 32 bytes and nonces 24, as hex, from the
 * caller's CSPRNG. */

/* Where a connector's copy is filed, from its secret. {"slot": hex}. */
char *brain_lend_slot(BrainHandle *handle, const char *secret_hex);

/* What the host keeps to recognise the phone's later writes. {"proof": hex}. */
char *brain_lend_proof(BrainHandle *handle, const char *write_secret_hex);

/* Seals `copy` (what brain_studied or brain_written answered) for its slot.
 * {"slot": hex, "body": base64}. */
char *brain_lend_seal(BrainHandle *handle, const char *secret_hex, const char *nonce_hex,
                      const char *copy);

/* Opens a sealed copy, answering it exactly as sealed. The host's half; here
 * so the two boundaries stay twins. */
char *brain_lend_open(BrainHandle *handle, const char *secret_hex, const char *body_base64);

/* The party (ADR-0096). A reader's key from its 32-byte secret:
 * {"public": hex, "fingerprint": "1234 5678 9012"}. */
char *brain_party_key(BrainHandle *handle, const char *secret_hex);

/* Seals what brain_shared answered for one partner: {"sealed": base64}.
 * nonce_hex is 24 fresh random bytes every time. */
char *brain_party_seal(BrainHandle *handle, const char *secret_hex,
                       const char *their_public_hex, const char *nonce_hex,
                       const char *text);

/* Opens a box a partner sealed for this reader, answering what they sealed. */
char *brain_party_open(BrainHandle *handle, const char *secret_hex,
                       const char *their_public_hex, const char *sealed_base64);

/* A party code as typed: {"code": "7K2M9QXD", "shown": "7K2M-9QXD"}, or an
 * error that says whether it was the wrong shape or a typo. */
char *brain_party_code(BrainHandle *handle, const char *typed);

/* A new party code from five random bytes. The host's half. */
char *brain_party_code_mint(BrainHandle *handle, const char *random_hex);

/* A QR code for text: {"size": n, "rows": ["1010...", ...]}, 1 dark. */
char *brain_qr(BrainHandle *handle, const char *text);

/* A partner's landscape from what they shared, in this reader's light:
 * brain_scene's shape, no lanterns or clouds, and a null stage for every tree
 * when only the shape was shared. */
char *brain_partner_scene(BrainHandle *handle, const char *shared_json, double now_ms,
                          int16_t utc_offset_minutes);

/* The listener's commitment to its 32-byte pairing nonce, made before it has
 * seen the caller's. {"public": hex, "commit": hex}. */
char *brain_link_commit(BrainHandle *handle, const char *listener_secret_hex,
                        const char *caller_public_hex, const char *listener_nonce_hex);

/* The six digits both screens show. {"digits": "042 917"}. Pin the other key
 * only after the reader says they match. */
char *brain_link_digits(BrainHandle *handle, const char *caller_public_hex,
                        const char *listener_public_hex, const char *caller_nonce_hex,
                        const char *listener_nonce_hex);

/* The code to show for where this device is listening: its IPv4 address and
 * which of the eight ports from 47310 it bound. {"code": "ABCD-EFGH"}. */
char *brain_link_where(BrainHandle *handle, const char *host, uint8_t slot);

/* Which address the code should carry, from every interface the surface found:
 * [{"name": "wlan0", "address": "192.168.1.20"}, ...]. Anything not dotted IPv4
 * is passed over. Never a carrier, VPN or loopback address; the hotspot first.
 * {"address": "192.168.43.1"} or {"address": null} when none can be reached. */
char *brain_link_pick(BrainHandle *handle, const char *candidates_json);

/* Where a typed code points. {"host": "192.168.1.20", "port": 47312}. A typo
 * is an error that says so. */
char *brain_link_find(BrainHandle *handle, const char *code);

/* The six digits as the caller works them out, only after checking that the
 * listener's revealed nonce is the one it committed to. {"digits": "042 917"}.
 * A broken promise is an error: nothing may be pinned. */
char *brain_link_checked_digits(BrainHandle *handle, const char *commit_hex,
                                const char *caller_public_hex,
                                const char *listener_public_hex,
                                const char *caller_nonce_hex,
                                const char *listener_nonce_hex);

/* A sealed call to a pinned listener: a page of this log's ops after
 * `mine_after`, asking for the listener's after `theirs_after`. `nonce_hex` is
 * 24 fresh random bytes; `limit` 0 means 500.
 * {"body": base64, "ticket": {"call": hex, "mine_after": N, "theirs_after": N,
 *  "through": N, "more": bool}, "sending": N}. Send `body`; keep `ticket` as it
 * is, re-encoded as JSON, for brain_link_take. */
char *brain_link_call(BrainHandle *handle, const char *secret_hex,
                      const char *listener_public_hex, const char *nonce_hex,
                      uint64_t mine_after, uint64_t theirs_after, uint32_t limit);

/* Takes the listener's answer to the call `ticket_json` came from, and writes
 * what it took through before returning. {"taken": [...], "merged": N,
 * "mine_after": N, "theirs_after": N, "more": bool, "held": null|"theirs"|"mine",
 * "say": "..."}. Keep both cursors and call again while `more`. `held` names
 * what waits for an update ("theirs": this build is older; "mine": the other
 * is) and `say` is the sentence for it, empty when nothing is held. An answer
 * to another call, a changed byte, an unpaired device, or a newer build's
 * answer carrying ops is an error: nothing merged, no cursor to keep. If what
 * it took could not be written, it is an error too and the handle is poisoned:
 * keep the old cursors and open a new handle, which replays what is on disk. */
char *brain_link_take(BrainHandle *handle, const char *secret_hex,
                      const char *listener_public_hex, const char *ticket_json,
                      const char *body);

/* Answers a pinned caller's sealed call: takes its ops as far as the two
 * schemas allow, writes them through, and seals a page of this device's ops
 * bound to that call. `nonce_hex` is 24 fresh random bytes.
 * {"body": base64, "merged": N, "taken": [...]}. Send `body` back. A call that
 * does not open - an unpaired device, a changed byte, a v1 call - is an error.
 * So is a call whose ops could not be written, and that one also poisons the
 * handle: open a new one before answering again. */
char *brain_link_answer(BrainHandle *handle, const char *secret_hex,
                        const char *caller_public_hex, const char *nonce_hex,
                        const char *body, uint32_t limit);

/* Builds a ConceptTouched op for something just read about.
 *
 * How reading lights a star. Records the shallowest depth (Seen) by way of a
 * workings page - exposure without effort, which is what reading an explanation
 * is. A concept lit this way appears on the map like any other, so curiosity
 * and a syllabus feed the same sky.
 *
 * Deliberately not a review: nothing about having read something says it can be
 * recalled, and the schedule is untouched. */
char *brain_concept_read_op(BrainHandle *handle, const char *op_id,
                            double at_ms, const char *concept);

/* Builds a RoutineSet op, for the caller to pass to brain_append().
 *
 * days is a comma-separated list of "mon".."sun"; an empty list is refused,
 * because "never" is said by not setting a routine rather than by setting an
 * empty one. hour is 0-23 in the reader's LOCAL time, deliberately: "evenings"
 * is a fact about a person's life, not about a moment.
 *
 * This is the honest form of a habit feature - when somebody is willing to be
 * spoken to, not a count of days they did not miss. */
char *brain_routine_set_op(BrainHandle *handle, const char *op_id, double at_ms,
                           const char *days, uint8_t hour, uint16_t minutes);

/* ---- sync ---- */

/* Everything after sequence `after`, up to `limit` ops (0 for the default
 * page). This is what a client pushes.
 *
 * Returns {"head": N, "more": bool, "ops": [...]}. `more` is what makes a
 * large first sync finish: ignore it and you push one page, believe you are
 * done, and leave everything past the boundary on the device forever. */
char *brain_ops_since(BrainHandle *handle, uint64_t after, uint32_t limit);

/* Folds ops pulled from a server in, and writes the new ones through.
 *
 * An op's ID is its identity; the sequence number it arrives with is the
 * SERVER's numbering and is dropped. This device numbers its own log, so a
 * pulled #5 and a local #5 are different ops, and honouring the incoming
 * number would drop somebody else's op on top of one of yours. An op whose
 * id is already held is skipped, so an overlapping pull is free rather than
 * a double-counted review.
 *
 * Returns {"merged": N, "head": N, "ops": [...]} where `ops` is exactly what
 * was taken, at its new local positions. Already flushed before this
 * returns. NULL means count none of the page as pulled; if the write failed,
 * the handle is also poisoned, so open a new one before pulling again. */
char *brain_merge(BrainHandle *handle, const char *ops_json);

/* ---- the fitted model ---- */

/* Fits the forgetting curve to this user and rebuilds against it.
 *
 * `steps` is a budget in CANDIDATE VALUES, NEVER MILLISECONDS - so a slow
 * phone and a fast desktop given the same number reach the same curve, which
 * is what keeps two devices agreeing about what is due. Pass 0 for the default.
 *
 * Costs a full replay (tens to low hundreds of milliseconds). Run it from a
 * background task with a charging constraint - WorkManager on Android,
 * BGProcessingTask on iOS - never on a screen open.
 *
 * Returns the JSON `null` when there is not enough history or nothing to gain.
 * That is a successful answer, not a failure, and is not a NULL pointer. */
char *brain_refit(BrainHandle *handle, uint32_t steps);

/* How many review outcomes are available to fit against, and how many are
 * needed - so a screen can answer "why has nothing been personalised yet?"
 * with a number rather than a shrug. */
char *brain_fit_progress(BrainHandle *handle);

/* Fits the WHOLE twenty-one weight set to this user, and rebuilds.
 *
 * The expensive twin of brain_refit, which fits one parameter - the shape of
 * the curve - and leaves the other twenty at the population default. Those
 * twenty govern how stability and difficulty EVOLVE, which no snapshot can
 * show: scoring them means replaying every card's whole history under
 * candidate weights.
 *
 * `steps` and `rounds` are the grid, in CANDIDATES and SWEEPS, never
 * milliseconds. Pass 0 for either default (12 and 4, about 1,008 evaluations).
 * Roughly eight times the cost of brain_refit. Background task, charging
 * constraint, never on a screen open.
 *
 * Returns the JSON `null` when there are fewer than 400 scorable reviews or
 * fewer than 40 cards, when the fit did not beat the population default by 1%
 * on chains it never saw, or when it landed on the weights already in use. All
 * three are successful answers and none is a NULL pointer. */
char *brain_refit_all(BrainHandle *handle, uint32_t steps, uint32_t rounds);

/* How far this user is from a full-weight fit, in BOTH of its dimensions:
 * {reviews, cards, reviews_needed, cards_needed, ready}. Four hundred reviews
 * spread over five cards is a fortnight with five cards rather than a memory,
 * so a screen has to be able to say which half is missing. */
char *brain_weight_fit_progress(BrainHandle *handle);

/* What the reader's nights did to their recall (ADR-0073). `nights_json` is
 * [{"woke_ms": ..., "minutes": ...}] from the phone's health store; it is read
 * and never written to the log, because sleep is refetchable and a log is
 * forever. Returns {nights, short_nights, after_short, after_full, short_recall,
 * full_recall, said} or the JSON `null` when there is not enough of both kinds
 * of night to compare - which is a successful answer, not a failure. */
char *brain_rested(BrainHandle *handle, const char *nights_json,
                   int16_t utc_offset_minutes);

/* ---- What the reader means to do, and the words to listen for ----
 *
 * ADR-0103 and ADR-0104. Optional numbers cross as C does them: a negative
 * instant is none, zero minutes is none, and a null or empty string is none. */

/* Builds a TaskSet op: the whole task, superseding the last for `task`. A
 * source is `note` and `line` together, or a `person` (ADR-0194), or neither.
 * An empty `title` with a `line` is a line to come back to, and with a
 * `person` someone to get back to; the core words both titles. `app` and
 * `wrote_ms` are set when Saekhi saw the message; `via` is busy, told, shared
 * or said (empty: said). */
char *brain_task_set_op(BrainHandle *handle, const char *op_id, double at_ms,
                        const char *task, const char *title, double due_ms,
                        double planned_ms, uint32_t minutes,
                        const char *concept, const char *note,
                        const char *line, const char *person,
                        const char *app, double wrote_ms, const char *via);

/* Builds a TaskDone op: done, or not done after all. */
char *brain_task_done_op(BrainHandle *handle, const char *op_id, double at_ms,
                         const char *task, bool done);

/* Builds a TaskDropped op: off the list, its history kept. */
char *brain_task_dropped_op(BrainHandle *handle, const char *op_id,
                            double at_ms, const char *task);

/* Builds a KeywordsSet op from a JSON array of words, the whole list. Refused
 * rather than trimmed past 24 words or 40 characters a word. */
char *brain_keywords_set_op(BrainHandle *handle, const char *op_id,
                            double at_ms, const char *words_json);

/* Every task: {open: [...], done: [...]}, open soonest first, done most recent
 * first and at most 20. No count of done tasks is offered anywhere. */
char *brain_tasks(BrainHandle *handle);

/* The rest of today, planned by the core: {said, quiet, minutes, blocks:
 * [{kind, starts_ms, minutes, title, why, task, concept, chosen}], nudges:
 * [{kind, at_ms, title, said, task, exact, later_ms}]} - kind one of morning,
 * evening, study, fading, task (ADR-0138); exact for a time the reader gave a
 * task (ADR-0122); later_ms where Later moves it (ADR-0124). `nights_json`
 * as brain_rested takes it and `screen_minutes` (negative: none) are read and
 * never kept; the core ignores screen time unless the reader allowed
 * watching. */
char *brain_day(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                const char *nights_json, int32_t screen_minutes);

/* Builds ActingAllowed for "busy_replies" or "send_sms" (ADR-0182). */
char *brain_acting_allowed_op(BrainHandle *handle, const char *op_id, double at_ms,
                              const char *act, bool allowed);

/* When the reader is busy from now, and the reply for each stretch
   (ADR-0182): {windows: [{starts_ms, ends_ms, why, words}], open}. */
char *brain_busy_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                      const char *phone_json, const char *template_words);

/* What the reader is told about messages caught while busy, or null
   (ADR-0182): {said, rows}. Keeps nothing. */
char *brain_messages_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                          const char *caught_json);

/* A WhatsApp chat with a number and words in its box, as a JSON string, or
   null (ADR-0182). */
char *brain_chat_link(BrainHandle *handle, const char *number, const char *words);

/* A rule for the reader's days read from text, offered for a tap:
   {said, go, done, op}, or null (ADR-0183). Writes nothing. */
char *brain_rule_with(BrainHandle *handle, const char *op_id, double at_ms, const char *rule_id,
                      const char *text);

/* Builds RuleDropped for rule_id (ADR-0183). */
char *brain_rule_dropped_op(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *rule_id);

/* The reader's rules: [{id, said, plain, kind, words}] (ADR-0183). */
char *brain_rules(BrainHandle *handle);

/* Builds SignalAllowed for "apps", "steps", "calendar", "sleep", "workouts",
   "sleep_sensed", "messages" or "meeting_titles" (ADR-0141, ADR-0192). */
char *brain_signal_allowed_op(BrainHandle *handle, const char *op_id, double at_ms,
                              const char *signal, bool allowed);

/* Which signals the reader allowed, and what Saekhi may do for them:
   {apps, steps, calendar, sleep, workouts, sleep_sensed, messages,
   busy_replies, send_sms, meeting_titles}. meeting_titles is true only with
   the calendar too (ADR-0192). */
char *brain_signals(BrainHandle *handle);

/* The day, and Ward, from everything the phone read today: `phone_json` is
 * {nights, screen, apps: [{name, minutes}], steps, busy: [{from_ms, to_ms,
 * title?}], workouts: [{ended_ms, minutes, kind}]}, read and never kept; what
 * the reader did not allow is ignored (ADR-0141), and a busy time's title is
 * shown only with meeting_titles allowed too (ADR-0192). Answers as brain_day and
 * brain_ward; the day also carries work_hours: [{from_ms, until_ms, said}]
 * (ADR-0192). */
char *brain_day_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                     const char *phone_json);
char *brain_ward_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                      const char *phone_json);

/* The week ahead (ADR-0159): today and the six days after it, each planned
   by the same planner as brain_day_with - {said, days: [{weekday, date,
   today, line, due, load, stretches: [{kind, start, minutes}], work: [{start,
   minutes}]}]}, start in local minutes past midnight; work is the day's work
   hours, cut to it (ADR-0192). phone_json as brain_day_with reads it. */
char *brain_week_ahead(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                       const char *phone_json);

/* Life around the studying (ADR-0145): this week's exercise, courses with
   attendance and marks, what cannot be missed, what keeps moving, the weeks
   ahead that are too full, today's size and the stop sign. */
char *brain_life_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                      const char *phone_json);

/* Builds one of ADR-0145's ops from its kind and a JSON object of its fields. */
char *brain_life_op(BrainHandle *handle, const char *op_id, double at_ms, const char *kind,
                    const char *fields_json);

/* The week kept up (ADR-0146). The home screen's calendar widget: {date,
   today: [{kind, starts_ms, ends_ms, time, title}], ahead: [{at_ms, when,
   title, due}], said}. */
char *brain_calendar_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                          const char *phone_json);

/* Ready for your go-ahead (ADR-0157): [{key, helper: Planner|Keeper|Coach,
   title, said, go, other, kind: note|class|way|practise|sleep, task}].
   brain_ready_op returns the op the go-ahead writes (other != 0 for an
   offer's second answer), to append; "Not now" is the life op
   "offer_declined". */
char *brain_ready_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                       const char *phone_json);
char *brain_ready_op(BrainHandle *handle, const char *op_id, double now_ms,
                     int16_t utc_offset_minutes, const char *phone_json, const char *key,
                     int32_t other);

/* A job read from typed words, or null (ADR-0157): {kind: draft|event|plan,
   steps, channel: email|message, to, subject, body, title, starts_ms,
   minutes}. Writes nothing. */
char *brain_job_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                     const char *phone_json, const char *text);

/* A question about the reader's own day, answered, or null (ADR-0163):
   {topic: next|today|day|week|due|free|classes|attendance|list|practice|
   review|goals|money|wait|health|month|what_if, said, lines, door:
   today|week|list|courses|practice|review|money|letter|health}. The door
   is a place word a surface maps to a place it can open (ADR-0197).
   Writes nothing and asks no model. */
char *brain_about_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                       const char *phone_json, const char *text);

/* Focus time asked for, as an offer, or null: {said, go, done, op}, the op a
   task with a planned time in the longest free stretch of today's work
   hours. `task_id` is minted by the surface. Writes nothing. */
char *brain_focus_with(BrainHandle *handle, const char *op_id, const char *task_id,
                       double now_ms, int16_t utc_offset_minutes,
                       const char *phone_json, const char *text);

/* Something said to be done to the day, as an offer, or null (ADR-0165):
   {said, go, done, op}. `op` is the whole op as a string, to append only
   when the reader taps `go`. Writes nothing. */
char *brain_deed_with(BrainHandle *handle, const char *op_id, double now_ms,
                      int16_t utc_offset_minutes, const char *text);

/* What the phone's own model understood of what the reader said (ADR-0180),
   answered as the rules answer it, or null: {read_as, deed, told, intention},
   one of the last three set. `output` is the model's call as written; a name
   the reader did not say is refused. Writes nothing. */
char *brain_understood_with(BrainHandle *handle, const char *op_id,
                            double now_ms, int16_t utc_offset_minutes,
                            const char *phone_json, const char *said,
                            const char *output);

/* The prompt the phone's own model is asked under for what the reader said
   (ADR-0180), as a JSON string. */
char *brain_understood_prompt(BrainHandle *handle, const char *said);

/* A task that could wait, brought back into today (ADR-0169): the task's
   own task_set op with `planned` at back_ms - the back_ms a day's can_wait
   gave - to append on the tap, or null. Writes nothing. A day's answer
   carries can_wait: [{task, title, why, back_ms|null}] and can_wait_said. */
char *brain_bring_back(BrainHandle *handle, const char *op_id, double now_ms,
                       const char *task, double back_ms);

/* Replies that fit a shared message, or null (ADR-0157): {kind:
   meeting|request|question|thanks|note, choices, when, to_do}. Keeps
   nothing. */
char *brain_replies(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                    const char *text);

/* The scroll watch (ADR-0157): {on, minutes, apps, quiet_from, quiet_to},
   the quiet hours in local minutes from the sleep said or the nights in
   phone_json. Set with the life op "scroll_watch" {minutes, apps}; minutes
   0 is off. now_ms is not read. */
char *brain_scroll_watch(BrainHandle *handle, double now_ms,
                         int16_t utc_offset_minutes, const char *phone_json);

/* Day one, answered (ADR-0156): {started, exams, courses, skills, topics,
   gym, sleep: "fixed"|"not_fixed"|null, bed, wake, hours_from: "said"|
   "nights"|"usual"}. bed and wake are local minutes; bed may pass 1440.
   phone_json carries the nights as brain_day_with reads them; "{}" will do.
   now_ms is not read. */
char *brain_start_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                       const char *phone_json);

/* What moved in today's plan since this part of the day began: {said, kept}.
   Hand back the last `kept` as kept_json, or "" the first time. */
char *brain_moved_with(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                       const char *phone_json, const char *kept_json);

/* Every skill the reader practises (ADR-0153): {skills: [{skill, name,
   minutes, target_hours, level, next_level: {level, minutes}|null, heat,
   week_minutes, week_days, per_week, session_minutes, last_ms, next, pace,
   achievements: [{name, at_ms}], calendar: [minutes a day]}], first_day,
   calendar, week_minutes}. Read-only. */
char *brain_practice(BrainHandle *handle, double now_ms,
                     int16_t utc_offset_minutes);

/* The reader's goals this week (ADR-0167): [{goal, title, unit: minutes|
   sessions|days|times, toward: skill|exercise|study|own, skill|null,
   by_ms|null, own, per_week, done, weeks: [4 full weeks, oldest
   first], suggested|null, said, check_in|null, weeks_left|null}]. Read-only. */
char *brain_goals(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes);

/* Food and water (ADR-0171): {today: {glasses, goal, meals: [{meal, ate:
   true|false|null}], said}, week: {glasses: [7], water_days, per_day,
   skipped: [3], eaten: [3], said, lines}}. Read-only. Logged with
   brain_life_op kinds water, meal and water_goal. */
char *brain_health(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes);

/* A letter from Saekhi about a month (ADR-0170): {month, so_far, opening,
   lines, closing, signed, empty}. this_month: the month so far; otherwise
   the last whole month. Read-only. */
char *brain_letter(BrainHandle *handle, double now_ms,
                   int16_t utc_offset_minutes, bool this_month);

/* This week's spending (ADR-0168): {currency, total, total_said, last_week,
   by_kind: [{kind, minor, said}], days: [7, Monday first], budget|null,
   budget_said|null, left|null, said, lines, recent: [{id, at_ms, minor,
   currency, amount, on, kind}]}. Read-only. Spends are written with
   brain_life_op kinds spent, spend_dropped and spend_budget. */
char *brain_spending(BrainHandle *handle, double now_ms,
                     int16_t utc_offset_minutes);

/* The facts in a page the reader hands over (ADR-0151): {title, dates:
   [found date, as brain_found_dates], facts: [{kind: link|phone|email|amount|
   reference|address, said, value, label, minor, currency}], withheld}.
   One-time codes and card numbers are left out. Writes nothing. */
char *brain_facts(BrainHandle *handle, const char *text, double now_ms,
                  int16_t utc_offset_minutes);

/* The next three months from a calendar file, a WhatsApp chat export, a
   timetable or a photo's lines, read into a draft: {source, weekly: [{name,
   kind, slots}], tasks: [{title, due_ms, timed, when, said}], said}. Writes
   nothing. */
char *brain_quarterly(BrainHandle *handle, const char *text, double now_ms,
                      int16_t utc_offset_minutes);

/* One of the reader's own things about today's next concept or a fading
 * one: {kind: saved|note, id, title, concept, why}, or null (ADR-0130). */
char *brain_resurface(BrainHandle *handle, double now_ms);

/* A question answered from the reader's own notes and saved pages, no
 * model (ADR-0129): {asking, said, cited: [{kind: note|capture, id, title,
 * passage, url}]}. */
char *brain_ask(BrainHandle *handle, const char *question, double now_ms);

/* A PDF's words as a note to keep (ADR-0127): {note, words, cut}. `note` is
 * the paragraphs quoted, cut at 60,000 characters, and `cut` says so. */
char *brain_document_note(BrainHandle *handle, const char *text);

/* A Pocket, Raindrop or Instapaper export, or a browser's bookmarks file,
 * read (ADR-0127): {format, ops, new, already, unreadable, left}. `ops` are
 * CaptureSaved for links not kept before, to append in order; nothing is
 * appended or fetched. Ids are the prefixes plus -00000, -00001, ... */
char *brain_bookmark_import(BrainHandle *handle, const char *text, const char *op_id_prefix,
                            const char *capture_id_prefix, double at_ms);

/* The week, looked back on (ADR-0131): {on, day, today, said, kept,
 * kept_more, done, done_more, open: [{task, title}], open_more, practised,
 * practised_more}. Names only, no number. */
char *brain_week(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes);

/* What is coming, soonest first: {items: [{kind: date|task, note, block,
 * said, task, title, start_ms}], total}. `limit` zero is all. */
char *brain_coming_up(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                      uint32_t limit);

/* Your things (ADR-0159): {notes, pictures, links, documents, new, found:
 * [{title, said, from, start_ms, note, capture}], recent: [{title, kind,
 * at_ms, note, capture}]} - dates still ahead in notes and kept pages, the
 * newest things first. */
char *brain_things(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes);

/* Concepts whose name is being typed, best first: [{id, title, state}].
 * `limit` zero is ten (ADR-0140). */
char *brain_find_concepts(BrainHandle *handle, double now_ms, const char *query,
                          uint32_t limit);

/* Ward, the butler (ADR-0138): {name, setting: {speaks, morning, evening} |
 * null, part, hello, date, you, morning: {said, lines: [{said, why}], body},
 * look_back: {said, done, reviewed, reviewed_more, moves: [{task, title}],
 * ask_mood}, paused, helpful}. Arguments as for brain_day. */
char *brain_ward(BrainHandle *handle, double now_ms, int16_t utc_offset_minutes,
                 const char *nights_json, int32_t screen_minutes);

/* Builds ButlerSet, Ward's whole setting; a minute of -1 is off. */
char *brain_butler_set_op(BrainHandle *handle, const char *op_id, double at_ms,
                          const char *name, bool speaks, int32_t morning,
                          int32_t evening);

/* Builds MoodNoted from "low", "okay" or "good". */
char *brain_mood_noted_op(BrainHandle *handle, const char *op_id, double at_ms,
                          const char *mood);

/* Builds NudgeHeard: a nudge of `kind` fired at `sent_ms`, opened or not. */
char *brain_nudge_heard_op(BrainHandle *handle, const char *op_id, double at_ms,
                           const char *kind, double sent_ms, bool opened);

/* The words to listen for, as a JSON array. */
char *brain_keywords(BrainHandle *handle);

/* The lines of `text` holding the words: [{line, text, words}]. Read, never
 * kept. */
char *brain_keyword_hits(BrainHandle *handle, const char *text);

/* The same across every kept note: [{note, title, hits}]. */
char *brain_keywords_in_notes(BrainHandle *handle);

/* ---- Your own key (ADR-0070) ----
 *
 * None of these takes a key, and none ever will. A call comes back naming the
 * header a key goes in; the caller attaches the key and makes the request, so
 * the core never holds one. */

/* The providers to offer: [{id, name, dialect, base_url, model, key_at, note}].
 * An empty model means the reader types one. */
char *brain_ai_providers(BrainHandle *handle);

/* Checks an endpoint before a key is kept for it: {dialect, base_url, model} in,
 * the same back as the core will use it, or NULL with the reason. What a screen
 * asks before saving, so an address a key must not cross is refused while the
 * reader is still looking at it. */
char *brain_ai_check(BrainHandle *handle, const char *endpoint_json);

/* A call that explains `concept`. `endpoint_json` is {dialect, base_url, model}.
 * Returns {purpose, request: {url, headers: [[name, value]], body, key: {header,
 * prefix}}}: set header `key.header` to `key.prefix` followed by the key, POST
 * `body`, and hand the status and body to brain_ai_answer. NULL when the
 * endpoint is refused - no model, a password in the address, or plain http to a
 * host that is not on this computer or this network. */
char *brain_ai_explain(BrainHandle *handle, const char *concept, const char *endpoint_json,
                       double now_ms);

/* The same, for a note of a sentence or two on a saved capture. */
char *brain_ai_capture_note(BrainHandle *handle, const char *capture,
                            const char *endpoint_json, double now_ms);

/* A call that words an answer from the passages a question cites, with the
 * reader's own key attached by the caller (ADR-0143). Refused without
 * AskingAllowed, and when nothing kept says it. */
char *brain_ai_ask(BrainHandle *handle, const char *question, const char *endpoint_json,
                   double now_ms);

/* Builds AskingAllowed (ADR-0143). */
char *brain_asking_allowed_op(BrainHandle *handle, const char *op_id, double at_ms,
                              bool granted);

/* Reads a provider's answer. `purpose` is the call's own; `dialect` is
 * "anthropic" or "openai". Returns {purpose, said, tokens_in, tokens_out}, or
 * NULL with a sentence a person can act on. A refused key repeats nothing the
 * provider said, because providers echo part of a rejected key back. */
char *brain_ai_answer(BrainHandle *handle, const char *purpose, const char *dialect,
                      uint16_t status, const char *body);

/* The AiCallMade op for a call that reached a provider, answered or not. */
char *brain_ai_call_made_op(BrainHandle *handle, const char *op_id, double at_ms,
                            const char *purpose, uint32_t tokens_in, uint32_t tokens_out);

/* A call drafting at most four cards about `concept`, from the note `note` or,
 * when `note` is NULL, from the syllabus's own explanation. Same shape as
 * brain_ai_explain; hand what comes back to brain_ai_drafts, not
 * brain_ai_answer. NULL when there is nothing to draft from. ADR-0090. */
char *brain_ai_draft_cards(BrainHandle *handle, const char *concept, const char *note,
                           const char *endpoint_json, double now_ms);

/* Reads drafted cards: {concept, cards: [{prompt, answer}], tokens_in,
 * tokens_out}, every pair checked. Nothing here is a card until the reader
 * keeps it through brain_card_created_op. */
char *brain_ai_drafts(BrainHandle *handle, const char *concept, const char *dialect,
                      uint16_t status, const char *body);

/* ---- What the reader adds (ADR-0090) ---- */

/* The ConceptDeclared op naming a concept of the reader's own, or renaming it.
 * `concept` is minted by the caller under "yours/"; anything else is refused. */
char *brain_concept_declared_op(BrainHandle *handle, const char *op_id, double at_ms,
                                const char *concept, const char *title);

/* A JSON array of ConceptTouched ops filing capture `capture` against the
 * concepts `text` speaks of - at most six, strongest first, possibly none.
 * The text is read and never kept. */
char *brain_capture_touched_ops(BrainHandle *handle, const char *op_id, double at_ms,
                                const char *capture, const char *text);

/* {concept, saved: [{capture, title, url, kind, saved_at}], notes: [{note,
 * title, opening, edited_at}]}: what the reader kept and wrote about it. */
char *brain_sources_of(BrainHandle *handle, const char *concept);

/* {concept id: {saved, notes}} for every concept anything speaks of. */
char *brain_source_counts(BrainHandle *handle);

/* [{concept, title}]: the concepts one note names. */
char *brain_concepts_in_note(BrainHandle *handle, const char *note_id);

/* [{concept, title, since, cards, state}]: the reader's own concepts. */
char *brain_yours(BrainHandle *handle, double now_ms);

#ifdef __cplusplus
}
#endif

#endif /* BRAIN_H */
