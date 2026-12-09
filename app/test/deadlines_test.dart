/// Deadlines on Today (feat-deadlines): the day's due list, read from a
/// literal core answer in the shape `crates/wire/tests/deadlines.rs` checks
/// the core sends - each row worded by the core, the exam with no task.
library;

import 'package:constellation/core/answers.dart';
import 'package:flutter_test/flutter_test.dart';

final int _exam = DateTime(2026, 10, 21).millisecondsSinceEpoch;
final int _fee = DateTime(2026, 10, 22, 10).millisecondsSinceEpoch;

String get _answer =>
    '{"focus":false,"said":null,"quiet":false,"minutes":0,"blocks":[],'
    '"nudges":[],"wake":420,"bed":1380,"can_wait":[],"can_wait_said":null,'
    '"rule_said":null,"said_from":[],"free":[],"work_hours":[],'
    '"due_soon":['
    '{"task":null,"title":"GMAT","due_ms":$_exam,"when":"Wed",'
    '"said":"Your exam","overdue":false,"fill":"deadline",'
    '"fill_word":"Deadline"},'
    '{"task":"fee","title":"Pay the hostel fee","due_ms":$_fee,'
    '"when":"Thu 10:00","said":"Due 10:00 am","overdue":false,'
    '"fill":"deadline","fill_word":"Deadline"}],'
    '"earlier":[]}';

void main() {
  test('the day carries what is due this week, in the core\'s words', () {
    final List<DueSoon> due = DayView.parse(_answer).dueSoon;
    expect(due.map((DueSoon d) => d.title), <String>[
      'GMAT',
      'Pay the hostel fee',
    ]);
    expect(due.first.task, isNull, reason: 'the exam has no tick');
    expect(due.first.said, 'Your exam');
    expect(due.last.task, 'fee');
    expect(due.last.when, 'Thu 10:00');
    expect(due.last.said, 'Due 10:00 am');
    expect(due.last.due, DateTime(2026, 10, 22, 10));
    expect(due.last.fill, 'deadline');
  });

  test('a day from an older core has no due list, not a broken one', () {
    expect(DayView.none.dueSoon, isEmpty);
    expect(
      DayView.parse('{"said":null,"blocks":[],"nudges":[]}').dueSoon,
      isEmpty,
    );
  });
}
