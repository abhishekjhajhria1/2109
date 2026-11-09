/// Following several paths (ADR-0055) and the plan that adapts across them
/// (ADR-0056), on the two screens that show it.
///
/// The answers below are in exactly the shape `brain_roadmap` and `brain_today`
/// return — `PathDto`, `StepDto.paths`, `MixDto` in `crates/wire` — because the
/// bug class this guards is the surface and the core disagreeing about a field
/// name, which draws as a screen that is simply never different.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/path.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// A reader on GMAT Focus and GRE Quant: one step both want, one each.
const String _roadmap =
    '{"slipping":[],"ready":['
    '{"concept":"quant/a","state":"unlit","unlocks":8,"blocked_by":[],'
    '"weight":"core","paths":["gmat","gre"]},'
    '{"concept":"quant/b","state":"unlit","unlocks":1,"blocked_by":[],'
    '"weight":"core","paths":["gre"]},'
    '{"concept":"quant/c","state":"unlit","unlocks":0,"blocked_by":[],'
    '"weight":"core","paths":["gmat"]}],'
    '"blocked":[],"mastery":0.0,"total":3,"exams":["gmat","gre"],'
    '"paths":[{"exam":"gmat","total":2,"lit":0,"held":0,"due":0,'
    '"days_idle":null,"goal_ms":null},'
    '{"exam":"gre","total":2,"lit":1,"held":1,"due":3,"days_idle":2,'
    '"goal_ms":1793491200000.0}]}';

const String _mixSaid =
    'Mostly GRE Quant today: its exam is 38 days out, and GMAT Focus has no '
    'date.';

CoreView _view({int? sitting}) => CoreView(
  today: TodayView.parse(
    jsonEncode(<String, Object?>{
      'headline': '40 cards due.',
      'due_cards': 40,
      'due_minutes': 20,
      'next_to_learn': <String>['quant/a', 'quant/b'],
      'census': <String, int>{'unlit': 3},
      'exams': <String>['gmat', 'gre'],
      'mix': <String, String>{'lead': 'gre', 'said': _mixSaid},
      'pacing': null,
      'sitting': sitting,
    }),
  ),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse(_roadmap),
  ladder: const <LadderRung>[],
  titles: const <String, String>{
    'quant/a': 'Alpha',
    'quant/b': 'Beta',
    'quant/c': 'Gamma',
  },
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{'gmat': 'GMAT Focus', 'gre': 'GRE Quant'},
  examGroups: const <String, String>{},
  // Off the default Today since ADR-0158; on here, as a reader would
  // switch it on in What Today shows.
  composition: const CompositionView(
    bands: <String>['noticed', 'missing', 'day', 'asked', 'next'],
    isDefault: false,
    offerable: <BandChoice>[],
  ),
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final ValueNotifier<String?> target = ValueNotifier<String?>(null);
  addTearDown(target.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Chrome(
        palette: Palette.dark,
        child: SettingsHost(
          child: MapTarget(
            target: target,
            child: KeyedSubtree(key: UniqueKey(), child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(loadShippedFonts);

  test('each followed path parses with its own standing', () {
    final RoadmapView r = RoadmapView.parse(_roadmap);
    expect(r.paths.map((PathStanding s) => s.exam), <String>['gmat', 'gre']);
    // Whole numbers decode as int; a bare `as double?` here is a grey screen.
    expect(r.paths.last.held, 1);
    expect(r.paths.last.daysIdle, 2);
    expect(r.paths.first.goal, isNull);
    expect(r.ready.first.paths, <String>['gmat', 'gre']);
  });

  testWidgets('Path draws a track per path and names which path wants a step', (
    WidgetTester tester,
  ) async {
    await _pump(tester, PathScreen(view: _view()));

    // Each name three times: its chip, its path's track, and the tag on the
    // step only that path wants - one case since ADR-0118, so all three match.
    expect(find.text('GMAT Focus'), findsNWidgets(3));
    expect(find.text('GRE Quant'), findsNWidgets(3));
    // The step both paths want says so, after what it opens.
    expect(find.text('Unlocks 8 · Both'), findsOneWidget);
    expect(find.text('Gamma'), findsOneWidget);
  });

  testWidgets('a chip narrows the route to one path without reordering it', (
    WidgetTester tester,
  ) async {
    await _pump(tester, PathScreen(view: _view()));

    // The chip, in the row of chips: the track and the tag say the same name.
    await tester.tap(
      find.descendant(of: find.byType(Wrap), matching: find.text('GRE Quant')),
    );
    await tester.pump();

    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('Gamma'), findsNothing, reason: 'GMAT only');
    expect(find.text('Ready now · 2'), findsOneWidget);

    await tester.tap(find.text('Both'));
    await tester.pump();
    expect(find.text('Gamma'), findsOneWidget);
  });

  testWidgets('Today says which path leads, in the core\'s own sentence', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      Today(view: _view(), onOpenMap: () {}, onReview: () {}),
    );

    expect(find.text(_mixSaid), findsOneWidget);
    expect(find.text('unlocks 8 · both paths'), findsOneWidget);
    // Unlit is the default on Next and goes unsaid; the path is what is said.
    expect(find.text('GRE Quant'), findsOneWidget);
    expect(find.textContaining('Unlit'), findsNothing);
  });

  testWidgets('Today offers a run once the core knows how long one is', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      Today(view: _view(sitting: 14), onOpenMap: () {}, onReview: () {}),
    );
    // The headline already said forty, so the capsule says only the run.
    expect(find.text('A run of 14'), findsOneWidget);

    await _pump(
      tester,
      Today(view: _view(), onOpenMap: () {}, onReview: () {}),
    );
    expect(
      find.text('A run of 14'),
      findsNothing,
      reason: 'no run without one',
    );
  });
}
