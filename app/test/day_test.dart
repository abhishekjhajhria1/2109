/// The day the core plans, the tasks and the words (ADR-0103, ADR-0104), as
/// the phone reads and draws them.
///
/// Every answer below was printed by the real core — a Wednesday at four in
/// India, a routine at seven, an essay due at seven, a line to come back to at
/// 7:05, and five and a half hours of sleep — not written by hand. The bug this
/// app actually has is a screen and the core disagreeing about a field name.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/core/when.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/sheets/tasks.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const String _day =
    '{"said":"A short night, so a lighter day: 36 minutes of study.","quiet":false,"minutes":36,"blocks":[{"kind":"task","starts_ms":1788348600000,"minutes":30,"title":"Hand in the essay","why":"Due today","task":"task-essay","concept":null,"chosen":false},{"kind":"task","starts_ms":1788359700000,"minutes":15,"title":"Come back to: “This will be in the exam.”","why":"At the time you chose","task":"task-line","concept":null,"chosen":true}],"nudges":[{"at_ms":1788359700000,"title":"Come back to: “This will be in the exam.”","said":"At the time you chose","task":"task-line"}]}';

const String _tasks =
    '{"open":[{"task":"task-essay","title":"Hand in the essay","due_ms":1788359400000,"planned_ms":null,"minutes":30,"concept":null,"note":null,"note_title":null,"line":null,"done":false,"made_ms":1788347700000},{"task":"task-line","title":"Come back to: “This will be in the exam.”","due_ms":null,"planned_ms":1788359700000,"minutes":null,"concept":null,"note":"note-1","note_title":null,"line":"This will be in the exam.","done":false,"made_ms":1788347800000}],"done":[]}';

const String _hits =
    '[{"line":1,"text":"This will be in the exam.","words":["exam"]},{"line":2,"text":"The assignment is due.","words":["assignment"]}]';

const String _toDo =
    '{"said":"Today: 2 things to do.","more_waiting":0,"items":[{"kind":"task","title":"Hand in the essay","said":"Due today","capture":null,"task":"task-essay","url":null,"concept":null,"minutes":30,"since":1788359400000,"count":1}]}';

