/// Day one (ADR-0156, ADR-0185): what fills your days first and required,
/// the studying page only for those who study, every answer an op the moment
/// it is given, a skipped schedule offered to the phone.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/begin.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

CoreView _view({bool started = false, String? days}) => CoreView(
  today: TodayView.parse('{}'),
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
  start: StartView.parse(
    '{"started":$started,"days":${days == null ? 'null' : '"$days"'}}',
  ),
);

typedef _Op = (String, Map<String, Object?>);

class _Harness {
  final List<_Op> written = <_Op>[];
  final List<String> declared = <String>[];
  final List<bool> arrived = <bool>[];
  int roadmaps = 0;
  int learned = 0;
}

Future<_Harness> _begin(
  WidgetTester tester, {
  bool started = false,
  String? days,
}) async {
  final _Harness h = _Harness();
  await tester.binding.setSurfaceSize(const Size(412, 915));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 915)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
            child: Shell(
              destinations: const <Dest>[Dest.today],
              build: (BuildContext c, Dest d) => Begin(
                view: _view(started: started, days: days),
                arrive: h.arrived.add,
                write: (String k, Map<String, Object?> f) =>
                    h.written.add((k, f)),
                declare: h.declared.add,
                openRoadmaps: () => h.roadmaps++,
                learnSchedule: () async => h.learned++,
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

/// Answers the first question and goes on.
Future<void> _fills(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.tap(find.text('Continue'));
  await tester.pump();
}

void main() {
  testWidgets('the first question is required, one tap, and written at once', (
    WidgetTester tester,
  ) async {
    final _Harness h = await _begin(tester);
    expect(find.text('What fills your days?'), findsOneWidget);
    expect(find.text('1 of 5'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
    expect(find.text('Skip this question'), findsNothing);
    expect(find.textContaining('"Something else" is fine'), findsOneWidget);
    await tester.tap(find.text('Both'));
    await tester.pump();
    expect(h.written.single.$1, 'days');
    expect(h.written.single.$2, <String, Object?>{'days': 'both'});
    expect(h.arrived.first, isTrue, reason: 'the screen stays up meanwhile');
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets(
    'a working person is not asked what they study, and may skip the goal',
    (WidgetTester tester) async {
      final _Harness h = await _begin(tester);
      await tester.tap(find.text('Working'));
      await tester.pump();
      expect(find.text('1 of 4'), findsOneWidget, reason: 'one page fewer');
      await tester.tap(find.text('Continue'));
      await tester.pump();
      expect(find.text('What are you studying?'), findsNothing);
      expect(find.text('Anything you want to get better at?'), findsOneWidget);
      expect(find.text('2 of 4'), findsOneWidget);
      await tester.tap(find.text('Skip this question'));
      await tester.pump();
      expect(find.text('When do you go to the gym?'), findsOneWidget);
      await tester.tap(find.text('Back'));
      await tester.pump();
      await tester.tap(find.text('Back'));
      await tester.pump();
      expect(find.text('What fills your days?'), findsOneWidget);
      expect(h.written.map((_Op o) => o.$1), <String>['days']);
    },
  );

  testWidgets('an answer the core already holds is chosen when day one opens', (
    WidgetTester tester,
  ) async {
    await _begin(tester, started: true, days: 'other');
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Anything you want to get better at?'), findsOneWidget);
  });

  testWidgets('courses typed with commas become one course each', (
    WidgetTester tester,
  ) async {
    final _Harness h = await _begin(tester);
    await _fills(tester, 'Studying');
    expect(find.text('What are you studying?'), findsOneWidget);
    expect(find.text('2 of 5'), findsOneWidget);
    await tester.tap(find.text('College courses'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'Physics, Maths');
    await tester.tap(find.text('Add'));
    await tester.pump();
    expect(h.written.map((_Op o) => o.$1), <String>[
      'days',
      'course',
      'course',
    ]);
    expect(h.written.skip(1).map((_Op o) => o.$2['name']), <String>[
      'Physics',
      'Maths',
    ]);
  });

  testWidgets('an exam opens the roadmaps; something else is a topic', (
    WidgetTester tester,
  ) async {
    final _Harness h = await _begin(tester);
    await _fills(tester, 'Studying');
    await tester.tap(find.text('An exam or roadmap'));
    expect(h.roadmaps, 1);
    await tester.tap(find.text('Something else'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'Indian history');
    await tester.tap(find.text('Add'));
    await tester.pump();
    expect(h.declared, <String>['Indian history']);
  });

  testWidgets(
    'a skill is written, then the gym and a fixed night end day one',
    (WidgetTester tester) async {
      final _Harness h = await _begin(tester, started: true);
      await _fills(tester, 'Studying');
      await tester.tap(find.text('Continue'));
      await tester.pump();
      expect(find.text('What would you like to learn?'), findsOneWidget);
      await tester.tap(find.text('A skill'));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), 'Guitar');
      await tester.tap(find.text('Add'));
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pump();

      expect(find.text('When do you go to the gym?'), findsOneWidget);
      await tester.tap(find.text('3'));
      await tester.pump();
      await tester.tap(find.text('Morning'));
      await tester.tap(find.text('Continue'));
      await tester.pump();

      expect(
        find.text('Do you sleep around the same time most nights?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Yes'));
      await tester.pump();
      await tester.tap(find.text('00:00'));
      await tester.tap(find.text('08:00'));
      await tester.tap(find.text('Continue'));
      await tester.pump();

      final Map<String, Map<String, Object?>> by =
          <String, Map<String, Object?>>{
            for (final _Op o in h.written) o.$1: o.$2,
          };
      expect(by['skill']!['name'], 'Guitar');
      expect(by['exercise_plan']!['per_week'], 3);
      expect(by['exercise_plan']!['from'], 360);
      expect(by['sleep'], <String, Object?>{
        'fixed': true,
        'bed': 0,
        'wake': 480,
      });
      // Nothing skipped, nothing to learn from the phone: day one is over.
      expect(h.arrived.last, isFalse);
      expect(h.learned, 0);
    },
  );

  testWidgets('a skipped schedule is offered to the phone, behind a tap', (
    WidgetTester tester,
  ) async {
    final _Harness h = await _begin(tester, started: true);
    await _fills(tester, 'Studying');
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.tap(find.text('Skip this question')); // the gym
    await tester.pump();
    await tester.tap(find.text('Not really')); // sleep
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(h.written.last.$2, <String, Object?>{
      'fixed': false,
      'bed': 1380,
      'wake': 420,
    });
    expect(find.text('Let your phone fill in the rest?'), findsOneWidget);
    expect(h.arrived.contains(false), isFalse, reason: 'not done yet');
    await tester.tap(find.text('Learn it from my phone'));
    await tester.pump();
    expect(h.learned, 1);
    expect(h.arrived.last, isFalse);
  });
}
