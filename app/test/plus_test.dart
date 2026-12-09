/// The + Ask sheet (ADR-0191): grown out of the key, a reading as the words
/// pause, Go answered as a thread, and nothing written but on a tap.
///
/// Built from literal core answers in the shapes `brain_intention_read`,
/// `brain_deed_with` and `brain_about_with` send, never from mocks.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/asking.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/doors.dart';
import 'package:constellation/sheets/plus.dart';
import 'package:constellation/shell/bar.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// `brain_intention_read` for "remind me to call Asha at 6", with the
/// core's own `when` and `go` (ADR-0191).
final IntentionRead _remind = IntentionRead.parse(
  '{"title":"Call Asha","said":"at 6","due_ms":null,'
  '"planned_ms":1793023200000,"all_day":false,"deadline":false,'
  '"marked":true,"when":"Today, 6:00 pm","go":"Add to To do",'
  '"offered":true}',
)!;

/// `brain_deed_with` for "gym done" (ADR-0165).
final Deed _gym = Deed.parse(
  '{"said":"Log the gym for today?","go":"Log it",'
  '"done":"Logged. Gym, today.","op":"{\\"id\\":\\"op-g\\"}"}',
)!;

/// `brain_about_with` for "am I free at 5?" (ADR-0163).
final Told _free = Told.parse(
  '{"topic":"free","said":"Yes, 5:00 pm is free.",'
  '"lines":["Chemistry starts at 6:00 pm."],"door":"today"}',
)!;

Reading? _read(String said, DateTime at) => switch (said) {
  'remind me to call Asha at 6' => Reading(
    title: _remind.title,
    line: _remind.when,
    go: _remind.go,
    intention: _remind,
    words: said,
  ),
  'gym done' => Reading(title: _gym.said, go: _gym.go, deed: _gym),
  'am I free at 5?' => Reading(title: _free.said, line: _free.lines.first),
  _ => null,
};

Exchange _answer(String said, DateTime at) => switch (said) {
  'remind me to call Asha at 6' => Exchange(
    said: said,
    at: at,
    intention: _remind,
  ),
  'am I free at 5?' => Exchange(said: said, at: at, told: _free),
  _ => Exchange(said: said, at: at),
};

class _Log {
  final List<String> added = <String>[];
  final List<Deed> deeds = <Deed>[];
  final List<(String, Map<String, Object?>)> life =
      <(String, Map<String, Object?>)>[];
  final List<String> said = <String>[];
}

