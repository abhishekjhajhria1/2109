/// Work hours and meeting names in Settings (ADR-0192), as drawn and
/// approved on 6 Dec 2026: the sheet writes the whole answer the core is
/// handed, the row says the core's line, and *Show meeting names* is offered
/// only under the calendar's own yes. The last two tests go through the real
/// compiled core, and are skipped loudly without one.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/brain.dart';
import 'package:constellation/core/life.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/settings.dart';
import 'package:constellation/sheets/work_hours.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'walk.dart' show hostCore, noHostCore;

CoreView _view({
  Map<String, bool> signals = const <String, bool>{},
  String life = '{}',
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
  opCount: 12,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  examBlurbs: const <String, String>{},
  notes: const <NoteRow>[],
  wanted: const <String>[],
  signals: signals,
  life: LifeView.parse(life),
);

/// A real shell whose page is one row; a tap on it grows [form] out of it
/// as the sheet it is in the app (ADR-0198).
Future<void> _grown(WidgetTester tester, WidgetBuilder form) async {
  await tester.binding.setSurfaceSize(const Size(412, 915));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: Size(412, 915),
        devicePixelRatio: 1,
        padding: EdgeInsets.only(top: 24, bottom: 16),
        viewPadding: EdgeInsets.only(top: 24, bottom: 16),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
            child: Shell(
              destinations: const <Dest>[Dest.today, Dest.path],
              build: (BuildContext context, Dest dest) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const SizedBox(height: 80),
                  Builder(
                    builder: (BuildContext row) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () =>
                          showGrown(row, title: 'Work hours', page: form),
                      child: const SizedBox(height: 56, child: Text('open')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 1400)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 1400)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
            child: ShellScope(
              go: (Dest _) {},
              pushSheet: (WidgetBuilder _) {},
              dismissTop: () => true,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              child: SingleChildScrollView(child: child),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// A box's own semantics, to step it as a screen reader would.
SemanticsProperties _box(WidgetTester tester, String label) => tester
    .widget<Semantics>(
      find.byWidgetPredicate(
        (Widget w) => w is Semantics && w.properties.label == label,
      ),
    )
    .properties;

void main() {
  group('the work-hours sheet', () {
    testWidgets('never asked: Save writes a nine-to-six weekday, whole', (
      WidgetTester tester,
    ) async {
      final List<List<Map<String, Object?>>> written =
          <List<Map<String, Object?>>>[];
      await _grown(
        tester,
        (_) => WorkHoursSheet(current: null, write: written.add),
      );
      expect(find.text('9:00 am'), findsOneWidget);
      expect(find.text('6:00 pm'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(written.single, <Map<String, Object?>>[
        for (final String d in <String>['mon', 'tue', 'wed', 'thu', 'fri'])
          <String, Object?>{'day': d, 'start': 540, 'end': 1080},
      ]);
      expect(
        find.text('Work hours'),
        findsNothing,
        reason: 'answered, the sheet goes',
      );
    });

    testWidgets('a night shift reads as ending the next day, and is kept', (
      WidgetTester tester,
    ) async {
      final List<List<Map<String, Object?>>> written =
          <List<Map<String, Object?>>>[];
      await _pump(
        tester,
        WorkHoursSheet(
          current: const WorkHours(
            slots: <WorkSlot>[WorkSlot(day: 'sat', start: 1320, end: 360)],
            said: 'Sat, 10 pm to 6 am',
          ),
          write: written.add,
        ),
      );
      expect(find.text('Ends, next day'), findsOneWidget);
      expect(find.text('10:00 pm'), findsOneWidget);
      expect(find.text('6:00 am'), findsOneWidget);
      await tester.tap(find.text('Save'));
      expect(written.single, <Map<String, Object?>>[
        <String, Object?>{'day': 'sat', 'start': 1320, 'end': 360},
      ]);
    });

    testWidgets('a day chip adds a day, and a second shift each day twice', (
      WidgetTester tester,
    ) async {
      final List<List<Map<String, Object?>>> written =
          <List<Map<String, Object?>>>[];
      await _pump(
        tester,
        WorkHoursSheet(
          current: const WorkHours(
            slots: <WorkSlot>[WorkSlot(day: 'mon', start: 540, end: 780)],
            said: 'Mon, 9 to 1',
          ),
          write: written.add,
        ),
      );
      await tester.tap(find.bySemanticsLabel('tue'));
      await tester.pump();
      await tester.tap(find.text('Add a second shift'));
      await tester.pump();
      expect(find.text('A second shift'), findsOneWidget);
      await tester.tap(find.text('Save'));
      expect(written.single, <Map<String, Object?>>[
        <String, Object?>{'day': 'mon', 'start': 540, 'end': 780},
        <String, Object?>{'day': 'mon', 'start': 1320, 'end': 120},
        <String, Object?>{'day': 'tue', 'start': 540, 'end': 780},
        <String, Object?>{'day': 'tue', 'start': 1320, 'end': 120},
      ]);
    });

    testWidgets('a split day is read back as its two shifts', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        const WorkHoursSheet(
          current: WorkHours(
            slots: <WorkSlot>[
              WorkSlot(day: 'wed', start: 1020, end: 1260),
              WorkSlot(day: 'wed', start: 480, end: 720),
            ],
            said: 'Wed, 8 to 12 and 5 to 9',
          ),
        ),
      );
      expect(find.text('8:00 am'), findsOneWidget);
      expect(find.text('5:00 pm'), findsOneWidget);
      expect(find.text('A second shift'), findsOneWidget);
    });

    testWidgets('No fixed hours is an answer: an empty list', (
      WidgetTester tester,
    ) async {
      final List<List<Map<String, Object?>>> written =
          <List<Map<String, Object?>>>[];
      await _pump(tester, WorkHoursSheet(current: null, write: written.add));
      await tester.tap(find.text('No fixed hours'));
      expect(written.single, isEmpty);
    });

    testWidgets('no days, or a shift of no length, offers nothing to save', (
      WidgetTester tester,
    ) async {
      final List<List<Map<String, Object?>>> written =
          <List<Map<String, Object?>>>[];
      await _pump(
        tester,
        WorkHoursSheet(
          current: const WorkHours(
            slots: <WorkSlot>[WorkSlot(day: 'mon', start: 540, end: 555)],
            said: 'Mon, 9 to 9:15',
          ),
          write: written.add,
        ),
      );
      // A screen reader steps the end back to the start: no time at all.
      _box(tester, 'Ends').onDecrease!();
      await tester.pump();
      expect(find.text('A shift runs up to 16 hours.'), findsOneWidget);
      await tester.tap(find.text('Save'));
      expect(written, isEmpty);

      // Put right, then every day taken away.
      _box(tester, 'Ends, next day').onIncrease!();
      await tester.pump();
      expect(find.text('A shift runs up to 16 hours.'), findsNothing);
      await tester.tap(find.bySemanticsLabel('mon'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      expect(written, isEmpty);
    });

    testWidgets('a tap on a time opens the wheel, a second tap closes it', (
      WidgetTester tester,
    ) async {
      await _pump(tester, const WorkHoursSheet(current: null));
      expect(find.byType(ListWheelScrollView), findsNothing);
      await tester.tap(find.text('9:00 am'));
      await tester.pump();
      expect(find.byType(ListWheelScrollView), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Starts'));
      await tester.pump();
      expect(find.byType(ListWheelScrollView), findsNothing);
    });
  });

  group('Settings', () {
    testWidgets('the row says the core\'s line, or that nothing is set', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        SettingsGroupBody(
          group: SettingsGroup.rhythm,
          view: _view(
            life:
                '{"work_hours":{"slots":[{"day":"mon","start":540,"end":1080}],'
                '"said":"Mon to Fri, 9 to 6"}}',
          ),
        ),
      );
      expect(find.text('Work hours'), findsOneWidget);
      expect(find.text('Mon to Fri, 9 to 6'), findsOneWidget);

      await _pump(
        tester,
        SettingsGroupBody(group: SettingsGroup.rhythm, view: _view()),
      );
      expect(find.text('Not set'), findsOneWidget);
    });

    testWidgets('meeting names are offered only under the calendar\'s yes', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        SettingsGroupBody(
          group: SettingsGroup.signals,
          view: _view(signals: const <String, bool>{'calendar': false}),
        ),
      );
      expect(find.text('Plan around your calendar'), findsOneWidget);
      expect(find.text('Show meeting names'), findsNothing);
      // Work meetings in Outlook reach the phone's calendar only through
      // Outlook's own switch, so the note names it.
      expect(
        find.textContaining('Sync calendars', findRichText: true),
        findsOneWidget,
      );

      await _pump(
        tester,
        SettingsGroupBody(
          group: SettingsGroup.signals,
          view: _view(signals: const <String, bool>{'calendar': true}),
        ),
      );
      expect(find.text('Show meeting names'), findsOneWidget);
      // The calendar's note no longer promises what the switch can change.
      expect(
        find.textContaining('never its name', findRichText: true),
        findsNothing,
      );
    });
  });

  group('through the real core', () {
    late Directory dir;
    late Brain brain;
    final DateTime now = DateTime(2026, 12, 10, 10, 20);

    setUp(() {
      if (!hostCore) return;
      dir = Directory.systemTemp.createTempSync('saekhi-work');
      brain = Brain.open('${dir.path}/ops.jsonl');
    });

    tearDown(() {
      if (!hostCore) return;
      brain.close();
      dir.deleteSync(recursive: true);
    });

    test(
      'what the sheet writes, the core takes and words',
      () {
        LifeView life() => LifeView.parse(brain.lifeWith(now, '{}'));
        expect(life().workHours, isNull, reason: 'never asked');
        brain.lifeOp('work_hours', <String, Object?>{
          'slots': <Map<String, Object?>>[
            for (final String d in <String>['mon', 'tue', 'wed', 'thu', 'fri'])
              <String, Object?>{'day': d, 'start': 540, 'end': 1080},
          ],
        }, at: now);
        expect(life().workHours?.said, 'Mon to Fri, 9 to 6');
        expect(life().workHours?.slots, hasLength(5));
        brain.lifeOp('work_hours', <String, Object?>{
          'slots': <Object?>[],
        }, at: now.add(const Duration(minutes: 1)));
        expect(life().workHours?.said, 'No fixed hours');
      },
      skip: hostCore ? false : noHostCore,
    );

    test(
      'the switch\'s word is the core\'s, and means nothing alone',
      () {
        Map<String, Object?> signals() =>
            jsonDecode(brain.signals()) as Map<String, Object?>;
        brain.allowSignal('meeting_titles', true, at: now);
        expect(
          signals()['meeting_titles'],
          false,
          reason: 'not without the calendar',
        );
        brain.allowSignal(
          'calendar',
          true,
          at: now.add(const Duration(minutes: 1)),
        );
        expect(signals()['meeting_titles'], true);
        brain.allowSignal(
          'calendar',
          false,
          at: now.add(const Duration(minutes: 2)),
        );
        expect(
          signals()['meeting_titles'],
          false,
          reason: 'gone with the calendar',
        );
      },
      skip: hostCore ? false : noHostCore,
    );
  });
}
