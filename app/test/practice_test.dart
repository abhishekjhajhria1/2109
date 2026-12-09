/// Practice towards a skill (ADR-0153): the core's answer read whole, the
/// skills on Path, a skill's sheet with its clock and calendar, and the form
/// that adds one.
///
/// The answer below is the one `brain_practice` gave on 5 Nov 2026 for one
/// skill set three days before and one 70-minute session an hour before
/// (`crates/wire/src/practice.rs`), with the calendar's 182 days written as a
/// list rather than pasted.
library;

import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/practice_clock.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/practice.dart';
import 'package:constellation/sheets/skill_form.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 179 quiet days, the session on the 180th, and the two days still to come.
final List<int> _days = <int>[...List<int>.filled(179, 0), 70, 0, 0];

String get _answer => jsonEncode(<String, Object?>{
  'skills': <Object?>[
    <String, Object?>{
      'skill': 'guitar',
      'name': 'Guitar',
      'minutes': 70,
      'target_hours': 10000,
      'level': 'Beginner',
      'next_level': <String, Object?>{'level': 'Apprentice', 'minutes': 1130},
      'heat': 'warm',
      'week_minutes': 70,
      'week_days': 1,
      'per_week': 4,
      'session_minutes': 45,
      'last_ms': 1793935800000,
      'next': 'F major',
      'pace': null,
      'achievements': <Object?>[
        <String, Object?>{'name': 'First session', 'at_ms': 1793935800000},
        <String, Object?>{'name': 'First hour', 'at_ms': 1793935800000},
      ],
      'calendar': _days,
    },
  ],
  'first_day': 20584,
  'calendar': _days,
  'week_minutes': 70,
});

