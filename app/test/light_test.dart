/// The moving light (ADR-0159): it drifts on the display's own clock, and it
/// holds still while covered and under Reduce Motion.
///
/// The harness holds every light still (`flutter_test_config.dart`); this is
/// the one test that lets it move, and it reads whether frames keep being
/// asked for - a drift that runs asks for every frame, a still one asks for
/// none.
library;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/light.dart';
import 'package:constellation/design/tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester, {
  bool moving = true,
  bool reduce = false,
}) async {
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: const Size(412, 915),
        disableAnimations: reduce,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: MovingLight(moving: moving),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 16));
}

void main() {
  setUp(() => lightMayMove = true);
  tearDown(() => lightMayMove = false);

  testWidgets('the light drifts while it is the one in front', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'drifting');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('covered by a room or a sheet, it holds still', (
    WidgetTester tester,
  ) async {
    await _pump(tester, moving: false);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('under Reduce Motion, it holds still', (
    WidgetTester tester,
  ) async {
    await _pump(tester, reduce: true);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  test('the light stands on an opaque base in every theme', () {
    for (final Palette p in <Palette>[
      Palette.light,
      Palette.dusk,
      Palette.dark,
    ]) {
      expect(p.base.a, 1.0, reason: 'a room drawn over a page must hide it');
      expect(p.orbs, hasLength(5));
      expect(p.frost.a, lessThan(1.0), reason: 'the orbs show through');
    }
  });
}
