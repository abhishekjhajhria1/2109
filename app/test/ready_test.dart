/// Ready for your go-ahead, jobs, replies and stop the scroll (ADR-0157):
/// the shapes read from the core, and what each surface draws from them.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/life.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/chat.dart';
import 'package:constellation/screens/ready.dart';
import 'package:constellation/screens/today_life.dart';
import 'package:constellation/sheets/caught.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _show(WidgetTester tester, Widget child) async {
  await tester.binding.setSurfaceSize(const Size(412, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 1400)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: SingleChildScrollView(child: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

const String _offers = '''[
  {"key":"class:phy:20396","helper":"Planner","title":"Physics",
   "said":"Ended at 10 am. Did you make it?","go":"I was there",
   "other":"Missed it","kind":"class","task":null,"course":"phy"},
  {"key":"note:n1:3","helper":"Keeper","title":"Send Riya the notes",
   "said":"From a note: Lab partners","go":"Add to my list",
   "other":null,"kind":"note","task":null,"course":null}
]''';

void main() {
  group('the shapes', () {
    test('offers read whole, and anything else reads as none', () {
      final List<Offer> offers = Offer.parseAll(_offers);
      expect(offers, hasLength(2));
      expect(offers.first.helper, 'Planner');
      expect(offers.first.other, 'Missed it');
      expect(offers.first.course, 'phy');
      expect(offers.last.other, isNull);
      expect(Offer.parseAll('null'), isEmpty);
      expect(Offer.parseAll('{}'), isEmpty);
    });

    test('a job, replies and the scroll watch read their optional fields', () {
      final Job? draft = Job.parse(
        '{"kind":"draft","helper":"Writer",'
        '"steps":["Read who it is for: Professor"],'
        '"channel":"email","to":"Professor","subject":"Missing class",'
        '"body":"Dear Professor,","title":null,"starts_ms":null,"minutes":null}',
      );
      expect(draft?.kind, 'draft');
      expect(draft?.channel, 'email');
      expect(draft?.helper, 'Writer');
      expect(draft?.minutes, isNull);
      expect(Job.parse('null'), isNull);

      final ReplyChoices? r = ReplyChoices.parse(
        '{"kind":"request","choices":["On it."],"when":"Friday",'
        '"to_do":true,"task":"Send the notes","due_ms":1794000000000,'
        '"starts_ms":null}',
      );
      expect(r?.toDo, isTrue);
      expect(r?.task, 'Send the notes');
      expect(r?.due, isNotNull);
      expect(r?.starts, isNull);
      expect(ReplyChoices.parse('null'), isNull);

      final ScrollWatch on = ScrollWatch.parse(
        '{"on":true,"minutes":20,"apps":["Instagram"],'
        '"quiet_from":1380,"quiet_to":420}',
      );
      expect(on.on, isTrue);
      expect(on.minutes, 20);
      expect(on.quietFrom, 1380);
      // Missing or broken is off - never a watch the reader did not ask for.
      expect(ScrollWatch.parse('null').on, isFalse);
      expect(ScrollWatch.parse('{}').on, isFalse);
    });
  });

  group('Ready for your go-ahead', () {
    testWidgets('each offer is signed by its helper and has its answers', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        ReadyList(offers: Offer.parseAll(_offers), asks: const <AskLine>[]),
      );
      expect(find.text('Ready for your go-ahead'), findsOneWidget);
      expect(find.text('Planner'), findsOneWidget);
      expect(find.text('Keeper'), findsOneWidget);
      expect(find.text('I was there'), findsOneWidget);
      expect(find.text('Missed it'), findsOneWidget);
      expect(find.text('Add to my list'), findsOneWidget);
      // One *Not now* each: it is how an offer is put away for good.
      expect(find.text('Not now'), findsNWidgets(2));
    });

    testWidgets('nothing at all when nothing is ready', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        const ReadyList(offers: <Offer>[], asks: <AskLine>[]),
      );
      expect(find.text('Ready for your go-ahead'), findsNothing);
    });

    testWidgets('the week leaves out what the go-ahead list already asks', (
      WidgetTester tester,
    ) async {
      final LifeView life = LifeView.parse(
        '{"ask":[{"task":"t-1","title":"Essay","laters":3}]}',
      );
      await _show(tester, TodayLife(life: life));
      expect(find.text("What's in the way?"), findsOneWidget);
      await _show(tester, TodayLife(life: life, ready: const <String>{'t-1'}));
      expect(find.text("What's in the way?"), findsNothing);
    });
  });

  group('a job in Ask', () {
    final DateTime at = DateTime(2026, 11, 4, 12, 30);

    testWidgets('a draft shows what it says, how to send it, and the steps', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        JobCard(
          at: at,
          job: const Job(
            kind: 'draft',
            helper: 'Writer',
            channel: 'email',
            to: 'Professor',
            subject: 'Missing class tomorrow',
            body: 'Dear Professor,\n\nI will miss class tomorrow.',
            steps: <String>[
              'Read who it is for: Professor',
              'Wrote the email. Nothing is sent until you tap Send.',
            ],
          ),
        ),
      );
      expect(find.text('Writer'), findsOneWidget);
      expect(find.text('Your email'), findsOneWidget);
      expect(find.text('To Professor'), findsOneWidget);
      expect(find.text('Missing class tomorrow'), findsOneWidget);
      expect(find.text('Open in email'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('What Saekhi did'), findsOneWidget);
      expect(
        find.text('Wrote the email. Nothing is sent until you tap Send.'),
        findsOneWidget,
      );
    });

    testWidgets('a message is sent through the share sheet, not email', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        JobCard(
          at: at,
          job: const Job(
            kind: 'draft',
            channel: 'message',
            to: 'Riya',
            subject: 'Notes',
            body: 'Hi Riya, can you send the notes?',
            steps: <String>[],
          ),
        ),
      );
      expect(find.text('Your message'), findsOneWidget);
      expect(find.text('Send'), findsOneWidget);
      expect(find.text('Open in email'), findsNothing);
      // A message has no subject line to show.
      expect(find.text('Notes'), findsNothing);
    });

    testWidgets('an event says when, and a plan goes back to Today', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        JobCard(
          at: at,
          job: Job(
            kind: 'event',
            title: 'Coffee with Max',
            starts: DateTime(2026, 11, 5, 16),
            minutes: 60,
            steps: const <String>['Found when: tomorrow at 4'],
          ),
        ),
      );
      expect(find.text('Your event'), findsOneWidget);
      expect(find.text('Coffee with Max'), findsOneWidget);
      expect(find.textContaining('Tomorrow at 4'), findsOneWidget);
      expect(find.text('Add to calendar'), findsOneWidget);

      await _show(
        tester,
        JobCard(
          at: at,
          job: const Job(kind: 'plan', steps: <String>['3 classes today']),
        ),
      );
      expect(find.text('Your plan'), findsOneWidget);
      expect(find.text('See Today'), findsOneWidget);
    });
  });

  group("the phone's own things, said in Ask (ADR-0186)", () {
    final DateTime at = DateTime(2026, 11, 4, 12, 30);
    const MethodChannel clock = MethodChannel('constellation/calendar');
    final List<MethodCall> asked = <MethodCall>[];
    setUp(() {
      asked.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(clock, (MethodCall call) async {
            asked.add(call);
            return true;
          });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(clock, null);
    });

    test('the new kinds read their fields', () {
      final Job? alarm = Job.parse(
        '{"kind":"alarm","helper":"Keeper","steps":[],'
        '"hour":6,"minute":30,"label":"Go to the gym"}',
      );
      expect(
        (alarm?.hour, alarm?.minute, alarm?.label),
        (6, 30, 'Go to the gym'),
      );
      final Job? call = Job.parse(
        '{"kind":"call","helper":"Writer","steps":[],"who":"Riya","number":null}',
      );
      expect((call?.who, call?.number), ('Riya', null));
      expect(
        Job.parse('{"kind":"timer","steps":[],"seconds":1500}')?.seconds,
        1500,
      );
      // An event's length comes through as the core said it.
      expect(
        Job.parse('{"kind":"event","steps":[],"minutes":45}')?.minutes,
        45,
      );
      expect(
        Job.parse(
          '{"kind":"directions","steps":[],"place":"Connaught Place"}',
        )?.place,
        'Connaught Place',
      );
    });

    testWidgets('an alarm says the time and sets it on the clock at the tap', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        JobCard(
          at: at,
          job: const Job(
            kind: 'alarm',
            helper: 'Keeper',
            hour: 6,
            minute: 30,
            label: 'Go to the gym',
            steps: <String>['Read the time: 06:30'],
          ),
        ),
      );
      expect(find.text('Your alarm'), findsOneWidget);
      expect(find.text('06:30'), findsOneWidget);
      expect(find.text('Go to the gym'), findsOneWidget);
      expect(asked, isEmpty, reason: 'nothing is set before the tap');
      await tester.tap(find.text('Set alarm'));
      await tester.pump();
      expect(asked.single.method, 'alarm');
      expect(asked.single.arguments, <String, Object?>{
        'hour': 6,
        'minute': 30,
        'label': 'Go to the gym',
      });
    });

    testWidgets('a timer, directions and a number each hand on to their app', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        JobCard(
          at: at,
          job: const Job(kind: 'timer', seconds: 5400, steps: <String>[]),
        ),
      );
      expect(find.text('1 h 30 min'), findsOneWidget);
      await tester.tap(find.text('Start timer'));
      await tester.pump();
      expect(asked.last.method, 'timer');

      await _show(
        tester,
        JobCard(
          at: at,
          job: const Job(
            kind: 'directions',
            place: 'Connaught Place',
            steps: <String>[],
          ),
        ),
      );
      await tester.tap(find.text('Open in Maps'));
      await tester.pump();
      expect(asked.last.method, 'map');
      expect((asked.last.arguments as Map)['place'], 'Connaught Place');

      await _show(
        tester,
        JobCard(
          at: at,
          job: const Job(
            kind: 'call',
            who: '9876543210',
            number: '9876543210',
            steps: <String>[],
          ),
        ),
      );
      await tester.tap(find.text('Call 9876543210'));
      await tester.pump();
      expect(asked.last.method, 'dial');
      expect((asked.last.arguments as Map)['number'], '9876543210');
    });

    testWidgets('a name nobody picked is not looked up, and says how to call', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        JobCard(
          at: at,
          job: const Job(kind: 'call', who: 'Riya', steps: <String>[]),
        ),
      );
      expect(find.text('A call'), findsOneWidget);
      expect(find.textContaining('Say the number'), findsOneWidget);
      expect(find.textContaining('Call '), findsNothing);
    });
  });

  group('replies to a message shared in', () {
    const ReplyChoices asked = ReplyChoices(
      kind: 'request',
      choices: <String>['On it.', "I'll have it done by Friday."],
      toDo: true,
      when: 'Friday',
      task: 'Send the lab report',
    );

    testWidgets('a shared request offers replies and a line for the list', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        const CaughtSheet(
          text: 'Can you send me the lab report by Friday?',
          heading: 'Keep what you shared?',
          shared: true,
          replies: asked,
        ),
      );
      expect(find.text('Reply'), findsOneWidget);
      expect(find.text('On it.'), findsOneWidget);
      expect(find.text("I'll have it done by Friday."), findsOneWidget);
      expect(find.text('Add to my list'), findsOneWidget);
      expect(find.text('Send the lab report'), findsOneWidget);
      // Keeping it is still there, and still the reader's choice.
      expect(find.text('Keep it'), findsOneWidget);
    });

    testWidgets('what was copied is not a message, and offers no replies', (
      WidgetTester tester,
    ) async {
      await _show(
        tester,
        const CaughtSheet(
          text: 'Can you send me the lab report by Friday?',
          replies: asked,
        ),
      );
      expect(find.text('Reply'), findsNothing);
      expect(find.text('Keep it'), findsOneWidget);
    });
  });
}
