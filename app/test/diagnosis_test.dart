/// The sentence this product exists to say, on a screen.
///
/// `Session::diagnose` has computed *you are not failing this, you never learned
/// the thing under it* since the beginning. It was exported to WASM and **never
/// put on the FFI**, so the phone could not ask; and no surface drew it. This
/// file is the guard on both halves of that being fixed.
///
/// Every answer below is a **literal core answer** in the shape
/// `brain_diagnose` returns, not a mock, because the bug class this has is the
/// surface and the core disagreeing about a field name — which reads as a
/// screen that is simply always empty.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/design/type.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// Exactly what the core answers for a reader failing one card with a cold
/// prerequisite under it.
const String _missingFoundation =
    '[{"card":"k-bayes","concept":"quant/stats/bayes","lapses":4,'
    '"missing":["quant/stats/conditional"],"verdict":"missing_foundation"}]';

/// The same reader, failing something with nothing missing underneath.
const String _needsRepetition =
    '[{"card":"k-bayes","concept":"quant/stats/bayes","lapses":4,'
    '"missing":[],"verdict":"needs_repetition"}]';

void main() {
  setUpAll(loadShippedFonts);

  test('a diagnosis parses every field the core sends', () {
    final List<Diagnosis> found = Diagnosis.parseAll(_missingFoundation);
    expect(found, hasLength(1));
    expect(found.first.card, 'k-bayes');
    expect(found.first.concept, 'quant/stats/bayes');
    // `lapses` is a whole number in the JSON, so it decodes as `int`. A bare
    // `as double?` on it is the single most common cause of a grey screen in
    // this app, and this is the assertion that would catch it.
    expect(found.first.lapses, 4);
    expect(found.first.missing, <String>['quant/stats/conditional']);
    expect(found.first.isMissingFoundation, isTrue);
  });

  test('an empty answer is a legitimate one', () {
    expect(Diagnosis.parseAll('[]'), isEmpty);
  });

  test('only a missing foundation is actionable', () {
    expect(
      Diagnosis.parseAll(_needsRepetition).first.isMissingFoundation,
      isFalse,
      reason:
          'needs_repetition is what the review queue is already for; saying it '
          'out loud is telling somebody they are bad at something',
    );
  });

  testWidgets('the missing foundation is named on Today', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _view(_missingFoundation));

    expect(find.text('You keep missing Bayes theorem.'), findsOneWidget);
    expect(
      find.text('It stands on something you have not learned yet.'),
      findsOneWidget,
    );
    // **The name, not a count.** A number here would be the app knowing what is
    // wrong and not saying.
    expect(find.text('Conditional probability'), findsOneWidget);
  });

  testWidgets('the diagnosis takes the display voice, and takes it alone', (
    WidgetTester tester,
  ) async {
    // **One serif voice per screen.** Today used to set the queue length as the
    // hero and the diagnosis two hundred points below it in the same face at a
    // smaller size, so the screen opened with a card count — which every
    // flashcard app has shown since 2006 — and buried the one sentence nothing
    // else on the market can say.
    //
    // Asserting on the *face* rather than on a size, because a size is a number
    // somebody will nudge and a second serif block is the actual defect.
    await _pump(tester, _view(_missingFoundation));

    final Iterable<Text> serif = tester
        .widgetList<Text>(find.byType(Text))
        .where(
          (Text t) =>
              t.style?.fontFamily == serifFamily &&
              (t.style?.fontSize ?? 0) >= 30,
        );

    // Section headings are serif too since ADR-0159, at the title size; the
    // display voice is the one set at the hero's size.
    expect(
      serif.map((Text t) => t.data).toList(),
      <String>['You keep missing Bayes theorem.'],
      reason: 'the finding is the only thing on Today set in the display face',
    );
    // And the count it displaced is still said exactly once, on the capsule
    // that acts on it, rather than being dropped along with the headline.
    expect(find.textContaining('10 cards ·'), findsOneWidget);
  });

  testWidgets('with nothing to diagnose, the voice returns to the core', (
    WidgetTester tester,
  ) async {
    // The other half of the same rule: on a day the core has no finding, the
    // hero is the core's own headline, still exactly one serif block, and
    // nothing on the screen has composed a sentence of its own.
    await _pump(tester, _view(_needsRepetition));

    final Iterable<Text> serif = tester
        .widgetList<Text>(find.byType(Text))
        .where(
          (Text t) =>
              t.style?.fontFamily == serifFamily &&
              (t.style?.fontSize ?? 0) >= 30,
        );

    expect(serif.map((Text t) => t.data).toList(), <String>['10 cards due.']);
    // The capsule does not repeat what the headline just said.
    expect(find.textContaining('10 cards ·'), findsNothing);
  });

  testWidgets('a reader who is not struggling is told nothing', (
    WidgetTester tester,
  ) async {
    // The screen must be *absent*, not empty. A heading with nothing under it
    // is a hole advertised, and this is the state almost every reader is in
    // almost every day.
    await _pump(tester, _view('[]'));
    expect(find.textContaining('You keep missing'), findsNothing);

    await _pump(tester, _view(_needsRepetition));
    expect(
      find.textContaining('You keep missing'),
      findsNothing,
      reason: 'needs_repetition has nowhere to send anybody',
    );
  });

  testWidgets('Next does not repeat what the diagnosis just named', (
    WidgetTester tester,
  ) async {
    // One screen said "Factors and multiples" twice and "Integers" twice, in
    // adjacent blocks. It reads as a bug, and it spends the most valuable space
    // on the screen repeating what the reader was just told.
    await _pump(
      tester,
      _view(
        _missingFoundation,
        next: <String>[
          'quant/stats/bayes',
          'quant/stats/conditional',
          'quant/arithmetic/primes',
        ],
      ),
    );

    // The foundation is a row in the diagnosis. Without the filter it is also a
    // row in Next, and **findsOneWidget is the whole assertion** — the failure
    // this guards against is the same name drawn twice, not drawn zero times.
    expect(find.text('Conditional probability'), findsOneWidget);
    // The concept being failed is named in the headline sentence, so it must
    // not also appear as a row of its own.
    expect(find.text('You keep missing Bayes theorem.'), findsOneWidget);
    expect(find.text('Bayes theorem'), findsNothing, reason: 'not a row too');
    // What the diagnosis did not mention survives.
    expect(find.text('Prime numbers'), findsOneWidget);
  });

  testWidgets('Next does not repeat what the headline just named', (
    WidgetTester tester,
  ) async {
    // **The first morning, and no camera had ever seen it.** Day one has no
    // diagnosis to lead with, so Today leads with the gateway - "Integers next:
    // 38 other topics build on it" - and the first row of `Next` was "Integers,
    // opens 38". The same fact, in the two most expensive places on the screen,
    // for every reader on the day they arrive.
    await _pump(
      tester,
      _view(
        '[]',
        headlineConcept: 'quant/stats/bayes',
        next: <String>['quant/stats/bayes', 'quant/arithmetic/primes'],
      ),
    );

    expect(
      find.text('Bayes theorem next: 38 other topics build on it.'),
      findsOneWidget,
    );
    expect(
      find.text('Bayes theorem'),
      findsNothing,
      reason: 'the headline already named it',
    );
    expect(find.text('Prime numbers'), findsOneWidget, reason: 'untouched');
  });

  testWidgets('a headline that names nothing takes no row away', (
    WidgetTester tester,
  ) async {
    // The half that rots quietly: a filter keyed on a field the core leaves
    // null on most days would delete a real row on most days.
    await _pump(
      tester,
      _view(
        '[]',
        next: <String>['quant/stats/bayes', 'quant/arithmetic/primes'],
      ),
    );
    expect(find.text('Bayes theorem'), findsOneWidget);
    expect(find.text('Prime numbers'), findsOneWidget);
  });

  testWidgets('with no diagnosis, Next is whatever the core said', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _view(
        '[]',
        next: <String>['quant/stats/bayes', 'quant/arithmetic/primes'],
      ),
    );
    // Nothing to reconcile, so the list is the core's, untouched.
    expect(find.text('Bayes theorem'), findsOneWidget);
    expect(find.text('Prime numbers'), findsOneWidget);
  });

  testWidgets('tapping the foundation aims the map at it', (
    WidgetTester tester,
  ) async {
    // The row is the only thing in the app that hands a concept to another
    // destination, and neither a golden nor an analyzer run can tell whether it
    // actually does — a row that draws perfectly and sets nothing looks
    // identical.
    final ValueNotifier<String?> target = ValueNotifier<String?>(null);
    addTearDown(target.dispose);
    bool opened = false;

    await _pump(
      tester,
      _view(_missingFoundation),
      target: target,
      onOpenMap: () => opened = true,
    );

    await tester.tap(find.text('Conditional probability'));
    await tester.pump();

    expect(target.value, 'quant/stats/conditional');
    expect(opened, isTrue, reason: 'and it goes there');
  });

  testWidgets('with no map to open, the row still leads somewhere', (
    WidgetTester tester,
  ) async {
    // The Atlas arrives at rung 4. Before then the row must not offer a journey
    // it cannot make — "nothing is drawn locked" applies to affordances too.
    await _pump(tester, _view(_missingFoundation), onOpenMap: null);
    expect(find.textContaining('show on the map'), findsNothing);
    // `textContaining`, not `text`: the temperature word now shares its line
    // with the pip that colours it, and a `WidgetSpan` puts an object
    // replacement character in front of the string an exact finder compares
    // against. The assertion that matters is unchanged — the word is drawn,
    // because colour never travels alone (I-35).
    expect(find.textContaining('Unlit'), findsWidgets);
  });
}

