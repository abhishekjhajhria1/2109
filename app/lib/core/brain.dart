/// The only file in this app that touches `dart:ffi`.
///
/// ## The three rules of the boundary, from `crates/ffi/include/brain.h`
///
/// 1. **Every non-NULL `char*` must be freed** with `brain_string_free` —
///    payloads and error messages alike. [_take] is the only place a returned
///    pointer is read, and it always frees.
/// 2. **NULL means failure.** `brain_last_error` says why, and that string must
///    be freed too.
/// 3. **Every pointer argument may be NULL.** You get a failure, never a crash.
///
/// ## Two things that are easy to get wrong and silent when you do
///
/// - **`brain_review` is what a review screen calls, never `brain_append` with
///   a hand-built review op.** A card from the loaded deck has never been
///   created in this reader's log, and *every projection drops a review of a
///   card it has never heard of*. `brain_review` copies the card into the log
///   first and then records the answer — two ops, flushed together. Building the
///   review op by hand instead leaves the map empty and the census unchanged
///   while the ladder still advances, so it looks like it worked.
/// - **`grade` is the model's own scale: 1 Again, 2 Hard, 3 Good, 4 Easy.** Pass
///   the number the four buttons name, never an index. An off-by-one corrupts
///   every future interval without failing anything.
///
/// Threading (ADR-0199): a handle may be used from any isolate, one call at a
/// time - the library's gate makes a call wait for one in flight on another
/// thread. The UI isolate opens and frees the handle and makes every write;
/// the refresh reads it from the core's own isolate through [Brain.borrow]
/// (`core/worker.dart`), so the screen keeps drawing while the core answers.
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:io' show Platform;
import 'dart:math' show Random;

import 'package:ffi/ffi.dart';

import 'answers.dart' show TaskReply;

/// The schema this surface was written against.
///
/// Checked at open against `brain_schema_version()`. Two build systems that know
/// nothing about each other mean this is the only thing standing between a
/// forgotten core rebuild and a subtly wrong schedule — which is invisible for
/// weeks and then irreversible.
const int expectedSchema = 39;

// ---- the C signatures, in the order brain.h declares them ----

typedef _OpenC = Pointer<Void> Function(Pointer<Utf8>);
typedef _OpenD = Pointer<Void> Function(Pointer<Utf8>);

typedef _FreeC = Void Function(Pointer<Void>);
typedef _FreeD = void Function(Pointer<Void>);

typedef _StringFreeC = Void Function(Pointer<Utf8>);
typedef _StringFreeD = void Function(Pointer<Utf8>);

typedef _HandleToStringC = Pointer<Utf8> Function(Pointer<Void>);
typedef _HandleToStringD = Pointer<Utf8> Function(Pointer<Void>);

typedef _VersionC = Uint32 Function();

/// A handle and one unsigned count — the fit's work budget.
typedef _StepsC = Pointer<Utf8> Function(Pointer<Void>, Uint32);
typedef _StepsD = Pointer<Utf8> Function(Pointer<Void>, int);

/// A handle and two — the full fit's grid: candidates per weight, and sweeps.
typedef _GridC = Pointer<Utf8> Function(Pointer<Void>, Uint32, Uint32);
typedef _GridD = Pointer<Utf8> Function(Pointer<Void>, int, int);
typedef _VersionD = int Function();

typedef _RecoveredC = Uint64 Function(Pointer<Void>);
typedef _RecoveredD = int Function(Pointer<Void>);

typedef _CountC = Int64 Function(Pointer<Void>);
typedef _CountD = int Function(Pointer<Void>);

typedef _AtC = Pointer<Utf8> Function(Pointer<Void>, Double);
typedef _AtD = Pointer<Utf8> Function(Pointer<Void>, double);

typedef _WithTextC = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>);
typedef _WithTextD = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>);

/// `(handle, now_ms, utc_offset_minutes)` — a query needing both a clock and a
/// timezone. The core holds neither, deliberately, so both travel as arguments
/// on every call that needs them.
typedef _AtLocalC = Pointer<Utf8> Function(Pointer<Void>, Double, Int16);
typedef _AtLocalD = Pointer<Utf8> Function(Pointer<Void>, double, int);

// The reader's clock and one yes or no: a month's letter (ADR-0170).
typedef _LetterC = Pointer<Utf8> Function(Pointer<Void>, Double, Int16, Bool);
typedef _LetterD = Pointer<Utf8> Function(Pointer<Void>, double, int, bool);

// A string and the reader's own offset from UTC: the nights behind the reviews
// (ADR-0073). Read and never written, here or in the core.
typedef _TextLocalC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Int16);
typedef _TextLocalD = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, int);

// A string, a clock and the reader's offset: a partner's landscape, drawn in
// this reader's own light (ADR-0096).
typedef _TextAtLocalC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Double, Int16);
typedef _TextAtLocalD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, double, int);

// Two strings and a clock: an AI call, which takes what it is about and where
// it is going. **Neither is a key** - see `core/ai.dart` and ADR-0070.
typedef _TwoTextAtC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Double);
typedef _TwoTextAtD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, double);

typedef _ReplyC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Uint16,
      Pointer<Utf8>,
    );
typedef _ReplyD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      int,
      Pointer<Utf8>,
    );

typedef _SpentC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Uint32,
      Uint32,
    );
typedef _SpentD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      int,
      int,
    );

/// `(handle, now_ms, minutes, utc_offset_minutes)` — the companion's check-in.
typedef _CheckInC =
    Pointer<Utf8> Function(Pointer<Void>, Double, Uint32, Int16);
typedef _CheckInD = Pointer<Utf8> Function(Pointer<Void>, double, int, int);

/// `(handle, op_id, at_ms, days, hour, minutes)` — the routine op builder, and
/// the only export with a shape nothing else shares.
typedef _RoutineOpC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Uint8,
      Uint16,
    );
typedef _RoutineOpD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      int,
      int,
    );

/// `(handle, op_id, at_ms, exam, sitting_on_ms)` — the goal op builder. Two
/// times on one call, and they mean different things: `at_ms` is when the
/// reader said it, `sitting_on_ms` is the day they sit the exam.
typedef _GoalOpC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Double,
    );
typedef _GoalOpD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      double,
    );

/// `(handle, a, b, c, now)` — an AI call about a concept, drawn from a note or
/// from nothing (a null `b`), and where it is going. ADR-0090.
typedef _ThreeTextAtC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Double,
    );
typedef _ThreeTextAtD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      double,
    );

/// `(handle, op_id, at_ms, a, b, c)` — an op built from three texts: Edit
/// Today's setup, sections and tiles. ADR-0195.
typedef _ThreeTextOpC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _ThreeTextOpD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

/// `(handle, op_id, at_ms, card, concept, prompt, answer)` — a card.
typedef _CardOpC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _CardOpD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

/// `(handle, op_id, at_ms, card, concept, note, prompt, answer)` — a card made
/// from a note (ADR-0117 §6).
typedef _NoteCardOpC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _NoteCardOpD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

/// `(handle, a, b)` — a query that takes two strings and no clock.
typedef _TwoTextC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>);
typedef _TwoTextD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>);

typedef _TextAtC = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Double);
typedef _TextAtD = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, double);

/// `(handle, a, b, c)` and `(handle, a, b, c, d)` — the pairing arithmetic,
/// which takes keys and nonces as hex and answers with JSON (ADR-0069).
typedef _ThreeTextC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _ThreeTextD = _ThreeTextC;

typedef _FourTextC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _FourTextD = _FourTextC;

/// `(handle, host, slot)` — the code the phone shows.
typedef _TextByteC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Uint8);
typedef _TextByteD = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, int);

/// `(handle, secret, caller, nonce, body, limit)` — the answer to a call.
typedef _AnswerC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Uint32,
    );
typedef _AnswerD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      int,
    );

/// `(handle, a, b, c, d, e)` — the caller's checked digits: a commitment,
/// two keys and two nonces, all hex (link v2).
typedef _FiveTextC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _FiveTextD = _FiveTextC;

/// `(handle, secret, listener, nonce, mine_after, theirs_after, limit)` — a
/// call to a paired listener. The two cursors are `uint64_t`.
typedef _CallC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Uint64,
      Uint64,
      Uint32,
    );
typedef _CallD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      int,
      int,
      int,
    );

/// `(handle, op_id, at_ms, text, instant_ms)` — an op about one thing and a
/// moment: a reminder names a capture and when to bring it back.
typedef _InstantOpC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Double,
    );
typedef _InstantOpD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      double,
    );

typedef _OpC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Double, Pointer<Utf8>);
typedef _OpD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, double, Pointer<Utf8>);

/// `(handle, op_id, at_ms, capture, text, subject)` — what a share from
/// another app becomes (ADR-0102). See [Brain.keepShared].
typedef _KeepSharedC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _KeepSharedD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

/// `(handle, text, op_prefix, capture_prefix, at_ms)` — a bookmark export
/// (ADR-0127).
typedef _ImportC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Double,
    );
typedef _ImportD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      double,
    );

/// `(handle, op_id, at_ms, a, b)` — an op builder that names two things: a
/// note and its title, or a note and one of its blocks.
typedef _TwoTextOpC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _TwoTextOpD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

/// `(handle, op_id_prefix, at_ms, note_id, text, fresh_ids_json)` — the one
/// call an editor makes. See [Brain.saveNote].
typedef _SaveNoteC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _SaveNoteD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

/// `brain_review_observed`: the review, plus the pause before the reveal and
/// whether it was said aloud. ADR-0057.
typedef _ReviewObservedC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Uint8,
      Uint32,
      Int64,
      Pointer<Utf8>,
    );
typedef _ReviewObservedD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      int,
      int,
      int,
      Pointer<Utf8>,
    );

/// `(handle, op_id, at_ms, granted)` — a consent op.
typedef _GrantC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Double, Bool);
typedef _GrantD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, double, bool);

/// `(handle, op_id, at_ms, which, granted)` — a consent op that names which
/// of several things is being granted. `CatchingAllowed` is the only one: its
/// two sources are separate grants on purpose (ADR-0080).
typedef _NamedGrantC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Bool,
    );
typedef _NamedGrantD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      bool,
    );

/// `(handle, op_id, at_ms, answered, left)` — a review put down early.
typedef _LeftC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Uint32,
      Uint32,
    );
typedef _LeftD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, double, int, int);

/// `(handle) -> bool` — a yes-or-no question about the reader.
typedef _AskC = Bool Function(Pointer<Void>);
typedef _AskD = bool Function(Pointer<Void>);

/// `brain_task_set_op`: the whole task (ADR-0103). Optional numbers cross as
/// C does them - a negative instant or zero minutes is none - and an optional
/// string as a null pointer. The last four are someone to get back to
/// (ADR-0194): person, app, when they wrote, and where it was added from.
typedef _TaskSetC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Double,
      Double,
      Uint32,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
    );
typedef _TaskSetD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      double,
      double,
      int,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
    );

/// `(handle, op_id, at_ms, task, done)`.
typedef _TaskDoneC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Bool,
    );
typedef _TaskDoneD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      bool,
    );

/// `brain_note_shelf`: which shelf, a label, how many notes and how much of
/// each glimpse (ADR-0110).
typedef _NoteShelfC =
    Pointer<Utf8> Function(Pointer<Void>, Bool, Pointer<Utf8>, Uint32, Uint32);
typedef _NoteShelfD =
    Pointer<Utf8> Function(Pointer<Void>, bool, Pointer<Utf8>, int, int);

/// `brain_found_dates`: now, the reader's offset, a note or none, and how many
/// (ADR-0111).
typedef _FoundDatesC =
    Pointer<Utf8> Function(Pointer<Void>, Double, Int16, Pointer<Utf8>, Uint32);
typedef _FoundDatesD =
    Pointer<Utf8> Function(Pointer<Void>, double, int, Pointer<Utf8>, int);

/// `brain_date_hidden_op`: an op id, an instant, the note, the block, the
/// words that said it, and whether it is hidden.
typedef _DateHiddenC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Bool,
    );
typedef _DateHiddenD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      bool,
    );

/// `brain_date_task_op`: an op id, an instant, a task id, the date's note,
/// block and words, when to be reminded, and the reader's offset.
typedef _FoundDateTaskC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Double,
      Int16,
    );
typedef _FoundDateTaskD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      double,
      int,
    );

/// `brain_note_check_ops`: a prefix, an instant, a note, one of its blocks and
/// whether its box is ticked (ADR-0110).
typedef _NoteCheckC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Bool,
    );
typedef _NoteCheckD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      bool,
    );

/// `brain_day`: a clock, an offset, the nights and today's screen time - the
/// last two read and never kept (ADR-0103).
typedef _DayC =
    Pointer<Utf8> Function(Pointer<Void>, Double, Int16, Pointer<Utf8>, Int32);
typedef _DayD =
    Pointer<Utf8> Function(Pointer<Void>, double, int, Pointer<Utf8>, int);

/// `brain_day_with` / `brain_ward_with`: a clock, an offset, the phone's
/// reading of today as one JSON object (ADR-0141).
typedef _WithC =
    Pointer<Utf8> Function(Pointer<Void>, Double, Int16, Pointer<Utf8>);
typedef _WithD =
    Pointer<Utf8> Function(Pointer<Void>, double, int, Pointer<Utf8>);

/// `brain_understood_with`: handle, an op id, now, offset, the phone, what
/// the reader said, and what the phone's own model wrote (ADR-0180).
typedef _UnderstoodC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Int16,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _UnderstoodD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      int,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

/// `brain_moved_with`: handle, now, offset, the phone, what was kept.
/// `brain_deed_with`: an op id, a moment and the words said.
typedef _BringBackC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Double,
    );
typedef _BringBackD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      double,
    );

typedef _DeedC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Int16,
      Pointer<Utf8>,
    );
typedef _DeedD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      int,
      Pointer<Utf8>,
    );

/// `brain_focus_with`: an op id, a task id, a moment, an offset, the
/// phone and the words said.
typedef _FocusC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Double,
      Int16,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _FocusD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      double,
      int,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

typedef _MovedC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Double,
      Int16,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _MovedD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      double,
      int,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

/// `brain_quarterly`: handle, the text, now, offset.
typedef _QuarterlyC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Double, Int16);
typedef _QuarterlyD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, double, int);

/// `brain_replies`: a moment, an offset, the message (ADR-0157).
typedef _RepliesC =
    Pointer<Utf8> Function(Pointer<Void>, Double, Int16, Pointer<Utf8>);
