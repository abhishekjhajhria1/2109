// Stop on the running practice clock, tapped in the notification shade
// (ADR-0162): the tap is read back whole, and the core keeps the session it
// names - from its start to the tap - once, and only if the app did not end
// it first.
//
// The recording half needs a host core and is skipped without one:
//
//   cargo build -p brain-ffi
//   LD_LIBRARY_PATH=../target/debug flutter test test/practice_stop_test.dart

import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/brain.dart';
import 'package:constellation/core/inbox.dart';
import 'package:constellation/core/practice_clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'walk.dart';

void main() {
  setUp(() {
    PracticeClock.keep = false;
    PracticeClock.reset();
  });

  test('a Stop is read back with its skill and both instants', () {
    final InboxTap? stop = InboxTap.parse(
      '{"kind":"practice_stopped","skill":"guitar",'
      '"since_ms":60000,"at_ms":1860000}',
    );
    expect(stop?.kind, 'practice_stopped');
    expect(stop?.skill, 'guitar');
    expect(stop?.since?.millisecondsSinceEpoch, 60000);
    expect(stop?.at.millisecondsSinceEpoch, 1860000);

    // An older tap has neither, and still reads.
    final InboxTap? done = InboxTap.parse(
      '{"kind":"task_done","task":"t-1","at_ms":1000,"later_ms":0}',
    );
    expect(done?.skill, isNull);
    expect(done?.since, isNull);
  });

  group('with the real core', () {
    late Directory dir;
    late Brain brain;
    final DateTime since = DateTime(2026, 11, 10, 18);
    final DateTime tapped = since.add(const Duration(minutes: 42));

    String stopLine({DateTime? from, DateTime? at, String skill = 'guitar'}) =>
        '{"kind":"practice_stopped","skill":"$skill",'
        '"since_ms":${(from ?? since).millisecondsSinceEpoch},'
        '"at_ms":${(at ?? tapped).millisecondsSinceEpoch}}';

    int minutesKept() {
      final PracticeView view = PracticeView.parse(
        brain.practice(tapped.add(const Duration(minutes: 5))),
      );
      return view.skills
          .where((SkillStanding s) => s.skill == 'guitar')
          .fold<int>(0, (int sum, SkillStanding s) => sum + s.minutes);
    }

    setUp(() {
      dir = Directory.systemTemp.createTempSync('saekhi-stop');
      brain = Brain.open('${dir.path}/ops.jsonl');
      brain.lifeOp('skill', <String, Object?>{
        'skill': 'guitar',
        'name': 'Guitar',
        'target_hours': 100,
        'per_week': 3,
        'minutes': 30,
        'dropped': false,
      }, at: since.subtract(const Duration(days: 1)));
    });

    tearDown(() {
      brain.close();
      dir.deleteSync(recursive: true);
    });

    test('the session is kept from its start to the tap, not to now', () {
      PracticeClock.start('guitar', 'Guitar', at: since);
      final int ops = brain.opCount;

      expect(record(brain, <String>[stopLine()], const <TaskRow>[]), 1);

      expect(brain.opCount, ops + 1);
      expect(minutesKept(), 42);
      expect(PracticeClock.running.value, isNull, reason: 'the clock stops');
    });

    test('with the app closed since, the tap alone is enough', () {
      // Nothing running in memory: the launch that read the tap is new.
      expect(record(brain, <String>[stopLine()], const <TaskRow>[]), 1);
      expect(minutesKept(), 42);
    });

    test('ended in the app first, the tap writes nothing', () {
      PracticeClock.start('guitar', 'Guitar', at: since);
      PracticeClock.clear();
      final int ops = brain.opCount;

      record(brain, <String>[stopLine()], const <TaskRow>[]);

      expect(brain.opCount, ops);
    });

    test('a later session of the same skill keeps running', () {
      final DateTime again = tapped.add(const Duration(hours: 1));
      PracticeClock.start('guitar', 'Guitar', at: again);

      record(brain, <String>[stopLine()], const <TaskRow>[]);

      expect(minutesKept(), 42);
      expect(PracticeClock.running.value?.since, again);
    });

    test('a tap that makes no sense is let go', () {
      final int ops = brain.opCount;
      record(brain, <String>[
        // Stopped before it began.
        stopLine(at: since.subtract(const Duration(minutes: 1))),
        // No skill by that name (dropped since): nothing to keep it against.
        stopLine(skill: 'nothing-by-this-name'),
        '{"kind":"practice_stopped","at_ms":5}',
      ], const <TaskRow>[]);
      expect(brain.opCount, ops);
    });
  }, skip: hostCore ? false : noHostCore);
}
