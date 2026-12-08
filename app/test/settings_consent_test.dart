// Settings in five rooms (M6 of the simple-first plan) must not lose a
// consent. The plan named the risk - "The Settings rewrite losing a
// consent" - and this is its check: every consent op the core can record
// (AGENTS.md rule 4) has a row in one of the five rooms, the search finds
// that row and opens the right room, and the room draws it wherever this
// host can draw it.
//
// The consents are read from the core's own source, so a new `*Allowed` op
// or a new signal fails here until Settings says where it is switched.

import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/settings.dart';
import 'package:constellation/sheets/sleep_times.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Each consent, by the core's op and - for a signal or a source - which
/// one, beside the row of Settings that gives it and the room it is in.
const List<(String, String, String, SettingsGroup)> _consents =
    <(String, String, String, SettingsGroup)>[
      ('WatchingAllowed', '', 'Screen time', SettingsGroup.privacy),
      ('ObservingAllowed', '', 'Notice how I study', SettingsGroup.privacy),
      ('AdaptingAllowed', '', 'Adapt to how I study', SettingsGroup.assistant),
      ('CatchingAllowed', 'clipboard', 'What you copy', SettingsGroup.privacy),
      (
        'CatchingAllowed',
        'folder',
        'Your screenshots folder',
        SettingsGroup.privacy,
      ),
      ('ConnectorAllowed', '', 'AI apps', SettingsGroup.connections),
      ('FocusAllowed', '', 'Study mode', SettingsGroup.days),
      (
        'AskingAllowed',
        '',
        'Word answers from your notes',
        SettingsGroup.assistant,
      ),
      ('SignalAllowed', 'apps', 'Which apps', SettingsGroup.privacy),
      ('SignalAllowed', 'steps', 'Steps', SettingsGroup.privacy),
      (
        'SignalAllowed',
        'calendar',
        'Plan around your calendar',
        SettingsGroup.privacy,
      ),
      ('SignalAllowed', 'sleep', 'Sleep', SettingsGroup.privacy),
      (
        'SignalAllowed',
        'workouts',
        'Workouts from your watch',
        SettingsGroup.privacy,
      ),
      (
        'SignalAllowed',
        'sleep_sensed',
        'No watch? Let the phone tell',
        SettingsGroup.privacy,
      ),
      (
        'SignalAllowed',
        'messages',
        'Messages while you\'re busy',
        SettingsGroup.privacy,
      ),
      (
        'SignalAllowed',
        'meeting_titles',
        'Show meeting names',
        SettingsGroup.privacy,
      ),
      (
        'ActingAllowed',
        'busy_replies',
        'Tell them you\'re busy',
        SettingsGroup.privacy,
      ),
      ('ActingAllowed', 'send_sms', 'Send texts for me', SettingsGroup.privacy),
    ];

/// Consents given somewhere other than Settings, each for a reason that
/// outlives this test.
const Map<String, String> _elsewhere = <String, String>{
  // The browser extension's: which sites it may notice, in its own options.
  'DriftingAllowed': 'the browser extension asks it',
  // Given person by person, in the partner sheet - reached from
  // Connections, Studying with you.
  'SharingAllowed': 'given to one person at a time',
};

/// Rows this host cannot draw: Android-only, or behind a platform host or a
/// build setting the test does not have. Their words are still checked in
/// the source that draws them.
const Set<String> _hosted = <String>{
  'Screen time',
  'What you copy',
  'AI apps',
  'No watch? Let the phone tell',
  'Messages while you\'re busy',
  'Tell them you\'re busy',
  'Send texts for me',
};

CoreView _view() => CoreView(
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
  opCount: 12,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  examBlurbs: const <String, String>{},
  notes: const <NoteRow>[],
  wanted: const <String>[],
  // Every signal on, so a row drawn only under another's yes is drawn.
  signals: const <String, bool>{'sleep': true, 'calendar': true, 'apps': true},
  watching: true,
);

