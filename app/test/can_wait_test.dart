/// What can wait (ADR-0169): the day's answer read whole, the panel on
/// Today, and Bring back.
///
/// The answer below is the shape `brain_day` gives
/// (`crates/wire/src/tasks.rs`), with the sentences `day.rs` writes.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/can_wait.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _back = DateTime(2026, 11, 12, 20);

final String _day = jsonEncode(<String, Object?>{
  'said': '2 things planned, about 12 hours.',
  'quiet': false,
  'focus': false,
  'minutes': 30,
  'wake': 420,
  'bed': 1380,
  'blocks': <Object?>[],
  'nudges': <Object?>[],
  'can_wait': <Object?>[
    <String, Object?>{
      'task': 'late',
      'title': 'Call home',
      'why': 'No date on it, and today is full',
      'back_ms': _back.millisecondsSinceEpoch,
    },
    <String, Object?>{
      'task': 'essay',
      'title': 'Essay draft',
      'why': 'Due Friday, and today is full',
      'back_ms': null,
    },
  ],
  'can_wait_said': '2 things can wait, so today fits.',
});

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
  test('the day answer carries what can wait, and an older one none', () {
    final DayView day = DayView.parse(_day);
    expect(day.canWait, hasLength(2));
    expect(day.canWait.first.back, _back);
    expect(day.canWait.last.back, isNull);
    expect(day.canWaitSaid, '2 things can wait, so today fits.');
    final DayView old = DayView.parse('{"said":null,"blocks":[]}');
    expect(old.canWait, isEmpty);
    expect(old.canWaitSaid, isNull);
  });

  testWidgets('each waiting task says why; one with room comes back', (
    WidgetTester tester,
  ) async {
    final List<Waiting> brought = <Waiting>[];
    final List<String> said = <String>[];
    await _pump(
      tester,
      CanWait(day: DayView.parse(_day), onBringBack: brought.add),
      said: said,
    );
    expect(find.text('2 things can wait, so today fits.'), findsOneWidget);
    expect(find.text('No date on it, and today is full'), findsOneWidget);
    expect(find.text('Due Friday, and today is full'), findsOneWidget);
    // Only the one with a free time today offers to come back.
    expect(find.text('Bring back'), findsOneWidget);
    await tester.tap(find.text('Bring back'));
    await tester.pump();
    expect(brought.single.task, 'late');
    expect(said.single, startsWith('Back today at '));
  });

  test('a practice block carries its skill (ADR-0172)', () {
    final DayView day = DayView.parse(
      jsonEncode(<String, Object?>{
        'said': null,
        'blocks': <Object?>[
          <String, Object?>{
            'kind': 'practice',
            'starts_ms': _back.millisecondsSinceEpoch,
            'minutes': 30,
            'title': 'Guitar',
            'why': '2 of 3 this week, from your plan for it',
            'chosen': false,
            'skill': 'g',
            'from': 'Your practice plan',
          },
        ],
        'nudges': <Object?>[],
      }),
    );
    expect(day.blocks.single.kind, 'practice');
    expect(day.blocks.single.skill, 'g');
    expect(day.blocks.single.from, 'Your practice plan');
  });

  testWidgets('a day that fits draws nothing', (WidgetTester tester) async {
    await _pump(tester, const CanWait(day: DayView.none));
    expect(find.text('Bring back'), findsNothing);
    expect(find.textContaining('can wait'), findsNothing);
  });
}
