/// A beat on the clock's own boundaries that runs only while it can be seen
/// (ADR-0200).
///
/// Today followed the minute with a `Timer.periodic` started when it was
/// first opened and never paused: it woke the app every minute behind the
/// other tabs and with the phone in a pocket, and it fired up to 59 seconds
/// after the minute had changed. `TickerMode` silences animations, never a
/// `Timer`. A beat fires on the boundary itself, stops when its screen is
/// not the one showing or the app is not in front, and on coming back fires
/// once at once - the time moved on while nobody looked - then on the next
/// boundary.
///
/// What beats is still the whole screen's setState; the plan's *only the
/// time text* is not done, because the now row's place and which rows are
/// past move with the minute too.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

class Beat with WidgetsBindingObserver {
  Beat({required this.every, required this.onBeat, DateTime Function()? now})
    : _now = now ?? DateTime.now {
    WidgetsBinding.instance.addObserver(this);
    _awake = _inFront(WidgetsBinding.instance.lifecycleState);
    _arm();
  }

  /// The boundary: a minute, a second.
  final Duration every;

  /// What moves on each beat - a setState, usually.
  final VoidCallback onBeat;

  final DateTime Function() _now;
  Timer? _timer;
  bool _seen = true;
  bool _awake = true;
  bool _gone = false;

  /// Whether the timer is set - for tests, and nothing else.
  bool get running => _timer != null;

  /// Whether the screen holding this is the one showing - from `TickerMode`,
  /// which the shell turns off for every destination but the current one.
  ///
  /// Set from `didChangeDependencies`, mid-build, so it never beats: the
  /// screen is rebuilding anyway, with the time as it is now.
  set seen(bool seen) {
    if (seen == _seen) return;
    _seen = seen;
    _changed(beat: false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool awake = _inFront(state);
    if (awake == _awake) return;
    _awake = awake;
    _changed(beat: true);
  }

  /// Still drawn with the shade pulled down (inactive); not once hidden.
  static bool _inFront(AppLifecycleState? state) =>
      state == null ||
      state == AppLifecycleState.resumed ||
      state == AppLifecycleState.inactive;

  void _changed({required bool beat}) {
    if (_seen && _awake) {
      if (_timer != null) return;
      // Back in front: whatever the time is now, show it.
      if (beat) onBeat();
      _arm();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _arm() {
    if (_gone || !_seen || !_awake) return;
    final int step = every.inMicroseconds;
    final int into = _now().microsecondsSinceEpoch % step;
    _timer = Timer(Duration(microseconds: step - into), () {
      _timer = null;
      if (_gone) return;
      onBeat();
      _arm();
    });
  }

  void dispose() {
    _gone = true;
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }
}
