/// Today in the new look (ADR-0191), built from a literal core answer in the
/// shape `brain_day` sends - `said_from`, `free`, `earlier`, and each
/// block's `fill`, `fill_word` and `tick` - never from a mock.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/kit.dart' show PenTick;
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/design/paper/type.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/your_day.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// Thursday 10 December 2026, 10:20 in the morning.
final DateTime _now = DateTime(2026, 12, 10, 10, 20);

int _at(int h, [int m = 0]) =>
    DateTime(2026, 12, 10, h, m).millisecondsSinceEpoch;

Map<String, Object?> _block({
  required String kind,
  required int h,
  int m = 0,
  required int minutes,
  required String title,
  String why = '',
  String? task,
  String? course,
  String? fill,
  String? fillWord,
  String? tick,
}) => <String, Object?>{
  'kind': kind,
  'starts_ms': _at(h, m),
  'ends_ms': _at(h, m) + minutes * 60000,
  'minutes': minutes,
  'title': title,
  'why': why,
  'task': task,
  'skill': null,
  'concept': null,
  'chosen': false,
  'focus': false,
  'from': null,
  'course': course,
  'fill': fill,
  'fill_word': fillWord,
  'tick': tick,
};

/// `brain_day` at 10:20, in its own field names.
String _day({List<Map<String, Object?>>? earlier}) =>
    jsonEncode(<String, Object?>{
      'wake': 420,
      'bed': 1380,
      'focus': false,
      'said': '3 things today, about 2 hours.',
      'quiet': false,
      'minutes': 80,
      'can_wait': <Object?>[],
      'can_wait_said': null,
      'rule_said': null,
      'nudges': <Object?>[],
      'blocks': <Object?>[
        _block(
          kind: 'review',
          h: 10,
          m: 15,
          minutes: 20,
          title: 'Ratios review',
          why: '5 cards, about 8 minutes.',
          fill: 'study',
          fillWord: 'Study',
        ),
        _block(
          kind: 'class',
          h: 11,
          minutes: 60,
          title: 'Physics',
          course: 'phys',
          fill: 'class',
          fillWord: 'Class',
          tick: 'class_marked',
        ),
        _block(
          kind: 'task',
          h: 15,
          minutes: 60,
          title: 'DBMS assignment',
          task: 't-dbms',
          fill: 'deadline',
          fillWord: 'Due today',
          tick: 'task_done',
        ),
      ],
      'said_from': <Object?>[
        <String, Object?>{
          'from_ms': _at(10, 15),
          'said': 'Ratios review now, then Physics at 11.',
        },
        <String, Object?>{
          'from_ms': _at(10, 35),
          'said': 'Physics at 11, then the DBMS assignment.',
        },
      ],
      'free': <Object?>[
        <String, Object?>{
          'from_ms': _at(12),
          'until_ms': _at(15),
          'said': 'Free until 3:00',
        },
      ],
      'earlier':
          earlier ??
          <Object?>[
            <String, Object?>{
              ..._block(
                kind: 'exercise',
                h: 7,
                minutes: 45,
                title: 'Gym',
                fill: 'exercise',
                fillWord: 'Exercise',
                tick: 'exercise_logged',
              ),
              'mark': 'done',
              'untick': false,
            },
            <String, Object?>{
              ..._block(
                kind: 'class',
                h: 8,
                minutes: 60,
                title: 'Maths',
                course: 'maths',
                fill: 'class',
                fillWord: 'Class',
                tick: 'class_marked',
              ),
              'mark': 'asked',
              'untick': false,
            },
            <String, Object?>{
              ..._block(
                kind: 'task',
                h: 9,
                minutes: 15,
                title: 'Call the bank',
                task: 't-bank',
                fill: 'personal',
                fillWord: 'Personal',
                tick: 'task_done',
              ),
              'mark': 'done',
              'untick': true,
            },
          ],
    });

/// `brain_week_ahead`, the first two days.
final WeekAhead _ahead = WeekAhead.parse(
  '{"said":"Saturday, Mock CAT. Monday, Physics test.","days":['
  '{"weekday":"Thu","date":10,"today":true,"line":"Physics at 11, DBMS due at 3",'
  '"due":[],"load":140,"stretches":[]},'
  '{"weekday":"Fri","date":11,"today":false,"line":"A light day. Call the bank.",'
  '"due":[],"load":30,"stretches":[]}]}',
);

CoreView _view(
  String day, {
  int due = 0,
  String headline = 'Nothing due.',
}) => CoreView(
  today: TodayView.parse(
    '{"headline":"$headline","due_cards":$due,"due_minutes":0,'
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
  day: DayView.parse(day),
  ahead: _ahead,
  ward: WardView.parse(
    '{"name":"Saekhi","setting":null,"part":"morning","hello":"Good morning",'
    '"date":"Thursday 10 December","you":"",'
    '"morning":{"said":null,"lines":[],"body":null},'
    '"look_back":{"said":"","done":[],"reviewed":[],"reviewed_more":false,'
    '"moves":[],"ask_mood":false},"paused":[],"helpful":1}',
  ),
);

Future<List<(String, Map<String, Object?>)>> _pump(
  WidgetTester tester, {
  DateTime? at,
  String? day,
  RowColour rows = RowColour.calm,
  bool still = false,
  CoreView? view,
  VoidCallback? onReview,
}) async {
  final List<(String, Map<String, Object?>)> written =
      <(String, Map<String, Object?>)>[];
  await tester.binding.setSurfaceSize(const Size(390, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: const Size(390, 1400),
        disableAnimations: still,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          // Keyed by the setting: the host reads `initial` once.
          key: ValueKey<RowColour>(rows),
          initial: Settings(rows: rows),
          child: Chrome(
            palette: Palette.light,
            child: Shell(
              destinations: const <Dest>[Dest.today],
              build: (BuildContext context, Dest dest) => YourDay(
                view: view ?? _view(day ?? _day()),
                clock: () => at ?? _now,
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
        jsonDecode(_day(earlier: <Map<String, Object?>>[]))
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
        jsonDecode(_day(earlier: <Map<String, Object?>>[]))
            as Map<String, Object?>;
    after['blocks'] = <Object?>[];
    after['said_from'] = <Object?>[];
    after['free'] = <Object?>[];
    after['said'] = '';
    int opened = 0;
    await _pump(
      tester,
      view: _view(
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
    expect(find.text('Later today'), findsOneWidget);
    expect(find.text('Free until 3:00'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Free until 3:00')).dy,
      lessThan(tester.getTopLeft(find.text('DBMS assignment')).dy),
      reason: 'the free stretch sits before the row it runs up to',
    );
    expect(find.text('Did you go?'), findsOneWidget, reason: 'Maths asks');
  });

  testWidgets('each tick writes the op the core named, and only that', (
    WidgetTester tester,
  ) async {
    final List<(String, Map<String, Object?>)> written = await _pump(tester);
    await tester.tap(find.bySemanticsLabel('Physics, mark as done'));
    await tester.pumpAndSettle();
    expect(written.last.$1, 'class_marked');
    expect(written.last.$2, <String, Object?>{
      'course': 'phys',
      'attended': true,
    });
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
      ..._block(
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
      day: _day(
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
                      child: YourDay(view: _view(_day()), clock: () => _now),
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
}
