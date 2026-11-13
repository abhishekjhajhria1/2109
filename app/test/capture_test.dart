/// Where capture lives, and what it costs to reach (ADR-0074).
///
/// Until this pass, saying a sentence out loud on the one device where speaking
/// beats typing took four taps and a scroll: open the app, cross to You, scroll
/// past a sky portrait, a census, a held count and a share row, and find *Say it
/// instead* fourth in a ledger. This file is the guard on that never coming
/// back — a placement regression does not look like a bug, it looks like a
/// feature nobody uses.
///
/// The other half is what the foot is *not* allowed to become. Today has
/// exactly one filled object and it is the reader's own queue; a capture
/// control that grew louder on a day with nothing due would be the app
/// inventing work, which is the one thing Today refuses.
library;

import 'dart:async';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/ears.dart';
import 'package:constellation/core/rest.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/add_row.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/sheets/settings.dart';
import 'package:constellation/sheets/capture.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  loadShippedFonts();

  group('the Add row (ADR-0177)', () {
    testWidgets('four labelled ways in on a day with nothing due', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _TodayUnder(view: _view(due: 0)));

      // One tap from launch, on the screen the app opens on, each saying
      // what it is - the round key that said nothing is gone.
      for (final String word in <String>[
        'Note',
        'Reminder',
        'Photo',
        'Speak',
      ]) {
        expect(find.text(word), findsOneWidget, reason: word);
      }
      expect(_key, findsNothing);
      expect(find.text('Begin review'), findsNothing);
      expect(find.text('Nothing due.'), findsOneWidget);
    });

    testWidgets('and on a day with a queue, beside the review', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _TodayUnder(view: _view(due: 10)));

      expect(find.bySemanticsLabel('Write a note'), findsOneWidget);
      expect(find.text('Begin review'), findsOneWidget);
    });

    testWidgets('the four are one row, the same size, at least 64 tall', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _TodayUnder(view: _view(due: 0)));
      final List<Rect> keys = <Rect>[
        for (final String spoken in <String>[
          'Write a note',
          'Add a reminder or a thing to do',
          'Keep the words in a photo',
          'Say something to keep',
        ])
          tester.getRect(find.bySemanticsLabel(spoken)),
      ];
      for (final Rect key in keys) {
        expect(key.top, keys.first.top, reason: 'one row on a phone');
        expect(key.size, keys.first.size);
        expect(key.height, greaterThanOrEqualTo(64));
      }
    });

    testWidgets('at 200% on a small phone, two by two, never cut', (
      WidgetTester tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360, 780)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 780),
            textScaler: TextScaler.linear(2),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SettingsHost(
              child: Chrome(
                palette: Palette.light,
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: AddRow(
                      ways: <AddWay>[
                        for (final AddWay way in addWays)
                          AddWay(way.label, way.glyph, way.spoken, (_) {}),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final double note = tester.getTopLeft(find.text('Note')).dy;
      final double photo = tester.getTopLeft(find.text('Photo')).dy;
      expect(photo, greaterThan(note), reason: 'a second row');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tap opens what the button names', (
      WidgetTester tester,
    ) async {
      final List<String> opened = <String>[];
      await _pump(
        tester,
        AddRow(
          ways: <AddWay>[
            for (final AddWay way in addWays)
              AddWay(
                way.label,
                way.glyph,
                way.spoken,
                (_) => opened.add(way.label),
              ),
          ],
        ),
      );
      await tester.tap(find.text('Reminder'));
      await tester.tap(find.text('Speak'));
      await tester.pump();
      expect(opened, <String>['Reminder', 'Speak']);
    });
  });

  group('the sheet', () {
    testWidgets('three ways in, and speaking leads', (
      WidgetTester tester,
    ) async {
      await _pump(tester, const _SheetUnder(held: true));

      final double saying = tester.getTopLeft(find.text('Say it')).dy;
      final double room = tester.getTopLeft(find.text('Record the room')).dy;
      final double writing = tester.getTopLeft(find.text('Write it')).dy;

      // The order is the argument: fastest first, and the one every app already
      // has last.
      expect(saying, lessThan(room));
      expect(room, lessThan(writing));
    });

    testWidgets('photos are a way in, and say only words are kept', (
      WidgetTester tester,
    ) async {
      await _pump(tester, const _SheetUnder(held: true));
      expect(find.text('From your photos'), findsOneWidget);
      expect(
        find.text('Choose up to ten · only their words are kept'),
        findsOneWidget,
      );
    });

    testWidgets('the recorder says a download is coming before it is tapped', (
      WidgetTester tester,
    ) async {
      await _pump(tester, const _SheetUnder(held: false));

      // "One tap to start" followed by a 60 MB download is a surprise that
      // costs a reader's trust once and permanently.
      expect(find.textContaining('needs a one-off download'), findsOneWidget);
    });

    testWidgets('and says nothing about it until it knows', (
      WidgetTester tester,
    ) async {
      // The platform has been asked and has not answered. The row must not
      // guess, in either direction, while it waits.
      final Completer<void> waiting = Completer<void>();
      addTearDown(() => waiting.complete());
      await _pumpUnsettled(tester, _SheetUnder(held: true, until: waiting));

      expect(find.textContaining('one-off download'), findsNothing);
      expect(find.textContaining('read on this phone'), findsNothing);
      expect(find.text('A lecture or a conversation'), findsOneWidget);
    });
  });

  group('capture from outside the app', () {
    const MethodChannel tiles = MethodChannel('constellation/opening');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(tiles, null);
    });

    testWidgets('a phone that cannot hold a tile is offered none', (
      WidgetTester tester,
    ) async {
      // **The platform answering "no", not the platform being absent.** An
      // earlier version of this test set no handler at all, and the call never
      // completed — so it asserted that the row had not been drawn *yet*, which
      // a mutation check showed was no assertion at all. The absent-platform
      // case is `a platform with no tiles offers none` in `opening_test.dart`.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            tiles,
            (MethodCall call) async =>
                call.method == 'tileOfferable' ? false : null,
          );

      await _pump(tester, _Settings(view: _view(due: 0)));

      // A row that cannot work is a list of what you cannot have.
      expect(find.text('Capture from anywhere'), findsNothing);
    });

    testWidgets('and one that can is asked once', (WidgetTester tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(tiles, (MethodCall call) async {
            return switch (call.method) {
              'tileOfferable' => true,
              'offerTile' => true,
              _ => null,
            };
          });

      await _pump(tester, _Settings(view: _view(due: 0)));
      expect(find.text('Capture from anywhere'), findsOneWidget);

      await tester.ensureVisible(find.text('Capture from anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Capture from anywhere'));
      await tester.pumpAndSettle();

      // Once it is there, the row stops being an offer — a settings row that
      // keeps asking for something already done reads as broken.
      expect(find.text('Capture from anywhere'), findsNothing);
      expect(find.text('Capture is in your Quick Settings.'), findsOneWidget);
    });

    testWidgets('and the second tile keeps the screen, asked for by name', (
      WidgetTester tester,
    ) async {
      final List<Object?> offered = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(tiles, (MethodCall call) async {
            if (call.method == 'offerTile') offered.add(call.arguments);
            return switch (call.method) {
              'tileOfferable' => true,
              'offerTile' => true,
              _ => null,
            };
          });

      await _pump(tester, _Settings(view: _view(due: 0)));
      expect(find.text('Keep the screen'), findsOneWidget);

      await tester.ensureVisible(find.text('Keep the screen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep the screen'));
      await tester.pumpAndSettle();
      // ADR-0112: the platform is asked for *this* tile, not the other one.
      expect(offered, <Object?>['keep']);
      expect(find.text('Keep the screen'), findsNothing);
      expect(
        find.text('Keep the screen is in your Quick Settings.'),
        findsOneWidget,
      );
      expect(find.text('Capture from anywhere'), findsOneWidget);

      await tester.ensureVisible(find.text('Capture from anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Capture from anywhere'));
      await tester.pumpAndSettle();
      expect(offered, <Object?>['keep', 'capture']);
      expect(
        find.text('Capture and Keep the screen are in your Quick Settings.'),
        findsOneWidget,
      );
    });

    testWidgets('the assistant is offered, said plainly, and asked again on '
        'the way back', (WidgetTester tester) async {
      bool held = false;
      final List<String> asked = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(tiles, (MethodCall call) async {
            asked.add(call.method);
            return switch (call.method) {
              'assistantHeld' => held,
              'chooseAssistant' => true,
              _ => null,
            };
          });

      await _pump(tester, _Settings(view: _view(due: 0)));
      // ADR-0114: what it replaces is said before the tap.
      expect(find.text('Make Saekhi your assistant'), findsOneWidget);
      expect(find.textContaining('instead of Gemini'), findsOneWidget);

      await tester.ensureVisible(find.text('Make Saekhi your assistant'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make Saekhi your assistant'));
      await tester.pumpAndSettle();
      expect(asked, contains('chooseAssistant'));

      // The role is given in Android's settings; the answer arrives as the
      // app coming back to the front.
      held = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Make Saekhi your assistant'), findsNothing);
      expect(find.textContaining('Saekhi is your assistant.'), findsOneWidget);
    });

    testWidgets('and absent where the platform cannot say', (
      WidgetTester tester,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(tiles, (MethodCall call) async => null);
      await _pump(tester, _Settings(view: _view(due: 0)));
      expect(find.text('Make Saekhi your assistant'), findsNothing);
      expect(find.textContaining('your assistant'), findsNothing);
    });
  });

  group('the health store', () {
    late List<String> asked;

    setUp(() {
      asked = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('constellation/rest'), (
            MethodCall call,
          ) async {
            asked.add(call.method);
            return switch (call.method) {
              'available' => 'available',
              'granted' => true,
              'nights' => <Object?>[],
              _ => null,
            };
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('constellation/rest'),
            null,
          );
    });

    test('a log too short to hold a finding is known without asking', () {
      // The core needs twenty reviews after short nights and twenty after full
      // ones. A log with fewer ops of *any* kind cannot hold that many reviews,
      // whatever the nights say — so there is nothing to ask the phone.
      expect(Rest.couldSayAnything(0), isFalse);
      expect(Rest.couldSayAnything(39), isFalse);
      expect(Rest.couldSayAnything(40), isTrue);
      expect(Rest.leastOps, 40);
    });

    testWidgets('a new reader never wakes Health Connect', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _Settings(view: _view(due: 0)));

      // Three platform calls, sixty days of sleep sessions and a core call, on
      // every cold start, to be told `null` — that is what a reader who cannot
      // possibly have a finding was paying for, for their first several weeks.
      expect(asked, isEmpty);
    });

    testWidgets('a log long enough to matter is looked at', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        _Settings(
          view: _view(due: 0, ops: Rest.leastOps, signals: _sleepOn),
        ),
      );

      // Asked, and asked in order: what is there, then whether it will answer.
      expect(asked, contains('available'));
      expect(asked, contains('granted'));
    });

    testWidgets('without the reader\'s sleep switch, Health Connect is not '
        'asked at all', (WidgetTester tester) async {
      // ADR-0174: Android's permission is not the reader's yes.
      await _pump(tester, _Settings(view: _view(due: 0, ops: Rest.leastOps)));
      expect(asked, isEmpty);
    });
  });
}

