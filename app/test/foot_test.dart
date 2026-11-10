/// The foot of Today: the one fill, the one door, and the room above them.
///
/// Two things went wrong here at once on 21 Sep 2026, and neither was visible
/// to any assertion in this project:
///
/// 1. **The verb lost its last letters.** The capture key (ADR-0074) is a
///    square of the capsule's own height, so at 200% on a 360pt phone it takes
///    104 points out of the row and left the capsule about 160 for *Begin
///    review*. It drew **"Begin re…"** — on the primary action of the first
///    screen, which is the one thing [Capsule] says out loud must never
///    happen. A golden caught it; nothing else could.
///
/// 2. **The list reserved a row and the foot drew two.** Fixing (1) by
///    stacking makes the foot twice as tall, and the bottom padding above it
///    was the constant `52 * drawScale + 40` — one object. A list that
///    reserves less than the foot covers buries its own last row with nowhere
///    left to scroll, and that is *also* invisible to a camera, because a
///    photograph does not scroll.
///
/// So both halves are pinned: the word fits the thing it is drawn in, and the
/// content comes clear of the thing drawn over it. The shape of the first test
/// is deliberately the grade row's in `review_test.dart` — the same defect,
/// the same phone, and `docs/known-traps.md` says the same thing about both:
/// **a width threshold measures the word, not the column.**
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/instrument.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// 360×800 — the narrowest phone the design supports, and the width that
/// breaks things. The same surface `review_test.dart` uses, for the same
/// reason.
const Size narrowest = Size(360, 800);

/// The three the camera shoots. 200% is the one that bites; 85% is here so a
/// fix that only works at the top of the range cannot pass.
const List<double> everyScale = <double>[0.85, 1.0, 2.0];

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('the verb keeps its last letters at every size', (
    WidgetTester tester,
  ) async {
    double? worstSlack;
    for (final double scale in everyScale) {
      await _pump(tester, scale: scale);

      final Finder verb = find.text('Begin review');
      expect(verb, findsOneWidget, reason: 'no capsule at ${_pc(scale)}');

      final double word = tester.getSize(verb).width;
      final double capsule = tester
          .getSize(find.byType(Capsule).first)
          .width;
      final double slack = (capsule - Capsule.pad * 2) - word;

      expect(
        slack,
        greaterThan(0),
        reason: 'Begin review does not fit its capsule at ${_pc(scale)}',
      );
      if (worstSlack == null || slack < worstSlack) worstSlack = slack;
    }
    // A margin rather than a coincidence, exactly as the grade row keeps one.
    // If this ever rides the edge, the foot is deciding by something other
    // than the rendered word again.
    expect(worstSlack, greaterThan(4));
  });

  testWidgets('the last row comes clear of the foot at every size', (
    WidgetTester tester,
  ) async {
    for (final double scale in everyScale) {
      await _pump(tester, scale: scale);

      // All the way to the end. `BouncingScrollPhysics` settles back to the
      // maximum extent, so this is the furthest a reader can get.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();

      final Finder last = find.text('Lenses and focus');
      expect(last, findsOneWidget, reason: 'no last row at ${_pc(scale)}');

      expect(
        tester.getRect(last).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(CapsuleFoot)).top),
        reason:
            'the last row is still under the foot at ${_pc(scale)}, with '
            'nowhere left to scroll',
      );
    }
  });
}

String _pc(double scale) => '${(scale * 100).round()}%';

/// Today at [scale] on the narrowest phone, with a queue so the capsule is
/// drawn, and with **one band** so the last row on the screen is a known
/// string rather than whatever the default composition happens to end on.
Future<void> _pump(WidgetTester tester, {required double scale}) async {
  await tester.binding.setSurfaceSize(narrowest);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final ValueNotifier<String?> channel = ValueNotifier<String?>(null);
  addTearDown(channel.dispose);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: narrowest,
        devicePixelRatio: 1,
        textScaler: TextScaler.linear(scale),
        padding: const EdgeInsets.only(top: 24),
        viewPadding: const EdgeInsets.only(top: 24),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.dark,
          child: SettingsHost(
            child: MapTarget(
              target: channel,
              child: KeyedSubtree(
                key: UniqueKey(),
                child: Today(
                  view: _view,
                  onOpenMap: _noop,
                  onReview: _noop,
                  now: DateTime(2026, 9, 10),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _noop() {}

/// A reader with ten cards due and one thing to learn next.
final CoreView _view = CoreView(
  today: TodayView.parse(
    '{"headline":"Integers next: 38 concepts stand on it.",'
    '"headline_kind":"next","due_cards":10,"due_minutes":5,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,'
    '"next_to_learn":["world/light/lenses"],'
    '"census":{"unlit":41},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{'world/light/lenses': 'Lenses and focus'},
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  composition: const CompositionView(
    bands: <String>['next'],
    isDefault: false,
    offerable: <BandChoice>[],
  ),
);
