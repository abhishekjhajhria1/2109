/// Sleep sensed by the phone, for a reader with no watch (ADR-0181): the
/// watch's night wins a morning it recorded; the phone's fills the rest.
library;

import 'package:constellation/core/rest.dart';
import 'package:constellation/core/sleep_sensing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int at(int day, int hour) =>
      DateTime(2026, 11, day, hour).millisecondsSinceEpoch;

  test("a watch's night wins its morning, and the phone fills the others", () {
    final List<Night> watched = <Night>[Night(wokeMs: at(12, 7), minutes: 420)];
    final List<Night> sensed = <Night>[
      Night(wokeMs: at(11, 8), minutes: 300),
      // The same morning the watch recorded: the watch knows it better.
      Night(wokeMs: at(12, 7), minutes: 390),
      Night(wokeMs: at(13, 6), minutes: 330),
    ];
    final List<Night> nights = SleepSensing.merged(watched, sensed);
    expect(
      nights.map((Night n) => (n.wokeMs, n.minutes)).toList(),
      <(int, int)>[(at(11, 8), 300), (at(12, 7), 420), (at(13, 6), 330)],
    );
  });

  test('with no watch, the phone\'s nights are the nights', () {
    final List<Night> sensed = <Night>[Night(wokeMs: at(13, 6), minutes: 330)];
    expect(SleepSensing.merged(const <Night>[], sensed).single.minutes, 330);
    expect(SleepSensing.merged(const <Night>[], const <Night>[]), isEmpty);
  });
}
