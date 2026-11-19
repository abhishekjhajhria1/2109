/// The moon in the picture of the path, and the season beside Today's date
/// (ADR-0092; the picture moved to Grow in ADR-0158).
///
/// Everything here is a claim the camera cannot check: that the moon's drawn
/// area *is* its share rather than only looking like it, that it moves when
/// the core's answer moves and at no other time, that a screen reader is told
/// what it is, that a zero is never said out loud, and that a season too long
/// for the line leaves it whole instead of losing its last word.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/scene.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/picture.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// The narrowest phone the design supports.
const Size narrowest = Size(360, 800);

void main() {
  setUpAll(loadShippedFonts);

  group('the answer', () {
    test('carries the share and the season, and neither is invented', () {
      final TodayView both = TodayView.parse(
        _today(recall: 0.25, season: 'White Dew'),
      );
      expect(both.recall, 0.25);
      expect(both.season, 'White Dew');

      // An older core, or no path: no moon and no season, not a zero and not
      // an empty string drawn beside the date.
      final TodayView older = TodayView.parse(_today());
      expect(older.recall, isNull);
      expect(older.season, isNull);
      expect(TodayView.parse(_today(season: '')).season, isNull);
    });

    test('a share out of range is held to the disc it is drawn on', () {
      expect(TodayView.parse(_today(recall: 1.4)).recall, 1.0);
      expect(TodayView.parse(_today(recall: -0.2)).recall, 0.0);
    });
  });

  test('the lit area is the share, not only the silhouette', () {
    // Sampled every half point across a 40pt disc - about 20,000 samples, so
    // the tolerance below is about the drawing and not the sampling. The
    // right half-disc less or plus half the terminator's ellipse has to come
    // out at the share, or 25% would be a shape that merely looks like a
    // quarter.
    const Offset c = Offset(50, 50);
    const double r = 40;
    for (final double lit in <double>[0.05, 0.11, 0.25, 0.5, 0.75, 0.9]) {
      final Path path = moonLit(c, r, lit);
      int inside = 0;
      int disc = 0;
      for (double x = c.dx - r; x <= c.dx + r; x += 0.5) {
        for (double y = c.dy - r; y <= c.dy + r; y += 0.5) {
          final Offset p = Offset(x, y);
          if ((p - c).distance > r) continue;
          disc++;
          if (path.contains(p)) inside++;
        }
      }
      expect(inside / disc, closeTo(lit, 0.015), reason: 'at $lit');
    }
    expect(moonLit(c, r, 0).getBounds().isEmpty, isTrue, reason: 'new moon');
    // Waxing, lit from the right as it is seen from India and Japan.
    expect(moonLit(c, r, 0.2).getBounds().center.dx, greaterThan(c.dx));
  });

  group('in the picture of the path', () {
    testWidgets('a moon is said, and its share is keyed in the legend', (
      WidgetTester tester,
    ) async {
      await _pump(tester, picture: true, _view(recall: 0.11));
      expect(
        find.bySemanticsLabel(RegExp(r'The moon is 11 percent lit')),
        findsOneWidget,
      );
      expect(find.text('11% RECALL'), findsOneWidget);
      expect(_moon(tester)?.lit, closeTo(0.11, 1e-9));
    });

    testWidgets('a listener hears the landscape first, and the moon last', (
      WidgetTester tester,
    ) async {
      await _pump(tester, picture: true, _view(recall: 0.11));
      // The picture is one node when it is a way in - one tap, to the
      // Atlas - so its parts are heard in order: where you are before how
      // much of it you hold.
      final String heard = tester
          .getSemantics(find.bySemanticsLabel(RegExp('The moon is')))
          .label;
      final int census = heard.indexOf('41 unlit');
      final int moon = heard.indexOf('The moon is');
      expect(census, isNonNegative, reason: heard);
      expect(moon, greaterThan(census), reason: heard);
    });

    testWidgets('a new moon is drawn and its zero is never said out loud', (
      WidgetTester tester,
    ) async {
      await _pump(tester, picture: true, _view(recall: 0));
      expect(_moon(tester), isNotNull, reason: 'day one still has a moon');
      expect(find.textContaining('RECALL'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('A new moon')), findsOneWidget);
    });

    testWidgets('with no answer there is no moon at all', (
      WidgetTester tester,
    ) async {
      await _pump(tester, picture: true, _view());
      expect(_moon(tester), isNull);
      expect(find.textContaining('RECALL'), findsNothing);
    });

    testWidgets('it moves when the answer moves, and only then', (
      WidgetTester tester,
    ) async {
      await _pump(tester, picture: true, _view(recall: 0.10));
      // The same answer again: a rebuild starts nothing.
      await _pump(tester, picture: true, _view(recall: 0.10), settle: false);
      expect(tester.hasRunningAnimations, isFalse);

      // A review raised it: it waxes over the census's time, not at once.
      await _pump(tester, picture: true, _view(recall: 0.30), settle: false);
      await tester.pump(const Duration(milliseconds: 120));
      final double mid = _moon(tester)!.lit;
      expect(mid, inExclusiveRange(0.10, 0.30));
      await tester.pumpAndSettle();
      expect(_moon(tester)!.lit, closeTo(0.30, 1e-9));
    });

    testWidgets('under Reduce Motion it is simply at the new share', (
      WidgetTester tester,
    ) async {
      await _pump(tester, picture: true, _view(recall: 0.10), still: true);
      await _pump(
        tester,
        picture: true,
        _view(recall: 0.30),
        still: true,
        settle: false,
      );
      await tester.pump();
      expect(_moon(tester)!.lit, closeTo(0.30, 1e-9));
    });
  });

  group('beside Today\'s date', () {
    testWidgets('the season stands beside the date when the line has room', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _view(season: 'White Dew'));
      expect(find.text('Thu 10 Sep · White Dew'), findsOneWidget);
      expect(find.text('GMAT Focus'), findsOneWidget);
    });

    testWidgets('a season with no room leaves whole, and the path stays', (
      WidgetTester tester,
    ) async {
      // The longest term there is, at the size that bites.
      await _pump(tester, _view(season: 'Awakening of Insects'), scale: 2.0);
      expect(find.text('Thu 10 Sep'), findsOneWidget);
      expect(find.textContaining('Awakening'), findsNothing);
      expect(find.text('GMAT Focus'), findsOneWidget);
    });

    testWidgets('whichever it draws, the season is never cut short', (
      WidgetTester tester,
    ) async {
      final List<double> drew = <double>[];
      for (final double scale in <double>[0.85, 1.0, 1.3, 2.0]) {
        await _pump(
          tester,
          _view(season: 'Awakening of Insects'),
          scale: scale,
        );
        final Iterable<Text> dated = tester
            .widgetList<Text>(find.textContaining('10 Sep'))
            .where((Text t) => (t.data ?? '').contains('Awakening'));
        for (final Text t in dated) {
          expect(t.data, 'Thu 10 Sep · Awakening of Insects');
          // Drawn whole: the painted line is no wider than the room it has.
          final RenderBox box = tester.renderObject(find.byWidget(t));
          expect(box.size.width, lessThanOrEqualTo(narrowest.width));
          drew.add(scale);
        }
      }
      // Not vacuous: the longest term does fit a 360pt line at the small
      // sizes, so the check above ran - and at 200% it does not.
      expect(drew, contains(0.85));
      expect(drew, isNot(contains(2.0)));
    });
  });
}

