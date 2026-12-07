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
import 'practice_clock.dart';

/// One tap, as it was kept.
class InboxTap {
  const InboxTap({
    required this.kind,
    required this.task,
    required this.at,
    this.later,
    this.course,
    this.minutes,
    this.skill,
    this.since,
  });

  /// `task_done`, `task_later`, (ADR-0146) `exercise_done`,
  /// `exercise_skipped`, `class_attended`, `class_missed`, or (ADR-0162)
  /// `practice_stopped`.
  final String kind;

  /// The task, for a task's taps; empty otherwise.
  final String task;

  /// The course, for a class's taps.
  final String? course;

  /// The session's minutes, for *Done* on an exercise nudge.
  final int? minutes;

  /// The skill, for *Stop* on the running practice clock.
  final String? skill;

  /// When that session began.
  final DateTime? since;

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
      if (kind == null || at == null) return null;
      if (task == null && kind.startsWith('task_')) return null;
      final int later = (m['later_ms'] as num?)?.toInt() ?? 0;
      final int since = (m['since_ms'] as num?)?.toInt() ?? 0;
      return InboxTap(
        kind: kind,
        task: task ?? '',
        at: DateTime.fromMillisecondsSinceEpoch(at),
        later: later > 0 ? DateTime.fromMillisecondsSinceEpoch(later) : null,
        course: m['course'] as String?,
        minutes: (m['minutes'] as num?)?.toInt(),
        skill: m['skill'] as String?,
        since: since > 0 ? DateTime.fromMillisecondsSinceEpoch(since) : null,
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
    // The reader's own week, answered from a notification (ADR-0146). The
    // core checks each and refuses what is malformed; a refusal lets the tap
    // go rather than keeping it forever.
    try {
      switch (tap.kind) {
        case 'exercise_done':
          brain.lifeOp('exercise_logged', <String, Object?>{
            'minutes': tap.minutes ?? 30,
          }, at: tap.at);
          continue;
        case 'exercise_skipped':
          brain.lifeOp(
            'exercise_skipped',
            const <String, Object?>{},
            at: tap.at,
          );
          continue;
        case 'class_attended' || 'class_missed':
          final String? course = tap.course;
          if (course != null) {
            brain.lifeOp('class_marked', <String, Object?>{
              'course': course,
              'attended': tap.kind == 'class_attended',
            }, at: tap.at);
          }
          continue;
        case 'practice_stopped':
          // *Stop* on the running clock (ADR-0162). The session is the one
          // the tap names, from its start to the tap - not to now, which
          // may be hours later. Ended in the app first, it was already kept
          // or cancelled there, and the tap is let go.
          final String? skill = tap.skill;
          final DateTime? since = tap.since;
          if (skill == null || since == null || !tap.at.isAfter(since)) {
            continue;
          }
          if (PracticeClock.endedHere(since)) continue;
          // A skill dropped since (here or on another device) has nothing
          // to keep a session against - the same rule as a task done
          // elsewhere, below.
          final bool known = PracticeView.parse(
            brain.practice(tap.at),
          ).skills.any((SkillStanding s) => s.skill == skill);
          if (!known) continue;
          final Running session = Running(skill: skill, name: '', since: since);
          brain.lifeOp('practised', <String, Object?>{
            'skill': skill,
            'minutes': session.minutesAt(tap.at),
          }, at: since);
          final Running? running = PracticeClock.running.value;
          if (running != null &&
              running.skill == skill &&
              running.since.millisecondsSinceEpoch ==
                  since.millisecondsSinceEpoch) {
            PracticeClock.clear();
          }
          continue;
      }
    } on Object {
      continue;
    }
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
          reply: row.reply,
          at: tap.at,
        );
    }
  }
  return lines.length;
}