Future<_Log> _open(WidgetTester tester, {RootDoors? doors}) async {
  final _Log log = _Log();
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: Size(412, 915),
        padding: EdgeInsets.only(top: 48, bottom: 24),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: Shell(
            destinations: const <Dest>[Dest.today, Dest.path, Dest.you],
            onAsk: (BuildContext key, {bool rise = false}) => showGrown(
              key,
              title: 'Ask',
              inked: true,
              face: AskFace(color: Paper.of(key).onInk),
              body: (BuildContext _) => PlusSheet(
                origin: key,
                read: _read,
                answer: _answer,
                doors: doors,
                autofocus: false,
                add: (String said, DateTime at) {
                  log.added.add(said);
                  return 'task-1';
                },
                doDeed: log.deeds.add,
                record: (String kind, Map<String, Object?> f) =>
                    log.life.add((kind, f)),
              ),
            ),
            build: (BuildContext context, Dest dest) => const SizedBox.expand(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.tap(find.bySemanticsLabel('Ask, or add anything'));
  await tester.pumpAndSettle();
  return log;
}

Future<void> _type(WidgetTester tester, String words) async {
  await tester.enterText(find.byType(EditableText), words);
  // The reading waits for the typing to pause.
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the key opens the sheet: the field, one example, five ways in', (
    WidgetTester tester,
  ) async {
    await _open(tester);
    expect(find.text('Add anything or ask'), findsOneWidget);
    expect(find.textContaining('Remind me to email Prof. Mehta'), findsOne);
    expect(find.text('Or bring something in'), findsOneWidget);
    for (final String way in <String>[
      'Photo',
      'Scan',
      'Record',
      'PDF',
      '+ A glass',
    ]) {
      expect(find.text(way), findsOneWidget, reason: way);
    }
  });

  testWidgets('a reminder reads in the core\'s words, and waits for the tap', (
    WidgetTester tester,
  ) async {
    final _Log log = await _open(tester);
    await _type(tester, 'remind me to call Asha at 6');
    expect(find.text('Call Asha'), findsOneWidget);
    expect(find.text('Today, 6:00 pm'), findsOneWidget);
    expect(find.text('Add to To do'), findsOneWidget);
    expect(find.text('Nothing changes until you tap.'), findsOneWidget);
    expect(log.added, isEmpty, reason: 'reading writes nothing');

    await tester.tap(find.text('Add to To do'));
    await tester.pumpAndSettle();
    expect(log.added, <String>['remind me to call Asha at 6']);
    expect(find.text('Add anything or ask'), findsNothing, reason: 'closed');
    expect(find.text('Added to To do'), findsOneWidget);
  });

  testWidgets('Add keeps the words its reading showed, typed on or not', (
    WidgetTester tester,
  ) async {
    final _Log log = await _open(tester);
    expect(_remind.offered, isTrue, reason: 'the core offers it');
    await _type(tester, 'remind me to call Asha at 6');
    // More words, and the tap before the reading has caught up with them.
    await tester.enterText(
      find.byType(EditableText),
      'remind me to call Asha at 6 tomorrow',
    );
    await tester.pump();
    expect(find.text('Today, 6:00 pm'), findsOneWidget, reason: 'still shown');
    await tester.tap(find.text('Add to To do'));
    await tester.pumpAndSettle();
    expect(log.added, <String>['remind me to call Asha at 6']);
  });

  testWidgets('Enter is Go: it answers as a thread and writes nothing', (
    WidgetTester tester,
  ) async {
    final _Log log = await _open(tester);
    await _type(tester, 'remind me to call Asha at 6');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(log.added, isEmpty, reason: 'only a tap writes (rule 4)');
    expect(log.deeds, isEmpty);
    // The old Ask card, now the thread's: what was said, and its offer.
    expect(find.text('remind me to call Asha at 6'), findsOneWidget);
    expect(find.text('Nothing changes until you tap.'), findsNothing);
  });

  testWidgets('a deed is offered with the core\'s button, written on its tap', (
    WidgetTester tester,
  ) async {
    final _Log log = await _open(tester);
    await _type(tester, 'gym done');
    expect(find.text('Log the gym for today?'), findsOneWidget);
    expect(log.deeds, isEmpty);
    await tester.tap(find.text('Log it'));
    await tester.pumpAndSettle();
    expect(log.deeds.single.op, '{"id":"op-g"}');
    expect(find.text('Logged. Gym, today.'), findsOneWidget);
  });

  testWidgets('an answer changes nothing, has no button, and says so', (
    WidgetTester tester,
  ) async {
    await _open(tester);
    await _type(tester, 'am I free at 5?');
    expect(find.text('Yes, 5:00 pm is free.'), findsOneWidget);
    expect(find.text('Chemistry starts at 6:00 pm.'), findsOneWidget);
    expect(find.text('Answered on this phone.'), findsOneWidget);
    expect(find.text('Nothing changes until you tap.'), findsNothing);
  });

  testWidgets('+ A glass is logged at once, and Undo takes it back', (
    WidgetTester tester,
  ) async {
    final _Log log = await _open(tester);
    await tester.tap(find.text('+ A glass'));
    await tester.pump();
    expect(log.life, hasLength(1));
    expect(log.life.single.$1, 'water');
    expect(log.life.single.$2, <String, Object?>{'glasses': 1});
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(log.life.last.$2, <String, Object?>{'glasses': -1});
    await tester.pumpAndSettle();
  });

  testWidgets('a place the words name is offered, as Ask offered it', (
    WidgetTester tester,
  ) async {
    await _open(
      tester,
      doors: RootDoors(atlas: (_) {}, review: (_) {}),
    );
    expect(find.text('Go to'), findsNothing);
    await _type(tester, 'atlas');
    expect(find.text('Go to'), findsOneWidget);
    expect(find.text('Atlas'), findsWidgets);
  });

  testWidgets('the example types itself and is read', (
    WidgetTester tester,
  ) async {
    await _open(tester);
    await tester.tap(find.textContaining('Remind me to email Prof. Mehta'));
    await tester.pumpAndSettle();
    final EditableText field = tester.widget(find.byType(EditableText));
    expect(field.controller.text, 'Remind me to email Prof. Mehta at 6');
  });
}
