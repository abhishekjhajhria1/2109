/// Today's minute (ADR-0200): on the boundary, and only while seen and in
/// front. Driven on the test binding's own fake clock.
library;

import 'package:constellation/core/beat.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime start = DateTime(2026, 12, 8, 9, 0, 40);

  /// A beat counting into [beats], on a clock [pump] moves.
  ({Beat beat, List<int> beats, Future<void> Function(Duration) pump}) aBeat(
    WidgetTester tester,
  ) {
    Duration gone = Duration.zero;
    final List<int> beats = <int>[];
    final Beat beat = Beat(
      every: const Duration(minutes: 1),
      onBeat: () => beats.add(beats.length + 1),
      now: () => start.add(gone),
    );
    return (
      beat: beat,
      beats: beats,
      pump: (Duration d) {
        gone += d;
        return tester.pump(d);
      },
    );
  }

  testWidgets('it beats on the minute, not a minute after it started', (
    WidgetTester tester,
  ) async {
    final (:beat, :beats, :pump) = aBeat(tester);
    await pump(const Duration(seconds: 19));
    expect(beats, isEmpty);
    await pump(const Duration(seconds: 1));
    expect(beats, hasLength(1), reason: 'at 9:01:00, twenty seconds in');
    await pump(const Duration(minutes: 1));
    expect(beats, hasLength(2));
    expect(beat.running, isTrue);
    beat.dispose();
  });

  testWidgets(
    'hidden behind another tab it sets no timer, and shown it waits',
    (WidgetTester tester) async {
      final (:beat, :beats, :pump) = aBeat(tester);
      beat.seen = false;
      expect(beat.running, isFalse);
      await pump(const Duration(minutes: 10));
      expect(beats, isEmpty);
      beat.seen = true;
      expect(
        beats,
        isEmpty,
        reason: 'shown mid-build, the screen rebuilds itself',
      );
      expect(beat.running, isTrue);
      await pump(const Duration(seconds: 20));
      expect(beats, hasLength(1), reason: 'at 9:11:00');
      beat.dispose();
    },
  );

  testWidgets('in the background it stops, and coming back beats at once', (
    WidgetTester tester,
  ) async {
    final (:beat, :beats, :pump) = aBeat(tester);
    beat.didChangeAppLifecycleState(AppLifecycleState.hidden);
    expect(beat.running, isFalse);
    await pump(const Duration(hours: 1));
    expect(beats, isEmpty);
    beat.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(
      beats,
      hasLength(1),
      reason: 'the time moved on while nobody looked',
    );
    expect(beat.running, isTrue);
    beat.dispose();
  });

  testWidgets('the shade pulled down does not stop it, and dispose does', (
    WidgetTester tester,
  ) async {
    final (:beat, beats: _, pump: _) = aBeat(tester);
    beat.didChangeAppLifecycleState(AppLifecycleState.inactive);
    expect(beat.running, isTrue);
    beat.dispose();
    expect(beat.running, isFalse);
  });
}