String _snake(String camel) => camel
    .replaceAllMapped(RegExp('(?<=[a-z])[A-Z]'), (Match m) => '_${m[0]}')
    .toLowerCase();

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 6000)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 6000)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
            child: PaperScope(
              paper: Paper.light,
              child: SingleChildScrollView(child: child),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  final String op = File('../crates/core/src/op.rs').readAsStringSync();

  test('every consent the core can record has a row in Settings', () {
    final Set<String> allowed = <String>{
      for (final RegExpMatch m in RegExp(
        r'^    ([A-Z]\w*Allowed) \{',
        multiLine: true,
      ).allMatches(op))
        m[1]!,
    };
    expect(allowed, contains('SignalAllowed'), reason: 'the source moved');
    for (final String kind in allowed) {
      if (_elsewhere.containsKey(kind)) continue;
      expect(
        _consents.any((c) => c.$1 == kind),
        isTrue,
        reason: '$kind has no row in any of the five rooms',
      );
    }

    // Each signal by its wire name, from the core's own enum.
    final String signals = RegExp(
      r'pub enum Signal \{(.*?)\n\}',
      dotAll: true,
    ).firstMatch(op)![1]!;
    final List<String> names = <String>[
      for (final RegExpMatch m in RegExp(
        r'^    ([A-Z]\w*),',
        multiLine: true,
      ).allMatches(signals))
        _snake(m[1]!),
    ];
    expect(names, contains('meeting_titles'), reason: 'the enum moved');
    for (final String signal in names) {
      expect(
        _consents.any((c) => c.$2 == signal),
        isTrue,
        reason: 'the $signal signal has no row in any of the five rooms',
      );
    }
  });

  test('the search finds every consent and opens the room it is in', () {
    for (final (String kind, String which, String row, SettingsGroup room)
        in _consents) {
      final List<(String, SettingsGroup, String)> found = settingsFound(row);
      final Iterable<(String, SettingsGroup, String)> exact = found.where(
        (r) => r.$1 == row,
      );
      expect(exact, hasLength(1), reason: '$kind $which: "$row" not found');
      expect(exact.single.$2, room, reason: '"$row" opens the wrong room');
    }
  });

  testWidgets('each room draws the consents it holds', (
    WidgetTester tester,
  ) async {
    for (final SettingsGroup room in SettingsGroup.values) {
      await _pump(tester, SettingsGroupBody(group: room, view: _view()));
      for (final (String _, String _, String row, SettingsGroup home)
          in _consents) {
        if (home != room || _hosted.contains(row)) continue;
        expect(
          find.text(row),
          findsWidgets,
          reason: '"$row" is not drawn in ${room.heading}',
        );
      }
    }
    // What this host cannot draw is still written where it is drawn.
    final String source = File('lib/sheets/settings.dart').readAsStringSync();
    for (final String row in _hosted) {
      expect(
        source.contains("'${row.replaceAll("'", "\\'")}'"),
        isTrue,
        reason: '"$row" is not in Settings any more',
      );
    }
  });

  group('sleep times', () {
    StartView start(String json) => StartView.parse(json);

    test('the row says the hours and where they came from', () {
      expect(
        sleepTimesSaid(
          start('{"sleep":"fixed","bed":1410,"wake":420,"hours_from":"said"}'),
        ),
        '23:30 to 7:00',
      );
      expect(
        sleepTimesSaid(
          start('{"sleep":"fixed","bed":1500,"wake":540,"hours_from":"said"}'),
        ),
        '1:00 to 9:00',
      );
      expect(
        sleepTimesSaid(start('{"bed":1395,"wake":435,"hours_from":"nights"}')),
        '23:15 to 7:15, from your nights',
      );
      expect(
        sleepTimesSaid(start('{"bed":1380,"wake":420,"hours_from":"usual"}')),
        '23:00 to 7:00 until you say',
      );
      expect(
        sleepTimesSaid(
          start(
            '{"sleep":"not_fixed","bed":1380,"wake":420,"hours_from":"usual"}',
          ),
        ),
        'They change · 23:00 to 7:00 for now',
      );
    });

    testWidgets('the sheet writes the whole answer, as day one does', (
      WidgetTester tester,
    ) async {
      final List<(bool, int, int)> wrote = <(bool, int, int)>[];
      await _pump(
        tester,
        SleepTimesSheet(
          start: start(
            '{"sleep":"fixed","bed":1380,"wake":420,"hours_from":"said"}',
          ),
          write: (bool fixed, int bed, int wake) =>
              wrote.add((fixed, bed, wake)),
        ),
      );
      // Past midnight is written as minutes past midnight, as the core
      // takes it.
      await tester.tap(find.text('1:00'));
      await tester.tap(find.text('6:30'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      expect(wrote.single, (true, 60, 390));

      await tester.tap(find.text('They change'));
      expect(wrote.last.$1, isFalse);
    });

    testWidgets('a time set elsewhere is shown, never nothing chosen', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        SleepTimesSheet(
          start: start(
            '{"sleep":"fixed","bed":1395,"wake":445,"hours_from":"said"}',
          ),
          write: (bool _, int _, int _) {},
        ),
      );
      expect(find.text('23:15'), findsOneWidget);
      expect(find.text('7:25'), findsOneWidget);
    });
  });
}
