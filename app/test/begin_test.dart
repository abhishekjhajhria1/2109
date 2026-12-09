/// Day one in four pages (ADR-0209): what fills your days first and
/// required, then what the reader studies and would get better at, sleep
/// and the gym, then their Today - every answer an op the moment it is
/// given, and the phone asked to learn a schedule only behind its own Allow.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/life.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/kit.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/begin.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'day_answer.dart' show compositionAnswer;

/// The core's three lines for a reader who has answered nothing yet
/// (`start::lines`).
const List<String> _bare = <String>[
  'Plan each day around what you add.',
  'Remind you at the right moment.',
  'Keep what you add going, a little at a time.',
];

CoreView _view({
  bool started = false,
  String? days,
  List<String> lines = _bare,
  String? composition,
  List<String> exams = const <String>[],
  String life = '{}',
  String practice = '{}',
}) => CoreView(
  today: TodayView.parse(jsonEncode(<String, Object?>{'exams': exams})),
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
  examNames: const <String, String>{'gmat': 'GMAT'},
  examGroups: const <String, String>{},
  start: StartView.parse(
    jsonEncode(<String, Object?>{
      'started': started,
      'days': days,
      'lines': lines,
    }),
  ),
  composition: CompositionView.parse(
    composition ?? compositionAnswer(setup: 'student'),
  ),
  life: LifeView.parse(life),
  practice: PracticeView.parse(practice),
);

typedef _Op = (String, Map<String, Object?>);

class _Harness {
  final List<_Op> written = <_Op>[];
  final List<bool> arrived = <bool>[];
  final List<String> dropped = <String>[];
  final List<(String, List<String>, List<String>)> setups =
      <(String, List<String>, List<String>)>[];
  int roadmaps = 0;
  int sleepAsked = 0;
  int calendarAsked = 0;
}

