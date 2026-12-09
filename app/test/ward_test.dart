// Ward, the butler, on the phone (ADR-0138): the look-back names and never
// tallies, the mood is one tap among three words, the settings say nothing
// will be sent until the reader chooses when, and a kind that stopped is
// said to have stopped. Every view is a literal `brain_ward` answer.

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/look_back.dart';
import 'package:constellation/sheets/ward.dart';
import 'package:constellation/sheets/week.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const String _evening =
    '{"name":"Saekhi","setting":{"speaks":true,"morning":450,"evening":1260},'
    '"part":"evening","hello":"Good evening","date":"Monday 19 October",'
    '"you":"","morning":{"said":null,"lines":[],"body":null},'
    '"look_back":{"said":"Here is today, and what moves to tomorrow.",'
    '"done":["Submit the form"],"reviewed":["Ratios","Bayes","Fractions"],'
    '"reviewed_more":true,"moves":[{"task":"t-2","title":"Call Mum"}],'
    '"ask_mood":true},"paused":["morning"],"helpful":1}';

const String _never =
    '{"name":"Saekhi","setting":null,"part":"morning","hello":"Good morning",'
    '"date":"Monday 19 October","you":"",'
    '"morning":{"said":null,"lines":[],"body":null},'
    '"look_back":{"said":"A quiet day. Nothing was due.","done":[],'
    '"reviewed":[],"reviewed_more":false,"moves":[],"ask_mood":true},'
    '"paused":[],"helpful":1}';

const String _week =
    '{"on":true,"day":"Sunday","today":true,'
    '"said":"Here is your week, and what is still open.",'
    '"kept":["Ratios, explained","Mock plan"],"kept_more":false,'
    '"done":["Pay the fee"],"done_more":true,'
    '"open":[{"task":"t-2","title":"Call the centre"}],"open_more":false,'
    '"practised":["Ratios","Bayes"],"practised_more":false}';

