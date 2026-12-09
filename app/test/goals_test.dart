/// Goals, sized to the reader's real weeks (ADR-0167): the core's answer read
/// whole, the goals on Path, and the sheet that sets one.
///
/// The answer below is the shape `brain_goals` gives
/// (`crates/wire/src/practice.rs`), with the sentences `goals.rs` writes.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/goals.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final String _answer = jsonEncode(<Object?>[
  <String, Object?>{
    'goal': 'gtr',
    'title': 'Guitar',
    'unit': 'minutes',
    'toward': 'skill',
    'skill': 'g1',
    'by_ms': null,
    'own': false,
    'per_week': 300,
    'done': 90,
    'weeks': <int>[60, 60, 60, 60],
    'suggested': 75,
    'said': 'Guitar: 1 h 30 min of 5 h this week.',
    'check_in':
        'Lately about 1 h a week. 1 h 15 min a week would fit your weeks '
        'better than 5 h.',
    'weeks_left': null,
  },
  <String, Object?>{
    'goal': 'read',
    'title': 'Read 20 pages',
    'unit': 'times',
    'toward': 'own',
    'skill': null,
    'by_ms': null,
    'own': true,
    'per_week': 4,
    'done': 1,
    'weeks': <int>[],
    'suggested': null,
    'said': 'Read 20 pages: 1 of 4 times this week.',
    'check_in': null,
    'weeks_left': null,
  },
]);

typedef _Written = (String, Map<String, Object?>);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  List<String>? said,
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
              dismissTop: () => false,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              say: (String s, {String? action, VoidCallback? onAction}) =>
                  said?.add(s),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  test('the core answer is read whole, and a broken one is no goals', () {
    final List<GoalRow> goals = GoalRow.parseAll(_answer);
    expect(goals, hasLength(2));
    expect(goals.first.suggested, 75);
    expect(goals.first.weeks, <int>[60, 60, 60, 60]);
    expect(goals.last.own, isTrue);
    expect(goals.last.checkIn, isNull);
    expect(GoalRow.parseAll('null'), isEmpty);
    expect(GoalRow.parseAll('[{"goal":"x","title":""}]'), isEmpty);
  });

  testWidgets('each goal says its week, its check-in, and counts once', (
    WidgetTester tester,
  ) async {
    final List<_Written> wrote = <_Written>[];
    await _pump(
      tester,
      GoalsBlock(
        goals: GoalRow.parseAll(_answer),
        record: (String kind, Map<String, Object?> fields, DateTime _) =>
            wrote.add((kind, fields)),
      ),
    );
    expect(find.text('Your goals'), findsOneWidget);
    expect(find.text('Guitar: 1 h 30 min of 5 h this week.'), findsOneWidget);
    expect(find.textContaining('1 h 15 min a week would fit'), findsOneWidget);
    // Only a goal of the reader's own is counted by hand.
    expect(find.text('Done once'), findsOneWidget);
    await tester.tap(find.text('Done once'));
    await tester.pump();
    expect(wrote, hasLength(1));
    expect(wrote.single.$1, 'weekly_goal_logged');
    expect(wrote.single.$2['goal'], 'read');
    expect(find.text('+  Set a goal'), findsOneWidget);
  });

  testWidgets('the check-in size is taken in one tap, the goal kept whole', (
    WidgetTester tester,
  ) async {
    final List<_Written> wrote = <_Written>[];
    await _pump(
      tester,
      GoalsBlock(
        goals: GoalRow.parseAll(_answer),
        record: (String kind, Map<String, Object?> fields, DateTime _) =>
            wrote.add((kind, fields)),
      ),
    );
    await tester.tap(find.text('Use 1 h 15 min a week'));
    await tester.pump();
    expect(wrote.single.$1, 'weekly_goal');
    final Map<String, Object?> fields = wrote.single.$2;
    expect(fields['goal'], 'gtr');
    expect(fields['title'], 'Guitar');
    expect(fields['toward'], 'skill');
    expect(fields['skill'], 'g1');
    expect(fields['per_week'], 75);
    expect(fields['dropped'], false);
  });

  testWidgets('a goal is changed or stopped from its own sheet', (
    WidgetTester tester,
  ) async {
    final List<_Written> wrote = <_Written>[];
    await _pump(
      tester,
      GoalForm(
        editing: GoalRow.parseAll(_answer).last,
        record: (String kind, Map<String, Object?> fields, DateTime _) =>
            wrote.add((kind, fields)),
      ),
    );
    expect(find.text('Save'), findsOneWidget, reason: 'its own name kept');
    await tester.tap(find.text('Stop this goal'));
    await tester.pump();
    expect(
      wrote.single.$2['goal'],
      'read',
      reason: 'the same goal, not a new one',
    );
    expect(wrote.single.$2['dropped'], true);
    expect(wrote.single.$2['per_week'], 4);
  });

  testWidgets('with no goals, it says what a goal is and offers one', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const GoalsBlock(goals: <GoalRow>[]));
    expect(find.textContaining('each week is counted for you'), findsOneWidget);
    expect(find.text('+  Set a goal'), findsOneWidget);
  });

  testWidgets('the sheet sets a goal only when it has a name', (
    WidgetTester tester,
  ) async {
    final List<_Written> wrote = <_Written>[];
    final List<String> said = <String>[];
    await _pump(
      tester,
      GoalForm(
        record: (String kind, Map<String, Object?> fields, DateTime _) =>
            wrote.add((kind, fields)),
      ),
      said: said,
    );
    await tester.tap(find.text('Set the goal'));
    await tester.pump();
    expect(wrote, isEmpty, reason: 'not ready without a name');
    expect(said, isEmpty);

    await tester.enterText(find.byType(EditableText), 'Gym three times');
    await tester.pump();
    await tester.tap(find.text('The gym'));
    await tester.pump();
    await tester.tap(find.text('4 sessions'));
    await tester.pump();
    await tester.tap(find.text('Set the goal'));
    await tester.pump();
    expect(wrote, hasLength(1));
    final Map<String, Object?> fields = wrote.single.$2;
    expect(wrote.single.$1, 'weekly_goal');
    expect(fields['title'], 'Gym three times');
    expect(fields['toward'], 'exercise');
    expect(fields['per_week'], 4);
    expect(fields.containsKey('skill'), isFalse);
  });
}
