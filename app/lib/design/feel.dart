import 'dart:async';

import 'package:flutter/services.dart';

/// Haptics: six moments, each one Android's own kind (ADR-0197), and a
/// switch that silences all six. Nothing else in the app calls
/// `HapticFeedback` (`test/haptics_test.dart` fails the build if it does).
///
/// Three rules, and the third is the one that gets broken.
///
/// 1. **On the state change, never on touch-down.** The buzz confirms that
///    something happened, not that the glass was touched.
/// 2. **Never on scroll, on a tap that only opens, or on arrival.** A list
///    is not an event, and a feature arriving is the system's decision:
///    buzzing a pocket to announce it is the app taking credit for
///    something the reader did not do. A hold is felt when it lands (a
///    `step`), as Android's own long press is, because a hold has no other
///    sign that it was long enough.
/// 3. **Never for something the person did not cause.**
///
/// The phone's own touch-feedback setting still wins: every one of these
/// ends in `View.performHapticFeedback`, which obeys it.
abstract final class Feel {
  /// Whether the reader allows vibration: Settings, Look and voice,
  /// *Vibration*. A preference of this phone, not an op; `SettingsHost`
  /// copies it in. On until the reader turns it off.
  static bool on = true;

  /// The two kinds Flutter has no name for, played by `Feel.kt`.
  static const MethodChannel _channel = MethodChannel('constellation/feel');

  /// A tick, a keep, a commit: the moment the log grew. Android's
  /// `CONFIRM`.
  static void done() {
    if (on) unawaited(HapticFeedback.successNotification());
  }

  /// The core refused a write. Android's `REJECT` - only for a refusal,
  /// never for a warning.
  static void refused() {
    if (on) unawaited(HapticFeedback.errorNotification());
  }

  /// A switch turned [to] on or off. `TOGGLE_ON`/`TOGGLE_OFF` on Android 14
  /// and later, the clock tick on 13.
  static void toggle(bool to) {
    if (on) unawaited(_play(to ? 'toggle_on' : 'toggle_off'));
  }

  /// One step: a drag lifting or dropping, Day or Week, a setup, a choice
  /// in a picker. `SEGMENT_TICK` on Android 14 and later, the clock tick on
  /// 13.
  static void step() {
    if (on) unawaited(_play('step'));
  }

  /// A card was graded.
  static void graded() {
    if (on) unawaited(HapticFeedback.selectionClick());
  }

  /// A review, or the whole day, is finished: the one stronger note in the
  /// app, and it is earned.
  static void finished() {
    if (on) unawaited(HapticFeedback.mediumImpact());
  }

  /// Plays [kind] through `Feel.kt`; where nothing answers (a test, an
  /// iPhone today), the selection click.
  static Future<void> _play(String kind) async {
    try {
      if (await _channel.invokeMethod<bool>('play', kind) ?? false) return;
    } on MissingPluginException {
      // No Android handler here.
    } on PlatformException {
      // The handler failed; the click below still says something happened.
    }
    await HapticFeedback.selectionClick();
  }
}