Future<_Harness> _begin(
  WidgetTester tester, {
  bool started = false,
  String? days,
  BeginStep? at,
  CoreView? view,
  Size size = const Size(412, 915),
  double scale = 1,
}) async {
  final _Harness h = _Harness();
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
            child: Shell(
              destinations: const <Dest>[Dest.today],
              paper: const <Dest>{Dest.today},
              build: (BuildContext c, Dest d) => Begin(
                // A fresh screen for each page a test opens on.
                key: ValueKey<BeginStep?>(at),
                view: view ?? _view(started: started, days: days),
                arrive: h.arrived.add,
                at: at,
                write: (String k, Map<String, Object?> f) =>
                    h.written.add((k, f)),
                openRoadmaps: () => h.roadmaps++,
                dropExam: h.dropped.add,
                allowSleep: () async => h.sleepAsked++,
                allowCalendar: () async => h.calendarAsked++,
                today: (String s, List<String> sections, List<String> t) =>
                    h.setups.add((s, sections, t)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return h;
}

/// The field whose hint is [hint]: page two has two.
Finder _field(String hint) => find.descendant(
  of: find.ancestor(of: find.text(hint), matching: find.byType(PaperField)),
  matching: find.byType(EditableText),
);

/// The back arrow, by what a screen reader calls it.
final Finder _back = find.byWidgetPredicate(
  (Widget w) => w is Semantics && w.properties.label == 'Back',
);

/// The × beside [name].
Finder _remove(String name) => find.byWidgetPredicate(
  (Widget w) => w is PaperPress && w.label == 'Remove $name',
);

/// Answers the first page and goes on.
Future<void> _fills(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.tap(find.text('Continue'));
  await tester.pump();
}

void main() {
  testWidgets('the first page is required, one tap, and written at once', (
    WidgetTester tester,
  ) async {
    final _Harness h = await _begin(tester);
    expect(find.text('What fills your days?'), findsOneWidget);
    expect(find.text('1 of 4'), findsOneWidget);
    expect(find.text('Skip'), findsNothing, reason: 'the one required answer');
    expect(find.textContaining('"Something else" is fine'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(
      find.text('What fills your days?'),
      findsOneWidget,
      reason: 'Continue waits for an answer',
    );
    await tester.tap(find.text('Both'));
    await tester.pump();
    expect(h.written.single.$1, 'days');
    expect(h.written.single.$2, <String, Object?>{'days': 'both'});
    expect(h.arrived.first, isTrue, reason: 'the screen stays up meanwhile');
    expect(find.textContaining('"Something else" is fine'), findsNothing);
  });

  testWidgets('a working person is asked only what to get better at, with a '
      'roadmap beside it, and can go back', (WidgetTester tester) async {
    final _Harness h = await _begin(tester);
    await _fills(tester, 'Working');
    expect(find.text('2 of 4'), findsOneWidget, reason: 'always four pages');
    expect(find.text('Anything you want to get better at?'), findsOneWidget);
    expect(find.text('What are you studying?'), findsNothing);
    expect(find.text('Your courses'), findsNothing);
    expect(find.text('An exam or roadmap'), findsNothing);
    expect(find.text('A roadmap'), findsOneWidget);
    await tester.tap(find.text('A roadmap'));
    expect(h.roadmaps, 1);
    await tester.tap(_back);
    await tester.pump();
    expect(find.text('What fills your days?'), findsOneWidget);
    expect(h.written.map((_Op o) => o.$1), <String>['days']);
  });

  testWidgets('an answer the core already holds is chosen when day one opens', (
    WidgetTester tester,
  ) async {
    await _begin(tester, started: true, days: 'other');
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Anything you want to get better at?'), findsOneWidget);
  });

  testWidgets('courses typed with commas become one course each, and a '
      'skill is added from its own field', (WidgetTester tester) async {
    final _Harness h = await _begin(tester);
    await _fills(tester, 'Studying');
    expect(find.text('What are you studying?'), findsOneWidget);
    expect(find.text('Anything you want to get better at?'), findsOneWidget);
    expect(find.text('Add'), findsNothing, reason: 'nothing to add yet');
    await tester.enterText(
      _field('Course names, with commas between'),
      'Physics, Maths',
    );
    await tester.pump();
    await tester.tap(find.text('Add'));
    await tester.pump();
    await tester.enterText(_field('Guitar, coding, public speaking'), 'Guitar');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(h.written.map((_Op o) => o.$1), <String>[
      'days',
      'course',
      'course',
      'skill',
    ]);
    expect(h.written.skip(1).map((_Op o) => o.$2['name']), <String>[
      'Physics',
      'Maths',
      'Guitar',
    ]);
    expect(h.written.last.$2['per_week'], 3);
    expect(h.written.last.$2['minutes'], 30);
    expect(h.written.last.$2['dropped'], isFalse);
  });

  testWidgets('Continue keeps what is still typed in a field', (
    WidgetTester tester,
  ) async {
    final _Harness h = await _begin(tester);
    await _fills(tester, 'Studying');
    await tester.enterText(_field('Course names, with commas between'), 'Law');
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(h.written.last.$1, 'course');
    expect(h.written.last.$2['name'], 'Law');
    expect(find.text('When do you sleep, and train?'), findsOneWidget);
  });

  testWidgets('the exam pill opens the roadmaps', (WidgetTester tester) async {
    final _Harness h = await _begin(tester);
    await _fills(tester, 'Studying');
    await tester.tap(find.text('An exam or roadmap'));
    expect(h.roadmaps, 1);
  });

  testWidgets('each thing added has a × that writes its take-back', (
    WidgetTester tester,
  ) async {
    final _Harness h = await _begin(
      tester,
      at: BeginStep.things,
      view: _view(
        started: true,
        days: 'studying',
        exams: <String>['gmat'],
        life: jsonEncode(<String, Object?>{
          'courses': <Object?>[
            <String, Object?>{
              'id': 'c1',
              'name': 'Calculus II',
              'credits': 4,
              'min_attendance': 80,
            },
          ],
        }),
        practice: jsonEncode(<String, Object?>{
          'skills': <Object?>[
            <String, Object?>{
              'skill': 's1',
              'name': 'Guitar',
              'target_hours': 0,
              'per_week': 3,
              'session_minutes': 30,
            },
          ],
        }),
      ),
    );
    expect(find.text('Calculus II'), findsOneWidget);
    expect(find.text('GMAT'), findsOneWidget);
    expect(find.text('Half an hour, three times a week'), findsOneWidget);

    await tester.tap(_remove('Calculus II'));
    await tester.tap(_remove('Guitar'));
    await tester.tap(_remove('GMAT'));
    await tester.pump();
    expect(h.written.map((_Op o) => o.$1), <String>['course', 'skill']);
    expect(h.written[0].$2, <String, Object?>{
      'course': 'c1',
      'name': 'Calculus II',
      'credits': 4,
      'min_attendance': 80,
      'dropped': true,
    });
    expect(h.written[1].$2, <String, Object?>{
      'skill': 's1',
      'name': 'Guitar',
      'target_hours': 0,
      'per_week': 3,
      'minutes': 30,
      'dropped': true,
    });
    expect(h.dropped, <String>['gmat']);
  });

  testWidgets('the third page writes the gym and a fixed night on Continue', (
    WidgetTester tester,
  ) async {
    final _Harness h = await _begin(
      tester,
      started: true,
      days: 'studying',
      at: BeginStep.rhythm,
    );
    expect(find.text('3 of 4'), findsOneWidget);
    await tester.tap(find.text('Around the same time'));
    await tester.pump();
    expect(
      find.text('Let my phone learn it'),
      findsNothing,
      reason: 'a fixed night needs nothing learned',
    );
    await tester.tap(find.text('00:00'));
    await tester.tap(find.text('08:00'));
    await tester.pump();
    await tester.ensureVisible(find.text('3'));
    await tester.tap(find.text('3'));
    await tester.pump();
    await tester.ensureVisible(find.text('Morning'));
    await tester.tap(find.text('Morning'));
    await tester.pump();
    expect(h.written, isEmpty, reason: 'written on Continue, not on a tap');
    await tester.tap(find.text('Continue'));
    await tester.pump();

    final Map<String, Map<String, Object?>> by = <String, Map<String, Object?>>{
      for (final _Op o in h.written) o.$1: o.$2,
    };
    expect(by['exercise_plan'], <String, Object?>{
      'kind': 'gym',
      'per_week': 3,
      'minutes': 60,
      'from': 360,
      'until': 600,
      'hard': true,
    });
    expect(by['sleep'], <String, Object?>{
      'fixed': true,
      'bed': 0,
      'wake': 480,
    });
    expect(find.text("Here's your Today."), findsOneWidget);
    expect(h.arrived.contains(false), isFalse, reason: 'not done yet');
  });

  testWidgets('Skip on the third page writes nothing', (
    WidgetTester tester,
  ) async {
    final _Harness h = await _begin(
      tester,
      started: true,
      days: 'studying',
      at: BeginStep.rhythm,
    );
    await tester.tap(find.text('It varies'));
    await tester.tap(find.text('3'));
    await tester.pump();
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(h.written, isEmpty);
    expect(find.text("Here's your Today."), findsOneWidget);
  });

  testWidgets('while sleep varies the phone may learn it, each Allow asking '
      'for its own and nothing else', (WidgetTester tester) async {
    final _Harness h = await _begin(
      tester,
      started: true,
      days: 'studying',
      at: BeginStep.rhythm,
    );
    await tester.tap(find.text('It varies'));
    await tester.pump();
    expect(find.text('Let my phone learn it'), findsOneWidget);
    expect(find.text('Each can be turned off in Settings.'), findsOneWidget);
    expect(h.sleepAsked + h.calendarAsked, 0, reason: 'nothing before a tap');

    Finder allow(String row) => find.descendant(
      of: find.widgetWithText(PaperRow, row),
      matching: find.text('Allow'),
    );
    await tester.ensureVisible(allow('Your sleep'));
    await tester.tap(allow('Your sleep'));
    await tester.pump();
    expect((h.sleepAsked, h.calendarAsked), (1, 0));
    expect(find.text('Allowed'), findsOneWidget);
    await tester.ensureVisible(allow('Your calendar'));
    await tester.tap(allow('Your calendar'));
    await tester.pump();
    expect((h.sleepAsked, h.calendarAsked), (1, 1));
    expect(find.text('Allowed'), findsNWidgets(2));
    expect(h.written, isEmpty, reason: 'a grant is not an answer');
  });

  testWidgets('the last page shows the core\'s setup chosen and its lines, '
      'a tap on another writes it once, and only Open Today ends day one', (
    WidgetTester tester,
  ) async {
    const List<String> lines = <String>[
      'Plan each day around Calculus II, and keep 23:00 to 07:00 quiet.',
      'Remind you at the right moment, and move a gym evening you miss.',
      'Keep your study and Guitar going, a little at a time.',
    ];
    final _Harness h = await _begin(
      tester,
      at: BeginStep.today,
      view: _view(started: true, days: 'studying', lines: lines),
    );
    expect(find.text('4 of 4'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    for (final String name in <String>[
      'Student',
      'Work',
      'Learner',
      'Just the day',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Due soon, Timetable, Get back to'), findsOneWidget);
    expect(find.text('Get back to, Due soon, Goals'), findsOneWidget);
    for (final String line in lines) {
      expect(find.text(line), findsOneWidget);
    }

    await tester.tap(find.text('Student'));
    await tester.pump();
    expect(h.setups, isEmpty, reason: 'the chosen one is already written');
    await tester.tap(find.text('Work'));
    await tester.pump();
    expect(h.setups.single.$1, 'work');
    expect(h.setups.single.$2, <String>[
      'get_back_to',
      'due_soon',
      'goals',
      'money',
    ]);
    await tester.tap(find.text('Work'));
    await tester.pump();
    expect(h.setups, hasLength(1), reason: 'Work is chosen now');

    expect(h.arrived.contains(false), isFalse);
    await tester.tap(find.text('Open Today'));
    await tester.pump();
    expect(h.arrived.last, isFalse);
  });

  testWidgets('at 200% on a 360 phone nothing overflows and the foot never '
      'covers the sentence', (WidgetTester tester) async {
    for (final (BeginStep step, String sentence) in <(BeginStep, String)>[
      (BeginStep.days, 'What fills your days?'),
      (BeginStep.things, 'What are you studying?'),
      (BeginStep.rhythm, 'When do you sleep, and train?'),
      (BeginStep.today, "Here's your Today."),
    ]) {
      await _begin(
        tester,
        at: step,
        view: _view(started: true, days: 'both'),
        size: const Size(360, 800),
        scale: 2,
      );
      expect(tester.takeException(), isNull, reason: '$step');
      expect(find.text(sentence), findsOneWidget, reason: '$step');
      // The body scrolls above the foot, never under it: the sentence
      // starts in view, and whatever does not fit scrolls.
      final double foot = tester.getRect(find.byType(InkButton)).top;
      expect(
        tester.getRect(find.byType(SingleChildScrollView)).bottom,
        lessThanOrEqualTo(foot),
        reason: '$step: the foot stays below the body',
      );
      expect(
        tester.getRect(find.text(sentence)).top,
        lessThan(foot - 40),
        reason: '$step: the sentence starts in view',
      );
    }
  });
}