/// The capture key, found the way a screen reader finds it — a glyph on its own
/// says nothing, so the label is the contract.
final Finder _key = find.bySemanticsLabel('Capture something');

const Map<String, bool> _sleepOn = <String, bool>{'sleep': true};

CoreView _view({
  required int due,
  int ops = 0,
  Map<String, bool> signals = const <String, bool>{},
}) => CoreView(
  today: TodayView.parse(
    '{"headline":"${due == 0 ? "Nothing due." : "$due cards due."}",'
    '"due_cards":$due,"due_minutes":${due * 2},'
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
  opCount: ops,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  examBlurbs: const <String, String>{},
  notes: const <NoteRow>[],
  wanted: const <String>[],
  signals: signals,
);

/// Today, with the map-target channel it expects above it.
class _TodayUnder extends StatelessWidget {
  const _TodayUnder({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) => MapTarget(
    target: ValueNotifier<String?>(null),
    child: Today(view: view, onReview: () {}, onOpenMap: () {}),
  );
}

/// The capture sheet, told what the phone holds rather than asking it.
class _SheetUnder extends StatelessWidget {
  const _SheetUnder({required this.held, this.until});

  final bool held;

  /// Held open, so a test can look at the row while the answer is in flight.
  final Completer<void>? until;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: CaptureSheet(
      ears: _StubEars(held: held, until: until),
    ),
  );
}

/// A recorder that answers about the model and touches no platform.
class _StubEars extends Ears {
  _StubEars({required this.held, this.until})
    : super(channel: const MethodChannel('test/ears'));

  final bool held;
  final Completer<void>? until;

  @override
  Future<({bool present, int bytes})> model() async {
    await until?.future;
    return (present: held, bytes: held ? 59721011 : 0);
  }
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await _pumpUnsettled(tester, child);
  await tester.pumpAndSettle();
}

Future<void> _pumpUnsettled(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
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
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// The two Settings rooms these tests are about - the ways in and the
/// signals - in one scroll view.
class _Settings extends StatelessWidget {
  const _Settings({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      children: <Widget>[
        SettingsGroupBody(group: SettingsGroup.ways, view: view),
        SettingsGroupBody(group: SettingsGroup.signals, view: view),
      ],
    ),
  );
}
