/// What the camera cannot tell you about a review session.
///
/// The camera (`test/shots/shots.dart`) is the better instrument for layout —
/// every layout bug this project has had was invisible to an assertion and
/// obvious in a photograph. But it shoots three type sizes, and **the sizes
/// between them are where this screen breaks**: the grade row goes from four
/// columns to 2×2 at a threshold nothing photographs, and a word that no longer
/// fits does not overflow and does not throw. It ellipsises, quietly, and looks
/// like a design choice.
///
/// So these are the things worth asserting rather than photographing:
///
/// - **Nothing is ever truncated**, at any type size a reader can choose, on the
///   narrowest phone the design supports.
/// - **The intervals under the grades are the core's**, paired with the grade
///   that earned them, so an off-by-one in `grade` fails here instead of drawing
///   four plausible numbers and corrupting every future interval.
/// - **A session that opens with nothing due unmounts cleanly**, which it did
///   not until 3 Sep 2026.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/review.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// 360×800 — the width that breaks things. Four grade columns, a word and an
/// interval all run out of slack here and nowhere wider.
const Size narrowest = Size(360, 800);

/// Type sizes a reader can land on between the design's floor and its ceiling.
/// **Denser than the camera on purpose:** the threshold this screen switches at
/// sits between two of the three sizes the camera shoots.
const List<double> everyScale = [
  0.85,
  1.0,
  1.1,
  1.2,
  1.25,
  1.3,
  1.34,
  1.35,
  1.4,
  1.6,
  1.8,
  2.0,
];

/// The four grades, in the order the row draws them and the order the model
/// numbers them.
const List<String> gradeWords = ['Again', 'Hard', 'Good', 'Easy'];