typedef _RepliesD =
    Pointer<Utf8> Function(Pointer<Void>, double, int, Pointer<Utf8>);

/// `brain_ready_op`: an op id, a moment, an offset, the phone, the offer's
/// key, and whether it is the other answer (ADR-0157).
typedef _ReadyOpC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Int16,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Int32,
    );
typedef _ReadyOpD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      int,
      Pointer<Utf8>,
      Pointer<Utf8>,
      int,
    );

/// `brain_signal_allowed_op`: an op id, an instant, the signal, allowed.
typedef _SignalC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Bool,
    );
typedef _SignalD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      bool,
    );

/// `brain_coming_up`: a clock, an offset, how many.
typedef _ComingUpC =
    Pointer<Utf8> Function(Pointer<Void>, Double, Int16, Uint32);
typedef _ComingUpD = Pointer<Utf8> Function(Pointer<Void>, double, int, int);

/// `brain_find_concepts`: a clock, what is typed, how many (ADR-0140).
typedef _FindConceptsC =
    Pointer<Utf8> Function(Pointer<Void>, Double, Pointer<Utf8>, Uint32);
typedef _FindConceptsD =
    Pointer<Utf8> Function(Pointer<Void>, double, Pointer<Utf8>, int);

/// `brain_butler_set_op`: an op id, an instant, the name, whether it speaks
/// first, and the morning and evening minutes (`-1` off) (ADR-0138).
typedef _ButlerSetC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Bool,
      Int32,
      Int32,
    );
typedef _ButlerSetD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      bool,
      int,
      int,
    );

/// `brain_mood_noted_op`: an op id, an instant, and `low`, `okay` or `good`.
/// `brain_life_op`: an op id, an instant, the kind, and a JSON object of its
/// fields (ADR-0145).
typedef _LifeOpC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _LifeOpD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );

typedef _MoodC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Double, Pointer<Utf8>);
typedef _MoodD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, double, Pointer<Utf8>);

/// `brain_nudge_heard_op`: an op id, an instant, the kind, when it fired, and
/// whether it was opened.
typedef _HeardC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Double,
      Bool,
    );
typedef _HeardD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      double,
      bool,
    );

/// `brain_search`: the words, which kinds to look in - none set is all three -
/// how many, and now (ADR-0115).
typedef _SearchC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Bool,
      Bool,
      Bool,
      Uint32,
      Double,
    );
typedef _SearchD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      bool,
      bool,
      bool,
      int,
      double,
    );

/// `brain_intention_task_op`: an op id, a clock, a task id, the words and the
/// reader's offset (ADR-0116).
typedef _IntentionTaskC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Int16,
    );
typedef _IntentionTaskD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      int,
    );

/// `brain_note_intention_task_op`: as above, naming a note, a block and a line
/// instead of words (ADR-0116).
typedef _NoteIntentionTaskC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Int16,
    );
typedef _NoteIntentionTaskD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      int,
    );

/// `brain_related`: `note` or `capture`, its id, and how many (ADR-0115).
typedef _RelatedC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Uint32);
typedef _RelatedD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, int);

/// Something the core refused to do, with the reason it gave.
///
/// Carries the core's own message rather than a rewritten one: the boundary
/// writes better errors than a surface can, because it knows what was actually
/// wrong.
class BrainError implements Exception {
  const BrainError(this.call, this.message);

  /// Which boundary function failed.
  final String call;

  /// What `brain_last_error` said, or a note that it said nothing.
  final String message;

  @override
  String toString() => 'BrainError($call): $message';
}

/// The core caught a panic, or could not write to the log file, and this
/// handle will answer nothing again (ADR-0084).
///
/// **Not a refusal — a stop.** A panic can halt half way through folding an op,
/// and a failed write leaves memory holding ops the file does not, so what the
/// handle holds cannot be trusted afterwards; the log on disk can. The only
/// repair is to close this [Brain] and open a new one over the same file,
/// which `CoreHost` does when it sees this.
class BrainPoisoned extends BrainError {
  const BrainPoisoned(super.call, super.message, {this.unwritten});

  /// The core's words for the write to the log file that stopped this handle
  /// - a full disk, most often - or null when a panic stopped it.
  ///
  /// Kept by the [Brain] from the one call that failed, because every call
  /// after it says only that the handle is stopped, in words that fit a panic
  /// as well. The two are told apart because they are not the same trouble:
  /// a panic that comes back is a log that leads the core into it on every
  /// replay, and a write that fails again is a disk that is still full.
  final String? unwritten;

  /// Whether that write failed for want of space. ENOSPC, which the core's
  /// file error words as `os error 28` on Android, iOS and Linux alike.
  bool get outOfSpace => unwritten?.contains('os error 28') ?? false;

  @override
  String toString() => 'BrainPoisoned($call): $message';
}

/// The core, open on a file.
class Brain {
  Brain._(this._lib, this._handle, {this.borrowed = false});

  final DynamicLibrary _lib;
  Pointer<Void> _handle;

  /// Whether this is another isolate's handle, used here (ADR-0199). A
  /// borrowed handle is never closed by the borrower: only the isolate that
  /// opened it frees it, and only once no read is in flight.
  final bool borrowed;

  /// The handle's address, for another isolate to [borrow]. An address is
  /// all that crosses: a `Pointer` cannot be sent between isolates.
  int get address => _handle.address;

  /// The handle at [address], opened by another isolate in this process.
  static Brain borrow(int address) =>
      Brain._(_load(), Pointer<Void>.fromAddress(address), borrowed: true);

  /// Opens a brain backed by [path], replaying whatever is already in it.
  ///
  /// This is what an app calls — it replaces `brain_new` plus your own storage
  /// plus `brain_load`. The file and its parent directories are created if
  /// missing, and from then on **each op is written through and flushed before
  /// the call that made it returns**, so there is nothing for the surface to
  /// persist and nothing to lose on a force-stop.
  static Brain open(String path) {
    final DynamicLibrary lib = _load();

    final int version = lib.lookupFunction<_VersionC, _VersionD>(
      'brain_schema_version',
    )();
    if (version != expectedSchema) {
      throw BrainError(
        'brain_schema_version',
        'the core is at schema $version and this build was written against '
            '$expectedSchema. Rebuild the core, or migrate the surface — do not '
            'run them mismatched, because the disagreement shows up as a wrong '
            'schedule weeks later rather than as a crash now.',
      );
    }

    final Pointer<Utf8> cPath = path.toNativeUtf8();
    try {
      final Pointer<Void> handle = lib.lookupFunction<_OpenC, _OpenD>(
        'brain_open',
      )(cPath);
      if (handle == nullptr) {
        throw BrainError('brain_open', 'could not open or repair $path');
      }
      return Brain._(lib, handle);
    } finally {
      calloc.free(cPath);
    }
  }

  static DynamicLibrary _load() {
    // iOS links the core statically into the app binary, so there is no file to
    // open and the symbols are already in the process. Everything else loads a
    // shared object by name.
    if (Platform.isIOS || Platform.isMacOS) return DynamicLibrary.process();
    if (Platform.isAndroid) return DynamicLibrary.open('libbrain.so');
    if (Platform.isWindows) return DynamicLibrary.open('brain.dll');
    return DynamicLibrary.open('libbrain.so');
  }

  /// How many ops were skipped as damaged when the file was replayed.
  ///
  /// Non-zero means the log was torn — a force-stop mid-write, usually. The
  /// reader is owed the number rather than a silent repair.
  int get recovered =>
      _lib.lookupFunction<_RecoveredC, _RecoveredD>('brain_recovered')(_handle);

  /// How many ops are in the log.
  int get opCount =>
      _lib.lookupFunction<_CountC, _CountD>('brain_op_count')(_handle);

  /// Loads the bundled syllabus. Content is loaded, never logged (ADR-0021).
  String loadContent(String json) => _withText('brain_load_content', json);

  /// Records something that happened, returning the committed op.
  String append(String pendingOpJson) =>
      _withText('brain_append', pendingOpJson);

  /// Everything the Today screen shows.
  String today(DateTime now) => _at('brain_today', now);

  /// Every exam the content knows, and where the reader stands with each.
  String exams() => _plain('brain_exams');

  // ---- the reader's own key (ADR-0070) ----
  //
  // **No call here takes a key.** What comes back names the header one goes in,
  // and `core/ai.dart` sets it. So a key cannot reach the log, an archive or an
  // error message through the core, because the core never has one.

  /// What this reader's nights did to what they remembered (ADR-0073).
  ///
  /// `nightsJson` comes from the phone's health store and is **not kept**: the
  /// core reads it to answer one question and stores nothing. Answers the JSON
  /// `null` until there is enough of both kinds of night to compare, which for
  /// a reader who sleeps well is always.
  String rested(String nightsJson, DateTime now) {
    final Pointer<Utf8> nights = nightsJson.toNativeUtf8();
    try {
      return _take(
        'brain_rested',
        _lib.lookupFunction<_TextLocalC, _TextLocalD>('brain_rested')(
          _handle,
          nights,
          now.timeZoneOffset.inMinutes,
        ),
      );
    } finally {
      calloc.free(nights);
    }
  }

  /// Every provider a reader can bring a key from.
  String aiProviders() => _plain('brain_ai_providers');

  /// Checks where a call would go, before a key is kept for it.
  ///
  /// Throws [BrainError] naming what is wrong — a model nobody named, or an
  /// address a key must not cross — so a screen can say it while the reader is
  /// still looking at the field.
  String aiCheck(String endpointJson) =>
      _withText('brain_ai_check', endpointJson);

  /// A call that explains [concept], ready but for the key.
  String aiExplain(String concept, String endpointJson, DateTime now) =>
      _twoTextAt('brain_ai_explain', concept, endpointJson, now);

  /// A call for a sentence or two about something saved.
  /// A call that words an answer from the passages [question] cites
  /// (ADR-0143). Refused without the reader's grant.
  String aiAsk(String question, String endpointJson, DateTime now) =>
      _twoTextAt('brain_ai_ask', question, endpointJson, now);

  String aiCaptureNote(String capture, String endpointJson, DateTime now) =>
      _twoTextAt('brain_ai_capture_note', capture, endpointJson, now);

  /// A call drafting cards about [concept] — from [note] when one is given,
  /// from the syllabus's own explanation when not (ADR-0090).
  ///
  /// Throws [BrainError] when there is nothing to draft from, which is said
  /// before anything is sent rather than after a model has guessed.
  String aiDraftCards(
    String concept,
    String? note,
    String endpointJson,
    DateTime now,
  ) {
    final Pointer<Utf8> a = concept.toNativeUtf8();
    final Pointer<Utf8> b = note == null ? nullptr : note.toNativeUtf8();
    final Pointer<Utf8> c = endpointJson.toNativeUtf8();
    try {
      return _take(
        'brain_ai_draft_cards',
        _lib.lookupFunction<_ThreeTextAtC, _ThreeTextAtD>(
          'brain_ai_draft_cards',
        )(_handle, a, b, c, now.millisecondsSinceEpoch.toDouble()),
      );
    } finally {
      calloc.free(a);
      if (b != nullptr) calloc.free(b);
      calloc.free(c);
    }
  }

  /// Drafted cards, every pair checked. Nothing here is a card yet.
  String aiDrafts(String concept, String dialect, int status, String body) {
    final Pointer<Utf8> a = concept.toNativeUtf8();
    final Pointer<Utf8> b = dialect.toNativeUtf8();
    final Pointer<Utf8> c = body.toNativeUtf8();
    try {
      return _take(
        'brain_ai_drafts',
        _lib.lookupFunction<_ReplyC, _ReplyD>('brain_ai_drafts')(
          _handle,
          a,
          b,
          status,
          c,
        ),
      );
    } finally {
      calloc.free(a);
      calloc.free(b);
      calloc.free(c);
    }
  }

  /// What the provider answered, read and checked.
  ///
  /// Throws [BrainError] with a sentence a person can act on when the provider
  /// refused, or when what came back was not usable words.
  String aiAnswer(String purpose, String dialect, int status, String body) {
    final Pointer<Utf8> a = purpose.toNativeUtf8();
    final Pointer<Utf8> b = dialect.toNativeUtf8();
    final Pointer<Utf8> c = body.toNativeUtf8();
    try {
      return _take(
        'brain_ai_answer',
        _lib.lookupFunction<_ReplyC, _ReplyD>('brain_ai_answer')(
          _handle,
          a,
          b,
          status,
          c,
        ),
      );
    } finally {
      calloc.free(a);
      calloc.free(b);
      calloc.free(c);
    }
  }

  /// The op for a call that reached a provider, so the meter counts it.
  String aiCallMadeOp(
    String opId,
    DateTime at,
    String purpose,
    int tokensIn,
    int tokensOut,
  ) {
    final Pointer<Utf8> id = opId.toNativeUtf8();
    final Pointer<Utf8> what = purpose.toNativeUtf8();
    try {
      return _take(
        'brain_ai_call_made_op',
        _lib.lookupFunction<_SpentC, _SpentD>('brain_ai_call_made_op')(
          _handle,
          id,
          at.millisecondsSinceEpoch.toDouble(),
          what,
          tokensIn,
          tokensOut,
        ),
      );
    } finally {
      calloc.free(id);
      calloc.free(what);
    }
  }

