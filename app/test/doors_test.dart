/// Finding a place by typing it in + Ask (ADR-0155): no All button, no
/// drawer - and since ADR-0197 thirteen doors, then Settings' own rows, so
/// what was cut stays one search away.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/asking.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/main.dart' show barFor;
import 'package:constellation/sheets/doors.dart';
import 'package:constellation/sheets/plus.dart';
import 'package:constellation/shell/bar.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

CoreView _view({WardView ward = WardView.none}) => CoreView(
  ward: ward,
  today: TodayView.parse('{"due_cards":0}'),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{}'),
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
);

final RootDoors _none = RootDoors(atlas: (_) {}, review: (_) {});

/// The shell with the real bar and its Ask key, + Ask holding the root's
/// two doors.
Future<void> _ask(WidgetTester tester, {List<String>? opened}) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: Size(412, 915),
        padding: EdgeInsets.only(top: 48, bottom: 24),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
            child: Shell(
              destinations: barFor(chosen: true, arriving: false),
              onAsk: (BuildContext key, {bool rise = false}) => showGrown(
                key,
                title: 'Ask',
                inked: true,
                face: AskFace(color: Paper.of(key).onInk),
                body: (BuildContext _) => PlusSheet(
                  origin: key,
                  read: (String said, DateTime at) => null,
                  answer: (String said, DateTime at) =>
                      Exchange(said: said, at: at),
                  autofocus: false,
                  doors: RootDoors(
                    atlas: (_) => opened?.add('atlas'),
                    review: (_) => opened?.add('review'),
                  ),
                ),
              ),
              build: (BuildContext context, Dest dest) =>
                  Center(child: Text('screen ${dest.label}')),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Ask, or add anything'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String words) async {
  await tester.enterText(find.byType(EditableText), words);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

List<String> _names(String query) => <String>[
  for (final Door d in doorsFound(_view(), _none, query)) d.name,
];

void main() {
  testWidgets('the bar holds the destinations and nothing else', (
    WidgetTester tester,
  ) async {
    await _ask(tester);
    for (final Dest d in Dest.values) {
      expect(find.text(d.label), findsWidgets);
    }
    expect(find.text('All'), findsNothing);
    expect(find.bySemanticsLabel('All of Saekhi'), findsNothing);
  });

  testWidgets('typing a place offers it under the box, and a tap opens it', (
    WidgetTester tester,
  ) async {
    final List<String> opened = <String>[];
    await _ask(tester, opened: opened);
    await _open(tester);
    expect(find.text('Go to'), findsNothing);
    await _type(tester, 'recall');
    expect(find.text('Go to'), findsOneWidget);
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(opened, <String>['review']);
  });

  testWidgets('a word the app knows another way finds it too', (
    WidgetTester tester,
  ) async {
    final List<String> opened = <String>[];
    await _ask(tester, opened: opened);
    await _open(tester);
    await _type(tester, 'map');
    await tester.tap(find.text('Atlas'));
    await tester.pumpAndSettle();
    expect(opened, <String>['atlas']);
  });

  testWidgets('a row of Settings is offered with the room it is in', (
    WidgetTester tester,
  ) async {
    await _ask(tester);
    await _open(tester);
    await _type(tester, 'rules');
    expect(find.text('Go to'), findsOneWidget);
    expect(find.text('Your rules'), findsOneWidget);
    expect(find.text('Your days'), findsOneWidget);
  });

  testWidgets('a question names no place, and nothing crowds it', (
    WidgetTester tester,
  ) async {
    await _ask(tester);
    await _open(tester);
    await _type(tester, 'what did I keep about interviews');
    expect(find.text('Go to'), findsNothing);
  });

  test('the thirteen doors, in order, each a short name used once', () {
    final List<String> names = <String>[
      for (final Door d in allDoors(_view(), _none)) d.name,
    ];
    expect(names, <String>[
      'To do',
      'Timetable',
      'Money',
      'Food and water',
      'Look back',
      'Review',
      'Atlas',
      'Roadmaps',
      'Add a skill',
      'Keep something',
      'Make a card',
      'Study together',
      'Settings',
    ]);
    expect(names.toSet().length, names.length);
    for (final String n in names) {
      expect(n.length, lessThanOrEqualTo(18), reason: n);
    }
    for (final Door d in allDoors(_view(), _none)) {
      expect(d.room, isNull, reason: '${d.name} is a door of its own');
    }
  });

  test('one letter finds nothing; at most three places are offered', () {
    expect(doorsFound(_view(), _none, 'a'), isEmpty);
    expect(doorsFound(_view(), _none, 'your').length, 3);
    expect(_names('attendance'), <String>['Timetable']);
  });

  test('the old names still find the place they named', () {
    expect(_names('your list').first, 'To do');
    expect(_names('things to do').first, 'To do');
    expect(_names('classes and gym').first, 'Timetable');
    expect(_names('week in review').first, 'Look back');
    expect(
      _names('your week'),
      containsAll(<String>['Timetable', 'Look back']),
    );
    expect(_names('say it').first, 'Keep something');
    expect(_names('next three months').first, 'Timetable');
  });

  test("what was cut is one of Settings' rows, after the doors", () {
    final List<Door> rules = doorsFound(_view(), _none, 'rules');
    expect(rules.first.name, 'Your rules');
    expect(rules.first.room, 'Your days');
    final List<Door> privacy = doorsFound(_view(), _none, 'privacy');
    expect(privacy.first.name, 'Privacy');
    expect(privacy.first.room, 'Settings');
    expect(_names('study mode').first, 'Study mode');
    expect(_names('your own ai').first, 'Your own AI');
    // A door before a row: Roadmaps is both, and the door comes first.
    final List<Door> roadmaps = doorsFound(_view(), _none, 'roadmaps');
    expect(roadmaps.first.name, 'Roadmaps');
    expect(roadmaps.first.room, isNull);
    expect(roadmaps.where((Door d) => d.name == 'Roadmaps'), hasLength(1));
  });

  test('the evening look-back, no longer a door, is still a search away', () {
    // *Look back* is the week now (ADR-0197); the evening one is its
    // Settings row.
    for (final String q in <String>['evening', 'mood', 'look back']) {
      expect(_names(q), contains('Evening look-back'), reason: q);
    }
    expect(_names('look back').first, 'Look back');
  });

  test("the assistant's room is found by the name the reader gave it", () {
    // The room is called Assistant since Settings' five rooms (M6); the
    // name the reader gave still finds it.
    final CoreView named = _view(ward: WardView.parse('{"name":"Jarvis"}'));
    List<Door> found(String q) => doorsFound(named, _none, q);
    expect(found('jarvis').first.name, 'Assistant');
    expect(found('jarvis').first.room, 'Settings');
    expect(found('your assistant').first.name, 'Assistant');
    expect(found('morning brief').first.room, 'Assistant');
  });
}
