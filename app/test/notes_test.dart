/// The second brain, on a screen.
///
/// Four op kinds have been in the schema since v1, a projection has folded them
/// since it was written, and until 6 Sep 2026 **`Session` had no accessor for
/// it** — so no wire function could exist and no surface could show a note
/// (ADR-0048). This file is the guard on that door staying open.
///
/// Every answer below is a **literal answer from the real core**, printed by
/// `cargo run -p brain-wire --example a_note` and pasted. Nothing here is
/// hand-written JSON, because the bug this class of test exists to catch is the
/// surface and the core disagreeing about a field name — which does not look
/// like a bug. It looks like a screen that is always empty, and it has cost this
/// project a whole feature twice (ADR-0038, ADR-0041).
library;

import 'package:constellation/screens/desk.dart';
import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/screens/you.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// `brain_notes` for a reader with two notes, one linking to the other.
const String _notes =
    '[{"note":"note-1","title":"Bayes","opening":"Bayes","words":12,"bloc'
    'ks":5,"links":[],"backlinks":["note-2"],"pinned":false,"archived":fa'
    'lse},{"note":"note-2","title":"Medical testing","opening":"Base rate'
    's matter here more than the test does. See Bayes and Base rate.","wo'
    'rds":14,"blocks":1,"links":["Base rate","Bayes"],"backlinks":[],"pin'
    'ned":false,"archived":false}]';

/// `brain_note_page note-1` — a heading, a paragraph, two bullets and a tag.
const String _page =
    '{"note":"note-1","title":"Bayes","source":"# Bayes\\n\\nConditional '
    'probability, but backwards.\\n\\n- prior\\n- likelihood\\n\\nWorth r'
    'evisiting #stats","words":12,"blocks":[{"block":"b-1-0","parent":nul'
    'l,"order":0,"text":"# Bayes"},{"block":"b-1-1","parent":"b-1-0","ord'
    'er":0,"text":"Conditional probability, but backwards."},{"block":"b-'
    '1-2","parent":"b-1-0","order":1,"text":"- prior"},{"block":"b-1-3","'
    'parent":"b-1-0","order":2,"text":"- likelihood"},{"block":"b-1-4","p'
    'arent":"b-1-0","order":3,"text":"Worth revisiting #stats"}],"links":'
    '[],"tags":["stats"],"pinned":false,"archived":false,"boxes":[],"back'
    'links":[{"note":"note-2","title":"Medical testing","opening":"Base r'
    'ates matter here more than the test does. See Bayes…"}]}';

/// `brain_wanted_notes` — a name linked to and never written.
const String _wanted = '["Base rate"]';

/// `brain_note_shelf false "" 4 3` — Today's band for a reader with a pinned
/// packing list and one ordinary note (ADR-0110). With two notes the grid's
/// answer is the same shelf, so one fixture serves both.
const String _onTheShelf =
    '{"notes":[{"note":"note-3","title":"Packing","glimpse":[{"look":"box'
    '","done":true,"text":"passport"},{"look":"box","done":false,"text":"'
    'charger"},{"look":"box","done":false,"text":"adapter #trip"}],"more"'
    ':false,"pinned":true,"labels":["trip"],"boxes":3,"boxes_done":1,"edi'
    'ted_ms":1757000120000},{"note":"note-1","title":"Bayes","glimpse":[{'
    '"look":"line","done":false,"text":"Conditional probability, but back'
    'wards. #stats"}],"more":false,"pinned":false,"labels":["stats"],"box'
    'es":0,"boxes_done":0,"edited_ms":1757000120000}],"total":2,"labels":'
    '[{"label":"stats","notes":1},{"label":"trip","notes":1}],"archived":'
    '0}';

