// A working day as the phone reads it from the core (ADR-0192): work hours
// on the day, the week and life, a meeting by its name, and the calendar's
// answer kept to what the reader allowed. Built from literal core answers,
// so a renamed field fails here rather than reading as nothing on a screen.

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/calendar.dart';
import 'package:constellation/core/life.dart';
import 'package:flutter_test/flutter_test.dart';

import 'day_answer.dart';

void main() {
  test('the day carries its work hours in the core\'s words', () {
    final DayView day = DayView.parse(workDayAnswer());
    expect(day.workHours, hasLength(1));
    expect(day.workHours.single.said, 'At work until 6:00');
    expect(day.workHours.single.from, DateTime(2026, 12, 10, 9));
    expect(day.workHours.single.until, DateTime(2026, 12, 10, 18));
    expect(day.free, isEmpty, reason: 'never free at work');
    expect(day.saidAt(dayNow), 'Design review at 2.');
    expect(day.saidAt(DateTime(2026, 12, 10, 17)), 'At work until 6:00.');
  });

  test('a meeting arrives by its name and a time with no name says Busy', () {
    final DayView day = DayView.parse(workDayAnswer());
    expect(
      <String>[for (final DayBlock b in day.blocks) '${b.kind}:${b.title}'],
      <String>['busy:Design review', 'busy:Busy'],
    );
    expect(day.blocks.first.why, 'In your calendar');
  });

  test('a day from an older core has no work hours, not a broken one', () {
    expect(DayView.parse(dayAnswer()).workHours, isEmpty);
  });

  test('each day ahead carries its work apart from what it holds', () {
    final DayAhead thursday = workWeekAhead.days.single;
    expect(
      thursday.line,
      'Work 9 to 6 · a meeting · busy in your calendar',
      reason: 'Design review counted, never named; the untitled time is busy',
    );
    expect(thursday.load, 90, reason: 'the meetings, never the work');
    expect(thursday.work.single.start, 540);
    expect(thursday.work.single.minutes, 540);
    expect(thursday.stretches.map((Stretch s) => s.kind), <String>[
      'busy',
      'busy',
    ]);
    expect(weekAhead.days.first.work, isEmpty);
  });

  test('life says the work hours as the reader said them, or nothing yet', () {
    final LifeView life = LifeView.parse(
      '{"work_hours":{"slots":[{"day":"thu","start":540,"end":1080},'
      '{"day":"sat","start":1320,"end":360}],"said":"Thu, 9 to 6; Sat, 10 pm to 6 am"}}',
    );
    expect(life.workHours!.said, 'Thu, 9 to 6; Sat, 10 pm to 6 am');
    expect(life.workHours!.slots.last.day, 'sat');
    expect(life.workHours!.slots.last.end, 360, reason: 'the next morning');
    expect(LifeView.parse('{}').workHours, isNull, reason: 'never asked');
    final LifeView none = LifeView.parse(
      '{"work_hours":{"slots":[],"said":"No fixed hours"}}',
    );
    expect(none.workHours!.slots, isEmpty);
    expect(none.workHours!.said, 'No fixed hours');
  });

  test('a calendar title reaches the core only when it was asked for', () {
    final List<Object?> answered = <Object?>[
      <Object?, Object?>{'from_ms': 1, 'to_ms': 2, 'title': 'Design review'},
      <Object?, Object?>{'from_ms': 3, 'to_ms': 4},
      <Object?, Object?>{'from_ms': 5, 'to_ms': 6, 'title': 7},
      'not a map',
    ];
    expect(busyFromChannel(answered, titles: true), <Map<String, Object?>>[
      <String, Object?>{'from_ms': 1, 'to_ms': 2, 'title': 'Design review'},
      <String, Object?>{'from_ms': 3, 'to_ms': 4},
      <String, Object?>{'from_ms': 5, 'to_ms': 6},
    ]);
    expect(
      busyFromChannel(
        answered,
        titles: false,
      ).any((Map<String, Object?> b) => b.containsKey('title')),
      isFalse,
      reason: 'a title the phone sent unasked is dropped',
    );
  });
}
