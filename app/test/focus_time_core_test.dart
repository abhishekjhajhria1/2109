/// Focus time asked for in + Ask, through the real compiled core (plan
/// 2026-12-08-goldmine step 2): offered as a task held in the longest free
/// stretch, written only on the tap. Skipped loudly without a host core.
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
  // A Sunday morning: no work hours, so the stretch runs until bed.
  final DateTime now = DateTime(2026, 11, 15, 10);

  setUp(() {
    if (!hostCore) return;
    dir = Directory.systemTemp.createTempSync('saekhi-focus-time');
    brain = Brain.open('${dir.path}/ops.jsonl');
  });

  tearDown(() {
    if (!hostCore) return;
    brain.close();
    dir.deleteSync(recursive: true);
  });

  test(
    'focus time is offered as a task with its time, and kept only on the tap',
    () {
      final int before = brain.opCount;
      final Deed? offer = Deed.parse(
        brain.focusWith('Focus on the deck for 2 hours', now, '{}'),
      );
      expect(offer?.said, 'Hold 10:00 am to 12:00 pm for the deck?');
      expect(offer?.go, 'Hold it');
      expect(brain.opCount, before, reason: 'offering writes nothing');

      final Map<String, Object?> op =
          jsonDecode(offer!.op) as Map<String, Object?>;
      final Map<String, Object?> kind = op['kind']! as Map<String, Object?>;
      expect(kind['op'], 'task_set');
      expect(kind['title'], 'The deck');
      expect((kind['minutes']! as num).toInt(), 120);
      expect((kind['task']! as String).startsWith('task-'), isTrue);

      brain.append(offer.op);
      expect(brain.opCount, before + 1);
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'what is not focus time is left for the rest of Ask',
    () {
      for (final String text in <String>[
        'gym done',
        'block Rahul on WhatsApp',
        'focus mode on',
        'focus on the deck at 4 pm',
      ]) {
        expect(brain.focusWith(text, now, '{}'), 'null', reason: text);
      }
    },
    skip: hostCore ? false : noHostCore,
  );
}