String _today({double? recall, String? season}) =>
    '{"headline":"Integers next: 38 other topics build on it.",'
    '"headline_kind":"next","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,'
    '"next_to_learn":[],"census":{"unlit":41},"exams":["gmat"],'
    '"offer":null,"concepts_known":0,"mastered":0'
    '${recall == null ? '' : ',"recall":$recall'}'
    '${season == null ? '' : ',"season":"$season"'}}';

CoreView _view({double? recall, String? season}) => CoreView(
  today: TodayView.parse(_today(recall: recall, season: season)),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{},
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{'gmat': 'GMAT Focus'},
  examGroups: const <String, String>{},
  composition: const CompositionView(
    bands: <String>['next'],
    isDefault: false,
    offerable: <BandChoice>[],
  ),
);

/// The moon the sky was last handed, or null when it was handed none.
Moon? _moon(WidgetTester tester) =>
    tester.widget<SceneCanvas>(find.byType(SceneCanvas)).moon;

/// Today, or the picture of the path, on the narrowest phone. **The same tree
/// every time** - no fresh key -
/// so a second pump is an update of the first, which is what a review
/// finishing looks like to the screen.
Future<void> _pump(
  WidgetTester tester,
  CoreView view, {
  bool picture = false,
  double scale = 1.0,
  bool still = false,
  bool settle = true,
}) async {
  await tester.binding.setSurfaceSize(narrowest);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: narrowest,
        devicePixelRatio: 1,
        textScaler: TextScaler.linear(scale),
        disableAnimations: still,
        padding: const EdgeInsets.only(top: 24),
        viewPadding: const EdgeInsets.only(top: 24),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: SettingsHost(
            child: MapTarget(
              target: _channel,
              child: picture
                  ? SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: PathPicture(view: view, onOpen: _noop),
                      ),
                    )
                  : Today(
                      view: view,
                      onOpenMap: _noop,
                      onReview: _noop,
                      now: DateTime(2026, 9, 10),
                    ),
            ),
          ),
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

final ValueNotifier<String?> _channel = ValueNotifier<String?>(null);

void _noop() {}
