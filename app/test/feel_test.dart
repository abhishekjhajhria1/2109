/// The native feel, held to its rules (`apple-feel`, `motion`).
///
/// Every one of these is a thing a golden cannot see - a photograph has no
/// finger in it - and every one is a thing a reader feels within three
/// seconds: a row that lights only as the finger leaves, a sheet that snaps to
/// nearest instead of going where it was thrown, a body that will not let the
/// sheet go, a page torn down under a sheet, an action with no way back.
library;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/kit.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const Size _phone = Size(412, 915);

void main() {
  testWidgets('a row lights the instant the finger lands, inside a scroll', (
    WidgetTester tester,
  ) async {
    // A `GestureDetector`'s onTapDown waits about 100ms inside a scroll view
    // to see whether the finger is scrolling. Pressable does not wait.
    await _bare(
      tester,
      ListView(
        children: <Widget>[
          AppRow(flat: true, title: 'A row', onTap: () {}),
          for (int i = 0; i < 30; i++) const SizedBox(height: 40),
        ],
      ),
    );
    final Color rest = _fill(tester);
    final TestGesture finger = await tester.startGesture(
      tester.getCenter(find.text('A row')),
    );
    await tester.pump(); // one frame, nowhere near 100ms
    expect(_fill(tester), isNot(rest), reason: 'lit on touch-down');

    // A finger that starts scrolling was never pressing the row.
    await finger.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(_fill(tester), rest, reason: 'out at once when a scroll takes it');
    await finger.up();
    await tester.pumpAndSettle();
  });

  // ADR-0205: the page holds still under a sheet and dims under the scrim,
  // as it does under a grown paper sheet. It shrank to 0.92 over black until
  // then; kept, not rebuilt, is what still matters.
  testWidgets('the page holds still under a sheet and is kept when it goes', (
    WidgetTester tester,
  ) async {
    late BuildContext inner;
    await _shell(tester, (BuildContext c) {
      inner = c;
      return const Center(child: Text('the page'));
    });
    expect(_pageScale(tester), 1);

    showGrown(
      inner,
      title: 'A sheet',
      body: (BuildContext _) => const Text('in the sheet'),
    );
    await tester.pumpAndSettle();
    expect(find.text('in the sheet'), findsOneWidget);
    expect(_pageScale(tester), 1, reason: 'dimmed, not shrunk (ADR-0205)');

    ShellScope.of(inner).dismissTop();
    await tester.pumpAndSettle();
    expect(_pageScale(tester), 1);
    expect(find.text('the page'), findsOneWidget, reason: 'kept, not rebuilt');
  });

  testWidgets('a short hard flick on the handle takes the sheet away', (
    WidgetTester tester,
  ) async {
    final BuildContext inner = await _withSheet(tester);
    // Thirty points down - nowhere near half the sheet - but thrown, at about
    // 1,250 points a second.
    await _stroke(tester, find.bySemanticsLabel('Close').first, <double>[
      10,
      10,
      10,
    ], gap: 8);
    await tester.pumpAndSettle();
    expect(find.text('in the sheet'), findsNothing, reason: 'projected, gone');
    expect(ShellScope.of(inner).dismissTop(), isFalse);
  });

  testWidgets('the same thirty points let go still, and it comes home', (
    WidgetTester tester,
  ) async {
    await _withSheet(tester);
    await _stroke(
      tester,
      find.bySemanticsLabel('Close').first,
      <double>[10, 10, 10],
      gap: 8,
      hold: true,
    );
    await tester.pumpAndSettle();
    expect(find.text('in the sheet'), findsOneWidget, reason: 'not thrown');
  });

  testWidgets('dragged most of the way and flicked back up, it comes home', (
    WidgetTester tester,
  ) async {
    await _withSheet(tester);
    // Down most of the sheet, slowly, then a quick flick upward.
    await _stroke(
      tester,
      find.bySemanticsLabel('Close').first,
      <double>[for (int i = 0; i < 9; i++) 20, -15, -15, -15],
      gap: 8,
      slowFirst: 9,
    );
    await tester.pumpAndSettle();
    expect(find.text('in the sheet'), findsOneWidget, reason: 'went home');
  });

  testWidgets('a body at its top lets the sheet be pulled away', (
    WidgetTester tester,
  ) async {
    await _withSheet(tester);
    // On the words, not the handle: the body carries the pull.
    await tester.fling(find.text('in the sheet'), const Offset(0, 200), 1400);
    await tester.pumpAndSettle();
    expect(find.text('in the sheet'), findsNothing);
  });

  testWidgets('what is said rises above a destination\'s own foot', (
    WidgetTester tester,
  ) async {
    // Found on the emulator: *Done · Undo* drawn inside *Begin review*.
    late BuildContext inner;
    await _shell(tester, (BuildContext c) {
      inner = c;
      return Stack(
        children: <Widget>[
          const Center(child: Text('the page')),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ShellFoot(
              child: Container(key: const Key('foot'), height: 90),
            ),
          ),
        ],
      );
    });
    ShellScope.of(inner).say?.call('Done');
    await tester.pump();
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    final double footTop = tester.getTopLeft(find.byKey(const Key('foot'))).dy;
    final double saidBottom = tester.getBottomLeft(find.text('Done')).dy;
    expect(saidBottom, lessThan(footTop), reason: 'above the foot, not in it');
  });

  testWidgets('what was done is said at the foot, with a way back', (
    WidgetTester tester,
  ) async {
    late BuildContext inner;
    await _shell(tester, (BuildContext c) {
      inner = c;
      return const Center(child: Text('the page'));
    });
    int undone = 0;
    ShellScope.of(
      inner,
    ).say?.call('Done', action: 'Undo', onAction: () => undone++);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Done'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(undone, 1, reason: 'the way back was taken');
    expect(
      find.text('Done'),
      findsNothing,
      reason: 'and the word goes with it',
    );

    // Left alone, it holds and then leaves.
    ShellScope.of(inner).say?.call('Back today at 5:50 pm');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('Back today at 5:50 pm'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Back today at 5:50 pm'), findsNothing);
  });
}

