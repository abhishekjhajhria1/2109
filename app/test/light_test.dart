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
import 'package:constellation/shell/power.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester, {
  bool moving = true,
  bool reduce = false,
  Backdrop backdrop = Backdrop.moving,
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
          // Moving light is a choice now (ADR-0161); Calm is the default.
          child: SettingsHost(
            initial: Settings(backdrop: backdrop),
            child: MovingLight(moving: moving),
          ),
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

  testWidgets('while the phone saves battery, it holds still', (
    WidgetTester tester,
  ) async {
    Power.saving.value = true;
    addTearDown(() => Power.saving.value = false);
    await _pump(tester);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'saving');

    // Battery saver off again: the drift picks up without a rebuild.
    Power.saving.value = false;
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'drifting');

    // And on again, mid-drift.
    Power.saving.value = true;
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'held');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Calm, Soft light and Paper never ask for a frame', (
    WidgetTester tester,
  ) async {
    for (final Backdrop still in <Backdrop>[
      Backdrop.calm,
      Backdrop.soft,
      Backdrop.paper,
    ]) {
      await _pump(tester, backdrop: still);
      expect(
        tester.binding.hasScheduledFrame,
        isFalse,
        reason: '${still.label} holds still',
      );
      // Only a lit backdrop paints orbs; the others are one flat colour.
      expect(
        find.byType(CustomPaint).evaluate().isNotEmpty,
        still.lit,
        reason: '${still.label}: orbs painted only when lit',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('Calm is where everyone starts, and an old switch is not read', () {
    expect(const Settings().backdrop, Backdrop.calm);
    expect(Settings.fromJson('{"moving":true}').backdrop, Backdrop.calm);
    for (final Backdrop b in Backdrop.values) {
      final Settings kept = Settings.fromJson(Settings(backdrop: b).toJson());
      expect(kept.backdrop, b, reason: '${b.label} survives a restart');
    }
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
