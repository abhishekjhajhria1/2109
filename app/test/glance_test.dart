/// What a widget on the home screen is allowed to say (ADR-0078).
///
/// The widget is the only surface in this product a person sees **without
/// deciding to**. Every other screen is opened; a home screen is simply there,
/// forty times a day. So the rule the rest of the app follows as taste — no
/// streaks, no countdowns, nothing to be behind on — is a hard constraint here,
/// and this file is where it is held.
///
/// Most of what follows asserts an **absence**, which is the half that gets
/// broken quietly: nothing fails when a percentage creeps into a payload, and
/// nothing on any screen looks wrong. It just becomes a slightly worse product
/// for every reader, on the surface they see most.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/glance.dart';
import 'package:constellation/core/view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('constellation/glance');
  late List<Map<Object?, Object?>> shown;

  setUp(() {
    shown = <Map<Object?, Object?>>[];
    Glance.forget();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'show') {
            shown.add(call.arguments as Map<Object?, Object?>);
          }
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('what reaches the home screen', () {
    test('the sentence is the one the core already wrote', () async {
      await Glance.show(_view(headline: 'Four things are slipping.'));

      expect(shown, hasLength(1));
      expect(shown.single['headline'], 'Four things are slipping.');
      // Not a second vocabulary: the widget says what the app says.
    });

    test('the sizes of the work travel, and they are sizes of work', () async {
      await Glance.show(_view(due: 12, minutes: 9, waiting: 3));

      expect(shown.single['due'], 12);
      expect(shown.single['minutes'], 9);
      expect(shown.single['waiting'], 3);
    });

    test('and nothing that can be fallen behind on does', () async {
      await Glance.show(
        _view(headline: 'Nothing due.', due: 0, minutes: 0, waiting: 0),
      );

      // Every key, named. A new one has to be added here deliberately, which
      // is the point: the next person to put something on this surface has to
      // argue for it in this file first.
      expect(
        shown.single.keys.map((Object? k) => k as String).toSet(),
        <String>{'headline', 'due', 'minutes', 'waiting', 'at'},
      );

      for (final String forbidden in <String>[
        'streak',
        'days',
        'until',
        'percent',
        'recall',
        'rank',
        'score',
        'goal',
        'target',
        'progress',
      ]) {
        expect(
          shown.single.containsKey(forbidden),
          isFalse,
          reason:
              '"$forbidden" is a thing to be behind on, on the one screen '
              'nobody chose to open',
        );
      }
    });

    test('a rest day says so rather than sending nothing', () async {
      // **Not silence.** A widget that emptied itself on a quiet day would
      // read as broken, and the quiet day is the one the reader most needs to
      // be told about plainly.
      await Glance.show(_view(headline: 'Nothing due. Rest.', due: 0));

      expect(shown, hasLength(1));
      expect(shown.single['headline'], 'Nothing due. Rest.');
      expect(shown.single['due'], 0);
    });
  });

  group('the reload budget', () {
    test('the same day is not sent twice', () async {
      // WidgetKit gives an app a budget of reloads per day and quietly stops
      // honouring them past it. An app that asked after every core reread —
      // which happens on every review, every capture, every triage — would
      // spend it in an afternoon and then show a stale widget until midnight,
      // with nothing failing anywhere.
      await Glance.show(_view(headline: 'Four things are slipping.', due: 12));
      await Glance.show(_view(headline: 'Four things are slipping.', due: 12));
      await Glance.show(_view(headline: 'Four things are slipping.', due: 12));

      expect(shown, hasLength(1));
    });

    test('but a day that actually changed is', () async {
      await Glance.show(_view(due: 12));
      await Glance.show(_view(due: 11));

      expect(shown, hasLength(2));
      expect(shown.last['due'], 11);
    });

    test('the timestamp alone is never a reason to send', () async {
      // It changes on every call by construction, so comparing it would defeat
      // the whole guard above.
      await Glance.show(_view(due: 4));
      final int first = shown.single['at']! as int;
      await Glance.show(_view(due: 4));

      expect(shown, hasLength(1));
      expect(first, greaterThan(0), reason: 'it is still sent, just not compared');
    });
  });

  test('a platform with no widgets is not an error', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);

    // No handler at all is what a desktop, a test bench, or a phone with no
    // home screen support looks like. An app nobody has put on their home
    // screen still runs.
    await expectLater(Glance.show(_view(due: 3)), completes);
  });
}

CoreView _view({
  String headline = 'Nothing due.',
  int due = 0,
  int minutes = 0,
  int waiting = 0,
}) => CoreView(
  today: TodayView.parse(
    '{"headline":"$headline","due_cards":$due,"due_minutes":$minutes,'
    '"inbox_count":$waiting,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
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
  usage: UsageView.parse('{"observing":true,"adapting":true,"noticed":[]}'),
  fit: FitView.parse('{}'),
);
