/// Ask, in the Atlas's place in the bar, and the Atlas behind a button on
/// Path (ADR-0150).
///
/// Built from literal core answers in the shapes `brain_ask`,
/// `brain_intention_read` and `brain_heard` send, never from mocks.
library;

import 'dart:async';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/chat.dart';
import 'package:constellation/screens/path.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// `brain_intention_read` for "remind me to call Asha at 6 pm".
final IntentionRead _remind = IntentionRead.parse(
  '{"title":"Call Asha","said":"at 6 pm","due_ms":null,'
  '"planned_ms":1793023200000,"all_day":false,'
  '"deadline":false,"marked":true}',
)!;

/// `brain_ask` for a question something kept answers.
final Asked _kept = Asked.parse(
  '{"asking":true,"lend":false,"said":"One thing you kept says this.",'
  '"cited":[{"kind":"note","id":"note-1","title":"Interview prep",'
  '"passage":"Tell the story of the project first.","url":null}]}',
);

/// `brain_deed_with` for "I attended Physics" (ADR-0165).
final Deed _attended = Deed.parse(
  '{"said":"Mark Physics as attended today?","go":"I was there",'
  '"done":"Marked as attended.","op":"{\\"id\\":\\"op-d\\"}"}',
)!;

/// `brain_about_with` for "What's next?" (ADR-0163).
final Told _next = Told.parse(
  '{"topic":"next","said":"Physics until 11:00 am, then Review at 11:15 am.",'
  '"lines":["11:15 am · Review · 5 min","2:00 pm · Chemistry · 1 h"],'
  '"door":"today"}',
)!;

/// `brain_understood_with` for FunctionGemma's call on "finally wrapped up
/// that chem lab thing" (ADR-0180): the shape `understood_with` sends.
final Understood? _chemLab = Understood.parse(
  '{"read_as":"done with chem lab","deed":{"said":"Mark \u201cLab report for '
  'Chemistry\u201d as done?","go":"Mark done","done":"Done. It is off your '
  'list.","op":"{\\"id\\":\\"op-m\\"}"},"told":null,"intention":null}',
);

Exchange _answers(String said, DateTime at) => switch (said) {
  'Remind me to call Asha at 6 pm' => Exchange(
    said: said,
    at: at,
    intention: _remind,
  ),
  'What did I keep about interviews?' => Exchange(
    said: said,
    at: at,
    asked: _kept,
  ),
  'Explain ratios' => Exchange(
    said: said,
    at: at,
    concepts: const <Touched>[Touched(concept: 'ratios', title: 'Ratios')],
  ),
  "What's next?" => Exchange(said: said, at: at, told: _next),
  'I attended Physics' => Exchange(said: said, at: at, deed: _attended),
  _ => Exchange(said: said, at: at),
};

