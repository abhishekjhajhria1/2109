/// **A screen at rest draws nothing** (the 8 Dec plan, step 7; I-92): the
/// real app over the real core, left alone on each destination, asks for
/// no frame - no ticker running, no timer rebuilding it - except Today's
/// minute, at most once.
///
/// A frame nobody needed is battery spent while the phone sits on a desk
/// with the app open, and nothing on screen shows it: a hidden tab's clock,
/// a cursor blinking in a sheet already closing, an animation that never
/// ended. `pumpAndSettle` would not catch most of these, because a timer
/// asks for its frame only when it fires; here the clock is moved without
/// drawing, and every frame asked for meanwhile is counted.
///
/// **It needs a host build of the core** - see `walk.dart`. Where none
/// loads it is skipped and says so.
library;

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'walk.dart';

/// How long each screen is left alone.
const Duration _rest = Duration(seconds: 5);

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('every destination at rest asks for no frame', (
    WidgetTester tester,
  ) async {
    final Walk walk = await Walk.begin(tester);
    await walk.tap('Studying');
    await walk.tap('Continue');
    await walk.tap('College courses');
    await walk.type('Physics');
    await walk.tap('Continue');
    await walk.tap('A skill');
    await walk.type('Guitar');
    await walk.tap('Continue');
    await walk.tap('Skip this question');
    await walk.tap('Skip this question');
    await walk.tap('Not now');

    Future<void> atRest(String where) async {
      await walk.settle();
      final List<String> asked = await _framesAtRest(tester);
      // Today's minute may land inside the window, once.
      expect(
        asked.length,
        lessThanOrEqualTo(1),
        reason: '$where at rest asked for frames: ${asked.join(', ')}',
      );
    }

    await atRest('Today');
    await walk.tap('Path');
    await atRest('Path');
    await walk.tap('You');
    await atRest('You');
    await walk.tap('Today');
    await atRest('Today, again');

    // Ask opened and closed: the composer took the keyboard, and nothing
    // of it may go on drawing once the sheet has gone.
    await walk.tap('Ask');
    await walk.write('Remind me');
    // The meter itself: a focused field blinks its cursor, and a meter
    // that does not see that would pass every screen by seeing nothing.
    expect(
      await _framesAtRest(tester),
      hasLength(greaterThanOrEqualTo(4)),
      reason: 'the cursor blinks twice a second while Ask is open',
    );
    await walk.back();
    await atRest('Today, after Ask');
  }, skip: !hostCore);
}

/// Moves the test's clock through [_rest] without drawing, a tick at a time,
/// and says what was asking for a frame at each tick it found one wanted -
/// a running ticker, or something that scheduled one (a timer's setState).
/// Each frame found is drawn, so the next tick starts clean.
Future<List<String>> _framesAtRest(WidgetTester tester) async {
  const Duration tick = Duration(milliseconds: 50);
  final List<String> asked = <String>[];
  for (Duration gone = Duration.zero; gone < _rest; gone += tick) {
    await tester.binding.delayed(tick);
    final SchedulerBinding s = tester.binding;
    final int tickers = s.transientCallbackCount;
    if (s.hasScheduledFrame || tickers > 0) {
      asked.add(
        '${gone.inMilliseconds} ms'
        '${tickers > 0 ? ' ($tickers running)' : ''}',
      );
      await tester.pump();
    }
  }
  return asked;
}
