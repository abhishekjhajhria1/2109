/// **How smooth this phone is** (ADR-0191, beside ADR-0160's core meter):
/// frames that missed the display's budget, and how long the last tap took
/// to reach the screen.
///
/// The redo slice is judged on a phone no test here can run, so the phone
/// measures itself and *Speed on this phone* shows it; a reader who wants to
/// tell us shares a screenshot. Nothing is kept past the app's life and
/// nothing is sent.
///
/// - **Frames over budget** come from the engine's own timings
///   (`addTimingsCallback`): a frame whose build or raster phase took longer
///   than one refresh of this display - 8.3 ms at 120 Hz, 16.7 ms at 60 Hz -
///   was late, because the two phases run side by side and either one alone
///   decides whether the frame met its vsync.
/// - **The last tap** is measured from the finger lifting to the end of the
///   first frame built after it, on one stopwatch, so no two clocks are
///   compared. It includes whatever the tap itself ran. A frame is asked for
///   so a tap that changes nothing still ends.
library;

import 'dart:ui' show FlutterView, FrameTiming, PlatformDispatcher;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';

/// The one meter, started once in `main`.
class FrameMeter {
  FrameMeter._();

  static final FrameMeter instance = FrameMeter._();

  bool _started = false;

  /// Frames reported since start.
  int frames = 0;

  /// Of those, the ones that missed the budget.
  int late = 0;

  /// The slowest frame's longer phase, in microseconds.
  int worstUs = 0;

  /// The last tap, finger up to the end of the next frame, in microseconds;
  /// zero before the first tap.
  int lastTapUs = 0;

  /// The slowest tap so far, in microseconds.
  int worstTapUs = 0;

  final Stopwatch _tap = Stopwatch();
  bool _waiting = false;

  /// One refresh of the display, in microseconds.
  int get budgetUs {
    final Iterable<FlutterView> views = PlatformDispatcher.instance.views;
    double hz = 60;
    if (views.isNotEmpty) {
      final double rate = views.first.display.refreshRate;
      if (rate.isFinite && rate >= 30) hz = rate;
    }
    return (1e6 / hz).round();
  }

  /// Starts counting. Calling it twice does nothing.
  void start() {
    if (_started) return;
    _started = true;
    SchedulerBinding.instance.addTimingsCallback(_timings);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
  }

  void _timings(List<FrameTiming> timings) {
    final int budget = budgetUs;
    for (final FrameTiming t in timings) {
      final int build = t.buildDuration.inMicroseconds;
      final int raster = t.rasterDuration.inMicroseconds;
      final int longer = build > raster ? build : raster;
      frames++;
      if (longer > budget) late++;
      if (longer > worstUs) worstUs = longer;
    }
  }

  void _pointer(PointerEvent event) {
    if (event is! PointerUpEvent || _waiting) return;
    _waiting = true;
    _tap
      ..reset()
      ..start();
    final SchedulerBinding binding = SchedulerBinding.instance;
    binding.addPostFrameCallback((Duration _) {
      _tap.stop();
      _waiting = false;
      lastTapUs = _tap.elapsedMicroseconds;
      if (lastTapUs > worstTapUs) worstTapUs = lastTapUs;
    });
    binding.ensureVisualUpdate();
  }
}
