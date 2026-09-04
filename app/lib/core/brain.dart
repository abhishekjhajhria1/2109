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
/// Threading: a handle is not thread-safe and the library does no locking. One
/// handle, used from the platform thread, which is where every call here is
/// made.
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:io' show Platform;
import 'dart:math' show Random;

import 'package:ffi/ffi.dart';

/// The schema this surface was written against.
///
/// Checked at open against `brain_schema_version()`. Two build systems that know
/// nothing about each other mean this is the only thing standing between a
/// forgotten core rebuild and a subtly wrong schedule — which is invisible for
/// weeks and then irreversible.
const int expectedSchema = 7;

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

typedef _TextAtC = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Double);
typedef _TextAtD = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, double);

typedef _OpC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Double, Pointer<Utf8>);
typedef _OpD =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, double, Pointer<Utf8>);

typedef _ReviewC =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      Double,
      Pointer<Utf8>,
      Uint8,
      Uint32,
    );
typedef _ReviewD =
    Pointer<Utf8> Function(
      Pointer<Void>,
      Pointer<Utf8>,
      double,
      Pointer<Utf8>,
      int,
      int,
    );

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

/// The core, open on a file.
class Brain {
  Brain._(this._lib, this._handle);

  final DynamicLibrary _lib;
  Pointer<Void> _handle;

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

  /// Every concept this reader has touched, with its temperature.
  ///
  /// **Empty on day one**, and empty is the honest answer — a reader who has
  /// touched nothing has no sky. It does not mean the content failed to load.
  String mapNodes(DateTime now) => _at('brain_map_nodes', now);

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
  String review({
    required String cardId,
    required int grade,
    required Duration took,
    required DateTime at,
  }) {
    assert(
      grade >= 1 && grade <= 4,
      'grade is 1..4 — the number the buttons name',
    );
    final Pointer<Utf8> opId = mintOpId().toNativeUtf8();
    final Pointer<Utf8> card = cardId.toNativeUtf8();
    try {
      return _take(
        'brain_review',
        _lib.lookupFunction<_ReviewC, _ReviewD>('brain_review')(
          _handle,
          opId,
          at.millisecondsSinceEpoch.toDouble(),
          card,
          grade,
          took.inMilliseconds,
        ),
      );
    } finally {
      calloc.free(opId);
      calloc.free(card);
    }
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
          _lib.lookupFunction<_RoutineOpC, _RoutineOpD>(
            'brain_routine_set_op',
          )(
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

  /// Releases the handle. After this the object is unusable.
  void close() {
    if (_handle == nullptr) return;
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
    if (result == nullptr) throw BrainError(call, _lastError());
    try {
      return result.toDartString();
    } finally {
      _lib.lookupFunction<_StringFreeC, _StringFreeD>('brain_string_free')(
        result,
      );
    }
  }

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
String mintOpId() {
  const String alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  final int now = DateTime.now().millisecondsSinceEpoch;
  final StringBuffer out = StringBuffer();
  for (int i = 9; i >= 0; i--) {
    out.write(alphabet[(now >> (i * 5)) & 31]);
  }
  for (int i = 0; i < 16; i++) {
    out.write(alphabet[_random.nextInt(32)]);
  }
  return out.toString();
}

final Random _random = Random.secure();

/// Pulls the committed ops out of what [Brain.review] returned, for a caller
/// that wants to know what was written.
List<Map<String, dynamic>> committedOps(String json) =>
    ((jsonDecode(json) as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
