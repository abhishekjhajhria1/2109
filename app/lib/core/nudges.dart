/// The day's nudges, handed to the phone to set (ADR-0103).
///
/// **When and what is the core's.** `brain_day` answers the instants the
/// reader asked to hear from the app today — the start of their routine's
/// study, and every time they chose for a task — already worded, and never in
/// quiet hours. This only passes the list to Android, which replaces every
/// alarm it set last time with these.
library;

import 'package:flutter/services.dart';

import 'answers.dart';

/// The phone's alarms, as this app talks to them.
class Nudges {
  Nudges({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('constellation/nudges');

  final MethodChannel _channel;

  /// What was last handed over, so an unchanged plan is not set again on
  /// every reread.
  String _last = '';

  /// The core's list as last handed over, so a test reminder can be set
  /// beside it, and the core's list set again without it once it has rung.
  List<Nudge> _list = const <Nudge>[];

  /// A test reminder the reader asked for, until its minute has passed.
  Nudge? _test;

  /// Whether the core's list has been handed over in this run. Android
  /// replaces every alarm with each list it is given, so a test set before
  /// the core's list - on a safe start, which sets none - would take the
  /// reader's own reminders away with it.
  bool _given = false;

  /// Sets these, replacing whatever was set before. Safe to call on every
  /// reread: nothing is sent when nothing changed.
  Future<void> set(List<Nudge> nudges) async {
    _list = nudges;
    _given = true;
    final Nudge? test = _test;
    if (test != null && !test.at.isAfter(DateTime.now())) _test = null;
    final List<Nudge> all = <Nudge>[...nudges, ?_test];
    final String key = <String>[
      for (final Nudge n in all)
        '${n.kind}|${n.at.millisecondsSinceEpoch}|${n.title}|${n.said}|'
            '${n.task}|${n.exact}|${n.later?.millisecondsSinceEpoch}|'
            '${n.course}|${n.minutes}',
    ].join('\n');
    if (key == _last) return;
    _last = key;
    try {
      await _channel.invokeMethod<void>('set', <Object?>[
        for (final Nudge n in all)
          <String, Object?>{
            'kind': n.kind,
            'at_ms': n.at.millisecondsSinceEpoch,
            'title': n.title,
            'said': n.said,
            'task': n.task,
            'exact': n.exact,
            'later_ms': n.later?.millisecondsSinceEpoch,
            'course': n.course,
            'minutes': n.minutes,
          },
      ]);
    } on Object {
      // A phone with no channel — a test, or a platform without alarms. The
      // plan still draws; it simply cannot speak.
      _last = '';
    }
  }

  /// Whether a reminder may ring at its exact minute (ADR-0122).
  Future<bool> exactAllowed() async {
    try {
      return await _channel.invokeMethod<bool>('exactAllowed') ?? false;
    } on Object {
      return false;
    }
  }

  /// Opens Android's *Alarms & reminders* switch for this app. The answer
  /// arrives as the app resuming, and the phone sets the list again itself.
  Future<void> askExact() async {
    try {
      await _channel.invokeMethod<void>('askExact');
    } on Object {
      // No such screen: reminders keep their window.
    }
  }

  /// The nudges that fired and were opened, or were left long enough that
  /// they will not be - each handed over once (ADR-0138).
  Future<List<HeardNudge>> heard() async {
    try {
      final List<Object?> raw =
          await _channel.invokeMethod<List<Object?>>('heard') ?? <Object?>[];
      return <HeardNudge>[
        for (final Object? row in raw)
          if (row is Map)
            HeardNudge(
              kind: (row['kind'] as String?) ?? 'task',
              sent: DateTime.fromMillisecondsSinceEpoch(
                (row['sent_ms'] as num?)?.toInt() ?? 0,
              ),
              opened: row['opened'] == true,
            ),
      ];
    } on Object {
      return const <HeardNudge>[];
    }
  }

  /// Sets a test reminder for a minute after [now] (plan gap f), through
  /// the same alarm, channel and notification as a reminder the reader set,
  /// so it proves whether this phone rings one. It rides beside the core's
  /// list until its minute passes; it is never an op and never counted as a
  /// heard nudge. Says when it was set for, or null - nothing set - while
  /// the core's own list has not been handed over in this run.
  Future<DateTime?> ringTest(DateTime now) async {
    if (!_given) return null;
    final DateTime at = now.add(const Duration(minutes: 1));
    _test = Nudge(
      kind: 'test',
      at: at,
      title: 'A test reminder from Saekhi',
      said: 'If you can read this, reminders ring on this phone.',
      exact: true,
    );
    await set(_list);
    return at;
  }

  /// When the last test reminder was posted on this phone, or null when none
  /// has been - or there is no phone to ask.
  Future<DateTime?> testRang() async {
    try {
      final int ms = await _channel.invokeMethod<int>('rang') ?? 0;
      return ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
    } on Object {
      return null;
    }
  }

  /// Asks for the notification permission, at the moment the reader chose a
  /// time to be reminded — never at launch. True when it is already given.
  Future<bool> ask() async {
    try {
      return await _channel.invokeMethod<bool>('ask') ?? false;
    } on Object {
      return false;
    }
  }
}

/// A nudge that has been and gone.
class HeardNudge {
  const HeardNudge({
    required this.kind,
    required this.sent,
    required this.opened,
  });

  final String kind;
  final DateTime sent;
  final bool opened;
}
