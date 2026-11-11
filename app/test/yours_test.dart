/// What a reader adds, on the screens (ADR-0090).
///
/// A card of their own, a topic of their own, and the saves and notes that
/// speak of a concept. Every JSON answer below is a **literal answer from the
/// real core**, printed by
/// `cargo run -p brain-wire --example what_the_reader_adds` and pasted - for
/// the reason `notes_test.dart` gives: the failure this class of test catches
/// is the surface and the core disagreeing about a field name, which does not
/// look like a bug. It looks like a section that never appears.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/ai.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/kit.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/screens/you.dart';
import 'package:constellation/sheets/card.dart';
import 'package:constellation/sheets/yours.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// `brain_sources_of prob/bayes`: a saved page filed against it, and a note
/// that names it.
const String _sources =
    '{"concept":"prob/bayes","saved":[{"capture":"cap-1","title":"An '
    'intuitive guide to Bayes","url":"https://betterexplained.com/articles/'
    'bayes","kind":"article","saved_at":1757000000000}],"notes":[{"note":'
    '"note-1","title":null,"opening":"Bayes flips a likelihood. Three-set '
    'Venn next.","edited_at":1757000000000}]}';

/// `brain_source_counts` for the same log.
const String _counts =
    '{"prob/bayes":{"saved":1,"notes":1},"prob/conditional":{"saved":1,'
    '"notes":0},"yours/topics/three-set-venn-k1":{"saved":0,"notes":1}}';

/// `brain_yours`: one topic of the reader's own, holding one card.
const String _yours =
    '[{"concept":"yours/topics/three-set-venn-k1","title":"Three-set Venn",'
    '"since":1757000000000,"cards":1,"state":"unlit"}]';

/// `brain_concepts_in_note note-1`: a curated concept, and the reader's own
/// topic found in their own note by the name they gave it.
const String _named =
    '[{"concept":"prob/bayes","title":"Bayes\' theorem"},{"concept":'
    '"yours/topics/three-set-venn-k1","title":"Three-set Venn"}]';

/// The `cards` of `brain_ai_drafts`, as `Assistant.draft` hands them on.
const String _drafts =
    '{"concept":"prob/bayes","cards":[{"prompt":"Why does Bayes need a '
    'prior?","answer":"The evidence alone says how likely it is under each '
    'cause."}],"tokens_in":120,"tokens_out":40}';

