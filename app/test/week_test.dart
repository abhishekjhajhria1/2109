// The week kept up (ADR-0146), as the phone reads the core's answers: a
// tap on the session's or a class's notification is read back whole, a
// nudge carries its course and minutes to Android, and the quarterly draft,
// what moved and a course's timetable and kind parse exactly or not at all.

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/inbox.dart';
import 'package:constellation/core/life.dart';
import 'package:constellation/core/nudges.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a tap on the session or a class is read back with what it marks', () {
    final InboxTap? done = InboxTap.parse(
      '{"kind":"exercise_done","at_ms":1000,"minutes":45}',
    );
    expect(done?.kind, 'exercise_done');
    expect(done?.minutes, 45);
    expect(done?.task, '');

    final InboxTap? there = InboxTap.parse(
      '{"kind":"class_attended","at_ms":2000,"course":"c1"}',
    );
    expect(there?.course, 'c1');
    expect(there?.at.millisecondsSinceEpoch, 2000);

    // A task's tap still needs its task.
    expect(InboxTap.parse('{"kind":"task_done","at_ms":1000}'), isNull);
  });

  test('a class or session nudge carries its course and minutes', () async {
    const MethodChannel channel = MethodChannel('constellation/nudges');
    final List<Object?> sent = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'set') sent.add(call.arguments);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final DayView day = DayView.parse(
      '{"said":null,"quiet":false,"minutes":30,"blocks":[],"nudges":['
      '{"kind":"class","at_ms":5000,"title":"Physics","said":"Were you there?",'
      '"task":null,"exact":false,"later_ms":null,"course":"c1","minutes":null},'
      '{"kind":"exercise","at_ms":6000,"title":"Gym at 6:00 pm","said":"45 minutes",'
      '"task":null,"exact":false,"later_ms":null,"course":null,"minutes":45}]}',
    );
    await Nudges(channel: channel).set(day.nudges);
    final List<Object?> list = sent.single! as List<Object?>;
    final Map<Object?, Object?> klass = list[0]! as Map<Object?, Object?>;
    final Map<Object?, Object?> gym = list[1]! as Map<Object?, Object?>;
    expect(klass['kind'], 'class');
    expect(klass['course'], 'c1');
    expect(gym['minutes'], 45);
  });

  test('the quarterly draft parses whole, and a broken answer is empty', () {
    final QuarterDraft draft = QuarterDraft.parse(
      jsonEncode(<String, Object?>{
        'source': 'timetable',
        'weekly': <Object?>[
          <String, Object?>{
            'name': 'Physics',
            'kind': 'class',
            'slots': <Object?>[
              <String, Object?>{
                'day': 'mon',
                'start': 540,
                'minutes': 60,
                'said': 'Mon 9:00 am - 10:00 am',
              },
            ],
          },
        ],
        'tasks': <Object?>[
          <String, Object?>{
            'title': 'Quiz',
            'due_ms': 1000,
            'timed': true,
            'when': 'Tuesday 3 November, 10:00 am',
            'said': 'quiz tomorrow at 10 am',
          },
        ],
        'said': 'Found 1 course with 1 class a week and 1 date ahead.',
      }),
    );
    expect(draft.weekly.single.kind, 'class');
    expect(draft.weekly.single.slots.single.toJson(), <String, Object?>{
      'day': 'mon',
      'start': 540,
      'minutes': 60,
    });
    expect(draft.tasks.single.when, 'Tuesday 3 November, 10:00 am');
    expect(draft.isEmpty, isFalse);
    expect(QuarterDraft.parse('not json').isEmpty, isTrue);
  });

  test('what moved hands back exactly what the core said to keep', () {
    const String kept = '{"moment":"20759/0","blocks":[]}';
    final Moved moved = Moved.parse(
      '{"said":"Essay moved to 10:00 am.","kept":$kept}',
    );
    expect(moved.said, 'Essay moved to 10:00 am.');
    expect(jsonDecode(moved.kept), jsonDecode(kept));
    expect(Moved.parse('{"said":null,"kept":$kept}').said, isNull);
    expect(Moved.parse('broken').said, isNull);
  });

  test('a course line keeps its timetable', () {
    final LifeView life = LifeView.parse(
      '{"courses":[{"id":"c1","name":"Physics","slots":[{"day":"wed",'
      '"start":600,"minutes":90,"said":"Wed 10:00 am - 11:30 am"}]}]}',
    );
    expect(life.courses.single.slots.single.said, 'Wed 10:00 am - 11:30 am');
    expect(life.courses.single.slots.single.minutes, 90);
    expect(life.courses.single.isClass, isTrue, reason: 'no kind is a class');
    final LifeView weekly = LifeView.parse(
      '{"courses":[{"id":"w1","name":"Standup","kind":"weekly","slots":[]}]}',
    );
    expect(weekly.courses.single.isClass, isFalse);
  });
}
