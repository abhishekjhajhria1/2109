/// Launches that did not survive, and when to start safely (ADR-0084).
///
/// On 21 Sep 2026 the first real-phone run with screenshot catching on died a
/// second after launch, every launch. The grant that started the watcher is an
/// op, and the app restarts every granted watcher on each reread — so each
/// launch started the thing that had killed the last one. **The append-only log
/// turned one crash into a brick.** The bug was fixed; the shape is still there
/// for anything a grant starts.
///
/// This is the guard, and it is deliberately dumb: a number in a file beside
/// the log.
///
/// - [begin] at the very start of a launch adds one.
/// - [survived] puts it back to zero — ten seconds after the first frame, or
///   the moment the app is put down, whichever comes first. A launch that got
///   that far was not the crash this is guarding against, and a reader who
///   swipes the app away passes through *paused* on the way out.
/// - Two launches in a row that never got there, and the next one **starts
///   safe**: nothing a grant would start is started.
///
/// ## What starting safe is not
///
/// It writes **no op**. It does not withdraw a consent the reader gave; it
/// declines to act on it for this one launch, which is a decision about this
/// process, not about the person. One tap on Today turns everything back on.
library;

import 'dart:convert';
import 'dart:io';

class Launches {
  Launches(this.file);

  /// `launch.json`, beside `ops.jsonl` and never in it — this is a fact about
  /// the app's process, and the log is facts about the reader.
  final File file;

  /// Two early deaths, not one. A single one is as likely to be the OS
  /// reclaiming memory at a bad moment as a bug, and starting safe after it
  /// would teach readers the banner means nothing.
  static const int safeAfter = 2;

  /// How long a launch must stay up to count as having survived.
  static const Duration survivalTime = Duration(seconds: 10);

  /// Records that a launch has begun, and answers whether it should start safe.
  ///
  /// Never throws: a guard that could crash the launch it guards would be the
  /// worst line in the app. An unreadable or unwritable file reads as zero, so
  /// the failure mode of the guard is the app as it was before the guard.
  bool begin() {
    final int before = _read();
    _write(before + 1);
    return before >= safeAfter;
  }

  /// This launch lived long enough; forget the earlier deaths.
  void survived() => _write(0);

  int _read() {
    try {
      if (!file.existsSync()) return 0;
      final Object? decoded = jsonDecode(file.readAsStringSync());
      if (decoded is Map) return (decoded['pending'] as num?)?.toInt() ?? 0;
    } on Object {
      // A torn or foreign file is not evidence of anything.
    }
    return 0;
  }

  void _write(int pending) {
    try {
      file.writeAsStringSync(
        jsonEncode(<String, int>{'pending': pending}),
        flush: true,
      );
    } on Object {
      // See [begin]: never the reason a launch fails.
    }
  }
}
