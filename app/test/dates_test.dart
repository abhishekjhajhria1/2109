/// Dates found in what the reader kept, on a screen (ADR-0111).
///
/// The core reads a poster kept as words and answers its date, its time, its
/// place, the sentence for a calendar entry and the times it could be a
/// reminder at. Every answer below is **a literal answer from the real core**,
/// printed by `cargo run -p brain-wire --example dates` and pasted, for the
/// reason `notes_test.dart` gives.
library;

import 'package:constellation/screens/desk.dart';
import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/core/when.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/found_date.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// `brain_found_dates` for a kept poster and a note of forms, on Monday
/// 19 October 2026 in India.
const String _coming =
    '{"dates":[{"note":"poster","note_title":"Screenshot","block":"poster-b1","said":"Fri 23 Oct 2026, 6 pm","title":"GMAT info session","line":"Date: Fri 23 Oct 2026","start_ms":1792758600000,"begins_ms":1792758600000,"end_ms":1792762200000,"days":1,"all_day":false,"deadline":false,"place":"British Council","about":"From your note “Screenshot”: Date: Fri 23 Oct 2026","remind":[{"label":"An hour before","at_ms":1792755000000},{"label":"That morning","at_ms":1792722600000},{"label":"The evening before","at_ms":1792679400000}],"reminded_ms":null},{"note":"forms","note_title":"Forms","block":"forms-b1","said":"24-26 Oct","title":"Fest","line":"Fest 24-26 Oct","start_ms":1792780200000,"begins_ms":1792780200000,"end_ms":1793039400000,"days":3,"all_day":true,"deadline":false,"place":null,"about":"From your note “Forms”: Fest 24-26 Oct","remind":[{"label":"That morning","at_ms":1792809000000},{"label":"The evening before","at_ms":1792765800000}],"reminded_ms":null},{"note":"forms","note_title":"Forms","block":"forms-b0","said":"31 Oct","title":"Apply","line":"Apply by 31 Oct","start_ms":1793385000000,"begins_ms":1793385000000,"end_ms":1793471400000,"days":1,"all_day":true,"deadline":true,"place":null,"about":"From your note “Forms”: Apply by 31 Oct","remind":[{"label":"That morning","at_ms":1793413800000},{"label":"The evening before","at_ms":1793370600000},{"label":"A week before","at_ms":1792809000000}],"reminded_ms":null}],"total":3}';

