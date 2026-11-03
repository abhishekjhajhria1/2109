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

  /// Sets these, replacing whatever was set before. Safe to call on every
  /// reread: nothing is sent when nothing changed.
  Future<void> set(List<Nudge> nudges) async {
    final String key = <String>[
      for (final Nudge n in nudges)
        '${n.kind}|${n.at.millisecondsSinceEpoch}|${n.title}|${n.said}|'
            '${n.task}|${n.exact}|${n.later?.millisecondsSinceEpoch}|'
            '${n.course}|${n.minutes}',
    ].join('\n');
    if (key == _last) return;
    _last = key;
    try {
      await _channel.invokeMethod<void>('set', <Object?>[
        for (final Nudge n in nudges)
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
