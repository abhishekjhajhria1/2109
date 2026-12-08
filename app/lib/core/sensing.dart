/// How often the phone's own sources are asked again (ADR-0200).
///
/// Coming back to the app asked the phone everything again - Health Connect,
/// Usage access, the calendar, the Sleep API - and asked it twice, because
/// the connectors' refresh awaited a second pass that started beside the
/// first. A reader who glances at a message and comes back does that many
/// times an hour. Here each source is asked as often as it can change in a
/// way the reader would notice, and every pass is shared.
library;

/// When each source was last asked, and whether it is due again.
class Freshness {
  final Map<String, DateTime> _at = <String, DateTime>{};

  /// Whether [source] should be asked at [now]: never asked since the last
  /// [forget], or asked [every] or longer ago.
  bool due(String source, Duration every, DateTime now) {
    final DateTime? at = _at[source];
    return at == null || !now.isBefore(at.add(every));
  }

  /// [source] answered at [now].
  void asked(String source, DateTime now) => _at[source] = now;

  /// Every source is due: the reader asked for this, or a grant changed.
  void forget() => _at.clear();
}

/// One pass at a time, shared by everyone who asks while it runs.
///
/// A pass asked for [fresh] - by a screen that just changed a grant, say -
/// while a quick one is running is not lost: one fresh pass follows, however
/// many asked, and every caller's future completes after it.
class OnePass {
  OnePass(this._run);

  final Future<void> Function({required bool fresh}) _run;
  Future<void>? _running;
  bool _freshAfter = false;

  /// Whether a pass is running now.
  bool get running => _running != null;

  /// Runs a pass, or joins the one running.
  Future<void> call({required bool fresh}) {
    final Future<void>? running = _running;
    if (running != null) {
      if (fresh) _freshAfter = true;
      return running;
    }
    return _running = _loop(fresh);
  }

  Future<void> _loop(bool fresh) async {
    try {
      bool asked = fresh;
      do {
        _freshAfter = false;
        await _run(fresh: asked);
        asked = true;
      } while (_freshAfter);
    } finally {
      _running = null;
    }
  }
}
