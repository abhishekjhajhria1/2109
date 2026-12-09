/// Two panes on a tablet and a fold (ADR-0101), driven through the real shell.
///
/// A sheet opened from a list on a wide window is drawn **beside** the list,
/// not over it: no scrim, the list still in reach, a second row replacing the
/// first rather than stacking on it, and back going to the list. On a fold the
/// pane is the far side of the seam and nothing - not the list, not the bar -
/// runs across it. A mode (a review) still covers everything, and on a phone a
/// sheet is still a sheet.
library;

import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/design/zone.dart';
import 'package:constellation/shell/bar.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// A tablet on its side.
const Size tablet = Size(1194, 834);

/// A book-style fold, open: 717 wide with the hinge down the middle.
const Size fold = Size(717, 840);
const Rect hinge = Rect.fromLTRB(350, 0, 367, 840);

/// A phone.
const Size phone = Size(412, 915);

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('on a tablet a sheet opens beside the list, with no scrim', (
    WidgetTester tester,
  ) async {
    await _mount(tester, tablet);
    expect(find.text('What you open appears here.'), findsOneWidget);

    await tester.tap(find.text('row one'));
    await tester.pumpAndSettle();
    expect(find.text('detail of row one'), findsOneWidget);
    expect(
      find.text('What you open appears here.'),
      findsOneWidget,
      reason: 'the pane at rest is under the opened pane, not replaced by it',
    );
    expect(
      find.bySemanticsLabel('Dismiss'),
      findsNothing,
      reason: 'no scrim: the list stays in reach',
    );
    final double detailLeft = tester
        .getTopLeft(find.text('detail of row one'))
        .dx;
    final double listRight = tester.getTopRight(find.text('row one')).dx;
    expect(
      detailLeft,
      greaterThan(listRight),
      reason: 'beside it, to the right',
    );
    expect(
      detailLeft,
      greaterThan(tablet.width - 460 - 1),
      reason: 'at most 460 wide',
    );

    // A second row replaces the first: selection lives in the list.
    await tester.tap(find.text('row two'));
    await tester.pumpAndSettle();
    expect(find.text('detail of row two'), findsOneWidget);
    expect(
      find.text('detail of row one'),
      findsNothing,
      reason: 'replaced, not stacked',
    );

    // Back goes to the list, not to row one.
    final WidgetsBindingObserver shell =
        tester.state(find.byType(Shell)) as WidgetsBindingObserver;
    expect(await shell.didPopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('detail of row two'), findsNothing);
    expect(
      find.text('detail of row one'),
      findsNothing,
      reason: 'the pane never navigates',
    );
    expect(find.text('What you open appears here.'), findsOneWidget);
  });

  testWidgets('a grown sheet is the pane too, beside the list (ADR-0198)', (
    WidgetTester tester,
  ) async {
    // The templates' sheet: every list, form and picker converted in M3
    // opens through `showGrown`, and must not cover the list on a tablet.
    await _mount(tester, tablet);
    await tester.tap(find.text('grown one'));
    await tester.pumpAndSettle();
    expect(find.text('grown detail one'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Dismiss'),
      findsNothing,
      reason: 'no scrim: the list stays in reach',
    );
    expect(
      tester.getTopLeft(find.text('grown detail one')).dx,
      greaterThan(tester.getTopRight(find.text('grown one')).dx),
      reason: 'beside the list, to the right',
    );

    // A second row replaces the first, and its own word closes it.
    await tester.tap(find.text('grown two'));
    await tester.pumpAndSettle();
    expect(find.text('grown detail two'), findsOneWidget);
    expect(find.text('grown detail one'), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('grown detail two'), findsNothing);
    expect(find.text('What you open appears here.'), findsOneWidget);
  });

  testWidgets('on a fold a grown sheet is the far side of the seam', (
    WidgetTester tester,
  ) async {
    await _mount(tester, fold, seam: hinge);
    await tester.tap(find.text('grown one'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('grown detail one')).dx,
      greaterThanOrEqualTo(hinge.right),
    );
  });

  testWidgets('on a phone a grown sheet is still a sheet', (
    WidgetTester tester,
  ) async {
    await _mount(tester, phone);
    await tester.tap(find.text('grown one'));
    await tester.pumpAndSettle();
    expect(find.text('grown detail one'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Dismiss'),
      findsOneWidget,
      reason: 'a scrim, as a sheet has',
    );
  });

  testWidgets('a pane closes by its own word', (WidgetTester tester) async {
    await _mount(tester, tablet);
    await tester.tap(find.text('row one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('detail of row one'), findsNothing);
  });

  testWidgets('the list keeps its whole column beside the pane', (
    WidgetTester tester,
  ) async {
    // The main pane is told its own width, so a column centres in the room it
    // has rather than in a window whose far edge is under the pane.
    await _mount(tester, tablet);
    final Size main = tester.getSize(
      find.byKey(const ValueKey<String>('main')),
    );
    expect(main.width, lessThan(tablet.width - 88 - 400));
    expect(main.width, greaterThan(500));
  });

  testWidgets('a mode still covers everything', (WidgetTester tester) async {
    await _mount(tester, tablet);
    await tester.tap(find.text('row one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('start a review'));
    await tester.pumpAndSettle();
    final Rect mode = tester.getRect(
      find.byKey(const ValueKey<String>('mode')),
    );
    expect(
      mode.width,
      tablet.width,
      reason: 'a review is a room, not a detail',
    );
    expect(mode.left, 0);
  });

  testWidgets('on a fold the pane is the far side of the seam', (
    WidgetTester tester,
  ) async {
    await _mount(tester, fold, seam: hinge);
    await tester.tap(find.text('row one'));
    await tester.pumpAndSettle();
    final double detailLeft = tester
        .getTopLeft(find.text('detail of row one'))
        .dx;
    expect(
      detailLeft,
      greaterThanOrEqualTo(hinge.right),
      reason: 'past the seam',
    );

    // Nothing spans the seam: not the list, not the bar.
    final Rect main = tester.getRect(
      find.byKey(const ValueKey<String>('main')),
    );
    expect(main.right, lessThanOrEqualTo(hinge.left));
    final Rect bar = tester.getRect(find.byType(PaperBar));
    expect(
      bar.right,
      lessThanOrEqualTo(hinge.left),
      reason: 'the bar stays under the thumb',
    );
  });

  testWidgets('on a phone a sheet is still a sheet', (
    WidgetTester tester,
  ) async {
    await _mount(tester, phone);
    expect(
      find.text('What you open appears here.'),
      findsNothing,
      reason: 'one pane',
    );
    await tester.tap(find.text('row one'));
    await tester.pumpAndSettle();
    expect(find.text('detail of row one'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Dismiss'),
      findsOneWidget,
      reason: 'a scrim, as ever',
    );
  });

  testWidgets('a column never grows past measure, and is left alone below it', (
    WidgetTester tester,
  ) async {
    // I-37. At 390 the cap is a no-op - a Center there would change how a
    // full-bleed child behaves - and at 1194 the column stops at measure.
    for (final (double window, double column) in <(double, double)>[
      (390, 390),
      (834, measure),
      (1194, measure),
    ]) {
      await tester.binding.setSurfaceSize(Size(window, 800));
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: Size(window, 800)),
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: Measured(
              child: SizedBox.expand(key: ValueKey<String>('column')),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('column'))).width,
        column,
        reason: 'at ${window.toInt()}',
      );
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('a fold held shut is one pane, however wide the flat part', (
    WidgetTester tester,
  ) async {
    // A horizontal fold (a clamshell) is a posture the design leaves vacant;
    // it must not promote a phone to two panes.
    await _mount(tester, phone, seam: const Rect.fromLTRB(0, 450, 412, 460));
    expect(find.text('What you open appears here.'), findsNothing);
  });
}

Future<void> _mount(WidgetTester tester, Size size, {Rect? seam}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        devicePixelRatio: 1,
        padding: const EdgeInsets.only(top: 24, bottom: 16),
        viewPadding: const EdgeInsets.only(top: 24, bottom: 16),
        displayFeatures: <DisplayFeature>[
          if (seam != null)
            DisplayFeature(
              bounds: seam,
              type: DisplayFeatureType.hinge,
              state: DisplayFeatureState.postureFlat,
            ),
        ],
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: Shell(
            destinations: const <Dest>[Dest.today, Dest.path],
            build: (BuildContext context, Dest dest) => const _List(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A list of two rows and a way into a mode, laid out as a screen is: a
/// full-width box the shell sizes, holding a column.
class _List extends StatelessWidget {
  const _List();

  @override
  Widget build(BuildContext context) {
    Widget row(String label, VoidCallback onTap) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(height: 56, child: Text(label)),
    );
    return SizedBox.expand(
      key: const ValueKey<String>('main'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 60),
          row(
            'row one',
            () => showGrown(
              context,
              title: 'A sheet',
              body: (_) => const Text('detail of row one'),
            ),
          ),
          row(
            'row two',
            () => showGrown(
              context,
              title: 'A sheet',
              body: (_) => const Text('detail of row two'),
            ),
          ),
          for (final String n in <String>['one', 'two'])
            Builder(
              builder: (BuildContext row) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showGrown(
                  row,
                  title: 'Grown $n',
                  body: (_) => Text('grown detail $n'),
                ),
                child: SizedBox(height: 56, child: Text('grown $n')),
              ),
            ),
          row(
            'start a review',
            () => ShellScope.of(context).pushSheet(
              (BuildContext _) => const ColoredBox(
                key: ValueKey<String>('mode'),
                color: Color(0xFF000000),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
