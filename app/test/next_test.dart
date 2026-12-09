// The home-screen widget's next block is the core's answer (`next_from`),
// read at an instant - never picked in Dart (rule 3; ADR-0177, M21). Built
// from the literal core answer `day_answer.dart` shares with Today's tests.

import 'package:constellation/core/answers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'day_answer.dart';

void main() {
  final DayView day = DayView.parse(dayAnswer());

  test('the next is the block the core names for that instant', () {
    expect(day.nextAt(dayNow)?.title, 'Ratios review');
    // Physics is on at 11 but is gone to, not pressed: the core says the
    // assignment leads from the moment the review ends.
    expect(
      day.nextAt(DateTime(2026, 12, 10, 11, 30))?.title,
      'DBMS assignment',
    );
    expect(day.nextAt(DateTime(2026, 12, 10, 16, 5)), isNull);
  });

  test('before the core\'s first instant, and from an older core, none', () {
    expect(day.nextAt(DateTime(2026, 12, 10, 9)), isNull);
    expect(DayView.parse('{"blocks":[]}').nextAt(dayNow), isNull);
  });

  test('an index the blocks do not hold reads as none, not a crash', () {
    final DayView odd = DayView.parse(
      '{"blocks":[],"next_from":[{"from_ms":0,"block":3}]}',
    );
    expect(odd.nextAt(dayNow), isNull);
  });
}
