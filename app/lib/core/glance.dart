/// What a widget on the home screen is allowed to say.
///
/// A widget is the smallest surface this product has and the only one a person
/// sees **without deciding to**. That makes it the one place where the
/// anti-addiction rule is not a preference but a constraint: a home screen is
/// looked at forty times a day, and anything on it that grows, counts down, or
/// can be fallen behind on is a thing forty chances a day to feel bad about.
///
/// So the payload below is short, and what is missing from it is the design:
///
/// | Not sent | Because |
/// |---|---|
/// | Any streak or run of days | The whole product refuses these (ADR-0035) |
/// | A countdown to an exam | A number that only ever gets worse |
/// | A percentage, a score, a rank | A claim about a person, on a lock screen |
/// | Anything about anybody else | There is nobody else on this surface |
/// | The name of what is due | A lock screen is read over shoulders |
///
/// What *is* sent is the sentence the core already wrote for today, and the
/// size of the work — which are the two things on the app's own first screen,
/// said the same way. A widget that spoke differently from the app would be a
/// second vocabulary for one product.
///
/// ## Nothing here decides anything
///
/// Every value is copied from [CoreView]. If you find yourself computing
/// something in this file, it belongs in the Rust core — the widget is a
/// surface like any other (ADR-0002).
library;

import 'package:flutter/services.dart';

import 'answers.dart';
import 'view.dart';

/// The home screen, the lock screen, and the Today view.
class Glance {
  const Glance._();

  static const MethodChannel _channel = MethodChannel('constellation/glance');

  /// The last payload sent, so an unchanged one is never sent twice.
  ///
  /// **Not an optimisation.** WidgetKit gives an app a budget of reloads per
  /// day and quietly stops honouring them past it; an app that asked for a
  /// reload after every core reread would spend that budget in an afternoon
  /// and then show a stale widget for the rest of the day, with nothing
  /// failing anywhere.
  static String? _last;

  /// Hands the home screen what it may show. Safe to call on anything.
  static Future<void> show(CoreView view) async {
    final TodayView today = view.today;

    final Map<String, Object?> glance = <String, Object?>{
      'headline': today.headline,
      'due': today.dueCards,
      'minutes': today.dueMinutes,
      'waiting': today.inboxCount,
      // When this was true. The widget draws nothing rather than yesterday's
      // numbers when it has gone stale — a wrong number on a lock screen is
      // worse than no number, because nobody re-checks a widget.
      'at': DateTime.now().millisecondsSinceEpoch,
    };

    // Compared without the timestamp, which changes every time by definition.
    final String shape =
        '${glance['headline']}|${glance['due']}|'
        '${glance['minutes']}|${glance['waiting']}';
    if (shape == _last) return;
    _last = shape;

    try {
      await _channel.invokeMethod<void>('show', glance);
    } on MissingPluginException {
      // A desktop, a test, or a platform with no widgets. An app nobody has
      // put on their home screen still runs.
    } on PlatformException {
      // A widget that could not be refreshed is not worth a screen.
    }
  }

  /// Forgets what was last sent, so the next [show] is sent whatever it says.
  ///
  /// For a test, and for the one case where the platform lost the payload
  /// underneath us — an app group that was not yet provisioned on first run.
  static void forget() => _last = null;
}
