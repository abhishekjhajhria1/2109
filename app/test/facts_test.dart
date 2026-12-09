/// What a shared screenshot or PDF holds that the reader may act on
/// (plan step M33, ADR-0151).
///
/// Built from a literal `brain_facts` answer, in the shape the core sends
/// (the wire's own test checks the core makes it), never from mocks.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/facts.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// `brain_facts` for a fee notice shared from a class group: a deadline, a
/// form, a number, an amount, a roll number, and an OTP left out.
final int _start = DateTime(2026, 11, 30).millisecondsSinceEpoch;
final int _due = DateTime(2026, 11, 30, 23, 59).millisecondsSinceEpoch;
final int _hourBefore = DateTime(2026, 11, 29, 20).millisecondsSinceEpoch;
String get _answer =>
    '{"title":"Fee notice","dates":[{"note":"","note_title":null,'
    '"block":"line-0","said":"by 30 Nov","title":"Hostel fee",'
    '"line":"Hostel fee Rs. 12,500 by 30 Nov","start_ms":$_start,'
    '"due_ms":$_due,'
    '"end_ms":$_start,"begins_ms":$_start,"days":1,"all_day":true,'
    '"deadline":true,"place":null,'
    '"about":"From what you shared: Hostel fee Rs. 12,500 by 30 Nov",'
    '"remind":[{"label":"The evening before","at_ms":$_hourBefore}],'
    '"reminded_ms":null}],'
    '"facts":['
    '{"kind":"reference","said":"21BCS1234","value":"21BCS1234",'
    '"label":"Roll number","minor":null,"currency":null},'
    '{"kind":"link","said":"forms.gle","value":"https://forms.gle/AbC123",'
    '"label":"form","minor":null,"currency":null},'
    '{"kind":"phone","said":"98765 43210","value":"+919876543210",'
    '"label":null,"minor":null,"currency":null},'
    '{"kind":"amount","said":"Rs. 12,500","value":"Rs. 12,500",'
    '"label":null,"minor":1250000,"currency":"INR"}],'
    '"withheld":1}';

void main() {
  test('the core\'s answer is read whole', () {
    final Facts f = Facts.parse(_answer);
    expect(f.title, 'Fee notice');
    expect(f.withheld, 1);
    expect(f.dates.single.deadline, isTrue);
    // Due by the end of 30 Nov, not the midnight it begins: a task made
    // from it read "Was due earlier today" all that day (7 Dec 2026).
    expect(f.dates.single.due, DateTime(2026, 11, 30, 23, 59));
    expect(f.dates.single.start, DateTime(2026, 11, 30));
    expect(f.dates.single.remind.single.label, 'The evening before');
    expect(f.facts.map((Fact x) => x.kind), <String>[
      'reference',
      'link',
      'phone',
      'amount',
    ]);
    expect(f.facts[3].minor, 1250000);
    expect(Facts.parse('not json').isEmpty, isTrue);
  });

  testWidgets('each fact is a row saying what it is, and an OTP is only '
      'counted', (WidgetTester tester) async {
    await _pump(tester, FactsBlock(facts: Facts.parse(_answer)));
    expect(find.text('Found in this'), findsOneWidget);
    expect(find.text('Hostel fee'), findsOneWidget);
    // A link leads with what it opens and shows where it really goes.
    expect(find.text('A form'), findsOneWidget);
    expect(find.text('forms.gle'), findsOneWidget);
    expect(find.text('98765 43210'), findsOneWidget);
    expect(find.text('Rs. 12,500'), findsOneWidget);
    expect(find.text('21BCS1234'), findsOneWidget);
    expect(find.text('Roll number'), findsOneWidget);
    expect(
      find.text('A one-time code or card number was left out.'),
      findsOneWidget,
    );
  });

  testWidgets('Copy puts the fact on the clipboard and says so', (
    WidgetTester tester,
  ) async {
    final List<String> said = <String>[];
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _pump(tester, FactsBlock(facts: Facts.parse(_answer)), said: said);
    // Each Copy is its own button to a screen reader, not part of its row.
    expect(find.bySemanticsLabel('Copy'), findsNWidgets(4));
    await tester.tap(find.bySemanticsLabel('Copy').first);
    await tester.pumpAndSettle();
    expect(copied, '21BCS1234');
    expect(said, <String>['Copied']);
    semantics.dispose();
  });

  testWidgets('a deadline offers a reminder, written only on its tap', (
    WidgetTester tester,
  ) async {
    final List<WidgetBuilder> pushed = <WidgetBuilder>[];
    final List<(String, DateTime?)> reminded = <(String, DateTime?)>[];
    final Facts facts = Facts.parse(_answer);
    await _pump(
      tester,
      FactsBlock(
        facts: facts,
        onRemind: (FoundDate date, DateTime? planned) {
          reminded.add((date.title, planned));
          return 'task-1';
        },
      ),
      pushed: pushed,
    );
    await tester.tap(find.text('Hostel fee'));
    await tester.pump();
    expect(pushed, hasLength(1), reason: 'the two choices, as a sheet');
    expect(reminded, isEmpty, reason: 'nothing is written by looking');

    // The choices sheet's body, standing on its own.
    await _pump(
      tester,
      DateChoicesSheet(
        date: facts.dates.single,
        onRemind: (FoundDate date, DateTime? planned) {
          reminded.add((date.title, planned));
          return 'task-1';
        },
      ),
      pushed: <WidgetBuilder>[],
    );
    expect(find.text('A deadline'), findsOneWidget);
    await tester.tap(find.text('Remind me'));
    await tester.pump();
    expect(reminded.single.$1, 'Hostel fee');
    expect(
      reminded.single.$2,
      DateTime.fromMillisecondsSinceEpoch(_hourBefore),
    );
  });

  testWidgets('a page with nothing in it draws nothing', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const FactsBlock(facts: Facts.none));
    expect(find.text('Found in this'), findsNothing);
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  List<WidgetBuilder>? pushed,
  List<String>? said,
  bool scroll = true,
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
              pushSheet: (WidgetBuilder b) => pushed?.add(b),
              dismissTop: () => false,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              say: (String s, {String? action, VoidCallback? onAction}) =>
                  said?.add(s),
              child: scroll
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: child,
                    )
                  : child,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
