/// A day off on one date, through the real compiled core (ADR-0203):
/// offered in + Ask for a tap, and once kept, that day's class is gone from
/// Today. Skipped loudly without a host core.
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
  // Wednesday 4 November 2026, late morning.
  final DateTime now = DateTime(2026, 11, 4, 11);

  setUp(() {
    if (!hostCore) return;
    dir = Directory.systemTemp.createTempSync('saekhi-day-off');
    brain = Brain.open('${dir.path}/ops.jsonl');
  });

  tearDown(() {
    if (!hostCore) return;
    brain.close();
    dir.deleteSync(recursive: true);
  });

  bool hasClass() {
    final Map<String, dynamic> day =
        jsonDecode(brain.dayWith(now, '{}')) as Map<String, dynamic>;
    return (day['blocks'] as List<dynamic>).any(
      (dynamic b) => (b as Map<String, dynamic>)['kind'] == 'class',
    );
  }

  test(
    'a day off is offered for a tap, and that day has no class once kept',
    () {
      brain.lifeOp('course', <String, Object?>{
        'course': 'phy',
        'name': 'Physics',
        'credits': 3,
        'min_attendance': 75,
        'slots': <Object?>[
          <String, Object?>{'day': 'wed', 'start': 900, 'minutes': 60},
        ],
      }, at: now.subtract(const Duration(days: 1)));
      expect(hasClass(), isTrue);

      final int before = brain.opCount;
      final Deed? offer = Deed.parse(brain.deedWith('holiday today', now));
      expect(
        offer?.said,
        'Today off? No work, classes or study planned that day.',
      );
      expect(offer?.go, 'Take the day off');
      expect(brain.opCount, before, reason: 'offering writes nothing');

      brain.append(offer!.op);
      expect(hasClass(), isFalse);
      expect(
        brain.deedWith('holiday today', now),
        'null',
        reason: 'already off: nothing more to offer',
      );
    },
    skip: hostCore ? false : noHostCore,
  );
}