void main() {
  setUpAll(loadShippedFonts);

  test('what speaks of a concept reads as saves and notes', () {
    final SourcesView sources = SourcesView.parse(_sources);
    expect(sources.saved.single.capture, 'cap-1');
    expect(sources.saved.single.name, 'An intuitive guide to Bayes');
    // **Null is not a title.** An untitled note is drawn by its opening line.
    expect(sources.notes.single.title, isNull);
    expect(
      sources.notes.single.name,
      'Bayes flips a likelihood. Three-set Venn next.',
    );
    expect(sources.isEmpty, isFalse);
  });

  test('counts arrive for every concept anything speaks of, and none else', () {
    final Map<String, SourceCount> counts = parseSourceCounts(_counts);
    expect(counts['prob/bayes']?.total, 2);
    expect(counts['prob/conditional']?.saved, 1);
    expect(counts['yours/topics/three-set-venn-k1']?.notes, 1);
    // Absent, not zero: a concept nothing speaks of has no entry at all.
    expect(counts.containsKey('prob/nothing'), isFalse);
  });

  test('a topic of your own reads with its cards and its warmth', () {
    final OwnConcept venn = OwnConcept.parseAll(_yours).single;
    expect(venn.title, 'Three-set Venn');
    expect(venn.cards, 1);
    expect(venn.heat, Heat.unlit);
    expect(isOwnConcept(venn.concept), isTrue);
    expect(isOwnConcept('prob/bayes'), isFalse);
  });

  test("a note's concepts include the reader's own topics", () {
    final List<NamedConcept> named = NamedConcept.parseAll(_named);
    expect(named.map((NamedConcept c) => c.title), <String>[
      "Bayes' theorem",
      'Three-set Venn',
    ]);
  });

  test('drafts read as prompt and answer, and a half-empty one is dropped', () {
    final Map<String, Object?> read = <String, Object?>{
      'cards': <Object?>[
        <String, Object?>{'prompt': 'Why?', 'answer': 'Because.'},
        <String, Object?>{'prompt': '', 'answer': 'orphan'},
      ],
    };
    expect(Draft.parseAll(read['cards']).single.prompt, 'Why?');
    expect(_drafts, contains('"cards"'));
  });

  testWidgets('You offers a topic of your own, and then lists them', (
    WidgetTester tester,
  ) async {
    await _pump(tester, You(view: _view()));
    expect(find.text('A topic of your own'), findsOneWidget);
    expect(
      find.text('For anything your roadmaps do not cover'),
      findsOneWidget,
    );

    await _pump(tester, You(view: _view(yours: _yours)));
    expect(find.text('Your own topics'), findsOneWidget);
    expect(find.text('1 topic'), findsOneWidget);
  });

  testWidgets('the list opens on each topic and on a new one', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      SingleChildScrollView(
        child: YoursSheet(view: _view(yours: _yours)),
      ),
    );
    expect(find.text('Three-set Venn'), findsOneWidget);
    // Unlit goes unsaid, as on every other row: the count is the line.
    expect(find.text('1 card'), findsOneWidget);
    expect(find.text('A new topic'), findsOneWidget);
  });

  testWidgets('a next step the reader has material on says so', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      MapTarget(
        target: ValueNotifier<String?>(null),
        child: Today(
          view: _view(next: 'prob/bayes', counts: _counts),
          onReview: () {},
          onOpenMap: () {},
        ),
      ),
    );
    expect(find.text("Bayes' theorem"), findsOneWidget);
    expect(find.textContaining('2 of yours on it'), findsOneWidget);
  });

  testWidgets('a card cannot be kept until it has a question and an answer', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      SingleChildScrollView(
        child: CardSheet(concept: 'prob/bayes', view: _view()),
      ),
    );
    expect(find.text('Keep this card'), findsOneWidget);
    expect(find.text('Needs a question'), findsOneWidget);
    // Opened from a concept, there is nothing to choose, so no chooser.
    expect(find.text('A topic of your own'), findsNothing);
    expect(find.text("Bayes' theorem"), findsOneWidget);

    await tester.enterText(find.byType(EditableText).at(0), 'Why a prior?');
    await tester.pump();
    expect(find.text('Needs an answer'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).at(1), 'Because.');
    await tester.pump();
    expect(find.text('Written to your own log'), findsOneWidget);
  });

  testWidgets('a tap anywhere in a tall field takes the keyboard', (
    WidgetTester tester,
  ) async {
    // Found on the emulator, 26 Sep 2026: the editable inside a three-row
    // well is one line tall while empty, so a tap on the lower two rows hit
    // nothing and the card's answer could not be typed into.
    final TextEditingController answer = TextEditingController();
    addTearDown(answer.dispose);
    await _pump(
      tester,
      Padding(
        padding: const EdgeInsets.all(20),
        child: Align(
          alignment: Alignment.topCenter,
          child: Writing(controller: answer, hint: 'Your answer', rows: 3),
        ),
      ),
    );
    final Rect well = tester.getRect(find.byType(Writing));
    await tester.tapAt(Offset(well.center.dx, well.bottom - 6));
    await tester.pump();
    final EditableText field = tester.widget<EditableText>(
      find.byType(EditableText),
    );
    expect(field.focusNode.hasFocus, isTrue);
  });

  testWidgets('from a note, the chooser offers what it names and your own', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      SingleChildScrollView(
        child: CardSheet(
          note: 'note-1',
          candidates: NamedConcept.parseAll(_named),
          suggested: 'Probability notes',
          view: _view(),
        ),
      ),
    );
    expect(find.text("Bayes' theorem"), findsOneWidget);
    expect(find.text('Named in this note'), findsOneWidget);
    expect(find.text('Your own topic'), findsOneWidget);
    // The first named concept is chosen, said in a word and not a colour.
    expect(find.text('Chosen'), findsOneWidget);

    await tester.tap(find.text('A topic of your own'));
    await tester.pump();
    // A new topic needs a name, and the note's title is offered as one.
    expect(find.text('Probability notes'), findsOneWidget);
  });
}

/// A reader with nothing but what each test gives them.
CoreView _view({String? yours, String? next, String counts = '{}'}) => CoreView(
  today: TodayView.parse(
    '{"headline":"Nothing due.","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,"next_to_learn":'
    '${next == null ? '[]' : '["$next"]'},'
    '"census":{"unlit":4},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{"slipping":[],"ready":[],"blocked":[]}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{'prob/bayes': "Bayes' theorem"},
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  // Off the default Today since ADR-0158; on here, as a reader would
  // switch it on in What Today shows.
  composition: const CompositionView(
    bands: <String>['noticed', 'missing', 'day', 'asked', 'next'],
    isDefault: false,
    offerable: <BandChoice>[],
  ),
  sources: parseSourceCounts(counts),
  yours: yours == null ? const <OwnConcept>[] : OwnConcept.parseAll(yours),
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 1400)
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
  await tester.pump();
}
