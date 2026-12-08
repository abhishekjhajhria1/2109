/// Waiting on, through the real compiled core (ADR-0202, plan
/// 2026-12-08-goldmine step 4): what someone owes the reader is offered in
/// + Ask as the question its day asks, kept with who owes it, kept so when
/// a surface rewrites the task, and listed by "What am I waiting on?".
/// Skipped loudly without a host core.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/brain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'walk.dart' show hostCore, noHostCore;

void main() {
  late Directory dir;
  late Brain brain;
  // A Wednesday morning; Friday is two days on.
  final DateTime now = DateTime(2026, 11, 4, 10);

  setUp(() {
    if (!hostCore) return;
    dir = Directory.systemTemp.createTempSync('saekhi-waiting-on');
    brain = Brain.open('${dir.path}/ops.jsonl');
  });

  tearDown(() {
    if (!hostCore) return;
    brain.close();
    dir.deleteSync(recursive: true);
  });

  TaskRow onlyTask() {
    final Map<String, dynamic> tasks =
        jsonDecode(brain.tasks()) as Map<String, dynamic>;
    final List<dynamic> open = tasks['open'] as List<dynamic>;
    expect(open, hasLength(1));
    return TaskRow.from(open.single as Map<String, dynamic>);
  }

  test(
    'what someone owes is offered as a question, kept with who owes it, '
    'and stays theirs when the task is rewritten',
    () {
      const String said = 'Arjun owes me the deck by Friday';
      final IntentionRead? read = IntentionRead.parse(
        brain.intentionRead(said, now: now),
      );
      expect(read?.title, 'Did Arjun send the deck?');
      expect(read?.offered, isTrue);
      expect(Told.parse(brain.aboutWith(now, '{}', said)), isNull,
          reason: 'a thing to keep, not a question about Friday');

      final String id = brain.addIntention(said, now);
      final TaskRow kept = onlyTask();
      expect(kept.task, id);
      expect(kept.reply?.person, 'Arjun');
      expect(kept.reply?.via, 'owed');

      // The task sheet sends the reply back when it renames a task.
      brain.setTask(
        task: id,
        title: 'Did Arjun send the final deck?',
        due: kept.due,
        reply: kept.reply,
        at: now.add(const Duration(minutes: 1)),
      );
      final TaskRow renamed = onlyTask();
      expect(renamed.title, 'Did Arjun send the final deck?');
      expect(renamed.reply?.via, 'owed');

      final Told? told = Told.parse(
        brain.aboutWith(now, '{}', 'What am I waiting on?'),
      );
      expect(told?.said, "You're waiting on Arjun. Due Friday 6 November.");
      expect(told?.door, 'list');
    },
    skip: hostCore ? false : noHostCore,
  );
}
