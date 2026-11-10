/// The one practice session running now, if any (ADR-0153).
///
/// **Not in the log.** A session is recorded once, whole, when the reader
/// stops it - `Practised` with its minutes. Until then it is a start time in
/// a small file beside `ops.jsonl` (`practice-clock.json`), so a timer
/// survives the app being swept away and the phone restarting, and leaves no
/// trace in the reader's history if they cancel it. The same test as
/// `settings.json` (`shell/prefs.dart`): a way of working, not a fact.
///
/// One at a time, because one person practises one thing at a time; starting
/// another stops nothing - the reader is asked to stop the first.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// The shade's copy of the running clock (ADR-0159, `PracticeTimer.kt`).
const MethodChannel _shade = MethodChannel('constellation/practice');

/// A session under way: which skill, and since when.
@immutable
class Running {
  const Running({required this.skill, required this.name, required this.since});

  final String skill;

  /// The skill's name as it was when started, for a line drawn before the
  /// core's reading has arrived.
  final String name;
  final DateTime since;

  /// Whole minutes so far, at least one once started.
  int minutesAt(DateTime now) =>
      (now.difference(since).inSeconds / 60).ceil().clamp(1, 960);

  Map<String, Object?> toJson() => <String, Object?>{
    'skill': skill,
    'name': name,
    'since_ms': since.millisecondsSinceEpoch,
  };

  static Running? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final Object? skill = json['skill'];
    final Object? since = json['since_ms'];
    if (skill is! String || since is! num) return null;
    return Running(
      skill: skill,
      name: (json['name'] as String?) ?? '',
      since: DateTime.fromMillisecondsSinceEpoch(since.toInt()),
    );
  }
}

/// Where the running session lives. One per process.
class PracticeClock {
  PracticeClock._();

  /// The session running now, or null. Screens listen to this.
  static final ValueNotifier<Running?> running = ValueNotifier<Running?>(null);

  /// Whether to keep the session in a file. Off in tests, which have no
  /// documents directory.
  static bool keep = true;

  static bool _loaded = false;

  /// Reads a session left running by an earlier launch. Safe to call again.
  static Future<void> load() async {
    if (_loaded || !keep) return;
    _loaded = true;
    try {
      final File file = await _file();
      if (!file.existsSync()) return;
      final Running? held = Running.fromJson(
        jsonDecode(file.readAsStringSync()),
      );
      // A session left for more than sixteen hours was forgotten, not
      // practised; the reader logs what they actually did instead.
      if (held != null &&
          DateTime.now().difference(held.since) < const Duration(hours: 16)) {
        running.value ??= held;
        unawaited(_tellShade());
      }
    } on Object {
      // A clock that cannot be read is a clock that is not running.
    }
  }

  /// Starts a session for [skill], unless one is already running.
  static bool start(String skill, String name, {DateTime? at}) {
    if (running.value != null) return false;
    running.value = Running(
      skill: skill,
      name: name,
      since: at ?? DateTime.now(),
    );
    unawaited(_save());
    unawaited(_tellShade());
    return true;
  }

  /// When the session last ended here began: what tells a *Stop* tapped in
  /// the shade that the app already ended that very session (ADR-0162).
  static DateTime? _ended;

  /// Whether the session that began at [since] was already ended in the app,
  /// in this launch.
  static bool endedHere(DateTime since) =>
      _ended?.millisecondsSinceEpoch == since.millisecondsSinceEpoch;

  /// Ends the session without recording anything, and answers what it was.
  static Running? clear() {
    final Running? was = running.value;
    if (was != null) _ended = was.since;
    running.value = null;
    unawaited(_save());
    unawaited(_tellShade());
    return was;
  }

  /// Draws the running clock in the notification shade, or takes it away
  /// (ADR-0159): the phone's own chronometer counts, so practice is timed
  /// with the app closed. Silent where there is no shade - a test, iOS.
  static Future<void> _tellShade() async {
    if (!keep) return;
    final Running? now = running.value;
    try {
      if (now == null) {
        await _shade.invokeMethod<void>('hide');
      } else {
        await _shade.invokeMethod<void>('show', <String, Object?>{
          // Which skill, so *Stop* in the shade can say what was practised
          // (ADR-0162).
          'skill': now.skill,
          'name': now.name,
          'since_ms': now.since.millisecondsSinceEpoch,
        });
      }
    } on Object {
      // No shade here; the clock still runs in the app.
    }
  }

  static Future<void> _save() async {
    if (!keep) return;
    try {
      final File file = await _file();
      final Running? now = running.value;
      if (now == null) {
        if (file.existsSync()) file.deleteSync();
      } else {
        file.writeAsStringSync(jsonEncode(now.toJson()), flush: true);
      }
    } on Object {
      // Kept in memory either way; only a restart would lose it.
    }
  }

  static Future<File> _file() async {
    final Directory dir = await getApplicationSupportDirectory();
    return File('${dir.path}/practice-clock.json');
  }

  /// For tests: forget everything.
  @visibleForTesting
  static void reset() {
    running.value = null;
    _ended = null;
    _loaded = false;
  }
}
