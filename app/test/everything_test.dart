/// Everything (ADR-0154): every place in the app on one sheet, opened from
/// the bar's All button or a swipe up, searched from the top, and a door
/// that opens what it names.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/practice_clock.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/main.dart' show barFor;
import 'package:constellation/screens/chat.dart' show AskScreen;
import 'package:constellation/sheets/everything.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

CoreView _view({int due = 0, String tasks = '{}'}) => CoreView(
  today: TodayView.parse(jsonEncode(<String, Object?>{'due_cards': due})),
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
  tasks: TasksView.parse(tasks),
);

const String _oneTask =
    '{"open":[{"task":"t1","title":"Hand in the essay","due_ms":null,'
    '"planned_ms":null,"minutes":null,"concept":null,"note":null,'
    '"note_title":null,"line":null,"done":false,"made_ms":0}],"done":[]}';

/// The app's shell with the real bar, and Everything as the app opens it.
Future<List<Dest>> _shell(
  WidgetTester tester, {
  CoreView? view,
  List<String>? opened,
  Size size = const Size(412, 915),
}) async {
  final List<Dest> went = <Dest>[];
  final CoreView v = view ?? _view();
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
            child: Shell(
              destinations: barFor(chosen: true, arriving: false),
              onGo: went.add,
              everything: (BuildContext c) => ShellScope.of(c).pushSheet(
                (BuildContext _) => Everything(
                  view: v,
                  doors: EverythingDoors(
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
  return went;
}

void main() {
  setUp(() {
    PracticeClock.keep = false;
    PracticeClock.reset();
    AskScreen.handed.value = null;
  });
  tearDown(PracticeClock.reset);

  testWidgets('All sits beside the four destinations, as its own button', (
    WidgetTester tester,
  ) async {
    await _shell(tester);
    for (final Dest d in Dest.values) {
      expect(find.text(d.label), findsOneWidget);
    }
    expect(find.text('All'), findsOneWidget);
    // Its own node for a screen reader, the size of the round island - not
    // merged into the bar's swipe, which spans the whole width.
    final Rect all = tester.getRect(find.bySemanticsLabel('All of Saekhi'));
    expect(all.width, lessThan(100));
    expect(all.contains(tester.getCenter(find.text('All'))), isTrue);
  });

  testWidgets('All opens Everything, with every folder', (
    WidgetTester tester,
  ) async {
    await _shell(tester);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Everything'), findsOneWidget);
    for (final String folder in <String>['Your day', 'Keep', 'Learn']) {
      expect(find.text(folder), findsOneWidget);
    }
    expect(find.text('Classes and gym'), findsOneWidget);
    // Nothing due, nothing running, nothing on the list: no Right now at all.
    expect(find.text('Right now'), findsNothing);
  });

  testWidgets('a swipe up from the bar opens Everything', (
    WidgetTester tester,
  ) async {
    await _shell(tester);
    await tester.fling(find.text('Path'), const Offset(0, -120), 900);
    await tester.pumpAndSettle();
    expect(find.text('Everything'), findsOneWidget);
  });

  testWidgets('dragging along the bar switches as the lens passes each one', (
    WidgetTester tester,
  ) async {
    final List<Dest> went = await _shell(tester);
    final Offset from = tester.getCenter(find.text('Today'));
    final Offset to = tester.getCenter(find.text('You'));
    final TestGesture g = await tester.startGesture(from);
    for (int i = 1; i <= 12; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 12)!);
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(went, <Dest>[Dest.path, Dest.ask, Dest.you]);
  });

  testWidgets('Right now holds only what the core can prove, with its number', (
    WidgetTester tester,
  ) async {
    PracticeClock.start('guitar', 'Guitar');
    await _shell(tester, view: _view(due: 7, tasks: _oneTask));
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Right now'), findsOneWidget);
    expect(find.text('7 due'), findsOneWidget);
    expect(find.text('1 open'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.bySemanticsLabel('Guitar, Running'), findsOneWidget);
  });

  testWidgets('search finds a door by the words it is also known by', (
    WidgetTester tester,
  ) async {
    await _shell(tester);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'attendance');
    await tester.pump();
    expect(find.text('Found'), findsOneWidget);
    expect(find.text('Classes and gym'), findsOneWidget);
    expect(find.text('Your day'), findsNothing);
  });

  testWidgets('words that name no place are handed to Ask', (
    WidgetTester tester,
  ) async {
    final List<Dest> went = await _shell(tester);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'when is my essay due');
    await tester.pump();
    expect(find.text('No place in Saekhi is called that.'), findsOneWidget);
    await tester.tap(find.text('Ask “when is my essay due”'));
    await tester.pumpAndSettle();
    expect(find.text('Everything'), findsNothing);
    expect(went.last, Dest.ask);
    // Nothing is asked here: the words wait for Ask, as if typed there.
    expect(AskScreen.handed.value, 'when is my essay due');
  });

  testWidgets('a door to a destination closes the sheet and goes there', (
    WidgetTester tester,
  ) async {
    final List<Dest> went = await _shell(tester);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Your path'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Your path'));
    await tester.pumpAndSettle();
    expect(find.text('Everything'), findsNothing);
    expect(went, <Dest>[Dest.path]);
  });

  testWidgets('the Atlas and Review doors are the root\'s own', (
    WidgetTester tester,
  ) async {
    final List<String> opened = <String>[];
    await _shell(tester, opened: opened);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Atlas'));
    await tester.tap(find.text('Atlas'));
    await tester.tap(find.text('Review'));
    expect(opened, <String>['atlas', 'review']);
  });

  test('every door has a name short enough for two lines, and one place', () {
    final List<Folder> folders = everythingFolders(
      _view(),
      EverythingDoors(atlas: (_) {}, review: (_) {}),
    );
    final List<String> names = <String>[
      for (final Folder f in folders)
        for (final Door d in f.doors) d.name,
    ];
    expect(names.length, greaterThanOrEqualTo(30));
    expect(names.toSet().length, names.length, reason: 'a name is used twice');
    for (final String n in names) {
      expect(n.length, lessThanOrEqualTo(18), reason: n);
    }
  });

  testWidgets('at 200% on the narrow phone the folders keep two columns', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(2),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SettingsHost(
            child: Chrome(
              palette: Palette.dark,
              child: Shell(
                destinations: barFor(chosen: true, arriving: false),
                everything: (BuildContext c) => ShellScope.of(c).pushSheet(
                  (BuildContext _) => Everything(
                    view: _view(),
                    doors: EverythingDoors(atlas: (_) {}, review: (_) {}),
                  ),
                ),
                build: (BuildContext context, Dest dest) =>
                    const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('All of Saekhi'));
    await tester.pumpAndSettle();
    final double today = tester.getCenter(find.text('Today').last).dx;
    final double list = tester.getCenter(find.text('Your list')).dx;
    expect(list, greaterThan(today));
    expect(tester.takeException(), isNull);
  });
}
