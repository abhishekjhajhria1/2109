/// Answers read once (ADR-0162).
///
/// **A write changes a few of the core's answers and leaves the rest word
/// for word the same** - ticking a task does not change the notes, the
/// library or the map. After every write the app asks for every answer
/// again, and turning an answer's JSON into objects cost about as much as
/// the core took to give it. So an answer that came back identical is not
/// read again: the objects from last time *are* that answer.
///
/// **It cannot go stale.** The key is the whole text of the answer, not a
/// guess at which write touches which answer. A different answer is a
/// different text and is read afresh; nothing has to remember to clear
/// anything. Comparing two strings is one walk over memory, where parsing
/// one builds thousands of objects.
///
/// What it costs: the last text of each answer stays in memory beside what
/// it read as - on a heavy year of use, a few megabytes.
///
/// The answers it hands back are shared between one snapshot and the next,
/// so they must never be changed in place; they are immutable by
/// convention everywhere in `answers.dart`.
library;

/// Holds, per call, the last answer's text and what it read as.
class ReadOnce {
  final Map<String, (String, Object?)> _held = <String, (String, Object?)>{};

  /// How many answers were handed back without being read again.
  int reused = 0;

  /// How many were read, because they were new or had changed.
  int parsed = 0;

  /// [json] read by [parse] - or what it read as last time, when [call]'s
  /// answer is exactly the text it was then.
  T read<T>(String call, String json, T Function(String) parse) {
    final (String, Object?)? had = _held[call];
    if (had != null && had.$1 == json) {
      reused += 1;
      return had.$2 as T;
    }
    final T value = parse(json);
    _held[call] = (json, value);
    parsed += 1;
    return value;
  }
}
