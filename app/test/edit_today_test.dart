/// Edit Today (ADR-0195): the setup in force, every section with its line,
/// and the whole list written again on every change.
///
/// The sheet is read from a literal core answer ([compositionAnswer]), and
/// once through the real compiled core, so the field names the sheet reads
/// are the ones the core sends. Skipped loudly without a host core.
library;

import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/brain.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/edit_today.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'day_answer.dart';
import 'fonts.dart';
import 'walk.dart' show hostCore, noHostCore;

/// What the sheet wrote: the setup, the list in order, and the tiles.
typedef Written = List<(String, List<String>, List<String>)>;

Future<Written> _pump(
  WidgetTester tester,
  String composition, {
  Size size = const Size(390, 1600),
  double scale = 1.0,
}) async {
  final Written written = <(String, List<String>, List<String>)>[];
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      // WidgetsApp gives the app both of these; the reorderable list reads
      // its screen-reader words from the localizations.
      child: Localizations(
        locale: const Locale('en'),
        delegates: const <LocalizationsDelegate<Object?>>[
          DefaultWidgetsLocalizations.delegate,
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SettingsHost(
            child: Chrome(
              palette: Palette.light,
              // The app's shell has an Overlay at its top (main.dart); the
              // drag lifts a section into it.
              child: Overlay(
                initialEntries: <OverlayEntry>[
                  OverlayEntry(
                    builder: (BuildContext _) => SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: EditTodaySheet(
                        composition: CompositionView.parse(composition),
                        write:
                            (
                              String setup,
                              List<String> sections,
                              List<String> tiles,
                            ) => written.add((setup, sections, tiles)),
                      ),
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
  return written;
}

void main() {
  setUpAll(loadShippedFonts);

  group('through the real core', () {
    late Directory dir;
    late Brain brain;
    final DateTime now = DateTime(2026, 12, 10, 10, 20);

    setUp(() {
      if (!hostCore) return;
      dir = Directory.systemTemp.createTempSync('saekhi-edit-today');
      brain = Brain.open('${dir.path}/ops.jsonl');
    });

    tearDown(() {
      if (!hostCore) return;
      brain.close();
      dir.deleteSync(recursive: true);
    });

    test(
      'a reader who never chose has Just the day, and every section listed',
      () {
        final CompositionView view = CompositionView.parse(brain.composition());
        expect(view.setup, 'just_the_day');
        expect(view.said, 'Just the day');
        expect(view.chosen, isFalse);
        expect(view.on, <String>['get_back_to', 'due_soon']);
        expect(view.sections, hasLength(11));
        expect(view.sections.first.about, "People you said you'd reply to");
        expect(view.setups.map((SetupChoice s) => s.name), <String>[
          'Student',
          'Work',
          'Learner',
          'Just the day',
        ]);
        expect(view.setups.first.sections, <String>[
          'due_soon',
          'timetable',
          'get_back_to',
          'review',
          'money',
        ]);
        expect(view.setups.first.tiles, <String>[
          'timetable',
          'review',
          'money',
        ]);
        expect(view.tiles, isEmpty, reason: 'Just the day is all lists');
        final SectionChoice goals = view.sections.firstWhere(
          (SectionChoice s) => s.key == 'goals',
        );
        expect(goals.tile, isTrue, reason: 'its look once switched on');
      },
      skip: hostCore ? false : noHostCore,
    );

    test(
      'a choice is the order the day carries, every word the core\'s',
      () {
        brain.setToday(
          'work',
          <String>['money', 'goals'],
          <String>['money'],
          now,
        );
        final CompositionView view = CompositionView.parse(brain.composition());
        expect(view.setup, 'work');
        expect(view.chosen, isTrue);
        expect(view.changed, isTrue);
        expect(view.said, 'Work, changed');
        expect(view.on, <String>['money', 'goals']);
        expect(view.tiles, <String>['money']);

        final DayView day = DayView.parse(brain.day(now, '[]', null));
        expect(day.sections.map((DaySection s) => s.name), <String>[
          'Money',
          'Goals',
        ]);
        expect(day.sections.first.lines.single.title, 'Nothing spent yet');
        expect(day.sections.first.lines.single.open, 'money');
        // The week shows goals only once there are some, so the first one
        // is set in the form.
        expect(day.sections.last.lines.single.open, 'add_goal');
        // Money is a tile, every word the core's; Goals the reader made
        // rows, so it carries none.
        final DayTile money = day.sections.first.tile!;
        expect(money.figure, '₹0');
        expect(money.line, 'Nothing spent yet');
        expect(money.button?.plus, isTrue);
        expect(money.button?.does, 'open');
        expect(day.sections.last.tile, isNull);
      },
      skip: hostCore ? false : noHostCore,
    );

    test(
      'a word the core does not know is refused, not quietly dropped',
      () {
        expect(
          () => brain.setToday('work', <String>['weather'], <String>[], now),
          throwsA(isA<BrainError>()),
        );
        expect(
          () => brain.setToday('work', <String>['waiting'], <String>[], now),
          throwsA(isA<BrainError>()),
          reason: 'a band of the old Today',
        );
        expect(
          () => brain.setToday(
            'work',
            <String>['money'],
            <String>['review'],
            now,
          ),
          throwsA(isA<BrainError>()),
          reason: 'a tile for a section not on Today',
        );
        expect(CompositionView.parse(brain.composition()).chosen, isFalse);
      },
      skip: hostCore ? false : noHostCore,
    );
  });

  group('the sheet', () {
    testWidgets('shows the setup, then what is on in order, then the rest', (
      WidgetTester tester,
    ) async {
      await _pump(tester, compositionAnswer(setup: 'student'));
      expect(find.text('Student'), findsWidgets);
      for (final String name in <String>['Work', 'Learner', 'Just the day']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Back to the setup'), findsNothing);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      final List<double> on = <double>[
        top('Due soon'),
        top('Timetable'),
        top('Get back to'),
        top('Review'),
        top('Money'),
      ];
      expect(on, List<double>.of(on)..sort(), reason: "the reader's order");
      expect(top('Not on Today'), greaterThan(top('Money')));
      expect(top('Goals'), greaterThan(top('Not on Today')));
      expect(find.text('Attendance, marks, a crowded week'), findsOneWidget);
      // Five grips: one per section on Today, none off it.
      expect(find.byType(ReorderableDragStartListener), findsNWidgets(5));
      // One node per row, saying the name, its line and whether it is on.
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Timetable, Attendance, marks, a crowded week'),
        ),
        isSemantics(isChecked: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(
          find.bySemanticsLabel("Goals, How this week's goals stand"),
        ),
        isSemantics(isChecked: false, hasTapAction: true),
      );
    });

    testWidgets('a setup sends its own sections, which the core gave it', (
      WidgetTester tester,
    ) async {
      final Written written = await _pump(tester, compositionAnswer());
      await tester.tap(find.text('Learner'));
      await tester.pump();
      _wrote(written.single, 'learner', <String>[
        'review',
        'next',
        'practice',
        'due_soon',
        'come_back',
        'notes',
        'goals',
      ]);
    });

    testWidgets('untick one and the list goes without it; tick one and it '
        'joins the end', (WidgetTester tester) async {
      final Written written = await _pump(
        tester,
        compositionAnswer(setup: 'work'),
      );
      await tester.tap(
        find.bySemanticsLabel('Due soon, Deadlines this week, and your exam'),
      );
      await tester.pump();
      _wrote(written.last, 'work', <String>['get_back_to', 'goals', 'money']);

      await tester.tap(
        find.bySemanticsLabel('Practice, Hours on the skills you practise'),
      );
      await tester.pump();
      _wrote(written.last, 'work', <String>[
        'get_back_to',
        'due_soon',
        'goals',
        'money',
        'practice',
      ]);
    });

    testWidgets('changed, it says so and offers the setup back', (
      WidgetTester tester,
    ) async {
      final Written written = await _pump(
        tester,
        compositionAnswer(
          setup: 'work',
          on: <String>['money', 'goals'],
          chosen: true,
        ),
      );
      expect(find.text('Work, changed'), findsOneWidget);
      await tester.tap(find.text('Back to the setup'));
      await tester.pump();
      _wrote(written.single, 'work', <String>[
        'get_back_to',
        'due_soon',
        'goals',
        'money',
      ]);
    });

    testWidgets('dragging a section by its grip writes the new order', (
      WidgetTester tester,
    ) async {
      final Written written = await _pump(
        tester,
        compositionAnswer(setup: 'work'),
      );
      final Finder grip = find.byKey(
        const ValueKey<String>('grip-get_back_to'),
      );
      final double step =
          tester.getTopLeft(find.text('Due soon')).dy -
          tester.getTopLeft(find.text('Get back to')).dy;
      final TestGesture drag = await tester.startGesture(
        tester.getCenter(grip),
      );
      await tester.pump(const Duration(milliseconds: 100));
      for (int i = 0; i < 10; i++) {
        await drag.moveBy(Offset(0, step * 1.2 / 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await tester.pumpAndSettle();
      _wrote(written.last, 'work', <String>[
        'due_soon',
        'get_back_to',
        'goals',
        'money',
      ]);
    });

    testWidgets('with everything off it says how to add one back', (
      WidgetTester tester,
    ) async {
      await _pump(tester, compositionAnswer(on: <String>[], chosen: true));
      expect(
        find.text('Nothing after the day. Tick a section below to add it.'),
        findsOneWidget,
      );
      expect(find.byType(ReorderableDragStartListener), findsNothing);
    });

    testWidgets('Tile or Row turns one section either way, and the list '
        'stays as it was', (WidgetTester tester) async {
      final Written written = await _pump(
        tester,
        compositionAnswer(setup: 'work'),
      );
      expect(find.text('Tile'), findsNWidgets(2), reason: 'Goals and Money');
      expect(find.text('Row'), findsNWidgets(2), reason: 'the two lists');
      expect(
        tester.getSemantics(find.bySemanticsLabel('Money shows as a tile')),
        isSemantics(isButton: true, hasTapAction: true),
      );
      await tester.tap(find.byKey(const ValueKey<String>('look-money')));
      await tester.pump();
      _wrote(
        written.last,
        'work',
        <String>['get_back_to', 'due_soon', 'goals', 'money'],
        <String>['goals'],
      );
      // The sheet holds the answer it was given (the app reads the core
      // again after each write), so this turn starts from it too.
      await tester.tap(find.byKey(const ValueKey<String>('look-due_soon')));
      await tester.pump();
      _wrote(
        written.last,
        'work',
        <String>['get_back_to', 'due_soon', 'goals', 'money'],
        <String>['due_soon', 'goals', 'money'],
      );
    });

    testWidgets('changed only in a look, it says so and the setup puts the '
        'looks back too', (WidgetTester tester) async {
      final Written written = await _pump(
        tester,
        compositionAnswer(
          setup: 'work',
          tiles: <String>['goals'],
          chosen: true,
        ),
      );
      expect(find.text('Work, changed'), findsOneWidget);
      expect(find.bySemanticsLabel('Money shows as rows'), findsOneWidget);
      await tester.tap(find.text('Back to the setup'));
      await tester.pump();
      _wrote(written.single, 'work', <String>[
        'get_back_to',
        'due_soon',
        'goals',
        'money',
      ]);
    });

    testWidgets('a section ticked on joins as the look it said it takes', (
      WidgetTester tester,
    ) async {
      final Written written = await _pump(
        tester,
        compositionAnswer(setup: 'just_the_day'),
      );
      await tester.tap(find.bySemanticsLabel('Money, What you spent today'));
      await tester.pump();
      _wrote(
        written.last,
        'just_the_day',
        <String>['get_back_to', 'due_soon', 'money'],
        <String>['money'],
      );
      await tester.tap(
        find.bySemanticsLabel('Notes, Your pinned notes, then the newest'),
      );
      await tester.pump();
      _wrote(written.last, 'just_the_day', <String>[
        'get_back_to',
        'due_soon',
        'notes',
      ], <String>[]);
    });

    testWidgets('at 200% on the narrowest phone nothing overflows', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        compositionAnswer(setup: 'learner'),
        size: const Size(360, 3200),
        scale: 2.0,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Come back to'), findsOneWidget);
    });
  });
}

/// That [got] is [setup] with [sections], in order, and [tiles] - each
/// section's own look when left out.
void _wrote(
  (String, List<String>, List<String>) got,
  String setup,
  List<String> sections, [
  List<String>? tiles,
]) {
  expect(got.$1, setup);
  expect(got.$2, sections);
  expect(
    got.$3,
    tiles ??
        <String>[
          for (final String k in sections)
            if (tileByDefault.contains(k)) k,
        ],
  );
}
