/// The roadmap picker, which is the first screen and the widest choice.
///
/// Twenty-nine roadmaps ship with a `blurb` the curator wrote for exactly one
/// moment — somebody deciding which of them they want — and until 6 Sep 2026 no
/// screen read a single one of them (ADR-0041). These are the guards on that
/// staying true, and on the search that now reaches into them.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/arrival.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// Thirteen roadmaps, in the shape `brain_exams` answers.
///
/// **Thirteen and not four**, because the search field only appears above
/// `_searchAbove` — twelve — and half of this file is about the search. A
/// fixture that is one short of the threshold is a fixture that silently tests
/// a different screen.
String _examsJson() {
  final List<String> rows = <String>[
    '{"id":"dsa","concepts":18,"chosen":false,"shares":0}',
    '{"id":"gmat","concepts":41,"chosen":false,"shares":0}',
    '{"id":"writing","concepts":7,"chosen":false,"shares":0}',
    '{"id":"quiet","concepts":3,"chosen":false,"shares":0}',
    for (int i = 0; i < 9; i++)
      '{"id":"filler-$i","concepts":5,"chosen":false,"shares":0}',
  ];
  return '[${rows.join(',')}]';
}

final Map<String, String> _names = <String, String>{
  for (int i = 0; i < 9; i++) 'filler-$i': 'Filler $i',
  'dsa': 'Theory of DSA',
  'gmat': 'GMAT Focus',
  'writing': 'Writing well',
  'quiet': 'Unnamed thing',
};

const Map<String, String> _groups = <String, String>{
  'dsa': 'Systems',
  'gmat': 'Exams',
  'writing': 'Craft',
  'quiet': 'Craft',
};

/// `quiet` deliberately has none, which is a state the content can be in.
const Map<String, String> _blurbs = <String, String>{
  'dsa': 'structures, algorithms and what they cost',
  'gmat': 'quant reasoning, no geometry',
  'writing': 'sentences that survive being read once',
};

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('a roadmap says what it is, not how big its file is', (
    WidgetTester tester,
  ) async {
    await _pump(tester);

    // The curator's line, on the row.
    expect(
      find.text('structures, algorithms and what they cost'),
      findsOneWidget,
    );
    // And the count is still there, as a figure rather than as the sentence.
    expect(find.text('18'), findsOneWidget);
    // **The old subtitle is gone.** It read `18 concepts` on every one of
    // twenty-nine rows, which is a wall of one fact nobody chooses on.
    expect(find.text('18 concepts'), findsNothing);
  });

  testWidgets('a roadmap with no blurb draws no second line', (
    WidgetTester tester,
  ) async {
    // An absent sentence is drawn as an absence. There is nothing an id could
    // stand in for here — a row is better with one line than with
    // `quiet` under it.
    await _pump(tester);
    expect(find.text('Unnamed thing'), findsOneWidget);
    expect(find.text('quiet'), findsNothing);
  });

  testWidgets('search reaches into the blurb, not just the name', (
    WidgetTester tester,
  ) async {
    // **The reason this matters:** somebody looking for "algorithms" wants
    // Theory of DSA, and no roadmap has that word in its name. Matching an
    // authored line is still an exact match on text a person wrote, so nothing
    // about it is a guess.
    await _pump(tester);

    await tester.enterText(find.byType(EditableText), 'algorithms');
    await tester.pump();

    expect(find.text('Theory of DSA'), findsOneWidget);
    expect(find.text('GMAT Focus'), findsNothing);
    expect(find.text('Writing well'), findsNothing);
  });

  testWidgets('search still matches a name', (WidgetTester tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(EditableText), 'writing');
    await tester.pump();
    expect(find.text('Writing well'), findsOneWidget);
    expect(find.text('Theory of DSA'), findsNothing);
  });

  testWidgets('a search that finds nothing says so in the reader\'s words', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    await tester.enterText(find.byType(EditableText), 'kayaking');
    await tester.pump();
    expect(find.text('Nothing here called "kayaking".'), findsOneWidget);
  });

  testWidgets('choosing a roadmap reports the id, not the name', (
    WidgetTester tester,
  ) async {
    String? chose;
    await _pump(tester, onChoose: (String id) => chose = id);

    await tester.tap(find.text('Theory of DSA'));
    await tester.pump();

    expect(chose, 'dsa', reason: 'the op carries the id the content authored');
  });

  testWidgets('following a path offers to start, and starting asks once', (
    WidgetTester tester,
  ) async {
    // ADR-0055 and ADR-0057 on one screen: a followed row says so, the capsule
    // says how much has been taken on, and pressing it asks the first-start
    // question — recording nothing until the reader answers.
    bool? answered;
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.dark,
          child: Arrival(
            exams: ExamStanding.parseAll(
              _examsJson().replaceFirst(
                '"id":"gmat","concepts":41,"chosen":false',
                '"id":"gmat","concepts":41,"chosen":true',
              ),
            ),
            names: (String id) => _names[id] ?? id,
            groups: (String id) => _groups[id] ?? 'More',
            blurbs: (String id) => _blurbs[id] ?? '',
            onChoose: (_) {},
            inScope: 41,
            onStart: (bool yes) => answered = yes,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Following'), findsOneWidget);
    expect(find.text('Following 1 · 41 concepts'), findsOneWidget);

    await tester.tap(find.text('Start with 1 path'));
    await tester.pump();
    expect(find.text('Let it learn from how you study?'), findsOneWidget);
    expect(answered, isNull, reason: 'nothing is recorded before an answer');

    await tester.tap(find.text('Not now'));
    await tester.pump();
    expect(answered, isFalse, reason: 'a "not now" is recorded as a decision');
  });

  testWidgets('the blurbs survive 200% type on the narrow phone', (
    WidgetTester tester,
  ) async {
    // 360 at 200% is where a two-line subtitle would clip if the row had a
    // fixed height. It does not — `AppRow` uses `minHeight` — and this is the
    // guard on that staying true now that a subline can wrap.
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: _tree(onChoose: (_) {}),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pump(
  WidgetTester tester, {
  ValueChanged<String>? onChoose,
}) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_tree(onChoose: onChoose ?? (_) {}));
  await tester.pump();
}

Widget _tree({required ValueChanged<String> onChoose}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Chrome(
    palette: Palette.dark,
    child: Arrival(
      exams: ExamStanding.parseAll(_examsJson()),
      names: (String id) => _names[id] ?? id,
      groups: (String id) => _groups[id] ?? 'More',
      // Empty for `quiet`, exactly as `CoreView.examBlurb` answers for a
      // roadmap whose bundle carries no sentence.
      blurbs: (String id) => _blurbs[id] ?? '',
      onChoose: onChoose,
    ),
  ),
);
