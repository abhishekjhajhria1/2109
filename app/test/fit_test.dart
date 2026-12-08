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
import 'package:constellation/sheets/settings.dart';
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
      await _pump(tester, _Settings(view: _view(have: 380, needed: 400)));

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
      await _pump(tester, _Settings(view: _view(have: 399, needed: 400)));
      expect(find.textContaining('after 1 more review.'), findsOneWidget);
    });

    testWidgets('and the line goes when it is reached', (
      WidgetTester tester,
    ) async {
      // **Not replaced with a badge.** Having a fitted curve is the ordinary
      // state from then on, and an app that congratulated somebody for
      // reaching it would have invented a milestone out of arithmetic.
      await _pump(tester, _Settings(view: _view(have: 400, needed: 400)));
      expect(find.textContaining('forgetting curve is fitted'), findsNothing);
    });

    testWidgets('a reader who switched adapting off is not told to wait', (
      WidgetTester tester,
    ) async {
      // They asked for the plain plan. A countdown to a personalisation they
      // turned off is the app nagging them about their own decision.
      await _pump(
        tester,
        _Settings(view: _view(have: 380, needed: 400, adapting: false)),
      );
      expect(find.textContaining('forgetting curve'), findsNothing);
    });
  });

  group('the second, larger fit', () {
    // `brain_refit_all` reached the boundary on 20 Sep 2026 and, like
    // `brain_refit` before it, **had never been called by any surface** — so
    // twenty of the twenty-one weights sat at the population default for every
    // reader who has ever used this, and the held-out validation, the margin
    // gate and the whole optimiser were dead code in production.
    //
    // What is guarded here is the conditions and the words, because the
    // arithmetic is the core's and is tested there.

    testWidgets('it is not mentioned until the curve itself is fitted', (
      WidgetTester tester,
    ) async {
      // **Two waits stated at once would read as a queue to get through.** The
      // whole model is fitted months after the curve is, so saying so to
      // somebody in their first week describes something very far away.
      await _pump(
        tester,
        _Settings(view: _view(have: 380, needed: 400, reviews: 12, cards: 4)),
      );

      expect(
        find.textContaining('fitted after 20 more reviews'),
        findsOneWidget,
      );
      expect(find.textContaining('rest of your model'), findsNothing);
    });

    testWidgets('a reader short of both is told the reviews and the cards', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        _Settings(view: _view(have: 400, needed: 400, reviews: 260, cards: 22)),
      );

      expect(
        find.textContaining('after 140 more reviews, across at least 40 cards'),
        findsOneWidget,
      );
    });

    testWidgets('but a reader short only of cards is told to stop grinding', (
      WidgetTester tester,
    ) async {
      // **The case that matters, and the one a single count would get wrong.**
      // A review chain stops at its cap, so more answers on the same cards
      // stop being more evidence — somebody working thirty cards can answer
      // them for a year and never arrive. "Keep going" would be false advice
      // with a number attached, which is the worst kind.
      await _pump(
        tester,
        _Settings(view: _view(have: 400, needed: 400, reviews: 640, cards: 30)),
      );

      expect(
        find.textContaining('working on 40 cards rather than 30'),
        findsOneWidget,
      );
      expect(
        find.textContaining('variety more than repetition'),
        findsOneWidget,
      );
      expect(
        find.textContaining('more reviews'),
        findsNothing,
        reason: 'reviewing more would not get them there',
      );
    });

    testWidgets('and a reader short only of reviews is simply told how many', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        _Settings(view: _view(have: 400, needed: 400, reviews: 399, cards: 60)),
      );

      expect(find.textContaining('after 1 more review.'), findsOneWidget);
      expect(find.textContaining('cards'), findsNothing);
    });

    testWidgets('once it is fitted the line goes, with nothing in its place', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        _Settings(view: _view(have: 400, needed: 400, reviews: 900, cards: 80)),
      );
      expect(find.textContaining('rest of your model'), findsNothing);
    });

    testWidgets('a reader who switched adapting off is told none of it', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        _Settings(
          view: _view(
            have: 400,
            needed: 400,
            adapting: false,
            reviews: 260,
            cards: 22,
          ),
        ),
      );
      expect(find.textContaining('rest of your model'), findsNothing);
    });
  });

  group('what the core says about the whole model', () {
    test('ready is read from the core and never re-derived', () {
      // A surface that computed the comparison again would eventually disagree
      // with the thing that actually decides, and the disagreement would look
      // like a bug in the schedule rather than in a screen.
      final WeightFitView said = WeightFitView.parse(
        '{"reviews":9000,"cards":9000,"reviews_needed":400,'
        '"cards_needed":40,"ready":false}',
      );
      expect(said.ready, isFalse);
    });

    test('a core that says nothing is not ready, rather than ready', () {
      expect(WeightFitView.parse('{}').ready, isFalse);
      expect(WeightFitView.none.ready, isFalse);
    });

    test('needing variety is not the same as needing more of the same', () {
      final WeightFitView grinding = WeightFitView.parse(
        '{"reviews":640,"cards":30,"reviews_needed":400,'
        '"cards_needed":40,"ready":false}',
      );
      expect(grinding.needsMoreCards, isTrue);
      expect(grinding.moreReviews, 0);
      expect(grinding.moreCards, 10);

      final WeightFitView early = WeightFitView.parse(
        '{"reviews":100,"cards":30,"reviews_needed":400,'
        '"cards_needed":40,"ready":false}',
      );
      expect(
        early.needsMoreCards,
        isFalse,
        reason: 'reviewing more still helps',
      );
    });
  });
}

CoreView _view({
  required int have,
  required int needed,
  bool adapting = true,
  int reviews = 0,
  int cards = 0,
  int reviewsNeeded = 400,
  int cardsNeeded = 40,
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
  weightFit: WeightFitView.parse(
    '{"reviews":$reviews,"cards":$cards,"reviews_needed":$reviewsNeeded,'
    '"cards_needed":$cardsNeeded,'
    '"ready":${reviews >= reviewsNeeded && cards >= cardsNeeded}}',
  ),
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: SettingsHost(
        child: Chrome(palette: Palette.dark, child: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Settings' *Assistant* room, where the plan's fit is told, its body in a
/// scroll view.
class _Settings extends StatelessWidget {
  const _Settings({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SettingsGroupBody(group: SettingsGroup.assistant, view: view),
  );
}
