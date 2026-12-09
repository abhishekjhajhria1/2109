// Settings as a room (ADR-0139): its own ground, a way back, the title; and
// the data room offers the backup back, not only away.

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/settings.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/room.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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
  opCount: 12,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  examBlurbs: const <String, String>{},
  notes: const <NoteRow>[],
  wanted: const <String>[],
);

void main() {
  testWidgets('a room paints its ground, names itself and has a way back', (
    WidgetTester tester,
  ) async {
    int dismissed = 0;
    await _pump(
      tester,
      Room(
        title: 'Look and data',
        child: SettingsGroupBody(group: SettingsGroup.look, view: _view()),
      ),
      onDismiss: () => dismissed++,
    );
    await tester.pumpAndSettle();

    expect(find.text('Look and data'), findsOneWidget);
    expect(find.text('Save a backup'), findsOneWidget);
    expect(find.text('Restore a backup'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(Room), matching: find.byType(ColoredBox)),
      findsWidgets,
      reason: 'a room pushed bare must paint its own ground',
    );
    await tester.tap(find.bySemanticsLabel('Back'));
    expect(dismissed, 1);
  });

  testWidgets('a swipe from the leading edge leaves the room', (
    WidgetTester tester,
  ) async {
    int dismissed = 0;
    await _pump(
      tester,
      Room(
        title: 'Settings',
        child: SettingsIndex(view: _view()),
      ),
      onDismiss: () => dismissed++,
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(4, 400), const Offset(300, 0));
    await tester.pump();
    expect(dismissed, 1);
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required VoidCallback onDismiss,
}) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 915)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
            child: ShellScope(
              go: (Dest _) {},
              pushSheet: (WidgetBuilder _) {},
              dismissTop: () {
                onDismiss();
                return true;
              },
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
