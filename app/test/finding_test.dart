/// Finding things again (ADR-0115): one search over everything kept, a kept
/// page with somewhere to go, and what else is about the same thing.
///
/// Every answer below is a **literal answer from the real core**, printed by
/// `cargo run -p brain-wire --example finding_again` and pasted - the ranking,
/// the excerpts and every reason are the core's, and the wire tests in
/// `crates/wire/tests/finding_again.rs` prove them. This file holds the phone
/// to reading those fields by the names the core sends them under.
library;

import 'package:constellation/screens/desk.dart';
import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/page.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// `brain_search "prevalence"` - a note and a kept page that says it in its
/// words, not its title.
const String _prevalence =
    '{"query":"prevalence","hits":[{"kind":"note","capture":null,"url":null,'
    '"note":"note-1","block":"note-1-b","highlight":null,"in_page":false,'
    '"title":"Screening","excerpt":"…positive test: the prevalence and the '
    'base rate decide, not accuracy. stats","guessed":false,"concepts":[]},'
    '{"kind":"capture","capture":"cap-1","url":"https://www.example.test/bay'
    'es","note":null,"block":null,"highlight":null,"in_page":true,"title":"B'
    'ayes, plainly","excerpt":"…example: with a prevalence of one in a thous'
    'and, even a test that is ninety-nine percent accurate produces far more'
    ' false…","guessed":false,"concepts":[]}]}';

/// `brain_search "zebra"`.
const String _zebra = '{"query":"zebra","hits":[]}';

/// `brain_related note note-1`.
const String _relatedToNote =
    '{"related":[{"kind":"capture","id":"cap-1","url":"https://www.example.te'
    'st/bayes","title":"Bayes, plainly","why":"Both mention accuracy, base, d'
    'isease"}]}';

/// `brain_related capture cap-1`.
const String _relatedToPage =
    '{"related":[{"kind":"note","id":"note-1","url":null,"title":"Screening",'
    '"why":"Both mention test"}]}';

/// `brain_note_shelf false "" 0 6` - one note, so there is something to search.
const String _shelf =
    '{"notes":[{"note":"note-1","title":"Screening","glimpse":[{"look":"line"'
    ',"done":false,"text":"A rare disease, a positive test"}],"more":false,"p'
    'inned":false,"labels":["stats"],"boxes":0,"boxes_done":0,"edited_ms":179'
    '2384200000}],"total":1,"labels":[{"label":"stats","notes":1}],"archived"'
    ':0}';