void main() {
  setUpAll(loadShippedFonts);

  test('a date carries what a calendar and a reminder need', () {
    final FoundDates coming = FoundDates.parse(_coming);
    expect(coming.total, 3);
    final FoundDate poster = coming.dates.first;
    expect(poster.title, 'GMAT info session');
    expect(poster.said, 'Fri 23 Oct 2026, 6 pm');
    expect(poster.place, 'British Council');
    expect(poster.noteTitle, 'Screenshot');
    expect(poster.block, 'poster-b1');
    expect(poster.allDay, isFalse);
    expect(poster.deadline, isFalse);
    expect(poster.days, 1);
    expect(poster.ends.difference(poster.begins), const Duration(hours: 1));
    expect(poster.about, 'From your note “Screenshot”: Date: Fri 23 Oct 2026');
    expect(poster.remind.map((DateReminder r) => r.label), <String>[
      'An hour before',
      'That morning',
      'The evening before',
    ]);
    expect(
      poster.start.difference(poster.remind.first.at),
      const Duration(hours: 1),
    );
    expect(poster.reminded, isNull);

    final FoundDate fest = coming.dates[1];
    expect(fest.days, 3, reason: 'a span of days');
    expect(fest.allDay, isTrue);
    final FoundDate form = coming.dates[2];
    expect(form.deadline, isTrue);
    expect(form.remind.last.label, 'A week before');
  });

  test('an answer with nothing in it is no dates, never a thrown cast', () {
    expect(FoundDates.parse('{}').dates, isEmpty);
    expect(FoundDates.parse('null').total, 0);
    final FoundDates sparse = FoundDates.parse(
      '{"dates":[{"note":"n","block":"b","said":"24 Oct","title":"x"}],'
      '"total":1}',
    );
    expect(sparse.dates.single.remind, isEmpty);
    expect(sparse.dates.single.days, 1);
    expect(sparse.dates.single.place, isNull);
  });

  group('a date, said from where the reader is standing', () {
    final DateTime monday = DateTime(2026, 10, 19, 10);

    test('today and tomorrow by name, and a time after a dot', () {
      expect(
        dateSaid(DateTime(2026, 10, 19, 18), allDay: false, now: monday),
        'Today · 6 pm',
      );
      expect(
        dateSaid(DateTime(2026, 10, 20), allDay: true, now: monday),
        'Tomorrow',
      );
      expect(
        dateSaid(DateTime(2026, 10, 23, 18, 30), allDay: false, now: monday),
        'Fri 23 Oct · 6:30 pm',
      );
    });

    test('a span names both ends, and the month once when it is one', () {
      expect(
        dateSaid(DateTime(2026, 10, 24), allDay: true, days: 3, now: monday),
        'Sat 24 – Mon 26 Oct',
      );
      expect(
        dateSaid(DateTime(2026, 10, 30), allDay: true, days: 4, now: monday),
        'Fri 30 Oct – Mon 2 Nov',
      );
    });

    test('the year only when it is not this one', () {
      expect(
        dateSaid(DateTime(2027, 5, 15), allDay: true, now: monday),
        'Sat 15 May 2027',
      );
    });

    test('a deadline is by its day, and a place follows', () {
      final FoundDate form = FoundDates.parse(_coming).dates[2];
      expect(foundDateSaid(form, monday), startsWith('By '));
      final FoundDate poster = FoundDates.parse(_coming).dates.first;
      expect(foundDateSaid(poster, monday), endsWith(' · British Council'));
    });
  });

  testWidgets('the notes sheet leads with what is coming, three at a time', (
    WidgetTester tester,
  ) async {
    final FoundDates coming = FoundDates.parse(_coming);
    final FoundDates five = FoundDates(
      dates: <FoundDate>[...coming.dates, ...coming.dates.take(2)],
      total: 5,
    );
    await _pump(tester, _Under(dates: () => five));
    expect(find.text('Coming up · 5'), findsOneWidget);
    expect(find.text('GMAT info session'), findsOneWidget);
    expect(find.text('2 more'), findsOneWidget);
    await tester.tap(find.text('2 more'));
    await tester.pump();
    expect(find.text('2 more'), findsNothing);
    expect(find.text('GMAT info session'), findsNWidgets(2));
  });

  testWidgets('a timed task takes its place among the dates, in the core\'s '
      'order', (WidgetTester tester) async {
    final FoundDates dates = FoundDates.parse(_coming);
    // A literal `brain_coming_up`: the call on Thursday comes before Friday's
    // session, then the fest.
    final ComingUp merged = ComingUp.parse(
      '{"items":[{"kind":"task","note":null,"block":null,"said":null,'
      '"task":"t-1","title":"Call Mum","start_ms":1792680000000},'
      '{"kind":"date","note":"poster","block":"poster-b1",'
      '"said":"Fri 23 Oct 2026, 6 pm","task":null,"title":"GMAT info session",'
      '"start_ms":1792758600000},{"kind":"date","note":"forms",'
      '"block":"forms-b1","said":"24-26 Oct","task":null,"title":"Fest",'
      '"start_ms":1792780200000},{"kind":"date","note":"forms",'
      '"block":"forms-b0","said":"31 Oct","task":null,"title":"Apply",'
      '"start_ms":1793385000000}],"total":4}',
    );
    await _pump(tester, _Under(dates: () => dates, coming: () => merged));
    expect(find.text('Coming up · 4'), findsOneWidget);
    final double call = tester.getTopLeft(find.text('Call Mum')).dy;
    final double session = tester.getTopLeft(find.text('GMAT info session')).dy;
    expect(call, lessThan(session));
    expect(find.textContaining('To do ·'), findsOneWidget);
    expect(find.text('1 more'), findsOneWidget, reason: 'three at a time');
  });

  testWidgets('a reader with no dates sees no heading over nothing', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _Under(dates: () => FoundDates.none));
    expect(find.text('COMING UP · 0'), findsNothing);
    expect(find.textContaining('COMING UP'), findsNothing);
  });

  testWidgets('a date offers the calendar, reminders, the map and hiding', (
    WidgetTester tester,
  ) async {
    final FoundDate poster = FoundDates.parse(_coming).dates.first;
    await _pump(
      tester,
      SingleChildScrollView(child: FoundDateSheet(date: poster)),
    );
    expect(find.text('A date'), findsOneWidget);
    expect(find.text('Add to calendar'), findsOneWidget);
    expect(find.text('Open in Maps'), findsOneWidget);
    expect(find.text('Open the note'), findsOneWidget);
    expect(find.text('Remind me'), findsOneWidget);
    expect(find.text('An hour before'), findsOneWidget);
    expect(find.text('Hide'), findsOneWidget);
    expect(find.text('“Date: Fri 23 Oct 2026”'), findsOneWidget);
  });

  testWidgets('a deadline says so, and a date in its own note does not '
      'offer the note', (WidgetTester tester) async {
    final FoundDate form = FoundDates.parse(_coming).dates[2];
    await _pump(
      tester,
      SingleChildScrollView(child: FoundDateSheet(date: form, inNote: true)),
    );
    expect(find.text('A deadline'), findsOneWidget);
    expect(find.text('Open the note'), findsNothing);
    expect(find.text('Open in Maps'), findsNothing, reason: 'no place said');
    expect(find.text('A week before'), findsOneWidget);
  });

  testWidgets('the sheet survives 200% type on the narrow phone', (
    WidgetTester tester,
  ) async {
    final FoundDate poster = FoundDates.parse(_coming).dates.first;
    await _pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: SingleChildScrollView(child: FoundDateSheet(date: poster)),
      ),
      size: const Size(360, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Add to calendar'), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(412, 2400),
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

/// The notes sheet with an empty shelf, the given dates, in a scroll view.
class _Under extends StatelessWidget {
  const _Under({required this.dates, this.coming});

  final FoundDates Function() dates;
  final ComingUp Function()? coming;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Desk(
      view: _view(),
      shelf: (bool archived, String label) => NoteShelf.none,
      dates: dates,
      coming: coming,
    ),
  );
}

/// A reader with nothing else on the shelf.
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
  wanted: const <String>[],
);
