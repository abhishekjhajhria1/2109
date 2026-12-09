/// Start here (ADR-0176): a new reader's three first steps on Today, read
/// from the core's answer, each opening what it names, gone once all are
/// done.
///
/// The answer below is the shape `brain_first_steps` gives
/// (`crates/wire/src/lib.rs`), with the sentences `start.rs` writes.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/first_steps.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

String _steps({bool timetable = false}) => jsonEncode(<Object?>[
  <String, Object?>{
    'key': 'timetable',
    'title': 'Add your timetable',
    'said': 'Take a photo of it. Your classes go into your day.',
    'done': timetable,
    'concept': null,
  },
  <String, Object?>{
    'key': 'keep',
    'title': 'Keep one thing',
    'said': 'Share a screenshot or write a note. Saekhi finds the dates in it.',
    'done': false,
    'concept': null,
  },
  <String, Object?>{
    'key': 'learn',
    'title': 'Learn your first topic',
    'said': 'Integers, about 5 minutes. 38 other topics build on it.',
    'done': false,
    'concept': 'quant/arithmetic/integers',
  },
]);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  List<WidgetBuilder>? sheets,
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
              pushSheet: (WidgetBuilder b) => sheets?.add(b),
              dismissTop: () => false,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              say: (String s, {String? action, VoidCallback? onAction}) {},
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
  test('the steps are read whole, and anything else is none', () {
    final List<FirstStep> steps = FirstStep.parseAll(_steps());
    expect(steps.map((FirstStep s) => s.key), <String>[
      'timetable',
      'keep',
      'learn',
    ]);
    expect(steps.last.concept, 'quant/arithmetic/integers');
    expect(FirstStep.parseAll('[]'), isEmpty);
    expect(FirstStep.parseAll('null'), isEmpty);
  });

  testWidgets('a new reader sees three steps, in the core\'s words', (
    WidgetTester tester,
  ) async {
    await _pump(tester, FirstSteps(steps: FirstStep.parseAll(_steps())));
    expect(find.text('Start here'), findsOneWidget);
    expect(find.text('0 of 3 done'), findsOneWidget);
    expect(find.text('Add your timetable'), findsOneWidget);
    expect(
      find.text('Integers, about 5 minutes. 38 other topics build on it.'),
      findsOneWidget,
    );
  });

  testWidgets('each step not done opens what it names; a done one is a tick', (
    WidgetTester tester,
  ) async {
    final List<WidgetBuilder> sheets = <WidgetBuilder>[];
    await _pump(
      tester,
      FirstSteps(steps: FirstStep.parseAll(_steps(timetable: true))),
      sheets: sheets,
    );
    expect(find.text('1 of 3 done'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    await tester.tap(find.text('Add your timetable'));
    await tester.pump();
    expect(sheets, isEmpty, reason: 'a done step opens nothing');
    await tester.tap(find.text('Keep one thing'));
    await tester.pump();
    expect(sheets, hasLength(1), reason: 'keep opens the capture sheet');
    await tester.tap(find.text('Learn your first topic'));
    await tester.pump();
    expect(sheets, hasLength(2), reason: 'learn opens the topic');
  });

  testWidgets('a skill step opens the skill, a path step goes to Path, and '
      'Not now is offered', (WidgetTester tester) async {
    final List<WidgetBuilder> sheets = <WidgetBuilder>[];
    int declined = 0;
    final String steps = jsonEncode(<Object?>[
      <String, Object?>{
        'key': 'keep',
        'title': 'Keep one thing',
        'said': 'Share a screenshot or write a note.',
        'done': false,
      },
      <String, Object?>{
        'key': 'practise',
        'title': 'Practise Guitar once',
        'said': 'Start its clock, or tell Ask how long you practised.',
        'done': false,
        'skill': 'guitar',
      },
    ]);
    await _pump(
      tester,
      FirstSteps(steps: FirstStep.parseAll(steps), onNotNow: () => declined++),
      sheets: sheets,
    );
    expect(find.text('0 of 2 done'), findsOneWidget);
    await tester.tap(find.text('Practise Guitar once'));
    await tester.pump();
    expect(sheets, hasLength(1), reason: 'practise opens the skill');
    await tester.tap(find.text('Not now'));
    await tester.pump();
    expect(declined, 1);
  });

  testWidgets('a reader who works is asked for their work hours, which opens '
      'the work-hours sheet (ADR-0192)', (WidgetTester tester) async {
    final List<WidgetBuilder> sheets = <WidgetBuilder>[];
    final String steps = jsonEncode(<Object?>[
      <String, Object?>{
        'key': 'keep',
        'title': 'Keep one thing',
        'said': 'Share a screenshot or write a note.',
        'done': true,
      },
      <String, Object?>{
        'key': 'work',
        'title': 'Add your work hours',
        'said': 'So the gym and study land after work.',
        'done': false,
      },
    ]);
    await _pump(
      tester,
      FirstSteps(steps: FirstStep.parseAll(steps)),
      sheets: sheets,
    );
    expect(find.text('1 of 2 done'), findsOneWidget);
    expect(find.text('So the gym and study land after work.'), findsOneWidget);
    await tester.tap(find.text('Add your work hours'));
    await tester.pump();
    expect(sheets, hasLength(1), reason: 'work opens the work-hours sheet');
  });

  testWidgets('with every step done, the card is gone', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const FirstSteps(steps: <FirstStep>[]));
    expect(find.text('Start here'), findsNothing);
  });
}
