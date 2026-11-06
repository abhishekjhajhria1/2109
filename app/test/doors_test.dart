/// Finding a place by typing it in Ask (ADR-0155): no All button, no
/// drawer, and every place in the app one word away.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/main.dart' show barFor;
import 'package:constellation/screens/chat.dart';
import 'package:constellation/sheets/doors.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

CoreView _view() => CoreView(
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

/// The shell with the real bar, Ask showing, and the root's two doors.
Future<List<Dest>> _ask(WidgetTester tester, {List<String>? opened}) async {
  final List<Dest> went = <Dest>[];
  await tester.binding.setSurfaceSize(const Size(412, 915));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final CoreView view = _view();
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 915)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
            child: Shell(
              destinations: barFor(chosen: true, arriving: false),
              onGo: went.add,
              build: (BuildContext context, Dest dest) => dest == Dest.today
                  ? AskScreen(
                      view: view,
                      answer: (String said, DateTime at) =>
                          Exchange(said: said, at: at),
                      doors: RootDoors(
                        atlas: (_) => opened?.add('atlas'),
                        review: (_) => opened?.add('review'),
                      ),
                    )
                  : Center(child: Text('screen ${dest.label}')),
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
  testWidgets('the bar holds the four destinations and nothing else', (
    WidgetTester tester,
  ) async {
    await _ask(tester);
    for (final Dest d in Dest.values) {
      expect(find.text(d.label), findsWidgets);
    }
    expect(find.text('All'), findsNothing);
    expect(find.bySemanticsLabel('All of Saekhi'), findsNothing);
  });

  testWidgets('typing a place offers it above the box, and a tap goes there', (
    WidgetTester tester,
  ) async {
    final List<Dest> went = await _ask(tester);
    expect(find.text('Go to'), findsNothing);
    await tester.enterText(find.byType(EditableText), 'progress');
    await tester.pump();
    expect(find.text('Go to'), findsOneWidget);
    expect(find.text('Your path'), findsOneWidget);
    await tester.tap(find.text('Your path'));
    await tester.pump();
    expect(went, <Dest>[Dest.path]);
  });

  testWidgets('a word the app knows another way finds it too', (
    WidgetTester tester,
  ) async {
    final List<String> opened = <String>[];
    await _ask(tester, opened: opened);
    await tester.enterText(find.byType(EditableText), 'map');
    await tester.pump();
    await tester.tap(find.text('Atlas'));
    await tester.pump();
    expect(opened, <String>['atlas']);
    // Ask is left ready for the next thing.
    expect(find.text('Go to'), findsNothing);
  });

  testWidgets('a question names no place, and nothing crowds it', (
    WidgetTester tester,
  ) async {
    await _ask(tester);
    await tester.enterText(
      find.byType(EditableText),
      'what did I keep about interviews',
    );
    await tester.pump();
    expect(find.text('Go to'), findsNothing);
  });

  test('one letter finds nothing; at most three places are offered', () {
    final RootDoors doors = RootDoors(atlas: (_) {}, review: (_) {});
    expect(doorsFound(_view(), doors, 'a'), isEmpty);
    expect(doorsFound(_view(), doors, 'your').length, 3);
    expect(
      doorsFound(_view(), doors, 'attendance').single.name,
      'Classes and gym',
    );
  });

  test('every door has a short name, and each name is used once', () {
    final List<String> names = <String>[
      for (final Folder f in allDoors(
        _view(),
        RootDoors(atlas: (_) {}, review: (_) {}),
      ))
        for (final Door d in f.doors) d.name,
    ];
    expect(names.length, greaterThanOrEqualTo(30));
    expect(names.toSet().length, names.length);
    for (final String n in names) {
      expect(n.length, lessThanOrEqualTo(18), reason: n);
    }
  });
}