void main() {
  setUpAll(loadShippedFonts);

  group('the parse holds to what the core sends', () {
    test('a day: its sentence, its blocks in order, and its nudges', () {
      final DayView day = DayView.parse(_day);
      expect(day.said, 'A short night, so a lighter day: 36 minutes of study.');
      expect(day.quiet, isFalse);
      expect(day.minutes, 36);
      expect(day.blocks.map((DayBlock b) => b.task), <String>[
        'task-essay',
        'task-line',
      ]);
      expect(day.blocks.first.starts.millisecondsSinceEpoch, 1788348600000);
      expect(day.blocks.last.chosen, isTrue);
      expect(day.nudges.single.task, 'task-line');
      expect(day.nudges.single.at.millisecondsSinceEpoch, 1788359700000);
      expect(DayView.none.isEmpty, isTrue);
    });

    test('tasks: open soonest first, a line with its note, and no count', () {
      final TasksView tasks = TasksView.parse(_tasks);
      expect(tasks.open.map((TaskRow t) => t.task), <String>[
        'task-essay',
        'task-line',
      ]);
      final TaskRow line = tasks.find('task-line')!;
      expect(line.note, 'note-1');
      expect(line.line, 'This will be in the exam.');
      expect(line.noteTitle, isNull, reason: 'an untitled note is not a title');
      expect(line.planned!.millisecondsSinceEpoch, 1788359700000);
      expect(tasks.find('task-essay')!.minutes, 30);
      expect(tasks.done, isEmpty);
    });

    test('hits: which line, its words, in the reader’s order', () {
      final List<KeywordHit> hits = KeywordHit.parseAll(_hits);
      expect(hits.map((KeywordHit h) => h.line), <int>[1, 2]);
      expect(hits.first.words, <String>['exam']);
    });

    test('a task on the list of what is waiting carries its id', () {
      final ToDoRow row = ToDoView.parse(_toDo).rows.single;
      expect(row.kind, 'task');
      expect(row.task, 'task-essay');
      expect(row.capture, isNull);
    });

    test('a task says its dates and where it came from', () {
      final TaskRow line = TasksView.parse(_tasks).find('task-line')!;
      final DateTime now = DateTime.fromMillisecondsSinceEpoch(1788348600000);
      expect(
        taskSaid(line, now),
        'Planned ${daySaid(line.planned!, now)} · From a note',
      );
      expect(
        taskSaid(const TaskRow(task: 't', title: 'x', done: false), now),
        'No date',
      );
    });
  });

  group('come back and due choices', () {
    test('in an hour lands on a five-minute mark', () {
      final DateTime now = DateTime(2026, 9, 2, 16, 2);
      final WhenChoice hour = comeBackChoices(now).first;
      expect(hour.label, 'In an hour');
      expect(hour.when, DateTime(2026, 9, 2, 17, 5));
      expect(hour.says, 'today at 5:05 pm');
    });

    test('a deadline is the last minute of its day', () {
      // A Wednesday.
      final List<WhenChoice> due = dueChoices(DateTime(2026, 9, 2, 16));
      expect(due.map((WhenChoice c) => c.when), <DateTime>[
        DateTime(2026, 9, 2, 23, 59),
        DateTime(2026, 9, 3, 23, 59),
        DateTime(2026, 9, 6, 23, 59),
      ]);
    });
  });

  group('the band on Today', () {
    testWidgets('draws every block the core planned, worded as sent', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        _view(day: DayView.parse(_day), tasks: TasksView.parse(_tasks)),
      );

      expect(find.text('Your day'), findsOneWidget);
      expect(
        find.text('A short night, so a lighter day: 36 minutes of study.'),
        findsOneWidget,
      );
      expect(find.text('Hand in the essay'), findsOneWidget);
      expect(
        find.textContaining('Task · 30 min'),
        findsOneWidget,
        reason: 'the kind and the length',
      );
      expect(
        find.textContaining('Due today'),
        findsOneWidget,
        reason: 'and the core’s reason, under them (ADR-0158)',
      );
      expect(find.text('Things to do'), findsOneWidget, reason: 'the door');
    });

    testWidgets('is absent with no plan and nothing on the list', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _view());
      expect(find.text('Things to do'), findsNothing);
      expect(find.text('Your day'), findsNothing);
    });
  });

  group('the list of things to do', () {
    testWidgets('lists what is open, and never counts what is done', (
      WidgetTester tester,
    ) async {
      final TasksView tasks = TasksView.parse(
        _tasks.replaceFirst('"done":[]', '"done":[${_doneRow()}]'),
      );
      await _pumpSheet(tester, TasksSheet(view: _view(tasks: tasks)));

      expect(find.text('Hand in the essay'), findsOneWidget);
      expect(find.text('Done lately'), findsOneWidget);
      expect(find.text('Booked the lab'), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'\d+ (done|of)')),
        findsNothing,
        reason: 'a tally of things done is a score (ADR-0103 section 5)',
      );
    });
  });
}

String _doneRow() =>
    '{"task":"task-lab","title":"Booked the lab","due_ms":null,"planned_ms":null,"minutes":null,"concept":null,"note":null,"note_title":null,"line":null,"done":true,"made_ms":1788300000000}';

Future<void> _pump(WidgetTester tester, CoreView view) async {
  tester.view
    ..physicalSize = const Size(412, 2000)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final ValueNotifier<String?> channel = ValueNotifier<String?>(null);
  addTearDown(channel.dispose);

  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Chrome(
        palette: Palette.dark,
        child: SettingsHost(
          child: MapTarget(
            target: channel,
            child: Today(view: view, onOpenMap: _noop, onReview: _noop),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pumpSheet(WidgetTester tester, Widget sheet) async {
  tester.view
    ..physicalSize = const Size(412, 2000)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Chrome(
        palette: Palette.dark,
        child: SettingsHost(child: SingleChildScrollView(child: sheet)),
      ),
    ),
  );
  await tester.pump();
}

void _noop() {}

CoreView _view({
  DayView day = DayView.none,
  TasksView tasks = TasksView.none,
}) => CoreView(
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
  day: day,
  tasks: tasks,
);
