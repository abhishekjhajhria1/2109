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
 * Call this once at launch, before anything else. */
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

/* Concepts and their temperatures, for drawing the map. Only concepts the user
 * has touched - the untouched remainder of a syllabus is yours to draw from
 * your own copy. */
char *brain_map_nodes(BrainHandle *handle, double now_ms);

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

/* Who is in the party, alphabetically, and how much of the graph they may see.
 *
 * Carries no liveness. Whether somebody showed up today is a day-resolution
 * answer from the server, cached by the surface and never stored in the log -
 * see ADR-0033. Draw the partners in the order given; do not re-sort. */
char *brain_party(BrainHandle *handle);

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
 * returns. */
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

#ifdef __cplusplus
}
#endif

#endif /* BRAIN_H */
