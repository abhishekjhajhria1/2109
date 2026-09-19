/// The reader's own forgetting curve, and the count that explains its absence.
///
/// `brain_refit` had been on the C boundary since it was written and **no
/// surface had ever called it** (20 Sep 2026), so every reader was scheduled on
/// the population default for ever and the whole fitting machinery — the grid
/// search, the budget, the floor at I-25 — was dead code in production.
///
/// Nothing about that failed. The app worked, the schedules were reasonable,
/// and the one claim this product makes about itself was quietly untrue. So
/// what is guarded here is mostly the *conditions*: who gets fitted, who does
/// not, and what a reader is told while they wait.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/you.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  loadShippedFonts();

  group('what the core says about fitting', () {
    test('a reader with nothing yet is not ready and is owed a number', () {
      final FitView fit = FitView.parse('{"have":0,"needed":400}');
      expect(fit.ready, isFalse);
      expect(fit.more, 400);
    });

    test('enough is enough, and the number stops being mentioned', () {
      final FitView fit = FitView.parse('{"have":400,"needed":400}');
      expect(fit.ready, isTrue);
      expect(
        fit.more,
        0,
        reason: 'a thing already reached is not a thing to work towards',
      );
    });

    test('more than enough never goes negative', () {
      final FitView fit = FitView.parse('{"have":900,"needed":400}');
      expect(fit.ready, isTrue);
      expect(fit.more, 0);
    });

    test('a core that says nothing is not ready, rather than ready', () {
      // The safe reading of silence. `needed: 0` would make `have >= needed`
      // true and would claim a curve had been fitted for somebody with no
      // history at all.
      expect(FitView.parse('{}').ready, isFalse);
      expect(FitView.none.ready, isFalse);
      // Malformed JSON is deliberately *not* handled here: every view in this
      // file's neighbourhood throws on it, because the core is the only thing
      // that writes it and a surface quietly carrying on after the core
      // emitted nonsense is worse than a crash with a stack trace.
    });
  });

  group('what the reader is told', () {
    testWidgets('the wait is explained with a number, not a shrug', (
      WidgetTester tester,
    ) async {
      await _pump(tester, You(view: _view(have: 380, needed: 400)));

      expect(
        find.textContaining('fitted after 20 more reviews'),
        findsOneWidget,
      );
      // Nothing counts up, nothing is drawn as a bar, and nothing is due.
      expect(find.textContaining('%'), findsNothing);
    });

    testWidgets('one review left reads as one review, not 1 reviews', (
      WidgetTester tester,
    ) async {
      await _pump(tester, You(view: _view(have: 399, needed: 400)));
      expect(find.textContaining('after 1 more review.'), findsOneWidget);
    });

    testWidgets('and the line goes when it is reached', (
      WidgetTester tester,
    ) async {
      // **Not replaced with a badge.** Having a fitted curve is the ordinary
      // state from then on, and an app that congratulated somebody for
      // reaching it would have invented a milestone out of arithmetic.
      await _pump(tester, You(view: _view(have: 400, needed: 400)));
      expect(find.textContaining('forgetting curve is fitted'), findsNothing);
    });

    testWidgets('a reader who switched adapting off is not told to wait', (
      WidgetTester tester,
    ) async {
      // They asked for the plain plan. A countdown to a personalisation they
      // turned off is the app nagging them about their own decision.
      await _pump(
        tester,
        You(view: _view(have: 380, needed: 400, adapting: false)),
      );
      expect(find.textContaining('forgetting curve'), findsNothing);
    });
  });
}

CoreView _view({
  required int have,
  required int needed,
  bool adapting = true,
}) => CoreView(
  today: TodayView.parse(
    '{"headline":"Nothing due.","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":4},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{"slipping":[],"ready":[],"blocked":[]}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{},
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  usage: UsageView.parse(
    '{"observing":true,"adapting":$adapting,"noticed":[]}',
  ),
  fit: FitView.parse('{"have":$have,"needed":$needed}'),
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: SettingsHost(child: Chrome(palette: Palette.dark, child: child)),
    ),
  );
  await tester.pumpAndSettle();
}