  String _twoTextAt(String name, String a, String b, DateTime now) {
    final Pointer<Utf8> first = a.toNativeUtf8();
    final Pointer<Utf8> second = b.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_TwoTextAtC, _TwoTextAtD>(name)(
          _handle,
          first,
          second,
          now.millisecondsSinceEpoch.toDouble(),
        ),
      );
    } finally {
      calloc.free(first);
      calloc.free(second);
    }
  }

  /// Every concept this reader has touched, with its temperature.
  ///
  /// **Empty on day one**, and empty is the honest answer — a reader who has
  /// touched nothing has no sky. It does not mean the content failed to load.
  String mapNodes(DateTime now) => _at('brain_map_nodes', now);

  /// Every curated edge, for drawing the map.
  ///
  /// **The other half of [mapNodes].** That one answers only concepts this
  /// reader has touched, which is a scrapbook rather than a map, so the shape
  /// of the world comes from here. Takes no time, because the shape of a
  /// syllabus is not a fact about a moment.
  String mapEdges() => _plain('brain_map_edges');

  /// Why the repeatedly-failed cards are being failed, with the missing
  /// prerequisites **named**.
  ///
  /// The sentence this product exists to say. Empty until something has been
  /// failed enough times to be worth explaining, which is the usual answer and
  /// is not a gap.
  String diagnose(DateTime now) => _at('brain_diagnose', now);

  /// The review queue, each card ready to be asked.
  String dueCards(DateTime now) => _at('brain_due_cards', now);

  /// What to study next, with the reasons.
  String roadmap(DateTime now) => _at('brain_roadmap', now);

  /// The disclosure ladder, as a rule table.
  String ladder(DateTime now) => _at('brain_ladder', now);

  /// Captures, by triage state.
  String library() => _plain('brain_library');

  /// The whole log as a portable archive (ADR-0018).
  ///
  /// **The backup.** Everything a reader has done is in the op log, so this
  /// string is the reader's entire history: their reviews, their captures, the
  /// exam they chose. Hand it to them as a file and they own their data in the
  /// literal sense - it restores through [import] on any device, and it is
  /// readable text if this app ever stops existing.
  String export(DateTime now) => _at('brain_export', now);

  /// Merges an archive back in. **Never destroys anything.**
  ///
  /// Ops carry ids, so importing the same archive twice adds nothing the second
  /// time and importing a different device's archive interleaves the two
  /// histories rather than picking a winner. That is the whole reason the log is
  /// append-only.
  String import(String archiveJson) => _withText('brain_import', archiveJson);

  /// Who the reader studies alongside, and what they have agreed to share.
  String party() => _plain('brain_party');

  // ---- the party (ADR-0096) ----

  /// What the reader lets the people they study with see, or the literal
  /// `null` while they share nothing (ADR-0077). Sealed once per partner
  /// before it leaves the phone.
  String shared(DateTime now) => _at('brain_shared', now);

  /// Records somebody joining the reader's party, by what the reader calls them.
  void pinPartner(String partner, String name, DateTime at) =>
      append(_twoTextOp('brain_partner_pinned_op', partner, name, at));

  /// Records somebody leaving it. A retraction, never an erasure.
  void releasePartner(String partner, DateTime at) =>
      append(_buildOp('brain_partner_released_op', partner, at));

  /// Records how much the party may see: `nothing`, `shape` or `warmth`.
  void allowSharing(String grain, DateTime at) =>
      append(_buildOp('brain_sharing_allowed_op', grain, at));

  /// `{public, fingerprint}` for this reader's party secret.
  String partyKey(String secretHex) => _withText('brain_party_key', secretHex);

  /// `{sealed}`: [text] sealed for one partner.
  String partySeal(
    String secretHex,
    String theirPublicHex,
    String nonceHex,
    String text,
  ) => _fourText('brain_party_seal', secretHex, theirPublicHex, nonceHex, text);

  /// What a partner sealed for this reader, opened. Throws when it will not
  /// open.
  String partyOpen(String secretHex, String theirPublicHex, String sealed) =>
      _threeText('brain_party_open', secretHex, theirPublicHex, sealed);

  /// `{code, shown}` for a code as typed. Throws, with a sentence to show,
  /// when it is not a code or has a typo.
  String partyCode(String typed) => _withText('brain_party_code', typed);

  /// `{size, rows}`: a QR code for [text].
  String qr(String text) => _withText('brain_qr', text);

  /// A partner's landscape from what they shared, in this reader's light.
  String partnerScene(String sharedJson, DateTime now) {
    final Pointer<Utf8> arg = sharedJson.toNativeUtf8();
    try {
      return _take(
        'brain_partner_scene',
        _lib.lookupFunction<_TextAtLocalC, _TextAtLocalD>(
          'brain_partner_scene',
        )(
          _handle,
          arg,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
        ),
      );
    } finally {
      calloc.free(arg);
    }
  }

  /// How many review outcomes there are to fit a curve against, and how many
  /// are needed — `{"have":n,"needed":n}`.
  ///
  /// So the app can answer *why has nothing been personalised yet* with a
  /// number instead of a shrug.
  String fitProgress() => _plain('brain_fit_progress');

  /// **Fits the forgetting curve to this reader, and rebuilds against it.**
  ///
  /// The one thing in the product that genuinely gets better with use — and
  /// until this was bound, on 20 Sep 2026, **no surface had ever called it**,
  /// so every reader was scheduled on the population default for ever and the
  /// whole fitting machinery was dead code in production.
  ///
  /// `steps` is a budget in **candidate values, never milliseconds** (ADR-0017):
  /// a slow phone and a fast desktop given the same number reach the same
  /// curve, which is what keeps two devices agreeing about what is due (I-24).
  /// Zero asks for the core's default.
  ///
  /// Costs a full replay of the log, so it belongs on an idle moment and never
  /// on a screen somebody is looking at. Returns the JSON literal `null` when
  /// there is not enough history, or when the fit landed on the curve already
  /// in use and rebuilding would spend a replay to change nothing.
  String refit({int steps = 0}) => _take(
    'brain_refit',
    _lib.lookupFunction<_StepsC, _StepsD>('brain_refit')(_handle, steps),
  );

  /// How far this reader is from a fit of the **whole** weight set.
  ///
  /// Two numbers rather than one — reviews and cards — because four hundred
  /// reviews spread over five cards is a fortnight with five cards rather than
  /// a memory, and a screen has to be able to say which half is missing.
  String weightFitProgress() => _plain('brain_weight_fit_progress');

  /// **Fits all twenty-one weights to this reader, and rebuilds.**
  ///
  /// The expensive twin of [refit], which fits one parameter — the shape of
  /// the curve — and leaves the other twenty at the population default. Those
  /// twenty govern how stability and difficulty *evolve*, and no snapshot can
  /// show that: scoring them means replaying every card's whole history under
  /// candidate weights. Roughly eight times the cost, and it was bound on
  /// 20 Sep 2026 — before which **no surface had ever called it**, so the real
  /// learner model had never run for anybody.
  ///
  /// `steps` and `rounds` are the grid, in candidates and sweeps and **never
  /// in milliseconds** (I-24): a time-boxed fit finds a different answer on a
  /// fast phone than on a slow one, and two devices must agree about what is
  /// due. Zero asks for the core's default.
  ///
  /// Returns the JSON literal `null` — the ordinary answer, and a successful
  /// one — when the history is thin, when the fit did not beat the population
  /// default on chains it never saw, or when it landed on the weights already
  /// in use. **The worst case of fitting is that nothing happens** (I-25),
  /// because a schedule change cannot be undone.
  String refitAll({int steps = 0, int rounds = 0}) => _take(
    'brain_refit_all',
    _lib.lookupFunction<_GridC, _GridD>('brain_refit_all')(
      _handle,
      steps,
      rounds,
    ),
  );

  /// Everything one concept rests on, is made of, leads to, and is missing.
  ///
  /// **The deep answer, where [concept] is the shallow one.** A workings page is
  /// the concept explained by its neighbours: the principles under it, the parts
  /// it decomposes into, what illustrates it, what it unlocks, and — named
  /// plainly rather than used as a gate — the principles beneath it this reader
  /// does not hold. Every entry is itself a concept, so a page is a door to more
  /// pages.
  String workings(String conceptId, DateTime now) =>
      _textAt('brain_workings', conceptId, now);

  /// Captures waiting to be dealt with.
  String inbox() => _plain('brain_inbox');

  /// What a stretch of prose names, and what is **newly** named by it.
  ///
  /// **The half of voice that makes it a feature rather than a dictaphone.**
  /// Called live, on a partial transcript, while somebody is still speaking, so
  /// a concept lights up before they finish the sentence.
  ///
  /// Pass the **whole** partial every time, never the tail: recognisers revise,
  /// `bays` becomes `Bayes` two words later, and a matcher fed only the new
  /// words would have missed it and would never look again. [known] is what the
  /// surface has already been told about, so the reply can say what is new
  /// without the surface diffing two lists — and a concept, once named, stays
  /// named even if a later revision takes the words away.
  String heard(String said, List<String> known) =>
      _twoText('brain_heard', said, jsonEncode(known));

  /// A transcript, cleaned up the way the speaker would have typed it.
  ///
  /// Fillers out, a repeated word collapsed, a concept's real spelling restored
  /// **only** where the difference is spelling alone, a capital at the front and
  /// a full stop at the end. Nothing else: replacing what somebody said with
  /// what the syllabus calls it would be a product editing their own thought.
  String polish(String said) => _withText('brain_polish', said);

  /// Every note, newest work first.
  String notes() => _plain('brain_notes');

  /// One note: its markdown, its blocks, its links, its tags, its backlinks.
  ///
  /// Answers the JSON `null` for a note that does not exist, which is a real
  /// answer rather than a failure.
  String notePage(String noteId) => _withText('brain_note_page', noteId);

  /// Titles that are linked to and have not been written.
  ///
  /// Obsidian's unresolved links, and here also a writing prompt: a name
  /// somebody reached for is a note they already believe should exist.
  String wantedNotes() => _plain('brain_wanted_notes');

  /// The notes on one shelf, each with a glimpse, and its labels (ADR-0110).
  ///
  /// **One answer for Today and for the grid**, so the two can never disagree
  /// about which note leads. [limit] zero is every note; [label] empty is
  /// every note.
  String noteShelf({
    bool archived = false,
    String label = '',
    int limit = 0,
    int lines = 6,
  }) {
    final Pointer<Utf8> cLabel = label.toNativeUtf8();
    try {
      return _take(
        'brain_note_shelf',
        _lib.lookupFunction<_NoteShelfC, _NoteShelfD>('brain_note_shelf')(
          _handle,
          archived,
          cLabel,
          limit,
          lines,
        ),
      );
    } finally {
      calloc.free(cLabel);
    }
  }

  /// Records that the reader has just read about something.
  ///
  /// **How reading lights a star.** The shallowest depth (`Seen`), by way of a
  /// workings page - exposure without effort, which is what reading an
  /// explanation is. Deliberately not a review: having read something says
  /// nothing about being able to recall it, and the schedule is untouched.
  void readConcept(String conceptId, DateTime at) =>
      append(_buildOp('brain_concept_read_op', conceptId, at));

  /// What the core makes of a screenshot.
  ///
  /// [scanJson] is the lines and boxes the platform's text recogniser produced.
  /// **Everything after that is the core's**: what the page is about, which
  /// concepts it touches, whether it reads as a question or a passage, which
  /// prerequisites the reader is missing, and which lines were the app's own
  /// chrome rather than content.
  ///
  /// **Writes nothing.** The op is written when the person presses save, which
  /// is rule 4 in `AGENTS.md` — reading a shared image is not the same as
  /// keeping it.
  String readShot(String scanJson, DateTime now) =>
      _textAt('brain_read_shot', scanJson, now);

  /// The days and hour the reader said they mean to work (`RoutineSet`).
  ///
  /// **This is the honest version of a streak.** It is a commitment the reader
  /// set, which the app can be measured against - not a counter the app holds
  /// over them and not something that can be broken. See ADR-0015.
  String routine() => _plain('brain_routine');

  /// The companion: one thing worth saying, and what to do with `minutes`.
  ///
  /// **The sentence arrives already written.** Nothing here waits on a model
  /// and nothing is composed on this side — the core decides both what is worth
  /// noticing and how to word it, so three surfaces cannot tell somebody three
  /// different stories about the same evidence (ADR-0015).
  ///
  /// `said` is null most of the time, and that is correct rather than a
  /// failure: a companion with nothing to say should say nothing.
  String checkIn(DateTime now, int minutes) => _take(
    'brain_check_in',
    _lib.lookupFunction<_CheckInC, _CheckInD>('brain_check_in')(
      _handle,
      now.millisecondsSinceEpoch.toDouble(),
      minutes,
      now.timeZoneOffset.inMinutes,
    ),
  );

  /// What the exam looks like from here, assuming no further study.
  ///
  /// Every number is a **floor** from the forgetting curve, never a forecast
  /// about the person — see ADR-0029. Leads with what is already held and about
  /// to be lost, which is the honest form of urgency: it moves only when the
  /// reader does, unlike a countdown that grows more frightening every morning
  /// whether or not anything changed.
  String outlook(DateTime now) => _at('brain_outlook', now);

  /// What that routine came to: the promise joined to the record.
  ///
  /// Returns `null` as JSON when nothing was ever promised, and a surface must
  /// draw that absence rather than zeroes — "0 of 0" in front of somebody who
  /// never made a promise reads as an accusation.
  ///
  /// **Not a streak.** No consecutive count, nothing that breaks, and today is
  /// never counted as missed, because today is not over.
  String kept(DateTime now) => _atLocal('brain_kept', now);

  /// What every concept is called: a JSON object of concept id to title.
  ///
  /// **The one answer — never derive a name from an id** (ADR-0026). An id is a
  /// path, and splitting it on slashes gives "Factors multiples" where the
  /// lexicon says "Factors and multiples". Two surfaces deriving their own
  /// names is two surfaces calling the same concept different things, which is
  /// worse than either name alone.
  String titles() => _plain('brain_titles');

  /// Everything one concept's sheet shows.
  String concept(String conceptId, DateTime now) =>
      _textAt('brain_concept', conceptId, now);

  /// Answers one card, and writes the op or ops it implies.
  ///
  /// Returns the committed ops as a JSON array. Nothing further needs appending;
  /// both are already flushed.
  ///
  /// [revealedAfter] is how long the question was up before the answer was
  /// shown and [spoken] is whether it was answered aloud. **Both are dropped by
  /// the core unless the reader allowed observing** (ADR-0057), so a screen
  /// passes them unconditionally and never has to know whether they were kept.
  String review({
    required String cardId,
    required int grade,
    required Duration took,
    required DateTime at,
    Duration? revealedAfter,
    bool? spoken,
  }) {
    assert(
      grade >= 1 && grade <= 4,
      'grade is 1..4 — the number the buttons name',
    );
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> card = cardId.toNativeUtf8();
    final Pointer<Utf8> via = spoken == null
        ? nullptr
        : (spoken ? 'voice' : 'tap').toNativeUtf8();
    try {
      return _take(
        'brain_review_observed',
        _lib.lookupFunction<_ReviewObservedC, _ReviewObservedD>(
          'brain_review_observed',
        )(
          _handle,
          opId,
          at.millisecondsSinceEpoch.toDouble(),
          card,
          grade,
          took.inMilliseconds,
          revealedAfter?.inMilliseconds ?? -1,
          via,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(card);
      if (via != nullptr) calloc.free(via);
    }
  }

  /// Whether the reader allowed the app to notice how they study (ADR-0057).
  ///
  /// False until they said yes, on first start or later in You.
  bool get mayObserve =>
      _lib.lookupFunction<_AskC, _AskD>('brain_may_observe')(_handle);

  /// Records the first-start answer, or a later change of mind in You.
  ///
  /// Withdrawing makes the core forget what it had concluded; the ops stay in
  /// the reader's own log, where every change of mind can be audited.
  void allowObserving(bool granted, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    try {
      append(
        _take(
          'brain_observing_allowed_op',
          _lib.lookupFunction<_GrantC, _GrantD>('brain_observing_allowed_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            granted,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
    }
  }

  /// Switches the plan's adaptations on or off (ADR-0056). Off returns the
  /// plain plan; nothing that is true changes, only what is offered first.
  void allowAdapting(bool granted, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    try {
      append(
        _take(
          'brain_adapting_allowed_op',
          _lib.lookupFunction<_GrantC, _GrantD>('brain_adapting_allowed_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            granted,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
    }
  }

  /// Records that a place was opened: `today`, `path`, `map`, `you`, `review`,
  /// `library`, `notes`, `roadmaps`, `concept` or `note`.
  ///
  /// **Does nothing unless the reader allowed observing** — checked here so a
  /// screen can call it on every visit, and checked again by the core, which
  /// refuses the op outright.
  void placeVisited(String place, DateTime at) {
    if (!mayObserve) return;
    append(_buildOp('brain_place_visited_op', place, at));
  }

  /// Records a review put down with [left] cards still queued. Does nothing
  /// unless observing is allowed, or when nothing was left.
  void reviewLeft({
    required int answered,
    required int left,
    required DateTime at,
  }) {
    if (!mayObserve || left <= 0) return;
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    try {
      append(
        _take(
          'brain_review_left_op',
          _lib.lookupFunction<_LeftC, _LeftD>('brain_review_left_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            answered,
            left,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
    }
  }

  /// What the app has noticed, as JSON: `{observing, noticed, sitting}`.
  String usage() => _plain('brain_usage');

  /// What this app may notice elsewhere on the phone (ADR-0080), as JSON:
  /// `{screenshot, clipboard, screenshot_answered, clipboard_answered, folder,
  /// folder_answered}`.
  ///
  /// The two `_answered` fields are what tells a screen that has never asked
  /// from one the reader turned off, which are different screens.
  String catching() => _plain('brain_catching');

  /// Allows, or withdraws, catching one source: `screenshot` or `clipboard`.
  ///
  /// **Per source, and never both at once.** They are different intrusions —
  /// one wants the phone's photo library, the other sees what people paste —
  /// so saying yes to one must never say yes to the other.
  ///
  /// This authorises *noticing*. Nothing about a caught thing is read, hashed
  /// or written until the reader taps Keep, which is the whole reason this is
  /// compatible with rule 4 of `AGENTS.md`. See ADR-0080 §1 before changing
  /// anything that happens before that tap.
  void allowCatching(String source, bool granted, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> which = source.toNativeUtf8();
    try {
      append(
        _take(
          'brain_catching_allowed_op',
          _lib.lookupFunction<_NamedGrantC, _NamedGrantD>(
            'brain_catching_allowed_op',
          )(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            which,
            granted,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(which);
    }
  }

  /// What Edit Today shows (ADR-0195), as JSON: `{setup, said, chosen,
  /// changed, setups: [{key, name, sections, tiles}], sections: [{key, name,
  /// about, on, tile}]}`. `tile` is whether the section is drawn as a tile,
  /// or would be once switched on; Edit Today sends these flags back.
  ///
  /// Every section is listed, the ones on first in the reader's order, so a
  /// screen iterates and asks no questions. What Today *draws* is the day's
  /// own `sections`, never this.
  String composition() => _plain('brain_composition');

  /// Which connectors are open (ADR-0089), as JSON: `{studied, notes}`.
  String connectors() => _plain('brain_connectors');

  /// A new reader's first steps on Today (ADR-0176): `[{key, title, said,
  /// done, concept}]`, empty once all three are done.
  String firstSteps(DateTime now) => _at('brain_first_steps', now);

  /// Opens, or closes, one connector: `studied` or `notes`.
  ///
  /// **Per connector, and never both at once.** What somebody studied and what
  /// they wrote are different disclosures, so saying yes to one must never say
  /// yes to the other. The same shape as [allowCatching].
  void allowConnector(String connector, bool granted, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> which = connector.toNativeUtf8();
    try {
      append(
        _take(
          'brain_connector_allowed_op',
          _lib.lookupFunction<_NamedGrantC, _NamedGrantD>(
            'brain_connector_allowed_op',
          )(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            which,
            granted,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(which);
    }
  }

  /// What a connected AI app may read about what was studied, as JSON, or the
  /// literal `null` while that connector is closed. Built by the core and
  /// nowhere else (`connect.rs`): names and standings, never the syllabus.
  String studied(DateTime now) => _at('brain_studied', now);

  /// What a connected AI app may read about the reader's day, or `null`
  /// while that connector is closed (ADR-0175). [phoneJson] is what the
  /// phone read today, so the copy is the day Today shows.
  String dayCopy(DateTime now, String phoneJson) =>
      _with('brain_day_copy', now, phoneJson);

  /// What a connected AI app may read of what was written and saved, as JSON,
  /// or `null` while that connector is closed.
  String written(DateTime now) => _at('brain_written', now);

  /// Where a connector's copy is filed, from its secret: `{slot}`.
  String lendSlot(String secretHex) => _withText('brain_lend_slot', secretHex);

  /// Seals a connector's copy for its slot: `{slot, body}`. [nonceHex] must be
  /// 24 fresh random bytes every time.
  String lendSeal(String secretHex, String nonceHex, String copy) =>
      _threeText('brain_lend_seal', secretHex, nonceHex, copy);

  /// Records the shape of Today (ADR-0195): a setup, and the sections the
  /// reader wants after the timeline, in order.
  ///
  /// The whole list every time - a later op supersedes entirely. A tap on a
  /// setup sends that setup's own sections; a switch or a drag sends the
  /// list again with the same setup. An empty list is legal: the timeline
  /// and nothing after it, which is not the same as never having chosen.
  ///
  /// [tiles] are the sections drawn as tiles (ADR-0195 §6), each also in
  /// [sections]: the core's own looks, handed back, so this side decides
  /// none of them.
  void setToday(
    String setup,
    List<String> sections,
    List<String> tiles,
    DateTime at,
  ) {
    append(
      _threeTextOp(
        'brain_today_set_op',
        setup,
        sections.join(','),
        tiles.join(','),
        at,
      ),
    );
  }

  /// Chooses an exam, and appends it.
  ///
  /// The most consequential op a reader writes: every concept the exam covers
  /// enters scope unlit, and with it the roadmap, the census denominator and the
  /// map's untouched remainder.
  void chooseExam(String exam, DateTime at) =>
      append(_buildOp('brain_exam_chosen_op', exam, at));

  /// Narrows the scope. Nothing learned is lost.
  void dropExam(String exam, DateTime at) =>
      append(_buildOp('brain_exam_dropped_op', exam, at));

  /// Switches a feature on early. **Nothing is held back as a reward.**
  void enableFeature(String feature, DateTime at) =>
      append(_buildOp('brain_feature_enabled_op', feature, at));

  /// Turns an offer down. Never offered again.
  void dismissFeature(String feature, DateTime at) =>
      append(_buildOp('brain_feature_dismissed_op', feature, at));

  /// Records the notice the check-in just showed, so it is not said again.
  ///
  /// **The other half of [checkIn], and not optional.** The core will not
  /// repeat an observation it knows has been heard, and it learns that only
  /// from this op. A screen that draws `said` without recording `notice` gets
  /// the same sentence every morning for ever, which is how a remark becomes
  /// nagging.
  ///
  /// Written when the notice is *shown*, never when it is dismissed: one
  /// hearing is the rule, and somebody who scrolls past mid-sentence has still
  /// heard it.
  void noticeShown(String notice, DateTime at) =>
      append(_buildOp('brain_notice_shown_op', notice, at));

  /// Records how the reader wants to be spoken to: `plain`, `warm` or `roast`.
  ///
  /// **Said, never inferred.** Tone changes the wording and never which notice
  /// fires — the evidence is the same either way, and a companion that softened
  /// what it noticed would be lying politely. See ADR-0015.
  void chooseTone(String tone, DateTime at) =>
      append(_buildOp('brain_tone_chosen_op', tone, at));

  /// Names the day an exam is sat (`GoalSet`).
  ///
  /// **The only thing that gives [outlook] a horizon.** Until this is recorded
  /// the outlook answers `has_date: false` and every number in it is zero,
  /// which is the honest answer rather than an empty one: a horizon nobody
  /// named is not a horizon, and decay measured against a date the reader never
  /// gave would be a deadline the app invented for them.
  ///
  /// [sittingOn] is an instant, unlike the hour in [setRoutine]. The difference
  /// is the point — a routine is a fact about a life and survives travel, an
  /// exam sitting is a moment and does not move when the reader does.
  void setGoal({
    required String exam,
    required DateTime sittingOn,
    required DateTime at,
  }) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> cExam = exam.toNativeUtf8();
    try {
      append(
        _take(
          'brain_goal_set_op',
          _lib.lookupFunction<_GoalOpC, _GoalOpD>('brain_goal_set_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            cExam,
            sittingOn.millisecondsSinceEpoch.toDouble(),
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(cExam);
    }
  }

  // ---- what the reader means to do, and the day (ADR-0103, ADR-0104) ----

  /// Every task, as JSON: `{open, done}`, open soonest first. **No count of
  /// done tasks is offered**, and none should be made from this list.
  String tasks() => _plain('brain_tasks');

  /// The rest of today, planned by the core.
  ///
  /// [nightsJson] is what [rested] takes and [screenMinutes] today's screen
  /// time, or null. **Both are read and never kept** — handed in like the
  /// clock — and the core ignores screen time unless the reader allowed
  /// watching, whatever this side sends.
  String day(DateTime now, String nightsJson, int? screenMinutes) {
    final Pointer<Utf8> nights = nightsJson.toNativeUtf8();
    try {
      return _take(
        'brain_day',
        _lib.lookupFunction<_DayC, _DayD>('brain_day')(
          _handle,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          nights,
          screenMinutes ?? -1,
        ),
      );
    } finally {
      calloc.free(nights);
    }
  }

  /// Concepts whose name is being typed into the Atlas, best first, each
  /// with its temperature: `[{id, title, state}]` (ADR-0140).
  String findConcepts(String query, {int limit = 10, DateTime? now}) {
    final Pointer<Utf8> typed = query.toNativeUtf8();
    try {
      return _take(
        'brain_find_concepts',
        _lib.lookupFunction<_FindConceptsC, _FindConceptsD>(
          'brain_find_concepts',
        )(
          _handle,
          (now ?? DateTime.now()).millisecondsSinceEpoch.toDouble(),
          typed,
          limit,
        ),
      );
    } finally {
      calloc.free(typed);
    }
  }

  /// One of the reader's own things, back when it matters (ADR-0130), or
  /// the literal `null`.
  String resurface(DateTime now) => _at('brain_resurface', now);

  /// The week, looked back on (ADR-0131).
  String week(DateTime now) => _atLocal('brain_week', now);

  /// Your things (ADR-0159): counts by kind, dates found ahead, the newest.
  String things(DateTime now) => _atLocal('brain_things', now);

  // ---- Signals, one by one (ADR-0141) ----

  /// Which signals the reader allowed: `{apps, steps}`.
  String signals() => _plain('brain_signals');

  /// Records that the reader allowed, or withdrew, [signal] (`apps` or
  /// `steps`).
  void allowSignal(String signal, bool allowed, {DateTime? at}) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> which = signal.toNativeUtf8();
    try {
      append(
        _take(
          'brain_signal_allowed_op',
          _lib.lookupFunction<_SignalC, _SignalD>('brain_signal_allowed_op')(
            _handle,
            opId,
            (at ?? DateTime.now()).millisecondsSinceEpoch.toDouble(),
            which,
            allowed,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(which);
    }
  }

  /// Records the reader allowing, or withdrawing, something Saekhi does for
  /// them (ADR-0182): `busy_replies` or `send_sms`.
  void allowActing(String act, bool allowed, {DateTime? at}) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> which = act.toNativeUtf8();
    try {
      append(
        _take(
          'brain_acting_allowed_op',
          _lib.lookupFunction<_SignalC, _SignalD>('brain_acting_allowed_op')(
            _handle,
            opId,
            (at ?? DateTime.now()).millisecondsSinceEpoch.toDouble(),
            which,
            allowed,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(which);
    }
  }

  /// A WhatsApp chat with [number], [words] in its box, as a JSON string the
  /// phone opens like any page, or `null` (ADR-0182).
  String chatLink(String number, String words) {
    final Pointer<Utf8> n = number.toNativeUtf8();
    final Pointer<Utf8> w = words.toNativeUtf8();
    try {
      return _take(
        'brain_chat_link',
        _lib.lookupFunction<_TwoTextC, _TwoTextD>('brain_chat_link')(
          _handle,
          n,
          w,
        ),
      );
    } finally {
      calloc.free(n);
      calloc.free(w);
    }
  }

  /// When the reader is busy from now, and the reply for each stretch in
  /// their own words [template] (ADR-0182): `{windows, open}`. Writes
  /// nothing.
  String busyWith(DateTime now, String phoneJson, String template) {
    final Pointer<Utf8> phone = phoneJson.toNativeUtf8();
    final Pointer<Utf8> words = template.toNativeUtf8();
    try {
      return _take(
        'brain_busy_with',
        _lib.lookupFunction<_MovedC, _MovedD>('brain_busy_with')(
          _handle,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          phone,
          words,
        ),
      );
    } finally {
      calloc.free(phone);
      calloc.free(words);
    }
  }

  /// What the reader is told about the messages the phone caught while they
  /// were busy, or `null` (ADR-0182): `{said, rows}`. Keeps nothing.
  String messagesWith(DateTime now, String caughtJson) {
    final Pointer<Utf8> caught = caughtJson.toNativeUtf8();
    try {
      return _take(
        'brain_messages_with',
        _lib.lookupFunction<_WithC, _WithD>('brain_messages_with')(
          _handle,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          caught,
        ),
      );
    } finally {
      calloc.free(caught);
    }
  }

  /// The day, from everything the phone read today ([phoneJson] is
  /// `{nights, screen, apps, steps}`; read and never kept).
  String dayWith(DateTime now, String phoneJson) =>
      _with('brain_day_with', now, phoneJson);

  /// Ward, likewise.
  String wardWith(DateTime now, String phoneJson) =>
      _with('brain_ward_with', now, phoneJson);

  /// The week ahead (ADR-0159): seven days planned by the core, from the
  /// same phone answer.
  String weekAhead(DateTime now, String phoneJson) =>
      _with('brain_week_ahead', now, phoneJson);

  String _with(String name, DateTime now, String phoneJson) {
    final Pointer<Utf8> phone = phoneJson.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_WithC, _WithD>(name)(
          _handle,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          phone,
        ),
      );
    } finally {
      calloc.free(phone);
    }
  }

  // ---- Ward, the butler (ADR-0138) ----

  /// Everything about Ward for this moment: its name and setting, the
  /// greeting, You's line, the morning brief and the evening look-back.
  /// [nightsJson] and [screenMinutes] as [day] takes them.
  String ward(DateTime now, String nightsJson, int? screenMinutes) {
    final Pointer<Utf8> nights = nightsJson.toNativeUtf8();
    try {
      return _take(
        'brain_ward',
        _lib.lookupFunction<_DayC, _DayD>('brain_ward')(
          _handle,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          nights,
          screenMinutes ?? -1,
        ),
      );
    } finally {
      calloc.free(nights);
    }
  }

  /// Sets Ward up, whole: its [name], whether it [speaks] first, and the
  /// local minutes of the morning brief and the evening look-back, null for
  /// off. Setting it again is also how a paused kind is resumed.
  void setButler({
    required String name,
    required bool speaks,
    int? morning,
    int? evening,
    DateTime? at,
  }) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> called = name.toNativeUtf8();
    try {
      append(
        _take(
          'brain_butler_set_op',
          _lib.lookupFunction<_ButlerSetC, _ButlerSetD>('brain_butler_set_op')(
            _handle,
            opId,
            (at ?? DateTime.now()).millisecondsSinceEpoch.toDouble(),
            called,
            speaks,
            morning ?? -1,
            evening ?? -1,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(called);
    }
  }

  // ---- Life around the studying (ADR-0145) ----

  /// This week's exercise, the courses, what cannot be missed, what keeps
  /// moving, the weeks ahead that are too full, today's size and the stop
  /// sign, from everything the phone read today.
  String lifeWith(DateTime now, String phoneJson) =>
      _with('brain_life_with', now, phoneJson);

  /// Records one of ADR-0145's ops: [kind] is `exercise_plan`,
  /// `exercise_logged`, `exercise_skipped`, `course`, `class_marked`, `mark`,
  /// `obstacle` or `light_day`, and [fields] its primitives, which the core
  /// checks and refuses when malformed.
  void lifeOp(String kind, Map<String, Object?> fields, {DateTime? at}) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> named = kind.toNativeUtf8();
    final Pointer<Utf8> json = jsonEncode(fields).toNativeUtf8();
    try {
      append(
        _take(
          'brain_life_op',
          _lib.lookupFunction<_LifeOpC, _LifeOpD>('brain_life_op')(
            _handle,
            opId,
            (at ?? DateTime.now()).millisecondsSinceEpoch.toDouble(),
            named,
            json,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(named);
      calloc.free(json);
    }
  }

  // ---- The week, kept up (ADR-0146) ----

  /// What the home screen's calendar widget shows: today's plan from now on
  /// and the dated things in the week ahead, every line the core's.
  String calendarWith(DateTime now, String phoneJson) =>
      _with('brain_calendar_with', now, phoneJson);

  // ---- Ready for your go-ahead, jobs, replies (ADR-0157) ----

  /// Everything ready for the reader's go-ahead, the most pressing first.
  String readyWith(DateTime now, String phoneJson) =>
      _with('brain_ready_with', now, phoneJson);

  /// Writes what the go-ahead on offer [key] stands for - its other answer
  /// when [other] - and answers the op id, which a task's undo needs.
  String readyGo(String key, String phoneJson, {bool other = false}) {
    final String id = mintOpId();
    final DateTime now = DateTime.now();
    final Pointer<Utf8> opId = id.toNativeUtf8();
    final Pointer<Utf8> phone = phoneJson.toNativeUtf8();
    final Pointer<Utf8> named = key.toNativeUtf8();
    try {
      append(
        _take(
          'brain_ready_op',
          _lib.lookupFunction<_ReadyOpC, _ReadyOpD>('brain_ready_op')(
            _handle,
            opId,
            now.millisecondsSinceEpoch.toDouble(),
            now.timeZoneOffset.inMinutes,
            phone,
            named,
            other ? 1 : 0,
          ),
        ),
      );
      return id;
    } finally {
      calloc.free(opId);
      calloc.free(phone);
      calloc.free(named);
    }
  }

  /// "Not now" on offer [key]: never offered again.
  void declineOffer(String key) =>
      lifeOp('offer_declined', <String, Object?>{'offer': key});

  /// A job read from typed words, or `null`. Writes nothing.
  String jobWith(DateTime now, String phoneJson, String text) {
    final Pointer<Utf8> phone = phoneJson.toNativeUtf8();
    final Pointer<Utf8> words = text.toNativeUtf8();
    try {
      return _take(
        'brain_job_with',
        _lib.lookupFunction<_MovedC, _MovedD>('brain_job_with')(
          _handle,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          phone,
          words,
        ),
      );
    } finally {
      calloc.free(phone);
      calloc.free(words);
    }
  }

  /// A question about the reader's own day, answered in a sentence, or
  /// `null` when the words are not one (ADR-0163). Writes nothing.
  String aboutWith(DateTime now, String phoneJson, String text) {
    final Pointer<Utf8> phone = phoneJson.toNativeUtf8();
    final Pointer<Utf8> words = text.toNativeUtf8();
    try {
      return _take(
        'brain_about_with',
        _lib.lookupFunction<_MovedC, _MovedD>('brain_about_with')(
          _handle,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          phone,
          words,
        ),
      );
    } finally {
      calloc.free(phone);
      calloc.free(words);
    }
  }

  // ---- The reader's own rules (ADR-0183) ----

  /// A rule for the reader's days read from [text], offered as a deed is:
  /// `{said, go, done, op}`, or `null`. **Writes nothing** - [append] the
  /// `op` only when the reader taps.
  String ruleWith(String text, DateTime now) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> rule = 'rule-${mintOpId()}'.toNativeUtf8();
    final Pointer<Utf8> words = text.toNativeUtf8();
    try {
      return _take(
        'brain_rule_with',
        _lib.lookupFunction<_TwoTextOpC, _TwoTextOpD>('brain_rule_with')(
          _handle,
          opId,
          now.millisecondsSinceEpoch.toDouble(),
          rule,
          words,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(rule);
      calloc.free(words);
    }
  }

  /// The reader's rules: `[{id, said, plain, kind, words}]`.
  String rules() => _plain('brain_rules');

  /// Takes the rule [id] away.
  void dropRule(String id, {DateTime? at}) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> rule = id.toNativeUtf8();
    try {
      append(
        _take(
          'brain_rule_dropped_op',
          _lib.lookupFunction<_OpC, _OpD>('brain_rule_dropped_op')(
            _handle,
            opId,
            (at ?? DateTime.now()).millisecondsSinceEpoch.toDouble(),
            rule,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(rule);
    }
  }

  /// Something said to be done to the day, as an offer, or `null`
  /// (ADR-0165): `{said, go, done, op}`. **Writes nothing** - [append] the
  /// `op` it carries only when the reader taps.
  String deedWith(String text, DateTime now) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> words = text.toNativeUtf8();
    try {
      return _take(
        'brain_deed_with',
        _lib.lookupFunction<_DeedC, _DeedD>('brain_deed_with')(
          _handle,
          opId,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          words,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(words);
    }
  }

  /// Focus time asked for - *"focus on the deck for 2 hours"* - as an offer
  /// in the longest free stretch of today's work hours, or `null`:
  /// `{said, go, done, op}`. **Writes nothing** - [append] the `op` only
  /// when the reader taps. The task id is minted here (ADR-0005).
  String focusWith(String text, DateTime now, String phoneJson) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> task = 'task-${mintOpId()}'.toNativeUtf8();
    final Pointer<Utf8> phone = phoneJson.toNativeUtf8();
    final Pointer<Utf8> words = text.toNativeUtf8();
    try {
      return _take(
        'brain_focus_with',
        _lib.lookupFunction<_FocusC, _FocusD>('brain_focus_with')(
          _handle,
          opId,
          task,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          phone,
          words,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(task);
      calloc.free(phone);
      calloc.free(words);
    }
  }

  /// What the phone's own model wrote for what the reader [said], answered as
  /// the rules answer it, or `null` (ADR-0180): `{read_as, deed, told,
  /// intention}`, one of the last three set. A name in it the reader did not
  /// say is refused. **Writes nothing** - a `deed`'s op is [append]ed only
  /// when the reader taps.
  String understoodWith(
    String said,
    String output,
    DateTime now,
    String phoneJson,
  ) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> phone = phoneJson.toNativeUtf8();
    final Pointer<Utf8> words = said.toNativeUtf8();
    final Pointer<Utf8> written = output.toNativeUtf8();
    try {
      return _take(
        'brain_understood_with',
        _lib.lookupFunction<_UnderstoodC, _UnderstoodD>(
          'brain_understood_with',
        )(
          _handle,
          opId,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          phone,
          words,
          written,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(phone);
      calloc.free(words);
      calloc.free(written);
    }
  }

  /// The prompt the phone's own model is asked under for [said], as a JSON
  /// string (ADR-0180): the one it was trained on.
  String understoodPrompt(String said) =>
      _withText('brain_understood_prompt', said);

  /// A task that could wait, brought back to [back] (ADR-0169): the op to
  /// append on the tap, or `null`. Writes nothing.
  String bringBack(String task, DateTime back, DateTime now) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> id = task.toNativeUtf8();
    try {
      return _take(
        'brain_bring_back',
        _lib.lookupFunction<_BringBackC, _BringBackD>('brain_bring_back')(
          _handle,
          opId,
          now.millisecondsSinceEpoch.toDouble(),
          id,
          back.millisecondsSinceEpoch.toDouble(),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(id);
    }
  }

  /// Replies that fit a shared message, or `null`. Keeps nothing.
  String replies(String text, DateTime now) {
    final Pointer<Utf8> words = text.toNativeUtf8();
    try {
      return _take(
        'brain_replies',
        _lib.lookupFunction<_RepliesC, _RepliesD>('brain_replies')(
          _handle,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          words,
        ),
      );
    } finally {
      calloc.free(words);
    }
  }

  /// The scroll watch: `{on, minutes, apps, quiet_from, quiet_to}`, the
  /// quiet hours from the sleep said or the nights in [phoneJson].
  String scrollWatch(DateTime now, String phoneJson) =>
      _with('brain_scroll_watch', now, phoneJson);

  /// Sets the scroll watch: [minutes] of 0 turns it off (rule 4: a consent).
  void setScrollWatch(int minutes, List<String> apps) => lifeOp(
    'scroll_watch',
    <String, Object?>{'minutes': minutes, 'apps': apps},
  );

  /// Day one, answered (ADR-0156): whether the reader has said what they are
  /// working towards, which first questions they answered, and when they
  /// sleep as the core uses it.
  String startWith(DateTime now, String phoneJson) =>
      _with('brain_start_with', now, phoneJson);

  /// What moved in today's plan since this part of the day began. Hand back
  /// the last answer's `kept`, or an empty string the first time.
  String movedWith(DateTime now, String phoneJson, String keptJson) {
    final Pointer<Utf8> phone = phoneJson.toNativeUtf8();
    final Pointer<Utf8> kept = keptJson.toNativeUtf8();
    try {
      return _take(
        'brain_moved_with',
        _lib.lookupFunction<_MovedC, _MovedD>('brain_moved_with')(
          _handle,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
          phone,
          kept,
        ),
      );
    } finally {
      calloc.free(phone);
      calloc.free(kept);
    }
  }

  /// Every skill the reader practises, with its hours, heat, level,
  /// achievements and the calendar of minutes behind them (ADR-0153). A
  /// reading of the log; writes nothing.
  String practice(DateTime now) => _atLocal('brain_practice', now);

  /// The reader's goals this week, each measured from the log, with next
  /// week's size where the weeks behind it suggest one (ADR-0167).
  String goals(DateTime now) => _atLocal('brain_goals', now);

  /// Food and water, today and this week (ADR-0171).
  String health(DateTime now) => _atLocal('brain_health', now);

  /// A letter from Saekhi about a month (ADR-0170): the last whole month,
  /// or with [thisMonth] the month so far.
  String letter(DateTime now, {bool thisMonth = false}) => _take(
    'brain_letter',
    _lib.lookupFunction<_LetterC, _LetterD>('brain_letter')(
      _handle,
      now.millisecondsSinceEpoch.toDouble(),
      now.timeZoneOffset.inMinutes,
      thisMonth,
    ),
  );

  /// This week's spending (ADR-0168).
  String spending(DateTime now) => _atLocal('brain_spending', now);

  /// The facts in a page the reader handed over - dates, links, phone
  /// numbers, emails, amounts, reference numbers, addresses - with one-time
  /// codes and card numbers left out (ADR-0151). Writes nothing.
  String facts(String text, DateTime now) {
    final Pointer<Utf8> arg = text.toNativeUtf8();
    try {
      return _take(
        'brain_facts',
        _lib.lookupFunction<_QuarterlyC, _QuarterlyD>('brain_facts')(
          _handle,
          arg,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
        ),
      );
    } finally {
      calloc.free(arg);
    }
  }

  /// The next three months from a calendar file, a WhatsApp chat export, a
  /// timetable or a photo's lines, read into a draft for the reader to look
  /// over. Writes nothing.
  String quarterly(String text, DateTime now) {
    final Pointer<Utf8> arg = text.toNativeUtf8();
    try {
      return _take(
        'brain_quarterly',
        _lib.lookupFunction<_QuarterlyC, _QuarterlyD>('brain_quarterly')(
          _handle,
          arg,
          now.millisecondsSinceEpoch.toDouble(),
          now.timeZoneOffset.inMinutes,
        ),
      );
    } finally {
      calloc.free(arg);
    }
  }

  /// Records the reader's one tap on how the day felt: `low`, `okay` or
  /// `good`.
  void noteMood(String mood, {DateTime? at}) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> said = mood.toNativeUtf8();
    try {
      append(
        _take(
          'brain_mood_noted_op',
          _lib.lookupFunction<_MoodC, _MoodD>('brain_mood_noted_op')(
            _handle,
            opId,
            (at ?? DateTime.now()).millisecondsSinceEpoch.toDouble(),
            said,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(said);
    }
  }

  /// Records that a nudge of [kind] fired at [sent], and whether the reader
  /// [opened] the app from it. Written once per firing, from what the phone
  /// kept of it; the core treats a second report as the same fact.
  void nudgeHeard({
    required String kind,
    required DateTime sent,
    required bool opened,
    DateTime? at,
  }) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> said = kind.toNativeUtf8();
    try {
      append(
        _take(
          'brain_nudge_heard_op',
          _lib.lookupFunction<_HeardC, _HeardD>('brain_nudge_heard_op')(
            _handle,
            opId,
            (at ?? DateTime.now()).millisecondsSinceEpoch.toDouble(),
            said,
            sent.millisecondsSinceEpoch.toDouble(),
            opened,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(said);
    }
  }

  /// Writes a task, whole — a new one, or an edit superseding the last.
  ///
  /// [task] is null for a new one, and an id is minted here. An empty [title]
  /// with a [line] from [note] is a line to come back to, and with a [reply]
  /// someone to get back to (ADR-0194); the core words both titles. **A
  /// rewrite passes the task's own [reply] back**, as it does its note and
  /// line, or a *Later* turns *Get back to Aman* into homework. Returns the
  /// task's id.
  String setTask({
    String? task,
    String title = '',
    DateTime? due,
    DateTime? planned,
    int? minutes,
    String? concept,
    String? note,
    String? line,
    TaskReply? reply,
    required DateTime at,
  }) {
    final String id = task ?? 'task-${mintOpId()}';
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> cTask = id.toNativeUtf8();
    final Pointer<Utf8> cTitle = title.toNativeUtf8();
    final Pointer<Utf8> cConcept = concept == null
        ? nullptr
        : concept.toNativeUtf8();
    final Pointer<Utf8> cNote = note == null ? nullptr : note.toNativeUtf8();
    final Pointer<Utf8> cLine = line == null ? nullptr : line.toNativeUtf8();
    final Pointer<Utf8> cPerson = reply == null
        ? nullptr
        : reply.person.toNativeUtf8();
    final String? app = reply?.app;
    final Pointer<Utf8> cApp = app == null ? nullptr : app.toNativeUtf8();
    final Pointer<Utf8> cVia = reply == null
        ? nullptr
        : reply.via.toNativeUtf8();
    try {
      append(
        _take(
          'brain_task_set_op',
          _lib.lookupFunction<_TaskSetC, _TaskSetD>('brain_task_set_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            cTask,
            cTitle,
            due?.millisecondsSinceEpoch.toDouble() ?? -1,
            planned?.millisecondsSinceEpoch.toDouble() ?? -1,
            minutes ?? 0,
            cConcept,
            cNote,
            cLine,
            cPerson,
            cApp,
            reply?.wrote?.millisecondsSinceEpoch.toDouble() ?? -1,
            cVia,
          ),
        ),
      );
      return id;
    } finally {
      calloc.free(opId);
      calloc.free(cTask);
      calloc.free(cTitle);
      if (cConcept != nullptr) calloc.free(cConcept);
      if (cNote != nullptr) calloc.free(cNote);
      if (cLine != nullptr) calloc.free(cLine);
      if (cPerson != nullptr) calloc.free(cPerson);
      if (cApp != nullptr) calloc.free(cApp);
      if (cVia != nullptr) calloc.free(cVia);
    }
  }

  /// Marks a task done, or not done after all.
  void markTask(String task, bool done, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> cTask = task.toNativeUtf8();
    try {
      append(
        _take(
          'brain_task_done_op',
          _lib.lookupFunction<_TaskDoneC, _TaskDoneD>('brain_task_done_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            cTask,
            done,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(cTask);
    }
  }

  /// Takes a task off the list. Its history stays in the log.
  void dropTask(String task, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> cTask = task.toNativeUtf8();
    try {
      append(
        _take(
          'brain_task_dropped_op',
          _lib.lookupFunction<_OpC, _OpD>('brain_task_dropped_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            cTask,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(cTask);
    }
  }

  /// The words to listen for, as a JSON array (ADR-0104).
  String keywords() => _plain('brain_keywords');

  /// Sets the words to listen for: the whole list, superseding the last.
  ///
  /// Throws [BrainError] with a sentence to show when the list is longer than
  /// the core keeps, rather than keeping some of it quietly.
  void setKeywords(List<String> words, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> list = jsonEncode(words).toNativeUtf8();
    try {
      append(
        _take(
          'brain_keywords_set_op',
          _lib.lookupFunction<_OpC, _OpD>('brain_keywords_set_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            list,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(list);
    }
  }

  /// The lines of [text] holding the reader's words. The text is not kept.
  String keywordHits(String text) => _withText('brain_keyword_hits', text);

  /// The same, across every kept note.
  String keywordsInNotes() => _plain('brain_keywords_in_notes');

  /// Whether the reader allowed signals from outside the app — screen time
  /// (ADR-0015). False until they said yes. A system permission is not this.
  bool get mayWatch =>
      _lib.lookupFunction<_AskC, _AskD>('brain_may_watch')(_handle);

  /// Records the reader allowing, or withdrawing, their own AI wording an
  /// answer from the passages a question cites (ADR-0143).
  void allowAsking(bool granted, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    try {
      append(
        _take(
          'brain_asking_allowed_op',
          _lib.lookupFunction<_GrantC, _GrantD>('brain_asking_allowed_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            granted,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
    }
  }

  /// Records the reader allowing, or withdrawing, Study mode (ADR-0128).
  void allowFocus(bool granted, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    try {
      append(
        _take(
          'brain_focus_allowed_op',
          _lib.lookupFunction<_GrantC, _GrantD>('brain_focus_allowed_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            granted,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
    }
  }

  /// Records the reader allowing, or withdrawing, that.
  void allowWatching(bool granted, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    try {
      append(
        _take(
          'brain_watching_allowed_op',
          _lib.lookupFunction<_GrantC, _GrantD>('brain_watching_allowed_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            granted,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
    }
  }

  /// What is waiting on the reader today: fading, asked for, due, left a
  /// while (ADR-0068).
  ///
  /// **The browser asks its own core the same question of the same ops**, which
  /// is why the two lists agree without either one sending the other a list.
  String toDo(DateTime now) => _atLocal('brain_to_do', now);

  /// Asks to have a capture brought back at [when] (`ReminderSet`, ADR-0066).
  ///
  /// One per capture: setting it again moves it. [when] is an instant this side
  /// worked out — see `core/when.dart` — because the core holds no clock.
  void remind(String capture, {required DateTime when, required DateTime at}) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> cCapture = capture.toNativeUtf8();
    try {
      append(
        _take(
          'brain_reminder_set_op',
          _lib.lookupFunction<_InstantOpC, _InstantOpD>(
            'brain_reminder_set_op',
          )(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            cCapture,
            when.millisecondsSinceEpoch.toDouble(),
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(cCapture);
    }
  }

  /// Stops asking about a capture (`ReminderCleared`). The asking stays in the
  /// log; only the reminder goes.
  void clearReminder(String capture, DateTime at) =>
      append(_buildOp('brain_reminder_cleared_op', capture, at));

  /// Moves a capture through the queue: [state] is `inbox`, `later` or
  /// `archived`, and the core refuses anything else by name.
  void triage(String capture, String state, DateTime at) =>
      append(_twoTextOp('brain_capture_triaged_op', capture, state, at));

  // ---- another of the reader's devices on the same network (ADR-0069, v2) ----
  //
  // One device listens and shows a code; the other types it and calls. A
  // browser only calls; a phone listens, and since v2 calls another phone too.
  // Keys and nonces cross as hex and sealed bodies as base64, and every one of
  // these answers is the core's.

  /// This device's public key, from the secret it keeps. `{"public": hex}`.
  String linkPublic(String secretHex) =>
      _withText('brain_link_public', secretHex);

  /// The listener's commitment to a pairing nonce, made before it has seen the
  /// caller's. `{"public": hex, "commit": hex}`.
  String linkCommit(
    String secretHex,
    String callerPublicHex,
    String nonceHex,
  ) => _threeText('brain_link_commit', secretHex, callerPublicHex, nonceHex);

  /// The six digits both screens show. `{"digits": "042 917"}`.
  String linkDigits(
    String callerPublicHex,
    String listenerPublicHex,
    String callerNonceHex,
    String listenerNonceHex,
  ) => _fourText(
    'brain_link_digits',
    callerPublicHex,
    listenerPublicHex,
    callerNonceHex,
    listenerNonceHex,
  );

  /// The code to show for where this device is listening. `{"code": "ABCD-EFGH"}`.
  String linkWhere(String host, int slot) {
    final Pointer<Utf8> cHost = host.toNativeUtf8();
    try {
      return _take(
        'brain_link_where',
        _lib.lookupFunction<_TextByteC, _TextByteD>('brain_link_where')(
          _handle,
          cHost,
          slot,
        ),
      );
    } finally {
      calloc.free(cHost);
    }
  }

  /// Which address the code should carry, from every interface this device
  /// found: `[{"name": "wlan0", "address": "192.168.1.20"}, ...]`.
  /// `{"address": "192.168.43.1"}`, or `{"address": null}` when none can be
  /// reached from another device. The ranking is the core's: never a carrier,
  /// VPN or loopback address, and the hotspot first.
  String linkPick(String candidatesJson) =>
      _withText('brain_link_pick', candidatesJson);

  /// Where a typed code points. `{"host": "192.168.1.20", "port": 47312}`.
  /// Throws a [BrainError] that says so when the code has a typo in it.
  String linkFind(String code) => _withText('brain_link_find', code);

  /// The six digits as the caller works them out, only after checking that
  /// the listener revealed the nonce it committed to. `{"digits": "042 917"}`.
  /// A broken promise throws: nothing may be pinned.
  String linkCheckedDigits(
    String commitHex,
    String callerPublicHex,
    String listenerPublicHex,
    String callerNonceHex,
    String listenerNonceHex,
  ) {
    final List<Pointer<Utf8>> args = <Pointer<Utf8>>[
      for (final String s in <String>[
        commitHex,
        callerPublicHex,
        listenerPublicHex,
        callerNonceHex,
        listenerNonceHex,
      ])
        s.toNativeUtf8(),
    ];
    try {
      return _take(
        'brain_link_checked_digits',
        _lib.lookupFunction<_FiveTextC, _FiveTextD>(
          'brain_link_checked_digits',
        )(_handle, args[0], args[1], args[2], args[3], args[4]),
      );
    } finally {
      args.forEach(calloc.free);
    }
  }

  /// A sealed call to a paired listener: a page of this log after
  /// [mineAfter], asking for the listener's ops after [theirsAfter].
  /// [nonceHex] is 24 fresh random bytes; [limit] 0 means 500.
  ///
  /// `{"body": base64, "ticket": {..}, "sending": N}`. Send `body`; keep
  /// `ticket` until the answer arrives and hand it, re-encoded as JSON, to
  /// [linkTake]. The ticket holds no secret.
  String linkCall(
    String secretHex,
    String listenerPublicHex,
    String nonceHex,
    int mineAfter,
    int theirsAfter,
    int limit,
  ) {
    final Pointer<Utf8> cSecret = secretHex.toNativeUtf8();
    final Pointer<Utf8> cListener = listenerPublicHex.toNativeUtf8();
    final Pointer<Utf8> cNonce = nonceHex.toNativeUtf8();
    try {
      return _take(
        'brain_link_call',
        _lib.lookupFunction<_CallC, _CallD>('brain_link_call')(
          _handle,
          cSecret,
          cListener,
          cNonce,
          mineAfter,
          theirsAfter,
          limit,
        ),
      );
    } finally {
      calloc.free(cSecret);
      calloc.free(cListener);
      calloc.free(cNonce);
    }
  }

  /// Takes the listener's answer to the call [ticketJson] came from, and
  /// **writes what it took through before returning**, so the cursors it
  /// hands back never run ahead of what is on disk.
  ///
  /// `{"taken": [...], "merged": N, "mine_after": N, "theirs_after": N,
  /// "more": bool, "held": null|"theirs"|"mine", "say": "..."}`. Keep both
  /// cursors and call again while `more`. Throws when the answer does not
  /// open — a replay, an answer to another call, an unpaired device — and then
  /// nothing was merged and the old cursors are the ones to keep.
  String linkTake(
    String secretHex,
    String listenerPublicHex,
    String ticketJson,
    String body,
  ) => _fourText(
    'brain_link_take',
    secretHex,
    listenerPublicHex,
    ticketJson,
    body,
  );

  /// Answers a paired caller's sealed call: merges its ops as far as the two
  /// schemas allow, writes them through, and seals a page of this device's
  /// own, bound to that one call.
  ///
  /// Throws when the call does not open — a device that is not paired, a
  /// message changed on the way, or a v1 call. Refusing the whole call is the
  /// only safe answer where an op log is concerned.
  String linkAnswer(
    String secretHex,
    String callerPublicHex,
    String nonceHex,
    String body,
    int limit,
  ) {
    final Pointer<Utf8> cSecret = secretHex.toNativeUtf8();
    final Pointer<Utf8> cCaller = callerPublicHex.toNativeUtf8();
    final Pointer<Utf8> cNonce = nonceHex.toNativeUtf8();
    final Pointer<Utf8> cBody = body.toNativeUtf8();
    try {
      return _take(
        'brain_link_answer',
        _lib.lookupFunction<_AnswerC, _AnswerD>('brain_link_answer')(
          _handle,
          cSecret,
          cCaller,
          cNonce,
          cBody,
          limit,
        ),
      );
    } finally {
      calloc.free(cSecret);
      calloc.free(cCaller);
      calloc.free(cNonce);
      calloc.free(cBody);
    }
  }

  /// Records when the reader means to work.
  ///
  /// **The honest form of a habit feature.** It says when somebody is willing to
  /// be spoken to; it is not a count of days they did not miss, and there is no
  /// streak in this product. [days] is `mon`..`sun`, [hour] is 0-23 in their
  /// own local time — "evenings" is a fact about a life, not about a moment.
  void setRoutine({
    required List<String> days,
    required int hour,
    required int minutes,
    required DateTime at,
  }) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> cDays = days.join(',').toNativeUtf8();
    try {
      append(
        _take(
          'brain_routine_set_op',
          _lib.lookupFunction<_RoutineOpC, _RoutineOpD>('brain_routine_set_op')(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            cDays,
            hour,
            minutes,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(cDays);
    }
  }

  /// Starts an empty, untitled note and answers its id.
  ///
  /// The id is minted here, like every other id in this app, because it has to
  /// exist before the op that carries it (ADR-0005).
  String createNote(DateTime at) {
    final String note = 'note-${mintOpId()}';
    append(_buildOp('brain_note_created_op', note, at));
    return note;
  }

  /// Names a note. A blank title is refused by the core — leave it untitled.
  void titleNote({
    required String noteId,
    required String title,
    required DateTime at,
  }) => append(_twoTextOp('brain_note_titled_op', noteId, title, at));

  /// Keeps a note at the top of the shelf, or lets go of it (ADR-0110).
  void pinNote(String noteId, bool pinned, DateTime at) =>
      _noteFlag('brain_note_pinned_op', noteId, pinned, at);

  /// Puts a note away, or brings it back (ADR-0110). About the shelf only:
  /// its cards stay due and its concepts stay lit (I-81).
  void archiveNote(String noteId, bool archived, DateTime at) =>
      _noteFlag('brain_note_archived_op', noteId, archived, at);

  void _noteFlag(String name, String noteId, bool value, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> note = noteId.toNativeUtf8();
    try {
      append(
        _take(
          name,
          _lib.lookupFunction<_TaskDoneC, _TaskDoneD>(name)(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            note,
            value,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(note);
    }
  }

  /// The dates still ahead in the reader's notes, soonest first (ADR-0111):
  /// every note on the shelf, or [note] alone. [limit] zero is all of them.
  ///
  /// **Read from the notes' words every time.** Nothing is written to find
  /// them, and nothing about one is stored but the reader hiding it.
  String foundDates({String note = '', int limit = 0, DateTime? now}) {
    final DateTime at = now ?? DateTime.now();
    final Pointer<Utf8> cNote = note.toNativeUtf8();
    try {
      return _take(
        'brain_found_dates',
        _lib.lookupFunction<_FoundDatesC, _FoundDatesD>('brain_found_dates')(
          _handle,
          at.millisecondsSinceEpoch.toDouble(),
          at.timeZoneOffset.inMinutes,
          cNote,
          limit,
        ),
      );
    } finally {
      calloc.free(cNote);
    }
  }

  /// What is coming, soonest first: found dates and timed tasks in one
  /// order, as `{items, total}`. [limit] zero is all.
  String comingUp({int limit = 0, DateTime? now}) {
    final DateTime at = now ?? DateTime.now();
    return _take(
      'brain_coming_up',
      _lib.lookupFunction<_ComingUpC, _ComingUpD>('brain_coming_up')(
        _handle,
        at.millisecondsSinceEpoch.toDouble(),
        at.timeZoneOffset.inMinutes,
        limit,
      ),
    );
  }

  /// Hides a found date - the reader saying it is not one to offer - or
  /// offers it again. A date is known by its note, its block and the words
  /// that said it.
  void hideFoundDate({
    required String noteId,
    required String blockId,
    required String said,
    required bool hidden,
    required DateTime at,
  }) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> note = noteId.toNativeUtf8();
    final Pointer<Utf8> block = blockId.toNativeUtf8();
    final Pointer<Utf8> words = said.toNativeUtf8();
    try {
      append(
        _take(
          'brain_date_hidden_op',
          _lib.lookupFunction<_DateHiddenC, _DateHiddenD>(
            'brain_date_hidden_op',
          )(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            note,
            block,
            words,
            hidden,
          ),
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(note);
      calloc.free(block);
      calloc.free(words);
    }
  }

  /// A reminder of a found date at [remind]: a task the core titles, makes
  /// due when the date begins, and files under the note and the line. Returns
  /// the task's id.
  String remindOfFoundDate({
    required String noteId,
    required String blockId,
    required String said,
    required DateTime remind,
    required DateTime at,
  }) {
    final String id = 'task-${mintOpId()}';
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> task = id.toNativeUtf8();
    final Pointer<Utf8> note = noteId.toNativeUtf8();
    final Pointer<Utf8> block = blockId.toNativeUtf8();
    final Pointer<Utf8> words = said.toNativeUtf8();
    try {
      append(
        _take(
          'brain_date_task_op',
          _lib.lookupFunction<_FoundDateTaskC, _FoundDateTaskD>(
            'brain_date_task_op',
          )(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            task,
            note,
            block,
            words,
            remind.millisecondsSinceEpoch.toDouble(),
            at.timeZoneOffset.inMinutes,
          ),
        ),
      );
      return id;
    } finally {
      calloc.free(opId);
      calloc.free(task);
      calloc.free(note);
      calloc.free(block);
      calloc.free(words);
    }
  }

  /// Ticks or unticks one box in a note, and answers how many ops that took.
  ///
  /// **The core rewrites the box's own line**, in the one character inside the
  /// box, so the block keeps its id (I-7). A box already in that state writes
  /// nothing and answers zero, as an unchanged save does.
  int checkNote({
    required String noteId,
    required String blockId,
    required bool done,
    required DateTime at,
  }) {
    final Pointer<Utf8> prefix = mintOpId().toNativeUtf8();
    final Pointer<Utf8> note = noteId.toNativeUtf8();
    final Pointer<Utf8> block = blockId.toNativeUtf8();
    final String built;
    try {
      built = _take(
        'brain_note_check_ops',
        _lib.lookupFunction<_NoteCheckC, _NoteCheckD>('brain_note_check_ops')(
          _handle,
          prefix,
          at.millisecondsSinceEpoch.toDouble(),
          note,
          block,
          done,
        ),
      );
    } finally {
      calloc.free(prefix);
      calloc.free(note);
      calloc.free(block);
    }
    final List<Map<String, dynamic>> ops = committedOps(built);
    for (final Map<String, dynamic> op in ops) {
      append(jsonEncode(op));
    }
    return ops.length;
  }

  /// Saves a whole note, and answers how many ops that took.
  ///
  /// **The surface never decides what a block is.** It hands over the text the
  /// reader typed; the core runs it through the same markdown parser and the
  /// same reconciliation that everything else uses, and answers the ops. That
  /// is what keeps a block's id stable across edits to its neighbours (I-7),
  /// which is what keeps a highlight or a card anchored to the third paragraph
  /// when somebody rewrites the first.
  ///
  /// **Zero is the usual answer and is not a failure.** A save that changes
  /// nothing writes nothing, so an idle autosave costs one call and no ops.
  ///
  /// Block ids are minted here and only drawn on when a genuinely new block
  /// appears. The pool is deliberately generous: running out is an error naming
  /// the shortfall, and there is no reason to meet it exactly.
  int saveNote({
    required String noteId,
    required String text,
    required DateTime at,
  }) {
    final int room = _blocksAtMost(text) + 8;
    final List<String> fresh = <String>[
      for (int i = 0; i < room; i++) 'blk-${mintOpId()}',
    ];
    final Pointer<Utf8> prefix = mintOpId().toNativeUtf8();
    final Pointer<Utf8> note = noteId.toNativeUtf8();
    final Pointer<Utf8> body = text.toNativeUtf8();
    final Pointer<Utf8> pool = jsonEncode(fresh).toNativeUtf8();
    final String built;
    try {
      built = _take(
        'brain_note_save_ops',
        _lib.lookupFunction<_SaveNoteC, _SaveNoteD>('brain_note_save_ops')(
          _handle,
          prefix,
          at.millisecondsSinceEpoch.toDouble(),
          note,
          body,
          pool,
        ),
      );
    } finally {
      calloc.free(prefix);
      calloc.free(note);
      calloc.free(body);
      calloc.free(pool);
    }

    final List<Map<String, dynamic>> ops = committedOps(built);
    for (final Map<String, dynamic> op in ops) {
      append(jsonEncode(op));
    }
    return ops.length;
  }

  // ---- what the reader adds (ADR-0090) ----

  /// Writes a card the reader made — typed, or drafted and kept — and answers
  /// its id.
  ///
  /// `mine-` and a time-sortable suffix, so the queue asks a reader's own cards
  /// oldest first by nothing more than their ids.
  ///
  /// With [note], the card remembers the note it was made from, and Review
  /// says so (ADR-0117 §6). Which line of the note it points at is the core's
  /// choice, not this method's.
  String createCard({
    required String concept,
    required String prompt,
    required String answer,
    required DateTime at,
    String? note,
  }) {
    final String card = 'mine-${mintOpId()}';
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> id = card.toNativeUtf8();
    final Pointer<Utf8> about = concept.toNativeUtf8();
    final Pointer<Utf8> q = prompt.toNativeUtf8();
    final Pointer<Utf8> a = answer.toNativeUtf8();
    final Pointer<Utf8> from = (note ?? '').toNativeUtf8();
    try {
      append(
        note == null
            ? _take(
                'brain_card_created_op',
                _lib.lookupFunction<_CardOpC, _CardOpD>(
                  'brain_card_created_op',
                )(
                  _handle,
                  opId,
                  at.millisecondsSinceEpoch.toDouble(),
                  id,
                  about,
                  q,
                  a,
                ),
              )
            : _take(
                'brain_card_from_note_op',
                _lib.lookupFunction<_NoteCardOpC, _NoteCardOpD>(
                  'brain_card_from_note_op',
                )(
                  _handle,
                  opId,
                  at.millisecondsSinceEpoch.toDouble(),
                  id,
                  about,
                  from,
                  q,
                  a,
                ),
              ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(id);
      calloc.free(about);
      calloc.free(q);
      calloc.free(a);
      calloc.free(from);
    }
    return card;
  }

  /// Names a concept of the reader's own and answers its id.
  ///
  /// Minted here under `yours/topics/`, with the name folded into it so the id
  /// reads as something in a log export, and a time-sortable tail so two
  /// topics with one name are still two.
  String declareConcept(String title, DateTime at) {
    final String slug = title
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final String head = slug.length > 32 ? slug.substring(0, 32) : slug;
    final String concept =
        'yours/topics/${head.isEmpty ? 'topic' : head}-${mintOpId()}';
    append(_twoTextOp('brain_concept_declared_op', concept, title, at));
    return concept;
  }

  /// What a share from another app becomes, as the core decides (ADR-0102):
  /// `{"kind": "link" | "duplicate" | "text" | "nothing", ...}`.
  ///
  /// **Appends nothing.** A link comes back with its `CaptureSaved` op for
  /// the caller to append, so every write still goes through [append].
  String keepShared(String text, String subject, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> capture = 'cap-${mintOpId()}'.toNativeUtf8();
    final Pointer<Utf8> body = text.toNativeUtf8();
    final Pointer<Utf8> about = subject.toNativeUtf8();
    try {
      return _take(
        'brain_keep_shared',
        _lib.lookupFunction<_KeepSharedC, _KeepSharedD>('brain_keep_shared')(
          _handle,
          opId,
          at.millisecondsSinceEpoch.toDouble(),
          capture,
          body,
          about,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(capture);
      calloc.free(body);
      calloc.free(about);
    }
  }

  /// Files a save against the concepts [text] speaks of, and answers how many.
  ///
  /// The text is read by the core and not kept; only which concepts it named
  /// is written.
  int fileCapture(String capture, String text, DateTime at) {
    final List<Map<String, dynamic>> ops = committedOps(
      _twoTextOp('brain_capture_touched_ops', capture, text, at),
    );
    for (final Map<String, dynamic> op in ops) {
      append(jsonEncode(op));
    }
    return ops.length;
  }

  /// A PDF's words as a note to keep (ADR-0127): `{note, words, cut}`, the
  /// paragraphs quoted and cut at the core's limit.
  String documentNote(String text) => _withText('brain_document_note', text);

  /// Brings in a Pocket, Raindrop or Instapaper export, or a browser's
  /// bookmarks file (ADR-0127), and answers what the core found:
  /// `{format, new, already, unreadable, left}`. Every link not kept before
  /// is appended as a bookmark; **nothing is fetched** - each page is read
  /// when it is opened.
  Map<String, dynamic> importBookmarks(String text, DateTime at) {
    final String id = mintOpId();
    final Pointer<Utf8> body = text.toNativeUtf8();
    final Pointer<Utf8> ops = 'imp-$id'.toNativeUtf8();
    final Pointer<Utf8> captures = 'cap-$id'.toNativeUtf8();
    final String json;
    try {
      json = _take(
        'brain_bookmark_import',
        _lib.lookupFunction<_ImportC, _ImportD>('brain_bookmark_import')(
          _handle,
          body,
          ops,
          captures,
          at.millisecondsSinceEpoch.toDouble(),
        ),
      );
    } finally {
      calloc.free(body);
      calloc.free(ops);
      calloc.free(captures);
    }
    final Object? answer = jsonDecode(json);
    if (answer is! Map<String, dynamic>) return const <String, dynamic>{};
    for (final Object? op in (answer['ops'] as List?) ?? const <Object?>[]) {
      if (op is Map<String, dynamic>) append(jsonEncode(op));
    }
    return answer..remove('ops');
  }

  /// Keeps the words of a saved page, read by the core from its [html]
  /// (ADR-0115), and answers how many words were kept.
  ///
  /// **Zero is a page with nothing to read** - a login wall, a page drawn by
  /// script - and writes nothing: the capture stays the bookmark it was.
  int readPage({
    required String capture,
    required String html,
    required DateTime at,
  }) {
    final String built;
    try {
      built = _twoTextOp('brain_capture_read_op', capture, html, at);
    } on BrainPoisoned {
      rethrow;
    } on BrainError {
      return 0;
    }
    final Object? read = jsonDecode(built);
    if (read is! Map<String, dynamic> || read['op'] is! Map) return 0;
    append(jsonEncode(read['op']));
    return (read['words'] as num?)?.toInt() ?? 0;
  }

  /// One search across everything kept (ADR-0115): notes, saved pages - their
  /// titles and their words - and marked passages, best first. Ask for some
  /// kinds by setting their flags; none set is all three.
  /// A question answered from the reader's own notes and saved pages, with
  /// no model (ADR-0129): `{asking, said, cited}`.
  String ask(String question, DateTime now) =>
      _textAt('brain_ask', question, now);

  String search(
    String query, {
    bool captures = false,
    bool notes = false,
    bool highlights = false,
    int limit = 0,
    DateTime? now,
  }) {
    final DateTime at = now ?? DateTime.now();
    final Pointer<Utf8> words = query.toNativeUtf8();
    try {
      return _take(
        'brain_search',
        _lib.lookupFunction<_SearchC, _SearchD>('brain_search')(
          _handle,
          words,
          captures,
          notes,
          highlights,
          limit,
          at.millisecondsSinceEpoch.toDouble(),
        ),
      );
    } finally {
      calloc.free(words);
    }
  }

  /// What else the reader has about the same thing as one note or one saved
  /// page, most related first, each with the core's reason (ADR-0115).
  String related({required bool note, required String id, int limit = 0}) {
    final Pointer<Utf8> kind = (note ? 'note' : 'capture').toNativeUtf8();
    final Pointer<Utf8> of = id.toNativeUtf8();
    try {
      return _take(
        'brain_related',
        _lib.lookupFunction<_RelatedC, _RelatedD>('brain_related')(
          _handle,
          kind,
          of,
          limit,
        ),
      );
    } finally {
      calloc.free(kind);
      calloc.free(of);
    }
  }

  /// Reads typed or spoken words as what the reader means to do, and when
  /// (ADR-0116): the JSON `null` for words that say when and not what.
  String intentionRead(String text, {DateTime? now}) {
    final DateTime at = now ?? DateTime.now();
    final Pointer<Utf8> words = text.toNativeUtf8();
    try {
      return _take(
        'brain_intention_read',
        _lib.lookupFunction<_TextAtLocalC, _TextAtLocalD>(
          'brain_intention_read',
        )(
          _handle,
          words,
          at.millisecondsSinceEpoch.toDouble(),
          at.timeZoneOffset.inMinutes,
        ),
      );
    } finally {
      calloc.free(words);
    }
  }

  /// Puts what [text] says the reader will do on the list, titled and timed
  /// by the core (ADR-0116), and answers the task's id. A refusal - words that
  /// say when and not what - is a [BrainError].
  String addIntention(String text, DateTime at) {
    final String id = 'task-${mintOpId()}';
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> task = id.toNativeUtf8();
    final Pointer<Utf8> words = text.toNativeUtf8();
    try {
      append(
        _take(
          'brain_intention_task_op',
          _lib.lookupFunction<_IntentionTaskC, _IntentionTaskD>(
            'brain_intention_task_op',
          )(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            task,
            words,
            at.timeZoneOffset.inMinutes,
          ),
        ),
      );
      return id;
    } finally {
      calloc.free(opId);
      calloc.free(task);
      calloc.free(words);
    }
  }

  /// What the reader's notes say they will do (ADR-0116): [note] empty is what
  /// the task list offers, a note's id every one in that note. [limit] zero
  /// is all of them.
  String noteIntentions({String note = '', int limit = 0, DateTime? now}) {
    final DateTime at = now ?? DateTime.now();
    final Pointer<Utf8> cNote = note.toNativeUtf8();
    try {
      return _take(
        'brain_note_intentions',
        _lib.lookupFunction<_FoundDatesC, _FoundDatesD>(
          'brain_note_intentions',
        )(
          _handle,
          at.millisecondsSinceEpoch.toDouble(),
          at.timeZoneOffset.inMinutes,
          cNote,
          limit,
        ),
      );
    } finally {
      calloc.free(cNote);
    }
  }

  /// Puts one line of a note on the list, as the core reads it (ADR-0116),
  /// and answers the task's id. The task's source is the note and the line.
  String addNoteIntention({
    required String noteId,
    required String blockId,
    required String line,
    required DateTime at,
  }) {
    final String id = 'task-${mintOpId()}';
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> task = id.toNativeUtf8();
    final Pointer<Utf8> note = noteId.toNativeUtf8();
    final Pointer<Utf8> block = blockId.toNativeUtf8();
    final Pointer<Utf8> words = line.toNativeUtf8();
    try {
      append(
        _take(
          'brain_note_intention_task_op',
          _lib.lookupFunction<_NoteIntentionTaskC, _NoteIntentionTaskD>(
            'brain_note_intention_task_op',
          )(
            _handle,
            opId,
            at.millisecondsSinceEpoch.toDouble(),
            task,
            note,
            block,
            words,
            at.timeZoneOffset.inMinutes,
          ),
        ),
      );
      return id;
    } finally {
      calloc.free(opId);
      calloc.free(task);
      calloc.free(note);
      calloc.free(block);
      calloc.free(words);
    }
  }

  /// Everything the reader kept or wrote that speaks of [concept].
  String sourcesOf(String concept) => _withText('brain_sources_of', concept);

  /// Saves and notes behind each concept, for the map.
  String sourceCounts() => _plain('brain_source_counts');

  /// The concepts one note names.
  String conceptsInNote(String noteId) =>
      _withText('brain_concepts_in_note', noteId);

  /// The concepts the reader named for themselves.
  String yours(DateTime now) => _at('brain_yours', now);

  /// The reader's study as a landscape, for the top of Today (ADR-0094).
  /// Local, because its lanterns are today's work and today is the reader's.
  String scene(DateTime now) => _atLocal('brain_scene', now);

  /// Releases the handle. After this the object is unusable.
  /// Whether a caught panic, or a write to the log file that failed, has
  /// stopped this handle (ADR-0084).
  ///
  /// True means every further call fails and the handle must be replaced —
  /// see [BrainPoisoned]. A closed handle reads as not poisoned, because it is
  /// not answering anything to be wrong about.
  bool get poisoned =>
      _handle != nullptr &&
      _lib.lookupFunction<_AskC, _AskD>('brain_poisoned')(_handle);

  /// What every call on this handle has cost since it opened or was last
  /// reset (ADR-0160): `[{call, calls, total_us, max_us}]`, costliest first.
  /// `open` is the replay. Measured in the boundary, on this phone.
  String costs() => _plain('brain_costs');

  /// Forgets what the meter measured, so the next table is of what follows.
  void resetCosts() {
    if (_handle == nullptr) return;
    _lib.lookupFunction<_FreeC, _FreeD>('brain_costs_reset')(_handle);
  }

  void close() {
    if (_handle == nullptr || borrowed) return;
    _lib.lookupFunction<_FreeC, _FreeD>('brain_free')(_handle);
    _handle = nullptr;
  }

  // ---- the plumbing ----

  String _plain(String name) => _take(
    name,
    _lib.lookupFunction<_HandleToStringC, _HandleToStringD>(name)(_handle),
  );

  String _at(String name, DateTime now) => _take(
    name,
    _lib.lookupFunction<_AtC, _AtD>(name)(
      _handle,
      now.millisecondsSinceEpoch.toDouble(),
    ),
  );

  String _withText(String name, String text) {
    final Pointer<Utf8> arg = text.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_WithTextC, _WithTextD>(name)(_handle, arg),
      );
    } finally {
      calloc.free(arg);
    }
  }

  /// A query that needs the reader's own clock *and* their offset from UTC.
  ///
  /// The offset comes from `now` rather than from a setting, so it follows
  /// somebody who travels — which is the whole reason the core refuses to hold
  /// one. Thirty- and forty-five-minute offsets are real and pass through
  /// intact.
  String _atLocal(String name, DateTime now) => _take(
    name,
    _lib.lookupFunction<_AtLocalC, _AtLocalD>(name)(
      _handle,
      now.millisecondsSinceEpoch.toDouble(),
      now.timeZoneOffset.inMinutes,
    ),
  );

  String _threeText(String name, String a, String b, String c) {
    final Pointer<Utf8> first = a.toNativeUtf8();
    final Pointer<Utf8> second = b.toNativeUtf8();
    final Pointer<Utf8> third = c.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_ThreeTextC, _ThreeTextD>(name)(
          _handle,
          first,
          second,
          third,
        ),
      );
    } finally {
      calloc.free(first);
      calloc.free(second);
      calloc.free(third);
    }
  }

  String _fourText(String name, String a, String b, String c, String d) {
    final Pointer<Utf8> first = a.toNativeUtf8();
    final Pointer<Utf8> second = b.toNativeUtf8();
    final Pointer<Utf8> third = c.toNativeUtf8();
    final Pointer<Utf8> fourth = d.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_FourTextC, _FourTextD>(name)(
          _handle,
          first,
          second,
          third,
          fourth,
        ),
      );
    } finally {
      calloc.free(first);
      calloc.free(second);
      calloc.free(third);
      calloc.free(fourth);
    }
  }

  String _twoText(String name, String a, String b) {
    final Pointer<Utf8> first = a.toNativeUtf8();
    final Pointer<Utf8> second = b.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_TwoTextC, _TwoTextD>(name)(_handle, first, second),
      );
    } finally {
      calloc.free(first);
      calloc.free(second);
    }
  }

  String _textAt(String name, String text, DateTime now) {
    final Pointer<Utf8> arg = text.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_TextAtC, _TextAtD>(name)(
          _handle,
          arg,
          now.millisecondsSinceEpoch.toDouble(),
        ),
      );
    } finally {
      calloc.free(arg);
    }
  }

  String _twoTextOp(String name, String a, String b, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> first = a.toNativeUtf8();
    final Pointer<Utf8> second = b.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_TwoTextOpC, _TwoTextOpD>(name)(
          _handle,
          opId,
          at.millisecondsSinceEpoch.toDouble(),
          first,
          second,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(first);
      calloc.free(second);
    }
  }

  String _threeTextOp(String name, String a, String b, String c, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> first = a.toNativeUtf8();
    final Pointer<Utf8> second = b.toNativeUtf8();
    final Pointer<Utf8> third = c.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_ThreeTextOpC, _ThreeTextOpD>(name)(
          _handle,
          opId,
          at.millisecondsSinceEpoch.toDouble(),
          first,
          second,
          third,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(first);
      calloc.free(second);
      calloc.free(third);
    }
  }

  String _buildOp(String name, String value, DateTime at) {
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> arg = value.toNativeUtf8();
    try {
      return _take(
        name,
        _lib.lookupFunction<_OpC, _OpD>(name)(
          _handle,
          opId,
          at.millisecondsSinceEpoch.toDouble(),
          arg,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(arg);
    }
  }

  /// Reads a returned string, frees it, and turns NULL into the core's own
  /// explanation.
  ///
  /// **The only place a `char*` from the boundary is read**, which is what makes
  /// rule 1 checkable by reading one function instead of forty.
  String _take(String call, Pointer<Utf8> result) {
    if (result == nullptr) {
      // Asked only on failure, so a healthy call costs nothing extra. A
      // poisoned handle is a different kind of null from a refused op: one is
      // "not that", the other is "not anything, ever again".
      if (poisoned) {
        final String why = _lastError();
        // Only the call that stopped the handle can carry the write's own
        // words: nothing runs on a stopped handle after it.
        if (_unwritten == null && why.contains(_unwrittenMark)) {
          _unwritten = why;
        }
        throw BrainPoisoned(call, why, unwritten: _unwritten);
      }
      throw BrainError(call, _lastError());
    }
    try {
      return result.toDartString();
    } finally {
      _lib.lookupFunction<_StringFreeC, _StringFreeD>('brain_string_free')(
        result,
      );
    }
  }

  /// The core's words for the write that stopped this handle, once one has.
  /// See [BrainPoisoned.unwritten].
  String? _unwritten;

  /// What only a failed write to the log file ends with: `Brain::persist` in
  /// `crates/ffi`, *"...open a new one, which replays what reached the
  /// file"*. A panic says something else, and so does a call that failed for
  /// another reason after taking ops, which replays "the log"; both count as
  /// the stop they are. The sentence every later call gets is no use here: it
  /// names a panic and a failed write in one breath.
  static const String _unwrittenMark = 'replays what reached the file';

  String _lastError() {
    final Pointer<Utf8> err = _lib
        .lookupFunction<_HandleToStringC, _HandleToStringD>(
          'brain_last_error',
        )(_handle);
    if (err == nullptr) return 'the core returned NULL and gave no reason';
    try {
      return err.toDartString();
    } finally {
      _lib.lookupFunction<_StringFreeC, _StringFreeD>('brain_string_free')(err);
    }
  }
}

/// Mints an op id.
///
/// **The op id is minted on the surface, before the op exists anywhere**, which
/// is what makes a duplicate push detectable: the same op sent twice carries the
/// same id, and the server can drop the second instead of double-counting a
/// review.
///
/// Lexicographically sortable by time, like the ULIDs the extension mints, so
/// two surfaces' ids interleave in the order things actually happened.
String mintOpId() => _mint.next(DateTime.now().millisecondsSinceEpoch);

final OpIdMint _mint = OpIdMint(_random);

/// Op ids that rise within a millisecond, as ULID's monotonic mode describes.
///
/// Ops sharing a millisecond fold by id (ADR-0067). With sixteen fresh random
/// characters per id, two ops made in one millisecond folded in whichever order
/// those characters fell. Within a millisecond the next id is the previous
/// one's random tail plus one, so one phone's ids keep the order they were
/// minted in. Public so `test/mint_test.dart` can drive the clock.
class OpIdMint {
  OpIdMint(this._random);

  static const String _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  final Random _random;
  int _lastMs = -1;
  final List<int> _tail = List<int>.filled(16, 0);

  /// The next id for the millisecond [nowMs].
  String next(int nowMs) {
    if (nowMs != _lastMs || !_increment()) {
      _lastMs = nowMs;
      for (int i = 0; i < _tail.length; i++) {
        _tail[i] = _random.nextInt(32);
      }
    }
    final StringBuffer out = StringBuffer();
    for (int i = 9; i >= 0; i--) {
      out.write(_alphabet[(nowMs >> (i * 5)) & 31]);
    }
    for (final int digit in _tail) {
      out.write(_alphabet[digit]);
    }
    return out.toString();
  }

  /// Adds one to the tail, carrying. False only when all eighty bits were
  /// already at their maximum, and then the tail starts fresh.
  bool _increment() {
    for (int i = _tail.length - 1; i >= 0; i--) {
      if (_tail[i] < 31) {
        _tail[i]++;
        return true;
      }
      _tail[i] = 0;
    }
    return false;
  }
}

final Random _random = Random.secure();

/// The most blocks [Brain.saveNote]'s text could possibly become.
///
/// Every block is at least one non-blank line — a paragraph of soft-wrapped
/// lines is one block, a fenced code sample of ten lines is one block — so
/// counting the non-blank lines can only over-count, which is the safe
/// direction. **This is a ceiling, not a parse.** The surface does not decide
/// what a block is and must not start: that is the core's, and a second opinion
/// about it here is exactly how the two would drift.
int _blocksAtMost(String text) =>
    text.split('\n').where((String line) => line.trim().isNotEmpty).length;

/// Pulls the committed ops out of what [Brain.review] returned, for a caller
/// that wants to know what was written.
List<Map<String, dynamic>> committedOps(String json) =>
    ((jsonDecode(json) as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
