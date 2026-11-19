/// Today drawn from the reader's own composition (ADR-0081).
///
/// The screen used to be a fixed list of bands in source order. It is now a
/// loop over a list the core answers, and the three things worth pinning are
/// the three that would be silent failures:
///
/// 1. **A band the reader dropped is not in the widget tree** — not drawn
///    greyed, not drawn empty, absent (ADR-0028).
/// 2. **The order is the core's**, not the order `_band`'s switch happens to
///    list the cases in. A switch reads top to bottom and would look correct
///    while ignoring the composition entirely.
/// 3. **A band name this build has never heard of is skipped, and the screen
///    still draws.** An op written by a newer build will contain one, and a
///    downgrade that crashed on Today would be unrecoverable without wiping
///    the log (ADR-0081 section 5).
///
/// The spine is asserted too, because the whole argument for it being a spine
/// is that no composition can remove it — including the empty one, which is
/// legal.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/shell/target.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('the default composition is what to do now, and only that', (
    WidgetTester tester,
  ) async {
    // ADR-0158: what was saved to read is You's, curiosity is Grow's; both
    // are one switch away, and neither is on the default Today.
    await _pump(tester, _view());

    expect(find.text('3 to read'), findsNothing, reason: 'waiting is You\'s');
    expect(
      find.bySemanticsLabel('While you are here'),
      findsNothing,
      reason: 'curiosity is Grow\'s',
    );
  });

  testWidgets('a band the reader dropped is not in the tree at all', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _view(bands: <String>['waiting']));

    expect(find.text('3 to read'), findsOneWidget, reason: 'the one they kept');
    expect(
      find.bySemanticsLabel('While you are here'),
      findsNothing,
      reason: 'dropped means absent, never drawn and disabled',
    );
  });

  testWidgets('the order is the core list, not the order of the switch', (
    WidgetTester tester,
  ) async {
    // Curiosity is last in `DEFAULT_BANDS` and last in `_band`'s switch, so
    // asking for it first is the one arrangement a screen ignoring the
    // composition could not accidentally produce.
    await _pump(tester, _view(bands: <String>['curiosity', 'waiting']));

    final double curiosity = tester
        .getTopLeft(find.bySemanticsLabel('While you are here'))
        .dy;
    final double waiting = tester.getTopLeft(find.text('3 to read')).dy;

    expect(
      curiosity,
      lessThan(waiting),
      reason: 'the reader asked for curiosity above the inbox',
    );
  });

  testWidgets('a band this build has never heard of is skipped, not fatal', (
    WidgetTester tester,
  ) async {
    // What an op from a newer build looks like to an older one.
    await _pump(
      tester,
      _view(bands: <String>['waiting', 'party', 'curiosity']),
    );

    expect(tester.takeException(), isNull, reason: 'a downgrade must open');
    expect(find.text('3 to read'), findsOneWidget);
    expect(find.bySemanticsLabel('While you are here'), findsOneWidget);
  });

  testWidgets('the empty composition still leaves the lead and the door', (
    WidgetTester tester,
  ) async {
    // Legal, and different from never having chosen. What it must not do is
    // leave a reader with a screen that says nothing and offers no way in.
    await _pump(tester, _view(bands: const <String>[]));

    expect(
      find.text('Nothing is due.'),
      findsOneWidget,
      reason: 'the lead is the spine — this product exists to say it',
    );
    expect(
      find.bySemanticsLabel('Write a note'),
      findsOneWidget,
      reason:
          'a reader who could hide the Add row would have an app with no '
          'door (ADR-0177: the four labelled ways in replaced the key)',
    );
    expect(find.text('3 to read'), findsNothing);
    expect(find.bySemanticsLabel('While you are here'), findsNothing);
  });
}

Future<void> _pump(WidgetTester tester, CoreView view) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final ValueNotifier<String?> channel = ValueNotifier<String?>(null);
  addTearDown(channel.dispose);

  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Chrome(
        palette: Palette.dark,
        child: SettingsHost(
          child: MapTarget(
            target: channel,
            child: Today(view: view, onOpenMap: _noop, onReview: _noop),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void _noop() {}

/// A reader with an inbox and some unmet world concepts, so that two bands
/// have something to draw and their presence is a real answer rather than an
/// empty widget either way.
///
/// [bands] null means the default composition — the same object a core with no
/// `TodayComposed` op in its log produces.
CoreView _view({List<String>? bands}) => CoreView(
  today: TodayView.parse(
    '{"headline":"Nothing is due.","due_cards":0,"due_minutes":0,'
    '"inbox_count":3,"inbox_minutes":9,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":2},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{
    'world/light/lenses': 'Lenses and focus',
    'world/heat/entropy': 'Entropy',
  },
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  composition: bands == null
      ? CompositionView.none
      : CompositionView(
          bands: bands,
          isDefault: false,
          offerable: <BandChoice>[
            for (final String band in CompositionView.none.bands)
              BandChoice(band: band, wanted: bands.contains(band)),
          ],
        ),
);
