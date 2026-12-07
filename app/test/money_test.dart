/// A spending log by tap or by saying it (ADR-0168): the core's answer read
/// whole, the money sheet, taking a spend back, and the forms that log a
/// spend and set a budget.
///
/// The answer below is the shape `brain_spending` gives
/// (`crates/wire/src/practice.rs`), with the sentences `money.rs` writes.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/kit.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/money.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final String _answer = jsonEncode(<String, Object?>{
  'currency': 'INR',
  'total': 25000,
  'total_said': '₹250',
  'last_week': 30000,
  'by_kind': <Object?>[
    <String, Object?>{'kind': 'food', 'minor': 20000, 'said': '₹200'},
    <String, Object?>{'kind': 'travel', 'minor': 5000, 'said': '₹50'},
  ],
  'days': <int>[12000, 5000, 8000, 0, 0, 0, 0],
  'budget': 200000,
  'budget_said': '₹2,000',
  'left': 175000,
  'said': '₹250 of ₹2,000 this week. ₹1,750 left.',
  'lines': <String>[
    'Most on food: ₹200.',
    'About ₹350 a day keeps you inside it.',
    'Last week: ₹300.',
  ],
  'recent': <Object?>[
    <String, Object?>{
      'id': 'op-4',
      'at_ms': 1762862400000,
      'minor': 8000,
      'currency': 'INR',
      'amount': '₹80',
      'on': 'dinner',
      'kind': 'food',
    },
    <String, Object?>{
      'id': 'op-3',
      'at_ms': 1762776000000,
      'minor': 5000,
      'currency': 'INR',
      'amount': '₹50',
      'on': 'auto',
      'kind': 'travel',
    },
  ],
});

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
  test('the core answer is read whole, and a broken one is none', () {
    final Spending week = Spending.parse(_answer);
    expect(week.totalSaid, '₹250');
    expect(week.budget, 200000);
    expect(week.byKind.first.kind, 'food');
    expect(week.days, hasLength(7));
    expect(week.recent.first.id, 'op-4');
    expect(week.lines, hasLength(3));
    expect(Spending.parse('null').said, isEmpty);
    expect(Spending.parse('[]').total, 0);
  });

  test('what was typed becomes the smallest unit, or nothing', () {
    expect(minorOf('120'), 12000);
    expect(minorOf('45.5'), 4550);
    expect(minorOf('1,200'), 120000);
    expect(minorOf('₹99.99'), 9999);
    expect(minorOf('0'), isNull);
    expect(minorOf('abc'), isNull);
    expect(minorOf('12.345'), isNull);
    expect(minorOf(''), isNull);
  });

  testWidgets('the sheet says the week, where it went, and takes one back', (
    WidgetTester tester,
  ) async {
    final List<_Written> wrote = <_Written>[];
    final List<String> said = <String>[];
    await _pump(
      tester,
      MoneySheet(
        spending: Spending.parse(_answer),
        record: (String kind, Map<String, Object?> fields, DateTime _) =>
            wrote.add((kind, fields)),
      ),
      said: said,
    );
    expect(find.text('₹250 of ₹2,000 this week. ₹1,750 left.'), findsOneWidget);
    expect(find.text('About ₹350 a day keeps you inside it.'), findsOneWidget);
    expect(find.text('Where it went'), findsOneWidget);
    expect(find.text('₹200'), findsOneWidget);
    expect(find.text('₹80  ·  dinner'), findsOneWidget);
    expect(find.text('Change the budget'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Take back ₹80 on dinner'));
    await tester.pump();
    expect(wrote.single.$1, 'spend_dropped');
    expect(wrote.single.$2['spent'], 'op-4');
    expect(said, contains('Taken back'));
  });

  testWidgets('with nothing logged, it says so and offers a budget', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const MoneySheet(spending: Spending.none));
    expect(find.text('Nothing logged yet.'), findsOneWidget);
    expect(find.text('Set a weekly budget'), findsOneWidget);
    expect(find.text('Where it went'), findsNothing);
  });

  testWidgets('the form logs a spend only with an amount; kind is optional', (
    WidgetTester tester,
  ) async {
    final List<_Written> wrote = <_Written>[];
    final List<String> said = <String>[];
    await _pump(
      tester,
      SpendForm(
        record: (String kind, Map<String, Object?> fields, DateTime _) =>
            wrote.add((kind, fields)),
      ),
      said: said,
    );
    expect(
      tester.widget<InkButton>(find.byType(InkButton)).onTap,
      isNull,
      reason: 'nothing to log until an amount is typed',
    );

    final Finder fields = find.byType(EditableText);
    await tester.enterText(fields.first, '12.345');
    await tester.pump();
    await tester.tap(find.text('Log it'));
    await tester.pump();
    expect(wrote, isEmpty);
    expect(said.last, contains('Type an amount'));

    await tester.enterText(fields.first, '120.50');
    await tester.enterText(fields.last, 'Lunch');
    await tester.tap(find.text('Log it'));
    await tester.pump();
    expect(wrote.single.$1, 'spent');
    expect(wrote.single.$2['minor'], 12050);
    expect(wrote.single.$2['on'], 'Lunch');
    expect(
      wrote.single.$2.containsKey('kind'),
      isFalse,
      reason: 'left alone, the core reads the kind from the words',
    );
  });

  testWidgets('a kind tapped is sent; the budget form writes a week', (
    WidgetTester tester,
  ) async {
    final List<_Written> wrote = <_Written>[];
    await _pump(
      tester,
      SpendForm(
        record: (String kind, Map<String, Object?> fields, DateTime _) =>
            wrote.add((kind, fields)),
      ),
    );
    await tester.enterText(find.byType(EditableText).first, '300');
    await tester.pump();
    await tester.tap(find.text('Fun'));
    await tester.pump();
    await tester.tap(find.text('Log it'));
    await tester.pump();
    expect(wrote.single.$2['kind'], 'fun');

    wrote.clear();
    await _pump(
      tester,
      BudgetForm(
        record: (String kind, Map<String, Object?> fields, DateTime _) =>
            wrote.add((kind, fields)),
      ),
    );
    await tester.enterText(find.byType(EditableText).first, '2000');
    await tester.pump();
    await tester.tap(find.text('Set the budget'));
    await tester.pump();
    expect(wrote.single.$1, 'spend_budget');
    expect(wrote.single.$2['minor'], 200000);
    expect(wrote.single.$2['currency'], 'INR');
  });
}
