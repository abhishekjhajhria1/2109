/// The lists on the list template (ADR-0198), driven through the real
/// shell: a list that hands off is replaced by the sheet it opens, so one
/// press of *Close* lands back on the page; a sheet opened from a list's
/// row stacks on it, and an answer there closes only that one, leaving the
/// list as it was.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/capture.dart';
import 'package:constellation/sheets/tasks.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const Size _phone = Size(412, 915);

/// `brain_tasks`, as `day_test.dart` has it: one open task with a due date.
const String _tasks =
    '{"open":[{"task":"task-essay","title":"Hand in the essay","due_ms":'
    '1788359400000,"planned_ms":null,"minutes":30,"concept":null,"note":'
    'null,"note_title":null,"line":null,"done":false,"made_ms":'
    '1788347700000}],"done":[]}';

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('capture hands off: To do takes its place, and Close lands on '
      'the page', (WidgetTester tester) async {
    await _open(tester, showCapture);
    expect(find.text('Put something in'), findsOneWidget);

    await tester.tap(find.text('To do'));
    await tester.pumpAndSettle();
    expect(find.text('Put something in'), findsNothing, reason: 'replaced');
    expect(find.text('What needs doing'), findsOneWidget);
    expect(find.byType(Grown), findsOneWidget, reason: 'not stacked');

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(Grown), findsNothing, reason: 'one press, home');
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a task opened from To do stacks on it, and an answer closes '
      'only the task', (WidgetTester tester) async {
    final CoreView view = _view(TasksView.parse(_tasks));
    final List<(String, DateTime?)> wrote = <(String, DateTime?)>[];
    await _open(
      tester,
      (BuildContext row) => showGrown(
        row,
        title: 'To do',
        body: (BuildContext _) => TasksSheet(
          view: view,
          read: (String _) => null,
          found: () => NoteIntentions.none,
        ),
      ),
    );
    // The row opens the task sheet through `showTask`, which reads the
    // live core; here the same sheet is opened over the list by hand.
    final BuildContext row = tester.element(find.text('Hand in the essay'));
    showGrown(
      row,
      title: 'Hand in the essay',
      body: (BuildContext _) => TaskSheet(
        task: 'task-essay',
        view: view,
        write: (String a, DateTime? w) => wrote.add((a, w)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Grown), findsNWidgets(2), reason: 'stacked');

    await tester.tap(find.text('Done'));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(wrote, <(String, DateTime?)>[('done', null)], reason: 'once');
    expect(find.byType(Grown), findsOneWidget, reason: 'the list stays');
    expect(find.text('What needs doing'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget, reason: 'said, with Undo');
    expect(find.text('Undo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}

/// A real shell whose page is one row; a tap on it runs [open].
Future<void> _open(
  WidgetTester tester,
  void Function(BuildContext row) open,
) async {
  await tester.binding.setSurfaceSize(_phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: _phone,
        devicePixelRatio: 1,
        padding: EdgeInsets.only(top: 24, bottom: 16),
        viewPadding: EdgeInsets.only(top: 24, bottom: 16),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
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
                    onTap: () => open(row),
                    child: const SizedBox(height: 56, child: Text('open')),
                  ),
                ),
              ],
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

CoreView _view(TasksView tasks) => CoreView(
  today: TodayView.parse(
    '{"headline":"Nothing is due.","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":2},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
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
  tasks: tasks,
);