void main() {
  setUpAll(loadShippedFonts);

  test('a search answer is read by the names the core sends', () {
    final Found found = Found.parse(_prevalence);
    expect(found.query, 'prevalence');
    expect(found.hits, hasLength(2));
    final FoundHit note = found.hits.first;
    expect(note.kind, FoundKind.note);
    expect(note.note, 'note-1');
    expect(note.url, isNull);
    final FoundHit page = found.hits.last;
    expect(page.kind, FoundKind.capture);
    expect(page.capture, 'cap-1');
    expect(page.url, 'https://www.example.test/bayes');
    // **Found by what it says**, not by its title: the whole of ADR-0115.
    expect(page.inPage, isTrue);
    expect(page.excerpt, contains('prevalence'));
    expect(Found.parse(_zebra).hits, isEmpty);
  });

  test(
    'a related row carries the core\'s reason and, for a page, where it is',
    () {
      final RelatedRow page = RelatedRow.parse(_relatedToNote).single;
      expect(page.isNote, isFalse);
      expect(page.id, 'cap-1');
      expect(page.url, 'https://www.example.test/bayes');
      expect(page.why, 'Both mention accuracy, base, disease');
      final RelatedRow note = RelatedRow.parse(_relatedToPage).single;
      expect(note.isNote, isTrue);
      expect(note.url, isNull);
      expect(RelatedRow.parse('{"related":[]}'), isEmpty);
    },
  );

  testWidgets('typing searches, and the shelf steps aside for what is found', (
    WidgetTester tester,
  ) async {
    final List<String> asked = <String>[];
    await _mount(
      tester,
      Desk(
        view: _view(),
        shelf: (bool _, String _) => NoteShelf.parse(_shelf),
        dates: () => FoundDates.none,
        search: (String query) {
          asked.add(query);
          return Found.parse(query == 'zebra' ? _zebra : _prevalence);
        },
      ),
    );
    expect(find.text('Notes'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'prevalence');
    await tester.pump();
    // Asked of the core as typed, trimmed - no submit, no Dart ranking.
    expect(asked.last, 'prevalence');
    expect(find.text('Found · 2'), findsOneWidget);
    expect(find.text('Screening'), findsOneWidget);
    expect(find.text('Bayes, plainly'), findsOneWidget);
    expect(find.textContaining('In a kept page · …example'), findsOneWidget);
    expect(find.textContaining('Note · …positive test'), findsOneWidget);
    expect(find.text('Notes'), findsNothing);
    expect(find.text('#stats · 1'), findsNothing);

    await tester.enterText(find.byType(EditableText), 'zebra');
    await tester.pump();
    expect(
      find.text('Nothing you wrote or kept says “zebra”.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(EditableText), '  ');
    await tester.pump();
    expect(find.text('Notes'), findsOneWidget, reason: 'back to shelf');
  });

  testWidgets('a hit on a kept page opens the page', (
    WidgetTester tester,
  ) async {
    final List<WidgetBuilder> pushed = <WidgetBuilder>[];
    await _mount(
      tester,
      Desk(
        view: _view(),
        shelf: (bool _, String _) => NoteShelf.parse(_shelf),
        dates: () => FoundDates.none,
        search: (String _) => Found.parse(_prevalence),
      ),
      pushed: pushed,
    );
    await tester.enterText(find.byType(EditableText), 'prevalence');
    await tester.pump();
    await tester.tap(find.text('Bayes, plainly'));
    await tester.pump();
    expect(pushed, hasLength(1));
  });

  testWidgets('with nothing written and nothing kept there is no search', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      Desk(
        view: _view(),
        shelf: (bool _, String _) => NoteShelf.none,
        dates: () => FoundDates.none,
        search: (String _) => Found.none,
      ),
    );
    expect(find.byType(EditableText), findsNothing);
  });

  testWidgets('a kept page offers its browser, a reminder and its kin', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      KeptPageSheet(
        capture: 'cap-1',
        title: 'Bayes, plainly',
        url: 'https://www.example.test/bayes',
        passage: '…example: with a prevalence of one in a thousand…',
        related: () => RelatedRow.parse(_relatedToPage),
      ),
    );
    // Its title is the grown sheet's (`showKeptPage`), not the body's.
    expect(keptTitle('Bayes, plainly', null), 'Bayes, plainly');
    expect(keptTitle('', 'https://a.test/x'), 'https://a.test/x');
    expect(find.text('example.test'), findsOneWidget, reason: 'no www.');
    expect(find.textContaining('prevalence of one'), findsOneWidget);
    expect(find.text('Open the page'), findsOneWidget);
    expect(find.text('Remind me later'), findsOneWidget);
    expect(find.text('About the same thing'), findsOneWidget);
    expect(find.text('Screening'), findsOneWidget);
    expect(find.text('Both mention test'), findsOneWidget);
  });

  testWidgets('related to nothing is absent, not an empty heading', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      KeptPageSheet(
        capture: 'cap-1',
        title: 'Bayes, plainly',
        related: () => const <RelatedRow>[],
      ),
    );
    expect(find.text('About the same thing'), findsNothing);
    expect(find.text('Open the page'), findsNothing, reason: 'no address');
  });
}

Future<void> _mount(
  WidgetTester tester,
  Widget sheet, {
  List<WidgetBuilder>? pushed,
}) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: SettingsHost(
        child: Chrome(
          palette: Palette.dark,
          child: ShellScope(
            go: (Dest _) {},
            pushSheet: (WidgetBuilder b) => pushed?.add(b),
            dismissTop: () => false,
            claimBack: (bool Function() _) {},
            releaseBack: (bool Function() _) {},
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: sheet,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// A reader with nothing but what each test hands the sheet.
CoreView _view() => CoreView(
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
  notes: const <NoteRow>[],
  noteShelf: NoteShelf.none,
  wanted: const <String>[],
);