void main() {
  test('the answer is read whole, the setting and the pauses included', () {
    final WardView ward = WardView.parse(_evening);
    expect(ward.part, 'evening');
    expect(ward.setting?.morning, 450);
    expect(ward.setting?.evening, 1260);
    expect(ward.lookBack.moves.single.title, 'Call Mum');
    expect(ward.paused, <String>['morning']);
    expect(WardView.parse(_never).setting, isNull);
  });

  testWidgets('the look-back names what was done and asks with one tap', (
    WidgetTester tester,
  ) async {
    await _pump(tester, LookBackSheet(view: WardView.parse(_evening)));

    expect(
      LookBackSheet.titleOf(WardView.parse(_evening)),
      'Good evening',
      reason: 'the sheet\'s title is the core\'s greeting',
    );
    expect(find.text('Submit the form'), findsOneWidget);
    expect(
      find.text('Reviewed Ratios, Bayes, Fractions and others'),
      findsOneWidget,
    );
    expect(find.text('Call Mum'), findsOneWidget);
    expect(find.bySemanticsLabel('Move Call Mum to tomorrow'), findsOneWidget);
    for (final String word in <String>['Low', 'Okay', 'Good']) {
      expect(find.bySemanticsLabel(word), findsOneWidget);
    }
    // **Names, never a tally**: nothing on the sheet is a count of the day.
    expect(find.textContaining(RegExp(r'\d')), findsNothing);
  });

  testWidgets('a mood already given is not asked again', (
    WidgetTester tester,
  ) async {
    final String answered = _evening.replaceFirst(
      '"ask_mood":true',
      '"ask_mood":false',
    );
    await _pump(tester, LookBackSheet(view: WardView.parse(answered)));
    expect(find.text('How did today feel?'), findsNothing);
  });

  testWidgets('before it is set up, Saekhi says it will say nothing', (
    WidgetTester tester,
  ) async {
    await _pump(tester, WardSettings(view: _view(_never)));
    expect(
      find.textContaining('says nothing until you choose when'),
      findsOneWidget,
    );
    expect(find.text('Turn on the brief and the look-back'), findsOneWidget);
    expect(find.text('The morning brief'), findsNothing);
  });

  testWidgets(
    'the name is Saekhi or one of your own, and no other is offered',
    (WidgetTester tester) async {
      await _pump(tester, WardSettings(view: _view(_never)));
      expect(find.text('Saekhi'), findsOneWidget);
      expect(find.text('A name of your own'), findsOneWidget);
      // Saekhi is chosen, so there is nothing to type into yet.
      expect(find.byType(EditableText), findsNothing);

      await tester.tap(find.text('A name of your own'));
      await tester.pump();
      final EditableText field = tester.widget(find.byType(EditableText));
      expect(field.controller.text, isEmpty);
      expect(find.text('Type a name'), findsOneWidget);
    },
  );

  testWidgets('a name of your own opens already written in', (
    WidgetTester tester,
  ) async {
    final String named = _never.replaceFirst(
      '"name":"Saekhi"',
      '"name":"Mira"',
    );
    expect(WardView.parse(named).named, isTrue);
    expect(WardView.parse(_never).named, isFalse);
    await _pump(tester, WardSettings(view: _view(named)));
    final EditableText field = tester.widget(find.byType(EditableText));
    expect(field.controller.text, 'Mira');
    expect(find.textContaining('Mira can brief you'), findsOneWidget);
  });

  testWidgets('set up, it shows its hours and what stopped', (
    WidgetTester tester,
  ) async {
    await _pump(tester, WardSettings(view: _view(_evening)));
    // Once as the control's label, once as the kind that stopped.
    expect(find.text('The morning brief'), findsNWidgets(2));
    expect(find.text('7:30'), findsOneWidget);
    expect(find.text('21:00'), findsOneWidget);
    expect(find.text('Start them again'), findsOneWidget);
  });

  test('the week is read whole, and offered only when on and on its day', () {
    final WeekView week = WeekView.parse(_week);
    expect(week.due, isTrue);
    expect(week.open.single.task, 't-2');
    expect(
      WeekView.parse(_week.replaceFirst('"on":true', '"on":false')).due,
      isFalse,
    );
    expect(
      WeekView.parse(_week.replaceFirst('"today":true', '"today":false')).due,
      isFalse,
    );
  });

  testWidgets('the week names what it held and never counts it', (
    WidgetTester tester,
  ) async {
    await _pump(tester, WeekSheet(view: WeekView.parse(_week)));
    expect(WeekSheet.title, 'Look back');
    expect(find.text('Mock plan'), findsOneWidget);
    expect(find.text('Pay the fee'), findsOneWidget);
    expect(find.text('And others'), findsOneWidget, reason: 'done_more');
    expect(find.text('Call the centre'), findsOneWidget);
    expect(find.text('Ratios and Bayes'), findsOneWidget);
    // **Never a number** (ADR-0131): no count, no total, no last week.
    expect(find.textContaining(RegExp(r'\d')), findsNothing);
  });

  testWidgets('the week shows each goal and its check-in (ADR-0167)', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      WeekSheet(
        view: WeekView.parse(_week),
        goals: GoalRow.parseAll(
          '[{"goal":"gym","title":"Gym","unit":"sessions","toward":"exercise",'
          '"own":false,"per_week":3,"done":2,"weeks":[2,2,2,2],"suggested":null,'
          '"said":"Gym: 2 of 3 sessions this week.","check_in":null},'
          '{"goal":"g","title":"Guitar","unit":"minutes","toward":"skill",'
          '"skill":"g","own":false,"per_week":300,"done":60,"weeks":[60,60,60,60],'
          '"suggested":75,"said":"Guitar: 1 h of 5 h this week.",'
          '"check_in":"Lately about 1 h a week. 1 h 15 min a week would fit '
          'your weeks better than 5 h."}]',
        ),
      ),
    );
    expect(find.text('Your goals'), findsOneWidget);
    expect(find.text('Gym: 2 of 3 sessions this week.'), findsOneWidget);
    expect(find.textContaining('1 h 15 min a week would fit'), findsOneWidget);
  });

  testWidgets(
    'the week is a switch in the butler settings, off until turned on',
    (WidgetTester tester) async {
      await _pump(tester, WardSettings(view: _view(_evening)));
      expect(find.text('Look back at your week'), findsOneWidget);
      expect(find.text('On Sundays'), findsOneWidget);
      expect(find.text('Off'), findsWidgets);
    },
  );

  test('the brief never comes in quiet hours, and Off is a choice', () {
    expect(morningTimes.whereType<int>().every((int m) => m >= 7 * 60), isTrue);
    expect(eveningTimes.whereType<int>().every((int m) => m < 23 * 60), isTrue);
    expect(timeSaid(null), 'Off');
    expect(timeSaid(7 * 60 + 5), '7:05');
  });
}

CoreView _view(String ward) => CoreView(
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
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  examBlurbs: const <String, String>{},
  notes: const <NoteRow>[],
  wanted: const <String>[],
  ward: WardView.parse(ward),
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 1400)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 1400)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.dark,
            child: ShellScope(
              go: (Dest _) {},
              pushSheet: (WidgetBuilder _) {},
              dismissTop: () => false,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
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
