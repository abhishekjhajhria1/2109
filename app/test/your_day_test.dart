/// Today in the new look (ADR-0191), built from a literal core answer in the
/// shape `brain_day` sends - `said_from`, `free`, `earlier`, and each
/// block's `fill`, `fill_word` and `tick` - never from a mock.
library;

import 'dart:convert';

import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/kit.dart' show PaperPress, PenTick;
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/design/paper/type.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/your_day.dart';
import 'package:constellation/screens/day_tiles.dart';
import 'package:constellation/sheets/due.dart' show DueSheet;
import 'package:constellation/sheets/edit_today.dart' show EditTodaySheet;
import 'package:constellation/sheets/get_back.dart' show GetBackSheet;
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'day_answer.dart';
import 'fonts.dart';

Future<List<(String, Map<String, Object?>)>> _pump(
  WidgetTester tester, {
  DateTime? at,
  String? day,
  RowColour rows = RowColour.calm,
  RowSpacing spacing = RowSpacing.roomy,
  bool still = false,
  CoreView? view,
  VoidCallback? onReview,
  Size size = const Size(390, 1400),
  double scale = 1.0,
}) async {
  final List<(String, Map<String, Object?>)> written =
      <(String, Map<String, Object?>)>[];
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        disableAnimations: still,
        textScaler: TextScaler.linear(scale),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          // Keyed by the setting: the host reads `initial` once.
          key: ValueKey<(RowColour, RowSpacing)>((rows, spacing)),
          initial: Settings(rows: rows, spacing: spacing),
          child: Chrome(
            palette: Palette.light,
            child: Shell(
              destinations: const <Dest>[Dest.today],
              build: (BuildContext context, Dest dest) => YourDay(
                view: view ?? dayView(day ?? dayAnswer()),
                clock: () => at ?? dayNow,
                onReview: onReview,
                write: (String kind, Map<String, Object?> f) =>
                    written.add((kind, f)),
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

  testWidgets('the sentence is the core\'s, chosen by the clock', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    expect(find.text('Thursday 10 December'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Ratios review now, then Physics at 11.'),
      findsOneWidget,
    );
    await _pump(tester, at: DateTime(2026, 12, 10, 10, 40));
    expect(
      find.bySemanticsLabel('Physics at 11, then the DBMS assignment.'),
      findsOneWidget,
    );
  });

  testWidgets('with nothing left to say, the core\'s lead stands', (
    WidgetTester tester,
  ) async {
    final Map<String, Object?> empty =
        jsonDecode(dayAnswer(earlier: <Map<String, Object?>>[]))
            as Map<String, Object?>;
    empty['blocks'] = <Object?>[];
    empty['said_from'] = <Object?>[];
    empty['free'] = <Object?>[];
    empty['said'] = '';
    await _pump(tester, day: jsonEncode(empty));
    expect(find.bySemanticsLabel('Nothing due.'), findsOneWidget);
    expect(find.text('Start'), findsNothing, reason: 'nothing is due');
  });

  testWidgets('after the last thing, cards still due keep a way in', (
    WidgetTester tester,
  ) async {
    final Map<String, Object?> after =
        jsonDecode(dayAnswer(earlier: <Map<String, Object?>>[]))
            as Map<String, Object?>;
    after['blocks'] = <Object?>[];
    after['said_from'] = <Object?>[];
    after['free'] = <Object?>[];
    after['said'] = '';
    int opened = 0;
    await _pump(
      tester,
      view: dayView(
        jsonEncode(after),
        due: 10,
        headline: '10 cards due, about 5 minutes.',
      ),
      onReview: () => opened++,
    );
    expect(
      find.bySemanticsLabel('10 cards due, about 5 minutes.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('one sentence in Bricolage, and only one', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    final Iterable<Text> bricolage = tester
        .widgetList<Text>(find.byType(Text))
        .where((Text t) => t.style?.fontFamily == sayFamily);
    final Set<String> sentences = <String>{
      for (final Text t in bricolage)
        tester
                    .element(find.byWidget(t))
                    .findAncestorWidgetOfExactType<Wrap>() !=
                null
            ? 'say'
            : t.data ?? '',
    };
    expect(sentences, <String>{'say'});
  });

  testWidgets('now is the review, bigger, with Start; later rows follow', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('Ratios review'), findsOneWidget);
    expect(find.text('5 cards, about 8 minutes.'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Needs you'), findsOneWidget);
    expect(
      find.text('From Saekhi'),
      findsOneWidget,
      reason: "the assistant's own card is not a bare name",
    );
    // A row of one line stands at the row's 56 points, not the tick's
    // height plus padding.
    double rowOf(String title) => tester
        .getSize(
          find
              .ancestor(of: find.text(title), matching: find.byType(PaperPress))
              .first,
        )
        .height;
    expect(rowOf('Physics'), 56);
    expect(rowOf('Maths'), greaterThan(56), reason: 'Did you go? under it');
    expect(find.text('Later today'), findsOneWidget);
    expect(find.text('Free until 3:00'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Free until 3:00')).dy,
      lessThan(tester.getTopLeft(find.text('DBMS assignment')).dy),
      reason: 'the free stretch sits before the row it runs up to',
    );
    expect(find.text('Did you go?'), findsOneWidget, reason: 'Maths asks');
  });

  // ADR-0128 §3, drawn again since ADR-0205: *Start Study mode* sits under
  // the study block on now or next, and only where the core's `focus` says
  // it may be offered - allowed, and a block of study.
  testWidgets('Study mode is offered under now only where the core says so', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    expect(find.text('Start Study mode'), findsNothing, reason: 'not allowed');

    final Map<String, Object?> day =
        jsonDecode(dayAnswer()) as Map<String, Object?>;
    final List<Object?> blocks = day['blocks']! as List<Object?>;
    (blocks.first! as Map<String, Object?>)['focus'] = true;
    await _pump(tester, day: jsonEncode(day));
    expect(find.text('Start Study mode'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Start Study mode')).dy,
      greaterThan(tester.getTopLeft(find.text('Ratios review')).dy),
      reason: 'under the study block on now',
    );
    expect(
      tester.getTopLeft(find.text('Start Study mode')).dy,
      lessThan(tester.getTopLeft(find.text('Needs you')).dy),
    );
  });

  testWidgets('each tick writes the op the core named, and only that', (
    WidgetTester tester,
  ) async {
    final List<(String, Map<String, Object?>)> written = await _pump(tester);
    // Physics at 11 has not begun at 10:20: the core gave it no tick, so
    // there is none to press - a mark before a class is not attendance.
    expect(find.bySemanticsLabel(RegExp('^Physics, mark')), findsNothing);
    await tester.tap(find.bySemanticsLabel('DBMS assignment, mark as done'));
    await tester.pumpAndSettle();
    expect(written.last.$1, 'task_done');
    expect(written.last.$2, <String, Object?>{'task': 't-dbms', 'done': true});
    await tester.tap(find.bySemanticsLabel('Maths, mark as attended'));
    await tester.pumpAndSettle();
    expect(written.last.$1, 'class_marked');
    expect(written.last.$2, <String, Object?>{
      'course': 'maths',
      'attended': true,
    });
    // A done task can be taken back: TaskDone has an inverse.
    await tester.tap(find.bySemanticsLabel('Call the bank, done'));
    await tester.pumpAndSettle();
    expect(written.last.$1, 'task_done');
    expect(written.last.$2, <String, Object?>{'task': 't-bank', 'done': false});
    // The gym, logged: its tick is drawn, and a tap writes nothing.
    final int before = written.length;
    expect(
      find.bySemanticsLabel(RegExp(r'^Gym, 7:00, Exercise, done$')),
      findsOne,
      reason: 'a tick that cannot be pressed is said by its row',
    );
    await tester.tap(
      find.descendant(
        of: find.ancestor(of: find.text('Gym'), matching: find.byType(Row)),
        matching: find.byType(PenTick),
      ),
    );
    await tester.pumpAndSettle();
    expect(written, hasLength(before));
    // The review cannot be ticked: it has no tick at all.
    expect(find.bySemanticsLabel(RegExp('^Ratios review, mark')), findsNothing);
  });

  testWidgets('a filled row says its kind, not only its colour (I-35)', (
    WidgetTester tester,
  ) async {
    await _pump(tester, rows: RowColour.pastel);
    expect(find.bySemanticsLabel(RegExp(r'^Physics, 11:00, Class$')), findsOne);
    expect(
      find.bySemanticsLabel(RegExp(r'^DBMS assignment, 3:00, Due today$')),
      findsOne,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Ratios review, now, Study, 5 cards, about 8 minutes\.$'),
      ),
      findsOne,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Call the bank, 9:00, Personal, done$')),
      findsOne,
      reason: 'done is said as well as struck',
    );
  });

  testWidgets('four rows already held fold into one line, opened by a tap', (
    WidgetTester tester,
  ) async {
    Map<String, Object?> held(int h, String title) => <String, Object?>{
      ...dayBlock(
        kind: 'task',
        h: h,
        minutes: 10,
        title: title,
        task: 't-$h',
        tick: 'task_done',
      ),
      'mark': 'done',
      'untick': true,
    };
    await _pump(
      tester,
      day: dayAnswer(
        earlier: <Map<String, Object?>>[
          held(6, 'One'),
          held(7, 'Two'),
          held(8, 'Three'),
          held(9, 'Four'),
        ],
      ),
    );
    expect(find.text('One'), findsNothing);
    expect(find.textContaining('One, Two, Three, Four'), findsOneWidget);
    await tester.tap(find.textContaining('One, Two, Three, Four'));
    await tester.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);
    expect(find.text('Four'), findsOneWidget);
  });

  group('a working day (ADR-0192)', () {
    double top(WidgetTester tester, String text) =>
        tester.getTopLeft(find.text(text)).dy;

    testWidgets('work hours are a line before the meeting inside them, and '
        'the meeting is a row by its name', (WidgetTester tester) async {
      await _pump(tester, day: workDayAnswer());
      expect(find.text('At work until 6:00'), findsOneWidget);
      expect(find.text('Design review'), findsOneWidget);
      expect(find.text('Busy'), findsOneWidget);
      expect(
        top(tester, 'At work until 6:00'),
        lessThan(top(tester, 'Design review')),
        reason: 'the meeting at 2 sits inside work that began at 9',
      );
      expect(top(tester, 'Design review'), lessThan(top(tester, 'Busy')));
      expect(
        find.ancestor(
          of: find.text('At work until 6:00'),
          matching: find.byType(PaperPress),
        ),
        findsNothing,
        reason: 'a line, not a row: nothing to open or tick',
      );
    });

    testWidgets('with the meetings over, work still says until when', (
      WidgetTester tester,
    ) async {
      await _pump(tester, day: workDayAnswer(), at: DateTime(2026, 12, 10, 17));
      expect(find.text('At work until 6:00'), findsOneWidget);
      expect(
        top(tester, 'At work until 6:00'),
        lessThan(top(tester, 'Needs you')),
      );
    });

    testWidgets('once work is over, its line is gone', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        day: workDayAnswer(),
        at: DateTime(2026, 12, 10, 18, 30),
      );
      expect(find.text('At work until 6:00'), findsNothing);
    });

    testWidgets('work after the last row is later today', (
      WidgetTester tester,
    ) async {
      final Map<String, Object?> early =
          jsonDecode(workDayAnswer()) as Map<String, Object?>;
      early['blocks'] = <Object?>[
        dayBlock(kind: 'exercise', h: 7, minutes: 45, title: 'Gym'),
      ];
      await _pump(
        tester,
        day: jsonEncode(early),
        at: DateTime(2026, 12, 10, 6, 30),
      );
      expect(find.text('Later today'), findsOneWidget);
      expect(find.text('At work until 6:00'), findsOneWidget);
      expect(top(tester, 'Gym'), lessThan(top(tester, 'Later today')));
      expect(
        top(tester, 'Later today'),
        lessThan(top(tester, 'At work until 6:00')),
      );
    });
  });

  testWidgets('Week shows the core\'s line for each day, and Day comes back', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('A light day. Call the bank.'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Saturday, Mock CAT. Monday, Physics test.'),
      findsOneWidget,
    );
    expect(find.text('Later today'), findsNothing);
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('Later today'), findsOneWidget);
  });

  testWidgets('a pinch in shows the week, a spread brings the day back', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    final Offset c = tester.getCenter(find.text('Physics'));
    final TestGesture a = await tester.startGesture(c - const Offset(80, 0));
    final TestGesture b = await tester.startGesture(c + const Offset(80, 0));
    await a.moveTo(c - const Offset(20, 0));
    await b.moveTo(c + const Offset(20, 0));
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(find.text('A light day. Call the bank.'), findsOneWidget);
  });

  testWidgets('under Reduce Motion the week is there within 150 ms', (
    WidgetTester tester,
  ) async {
    await _pump(tester, still: true);
    await tester.tap(find.text('Week'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('A light day. Call the bank.'), findsOneWidget);
    final Opacity o = tester.widget<Opacity>(
      find
          .ancestor(
            of: find.text('A light day. Call the bank.'),
            matching: find.byType(Opacity),
          )
          .first,
    );
    expect(o.opacity, 1);
  });

  testWidgets('Calm draws hairlines and no fills; Pastel the other way', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    bool filled(WidgetTester t) => t
        .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
        .any((AnimatedOpacity a) {
          final Widget c = a.child!;
          return a.opacity == 1 &&
              c is DecoratedBox &&
              (c.decoration as BoxDecoration).color == Paper.light.fillClass;
        });
    expect(filled(tester), isFalse);
    await _pump(tester, rows: RowColour.pastel);
    expect(filled(tester), isTrue);
  });

  test('Row colour survives a restart, and an unknown word is Calm', () {
    const Settings chosen = Settings(rows: RowColour.pastel);
    expect(Settings.fromJson(chosen.toJson()).rows, RowColour.pastel);
    expect(Settings.fromJson('{}').rows, RowColour.calm);
    expect(Settings.fromJson('{"rows":"neon"}').rows, RowColour.calm);
  });

  testWidgets('the Row colour switch turns the day to Pastel and back', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(390, 1400)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SettingsHost(
            child: Chrome(
              palette: Palette.light,
              child: Shell(
                destinations: const <Dest>[Dest.today],
                build: (BuildContext context, Dest dest) => Column(
                  children: <Widget>[
                    const RowColourPicker(),
                    Expanded(
                      child: YourDay(
                        view: dayView(dayAnswer()),
                        clock: () => dayNow,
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
    bool filled() => tester
        .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
        .any(
          (AnimatedOpacity a) =>
              a.opacity == 1 &&
              a.child is DecoratedBox &&
              ((a.child! as DecoratedBox).decoration as BoxDecoration).color ==
                  Paper.light.fillClass,
        );
    expect(filled(), isFalse, reason: 'Calm by default');
    await tester.tap(find.text('Pastel'));
    await tester.pumpAndSettle();
    expect(filled(), isTrue);
    await tester.tap(find.text('Calm'));
    await tester.pumpAndSettle();
    expect(filled(), isFalse);
  });

  group('a row\'s sheet', () {
    testWidgets('a class not begun offers no mark; one that ended asks', (
      WidgetTester tester,
    ) async {
      final List<(String, Map<String, Object?>)> written = await _pump(tester);
      await tester.tap(find.text('Physics'));
      await tester.pumpAndSettle();
      expect(find.text('I was there'), findsNothing);
      expect(find.text('Missed it'), findsNothing);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Maths'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('I was there'));
      await tester.pumpAndSettle();
      expect(written, hasLength(1));
      expect(written.single.$1, 'class_marked');
      expect(written.single.$2, <String, Object?>{
        'course': 'maths',
        'attended': true,
      });
    });

    testWidgets('a row that stands writes nothing again', (
      WidgetTester tester,
    ) async {
      final List<(String, Map<String, Object?>)> written = await _pump(tester);
      // The gym, logged this morning: read, not logged twice.
      await tester.tap(find.text('Gym'));
      await tester.pumpAndSettle();
      expect(find.text('Done'), findsNothing);
      expect(find.text('Skip'), findsNothing);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      // The bank, called: the list is still a way on, Done is not.
      await tester.tap(find.text('Call the bank'));
      await tester.pumpAndSettle();
      expect(find.text('Done'), findsNothing);
      expect(find.text('Open To do'), findsOne);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(written, isEmpty);
      // A task still open is done from its sheet, said as done.
      await tester.tap(find.text('DBMS assignment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(written, hasLength(1));
      expect(written.single.$1, 'task_done');
      expect(written.single.$2, <String, Object?>{
        'task': 't-dbms',
        'done': true,
      });
    });

    testWidgets('caught while it closes, it still goes', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('DBMS assignment'));
      await tester.pumpAndSettle();
      // The sheet's head, where a finger grabs it.
      final Offset head =
          tester.getTopLeft(find.text('Close')) + const Offset(-120, 8);
      await tester.tap(find.text('Close'));
      await tester.pump(const Duration(milliseconds: 16));
      // A finger on the sheet the frame after Close, as it starts home.
      final TestGesture finger = await tester.startGesture(head);
      for (int i = 0; i < 6; i++) {
        await finger.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('Close'), findsNothing, reason: 'the sheet is gone');
    });
  });

  group('Due soon (feat-deadlines)', () {
    testWidgets(
      'sits at the foot of the day, late first, the exam untickable',
      (WidgetTester tester) async {
        final List<(String, Map<String, Object?>)> written = await _pump(
          tester,
        );
        double top(String text) => tester.getTopLeft(find.text(text).first).dy;
        expect(find.text('Due soon'), findsOneWidget);
        expect(
          top('Due soon'),
          greaterThan(top('DBMS assignment')),
          reason: 'below Later today, where the owner chose',
        );
        final List<double> order = <double>[
          top('Lab report'),
          top('Essay draft'),
          top('GMAT'),
          top('Pay the hostel fee'),
        ];
        expect(
          order,
          List<double>.of(order)..sort(),
          reason: 'the core\'s order',
        );
        expect(
          find.text('Was due yesterday'),
          findsOneWidget,
          reason: 'the core\'s line, as sent',
        );
        expect(
          find.bySemanticsLabel(
            RegExp(r'^Lab report, Yesterday, Deadline, Was due yesterday$'),
          ),
          findsOne,
          reason: 'said in full, never by its colour alone (I-35)',
        );
        expect(find.bySemanticsLabel(RegExp('^GMAT, mark')), findsNothing);
        await tester.tap(find.bySemanticsLabel('Essay draft, mark as done'));
        await tester.pumpAndSettle();
        expect(written.last.$1, 'task_done');
        expect(written.last.$2, <String, Object?>{
          'task': 't-essay',
          'done': true,
        });
      },
    );

    testWidgets(
      'a deadline opens to when it is due, where from and when it rings',
      (WidgetTester tester) async {
        final List<(String, Map<String, Object?>)> written = await _pump(
          tester,
        );
        await tester.tap(find.text('Essay draft').first);
        await tester.pumpAndSettle();
        expect(
          find.text('Due tomorrow, by the end of the day'),
          findsOneWidget,
        );
        expect(find.text('Deadline · From a note'), findsOneWidget);
        expect(
          find.text('Reminders tonight at 8:00 pm and tomorrow at 9:00 am'),
          findsOneWidget,
        );
        expect(find.text('Later'), findsOneWidget);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(written.last.$1, 'task_done');
        expect(written.last.$2, <String, Object?>{
          'task': 't-essay',
          'done': true,
        });
      },
    );

    testWidgets('the exam opens to read, with nothing to press', (
      WidgetTester tester,
    ) async {
      final List<(String, Map<String, Object?>)> written = await _pump(tester);
      await tester.tap(find.text('GMAT').first);
      await tester.pumpAndSettle();
      expect(find.text('Your exam is on Saturday'), findsOneWidget);
      expect(find.text('Done'), findsNothing);
      expect(find.text('Later'), findsNothing);
      expect(written, isEmpty);
    });

    testWidgets('with nothing due this week, there is no list', (
      WidgetTester tester,
    ) async {
      await _pump(tester, day: dayAnswer(dueSoon: <Map<String, Object?>>[]));
      expect(find.text('Due soon'), findsNothing);
    });
  });

  group('Get back to (ADR-0194)', () {
    testWidgets(
      'sits under the day and above Due soon, the longest waiting first',
      (WidgetTester tester) async {
        final List<(String, Map<String, Object?>)> written = await _pump(
          tester,
          day: dayAnswer(getBackTo: getBackAnswer()),
        );
        double top(String text) => tester.getTopLeft(find.text(text).first).dy;
        expect(find.text('Get back to'), findsOneWidget);
        expect(
          top('Get back to'),
          greaterThan(top('DBMS assignment')),
          reason: 'under the day, where the owner chose',
        );
        expect(top('Get back to'), lessThan(top('Due soon')));
        final List<double> order = <double>[
          top('Riya'),
          top('Aman'),
          top('Mom'),
        ];
        expect(order, List<double>.of(order)..sort(), reason: 'the core\'s');
        expect(find.text('WhatsApp, while you were busy'), findsOneWidget);
        expect(
          find.bySemanticsLabel(
            RegExp(r'^Aman, 9:12, Personal, WhatsApp, while you were busy$'),
          ),
          findsOne,
          reason: 'said in full, never by its colour alone (I-35)',
        );
        await tester.tap(find.bySemanticsLabel('Aman, mark as done'));
        await tester.pumpAndSettle();
        expect(written.last.$1, 'task_done');
        expect(written.last.$2, <String, Object?>{
          'task': 't-aman',
          'done': true,
        });
      },
    );

    testWidgets('a person opens to when they wrote and when it rings', (
      WidgetTester tester,
    ) async {
      final List<(String, Map<String, Object?>)> written = await _pump(
        tester,
        day: dayAnswer(getBackTo: getBackAnswer()),
      );
      await tester.tap(find.text('Mom').first);
      await tester.pumpAndSettle();
      expect(find.text('Get back to Mom about the match'), findsOneWidget);
      expect(
        find.text("Wrote on WhatsApp at 9:40 am. Told you'd reply later"),
        findsOneWidget,
      );
      expect(
        find.text('Reminder at 12:00 pm, when class ends'),
        findsOneWidget,
      );
      expect(
        find.text('Open WhatsApp'),
        findsNothing,
        reason: 'not one of the reader\'s people with a number',
      );
      expect(find.text('Later'), findsOneWidget);
      await tester.tap(find.text('Replied'));
      await tester.pumpAndSettle();
      expect(written.last.$1, 'task_done');
      expect(written.last.$2, <String, Object?>{'task': 't-mom', 'done': true});
    });

    testWidgets('with nobody to get back to, there is no group', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      expect(find.text('Get back to'), findsNothing);
    });
  });

  group('Sections (ADR-0195)', () {
    String withSections(List<Map<String, Object?>> sections) =>
        dayAnswer(getBackTo: getBackAnswer(), sections: sections);

    testWidgets('draws the core\'s sections in its order, and nothing it '
        'left out', (WidgetTester tester) async {
      await _pump(
        tester,
        day: withSections(<Map<String, Object?>>[
          section('money', 'Money', <Map<String, Object?>>[
            sectionLine('₹240 spent today', 'money', sub: '₹1,120 this week'),
          ]),
          section('due_soon', 'Due soon'),
          section('review', 'Review', <Map<String, Object?>>[
            sectionLine('12 cards · about 6 min', 'review', action: 'Start'),
          ]),
        ]),
      );
      double top(String text) => tester.getTopLeft(find.text(text).first).dy;
      expect(find.text('₹240 spent today'), findsOneWidget);
      expect(find.text('₹1,120 this week'), findsOneWidget);
      expect(top('Money'), lessThan(top('Due soon')));
      expect(top('Due soon'), lessThan(top('Review')));
      expect(
        top('Money'),
        greaterThan(top('DBMS assignment')),
        reason: 'after the timeline',
      );
      // The day holds three people to get back to, and the reader took the
      // section off: neither its name nor its rows are drawn.
      expect(find.text('Get back to'), findsNothing);
      expect(find.text('Riya'), findsNothing);
    });

    testWidgets('with every section off, the timeline stands alone', (
      WidgetTester tester,
    ) async {
      await _pump(tester, day: withSections(<Map<String, Object?>>[]));
      expect(find.text('Due soon'), findsNothing);
      expect(find.text('Get back to'), findsNothing);
      expect(find.text('DBMS assignment'), findsOneWidget);
      expect(find.text('Edit Today'), findsOneWidget, reason: 'the way back');
    });

    testWidgets('Start on the review line starts the review', (
      WidgetTester tester,
    ) async {
      int started = 0;
      await _pump(
        tester,
        onReview: () => started++,
        day: withSections(<Map<String, Object?>>[
          section('review', 'Review', <Map<String, Object?>>[
            sectionLine('12 cards · about 6 min', 'review', action: 'Start'),
          ]),
        ]),
      );
      await tester.tap(find.text('Start').last);
      await tester.pump();
      expect(started, 1);
      await tester.tap(find.text('12 cards · about 6 min'));
      await tester.pump();
      expect(started, 2, reason: 'the line does what its button does');
    });

    testWidgets('Edit Today stands at the foot, and a held name opens it', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      await tester.ensureVisible(find.text('Edit Today'));
      await tester.tap(find.text('Edit Today'));
      await tester.pumpAndSettle();
      expect(find.byType(EditTodaySheet), findsOneWidget);
      // Closed, then opened again from a section's name.
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(EditTodaySheet), findsNothing);
      await tester.longPress(find.text('Due soon'));
      await tester.pumpAndSettle();
      expect(find.byType(EditTodaySheet), findsOneWidget);
    });
  });

  group('Tiles (ADR-0195 §6)', () {
    String withSections(List<Map<String, Object?>> sections) =>
        dayAnswer(getBackTo: getBackAnswer(), sections: sections);

    final Map<String, Object?> review = section(
      'review',
      'Review',
      <Map<String, Object?>>[
        sectionLine('12 cards · about 6 min', 'review', action: 'Start'),
      ],
      dayTile(
        '12 cards',
        'review',
        line: 'About 6 min',
        button: tileButton('Start'),
        fill: 'study',
      ),
    );
    final Map<String, Object?> water = section(
      'food_water',
      'Food and water',
      <Map<String, Object?>>[sectionLine('2 glasses of water', 'food_water')],
      dayTile(
        '2 of 8',
        'food_water',
        line: 'glasses of water today',
        progress: 25,
        button: tileButton('Add a glass', plus: true, does: 'glass'),
        fill: 'exercise',
      ),
    );
    final Map<String, Object?> money = section(
      'money',
      'Money',
      <Map<String, Object?>>[sectionLine('₹240 spent today', 'money')],
      dayTile(
        '₹240',
        'money',
        line: 'spent today',
        button: tileButton('Add what you spent', plus: true),
        fill: 'personal',
      ),
    );

    testWidgets('two tiles in a row sit side by side, a third stands alone, '
        'and a list stays rows', (WidgetTester tester) async {
      await _pump(
        tester,
        day: withSections(<Map<String, Object?>>[
          review,
          water,
          money,
          section('due_soon', 'Due soon'),
        ]),
      );
      final Finder reviewTile = find.byKey(
        const ValueKey<String>('tile-review'),
      );
      final Finder waterTile = find.byKey(
        const ValueKey<String>('tile-food_water'),
      );
      final Finder moneyTile = find.byKey(const ValueKey<String>('tile-money'));
      expect(find.byType(DayTileCard), findsNWidgets(3));
      expect(
        tester.getTopLeft(reviewTile).dy,
        tester.getTopLeft(waterTile).dy,
        reason: 'a pair shares a top',
      );
      expect(
        tester.getSize(reviewTile).height,
        tester.getSize(waterTile).height,
        reason: 'and a height',
      );
      expect(tester.getTopLeft(waterTile).dx, greaterThan(150));
      expect(
        tester.getSize(moneyTile).width,
        greaterThan(tester.getSize(reviewTile).width * 1.8),
        reason: 'the lone tile takes the whole width',
      );
      expect(
        tester.getTopLeft(moneyTile).dy,
        greaterThan(tester.getBottomLeft(reviewTile).dy),
      );
      // Every word is the core's; a tile's lines are not drawn as rows too.
      expect(find.text('12 cards'), findsOneWidget);
      expect(find.text('About 6 min'), findsOneWidget);
      expect(find.text('glasses of water today'), findsOneWidget);
      expect(find.text('12 cards · about 6 min'), findsNothing);
      expect(find.text('₹240 spent today'), findsNothing);
      // Due soon is a list to tick, so its rows are the day's own.
      expect(find.text('Lab report'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Due soon')).dy,
        greaterThan(tester.getBottomLeft(moneyTile).dy),
      );
      expect(
        tester.getSemantics(reviewTile),
        matchesSemantics(
          label: 'Review, 12 cards, About 6 min',
          isButton: true,
          hasTapAction: true,
          hasLongPressAction: true,
          onLongPressHint: 'Edit Today',
          children: <Matcher>[
            matchesSemantics(
              label: 'Start',
              isButton: true,
              hasTapAction: true,
            ),
          ],
        ),
      );
    });

    testWidgets('a tap opens what the tile names; Start starts the review', (
      WidgetTester tester,
    ) async {
      int started = 0;
      await _pump(
        tester,
        onReview: () => started++,
        day: withSections(<Map<String, Object?>>[review]),
      );
      await tester.tap(find.text('12 cards'));
      await tester.pump();
      expect(started, 1);
      await tester.tap(find.bySemanticsLabel('Start').last);
      await tester.pump();
      expect(started, 2);
    });

    testWidgets('the plus on the water tile records a glass, nothing else', (
      WidgetTester tester,
    ) async {
      final List<(String, Map<String, Object?>)> written = await _pump(
        tester,
        day: withSections(<Map<String, Object?>>[water]),
      );
      await tester.tap(find.bySemanticsLabel('Add a glass'));
      await tester.pumpAndSettle();
      expect(written.single.$1, 'water');
      expect(written.single.$2, <String, Object?>{'glasses': 1});
      expect(find.byType(EditTodaySheet), findsNothing);
    });

    testWidgets('the person on a Get back to tile, and the deadline on a Due '
        'soon tile, open their own sheets', (WidgetTester tester) async {
      await _pump(
        tester,
        day: withSections(<Map<String, Object?>>[
          section(
            'get_back_to',
            'Get back to',
            const <Map<String, Object?>>[],
            dayTile(
              'Aman',
              'get_back_to',
              words: true,
              id: 't-aman',
              line: 'and 1 more',
              fill: 'personal',
            ),
          ),
          section(
            'due_soon',
            'Due soon',
            const <Map<String, Object?>>[],
            dayTile(
              'Lab report',
              'due_soon',
              words: true,
              id: 't-lab',
              line: 'Tomorrow, and 2 more',
              fill: 'deadline',
            ),
          ),
        ]),
      );
      await tester.tap(find.text('Aman'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<GetBackSheet>(find.byType(GetBackSheet)).item.task,
        't-aman',
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lab report'));
      await tester.pumpAndSettle();
      expect(tester.widget<DueSheet>(find.byType(DueSheet)).item.task, 't-lab');
    });

    testWidgets('a held tile opens Edit Today', (WidgetTester tester) async {
      await _pump(tester, day: withSections(<Map<String, Object?>>[money]));
      await tester.longPress(find.text('₹240'));
      await tester.pumpAndSettle();
      expect(find.byType(EditTodaySheet), findsOneWidget);
    });

    testWidgets('at 200% on the narrowest phone a pair stacks, whole', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        size: const Size(360, 2400),
        scale: 2.0,
        day: withSections(<Map<String, Object?>>[review, water]),
      );
      expect(tester.takeException(), isNull);
      final Finder reviewTile = find.byKey(
        const ValueKey<String>('tile-review'),
      );
      final Finder waterTile = find.byKey(
        const ValueKey<String>('tile-food_water'),
      );
      expect(
        tester.getTopLeft(waterTile).dy,
        greaterThan(tester.getBottomLeft(reviewTile).dy),
        reason: 'each half would be under 150 at twice the size',
      );
      expect(
        tester.getSize(reviewTile).width,
        closeTo(360 - 2 * PaperSpace.fillInset, 0.5),
      );
    });

    testWidgets('a figure that changes rolls up, and simply changes under '
        'Reduce Motion', (WidgetTester tester) async {
      String withGlasses(String figure) => withSections(<Map<String, Object?>>[
        section(
          'food_water',
          'Food and water',
          const <Map<String, Object?>>[],
          dayTile(figure, 'food_water', fill: 'exercise'),
        ),
      ]);
      await _pump(tester, day: withGlasses('2 glasses'));
      await _pump(tester, day: withGlasses('3 glasses'));
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('3 glasses'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('2 glasses'), findsNothing);

      await _pump(tester, still: true, day: withGlasses('4 glasses'));
      expect(find.byType(SlideTransition), findsNothing);
      expect(find.text('4 glasses'), findsOneWidget);
    });
  });

  group('Row spacing (ADR-0195 §5)', () {
    test('Roomy is where everyone starts, and the choice survives a '
        'restart', () {
      expect(const Settings().spacing, RowSpacing.roomy);
      expect(Settings.fromJson('{}').spacing, RowSpacing.roomy);
      for (final RowSpacing r in RowSpacing.values) {
        expect(
          Settings.fromJson(Settings(spacing: r).toJson()).spacing,
          r,
          reason: '${r.label} survives a restart',
        );
      }
    });

    testWidgets('Compact packs the day closer, and no row drops under 48', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      final double roomy = tester.getTopLeft(find.text('Due soon')).dy;
      await _pump(tester, spacing: RowSpacing.compact);
      final double compact = tester.getTopLeft(find.text('Due soon')).dy;
      expect(compact, lessThan(roomy), reason: 'the same day, closer');
      for (final Element row in find.byType(PaperPress).evaluate()) {
        final double h = row.size!.height;
        if (h > 0) expect(h, greaterThanOrEqualTo(44));
      }
      for (final String title in <String>['Physics', 'DBMS assignment']) {
        final Finder press = find
            .ancestor(of: find.text(title), matching: find.byType(PaperPress))
            .first;
        expect(
          tester.getSize(press).height,
          greaterThanOrEqualTo(48),
          reason: '$title keeps a finger\'s room',
        );
      }
    });
  });
}
