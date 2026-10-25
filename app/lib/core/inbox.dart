/// Taps made outside the app, recorded on the next open (ADR-0123).
///
/// *Done* and *Later* on a reminder - and, later, a tick on the widget - happen
/// while the core may not be running. Android keeps each tap as one line
/// (`Inbox.kt`); this reads them, turns each into the op it is through the
/// core, and only then has them cleared. A tap the core no longer has a task
/// for (done on another device, dropped since) is let go, not forced.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import 'answers.dart';
import 'brain.dart';

/// One tap, as it was kept.
class InboxTap {
  const InboxTap({
    required this.kind,
    required this.task,
    required this.at,
    this.later,
  });

  /// `task_done` or `task_later`.
  final String kind;
  final String task;

  /// When it was tapped - the op carries this, not the moment it was read.
  final DateTime at;

  /// For *Later*: the core's time it moves to.
  final DateTime? later;

  static InboxTap? parse(String line) {
    try {
      final Object? m = jsonDecode(line);
      if (m is! Map) return null;
      final String? kind = m['kind'] as String?;
      final String? task = m['task'] as String?;
      final int? at = (m['at_ms'] as num?)?.toInt();
      if (kind == null || task == null || at == null) return null;
      final int later = (m['later_ms'] as num?)?.toInt() ?? 0;
      return InboxTap(
        kind: kind,
        task: task,
        at: DateTime.fromMillisecondsSinceEpoch(at),
        later: later > 0 ? DateTime.fromMillisecondsSinceEpoch(later) : null,
      );
    } on Object {
      return null;
    }
  }
}

/// The phone's inbox, as this app talks to it.
class Inbox {
  Inbox({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('constellation/inbox');

  final MethodChannel _channel;

  /// Every tap waiting, oldest first. Empty on a phone with no inbox.
  Future<List<String>> read() async {
    try {
      return (await _channel.invokeMethod<List<Object?>>('read') ??
              const <Object?>[])
          .whereType<String>()
          .toList();
    } on Object {
      return const <String>[];
    }
  }

  /// Drops the first [count], once they are in the log.
  Future<void> clear(int count) async {
    if (count <= 0) return;
    try {
      await _channel.invokeMethod<void>('clear', count);
    } on Object {
      // Kept for next time: replaying a tap the core has already taken
      // writes nothing.
    }
  }
}

/// Records [lines] through [brain], given the open tasks. Returns how many
/// were read, whether or not each became an op.
int record(Brain brain, List<String> lines, List<TaskRow> open) {
  for (final String line in lines) {
    final InboxTap? tap = InboxTap.parse(line);
    if (tap == null) continue;
    final TaskRow? row = open
        .where((TaskRow t) => t.task == tap.task)
        .firstOrNull;
    // Done elsewhere, or dropped since: nothing to answer.
    if (row == null) continue;
    switch (tap.kind) {
      case 'task_done':
        brain.markTask(row.task, true, tap.at);
      case 'task_later':
        final DateTime? later = tap.later;
        if (later == null) continue;
        brain.setTask(
          task: row.task,
          title: row.title,
          due: row.due,
          planned: later,
          minutes: row.minutes,
          concept: row.concept,
          note: row.note,
          line: row.line,
          at: tap.at,
        );
    }
  }
  return lines.length;
}
