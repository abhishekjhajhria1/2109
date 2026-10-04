import 'package:flutter/services.dart';

/// Haptics. Three rules, and the third is the one that gets broken.
///
/// 1. **On the state change, never on touch-down.** The buzz confirms that
///    something happened, not that the glass was touched.
/// 2. **Never on scroll.** A list is not an event.
/// 3. **Never for something the person did not cause.**
///
/// Rule three is why [arrived] exists and does nothing. A feature arriving is
/// the system's decision, and buzzing a pocket to announce it is the app taking
/// credit for a thing the reader did not do. The empty method is deliberate: the
/// next person to wonder whether an arrival should buzz finds the answer here
/// rather than finding silence and assuming it was forgotten.
abstract final class Feel {
  /// A grade was picked.
  static void graded() => HapticFeedback.selectionClick();

  /// A star was tapped.
  static void star() => HapticFeedback.selectionClick();

  /// A capture committed — the moment the log grew.
  static void captured() => HapticFeedback.lightImpact();

  /// Something the reader meant to do is done (ADR-0103). The same light
  /// click as a grade: a small thing settled, not a celebration.
  static void done() => HapticFeedback.selectionClick();

  /// Voice recording started or stopped.
  static void voice() => HapticFeedback.lightImpact();

  /// The queue is finished. The one heavier note in the app, and it is earned.
  static void queueDone() => HapticFeedback.mediumImpact();

  /// A feature arrived.
  ///
  /// **Empty on purpose.** See rule three above.
  static void arrived() {}
}