void main() {
  testWidgets('the bar is Ask, Today, Path and You (ADR-0159)', (
    WidgetTester _,
  ) async {
    expect(Dest.values, <Dest>[Dest.ask, Dest.today, Dest.path, Dest.you]);
    expect(Dest.path.label, 'Path');
    expect(Dest.ask.label, 'Ask');
  });

  testWidgets('a first visit offers three tries, and a try is asked', (
    WidgetTester tester,
  ) async {
    final List<String> asked = <String>[];
    await _pump(
      tester,
      AskScreen(
        view: _view(),
        answer: (String said, DateTime at) {
          asked.add(said);
          return _answers(said, at);
        },
      ),
    );
    expect(find.text('Ask'), findsOneWidget);
    expect(find.text('Try'), findsOneWidget);
    await tester.tap(find.text('What did I keep about interviews?'));
    await tester.pumpAndSettle();
    expect(asked, <String>['What did I keep about interviews?']);
    // The answer is the core's, cited; the tries are gone once there is a
    // conversation.
    expect(find.text('From what you kept'), findsOneWidget);
    expect(find.text('Your note “Interview prep”'), findsOneWidget);
    expect(find.text('Try'), findsNothing);
  });

  testWidgets('held, the mic listens; let go, what was heard is asked', (
    WidgetTester tester,
  ) async {
    // The recogniser, as the platform would answer it (ADR-0186).
    const MethodChannel voice = MethodChannel('constellation/voice');
    final List<String> calls = <String>[];
    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(voice, (MethodCall call) async {
      calls.add(call.method);
      return switch (call.method) {
        'available' => true,
        'start' => 'listening',
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(voice, null));
    final List<String> asked = <String>[];
    await _pump(
      tester,
      AskScreen(
        view: _view(),
        answer: (String said, DateTime at) {
          asked.add(said);
          return Exchange(
            said: said,
            at: at,
            job: const Job(
              kind: 'alarm',
              hour: 6,
              minute: 30,
              label: '',
              steps: <String>['Read the time: 06:30'],
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    final Finder mic = find.bySemanticsLabel('Hold to speak');
    expect(mic, findsOneWidget);

    final TestGesture hold = await tester.startGesture(tester.getCenter(mic));
    await tester.pump();
    expect(calls, contains('start'));
    // Partial words fill the box while the finger is down.
    Future<void> say(String method, Object? args) =>
        messenger.handlePlatformMessage(
          'constellation/voice',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(method, args),
          ),
          (_) {},
        );
    await say('partial', 'set an alarm for');
    await tester.pump();
    expect(find.text('set an alarm for'), findsOneWidget);
    await hold.up();
    await tester.pump();
    expect(calls, contains('stop'));
    // The final answer is asked once, without a second tap.
    await say('said', 'set an alarm for 6:30');
    await tester.pumpAndSettle();
    expect(asked, <String>['set an alarm for 6:30']);
    expect(find.text('Your alarm'), findsOneWidget);
    expect(find.text('Set alarm'), findsOneWidget);
  });

  testWidgets("a question about the day is answered in the core's sentence", (
    WidgetTester tester,
  ) async {
    await _pump(tester, AskScreen(view: _view(), answer: _answers));
    // The day itself is the first thing offered to try (ADR-0163).
    await tester.tap(find.text("What's next?"));
    await tester.pumpAndSettle();
    expect(
      find.text('Physics until 11:00 am, then Review at 11:15 am.'),
      findsOneWidget,
    );
    expect(find.text('11:15 am · Review · 5 min'), findsOneWidget);
    expect(find.text('2:00 pm · Chemistry · 1 h'), findsOneWidget);
    // It is an answer, not a search of what was kept, and not a blank.
    expect(find.text('From what you kept'), findsNothing);
    expect(find.textContaining('Nothing on this phone'), findsNothing);
    // No doors were handed in here, so no link is drawn to nowhere.
    expect(find.text('Open Today'), findsNothing);
  });

  testWidgets('something said is offered, and is done only on the tap', (
    WidgetTester tester,
  ) async {
    final List<String> written = <String>[];
    await _pump(
      tester,
      AskScreen(
        view: _view(),
        answer: _answers,
        doDeed: (Deed deed) => written.add(deed.op),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'I attended Physics');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(find.text('Mark Physics as attended today?'), findsOneWidget);
    expect(find.text('Nothing changes until you tap.'), findsOneWidget);
    expect(written, isEmpty, reason: 'offering writes nothing');

    await tester.tap(find.text('I was there'));
    await tester.pumpAndSettle();
    expect(written, <String>['{"id":"op-d"}']);
    // Said in the core's own words, and the button is gone: one tap, once.
    expect(find.text('Marked as attended.'), findsOneWidget);
    expect(find.text('I was there'), findsNothing);
    expect(find.text('Mark Physics as attended today?'), findsNothing);
  });

  testWidgets(
    "words the rules miss go to the phone's model, and the core's offer comes back (ADR-0180)",
    (WidgetTester tester) async {
      final List<String> asked = <String>[];
      final List<String> written = <String>[];
      final Completer<Understood?> reading = Completer<Understood?>();
      await _pump(
        tester,
        AskScreen(
          view: _view(),
          answer: _answers,
          doDeed: (Deed deed) => written.add(deed.op),
          understand: (String said) {
            asked.add(said);
            return reading.future;
          },
        ),
      );
      await tester.enterText(
        find.byType(EditableText),
        'finally wrapped up that chem lab thing',
      );
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(asked, <String>['finally wrapped up that chem lab thing']);
      // While it reads: said so, and not yet "nothing answers that".
      expect(
        find.text('Reading it another way, on this phone…'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Nothing on this phone answers'),
        findsNothing,
      );

      reading.complete(_chemLab);
      await tester.pumpAndSettle();
      expect(
        find.text('Mark \u201cLab report for Chemistry\u201d as done?'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Read as \u201cdone with chem lab\u201d by the model on this phone.',
        ),
        findsOneWidget,
      );
      expect(written, isEmpty, reason: 'a reading writes nothing');
      await tester.tap(find.text('Mark done'));
      await tester.pumpAndSettle();
      expect(written, <String>['{"id":"op-m"}']);
    },
  );

  testWidgets("words the rules read are never handed to the phone's model", (
    WidgetTester tester,
  ) async {
    final List<String> asked = <String>[];
    await _pump(
      tester,
      AskScreen(
        view: _view(),
        answer: _answers,
        understand: (String said) async {
          asked.add(said);
          return null;
        },
      ),
    );
    for (final String said in <String>['I attended Physics', "What's next?"]) {
      await tester.enterText(find.byType(EditableText), said);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
    }
    expect(asked, isEmpty);
    // A reading that names nothing leaves the rules' answer as it was.
    await tester.enterText(find.byType(EditableText), 'hello there');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(asked, <String>['hello there']);
    expect(
      find.textContaining('Nothing on this phone answers'),
      findsOneWidget,
    );
    expect(find.textContaining('Read as'), findsNothing);
  });

  test("the core's answer to a reading parses, and nothing else does", () {
    final Understood read = _chemLab!;
    expect(read.readAs, 'done with chem lab');
    expect(read.deed?.go, 'Mark done');
    expect(read.told, isNull);
    expect(Understood.parse('null'), isNull);
    expect(
      Understood.parse(
        '{"read_as":"done with x","deed":null,"told":null,"intention":null}',
      ),
      isNull,
      reason: 'a reading with no answer is none',
    );
    final Understood? told = Understood.parse(
      '{"read_as":"what\'s next?","deed":null,'
      '"told":{"topic":"next","said":"Physics until 11.","lines":[],"door":"today"},'
      '"intention":null}',
    );
    expect(told?.told?.topic, 'next');
    final Understood? remind = Understood.parse(
      '{"read_as":"remind me to call mom tomorrow at 6 pm","deed":null,"told":null,'
      '"intention":{"title":"Call mom","said":"tomorrow at 6 pm","due_ms":null,'
      '"planned_ms":1793023200000,"all_day":false,"deadline":false,"marked":true}}',
    );
    expect(remind?.intention?.title, 'Call mom');
  });

  test('words that offer nothing read as no offer', () {
    expect(Deed.parse('null'), isNull);
    expect(Deed.parse('{"said":"Mark it?","go":"Go","done":"Done."}'), isNull);
  });

  test('words that are not about the day read as no answer about it', () {
    expect(Told.parse('null'), isNull);
    expect(Told.parse('{"topic":"next","said":"","lines":[]}'), isNull);
    final Told told = Told.parse(
      '{"topic":"free","said":"Yes, 4:00 pm is free.","lines":[],"door":"today"}',
    )!;
    expect(told.topic, 'free');
    expect(told.lines, isEmpty);
    expect(told.door, 'today');
  });

  testWidgets('something to do is offered, and is on the list only on Add', (
    WidgetTester tester,
  ) async {
    final List<String> added = <String>[];
    await _pump(
      tester,
      AskScreen(
        view: _view(),
        answer: _answers,
        add: (String said, DateTime at) {
          added.add(said);
          return 'task-1';
        },
      ),
    );
    await tester.enterText(
      find.byType(EditableText),
      'Remind me to call Asha at 6 pm',
    );
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(find.text('For your list'), findsOneWidget);
    expect(find.text('Call Asha'), findsOneWidget);
    expect(added, isEmpty, reason: 'nothing is recorded without a tap');
    await tester.tap(find.bySemanticsLabel('Add to your list'));
    await tester.pumpAndSettle();
    expect(added, <String>['Remind me to call Asha at 6 pm']);
    expect(find.text('On your list'), findsOneWidget);
    expect(find.bySemanticsLabel('Add to your list'), findsNothing);
  });

  testWidgets('a concept named opens, and nothing answered says so', (
    WidgetTester tester,
  ) async {
    final List<WidgetBuilder> pushed = <WidgetBuilder>[];
    await _pump(
      tester,
      AskScreen(view: _view(), answer: _answers),
      pushed: pushed,
    );
    await tester.enterText(find.byType(EditableText), 'Explain ratios');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(find.text('In your roadmaps'), findsOneWidget);
    await tester.tap(find.text('Ratios'));
    await tester.pump();
    expect(pushed, hasLength(1), reason: 'the concept, as a sheet');

    await tester.enterText(find.byType(EditableText), 'Will it rain?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Nothing on this phone answers that yet'),
      findsOneWidget,
    );
    // What was typed is cleared once it is asked.
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
  });

  testWidgets('Path opens the Atlas from its button', (
    WidgetTester tester,
  ) async {
    int opened = 0;
    await _pump(tester, PathScreen(view: _view(), onOpenAtlas: () => opened++));
    await tester.tap(
      find.bySemanticsLabel('Open the Atlas: every concept as a map'),
    );
    await tester.pump();
    expect(opened, 1);
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  List<WidgetBuilder>? pushed,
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
            palette: Palette.dark,
            child: ShellScope(
              go: (Dest _) {},
              pushSheet: (WidgetBuilder b) => pushed?.add(b),
              dismissTop: () => false,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

CoreView _view({String library = '{}', Resurfaced? back}) => CoreView(
  today: TodayView.parse(
    '{"headline":"Nothing due.","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":4},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{"slipping":[],"ready":[],"blocked":[]}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{},
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse(library),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  examBlurbs: const <String, String>{},
  notes: const <NoteRow>[],
  wanted: const <String>[],
  resurfaced: back,
  // A literal `brain_ward` answer, as the core sends it (ADR-0138).
  ward: WardView.parse(
    '{"name":"Saekhi","setting":null,"part":"evening","hello":"Good evening",'
    '"date":"Saturday 25 October","you":"1 page to read.",'
    '"morning":{"said":null,"lines":[],"body":null},'
    '"look_back":{"said":"A quiet day. Nothing was due.","done":[],'
    '"reviewed":[],"reviewed_more":false,"moves":[],"ask_mood":true},'
    '"paused":[],"helpful":1}',
  ),
);
