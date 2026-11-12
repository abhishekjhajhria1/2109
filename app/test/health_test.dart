/// Food and water (ADR-0171): the core's answer read whole, the sheet, and
/// the taps it writes.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/health.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final Health _health = Health.parse(
  jsonEncode(<String, Object?>{
    'today': <String, Object?>{
      'glasses': 3,
      'goal': 8,
      'meals': <Object?>[
        <String, Object?>{'meal': 'breakfast', 'ate': false},
        <String, Object?>{'meal': 'lunch', 'ate': true},
        <String, Object?>{'meal': 'dinner', 'ate': null},
      ],
      'said': '3 of 8 glasses of water today. Lunch eaten. Breakfast skipped.',
    },
    'week': <String, Object?>{
      'glasses': <int>[6, 4, 3, 0, 0, 0, 0],
      'water_days': 3,
      'per_day': 4,
      'skipped': <int>[2, 0, 0],
      'eaten': <int>[0, 1, 0],
      'said': 'Water on 3 days, about 4 glasses a day, of the 8 you set.',
      'lines': <String>[
        'Water on 3 days, about 4 glasses a day, of the 8 you set.',
        'Breakfast skipped on 2 days.',
      ],
    },
  }),
);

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
  test('the answer is read whole, and a broken one is none', () {
    expect(_health.glasses, 3);
    expect(_health.goal, 8);
    expect(_health.meals['breakfast'], isFalse);
    expect(_health.meals['dinner'], isNull);
    expect(_health.weekLines, hasLength(2));
    expect(Health.parse('{}').said, isEmpty);
  });

  testWidgets('a glass and a meal are one tap each', (
    WidgetTester tester,
  ) async {
    final List<_Written> wrote = <_Written>[];
    await _pump(
      tester,
      HealthSheet(
        health: _health,
        record: (String kind, Map<String, Object?> fields, DateTime _) =>
            wrote.add((kind, fields)),
      ),
    );
    expect(find.text('3 of 8'), findsOneWidget);
    expect(find.text('Breakfast skipped on 2 days.'), findsOneWidget);
    await tester.tap(find.text('+ A glass'));
    await tester.pump();
    expect(wrote.last.$1, 'water');
    expect(wrote.last.$2, <String, Object?>{'glasses': 1});
    await tester.tap(find.text('Take one back'));
    await tester.pump();
    expect(wrote.last.$2['glasses'], -1);
    await tester.tap(find.text('Ate').last);
    await tester.pump();
    expect(wrote.last.$1, 'meal');
    expect(wrote.last.$2, <String, Object?>{'meal': 'dinner', 'ate': true});
    await tester.tap(find.text('No goal'));
    await tester.pump();
    expect(wrote.last.$1, 'water_goal');
    expect(wrote.last.$2, <String, Object?>{'glasses': 0});
  });
}
