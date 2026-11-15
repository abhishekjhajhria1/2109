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
/// | Cards due by name, or anything kept | A lock screen is read over shoulders |
///
/// What *is* sent is the sentence the core already wrote for today, and the
/// size of the work — which are the two things on the app's own first screen,
/// said the same way. **Since M21, also the next thing to press** - a task, a
/// topic, a practice, by the title Today's own Next card shows and the
/// calendar widget already draws (ADR-0146) - and a task's id, so the widget
/// can tick it: the tap waits in the inbox until the core records it
/// (ADR-0123). A widget that spoke differently from the app would be a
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

  /// Asks the launcher to put the Today widget on the home screen (M21): its
  /// own dialog asks, and places it on a yes. False where it cannot be asked.
  static Future<bool> pin() async {
    try {
      return await _channel.invokeMethod<bool>('pin') ?? false;
    } on Object {
      return false;
    }
  }

  /// Whether a Today widget is on the home screen already.
  static Future<bool> placed() async {
    try {
      return await _channel.invokeMethod<bool>('placed') ?? false;
    } on Object {
      return false;
    }
  }

  /// Hands the home screen what it may show. Safe to call on anything.
  static Future<void> show(CoreView view) async {
    final TodayView today = view.today;

    final DateTime now = DateTime.now();
    // The first block still ahead or on with something to press - the same
    // block Today's Now and Next cards lead with.
    DayBlock? next;
    for (final DayBlock block in view.day.blocks) {
      final DateTime ends =
          block.ends ?? block.starts.add(Duration(minutes: block.minutes));
      if (ends.isAfter(now) && block.acts) {
        next = block;
        break;
      }
    }
    final Map<String, Object?> glance = <String, Object?>{
      'headline': today.headline,
      'due': today.dueCards,
      'minutes': today.dueMinutes,
      'waiting': today.inboxCount,
      'next_title': next?.title ?? '',
      'next_at': next?.starts.millisecondsSinceEpoch ?? 0,
      'next_task': next?.kind == 'task' ? (next?.task ?? '') : '',
      // When this was true. The widget draws nothing rather than yesterday's
      // numbers when it has gone stale — a wrong number on a lock screen is
      // worse than no number, because nobody re-checks a widget.
      'at': DateTime.now().millisecondsSinceEpoch,
    };

    // Compared without the timestamp, which changes every time by definition.
    final String shape =
        '${glance['headline']}|${glance['due']}|'
        '${glance['minutes']}|${glance['waiting']}|'
        '${glance['next_title']}|${glance['next_at']}|${glance['next_task']}';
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

  /// The last calendar copy handed over, so an unchanged one is not sent.
  static String? _lastCalendar;

  /// Hands the calendar widget the core's answer (ADR-0146), whole. Only
  /// when it changed; the widget itself drops rows whose time has passed.
  static Future<void> calendar(CoreView view) async {
    final String json = view.calendar;
    if (json.isEmpty || json == _lastCalendar) return;
    _lastCalendar = json;
    try {
      await _channel.invokeMethod<void>('calendar', <String, Object?>{
        'json': json,
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    } on MissingPluginException {
      // No widgets here.
    } on PlatformException {
      // A widget that could not be refreshed is not worth a screen.
    }
  }

  /// The last sky handed over, as the ids and temperatures it was drawn from.
  static String? _lastSky;

  /// Hands the *Sky* widget a picture of the reader's own sky (ADR-0078) -
  /// their landscape since ADR-0095, painted by `paintScenePng`.
  ///
  /// **A picture, not a payload.** A widget cannot run Flutter, and drawing the
  /// sky natively on two platforms would be two more copies of a drawing that
  /// already exists; so the app paints it with the same painter Today uses
  /// (`paintSkyPng` in `design/sky.dart`) and hands over two PNGs, one per
  /// theme, because the home screen changes theme while the app is not running.
  ///
  /// Three things keep this cheap, and each matters:
  ///
  /// - **Only when the sky changed** — the same ids at the same temperatures
  ///   draw the same picture, so an unchanged one is never painted twice.
  /// - **Only when a Sky widget is placed.** Most readers never place one, and
  ///   painting two images for nobody is the kind of work a phone should not
  ///   do on the reader's behalf.
  /// - **After everything else**, unawaited by its caller: a widget is never a
  ///   reason for the screen in front of the reader to wait.
  ///
  /// What the picture may claim is the map's claim and no more: no numbers, no
  /// names, nothing that counts down (the table at the top of this file).
  ///
  /// **The painting is the caller's** ([paint]), because this file is on the
  /// core's side of the app and draws nothing: it decides *whether* a sky is
  /// worth sending, and the design layer decides what it looks like. `main.dart`
  /// joins the two.
  static Future<void> sky(
    CoreView view,
    Future<({Uint8List light, Uint8List dark})?> Function() paint,
  ) async {
    // Recall to one decimal: it decays with the clock, so to the last digit it
    // changes on every reread, and a star's size only moves visibly in tenths.
    // Since ADR-0095 the picture is the landscape once there is one: its
    // mountains and its moon change it as well as its trees.
    final String shape = <String>[
      for (final MapNode n in view.sky)
        '${n.id}:${n.heat.name}:${n.recall.toStringAsFixed(1)}',
      for (final ScenePeak p in view.scene.peaks)
        '${p.exam}:${p.recall.toStringAsFixed(1)}',
      'moon:${view.today.recall?.toStringAsFixed(2)}',
    ].join(',');
    if (shape == _lastSky) return;

    try {
      final bool wanted =
          await _channel.invokeMethod<bool>('wantsSky') ?? false;
      if (!wanted) return;

      final ({Uint8List light, Uint8List dark})? pictures = await paint();
      if (pictures == null) return;

      await _channel.invokeMethod<void>('sky', <String, Object?>{
        'light': pictures.light,
        'dark': pictures.dark,
        'at': DateTime.now().millisecondsSinceEpoch,
      });
      _lastSky = shape;
    } on MissingPluginException {
      // No host with widgets: nothing to draw for.
    } on PlatformException {
      // The next change of sky will try again.
    }
  }

  /// Forgets what was last sent, so the next [show] is sent whatever it says.
  ///
  /// For a test, and for the one case where the platform lost the payload
  /// underneath us — an app group that was not yet provisioned on first run.
  static void forget() {
    _last = null;
    _lastSky = null;
  }
}