void main() {
  setUpAll(loadShippedFonts);

  final Map<String, dynamic> weekIn =
      jsonDecode(File('test/fixtures/week-in.json').readAsStringSync())
          as Map<String, dynamic>;
  final List<DueCard> queue = DueCard.parseAll(jsonEncode(weekIn['dueCards']));
  final Map<String, String> titles = parseTitles(jsonEncode(weekIn['titles']));

  test(
    'the fixture is a real queue, so the rest of this file means something',
    () {
      expect(queue, isNotEmpty);
      expect(queue.first.prompt, isNotEmpty);
      expect(queue.first.answer, isNotEmpty);
      // Four grades, four answers from the model. A card carrying fewer would
      // draw a grade with no interval under it and nothing would fail.
      expect(queue.first.schedule.map((GradeOutcome o) => o.grade), [
        1,
        2,
        3,
        4,
      ]);
    },
  );

  testWidgets('no word in a review session is ever truncated', (
    WidgetTester tester,
  ) async {
    for (final double scale in everyScale) {
      for (final bool revealed in [false, true]) {
        await _open(tester, scale: scale, queue: queue, titles: titles);
        if (revealed) {
          await tester.tap(find.text('Show answer'));
          await tester.pumpAndSettle();
        }
        expect(
          _truncated(tester),
          isEmpty,
          reason:
              'clipped at ${(scale * 100).round()}% type, '
              '${revealed ? 'answer shown' : 'question only'}',
        );
      }
    }
  });

  testWidgets('the grade row stacks before the words stop fitting', (
    WidgetTester tester,
  ) async {
    // The threshold is a guess about the text scaler rather than a measurement
    // of the word, which `docs/known-traps.md` warns about under "A width
    // threshold has to measure the word, not the column" — so the margin is the
    // thing that has to be checked. `Again` is the longest of the four.
    double? worstSlack;
    for (final double scale in everyScale) {
      await _open(tester, scale: scale, queue: queue, titles: titles);
      await tester.tap(find.text('Show answer'));
      await tester.pumpAndSettle();

      final double word = tester.getSize(find.text('Again')).width;
      final double tile = tester
          .getSize(
            find
                .ancestor(
                  of: find.text('Again'),
                  matching: find.byType(Container),
                )
                .first,
          )
          .width;
      // 6pt of horizontal padding each side, from `_GradeButton`.
      final double slack = (tile - 12) - word;
      expect(
        slack,
        greaterThan(0),
        reason: 'Again does not fit its tile at ${(scale * 100).round()}%',
      );
      if (worstSlack == null || slack < worstSlack) worstSlack = slack;
    }
    // A margin, not a coincidence. If this ever fails the threshold is riding
    // the edge, and the row should go back to measuring the rendered word.
    expect(worstSlack, greaterThan(4));
  });

  testWidgets('every interval under a grade comes from the core', (
    WidgetTester tester,
  ) async {
    await _open(tester, scale: 1.0, queue: queue, titles: titles);
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();

    final DueCard card = queue.first;
    for (int grade = 1; grade <= 4; grade++) {
      final GradeOutcome outcome = card.schedule.firstWhere(
        (GradeOutcome o) => o.grade == grade,
      );
      final String expected = humanInterval(outcome.intervalDays);
      expect(
        find.descendant(
          of: find
              .ancestor(
                of: find.text(gradeWords[grade - 1]),
                matching: find.byType(Column),
              )
              .first,
          matching: find.text(expected),
        ),
        findsOneWidget,
        reason:
            'grade $grade should read "$expected" — '
            '${outcome.intervalDays} days, from the core',
      );
    }
  });

  testWidgets('the concept above the question is a title, not an id', (
    WidgetTester tester,
  ) async {
    // The lexicon (ADR-0026) answers this, and its absence reads as a
    // legitimate value: an unnamed concept draws its own id and nothing fails.
    await _open(tester, scale: 1.0, queue: queue, titles: titles);
    final String id = queue.first.concept;
    expect(
      find.text(id),
      findsNothing,
      reason: 'a raw concept id is on screen',
    );
    expect(find.text(titles[id]!), findsOneWidget);
  });

  testWidgets(
    'the count says how many are left, and moves on as cards are graded',
    (WidgetTester tester) async {
      // Counted in cards, not a bar (ADR-0054), and since M6 in words, as the
      // redo drawing has it. The grey line before the ticks drew nothing at
      // all until 3 Sep 2026, so the assertion is on words that cannot be
      // present and invisible.
      await _open(tester, scale: 1.0, queue: queue, titles: titles);

      expect(find.text('${queue.length} left'), findsOneWidget);

      await tester.tap(find.text('Show answer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Good'));
      await tester.pumpAndSettle();

      expect(find.text('${queue.length - 1} left'), findsOneWidget);
    },
  );

  testWidgets('a tap on the card turns it, as Show answer does', (
    WidgetTester tester,
  ) async {
    await _open(tester, scale: 1.0, queue: queue, titles: titles);
    await tester.tap(find.text(queue.first.prompt));
    await tester.pumpAndSettle();
    expect(find.text('Show answer'), findsNothing);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text(queue.first.answer), findsOneWidget);
  });

  testWidgets('a run pauses the session, and keeping going carries on', (
    WidgetTester tester,
  ) async {
    // ADR-0056: a run is a size, not a wall. After it the session stops to
    // ask, keeping going is one tap, and the queue picks up where it paused.
    expect(
      queue.length,
      greaterThan(2),
      reason: 'a run shorter than the queue',
    );
    await _open(tester, scale: 1.0, queue: queue, titles: titles, run: 2);

    for (int i = 0; i < 2; i++) {
      await tester.tap(find.text('Show answer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Good'));
      await tester.pumpAndSettle();
    }
    expect(find.text('That is a run.'), findsOneWidget);
    expect(
      find.text('Show answer'),
      findsNothing,
      reason: 'paused, not asking',
    );

    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();

    expect(find.text('Show answer'), findsOneWidget);
    expect(find.text('${queue.length - 2} left'), findsOneWidget);
  });

  testWidgets(
    'a card made from a note says so on its answer side, and opens it',
    (WidgetTester tester) async {
      // ADR-0117 §6. Built from the literal shape `due_cards` sends.
      final Map<String, dynamic> row = Map<String, dynamic>.of(
        (weekIn['dueCards'] as List<dynamic>).first as Map<String, dynamic>,
      )..['from_note'] = <String, dynamic>{'note': 'n-1', 'title': 'Ratios'};
      final List<DueCard> mine = DueCard.parseAll(jsonEncode(<Object>[row]));
      expect(mine.single.fromNote?.note, 'n-1');

      final List<WidgetBuilder> pushed = <WidgetBuilder>[];
      await _open(
        tester,
        scale: 1.0,
        queue: mine,
        titles: titles,
        pushed: pushed,
      );
      // **Not before the reveal**: a note's title can be the answer.
      expect(find.text('From your note Ratios'), findsNothing);

      await tester.tap(find.text('Show answer'));
      await tester.pumpAndSettle();
      expect(find.text('From your note Ratios'), findsOneWidget);

      await tester.tap(find.text('From your note Ratios'));
      await tester.pump();
      expect(pushed, hasLength(1), reason: 'the note, as a sheet over Review');
      // Still the same card, still turned over.
      expect(find.text('Show answer'), findsNothing);
    },
  );

  testWidgets('a card nobody made from a note says nothing about notes', (
    WidgetTester tester,
  ) async {
    expect(queue.first.fromNote, isNull);
    await _open(tester, scale: 1.0, queue: queue, titles: titles);
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('note of yours'), findsNothing);
    expect(find.textContaining('From your note'), findsNothing);
  });

  testWidgets('a session with nothing due says so and unmounts clean', (
    WidgetTester tester,
  ) async {
    // The one path that never touches either animation controller. It threw on
    // unmount until 3 Sep 2026, because a `late final` controller was created
    // for the first time in `dispose()` — see `docs/known-traps.md`.
    await _open(tester, scale: 1.0, queue: const [], titles: titles);
    expect(find.text('Nothing is due.'), findsOneWidget);
    expect(find.text('Show answer'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}

/// Puts a fresh review session on a narrow phone at one type size.
///
/// **Fresh: `pumpWidget` reuses the element tree when the widget types match**,
/// so without a new key a revealed answer stays revealed into the next case and
/// a sweep quietly stops testing what it says it does. The camera has the same
/// line in it for the same reason.
Future<void> _open(
  WidgetTester tester, {
  required double scale,
  required List<DueCard> queue,
  required Map<String, String> titles,
  int? run,
  List<WidgetBuilder>? pushed,
}) async {
  await tester.binding.setSurfaceSize(narrowest);
  addTearDown(() => tester.binding.setSurfaceSize(null));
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
          palette: Palette.light,
          child: ShellScope(
            go: (Dest _) {},
            pushSheet: (WidgetBuilder b) => pushed?.add(b),
            dismissTop: () => false,
            claimBack: (bool Function() _) {},
            releaseBack: (bool Function() _) {},
            child: KeyedSubtree(
              key: UniqueKey(),
              child: Review(
                previewCards: queue,
                previewTitles: titles,
                previewNodes: const [],
                run: run,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Every string on screen that did not fit the box it was given.
///
/// `maxLines: 1` with `TextOverflow.ellipsis` is this app's rule for a row title
/// and an interval, and it means a word that no longer fits **does not overflow
/// and does not throw** — it renders as `Agai…`, which looks deliberate. An
/// assertion on the render tree is the only thing that catches it.
List<String> _truncated(WidgetTester tester) {
  final List<String> clipped = [];
  for (final Element e in find.byType(Text).evaluate()) {
    final RenderObject? ro = e.renderObject;
    final RenderParagraph? rp = ro is RenderParagraph
        ? ro
        : (ro?.parent is RenderParagraph
              ? ro!.parent as RenderParagraph
              : null);
    if (rp != null && rp.didExceedMaxLines) {
      clipped.add('"${(e.widget as Text).data}"');
    }
  }
  return clipped;
}
