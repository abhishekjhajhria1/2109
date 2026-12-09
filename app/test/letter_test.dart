/// A letter from Saekhi (ADR-0170): the core's answer read whole, the row
/// on You, and the sheet with last month and this month so far.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/you.dart' show LetterRow;
import 'package:constellation/sheets/letter.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final Letter _october = Letter.parse(
  jsonEncode(<String, Object?>{
    'month': 'October',
    'so_far': false,
    'opening': 'Here is October, from your own record.',
    'lines': <String>[
      'You practised for 4 h 15 min: Guitar 3 h 30 min, Sketching 45 min.',
      'You worked out 2 times, 1 h 45 min in all.',
    ],
    'closing': 'November starts fresh.',
    'signed': 'Saekhi',
    'empty': false,
  }),
);

final Letter _november = Letter.parse(
  jsonEncode(<String, Object?>{
    'month': 'November',
    'so_far': true,
    'opening': 'Here is November so far, from your own record.',
    'lines': <String>['You finished 1 thing in To do.'],
    'closing': 'The rest of the month is still to come.',
    'signed': 'Saekhi',
    'empty': false,
  }),
);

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
    expect(_october.lines, hasLength(2));
    expect(_october.empty, isFalse);
    expect(_november.soFar, isTrue);
    expect(Letter.parse('null').month, isEmpty);
  });

  testWidgets('the row names the month and opens with its first line', (
    WidgetTester tester,
  ) async {
    await _pump(tester, LetterRow(letter: _october));
    expect(find.text('A letter for October'), findsOneWidget);
    expect(find.text('Here is October, from your own record.'), findsOneWidget);
  });

  testWidgets('the sheet reads last month, and this month one tap away', (
    WidgetTester tester,
  ) async {
    await _pump(tester, LetterSheet(last: _october, soFar: _november));
    expect(find.text('Here is October, from your own record.'), findsOneWidget);
    expect(
      find.text('You worked out 2 times, 1 h 45 min in all.'),
      findsOneWidget,
    );
    expect(find.text('November starts fresh.'), findsOneWidget);
    expect(find.text('- Saekhi'), findsOneWidget);
    await tester.tap(find.text('November so far'));
    await tester.pump();
    expect(find.text('You finished 1 thing in To do.'), findsOneWidget);
    expect(
      find.text('You worked out 2 times, 1 h 45 min in all.'),
      findsNothing,
    );
  });
}
