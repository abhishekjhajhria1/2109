/// The five pickers on the picker template (ADR-0198), each opened from a
/// row in a real shell: a tap writes the choice once, the sheet goes home,
/// and the shell says what happened. Count as practice is in
/// `practice_test.dart`.
library;

import 'package:constellation/core/life.dart' show AskLine;
import 'package:constellation/core/when.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/come_back.dart';
import 'package:constellation/sheets/exam_day.dart';
import 'package:constellation/sheets/in_the_way.dart';
import 'package:constellation/sheets/remind.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const Size _phone = Size(412, 915);

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('come back: a time is a task at that time, said as the day', (
    WidgetTester tester,
  ) async {
    final List<DateTime> wrote = <DateTime>[];
    await _open(
      tester,
      'Come back to this',
      (_) => ComeBackSheet(
        note: 'n-1',
        line: 'Revise the second law',
        words: const <String>['law'],
        write: wrote.add,
      ),
    );
    expect(find.text('“Revise the second law”'), findsOneWidget);
    expect(find.text('law'), findsOneWidget);
    final WhenChoice first = comeBackChoices(DateTime.now()).first;
    await tester.tap(find.text(first.label));
    await _goneHome(tester);
    expect(wrote, <DateTime>[first.when], reason: 'written once');
    expect(find.text('Revise the second law'), findsNothing);
    expect(find.textContaining('Back '), findsOneWidget);
    await _quiet(tester);
  });

  testWidgets('exam day: a day ahead is the sitting; a day gone takes no tap', (
    WidgetTester tester,
  ) async {
    final List<DateTime> wrote = <DateTime>[];
    await _open(
      tester,
      'When do you sit GMAT?',
      (_) => ExamDaySheet(
        examId: 'gmat',
        examName: 'GMAT',
        current: null,
        write: wrote.add,
      ),
    );
    final DateTime now = DateTime.now();
    if (now.day > 1) {
      await tester.tap(find.text('1').first);
      await tester.pump();
      expect(wrote, isEmpty, reason: 'the past is not offered');
    }
    await tester.tap(find.bySemanticsLabel('Next month'));
    await tester.pump();
    final DateTime next = DateTime(now.year, now.month + 1);
    expect(
      find.text('${monthNames[next.month - 1]} ${next.year}'),
      findsOneWidget,
    );
    await tester.tap(find.text('15'));
    await _goneHome(tester);
    expect(wrote, <DateTime>[DateTime(next.year, next.month, 15)]);
    expect(find.text('GMAT: 15 ${monthNames[next.month - 1]}'), findsOneWidget);
    await _quiet(tester);
  });

  testWidgets("what's in the way: an answer is the obstacle, and the plan "
      'changes', (WidgetTester tester) async {
    final List<String> wrote = <String>[];
    await _open(
      tester,
      "What's in the way?",
      (_) => InTheWaySheet(
        ask: const AskLine(task: 't-1', title: 'Lab report', laters: 4),
        write: wrote.add,
      ),
    );
    expect(find.textContaining('has moved 4 times'), findsOneWidget);
    await tester.tap(find.text('It feels too big'));
    await _goneHome(tester);
    expect(wrote, <String>['too_big']);
    expect(find.text('Got it. The plan changes to fit.'), findsOneWidget);
    await _quiet(tester);
  });

  testWidgets('remind: done with it archives; no reminder only when one is '
      'set', (WidgetTester tester) async {
    final List<(String, DateTime?)> wrote = <(String, DateTime?)>[];
    await _open(
      tester,
      'What happens to it',
      (_) => RemindSheet(
        capture: 'c-1',
        title: 'A video on recursion',
        write: (String a, DateTime? w) => wrote.add((a, w)),
      ),
    );
    expect(find.text('No reminder'), findsNothing, reason: 'none is set');
    await tester.tap(find.text('Done with it'));
    await _goneHome(tester);
    expect(wrote, <(String, DateTime?)>[('archived', null)]);
    expect(find.text('Archived'), findsOneWidget);
    await _quiet(tester);

    wrote.clear();
    await _open(
      tester,
      'What happens to it',
      (_) => RemindSheet(
        capture: 'c-1',
        title: 'A video on recursion',
        current: DateTime.now().add(const Duration(days: 2)),
        write: (String a, DateTime? w) => wrote.add((a, w)),
      ),
    );
    await tester.tap(find.text('No reminder'));
    await _goneHome(tester);
    expect(wrote, <(String, DateTime?)>[('clear', null)]);
    await _quiet(tester);
  });
}

/// A real shell whose page is one row; a tap on it grows [body] out of it.
Future<void> _open(
  WidgetTester tester,
  String title,
  WidgetBuilder body,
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
                    onTap: () => showGrown(row, title: title, body: body),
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
  expect(find.text(title), findsOneWidget);
}

/// Frames enough for the sheet to go home and the shell to start saying.
Future<void> _goneHome(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Lets what the shell said leave.
Future<void> _quiet(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}