/// `brain_note_page note-3` — the packing list opened: its boxes, each with
/// the block a tick rewrites.
const String _packing =
    '{"note":"note-3","title":"Packing","source":"- [x] passport\\n- [ ] '
    'charger\\n- [ ] adapter #trip","words":8,"blocks":[{"block":"b-3-0",'
    '"parent":null,"order":0,"text":"- [x] passport"},{"block":"b-3-1","p'
    'arent":null,"order":1,"text":"- [ ] charger"},{"block":"b-3-2","pare'
    'nt":null,"order":2,"text":"- [ ] adapter #trip"}],"links":[],"tags":'
    '["trip"],"pinned":true,"archived":false,"boxes":[{"block":"b-3-0","d'
    'one":true,"text":"passport"},{"block":"b-3-1","done":false,"text":"c'
    'harger"},{"block":"b-3-2","done":false,"text":"adapter #trip"}],"bac'
    'klinks":[]}';

/// [_onTheShelf] with the packing list let go of, so both notes share one grid -
/// the core's own answer with one flag changed, for the tests that measure the
/// grid's columns.
NoteShelf _unpinned() => NoteShelf.parse(
  _onTheShelf.replaceFirst('"pinned":true', '"pinned":false'),
);

/// The markdown that produced [_page], character for character.
const String _typed =
    '# Bayes\n\nConditional probability, but backwards.\n\n- prior\n'
    '- likelihood\n\nWorth revisiting #stats';

