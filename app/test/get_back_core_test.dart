/// People to get back to, through the real compiled core (ADR-0194): the
/// reply source written by `setTask`, kept by every rewrite, read from Ask,
/// and listed on the day. Skipped loudly without a host core.
library;

import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/brain.dart';
import 'package:constellation/core/inbox.dart';
import 'package:flutter_test/flutter_test.dart';

import 'walk.dart' show hostCore, noHostCore;

void main() {
  late Directory dir;
  late Brain brain;
  final DateTime now = DateTime(2026, 12, 10, 10, 20);

  setUp(() {
    if (!hostCore) return;
    dir = Directory.systemTemp.createTempSync('saekhi-get-back');
    brain = Brain.open('${dir.path}/ops.jsonl');
  });

  tearDown(() {
    if (!hostCore) return;
    brain.close();
    dir.deleteSync(recursive: true);
  });

  TaskRow open(String task) => TasksView.parse(
    brain.tasks(),
  ).open.firstWhere((TaskRow t) => t.task == task);

  test(
    'Reply later keeps who, the app and when, and the core words it',
    () {
      final String id = brain.setTask(
        reply: TaskReply(
          person: 'Aman',
          app: 'WhatsApp',
          wrote: now.subtract(const Duration(minutes: 40)),
          via: 'busy',
        ),
        at: now,
      );
      final TaskRow row = open(id);
      expect(row.title, 'Get back to Aman');
      expect(row.reply?.person, 'Aman');
      expect(row.reply?.app, 'WhatsApp');
      expect(row.reply?.via, 'busy');
      expect(
        row.reply?.wrote?.millisecondsSinceEpoch,
        now.subtract(const Duration(minutes: 40)).millisecondsSinceEpoch,
      );
      final DayView day = DayView.parse(brain.day(now, '[]', null));
      expect(day.getBackTo.single.person, 'Aman');
      expect(day.getBackTo.single.said, 'WhatsApp, while you were busy');
      expect(
        day.blocks.where((DayBlock b) => b.task == id),
        isEmpty,
        reason: 'never placed as homework',
      );
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'Later from the notification keeps the person',
    () {
      final String id = brain.setTask(
        reply: const TaskReply(person: 'Mom', via: 'shared'),
        at: now,
      );
      final int later = now
          .add(const Duration(hours: 9))
          .millisecondsSinceEpoch;
      record(brain, <String>[
        '{"kind":"task_later","task":"$id",'
            '"at_ms":${now.millisecondsSinceEpoch},"later_ms":$later}',
      ], TasksView.parse(brain.tasks()).open);
      final TaskRow row = open(id);
      expect(row.planned?.millisecondsSinceEpoch, later);
      expect(row.reply?.person, 'Mom', reason: 'still someone, not homework');
      expect(row.reply?.via, 'shared');
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'reply to Aman tonight, said to Ask, is someone to get back to',
    () {
      brain.addIntention('reply to aman tonight', now);
      final TaskRow row = TasksView.parse(brain.tasks()).open.single;
      expect(row.title, 'Get back to Aman');
      expect(row.reply?.person, 'Aman');
      expect(row.reply?.via, 'said');
      expect(row.planned?.hour, 20, reason: 'tonight is the time chosen');
    },
    skip: hostCore ? false : noHostCore,
  );
}
