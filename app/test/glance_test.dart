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
  late List<Map<Object?, Object?>> skies;
  late bool skyPlaced;

  setUp(() {
    shown = <Map<Object?, Object?>>[];
    skies = <Map<Object?, Object?>>[];
    skyPlaced = false;
    Glance.forget();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'show') {
            shown.add(call.arguments as Map<Object?, Object?>);
          }
          if (call.method == 'wantsSky') return skyPlaced;
          if (call.method == 'sky') {
            skies.add(call.arguments as Map<Object?, Object?>);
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
      // M21 argued for three: the next thing to press, by the title Today's
      // Next card and the calendar widget already show, when it starts, and
      // a task's id so it can be ticked. None of them can be fallen behind
      // on: the next thing is replaced when it is done.
      expect(
        shown.single.keys.map((Object? k) => k as String).toSet(),
        <String>{
          'headline',
          'due',
          'minutes',
          'waiting',
          'at',
          'next_title',
          'next_at',
          'next_task',
        },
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

    test(
      'the next thing to press travels, and only a task can be ticked (M21)',
      () async {
        final DateTime soon = DateTime.now().add(const Duration(hours: 1));
        final DateTime later = soon.add(const Duration(hours: 2));
        final DateTime gone = DateTime.now().subtract(const Duration(hours: 3));
        String block(
          String kind,
          DateTime at,
          String title, {
          String? task,
          String? concept,
        }) =>
            '{"kind":"$kind","starts_ms":${at.millisecondsSinceEpoch},"minutes":30,'
            '"title":"$title","why":"","task":${task == null ? 'null' : '"$task"'},'
            '"concept":${concept == null ? 'null' : '"$concept"'},"chosen":false}';
        // The core names which block is next (`next_from`, by index): past
        // the task already over and the rest with nothing to press, the essay.
        // How it chooses is the core's, tested there; this is what travels.
        final int since = DateTime.now()
            .subtract(const Duration(minutes: 1))
            .millisecondsSinceEpoch;
        await Glance.show(
          _view(
            day: DayView.parse(
              '{"said":null,"blocks":['
              '${block('task', gone, 'Old thing', task: 't-old')},'
              '${block('rest', soon, 'A break')},'
              '${block('task', later, 'Hand in the essay', task: 't-essay')}],'
              '"next_from":[{"from_ms":$since,"block":2}]}',
            ),
          ),
        );
        expect(shown.single['next_title'], 'Hand in the essay');
        expect(shown.single['next_task'], 't-essay');
        expect(shown.single['next_at'], later.millisecondsSinceEpoch);

        // A topic to learn is next by name, with nothing to tick.
        Glance.forget();
        shown.clear();
        await Glance.show(
          _view(
            day: DayView.parse(
              '{"said":null,"blocks":[${block('learn', soon, 'Ratios', concept: 'ratios')}],'
              '"next_from":[{"from_ms":$since,"block":0}]}',
            ),
          ),
        );
        expect(shown.single['next_title'], 'Ratios');
        expect(shown.single['next_task'], '');

        // Nothing to press: nothing next.
        Glance.forget();
        shown.clear();
        await Glance.show(_view());
        expect(shown.single['next_title'], '');
      },
    );

    test('a meeting\'s name never reaches the home screen', () async {
      // **I-87, on the phone's side.** With *Show meeting names* on, Today's
      // Busy row carries the event's name - and a busy hour has nothing to
      // press, so the core never names it next (`day.rs`,
      // the_next_is_the_first_block_still_ahead_with_something_to_press),
      // and the widget's copy, kept on the phone's disk, names the task.
      final DateTime soon = DateTime.now().add(const Duration(minutes: 20));
      final DateTime later = soon.add(const Duration(hours: 1));
      final int since = DateTime.now()
          .subtract(const Duration(minutes: 1))
          .millisecondsSinceEpoch;
      await Glance.show(
        _view(
          day: DayView.parse(
            '{"said":null,"blocks":['
            '{"kind":"busy","starts_ms":${soon.millisecondsSinceEpoch},'
            '"minutes":30,"title":"Design review","why":"In your calendar",'
            '"task":null,"concept":null,"chosen":false},'
            '{"kind":"task","starts_ms":${later.millisecondsSinceEpoch},'
            '"minutes":30,"title":"Send the deck","why":"","task":"t-deck",'
            '"concept":null,"chosen":false}],'
            '"next_from":[{"from_ms":$since,"block":1}]}',
          ),
        ),
      );
      expect(shown.single['next_title'], 'Send the deck');
      expect(shown.single.values.join('|'), isNot(contains('Design review')));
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
      expect(
        first,
        greaterThan(0),
        reason: 'it is still sent, just not compared',
      );
    });
  });

  group('the sky widget', () {
    // A picture, painted by the caller: this file only decides whether one is
    // worth sending. A counting stand-in for the painter is enough to hold
    // every rule that matters here.
    late int painted;
    Future<({Uint8List light, Uint8List dark})?> paint() async {
      painted++;
      return (
        light: Uint8List.fromList(<int>[1]),
        dark: Uint8List.fromList(<int>[2]),
      );
    }

    setUp(() => painted = 0);

    test('nothing is painted for a home screen with no Sky widget', () async {
      // Most readers never place one, and painting two pictures for nobody is
      // work a phone should not do on the reader's behalf.
      skyPlaced = false;
      await Glance.sky(_view(nodes: _sky('encoded')), paint);

      expect(painted, 0);
      expect(skies, isEmpty);
    });

    test('a placed Sky widget gets both pictures, and nothing else', () async {
      skyPlaced = true;
      await Glance.sky(_view(nodes: _sky('encoded')), paint);

      expect(painted, 1);
      expect(skies, hasLength(1));
      // Two pictures and when they were painted. No count, no name, no score
      // travels beside them: the picture claims what the map claims.
      expect(
        skies.single.keys.map((Object? k) => k as String).toSet(),
        <String>{'light', 'dark', 'at'},
      );
    });

    test('an unchanged sky is never painted twice', () async {
      skyPlaced = true;
      await Glance.sky(_view(nodes: _sky('encoded')), paint);
      await Glance.sky(_view(nodes: _sky('encoded')), paint);
      await Glance.sky(_view(nodes: _sky('encoded')), paint);

      expect(painted, 1);
    });

    test('a star that changed temperature is painted again', () async {
      skyPlaced = true;
      await Glance.sky(_view(nodes: _sky('encoded')), paint);
      await Glance.sky(_view(nodes: _sky('mastered')), paint);

      expect(painted, 2);
      expect(skies, hasLength(2));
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

/// One touched concept, at [state], in the shape `brain_map_nodes` answers.
List<MapNode> _sky(String state) => MapNode.parseAll(
  '[{"id":"quant/arithmetic/fractions","state":"$state","recall":0.9}]',
);

CoreView _view({
  String headline = 'Nothing due.',
  int due = 0,
  int minutes = 0,
  int waiting = 0,
  List<MapNode> nodes = const <MapNode>[],
  DayView day = DayView.none,
}) => CoreView(
  day: day,
  today: TodayView.parse(
    '{"headline":"$headline","due_cards":$due,"due_minutes":$minutes,'
    '"inbox_count":$waiting,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":4},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
  exams: const <ExamStanding>[],
  nodes: nodes,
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