void main() {
  setUpAll(loadShippedFonts);

  test('a note row carries everything a list needs', () {
    final List<NoteRow> rows = NoteRow.parseAll(_notes);
    expect(rows, hasLength(2));
    expect(rows.first.id, 'note-1');
    expect(rows.first.title, 'Bayes');
    // Whole numbers in JSON decode as `int`. A bare `as double?` on one of
    // these is the single most common cause of a grey screen in this app.
    expect(rows.first.words, 12);
    expect(rows.first.blocks, 5);
    // **The backlink, on the note that was never edited.** Nobody touched
    // Bayes; the other note named it, and that is the whole feature.
    expect(rows.first.backlinks, <String>['note-2']);
    expect(rows.last.links, <String>['Base rate', 'Bayes']);
  });

  test('an opened note comes back as the markdown that was typed', () {
    // **The defect only an editor could find.** `markdown::parse` strips the
    // marker that identifies a block, and the op carries no kind, so a note
    // stored as its stripped text loses every `#`, `- ` and `> ` the moment it
    // is reloaded — silently, with every word still present. Blocks hold their
    // source now, and this is the assertion that says so.
    final NotePage page = NotePage.parse(_page)!;
    expect(page.source, _typed);
    expect(page.blocks.first.text, '# Bayes');
    expect(page.blocks[2].text, '- prior');
  });

  test('the structure a heading gives a note survives being stored', () {
    final NotePage page = NotePage.parse(_page)!;
    expect(
      page.blocks.first.parent,
      isNull,
      reason: 'the heading is top level',
    );
    expect(
      page.blocks[1].parent,
      page.blocks.first.id,
      reason: 'and the paragraph under it belongs to it',
    );
  });

  test('links, tags and backlinks are all the core\'s', () {
    final NotePage page = NotePage.parse(_page)!;
    expect(page.tags, <String>['stats']);
    expect(page.backlinks, hasLength(1));
    expect(page.backlinks.first.name, 'Medical testing');
  });

  test('an untitled note is named by its first line in a backlink', () {
    // **What the phone showed on the first run.** Most notes are untitled, and
    // a backlink is often the first place a note is named at all — so falling
    // back to the id put `note-01M1TQRY…` on a row, which is worse than any
    // sentence. The core sends the opening line for exactly this.
    const String pointed =
        '{"note":"n2","title":null,"source":"","words":0,"blocks":[],'
        '"links":[],"tags":[],"backlinks":[{"note":"n1","title":null,'
        '"opening":"Conditional probability, but backwards."}]}';
    final NotePage page = NotePage.parse(pointed)!;
    expect(
      page.backlinks.single.name,
      'Conditional probability, but backwards.',
    );
  });

  test('a note that does not exist is an absence, not a failure', () {
    expect(NotePage.parse('null'), isNull);
  });

  test('an untitled note is drawn by its opening, never by its id', () {
    // Null is not an empty string here. A note somebody started and has not
    // named should show what they wrote; only a note with neither is
    // "Untitled", and that is a page waiting rather than a failure.
    const String untitled =
        '[{"note":"note-9","title":null,"opening":"A thought about ratios",'
        '"words":5,"blocks":1,"links":[],"backlinks":[]}]';
    final NoteRow row = NoteRow.parseAll(untitled).single;
    expect(row.title, isNull);
    expect(row.name, 'A thought about ratios');

    const String blank =
        '[{"note":"note-9","title":null,"opening":null,"words":0,"blocks":0,'
        '"links":[],"backlinks":[]}]';
    final NoteRow empty = NoteRow.parseAll(blank).single;
    expect(empty.name, 'Untitled');
    expect(empty.isBlank, isTrue);
  });

  test('a name nobody wrote is wanted, and stops being once it is', () {
    expect(parseWanted(_wanted), <String>['Base rate']);
    expect(parseWanted('[]'), isEmpty);
  });

  // ---- ADR-0110: kept like Keep ----

  test('a note on the shelf carries what the core chose, boxes as boxes', () {
    final NoteShelf shelf = NoteShelf.parse(_onTheShelf);
    expect(shelf.total, 2);
    expect(shelf.archived, 0);
    final ShelfNote packing = shelf.notes.first;
    // Pinned leads, because the core put it first - nothing here sorts.
    expect(packing.title, 'Packing');
    expect(packing.pinned, isTrue);
    expect(packing.glimpse.first.look, GlimpseLook.box);
    expect(packing.glimpse.first.done, isTrue);
    expect(packing.glimpse.first.text, 'passport');
    // A tag keeps its hash in a glimpse; the label is the same word.
    expect(packing.glimpse.last.text, 'adapter #trip');
    expect(packing.labels, <String>['trip']);
    // Two counts, whole numbers from JSON, never a percentage.
    expect((packing.boxesDone, packing.boxes), (1, 3));
    expect(shelf.labels.map((NoteLabel l) => '${l.label} ${l.notes}'), <String>[
      'stats 1',
      'trip 1',
    ]);
  });

  test('an opened note says which line each box is', () {
    final NotePage page = NotePage.parse(_packing)!;
    expect(page.pinned, isTrue);
    expect(page.archived, isFalse);
    expect(page.boxes.map((NoteBox b) => '${b.block} ${b.done}'), <String>[
      'b-3-0 true',
      'b-3-1 false',
      'b-3-2 false',
    ]);
    // The block a box names is a real block of the note, so a tick rewrites
    // the line the reader tapped.
    expect(
      page.blocks.map((NoteBlock b) => b.id),
      contains(page.boxes[1].block),
    );
  });

  test('a note before ADR-0110 reads as unpinned, kept and boxless', () {
    // An older core sent none of the three; the surface reads their absence
    // as the plain answer rather than throwing.
    const String older =
        '{"note":"n","title":"Old","source":"x","words":1,"blocks":[],'
        '"links":[],"tags":[],"backlinks":[]}';
    final NotePage page = NotePage.parse(older)!;
    expect(page.pinned, isFalse);
    expect(page.archived, isFalse);
    expect(page.boxes, isEmpty);
  });

  testWidgets('the grid leads with what is pinned and says how much is done', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _NotesSheetUnder(
        view: _view(),
        shelf: (_, _) => NoteShelf.parse(_onTheShelf),
      ),
    );

    // Section headings are drawn in capitals, as every heading in a sheet is.
    expect(find.text('Pinned · 1'), findsOneWidget);
    expect(find.text('Others · 1'), findsOneWidget);
    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('Packing'), findsOneWidget);
    expect(find.text('Bayes'), findsOneWidget);
    // Counts, never a percentage.
    expect(find.text('1 of 3 done'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    // Labels are words on chips, and one of them is everything.
    expect(find.text('All'), findsOneWidget);
    expect(find.text('#trip · 1'), findsOneWidget);
    expect(find.text('#stats · 1'), findsOneWidget);

    // The unwritten name, as a writing prompt rather than as an error.
    expect(find.text('Base rate'), findsOneWidget);
    expect(find.text('Not written yet'), findsOneWidget);
  });

  testWidgets('a label is asked of the core, never filtered here', (
    WidgetTester tester,
  ) async {
    final List<String> asked = <String>[];
    await _pump(
      tester,
      _NotesSheetUnder(
        view: _view(),
        shelf: (bool archived, String label) {
          asked.add('$archived $label');
          return NoteShelf.parse(_onTheShelf);
        },
      ),
    );
    await tester.tap(find.text('#trip · 1'));
    await tester.pump();
    expect(asked.last, 'false trip');
  });

  testWidgets('the archive is offered only when something is put away', (
    WidgetTester tester,
  ) async {
    final List<String> asked = <String>[];
    NoteShelf shelf(bool archived, String label) {
      asked.add('$archived $label');
      return NoteShelf.parse(
        _onTheShelf.replaceFirst('"archived":0}', '"archived":2}'),
      );
    }

    await _pump(tester, _NotesSheetUnder(view: _view(), shelf: shelf));
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('2 put away'), findsOneWidget);

    await tester.tap(find.text('Archive'));
    await tester.pump();
    expect(asked.last, 'true ');
    expect(find.text('Back to your notes'), findsOneWidget);
    // Nothing to write from the archive, and no names to reach for.
    expect(find.text('Write a note'), findsNothing);
  });

  testWidgets('at 200% on the narrow phone the grid is one column and whole', (
    WidgetTester tester,
  ) async {
    // A note half of 360pt at double size holds three letters to a line, so
    // the grid measures the reader's words and becomes a list instead.
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
      tester,
      _NotesSheetUnder(view: _view(), shelf: (_, _) => _unpinned()),
      size: const Size(360, 800),
    );
    expect(tester.takeException(), isNull, reason: 'nothing overflows');
    final Offset packing = tester.getTopLeft(find.text('Packing'));
    final Offset bayes = tester.getTopLeft(find.text('Bayes'));
    expect(packing.dx, bayes.dx, reason: 'one column: both start at one edge');
    expect(
      bayes.dy,
      greaterThan(packing.dy),
      reason: 'and one is below the other',
    );
  });

  testWidgets('at ordinary size the grid is two columns', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _NotesSheetUnder(view: _view(), shelf: (_, _) => _unpinned()),
      size: const Size(360, 800),
    );
    expect(tester.takeException(), isNull);
    final Offset packing = tester.getTopLeft(find.text('Packing'));
    final Offset bayes = tester.getTopLeft(find.text('Bayes'));
    expect(bayes.dx, greaterThan(packing.dx + 100), reason: 'side by side');
    expect(bayes.dy, packing.dy, reason: 'in one row');
  });

  testWidgets('with nothing put away there is no archive to go to', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _NotesSheetUnder(
        view: _view(),
        shelf: (_, _) => NoteShelf.parse(_onTheShelf),
      ),
    );
    expect(find.text('Archive'), findsNothing);
  });

  testWidgets('a wanted name that is also a concept says so', (
    WidgetTester tester,
  ) async {
    // **The one place the second brain touches the map.** Somebody linking to a
    // name their syllabus already covers should find that out. The join is a
    // lookup, not a decision: the lexicon either has a concept by that name or
    // it does not.
    await _pump(
      tester,
      _NotesSheetUnder(
        view: _view(
          titles: const <String, String>{'quant/stats/base-rate': 'Base rate'},
        ),
      ),
    );

    expect(find.text('Also a concept on your map'), findsOneWidget);
    expect(find.text('Not written yet'), findsNothing);
  });

  testWidgets('You is the Desk: day one says what gathers here, and nothing '
      'counts', (WidgetTester tester) async {
    // ADR-0117: what the reader kept lives on You. With nothing kept it is one
    // line and one row, and the row is a verb.
    await _pump(
      tester,
      You(
        view: _view(notes: const <NoteRow>[], wanted: const <String>[]),
      ),
    );

    expect(find.textContaining('gathers here'), findsOneWidget);
    expect(find.text('Write a note'), findsOneWidget);
    // **Nothing counts up and nothing is due.** No streak, no "you have not
    // written in N days", no number that grows while the reader does nothing.
    expect(find.textContaining('days'), findsNothing);
    // No field over nothing: a search with nothing to find is a promise of an
    // empty answer.
    expect(find.byType(EditableText), findsNothing);
  });

  testWidgets('You holds no switches; they are one tap away behind the gear', (
    WidgetTester tester,
  ) async {
    await _pump(tester, You(view: _view()));

    expect(find.bySemanticsLabel('Settings'), findsOneWidget);
    expect(find.text('Theme'), findsNothing);
    expect(find.text('YOUR RHYTHM'), findsNothing);
    expect(find.text('Share your map'), findsNothing);
    // The way in, with its word (ADR-0178).
    expect(find.text('Add'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Add something')), findsOneWidget);
  });

  testWidgets('Today carries notes, once its band is on, through one door', (
    WidgetTester tester,
  ) async {
    // ADR-0110 put writing back on Today (superseding ADR-0054 §6), and
    // answered that ADR's reason: one door, not three. The notes and the row
    // to the rest - never *Say it instead* or a second way to write.
    await _pump(
      tester,
      _TodayUnder(view: _view(noteShelf: NoteShelf.parse(_onTheShelf))),
    );
    await tester.scrollUntilVisible(find.text('All notes'), 300);
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Packing'), findsOneWidget);
    expect(find.text('All notes'), findsOneWidget);
    expect(
      find.text('2 notes · pinned, labelled and put away'),
      findsOneWidget,
    );
    expect(find.text('Say it instead'), findsNothing);
  });

  testWidgets('a reader who has written nothing sees no notes band', (
    WidgetTester tester,
  ) async {
    // Absent beats empty: the capture key is how the first note is written.
    await _pump(tester, _TodayUnder(view: _view()));
    expect(find.text('Notes'), findsNothing);
    expect(find.text('All notes'), findsNothing);
  });
}

/// A reader with the two notes above, and one name they linked to and never
/// wrote.
CoreView _view({
  List<NoteRow>? notes,
  Map<String, String> titles = const <String, String>{},
  NoteShelf noteShelf = NoteShelf.none,
  List<String>? wanted,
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
  titles: titles,
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  // The notes band is off the default Today (ADR-0117, and Dart's own
  // default agrees since ADR-0158): on here, as a reader turns it on.
  composition: const CompositionView(
    bands: <String>['noticed', 'missing', 'day', 'asked', 'notes'],
    isDefault: false,
    offerable: <BandChoice>[],
  ),
  notes: notes ?? NoteRow.parseAll(_notes),
  noteShelf: noteShelf,
  wanted: wanted ?? parseWanted(_wanted),
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(412, 915),
}) async {
  tester.view
    ..physicalSize = size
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

/// The sheet's content, in a scroll view, the way [Sheet] presents it.
class _NotesSheetUnder extends StatelessWidget {
  const _NotesSheetUnder({required this.view, this.shelf});

  final CoreView view;
  final NoteShelf Function(bool archived, String label)? shelf;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Desk(view: view, shelf: shelf),
  );
}

/// Today, with the map target channel it expects above it.
class _TodayUnder extends StatelessWidget {
  const _TodayUnder({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) => MapTarget(
    target: ValueNotifier<String?>(null),
    child: Today(view: view, onReview: () {}, onOpenMap: () {}),
  );
}