typedef _Written = (String, Map<String, Object?>, DateTime);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  List<String>? said,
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
            palette: Palette.light,
            child: ShellScope(
              go: (Dest _) {},
              pushSheet: (WidgetBuilder b) => pushed?.add(b),
              dismissTop: () => false,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              say: (String s, {String? action, VoidCallback? onAction}) =>
                  said?.add(s),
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

void main() {
  testWidgets(
    'a saved lesson counts as practice, with the lesson kept beside it',
    (WidgetTester tester) async {
      final List<(String, Map<String, Object?>)> wrote =
          <(String, Map<String, Object?>)>[];
      final List<String> said = <String>[];
      final PracticeView practice = PracticeView.parse(_answer);
      await _pump(
        tester,
        CountAsPractice(
          capture: 'cap-9',
          title: 'F chord, slowly',
          practice: practice,
          record: (String kind, Map<String, Object?> fields, DateTime _) =>
              wrote.add((kind, fields)),
        ),
        said: said,
      );
      await tester.tap(find.text('30 min'));
      await tester.pump();
      await tester.tap(find.text(practice.skills.first.name));
      await tester.pump();
      expect(wrote, hasLength(1));
      expect(wrote.single.$1, 'practised');
      expect(wrote.single.$2['lesson'], 'cap-9');
      expect(wrote.single.$2['minutes'], 30);
      expect(wrote.single.$2['skill'], practice.skills.first.skill);
      expect(said.single, startsWith('Counted 30 min of'));
    },
  );

  setUp(() {
    PracticeClock.keep = false;
    PracticeClock.reset();
  });
  tearDown(PracticeClock.reset);

  test('the core\'s answer is read whole, whole numbers and all', () {
    final PracticeView v = PracticeView.parse(_answer);
    final SkillStanding g = v.skills.single;
    expect(g.name, 'Guitar');
    expect(g.minutes, 70);
    expect(g.hours, '1.2');
    expect(g.targetHours, 10000);
    expect(g.level, 'Beginner');
    expect(g.nextLevel, 'Apprentice');
    expect(g.nextLevelMinutes, 1130);
    expect(g.heat, 'warm');
    expect(g.next, 'F major');
    expect(g.pace, isNull);
    expect(g.achievements.map((Achievement a) => a.name), <String>[
      'First session',
      'First hour',
    ]);
    expect(g.calendar, hasLength(182));
    // The grid starts on a Monday, and Friday 6 Nov is its 180th day.
    expect(v.dayOf(0), DateTime(2026, 5, 11));
    expect(v.dayOf(0).weekday, DateTime.monday);
    expect(v.todayIndex(DateTime(2026, 11, 6, 10)), 179);
    expect(PracticeView.parse('{}').skills, isEmpty);
  });

  test('spans and goals are worded the same everywhere', () {
    expect(spanOf(45), '45 min');
    expect(spanOf(120), '2 h');
    expect(spanOf(130), '2 h 10 min');
    expect(thousands(10000), '10,000');
    expect(thousands(100), '100');
    expect(thousands(1234567), '1,234,567');
  });

  test('a running session survives being written down and read back', () {
    final Running r = Running(
      skill: 'guitar',
      name: 'Guitar',
      since: DateTime(2026, 11, 5, 9, 30),
    );
    final Running? back = Running.fromJson(jsonDecode(jsonEncode(r.toJson())));
    expect(back?.skill, 'guitar');
    expect(back?.since, r.since);
    expect(r.minutesAt(DateTime(2026, 11, 5, 9, 30, 10)), 1);
    expect(r.minutesAt(DateTime(2026, 11, 5, 10, 15)), 45);
    expect(Running.fromJson('nonsense'), isNull);
    // One at a time.
    expect(PracticeClock.start('guitar', 'Guitar'), isTrue);
    expect(PracticeClock.start('code', 'Code'), isFalse);
    expect(PracticeClock.clear()?.skill, 'guitar');
    expect(PracticeClock.running.value, isNull);
  });

  testWidgets('with no skills, Path invites one rather than drawing nothing', (
    WidgetTester tester,
  ) async {
    final List<WidgetBuilder> pushed = <WidgetBuilder>[];
    await _pump(
      tester,
      const SkillsBlock(practice: PracticeView.none),
      pushed: pushed,
    );
    expect(find.text('Your skills'), findsOneWidget);
    expect(find.textContaining('count the hours'), findsOneWidget);
    await tester.tap(find.text('+  Add a skill'));
    expect(pushed, hasLength(1));
  });

  testWidgets('a skill on Path says its level, hours and heat, and Start '
      'runs its clock', (WidgetTester tester) async {
    final List<String> said = <String>[];
    await _pump(
      tester,
      SkillsBlock(practice: PracticeView.parse(_answer)),
      said: said,
    );
    expect(find.text('Guitar'), findsOneWidget);
    expect(find.text('Beginner · 1.2 h'), findsOneWidget);
    // The heat in words beside its colour (I-35).
    expect(find.text('Warm'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(PracticeClock.running.value?.skill, 'guitar');
    expect(said.last, 'Guitar - the clock is running');
    expect(find.text('Practising now'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Start'), findsNothing);
  });

  testWidgets('a skill\'s sheet shows where it stands, its calendar and what '
      'it earned', (WidgetTester tester) async {
    await _pump(
      tester,
      SkillSheet(skill: 'guitar', practice: PracticeView.parse(_answer)),
    );
    // The name is the grown sheet's title, so the body never says it twice.
    expect(find.text('Guitar'), findsNothing);
    expect(find.text('Beginner'), findsOneWidget);
    expect(find.text('Next time: F major'), findsOneWidget);
    expect(find.textContaining('to Apprentice'), findsOneWidget);
    expect(find.text('The last 26 weeks'), findsOneWidget);
    expect(
      find.bySemanticsLabel('1 h 10 min over 1 day in the last 26 weeks'),
      findsOneWidget,
    );
    expect(find.text('First hour'), findsOneWidget);
    expect(find.text('First session'), findsOneWidget);
    expect(
      find.textContaining('4 days a week, 45 min a session'),
      findsOneWidget,
    );
  });

  testWidgets('time already done is logged with what was worked on', (
    WidgetTester tester,
  ) async {
    final List<_Written> written = <_Written>[];
    await _pump(
      tester,
      SkillSheet(
        skill: 'guitar',
        practice: PracticeView.parse(_answer),
        record: (String k, Map<String, Object?> f, DateTime at) =>
            written.add((k, f, at)),
      ),
    );
    await tester.tap(find.text('Log time you already did'));
    await tester.pump();
    await tester.tap(find.text('45 min'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText).first, 'scales');
    await tester.tap(find.text('Keep 45 min'));
    await tester.pump();

    expect(written, hasLength(1));
    expect(written.single.$1, 'practised');
    expect(written.single.$2['skill'], 'guitar');
    expect(written.single.$2['minutes'], 45);
    expect(written.single.$2['focus'], 'scales');
    expect(written.single.$2.containsKey('next'), isFalse);
  });

  testWidgets('a running clock is stopped, adjusted and kept from when it '
      'began', (WidgetTester tester) async {
    final List<_Written> written = <_Written>[];
    final DateTime began = DateTime.now().subtract(
      const Duration(minutes: 24, seconds: 30),
    );
    PracticeClock.start('guitar', 'Guitar', at: began);
    await _pump(
      tester,
      SkillSheet(
        skill: 'guitar',
        practice: PracticeView.parse(_answer),
        record: (String k, Map<String, Object?> f, DateTime at) =>
            written.add((k, f, at)),
      ),
    );
    expect(find.text('Stop'), findsOneWidget);
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(PracticeClock.running.value, isNull);
    expect(find.text('25 min'), findsOneWidget);
    await tester.tap(find.text('+ 5 min'));
    await tester.pump();
    await tester.tap(find.text('Keep 30 min'));
    await tester.pump();

    expect(written.single.$2['minutes'], 30);
    expect(written.single.$3, began);
  });

  testWidgets('a new skill is written with its goal and plan', (
    WidgetTester tester,
  ) async {
    final List<_Written> written = <_Written>[];
    final List<String> said = <String>[];
    await _pump(
      tester,
      SkillForm(
        record: (String k, Map<String, Object?> f, DateTime at) =>
            written.add((k, f, at)),
      ),
      said: said,
    );
    // No name, nothing to add.
    await tester.tap(find.text('Add the skill'));
    await tester.pump();
    expect(written, isEmpty);
    expect(said, isEmpty);

    await tester.enterText(find.byType(EditableText), 'Guitar');
    await tester.pump();
    await tester.tap(find.text('1,000 hours'));
    await tester.tap(find.text('5'));
    await tester.tap(find.text('1 h'));
    await tester.pump();
    await tester.tap(find.text('Add the skill'));
    await tester.pump();

    final Map<String, Object?> f = written.single.$2;
    expect(written.single.$1, 'skill');
    expect(f['name'], 'Guitar');
    expect(f['target_hours'], 1000);
    expect(f['per_week'], 5);
    expect(f['minutes'], 60);
    expect(f['dropped'], false);
    expect(said.last, 'Guitar added');
  });

  testWidgets('a skill can be stopped, and its hours stay', (
    WidgetTester tester,
  ) async {
    final List<_Written> written = <_Written>[];
    final List<String> said = <String>[];
    final SkillStanding guitar = PracticeView.parse(_answer).skills.single;
    int removed = 0;
    await _pump(
      tester,
      SkillForm(
        editing: guitar,
        record: (String k, Map<String, Object?> f, DateTime at) =>
            written.add((k, f, at)),
        onRemoved: () => removed++,
      ),
      said: said,
    );
    expect(find.text('Save'), findsOneWidget, reason: 'its name kept');
    await tester.tap(find.text('Stop tracking it'));
    await tester.pump();
    expect(written.single.$2['skill'], 'guitar');
    expect(written.single.$2['dropped'], true);
    expect(said.last, contains('its hours stay'));
    expect(removed, 1, reason: 'its own sheet is told, once');
  });
}