Color _fill(WidgetTester tester) {
  final AnimatedContainer box = tester.widget<AnimatedContainer>(
    find
        .ancestor(
          of: find.text('A row'),
          matching: find.byType(AnimatedContainer),
        )
        .first,
  );
  return (box.decoration as BoxDecoration?)?.color ?? const Color(0x00000000);
}

double _pageScale(WidgetTester tester) {
  // The x scale: `getMaxScaleOnAxis` counts z, which a 2D scale leaves at 1.
  final Transform t = tester.widget<Transform>(
    find
        .ancestor(of: find.text('the page'), matching: find.byType(Transform))
        .first,
  );
  return t.transform.entry(0, 0);
}

Future<BuildContext> _withSheet(WidgetTester tester) async {
  late BuildContext inner;
  await _shell(tester, (BuildContext c) {
    inner = c;
    return const Center(child: Text('the page'));
  });
  showGrown(
    inner,
    title: 'A sheet',
    body: (BuildContext _) => const Text('in the sheet'),
  );
  await tester.pumpAndSettle();
  expect(find.text('in the sheet'), findsOneWidget);
  return inner;
}

Future<void> _bare(WidgetTester tester, Widget child) async {
  await tester.binding.setSurfaceSize(_phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: _phone),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(palette: Palette.light, child: child),
      ),
    ),
  );
}

Future<void> _shell(
  WidgetTester tester,
  Widget Function(BuildContext) page,
) async {
  await tester.binding.setSurfaceSize(_phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: _phone,
        devicePixelRatio: 1,
        padding: EdgeInsets.only(top: 48, bottom: 24),
        viewPadding: EdgeInsets.only(top: 48, bottom: 24),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: Shell(
            destinations: const <Dest>[Dest.today, Dest.path],
            build: (BuildContext c, Dest d) => page(c),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A finger moving through [steps] points, [gap] milliseconds apart, so the
/// velocity a recogniser reads is the one the test means. [slowFirst] steps
/// are spaced ten times wider; [hold] rests the finger before letting go.
Future<void> _stroke(
  WidgetTester tester,
  Finder at,
  List<double> steps, {
  required int gap,
  int slowFirst = 0,
  bool hold = false,
}) async {
  // **Stamped by hand**: a `TestGesture` dates every event at zero unless
  // told otherwise, and a velocity measured over no time is no velocity.
  int ms = 0;
  final TestGesture finger = await tester.startGesture(tester.getCenter(at));
  for (int i = 0; i < steps.length; i++) {
    final int step = i < slowFirst ? gap * 10 : gap;
    ms += step;
    await tester.pump(Duration(milliseconds: step));
    await finger.moveBy(
      Offset(0, steps[i]),
      timeStamp: Duration(milliseconds: ms),
    );
  }
  if (hold) {
    ms += 400;
    await tester.pump(const Duration(milliseconds: 400));
    await finger.moveBy(Offset.zero, timeStamp: Duration(milliseconds: ms));
  }
  ms += gap;
  await tester.pump(Duration(milliseconds: gap));
  await finger.up(timeStamp: Duration(milliseconds: ms));
}