Future<void> _pump(
  WidgetTester tester,
  CoreView view, {
  ValueNotifier<String?>? target,
  VoidCallback? onOpenMap = _noop,
}) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final ValueNotifier<String?> channel = target ?? ValueNotifier<String?>(null);
  if (target == null) addTearDown(channel.dispose);

  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Chrome(
        palette: Palette.dark,
        child: SettingsHost(
          child: MapTarget(
            target: channel,
            child: KeyedSubtree(
              key: UniqueKey(),
              child: Today(view: view, onOpenMap: onOpenMap, onReview: _noop),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void _noop() {}

/// A reader a week in, with the diagnosis the core would give them.
///
/// The titles are the lexicon's, so the screen is asserted against the words a
/// reader actually sees rather than against ids.
CoreView _view(
  String diagnoses, {
  List<String> next = const <String>[],
  String? headlineConcept,
}) => CoreView(
  // The census is an object keyed by temperature, not an array — the shape the
  // core actually sends, read off `TodayView.parse` rather than guessed.
  today: TodayView.parse(
    headlineConcept == null
        ? '{"headline":"10 cards due.","due_cards":10,'
              '"census":{"cooling":1,"unlit":40},'
              '"next_to_learn":${jsonEncode(next)}}'
        // The gateway headline, in the shape the core sends it: the sentence,
        // its kind, and the concept it is about.
        : '{"headline":"Bayes theorem next: 38 other topics build on it.",'
              '"headline_kind":"next",'
              '"headline_concept":${jsonEncode(headlineConcept)},'
              '"due_cards":10,"census":{"cooling":1,"unlit":40},'
              '"next_to_learn":${jsonEncode(next)}}',
  ),
  exams: const <ExamStanding>[],
  nodes: MapNode.parseAll(
    '[{"id":"quant/stats/bayes","state":"cooling","recall":0.3}]',
  ),
  roadmap: RoadmapView.parse('{}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{
    'quant/stats/bayes': 'Bayes theorem',
    'quant/stats/conditional': 'Conditional probability',
    'quant/arithmetic/primes': 'Prime numbers',
  },
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  diagnoses: Diagnosis.parseAll(diagnoses),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  // Off the default Today since ADR-0158; on here, as a reader would
  // switch it on in What Today shows.
  composition: const CompositionView(
    bands: <String>['noticed', 'missing', 'day', 'asked', 'next'],
    isDefault: false,
    offerable: <BandChoice>[],
  ),
);
