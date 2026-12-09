/// The camera.
///
/// Renders real screens at real device metrics, against literal answers from the
/// real core, and writes PNGs. **Named `shots.dart`, not `shots_test.dart`, so
/// `flutter test` does not collect it** — a camera has no business failing the
/// suite.
///
/// Run it:
///
/// ```
/// flutter test test/shots/shots.dart --update-goldens
/// ```
///
/// Why it earns its keep: fourteen real visual bugs in the previous build were
/// found this way and **none of them broke a test**. Almost all were a number
/// transcribed without the rule that produced it — a pip aligned to a baseline
/// it does not have, a 32pt tile that did not grow with 200% type, a hairline
/// inset that stayed at 58 while the tile moved. Together they were most of what
/// made the app look poorly designed.
///
/// Two phones, because 360 is **the width that breaks things** — where four
/// grade columns, four navbar labels and a two-line row all run out of slack.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:constellation/screens/desk.dart';
import 'package:constellation/core/ai.dart' show Secrets;
import 'package:constellation/core/answers.dart';
import 'package:constellation/core/party.dart';
import 'package:constellation/core/territory.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/diagram.dart';
import 'package:constellation/design/scene.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/main.dart' show barFor;
import 'package:constellation/core/view.dart';
import 'package:constellation/screens/begin.dart';
import 'package:constellation/screens/atlas.dart';
import 'package:constellation/screens/atlas_list.dart';
import 'package:constellation/core/asking.dart' show Reading;
import 'package:constellation/screens/chat.dart';
import 'package:constellation/screens/curious.dart' show CuriousDest;
import 'package:constellation/sheets/plus.dart';
import 'package:constellation/screens/path.dart';
import 'package:constellation/screens/review.dart';
import 'package:constellation/screens/your_day.dart';
import 'package:constellation/screens/you.dart';
import 'package:constellation/sheets/settings.dart'
    show SettingsGroup, SettingsGroupBody, SettingsIndex;
import 'package:constellation/sheets/sleep_times.dart' show showSleepTimes;
import 'package:constellation/sheets/caught.dart';
import 'package:constellation/sheets/concept.dart';
import 'package:constellation/sheets/document.dart';
import 'package:constellation/sheets/facts.dart';
import 'package:constellation/sheets/focus.dart' show FocusConsent;
import 'package:constellation/sheets/life.dart' show LifeSheet;
import 'package:constellation/sheets/practice.dart' show SkillSheet;
import 'package:constellation/sheets/kept.dart';
import 'package:constellation/sheets/letter.dart';
import 'package:constellation/sheets/look_back.dart';
import 'package:constellation/sheets/quarterly.dart';
import 'package:constellation/sheets/connect.dart';
import 'package:constellation/sheets/doors.dart';
import 'package:constellation/sheets/edit_today.dart' show EditTodaySheet;
import 'package:constellation/sheets/note.dart';
import 'package:constellation/sheets/partner.dart';
import 'package:constellation/sheets/party.dart';
import 'package:constellation/sheets/roadmaps.dart';
import 'package:constellation/sheets/tasks.dart';
import 'package:constellation/sheets/week.dart';
import 'package:constellation/sheets/goals.dart' show GoalForm;
import 'package:constellation/sheets/in_the_way.dart' show showWhatsInTheWay;
import 'package:constellation/sheets/money.dart' show MoneySheet;
import 'package:constellation/screens/needs_you.dart' show NeedsYouSheet;
import 'package:constellation/design/paper/sheets.dart' show showFormSheet;
import 'package:constellation/sheets/work_hours.dart' show showWorkHours;
import 'package:constellation/core/life.dart'
    show AskLine, LifeView, WorkHours, WorkSlot;
import 'package:constellation/design/paper/tile.dart' show PaperBlock;
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/shell/bar.dart' show AskFace;
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/room.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../day_answer.dart';
import '../fakes/party.dart';
import '../fonts.dart';

/// A device to photograph at. Logical points, plus the insets a real phone has.
class Phone {
  const Phone(this.name, this.size, {required this.top, required this.bottom});

  /// Filename fragment.
  final String name;

  /// Logical size.
  final Size size;

  /// Status bar inset.
  final double top;

  /// Gesture bar inset. **Read, never hardcoded to 34** — but a camera has to
  /// stand in for the device, so here is where the number is allowed to be
  /// literal.
  final double bottom;
}

const List<Phone> phones = [
  Phone('pixel', Size(412, 915), top: 48, bottom: 24),
  Phone('small', Size(360, 800), top: 24, bottom: 0),
];

/// 85%, default, and 200% — the three the design must survive.
const List<double> scales = [0.85, 1.0, 2.0];

void main() {
  setUpAll(loadShippedFonts);

  final Map<String, dynamic> dayOne = _fixture('day-one.json');
  final Map<String, dynamic> weekIn = _fixture('week-in.json');

  testWidgets('begin', (WidgetTester tester) async {
    // **Day one** (ADR-0209): the first page - what fills your days - as a
    // new reader meets it, nothing chosen yet, so the foot says to pick one
    // and Continue waits. On the paper band, as the app draws it.
    final CoreView fresh = CoreView(
      today: TodayView.parse('{}'),
      exams: const <ExamStanding>[],
      nodes: const <MapNode>[],
      roadmap: RoadmapView.parse('{}'),
      ladder: const <LadderRung>[],
      titles: const <String, String>{},
      routine: RoutineView.parse('{}'),
      kept: null,
      checkIn: null,
      outlook: null,
      opCount: 0,
      library: LibraryView.parse('{}'),
      examNames: _examNames,
      examGroups: _examGroups,
    );
    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'begin',
            child: Shell(
              // Day one has one destination and therefore no bar.
              destinations: const [Dest.today],
              paper: const <Dest>{Dest.today},
              build: (BuildContext context, Dest dest) =>
                  Begin(view: fresh, arrive: (_) {}),
            ),
          );
        }
      }
    }

    // **Pages 2 to 4**, as the drawing showed them: a student with a course,
    // an exam and a skill added; the third page as it opens, sleep not yet
    // answered, so the phone may learn it; and their Today, the Student
    // setup picked from the first answer, with the core's three lines.
    final CoreView answered = CoreView(
      today: TodayView.parse('{"exams":["gmat"]}'),
      exams: const <ExamStanding>[],
      nodes: const <MapNode>[],
      roadmap: RoadmapView.parse('{}'),
      ladder: const <LadderRung>[],
      titles: const <String, String>{},
      routine: RoutineView.parse('{}'),
      kept: null,
      checkIn: null,
      outlook: null,
      opCount: 0,
      library: LibraryView.parse('{}'),
      examNames: _examNames,
      examGroups: _examGroups,
      start: StartView.parse(
        jsonEncode(<String, Object?>{
          'started': true,
          'days': 'studying',
          'lines': <String>[
            'Plan each day around Calculus II and your roadmap, and keep '
                '23:00 to 07:00 quiet.',
            'Remind you at the right moment, and move a gym evening you '
                'miss.',
            'Keep your study and Guitar going, a little at a time.',
          ],
        }),
      ),
      composition: CompositionView.parse(compositionAnswer(setup: 'student')),
      life: LifeView.parse(
        jsonEncode(<String, Object?>{
          'courses': <Object?>[
            <String, Object?>{
              'id': 'c1',
              'name': 'Calculus II',
              'credits': 4,
              'min_attendance': 75,
            },
          ],
        }),
      ),
      practice: PracticeView.parse(
        jsonEncode(<String, Object?>{
          'skills': <Object?>[
            <String, Object?>{
              'skill': 's1',
              'name': 'Guitar',
              'per_week': 3,
              'session_minutes': 30,
            },
          ],
        }),
      ),
    );
    for (final (BeginStep step, String name) in <(BeginStep, String)>[
      (BeginStep.things, 'begin-things'),
      (BeginStep.rhythm, 'begin-rhythm'),
      (BeginStep.today, 'begin-today'),
    ]) {
      for (final (Phone phone, bool dark, double scale)
          in <(Phone, bool, double)>[
            (phones[0], false, 1.0),
            (phones[0], true, 1.0),
            (phones[1], false, 2.0),
          ]) {
        await _shoot(
          tester,
          phone: phone,
          dark: dark,
          scale: scale,
          name: name,
          child: Shell(
            destinations: const [Dest.today],
            paper: const <Dest>{Dest.today},
            build: (BuildContext context, Dest dest) =>
                Begin(view: answered, arrive: (_) {}, at: step),
          ),
        );
      }
    }
  });

  testWidgets('your day', (WidgetTester tester) async {
    // **The new Today** (ADR-0191), from the literal answer its tests read:
    // Calm and Pastel, light and dark, at both widths, and at 200%; the
    // week by its word; and the item sheet grown out of the Maths row - a
    // class that ended unmarked, so the sheet has both its buttons (Physics,
    // not yet begun, has none: a class is marked once it has begun).
    final CoreView view = dayView(dayAnswer());
    Widget day({RowColour rows = RowColour.calm}) => SettingsHost(
      initial: Settings(rows: rows),
      child: Shell(
        destinations: barFor(chosen: true, arriving: false),
        onAsk: (BuildContext _, {bool rise = false}) {},
        paper: const <Dest>{Dest.today},
        build: (BuildContext context, Dest dest) => dest == Dest.today
            ? YourDay(view: view, clock: () => dayNow)
            : const SizedBox.shrink(),
      ),
    );
    Future<void> week(WidgetTester t) async {
      await t.tap(find.text('Week'));
      await t.pump(const Duration(milliseconds: 800));
    }

    Future<void> maths(WidgetTester t) async {
      await t.tap(find.text('Maths').first);
      await t.pump(const Duration(milliseconds: 1200));
    }

    for (final Phone phone in phones) {
      for (final bool dark in <bool>[false, true]) {
        for (final RowColour rows in RowColour.values) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: 1.0,
            name: 'day-${rows.name}',
            child: day(rows: rows),
          );
        }
        await _shoot(
          tester,
          phone: phone,
          dark: dark,
          scale: 1.0,
          name: 'week',
          child: day(),
          drive: week,
        );
      }
    }
    for (final bool dark in <bool>[false, true]) {
      for (final RowColour rows in RowColour.values) {
        await _shoot(
          tester,
          phone: phones.first,
          dark: dark,
          scale: 1.0,
          name: 'block-${rows.name}',
          child: day(rows: rows),
          drive: maths,
        );
      }
    }
    // The big type, on the narrow phone.
    for (final RowColour rows in RowColour.values) {
      await _shoot(
        tester,
        phone: phones.last,
        dark: false,
        scale: 2.0,
        name: 'day-${rows.name}',
        child: day(rows: rows),
      );
    }
    await _shoot(
      tester,
      phone: phones.last,
      dark: false,
      scale: 2.0,
      name: 'week',
      child: day(),
      drive: week,
    );
    await _shoot(
      tester,
      phone: phones.last,
      dark: false,
      scale: 2.0,
      name: 'block-calm',
      child: day(),
      drive: maths,
    );

    // **Due soon** at the foot of the day (feat-deadlines), scrolled to: a
    // late lab report first, the essay, the exam with no tick, the fee with
    // its time; and the essay's sheet - when, where from, when it rings.
    Future<void> due(WidgetTester t) async {
      await t.scrollUntilVisible(
        find.text('Pay the hostel fee'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
    }

    Future<void> essay(WidgetTester t) async {
      await due(t);
      await t.tap(find.text('Essay draft').first);
      await t.pump(const Duration(milliseconds: 1200));
    }

    for (final Phone phone in phones) {
      for (final bool dark in <bool>[false, true]) {
        for (final RowColour rows in RowColour.values) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: 1.0,
            name: 'due-${rows.name}',
            child: day(rows: rows),
            drive: due,
          );
        }
      }
    }
    for (final bool dark in <bool>[false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'due-sheet',
        child: day(rows: RowColour.pastel),
        drive: essay,
      );
    }
    for (final RowColour rows in RowColour.values) {
      await _shoot(
        tester,
        phone: phones.last,
        dark: false,
        scale: 2.0,
        name: 'due-${rows.name}',
        child: day(rows: rows),
        drive: due,
      );
    }
    await _shoot(
      tester,
      phone: phones.last,
      dark: false,
      scale: 2.0,
      name: 'due-sheet',
      child: day(),
      drive: essay,
    );
  });

  testWidgets('get back to', (WidgetTester tester) async {
    // **Get back to** (ADR-0194), under the day and above Due soon, from the
    // literal answer its tests read: Riya's shared message from last night,
    // Aman from a busy stretch, Mom who was told the reader would reply
    // later; and Mom's sheet - when she wrote, when it rings, Replied and
    // Later.
    final CoreView view = dayView(dayAnswer(getBackTo: getBackAnswer()));
    Widget day({RowColour rows = RowColour.calm}) => SettingsHost(
      initial: Settings(rows: rows),
      child: Shell(
        destinations: barFor(chosen: true, arriving: false),
        onAsk: (BuildContext _, {bool rise = false}) {},
        paper: const <Dest>{Dest.today},
        build: (BuildContext context, Dest dest) => dest == Dest.today
            ? YourDay(view: view, clock: () => dayNow)
            : const SizedBox.shrink(),
      ),
    );
    Future<void> group(WidgetTester t) async {
      await t.scrollUntilVisible(
        find.text('Mom'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
    }

    Future<void> mom(WidgetTester t) async {
      await group(t);
      await t.tap(find.text('Mom').first);
      await t.pump(const Duration(milliseconds: 1200));
    }

    for (final Phone phone in phones) {
      for (final bool dark in <bool>[false, true]) {
        for (final RowColour rows in RowColour.values) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: 1.0,
            name: 'get-back-${rows.name}',
            child: day(rows: rows),
            drive: group,
          );
        }
      }
    }
    for (final bool dark in <bool>[false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'get-back-sheet',
        child: day(rows: RowColour.pastel),
        drive: mom,
      );
    }
    for (final RowColour rows in RowColour.values) {
      await _shoot(
        tester,
        phone: phones.last,
        dark: false,
        scale: 2.0,
        name: 'get-back-${rows.name}',
        child: day(rows: rows),
        drive: group,
      );
    }
    await _shoot(
      tester,
      phone: phones.last,
      dark: false,
      scale: 2.0,
      name: 'get-back-sheet',
      child: day(),
      drive: mom,
    );
  });

  testWidgets('setups and tiles', (WidgetTester tester) async {
    // **Edit Today's setups, with their tiles** (ADR-0195 §6): a number or
    // one thing to do as a tile, two in a row side by side, a list to tick
    // as rows - Student in both row colours, both themes and both widths,
    // and at 200% where a pair stacks; Work and Learner; and the sheet,
    // with Tile or Row beside each section on Today. *Just the day* is the
    // `day-` shots above, unchanged.
    // Under an Overlay and the widgets' localizations, as WidgetsApp and
    // main.dart put the app: the sheet's list lifts a section into one and
    // reads its screen-reader words from the other.
    Widget today(String setup, {RowColour rows = RowColour.calm}) =>
        Localizations(
          locale: const Locale('en'),
          delegates: const <LocalizationsDelegate<Object?>>[
            DefaultWidgetsLocalizations.delegate,
          ],
          child: Overlay(
            initialEntries: <OverlayEntry>[
              OverlayEntry(builder: (BuildContext _) => _today(setup, rows)),
            ],
          ),
        );
    // The first section a little under the top, as a reader scrolls to it.
    Future<void> Function(WidgetTester) toSections(String first) =>
        (WidgetTester t) async {
          await Scrollable.ensureVisible(
            t.element(find.text(first).last),
            alignment: 0.08,
          );
          await t.pumpAndSettle();
        };
    Future<void> edit(WidgetTester t) async {
      showGrown(
        t.element(find.text('Edit Today')),
        title: 'Edit Today',
        body: (BuildContext _) => EditTodaySheet(
          composition: CompositionView.parse(
            compositionAnswer(setup: 'student', chosen: true),
          ),
          write: (String _, List<String> _, List<String> _) {},
        ),
      );
      await t.pump(const Duration(milliseconds: 1200));
    }

    for (final Phone phone in phones) {
      for (final bool dark in <bool>[false, true]) {
        for (final RowColour rows in RowColour.values) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: 1.0,
            name: 'today-student-${rows.name}',
            child: today('student', rows: rows),
            drive: toSections('Timetable'),
          );
        }
      }
      for (final String setup in <String>['work', 'learner']) {
        await _shoot(
          tester,
          phone: phone,
          dark: false,
          scale: 1.0,
          name: 'today-$setup-pastel',
          child: today(setup, rows: RowColour.pastel),
          drive: toSections(setup == 'work' ? 'Due soon' : 'Review'),
        );
      }
    }
    await _shoot(
      tester,
      phone: phones.last,
      dark: false,
      scale: 2.0,
      name: 'today-student-calm',
      child: today('student'),
      drive: toSections('Timetable'),
    );
    for (final bool dark in <bool>[false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'edit-today',
        child: today('student'),
        drive: edit,
      );
    }
    await _shoot(
      tester,
      phone: phones.last,
      dark: false,
      scale: 2.0,
      name: 'edit-today',
      child: today('student'),
      drive: edit,
    );
  });

  testWidgets('work day', (WidgetTester tester) async {
    // **A working day** (ADR-0192), from the literal answer its tests read:
    // work hours 9 to 6 as a faint line, *Design review* by its name (the
    // reader showed meeting names) and a time with no name as Busy; the
    // week, each line counting meetings and never naming one; and the
    // work-hours sheet on its first opening, a weekday nine to six, and
    // read back as a split day.
    Widget day({RowColour rows = RowColour.calm}) => SettingsHost(
      initial: Settings(rows: rows),
      child: Shell(
        destinations: barFor(chosen: true, arriving: false),
        onAsk: (BuildContext _, {bool rise = false}) {},
        paper: const <Dest>{Dest.today},
        build: (BuildContext context, Dest dest) => dest == Dest.today
            ? YourDay(
                view: dayView(workDayAnswer(), ahead: workWeek),
                clock: () => dayNow,
              )
            : const SizedBox.shrink(),
      ),
    );
    Future<void> week(WidgetTester t) async {
      await t.tap(find.text('Week'));
      await t.pump(const Duration(milliseconds: 800));
    }

    for (final Phone phone in phones) {
      for (final bool dark in <bool>[false, true]) {
        await _shoot(
          tester,
          phone: phone,
          dark: dark,
          scale: 1.0,
          name: 'work-day-calm',
          child: day(),
        );
      }
    }
    for (final bool dark in <bool>[false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'work-day-pastel',
        child: day(rows: RowColour.pastel),
      );
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'work-week',
        child: day(),
        drive: week,
      );
    }
    await _shoot(
      tester,
      phone: phones.last,
      dark: false,
      scale: 2.0,
      name: 'work-day-calm',
      child: day(),
    );

    final WorkHours split = WorkHours(
      slots: <WorkSlot>[
        for (final String d in <String>[
          'mon',
          'tue',
          'wed',
          'thu',
          'fri',
        ]) ...<WorkSlot>[
          WorkSlot(day: d, start: 540, end: 780),
          WorkSlot(day: d, start: 840, end: 1080),
        ],
      ],
      said: 'Mon to Fri, 9 to 1 and 2 to 6',
    );
    for (final (
          String name,
          WorkHours? current,
          Phone phone,
          bool dark,
          double scale,
        )
        in <(String, WorkHours?, Phone, bool, double)>[
          ('work-hours', null, phones.first, false, 1.0),
          ('work-hours', null, phones.first, true, 1.0),
          ('work-hours', null, phones.last, false, 2.0),
          ('work-hours-split', split, phones.first, false, 1.0),
        ]) {
      late BuildContext inner;
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: name,
        child: Shell(
          destinations: const <Dest>[Dest.today],
          build: (BuildContext context, Dest _) {
            inner = context;
            return const SizedBox.expand();
          },
        ),
        drive: (WidgetTester tester) async {
          showWorkHours(inner, current);
          await tester.pumpAndSettle();
        },
      );
    }
  });

  testWidgets('hours', (WidgetTester tester) async {
    // **The same reader's landscape at five hours of one day** (ADR-0095):
    // first light, the morning's golden hour, noon, sunset, night. The lights
    // are the core's own answers for those instants on the fixture's clock
    // (`hours` in landscape.json), so each frame is a sky the app really
    // paints at that time, not a colour somebody picked.
    final Map<String, dynamic> land = _fixture('landscape.json');
    final SceneView base = SceneView.parse(jsonEncode(land['scene']));
    final double recall = (land['today']['recall'] as num).toDouble();
    final List<SceneView> hours = <SceneView>[
      for (final Object? light in land['hours'] as List<Object?>)
        SceneView.parse(
          jsonEncode(<String, Object?>{
            ...(land['scene'] as Map<String, dynamic>),
            'light': light,
          }),
        ),
    ];
    expect(hours, hasLength(5));
    expect(base.trees, isNotEmpty);
    for (final bool dark in [false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'hours',
        child: Column(
          children: <Widget>[
            for (final SceneView scene in hours)
              SizedBox(
                height: 183,
                child: SceneCanvas(
                  scene: scene,
                  stageTop: 24,
                  moon: Moon(
                    lit: recall,
                    centre: const Offset(412 - 20 - 23, 8 + 23),
                    radius: 23,
                  ),
                ),
              ),
          ],
        ),
      );
    }
  });

  testWidgets('day one', (WidgetTester tester) async {
    // **The reader nothing in this file had ever photographed.** Every other
    // shot here is a reader a week in, with three concepts lit and a fixture
    // written when the content held 29 roadmaps. Day one is the state one tap
    // after the picker: content loaded, one path followed, nothing done - and
    // it is the state every single reader passes through.
    //
    // ADR-0058 built the gateway headline for exactly this morning and the
    // camera could not see it. The core's own answer here is *"Integers next:
    // 38 other topics build on it."*
    final Territory world = _shippedWorld();
    final CoreView view = CoreView(
      today: TodayView.parse(jsonEncode(dayOne['today'])),
      scene: SceneView.parse(jsonEncode(dayOne['scene'])),
      // The shipped rows, with the one the reader followed marked.
      exams: <ExamStanding>[
        for (final ExamStanding e in _shippedStandings())
          ExamStanding(
            id: e.id,
            concepts: e.concepts,
            chosen: e.id == 'gmat',
            shares: e.shares,
          ),
      ],
      // Empty, and correct: `map_nodes` answers what has been touched, and
      // nothing has. The sky on these screens is drawn entirely from the path
      // (ADR-0058), which is the whole point of photographing this state.
      nodes: MapNode.parseAll(jsonEncode(dayOne['mapNodes'])),
      roadmap: RoadmapView.parse(jsonEncode(dayOne['roadmap'])),
      ladder: const <LadderRung>[],
      titles: _shippedTitles(),
      routine: RoutineView.parse('{}'),
      kept: null,
      // **Null rather than invented.** A check-in, an outlook and a diagnosis
      // all need a log to be computed from, and day one has one op in it. What
      // the screen does with none of the three is the thing being photographed.
      checkIn: null,
      outlook: null,
      diagnoses: const <Diagnosis>[],
      opCount: 1,
      library: LibraryView.parse(jsonEncode(dayOne['library'])),
      examNames: _examNames,
      examGroups: _examGroups,
      territory: world,
    );

    for (final (Phone phone, bool dark, double scale)
        in <(Phone, bool, double)>[
          (phones.first, false, 1.0),
          (phones.first, true, 1.0),
          (phones.last, true, 2.0),
        ]) {
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'today-day-one',
        child: Shell(
          destinations: barFor(chosen: true, arriving: false),
          // The new Today on day one (ADR-0191, ADR-0195): the first steps,
          // and Edit Today at the foot.
          build: (BuildContext context, Dest dest) =>
              YourDay(view: view, clock: () => DateTime(2025, 9, 4, 10)),
        ),
      );
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'path-day-one',
        child: PathScreen(view: view, onOpenAtlas: () {}),
      );
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'you-day-one',
        child: SettingsHost(child: You(view: view)),
      );
    }
  });

  testWidgets('destinations', (WidgetTester tester) async {
    final Territory world = _shippedWorld();
    final CoreView base = _weekView(weekIn, territory: world);
    // The Map wants the whole sky, not the three-node slice the raw fixture
    // ships. Assembled from the reader's own roadmap so every star stands for a
    // real concept at the real temperature.
    final CoreView view = _weekView(
      weekIn,
      nodes: _fullSky(base),
      territory: world,
    );

    final Map<String, Widget> screens = <String, Widget>{
      'atlas': _atlasRoom(Atlas(view: view, onList: () {})),
      'you': You(view: view),
    };

    for (final bool dark in [false, true]) {
      for (final MapEntry<String, Widget> screen in screens.entries) {
        await _shoot(
          tester,
          phone: phones.first,
          dark: dark,
          scale: 1.0,
          name: screen.key,
          // The one shared preference the Map and You both read. **No
          // store**, so the camera never reads or writes the real
          // `settings.json` — a test that writes to the app support directory
          // is a test that changes the machine it runs on.
          child: SettingsHost(child: screen.value),
        );
      }
    }

    // **The other lens, driven rather than constructed.** `Lens.stars` is
    // private state reached by tapping the switch, and a camera that
    // constructed it directly would photograph a state the app cannot get to.
    for (final bool dark in [false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'stars',
        child: _atlasRoom(Atlas(view: view, onList: () {})),
        drive: (WidgetTester t) async {
          // The lenses are a choice of two pills (ADR-0207); tap the other.
          await t.tap(find.text('Stars'));
          await t.pump(const Duration(milliseconds: 120));
        },
      );
    }

    // **The callout, driven open.** The panel is the half of this screen that
    // makes it exploration rather than sightseeing, and it is only reachable by
    // hitting a star — so the camera hunts for one exactly as a thumb would.
    for (final bool dark in [false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'callout',
        child: _atlasRoom(Atlas(view: view, onList: () {})),
        drive: (WidgetTester t) async {
          // Below the head (ADR-0207): a tap on its lenses would turn the
          // map to the stars mid-hunt.
          for (double y = 240; y < 620; y += 16) {
            for (double x = 40; x < 380; x += 16) {
              await t.tapAt(Offset(x, y));
              await t.pump(const Duration(milliseconds: 500));
              // Sentence case since ADR-0118: hunting for "STANDS ON" never
              // found it, so the camera tapped on - until it tapped the
              // chosen star again, which opens its sheet.
              if (find.text('Stands on').evaluate().isNotEmpty ||
                  find.text('Opens up').evaluate().isNotEmpty) {
                return;
              }
            }
          }
        },
      );
    }

    // **The map on the narrow phone at 200%.** The canvas is a picture and does
    // not scale, but the title, the switch and the strip over it all do — and
    // the strip is two rows of text that have to keep clearing the navbar.
    await _shoot(
      tester,
      phone: phones.last,
      dark: true,
      scale: 2.0,
      name: 'atlas',
      child: _atlasRoom(Atlas(view: view, onList: () {})),
    );

    // **The list the Atlas opens on** (ADR-0140), in its room (ADR-0207):
    // the head with List chosen, the search, and each district a block.
    for (final (Phone phone, bool dark, double scale)
        in <(Phone, bool, double)>[
          (phones.first, false, 1.0),
          (phones.first, true, 1.0),
          (phones.last, false, 2.0),
        ]) {
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'atlas-list',
        child: _atlasRoom(AtlasList(view: view, onMap: () {})),
      );
    }
    // **Scrolled, with a district open**: the head turns to sharp glass
    // once the list is under it (ADR-0206), and the block shows its rows.
    for (final bool dark in <bool>[false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'atlas-list-scrolled',
        child: _atlasRoom(AtlasList(view: view, onMap: () {})),
        drive: (WidgetTester t) async {
          await t.tap(find.byType(PaperBlock).first);
          await t.pumpAndSettle();
          await t.drag(find.byType(CustomScrollView), const Offset(0, -260));
        },
      );
    }

    // **You, on the small phone at 200%.** Every one of the six design faults
    // found on 31 Aug 2026 was invisible at 100% on a 412pt frame and obvious
    // here, and this screen now carries the most text-dependent layout in the
    // app: a weekday split that has to wrap, and a row that truncates to one
    // line. A promise measured with the last word cut off is worse than one
    // not measured at all.
    await _shoot(
      tester,
      phone: phones.last,
      dark: false,
      scale: 2.0,
      name: 'you',
      // **In a shell**, as the app draws it: a drag that starts on a row
      // must find the scope the row's tap reaches for.
      child: SettingsHost(
        child: Shell(
          destinations: const <Dest>[Dest.you],
          build: (BuildContext context, Dest dest) => You(view: view),
        ),
      ),
      // **Scrolled to its foot**, because at 200% the Desk is a screen and a
      // half below the fold. The mirror this scrolled to left You with
      // ADR-0117; what ends the page now is the reader's own topic.
      drive: (WidgetTester t) async {
        await t.scrollUntilVisible(
          find.text('A topic of your own'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
      },
    );

    // **You as the app draws it** inside the shell, with the bar. It was
    // shot in each of the backgrounds the owner chose between (ADR-0161);
    // since ADR-0205 there is one look, the paper, and since M5 no
    // background to choose.
    {
      for (final bool dark in [false, true]) {
        await _shoot(
          tester,
          phone: phones.first,
          dark: dark,
          scale: 1.0,
          name: 'you-paper',
          child: SettingsHost(
            initial: const Settings(),
            child: Shell(
              destinations: barFor(chosen: true, arriving: false),
              build: (BuildContext context, Dest dest) =>
                  dest == Dest.you ? You(view: view) : const SizedBox.shrink(),
            ),
          ),
          drive: (WidgetTester t) async {
            await t.tap(find.text('You'));
            await t.pump(const Duration(milliseconds: 400));
          },
        );
      }
    }
  });

  testWidgets('notes', (WidgetTester tester) async {
    // **The second-brain half, which nothing could photograph until now.** Four
    // op kinds have been in the schema since v1 and `Session` had no accessor
    // for the projection that folds them, so no surface could show a note at
    // all (ADR-0048).
    //
    // The state worth photographing is the one with an unwritten name in it: a
    // link somebody typed to a note that does not exist is the only writing
    // prompt this app is willing to give, and it is the row most likely to read
    // as an error rather than as an invitation.
    final CoreView view = _weekView(
      weekIn,
      notes: NoteRow.parseAll(_notesJson),
      wanted: parseWanted(_wantedJson),
    );

    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'notes',
            child: SettingsHost(
              child: Padding(
                padding: EdgeInsets.only(top: phone.top + 20),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Desk(view: view),
                ),
              ),
            ),
          );
        }
      }
    }
  });

  testWidgets('things to do', (WidgetTester tester) async {
    // **The list a day is planned from** (ADR-0103), from the real core's
    // answer: an essay due tonight, a lecture line to come back to at 7:05,
    // and one done. The rows most likely to break are the line's - a quoted
    // sentence for a title, two dates and a source in one subline at 200%.
    final CoreView view = CoreView(
      today: TodayView.parse(jsonEncode(weekIn['today'])),
      exams: const <ExamStanding>[],
      nodes: const <MapNode>[],
      roadmap: RoadmapView.parse('{}'),
      ladder: const <LadderRung>[],
      titles: const <String, String>{},
      routine: RoutineView.parse('{}'),
      kept: null,
      checkIn: null,
      outlook: null,
      opCount: 12,
      library: LibraryView.parse('{}'),
      examNames: _examNames,
      examGroups: _examGroups,
      tasks: TasksView.parse(_tasksJson()),
    );

    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'things-to-do',
            child: SettingsHost(
              child: Padding(
                padding: EdgeInsets.only(top: phone.top + 20),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: TasksSheet(
                    view: view,
                    // Wednesday 2 Sep 2026, four in the afternoon, on the
                    // machine's own clock like the instants above.
                    now: DateTime(2026, 9, 2, 16),
                  ),
                ),
              ),
            ),
          );
        }
      }
    }
  });

  testWidgets('note', (WidgetTester tester) async {
    // **The editor, with nothing behind it.** There is no core here, so the
    // note is blank and the panels under the text are absent - which is exactly
    // the state a reader is in the first second after pressing *Write
    // something*, and the one where the layout has the least to hold it up.
    final CoreView view = _weekView(
      weekIn,
      notes: NoteRow.parseAll(_notesJson),
      wanted: parseWanted(_wantedJson),
    );

    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          late BuildContext inner;
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'note',
            child: SettingsHost(
              child: Shell(
                destinations: const <Dest>[Dest.today],
                build: (BuildContext context, Dest _) {
                  inner = context;
                  return const SizedBox.expand();
                },
              ),
            ),
            drive: (WidgetTester tester) async {
              showFormSheet(
                inner,
                title: noteTitle,
                form: (BuildContext _) =>
                    NoteSheet(noteId: 'note-1', view: view),
              );
              await tester.pumpAndSettle();
            },
          );
        }
      }
    }
  });

  testWidgets('trail', (WidgetTester tester) async {
    // **Three concepts deep, driven there rather than built there** (ADR-0088).
    // The trail across the top is the one part of the sheet that has to hold a
    // row of names beside a chevron at 200% on a 360pt phone, and a trail that
    // cannot be read is the clumsiness this replaced, drawn more neatly. Shot
    // through the real shell so the scrim and the panel are the app's own.
    final Map<String, dynamic> trail = _fixture('trail.json');
    ({String? concept, String? workings}) read(String id) {
      final Object? c = (trail['concept'] as Map<String, dynamic>)[id];
      final Object? w = (trail['workings'] as Map<String, dynamic>)[id];
      return (
        concept: c == null ? null : jsonEncode(c),
        workings: w == null ? null : jsonEncode(w),
      );
    }

    final CoreView view = _weekView(weekIn);
    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          late BuildContext inner;
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'trail',
            child: Shell(
              destinations: const <Dest>[Dest.today],
              build: (BuildContext context, Dest _) {
                inner = context;
                return const SizedBox.expand();
              },
            ),
            drive: (WidgetTester tester) async {
              showGrown(
                inner,
                title: view.nameOf('quant/arithmetic/integers'),
                page: (BuildContext _) => ConceptTrail(
                  start: 'quant/arithmetic/integers',
                  view: view,
                  read: read,
                ),
              );
              await tester.pumpAndSettle();
              for (final String name in [
                'Factors and multiples',
                'Prime numbers',
              ]) {
                final Finder row = find.text(name).last;
                await tester.ensureVisible(row);
                await tester.pumpAndSettle();
                await tester.tap(row);
                await tester.pumpAndSettle();
              }
            },
          );
        }
      }
    }
  });

  testWidgets('lesson', (WidgetTester tester) async {
    // **A concept's page as a lesson** (ADR-0097): the daily-life example, the
    // diagram the core laid out, the line to remember it by and a question to
    // try - scrolled to the diagram, which is the part a camera has to see.
    // A flow, a cycle and a table, from the core's own answers.
    final Map<String, dynamic> lesson = _fixture('lesson.json');
    ({String? concept, String? workings}) read(String id) {
      final Object? c = (lesson['concept'] as Map<String, dynamic>)[id];
      return (concept: c == null ? null : jsonEncode(c), workings: null);
    }

    final CoreView view = _weekView(weekIn, titles: _lessonTitles(lesson));
    for (final (String name, String id) in <(String, String)>[
      ('lesson-flow', 'lesson/polity/bill-to-act'),
      ('lesson-cycle', 'lesson/physiology/cardiac-cycle'),
      ('lesson-table', 'lesson/biology/cell-division'),
    ]) {
      for (final Phone phone in phones) {
        for (final bool dark in [false, true]) {
          for (final double scale in <double>[1.0, 2.0]) {
            late BuildContext inner;
            await _shoot(
              tester,
              phone: phone,
              dark: dark,
              scale: scale,
              name: name,
              child: Shell(
                destinations: const <Dest>[Dest.today],
                build: (BuildContext context, Dest _) {
                  inner = context;
                  return const SizedBox.expand();
                },
              ),
              drive: (WidgetTester tester) async {
                showGrown(
                  inner,
                  title: view.nameOf(id),
                  page: (BuildContext _) =>
                      ConceptTrail(start: id, view: view, read: read),
                );
                await tester.pumpAndSettle();
                await tester.ensureVisible(find.byType(DrawingView));
                await tester.pumpAndSettle();
              },
            );
          }
        }
      }
    }
  });

  testWidgets('connector', (WidgetTester tester) async {
    // **On, with its address** (ADR-0089). An address is one unbroken word of
    // a hundred-odd characters, and at 200% on a 360pt phone it has to wrap
    // inside the sheet rather than run off it. In the real sheet, over the real
    // shell, for the same reason as the trail.
    const String address =
        'https://11x-connect.jhajhria2112.workers.dev/mcp/studied/'
        '3c9e0a51f2d84b7766c1e8a03d95f4b2e71c06a8d4f3b95e2a17c8d06e4f9b31';
    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          late BuildContext inner;
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'connector',
            child: Shell(
              destinations: const <Dest>[Dest.today],
              build: (BuildContext context, Dest _) {
                inner = context;
                return const SizedBox.expand();
              },
            ),
            drive: (WidgetTester tester) async {
              showGrown(
                inner,
                title: connectorTitle('studied'),
                body: (BuildContext _) => const ConnectorSheet(
                  connector: 'studied',
                  open: true,
                  address: address,
                ),
              );
              await tester.pumpAndSettle();
            },
          );
        }
      }
    }
  });

  testWidgets('party', (WidgetTester tester) async {
    // **Studying with someone** (ADR-0096): signed out, and signed in with a
    // code shown as the QR the core drew. The QR is the one read back by
    // OpenCV in `crates/link/src/qr.rs`, so the photograph is of a code that
    // scans.
    final Map<String, dynamic> land = _fixture('landscape.json');
    final List<String> rows = <String>[
      for (final Object? r
          in (land['qr'] as Map<String, dynamic>)['rows'] as List<Object?>)
        r! as String,
    ];
    final DateTime now = DateTime(2026, 9, 26, 10, 30);
    final FakeCore core = FakeCore()..grain = 'shape';
    final Directory dir = Directory.systemTemp.createTempSync('party-out-');
    final Party out = (await tester.runAsync(
      () async => Party.load(
        await Secrets.open(dir),
        host: 'https://party.example',
        wire: FakeWire(),
      ),
    ))!;
    final (Party signed, FakeWire _) = (await tester.runAsync(
      () => signedInParty(core, now),
    ))!;
    final Invitation code = Invitation(
      code: '7K2M9QXD',
      shown: '7K2M-9QXD',
      link: 'https://11x-party.jhajhria2112.workers.dev/j/7K2M9QXD',
      kind: 'pair',
      circle: null,
      expires: DateTime(2026, 9, 27, 10, 30),
    );
    for (final (String name, Widget sheet) in <(String, Widget)>[
      ('party', PartySheet(party: out, core: core, now: now)),
      (
        'party-code',
        PartySheet(
          party: signed,
          core: core,
          grain: 'shape',
          now: now,
          invitation: code,
          qr: (String _) => rows,
        ),
      ),
    ]) {
      for (final Phone phone in phones) {
        for (final bool dark in [false, true]) {
          for (final double scale in <double>[1.0, 2.0]) {
            late BuildContext inner;
            await _shoot(
              tester,
              phone: phone,
              dark: dark,
              scale: scale,
              name: name,
              child: Shell(
                destinations: const <Dest>[Dest.today],
                build: (BuildContext context, Dest _) {
                  inner = context;
                  return const SizedBox.expand();
                },
              ),
              drive: (WidgetTester tester) async {
                showGrown(
                  inner,
                  title: partyTitle,
                  body: (BuildContext _) => sheet,
                );
                await tester.pumpAndSettle();
              },
            );
          }
        }
      }
    }
  });

  testWidgets('partner', (WidgetTester tester) async {
    // **Somebody you study with** (ADR-0096): their shape in ink, and their
    // shape with its warmth - drawn by the core from what the fixture's reader
    // shares, under the viewer's own light.
    final Map<String, dynamic> land = _fixture('landscape.json');
    final DateTime now = DateTime(2026, 9, 26, 10, 30);
    for (final String grain in <String>['shape', 'warmth']) {
      final SceneView scene = SceneView.parse(
        jsonEncode(land[grain == 'shape' ? 'partnerShape' : 'partnerWarmth']),
      );
      for (final bool dark in [false, true]) {
        late BuildContext inner;
        await _shoot(
          tester,
          phone: phones.first,
          dark: dark,
          scale: 1.0,
          name: 'partner-$grain',
          child: Shell(
            destinations: const <Dest>[Dest.today],
            build: (BuildContext context, Dest _) {
              inner = context;
              return const SizedBox.expand();
            },
          ),
          drive: (WidgetTester tester) async {
            showGrown(
              inner,
              title: 'Asha',
              body: (BuildContext _) => PartnerSheet(
                partner: 'asha',
                name: 'Asha',
                person: Person.parse(ashaAnswer(seen: '2026-09-26')),
                scene: scene,
                grain: 'shape',
                theirGrain: grain,
                now: now,
                onRelease: () async => null,
              ),
            );
            await tester.pumpAndSettle();
          },
        );
      }
    }
  });

  testWidgets('frosted', (WidgetTester tester) async {
    // **Both drawings, as a choice** (ADR-0206): the owner, 9 Dec 2026,
    // *"Both in customisation options"*. Sharp keeps the whole matrix above;
    // Frosted is a subset - each screen on the 390 phone in both themes, Today
    // at 200% on the narrow one, once under Calm, and once with high contrast,
    // where it must draw as Sharp.
    Widget today({
      RowColour rows = RowColour.pastel,
      Surfaces surfaces = Surfaces.frosted,
    }) => Localizations(
      locale: const Locale('en'),
      delegates: const <LocalizationsDelegate<Object?>>[
        DefaultWidgetsLocalizations.delegate,
      ],
      child: Overlay(
        initialEntries: <OverlayEntry>[
          OverlayEntry(
            builder: (BuildContext _) =>
                _today('student', rows, surfaces: surfaces),
          ),
        ],
      ),
    );
    Future<void> toTiles(WidgetTester t) async {
      await Scrollable.ensureVisible(
        t.element(find.text('Timetable').last),
        alignment: 0.08,
      );
      await t.pumpAndSettle();
    }

    for (final bool dark in <bool>[false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'frosted-today',
        child: today(),
        drive: toTiles,
      );
    }
    await _shoot(
      tester,
      phone: phones.last,
      dark: false,
      scale: 2.0,
      name: 'frosted-today',
      child: today(),
      drive: toTiles,
    );
    await _shoot(
      tester,
      phone: phones.first,
      dark: false,
      scale: 1.0,
      name: 'frosted-today-calm',
      child: today(rows: RowColour.calm),
      drive: toTiles,
    );
    // Path, You, Settings' first page and the review card, Frosted and
    // Pastel, in both themes on the 390 phone.
    final CoreView view = _weekView(weekIn, nodes: _fullSky(_weekView(weekIn)));
    final List<DueCard> queue = DueCard.parseAll(
      jsonEncode(weekIn['dueCards']),
    );
    const Settings frosted = Settings(
      rows: RowColour.pastel,
      surfaces: Surfaces.frosted,
    );
    for (final bool dark in <bool>[false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'frosted-path',
        child: SettingsHost(
          initial: frosted,
          child: PathScreen(
            view: _weekView(
              weekIn,
              nodes: view.nodes,
              territory: _shippedWorld(),
            ),
            onOpenAtlas: () {},
            onReview: () {},
          ),
        ),
      );
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'frosted-you',
        child: SettingsHost(
          initial: frosted,
          child: You(view: view),
        ),
      );
      late BuildContext inner;
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'frosted-settings',
        child: SettingsHost(
          initial: frosted,
          child: Shell(
            destinations: const <Dest>[Dest.today],
            build: (BuildContext context, Dest _) {
              inner = context;
              return const SizedBox.expand();
            },
          ),
        ),
        drive: (WidgetTester t) async {
          ShellScope.of(inner).pushSheet(
            (BuildContext c) => Room(
              title: 'Settings',
              child: SettingsIndex(view: view),
            ),
          );
          await t.pumpAndSettle();
        },
      );
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'frosted-review',
        child: SettingsHost(
          initial: frosted,
          child: Review(
            previewCards: queue,
            previewTitles: parseTitles(jsonEncode(weekIn['titles'])),
            previewNodes: _fullSky(_weekView(weekIn)),
            previewWorld: _shippedWorld(),
          ),
        ),
      );
    }
    await _shoot(
      tester,
      phone: phones.first,
      dark: false,
      scale: 1.0,
      name: 'frosted-today-contrast',
      child: Builder(
        builder: (BuildContext c) => MediaQuery(
          data: MediaQuery.of(c).copyWith(highContrast: true),
          child: today(),
        ),
      ),
      drive: toTiles,
    );
  });

  testWidgets('path', (WidgetTester tester) async {
    // **The full matrix, because Path is laid out rather than listed.** Nodes
    // are placed on a curve and their labels take whatever is left; at 200% on
    // a 360pt phone a two-line title has to fit a box that the swing already
    // narrowed. That is exactly the interaction a single shot at one size
    // cannot see. With the shipped world, so the Atlas's door draws the
    // reader's own map (ADR-0207).
    final CoreView view = _weekView(
      weekIn,
      nodes: _fullSky(_weekView(weekIn)),
      territory: _shippedWorld(),
    );

    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'path',
            child: PathScreen(view: view, onOpenAtlas: () {}),
          );
        }
      }
    }
  });

  testWidgets('path horizon', (WidgetTester tester) async {
    // **The one idea on this screen that lives below the fold.** The line runs
    // solid through what can be walked today and dotted from the first thing
    // that is waiting, and the boundary between them is the most useful thing
    // Path can show — so it has to be photographed, and it is only reachable by
    // scrolling.
    final CoreView view = _weekView(weekIn, nodes: _fullSky(_weekView(weekIn)));
    for (final bool dark in [false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'path-horizon',
        child: PathScreen(view: view, onOpenAtlas: () {}),
        drive: (WidgetTester t) async {
          await t.scrollUntilVisible(
            find.text('Waiting on something · 26'),
            300,
          );
        },
      );
    }
  });

  testWidgets('path with cards due and a goal', (WidgetTester tester) async {
    // **The two parts of the paper Path no other shot reaches** (M5): the
    // review row with its one ink button, which needs cards due and a way to
    // begin, and a goal's card, with its bar, its sentence and the check-in's
    // suggested size as a quiet pill. Words are the core's shape: a goal row
    // as `brain_goals` answers it.
    final CoreView view = _weekView(
      weekIn,
      nodes: _fullSky(_weekView(weekIn)),
      goals: const <GoalRow>[
        GoalRow(
          goal: 'g1',
          title: 'Guitar',
          unit: 'minutes',
          toward: 'skill',
          skill: 'guitar',
          own: false,
          perWeek: 90,
          done: 55,
          said: '55 of 90 minutes this week',
          weeks: <int>[60, 90, 75, 40],
          suggested: 60,
          checkIn: 'Four weeks in, 60 a week fits your weeks better.',
        ),
      ],
    );
    // The top, where the review row stands first.
    for (final bool dark in <bool>[false, true]) {
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'path-due',
        child: PathScreen(view: view, onOpenAtlas: () {}, onReview: () {}),
      );
    }
    // The goal, its label near the top of the window.
    for (final (Phone phone, bool dark, double scale)
        in <(Phone, bool, double)>[
          (phones.first, false, 1.0),
          (phones.first, true, 1.0),
          (phones.last, false, 2.0),
        ]) {
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'path-goal',
        child: PathScreen(view: view, onOpenAtlas: () {}, onReview: () {}),
        drive: (WidgetTester t) async {
          await Scrollable.ensureVisible(
            t.element(find.text('Your goals')),
            alignment: 0.08,
          );
          await t.pump();
        },
      );
    }
  });

  testWidgets('review', (WidgetTester tester) async {
    // The mode, not a destination: shot standalone with the phone's own insets,
    // which is exactly what the shell does with it — a sheet is a
    // `Positioned.fill` beside the peers, not inside the navbar's inset.
    //
    // The queue, the names and the sky are injected rather than asked for. The
    // screen's only other path is `CoreHost`, which boots a real log through
    // `path_provider` and a syllabus through `rootBundle`; a test host has
    // neither. Everything drawn is still a literal core answer — the ten cards,
    // the four intervals under each grade, the temperature of every star.
    final List<DueCard> queue = DueCard.parseAll(
      jsonEncode(weekIn['dueCards']),
    );
    final Map<String, String> titles = parseTitles(
      jsonEncode(weekIn['titles']),
    );
    final List<MapNode> sky = _fullSky(_weekView(weekIn));

    final Territory world = _shippedWorld();
    Widget session(List<DueCard> cards) => Review(
      previewCards: cards,
      previewTitles: titles,
      previewNodes: sky,
      // The shipped graph, so the neighbourhood above each question is the
      // one the map would draw for it.
      previewWorld: world,
    );

    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          // The question, before the reveal: one card and one button.
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'review-question',
            child: session(queue),
          );
          // The answer and the four grades. **This is the shot that matters at
          // 200%**, where four columns of a word and an interval stop fitting
          // and the row becomes 2×2 — the one threshold in the app that
          // measures the word rather than the column.
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'review-answer',
            child: session(queue),
            drive: (WidgetTester t) => t.tap(find.text('Show answer')),
          );
        }
      }
    }

    for (final bool dark in [false, true]) {
      // The end of a session, driven for real: reveal, grade, and the pen
      // ticks the drawn deck. A one-card queue so it takes one grade rather
      // than ten.
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'review-done',
        child: session(queue.take(1).toList()),
        drive: (WidgetTester t) async {
          await t.tap(find.text('Show answer'));
          await t.pumpAndSettle();
          await t.tap(find.text('Good'));
        },
      );
      // Nothing due. A different sentence and no deck — there is nothing to
      // tick in an empty queue, and this is the one screen that says closing
      // the app is the right move.
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'review-empty',
        child: session(const []),
      );
    }
  });

  testWidgets('the look room', (WidgetTester tester) async {
    // Dusk went with ADR-0205 (one look, light and dark): the map and the
    // lesson it shot are shot in dark with everything else. What stays is
    // the Look room's picker at 200% on the narrow phone, in dark.
    final Territory world = _shippedWorld();
    final CoreView base = _weekView(weekIn, territory: world);
    final CoreView view = _weekView(
      weekIn,
      nodes: _fullSky(base),
      territory: world,
    );
    // **The picker, at 200% on the narrow phone**: three words that no longer
    // fit one row, so they go two to a row - scrolled to, because at this
    // size it is well below the fold.
    await _shoot(
      tester,
      phone: phones.last,
      dark: true,
      scale: 2.0,
      name: 'theme',
      palette: Palette.dark,
      // In Settings, *Look and voice*, where the picker has lived since
      // ADR-0139 - not on You, where this shot still looked for it.
      child: SettingsHost(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 48, 20, 40),
          child: SettingsGroupBody(group: SettingsGroup.look, view: view),
        ),
      ),
      drive: (WidgetTester t) async {
        await t.scrollUntilVisible(find.text('Automatic'), 300);
        await t.ensureVisible(find.text('Automatic'));
        await t.drag(find.byType(Scrollable).first, const Offset(0, 160));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('settings in five rooms', (WidgetTester tester) async {
    // **Settings as the owner-approved drawing has it** (M6): the index of
    // five rooms, and each room from its top, as a reader in their first
    // week sees them - the fixture's routine, nothing linked, no hosts. Each
    // is pushed through a real shell, so the room's frame - the back arrow,
    // the title that may take two lines - is in the picture.
    final Territory world = _shippedWorld();
    final CoreView view = _weekView(weekIn, territory: world);
    for (final (String name, SettingsGroup? group)
        in <(String, SettingsGroup?)>[
          ('settings', null),
          ('settings-days', SettingsGroup.days),
          ('settings-assistant', SettingsGroup.assistant),
          ('settings-privacy', SettingsGroup.privacy),
          ('settings-connections', SettingsGroup.connections),
          ('settings-look', SettingsGroup.look),
        ]) {
      for (final (Phone phone, bool dark, double scale)
          in <(Phone, bool, double)>[
            (phones.first, false, 1.0),
            (phones.first, true, 1.0),
            (phones.last, false, 2.0),
          ]) {
        late BuildContext inner;
        await _shoot(
          tester,
          phone: phone,
          dark: dark,
          scale: scale,
          name: name,
          child: SettingsHost(
            child: Shell(
              destinations: const <Dest>[Dest.today],
              build: (BuildContext context, Dest _) {
                inner = context;
                return const SizedBox.expand();
              },
            ),
          ),
          drive: (WidgetTester t) async {
            ShellScope.of(inner).pushSheet(
              (BuildContext c) => Room(
                title: group?.heading ?? 'Settings',
                child: group == null
                    ? SettingsIndex(view: view)
                    : SettingsGroupBody(group: group, view: view),
              ),
            );
            await t.pumpAndSettle();
          },
        );
      }
    }
    // **Sleep times** (ADR-0156): the sheet the ready card promised, opened
    // on a reader who said 23:30 to 7:00 on day one.
    final StartView start = StartView.parse(
      '{"started":true,"sleep":"fixed","bed":1410,"wake":420,'
      '"hours_from":"said"}',
    );
    for (final (Phone phone, bool dark, double scale)
        in <(Phone, bool, double)>[
          (phones.first, false, 1.0),
          (phones.first, true, 1.0),
          (phones.last, false, 2.0),
        ]) {
      late BuildContext inner;
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'sleep-times',
        child: Shell(
          destinations: const <Dest>[Dest.today],
          build: (BuildContext context, Dest _) {
            inner = context;
            return const SizedBox.expand();
          },
        ),
        drive: (WidgetTester t) async {
          showSleepTimes(inner, start);
          await t.pumpAndSettle();
        },
      );
    }
    // **Curious** (M6): a room since then, opened from the Atlas, with
    // nothing yet read - every row without a temperature.
    for (final (Phone phone, bool dark, double scale)
        in <(Phone, bool, double)>[
          (phones.first, false, 1.0),
          (phones.first, true, 1.0),
          (phones.last, false, 2.0),
        ]) {
      late BuildContext inner;
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'curious',
        child: Shell(
          destinations: const <Dest>[Dest.today],
          build: (BuildContext context, Dest _) {
            inner = context;
            return const SizedBox.expand();
          },
        ),
        drive: (WidgetTester t) async {
          ShellScope.of(
            inner,
          ).pushSheet((BuildContext _) => CuriousDest.room(view));
          await t.pumpAndSettle();
        },
      );
    }
  });

  testWidgets('panes', (WidgetTester tester) async {
    // **Two panes** (ADR-0101): a tablet on its side with a lesson open beside
    // Today, and a fold with the Atlas on the near side of the seam and a
    // concept on the far one. The phone frames never had a rail or a pane in
    // them, so the whole wide layout was unphotographed until now.
    final Map<String, dynamic> lesson = _fixture('lesson.json');
    ({String? concept, String? workings}) read(String id) {
      final Object? c = (lesson['concept'] as Map<String, dynamic>)[id];
      return (concept: c == null ? null : jsonEncode(c), workings: null);
    }

    final CoreView view = _weekView(
      weekIn,
      territory: _shippedWorld(),
      titles: _lessonTitles(lesson),
    );
    const Phone tablet = Phone('tablet', Size(1194, 834), top: 24, bottom: 16);
    const Phone fold = Phone('fold', Size(717, 840), top: 24, bottom: 16);
    const Rect hinge = Rect.fromLTRB(350, 0, 367, 840);
    for (final (Phone device, Rect? seam) in <(Phone, Rect?)>[
      (tablet, null),
      (fold, hinge),
    ]) {
      for (final bool dark in <bool>[false, true]) {
        late BuildContext inner;
        await _shoot(
          tester,
          phone: device,
          dark: dark,
          scale: 1.0,
          seam: seam,
          name: 'panes',
          child: SettingsHost(
            child: Shell(
              destinations: barFor(chosen: true, arriving: false),
              build: (BuildContext context, Dest dest) {
                inner = context;
                return YourDay(
                  view: view,
                  clock: () => DateTime(2026, 9, 2, 10),
                );
              },
            ),
          ),
          drive: (WidgetTester tester) async {
            showGrown(
              inner,
              title: view.nameOf('lesson/polity/bill-to-act'),
              page: (BuildContext _) => ConceptTrail(
                start: 'lesson/polity/bill-to-act',
                view: view,
                read: read,
              ),
            );
            await tester.pumpAndSettle();
          },
        );
      }
    }
  });

  testWidgets('sheet templates', (WidgetTester tester) async {
    // **The three templates** (ADR-0198), each grown out of a row on the
    // new Today, so the page shows round the sheet as a reader sees it: a
    // list (money, and Needs you with an entry of every kind), a form (a
    // goal, Save faint until it has a name) and a picker (what's in the
    // way - its choices are fixed words; the come-back picker's are the
    // clock's, and would move with the hour). Then money as the pane two
    // panes wide (I-76).
    final CoreView view = dayView(
      _canWaitDay(),
      ready: Offer.parseAll(_offersJson),
      life: LifeView.parse(
        '{"ask":[{"task":"t-essay","title":"Essay draft","laters":3}]}',
      ),
      resurfaced: const Resurfaced(
        kind: 'note',
        id: 'n1',
        title: 'Lab partners',
        concept: '',
        why: 'Your physics lab is tomorrow',
      ),
    );
    Widget day() => SettingsHost(
      child: Shell(
        destinations: barFor(chosen: true, arriving: false),
        onAsk: (BuildContext _, {bool rise = false}) {},
        paper: const <Dest>{Dest.today},
        build: (BuildContext context, Dest dest) => dest == Dest.today
            ? YourDay(view: dayView(dayAnswer()), clock: () => dayNow)
            : const SizedBox.shrink(),
      ),
    );
    Future<void> Function(WidgetTester) grow(
      void Function(BuildContext row) open,
    ) => (WidgetTester t) async {
      open(t.element(find.text('Maths').first));
      await t.pump(const Duration(milliseconds: 1200));
    };
    final Map<String, Future<void> Function(WidgetTester)> sheets =
        <String, Future<void> Function(WidgetTester)>{
          'sheet-list': grow(
            (BuildContext row) => showGrown(
              row,
              title: 'Money',
              body: (BuildContext _) =>
                  MoneySheet(spending: Spending.parse(_moneyJson)),
            ),
          ),
          'sheet-needs-you': grow(
            (BuildContext row) => showGrown(
              row,
              title: 'Needs you',
              body: (BuildContext _) => NeedsYouSheet(view: view),
            ),
          ),
          'sheet-form': grow(
            (BuildContext row) => showFormSheet(
              row,
              title: 'Set a goal',
              form: (BuildContext _) => const GoalForm(),
            ),
          ),
          'sheet-picker': grow(
            (BuildContext row) => showWhatsInTheWay(
              row,
              const AskLine(task: 't-essay', title: 'Essay draft', laters: 3),
            ),
          ),
        };
    for (final MapEntry<String, Future<void> Function(WidgetTester)> sheet
        in sheets.entries) {
      for (final Phone phone in phones) {
        for (final bool dark in <bool>[false, true]) {
          for (final double scale in scales) {
            await _shoot(
              tester,
              phone: phone,
              dark: dark,
              scale: scale,
              name: sheet.key,
              child: day(),
              drive: sheet.value,
            );
          }
        }
      }
    }

    const Phone tablet = Phone('tablet', Size(1194, 834), top: 24, bottom: 16);
    const Phone fold = Phone('fold', Size(717, 840), top: 24, bottom: 16);
    const Rect hinge = Rect.fromLTRB(350, 0, 367, 840);
    for (final (Phone device, Rect? seam) in <(Phone, Rect?)>[
      (tablet, null),
      (fold, hinge),
    ]) {
      for (final bool dark in <bool>[false, true]) {
        await _shoot(
          tester,
          phone: device,
          dark: dark,
          scale: 1.0,
          seam: seam,
          name: 'sheet-pane',
          child: day(),
          drive: sheets['sheet-list'],
        );
      }
    }
  });

  testWidgets('reviews and looking back', (WidgetTester tester) async {
    // **The capture reviews in the paper sheet** (M4, ADR-0205): a PDF with
    // a fee and a last date in it, a message shared in with replies, a link
    // kept from a share, the three months' first page, and a found date's
    // two choices - each grown out of a row on Today, as a reader sees it.
    final Facts fee = Facts.parse(_feeFactsJson);
    Widget day() => SettingsHost(
      child: Shell(
        destinations: barFor(chosen: true, arriving: false),
        onAsk: (BuildContext _, {bool rise = false}) {},
        paper: const <Dest>{Dest.today},
        build: (BuildContext context, Dest dest) => dest == Dest.today
            ? YourDay(view: dayView(dayAnswer()), clock: () => dayNow)
            : const SizedBox.shrink(),
      ),
    );
    Future<void> Function(WidgetTester) grow(String title, Widget body) =>
        (WidgetTester t) async {
          showGrown(
            t.element(find.text('Maths').first),
            title: title,
            body: (BuildContext _) => body,
          );
          await t.pump(const Duration(milliseconds: 1200));
        };
    final Map<String, Future<void> Function(WidgetTester)> sheets =
        <String, Future<void> Function(WidgetTester)>{
          'review-document': grow(
            'A PDF',
            DocumentSheet(
              uri: 'content://hostel',
              reading: const DocumentReading(
                name: 'Hostel notice.pdf',
                pages: 2,
                pictures: false,
                read: 2,
                note:
                    '> Hostel fee for the spring term is Rs. 12,500, payable '
                    'by 30 Nov through the form linked below.\n\n> Late '
                    'payment carries a fine of Rs. 500 a week.',
                words: 236,
                cut: false,
              ),
              facts: fee,
            ),
          ),
          'review-shared': grow(
            'Keep what you shared?',
            const CaughtSheet(
              text:
                  'Can you send me the lab report by Friday? Need it before '
                  'the viva.',
              shared: true,
              replies: ReplyChoices(
                kind: 'request',
                choices: <String>['On it.', "I'll have it done by Friday."],
                toDo: true,
                when: 'Friday',
                task: 'Send the lab report',
              ),
            ),
          ),
          'review-kept': grow(
            keptTitle(KeptAs.saved),
            const KeptSheet(
              capture: 'c-compound',
              title: 'Compound interest, explained with one table',
              as: KeptAs.saved,
              filed: 2,
            ),
          ),
          'review-quarterly': grow(
            'Your next three months',
            const QuarterlySheet(),
          ),
          'review-date': grow(
            fee.dates.single.title,
            DateChoicesSheet(date: fee.dates.single),
          ),
          // The evening look-back and the week (ADR-0138, ADR-0131), and the
          // month's letter (ADR-0170), in the core's own sentences.
          'look-back': grow(
            'Good evening',
            LookBackSheet(view: WardView.parse(_eveningJson)),
          ),
          'look-back-week': grow(
            WeekSheet.title,
            WeekSheet(
              view: WeekView.parse(_weekJson),
              goals: const <GoalRow>[],
              spending: Spending.none,
            ),
          ),
          // Study mode's consent (ADR-0128), in our words before Android's.
          'study-mode-consent': grow('Study mode', const FocusConsent()),
          // The Timetable (ADR-0145, ADR-0146): the gym week, two courses,
          // one of them at risk and drawn with an ink edge, not a colour.
          'timetable': grow(
            'Timetable',
            LifeSheet(life: LifeView.parse(_lifeJson)),
          ),
          // A skill's own sheet (ADR-0153): its heat and its calendar in
          // ink at four depths, what it earned, its journal.
          'skill': grow(
            'Guitar',
            SkillSheet(
              skill: 'guitar',
              practice: PracticeView.parse(_skillJson),
            ),
          ),
          'letter': grow(
            'Your letter',
            LetterSheet(
              last: Letter.parse(_letterJson('October', soFar: false)),
              soFar: Letter.parse(_letterJson('November', soFar: true)),
            ),
          ),
        };
    for (final MapEntry<String, Future<void> Function(WidgetTester)> sheet
        in sheets.entries) {
      for (final (Phone phone, bool dark, double scale)
          in <(Phone, bool, double)>[
            (phones.first, false, 1.0),
            (phones.first, true, 1.0),
            (phones.last, false, 2.0),
          ]) {
        await _shoot(
          tester,
          phone: phone,
          dark: dark,
          scale: scale,
          name: sheet.key,
          child: day(),
          drive: sheet.value,
        );
      }
    }
  });

  testWidgets('following, adapting and observing', (WidgetTester tester) async {
    // **The states ADR-0055 to 0057 added, which nothing photographed.** Each is
    // reached the way a reader reaches it — the ask by pressing Start, the run
    // pause by grading, You's receipt by scrolling — never constructed in the
    // state it would be in afterwards.
    final Territory world = _shippedWorld();
    final CoreView base = _weekView(weekIn, territory: world);
    final CoreView two = _twoPaths(base, world, weekIn);

    // **+ Ask** (ADR-0191): the sheet grown out of the key - at rest with
    // its example and the ways in; a reading as the words pause; the thread
    // after Go; questions about the day; a place the words name. The
    // answers are literal core answers, as in `chat_test.dart`.
    for (final (Phone phone, bool dark, double scale)
        in <(Phone, bool, double)>[
          (phones.first, false, 1.0),
          (phones.first, true, 1.0),
          (phones.last, true, 2.0),
        ]) {
      Future<void> openAsk(WidgetTester t) async {
        await t.tap(find.bySemanticsLabel('Ask, or add anything'));
        await t.pump(const Duration(milliseconds: 1200));
      }

      Future<void> goWith(WidgetTester t, List<String> said) async {
        await openAsk(t);
        for (final String words in said) {
          await t.enterText(find.byType(EditableText), words);
          await t.testTextInput.receiveAction(TextInputAction.go);
          await t.pump(const Duration(milliseconds: 400));
        }
      }

      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'plus',
        child: _plusShell(base),
        drive: openAsk,
      );
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'plus-reading',
        child: _plusShell(base),
        drive: (WidgetTester t) async {
          await openAsk(t);
          await t.enterText(
            find.byType(EditableText),
            'Remind me to call Asha at 6',
          );
          await t.pump(const Duration(milliseconds: 200));
          await t.pump(const Duration(milliseconds: 400));
        },
      );
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'plus-asked',
        child: _plusShell(base),
        drive: (WidgetTester t) => goWith(t, <String>[
          'Explain ratios',
          'What did I keep about interviews?',
        ]),
      );
      // **About the day** (ADR-0163), answered in the core's sentence.
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'plus-day',
        child: _plusShell(base),
        drive: (WidgetTester t) =>
            goWith(t, <String>['Can I miss Physics?', "What's next?"]),
      );
      // **Go to** (ADR-0155): a place the words name, under the reading.
      await _shoot(
        tester,
        phone: phone,
        dark: dark,
        scale: scale,
        name: 'plus-go-to',
        child: _plusShell(
          base,
          doors: RootDoors(atlas: (_) {}, review: (_) {}),
        ),
        drive: (WidgetTester t) async {
          await openAsk(t);
          await t.enterText(find.byType(EditableText), 'week');
          await t.pump(const Duration(milliseconds: 400));
        },
      );
    }

    for (final bool dark in [false, true]) {
      // Path for somebody on two paths: a track each, chips, a tag per step.
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'path-two',
        child: PathScreen(view: two, onOpenAtlas: () {}),
      );
      // The pause at the end of a run of three, reached by grading three.
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'review-run',
        child: Review(
          previewCards: DueCard.parseAll(jsonEncode(weekIn['dueCards'])),
          previewTitles: parseTitles(jsonEncode(weekIn['titles'])),
          previewNodes: _fullSky(base),
          previewWorld: world,
          run: 3,
        ),
        drive: (WidgetTester t) async {
          for (int i = 0; i < 3; i++) {
            await t.tap(find.text('Show answer'));
            await t.pumpAndSettle();
            await t.tap(find.text('Good'));
            await t.pumpAndSettle();
          }
        },
      );
      // You, scrolled to the switches and the receipt beside them.
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'you-learning',
        // **What it noticed lives in Settings, Privacy**, beside the switch
        // that stops it (ADR-0057; the room since M6).
        child: SettingsHost(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 48, 20, 40),
            child: SettingsGroupBody(
              group: SettingsGroup.privacy,
              view: _weekView(
                weekIn,
                territory: world,
                usage: const UsageView(
                  observing: true,
                  adapting: true,
                  // In the core's own wording (`Session::noticed`), stood in
                  // because the fixture log was written before observing
                  // existed.
                  noticed: <String>[
                    'You usually put a review down after about 14 cards, so '
                        'reviews are offered in runs that size.',
                    'You pause about 9 seconds before checking Factors and '
                        'multiples, longer than on anything else.',
                  ],
                  sitting: 14,
                ),
              ),
            ),
          ),
        ),
        drive: (WidgetTester t) async {
          await t.scrollUntilVisible(find.text('Notice how I study'), 300);
          await t.pumpAndSettle();
          Scrollable.ensureVisible(
            t.element(find.text('How you study')),
            alignment: 0.05,
          );
          await t.pumpAndSettle();
        },
      );
      // The roadmap sheet: sigils lit where the reader already holds concepts,
      // a ring on the one followed, overlaps as readouts.
      await _shoot(
        tester,
        phone: phones.first,
        dark: dark,
        scale: 1.0,
        name: 'roadmaps',
        child: SettingsHost(
          child: Padding(
            padding: EdgeInsets.only(top: phones.first.top + 20),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: RoadmapsSheet(
                view: _weekView(
                  weekIn,
                  territory: world,
                  nodes: _fullSky(base),
                ),
              ),
            ),
          ),
        ),
      );
    }
  });
}

/// The week-in reader, following GRE Quant as well as GMAT Focus.
///
/// **Stood in on this side, and said so**: the fixture log follows one path. The
/// steps are the core's own roadmap for it; which path wants each step is
/// membership in each syllabus as the shipped content authors it; each path's
/// standing is counted over the same steps at the core's temperatures. What the
/// camera checks here is the layout of a second path, not the numbers.
CoreView _twoPaths(
  CoreView base,
  Territory world,
  Map<String, dynamic> weekIn,
) {
  final Set<String> gmat = (world.syllabi['gmat'] ?? const <String>[]).toSet();
  final Set<String> gre = (world.syllabi['gre'] ?? const <String>[]).toSet();
  List<RoadmapEntry> tag(List<RoadmapEntry> steps) => <RoadmapEntry>[
    for (final RoadmapEntry e in steps)
      RoadmapEntry(
        concept: e.concept,
        heat: e.heat,
        unlocks: e.unlocks,
        blockedBy: e.blockedBy,
        weight: e.weight,
        paths: <String>[
          if (gmat.contains(e.concept)) 'gmat',
          if (gre.contains(e.concept)) 'gre',
        ],
      ),
  ];
  final RoadmapView r = base.roadmap;
  final List<RoadmapEntry> all = <RoadmapEntry>[
    ...r.slipping,
    ...r.ready,
    ...r.blocked,
  ];
  PathStanding standing(String exam, Set<String> syllabus, int? goalDays) {
    final Iterable<RoadmapEntry> mine = all.where(
      (RoadmapEntry e) => syllabus.contains(e.concept),
    );
    return PathStanding(
      exam: exam,
      total: syllabus.length,
      lit: mine.where((RoadmapEntry e) => e.heat != Heat.unlit).length,
      held: mine.where((RoadmapEntry e) => e.heat == Heat.mastered).length,
      due: 0,
      daysIdle: null,
      goal: goalDays == null
          ? null
          : DateTime(2026, 9, 10).add(Duration(days: goalDays)),
    );
  }

  final Map<String, dynamic> today = <String, dynamic>{
    ...(weekIn['today'] as Map<String, dynamic>),
    'exams': <String>['gmat', 'gre'],
    'mix': <String, String>{
      'lead': 'gre',
      'said':
          'Mostly GRE Quant today: its exam is 38 days out, and GMAT Focus '
          'has no date.',
    },
    'sitting': 14,
  };
  return CoreView(
    today: TodayView.parse(jsonEncode(today)),
    scene: SceneView.parse(jsonEncode(weekIn['scene'])),
    exams: base.exams,
    nodes: _fullSky(base),
    roadmap: RoadmapView(
      slipping: tag(r.slipping),
      ready: tag(r.ready),
      blocked: tag(r.blocked),
      mastery: r.mastery,
      total: gmat.union(gre).length,
      exams: const <String>['gmat', 'gre'],
      paths: <PathStanding>[
        standing('gmat', gmat, null),
        standing('gre', gre, 38),
      ],
    ),
    ladder: base.ladder,
    titles: base.titles,
    routine: base.routine,
    kept: base.kept,
    checkIn: null,
    outlook: null,
    opCount: base.opCount,
    library: base.library,
    examNames: _examNames,
    examGroups: _examGroups,
    territory: world,
  );
}

/// What the shipped bundles call each exam, and the shelf each sits on.
///
/// **Off disk, like everything else the picker draws.** Until 28 Sep 2026
/// these were two literal maps covering 29 of the roadmaps, written when the
/// content held about that many. The UPSC shelf arrived with six roadmaps the
/// maps had never heard of, and the camera filed them under *More* at the
/// bottom of a picker where the app files them second - a picture of a screen
/// nobody sees, taken by the one test whose job is to see it.
Map<String, String> get _examNames => _content.names;
Map<String, String> get _examGroups => _content.groups;

/// The world the Atlas draws, from the bundles the app actually ships.
///
/// Read off disk rather than from a fixture, because the camera's job on this
/// screen is to show the map a reader gets — a fixture world would be a picture
/// of a syllabus nobody has.
Territory _shippedWorld() => _content.world;

/// Every roadmap the app ships, as the picker's own rows, none of them chosen.
///
/// **Off disk for the same reason the world is.** This was read from
/// `day-one.json` until 12 Sep 2026, and the fixture had been written when the
/// content held 29 roadmaps. The app ships 51. So the one screen every reader
/// sees first was photographed with twenty-two of its rows missing, and no test
/// could see it: the fixture is valid, the screen is correct, and the camera was
/// simply pointed at a syllabus nobody has. Nothing here can drift again, because
/// there is no second copy to drift from.
List<ExamStanding> _shippedStandings() => _content.standings;

/// Concept id to title, from the same files the core builds its lexicon from.
///
/// The fixture's `titles` covers the quant syllabus and nothing else, so a map
/// of the whole content drew two thirds of its labels as raw ids. On a device
/// the core answers every one of them; here the bundle is the same source.
Map<String, String> _shippedTitles() => _content.titles;

/// The lesson fixture's own names, from its bundle: its ids are made up for
/// the fixture, so the shipped content does not name them, and a grown
/// sheet's title is the concept's name.
Map<String, String> _lessonTitles(Map<String, dynamic> lesson) =>
    <String, String>{
      for (final Object? c
          in (lesson['bundle'] as Map<String, dynamic>)['concepts']
              as List<Object?>)
        (c as Map<String, dynamic>)['id'] as String: c['title'] as String,
    };

/// `../content`, read once for the whole run: the picker asks for a name per
/// row, and reading twenty bundles per row is minutes of camera for nothing.
final ({
  Territory world,
  Map<String, String> titles,
  Map<String, String> blurbs,
  Map<String, String> names,
  Map<String, String> groups,
  List<ExamStanding> standings,
})
_content = _shipped();

({
  Territory world,
  Map<String, String> titles,
  Map<String, String> blurbs,
  Map<String, String> names,
  Map<String, String> groups,
  List<ExamStanding> standings,
})
_shipped() {
  final List<Object?> concepts = <Object?>[];
  final List<Object?> edges = <Object?>[];
  final List<Object?> exams = <Object?>[];
  // `../content`, not `content/` — see ADR-0082. The camera photographs a
  // reader who has followed paths, not a first launch with no network: a
  // screenshot of the seed alone would be a picture of the emptiest state
  // this app has, which is the one state the goldens least need to pin.
  for (final FileSystemEntity file
      in Directory('../content').listSync()..sort(
        (FileSystemEntity a, FileSystemEntity b) => a.path.compareTo(b.path),
      )) {
    if (file is! File || !file.path.endsWith('.json')) continue;
    final Object? parsed = jsonDecode(file.readAsStringSync());
    if (parsed is! Map<String, dynamic>) continue;
    concepts.addAll((parsed['concepts'] as List?) ?? const <Object?>[]);
    edges.addAll((parsed['edges'] as List?) ?? const <Object?>[]);
    exams.addAll((parsed['exams'] as List?) ?? const <Object?>[]);
  }
  return (
    world: Territory.from(concepts: concepts, edges: edges, exams: exams),
    // Nothing is chosen and nothing is shared, which is what day one is.
    standings: <ExamStanding>[
      for (final Object? e in exams)
        if (e is Map<String, dynamic> && e['id'] is String)
          ExamStanding(
            id: e['id'] as String,
            concepts: ((e['concepts'] as List?) ?? const <Object?>[]).length,
            chosen: false,
            shares: 0,
          ),
    ],
    blurbs: <String, String>{
      for (final Object? e in exams)
        if (e is Map<String, dynamic> &&
            e['id'] is String &&
            e['blurb'] is String)
          e['id'] as String: e['blurb'] as String,
    },
    names: <String, String>{
      for (final Object? e in exams)
        if (e is Map<String, dynamic> &&
            e['id'] is String &&
            e['name'] is String)
          e['id'] as String: e['name'] as String,
    },
    groups: <String, String>{
      for (final Object? e in exams)
        if (e is Map<String, dynamic> &&
            e['id'] is String &&
            e['group'] is String)
          e['id'] as String: e['group'] as String,
    },
    titles: <String, String>{
      for (final Object? c in concepts)
        if (c is Map<String, dynamic> &&
            c['id'] is String &&
            c['title'] is String)
          c['id'] as String: c['title'] as String,
    },
  );
}

/// A week-in reader, as a [CoreView], with the sky swappable for a fuller one.
/// Two notes and one unwritten name, exactly as `brain_notes` and
/// `brain_wanted_notes` answer them.
///
/// **Literal, off the real core.** Printed by
/// `cargo run -p brain-wire --example a_note`. A camera photographing invented
/// JSON is a camera photographing a screen the app cannot reach.
const String _notesJson =
    '[{"note":"note-1","title":"Bayes","opening":"Bayes","words":12,'
    '"blocks":5,"links":[],"backlinks":["note-2"]},'
    '{"note":"note-2","title":"Medical testing","opening":"Base rates matter '
    'here more than the test does. See Bayes and Base rate.","words":14,'
    '"blocks":1,"links":["Base rate","Bayes"],"backlinks":[]}]';

const String _wantedJson = '["Base rate"]';

CoreView _weekView(
  Map<String, dynamic> weekIn, {
  List<MapNode>? nodes,
  Territory territory = Territory.empty,
  List<NoteRow> notes = const <NoteRow>[],
  List<String> wanted = const <String>[],
  UsageView usage = UsageView.none,
  List<GoalRow> goals = const <GoalRow>[],
  Map<String, String> titles = const <String, String>{},
}) => CoreView(
  usage: usage,
  goals: goals,
  today: TodayView.parse(jsonEncode(weekIn['today'])),
  exams: ExamStanding.parseAll(jsonEncode(weekIn['exams'])),
  nodes: nodes ?? MapNode.parseAll(jsonEncode(weekIn['mapNodes'])),
  roadmap: RoadmapView.parse(jsonEncode(weekIn['roadmap'])),
  ladder: LadderRung.parseAll(jsonEncode(weekIn['ladder'])),
  titles: <String, String>{
    ..._shippedTitles(),
    ...parseTitles(jsonEncode(weekIn['titles'])),
    ...titles,
  },
  // **A promise with four weeks behind it**, one weekday of which has
  // never once been managed. This is what the You camera shoots, and it is
  // the state worth photographing: the only place in the app that measures
  // the reader, and the only place where wording it wrong turns a mirror
  // into a scold. The unpromised state is shot by `today` above.
  routine: RoutineView.parse(
    '{"days":["mon","wed"],"hour":19,"minutes":20,"set":true}',
  ),
  kept: KeptView.parse(
    '{"asked":8,"kept":4,"never":["wed"],'
    '"by_day":[{"day":"mon","asked":4,"kept":4},'
    '{"day":"wed","asked":4,"kept":0}]}',
  ),
  checkIn: null,
  outlook: null,
  opCount: 12,
  library: LibraryView.parse('{}'),
  examNames: _examNames,
  examGroups: _examGroups,
  territory: territory,
  notes: notes,
  wanted: wanted,
);

/// Every concept in scope as a star, at the temperature the core reports for it,
/// so the Map preview shows the true early-game shape — a field of unlit stars
/// with a few lit ones warm — rather than the three the raw fixture carries.
///
/// Only `recall` is stood in: the roadmap does not carry it, and it barely moves
/// an unlit star's radius. Everything that decides a star's *place* and *colour*
/// is still the real concept id and the real temperature.
List<MapNode> _fullSky(CoreView base) {
  final List<MapNode> nodes = [...base.nodes];
  final Set<String> have = nodes.map((MapNode n) => n.id).toSet();
  double recallFor(Heat h) => switch (h) {
    Heat.mastered => 0.98,
    Heat.encoded => 0.9,
    Heat.seen => 0.5,
    Heat.cooling => 0.4,
    Heat.unlit => 0.1,
  };
  for (final RoadmapEntry e in [
    ...base.roadmap.slipping,
    ...base.roadmap.ready,
    ...base.roadmap.blocked,
  ]) {
    if (have.add(e.concept)) {
      nodes.add(
        MapNode(id: e.concept, heat: e.heat, recall: recallFor(e.heat)),
      );
    }
  }
  return nodes;
}

/// Today in [setup] with [rows], for the camera's setups and tiles.
Widget _today(
  String setup,
  RowColour rows, {
  Surfaces surfaces = Surfaces.sharp,
}) => SettingsHost(
  initial: Settings(rows: rows, surfaces: surfaces),
  child: Shell(
    destinations: barFor(chosen: true, arriving: false),
    onAsk: (BuildContext _, {bool rise = false}) {},
    paper: const <Dest>{Dest.today},
    build: (BuildContext context, Dest dest) => dest == Dest.today
        ? YourDay(
            view: dayView(
              dayAnswer(getBackTo: getBackAnswer(), sections: setupDay(setup)),
            ),
            clock: () => dayNow,
          )
        : const SizedBox.shrink(),
  ),
);

Future<void> _shoot(
  WidgetTester tester, {
  required Phone phone,
  required bool dark,
  required double scale,
  required String name,
  required Widget child,
  Future<void> Function(WidgetTester)? drive,
  Palette? palette,
  Rect? seam,
}) async {
  // Light or dark by the flag; Dusk only when a shot asks for it by name
  // (ADR-0098), because `Automatic` never lands on it.
  final Palette paint = palette ?? (dark ? Palette.dark : Palette.light);
  await tester.binding.setSurfaceSize(phone.size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MediaQuery(
      // The frame is the shell's own: the size, the insets and the text scale a
      // real reader has. Chrome clamps the scale exactly as it does in the app,
      // so 200% here is 200% there.
      data: MediaQueryData(
        size: phone.size,
        devicePixelRatio: 1,
        textScaler: TextScaler.linear(scale),
        padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
        viewPadding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
        platformBrightness: dark ? Brightness.dark : Brightness.light,
        // A fold's hinge, for the one frame that has one (ADR-0101).
        displayFeatures: <DisplayFeature>[
          if (seam != null)
            DisplayFeature(
              bounds: seam,
              type: DisplayFeatureType.hinge,
              state: DisplayFeatureState.postureFlat,
            ),
        ],
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: paint,
          // **A fresh subtree per shot.** `pumpWidget` reuses the element tree
          // when the widget types match, so a stateful screen carries its state
          // from one photograph into the next: the answer revealed for the 85%
          // shot was still revealed in the 100% one, and the shot after that
          // could not find the button it had already pressed. A camera
          // photographs a screen as a reader first meets it.
          // The new look's paper (ADR-0191), as the app picks it: light on
          // light, dark on dusk and dark.
          child: PaperScope(
            paper: identical(paint, Palette.light) ? Paper.light : Paper.dark,
            child: KeyedSubtree(key: UniqueKey(), child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  // A screen with a loop in it has to be *driven* to its later states rather
  // than constructed in them: a revealed answer is the result of a tap, and
  // constructing one directly would photograph a state the app cannot reach.
  if (drive != null) {
    await drive(tester);
    await tester.pumpAndSettle();
  }

  final String tint = dark ? 'dark' : 'light';
  final String pct = (scale * 100).round().toString();
  await expectLater(
    find.byType(Chrome),
    matchesGoldenFile('golden/$name-${phone.name}-$tint-$pct.png'),
  );
}

/// The Atlas as the app draws it since ADR-0207: in its room, under the
/// room's solid status inset, with the room's head. Never standing on its
/// own - that is how a second head over the map went unseen by the camera
/// until the owner sent a picture of it.
Widget _atlasRoom(Widget body) => SettingsHost(
  child: ShellScope(
    go: (Dest _) {},
    pushSheet: (WidgetBuilder _) {},
    dismissTop: () => false,
    claimBack: (bool Function() _) {},
    releaseBack: (bool Function() _) {},
    child: Room(title: 'Atlas', fill: true, child: body),
  ),
);

Map<String, dynamic> _fixture(String file) =>
    jsonDecode(File('test/fixtures/$file').readAsStringSync())
        as Map<String, dynamic>;

/// Every task, in the shape the real core answered for the day in
/// `test/day_test.dart`, with one done. **The instants are built from local
/// times**, not written as epoch milliseconds: a golden that says "today at
/// 7 pm" has to say it on a machine in any timezone.
String _tasksJson() {
  int at(int hour, int minute) =>
      DateTime(2026, 9, 2, hour, minute).millisecondsSinceEpoch;
  return '{"open":[{"task":"task-essay","title":"Hand in the essay","due_ms":${at(19, 0)},"planned_ms":null,"minutes":30,"concept":null,"note":null,"note_title":null,"line":null,"done":false,"made_ms":${at(15, 45)}},{"task":"task-line","title":"Come back to: “This will be in the exam.”","due_ms":null,"planned_ms":${at(19, 5)},"minutes":null,"concept":null,"note":"note-1","note_title":"Lecture, 2 September","line":"This will be in the exam.","done":false,"made_ms":${at(15, 46)}}],"done":[{"task":"task-lab","title":"Booked the lab","due_ms":null,"planned_ms":null,"minutes":null,"concept":null,"note":null,"note_title":null,"line":null,"done":true,"made_ms":${at(9, 0)}}]}';
}

/// Literal core answers for the Ask frames (ADR-0150), in the shapes
/// `brain_intention_read`, `brain_ask` and `brain_heard` send.
Exchange _chatAnswers(String said, DateTime at) => switch (said) {
  // `brain_about_with`'s own shapes (ADR-0163).
  "What's next?" => Exchange(
    said: said,
    at: at,
    told: Told.parse(
      '{"topic":"next","said":"Physics until 11:00 am, then Review at '
      '11:15 am.","lines":["11:15 am · Review · 5 min",'
      '"2:00 pm · Chemistry · 1 h","5:30 pm · Gym · 45 min"],"door":"today"}',
    ),
  ),
  'Am I free at 5?' => Exchange(
    said: said,
    at: at,
    told: Told.parse(
      '{"topic":"free","said":"Yes, 5:00 pm is free. Gym starts at 5:30 pm.",'
      '"lines":[],"door":"today"}',
    ),
  ),
  // `brain_deed_with`'s own shape (ADR-0165): offered, not yet tapped.
  'Gym done' => Exchange(
    said: said,
    at: at,
    deed: Deed.parse(
      '{"said":"Log today\'s session, 45 min?","go":"Log it",'
      '"done":"Logged.","op":"{}"}',
    ),
  ),
  'Can I miss Physics?' => Exchange(
    said: said,
    at: at,
    told: Told.parse(
      '{"topic":"attendance","said":"Physics: 9 of 11 attended. You can miss '
      '1 more class.","lines":[],"door":"courses"}',
    ),
  ),
  'Remind me to call Asha at 6 pm' => Exchange(
    said: said,
    at: at,
    intention: IntentionRead.parse(
      '{"title":"Call Asha","said":"at 6 pm","due_ms":null,'
      '"planned_ms":${DateTime(at.year, at.month, at.day, 18).millisecondsSinceEpoch},'
      '"all_day":false,"deadline":false,"marked":true}',
    ),
  ),
  'What did I keep about interviews?' => Exchange(
    said: said,
    at: at,
    asked: Asked.parse(
      '{"asking":true,"lend":false,"said":"One thing you kept says this.",'
      '"cited":[{"kind":"note","id":"note-1","title":"Interview prep",'
      '"passage":"Tell the story of the project first: what was broken, '
      'what you changed, what it did.","url":null}]}',
    ),
  ),
  'Explain ratios' => Exchange(
    said: said,
    at: at,
    concepts: const <Touched>[Touched(concept: 'ratios', title: 'Ratios')],
  ),
  _ => Exchange(said: said, at: at),
};

/// A shell whose + Ask key opens the sheet on literal answers, over an empty
/// Today: the camera's way into + Ask.
Widget _plusShell(CoreView base, {RootDoors? doors}) => Shell(
  destinations: barFor(chosen: true, arriving: false),
  paper: const <Dest>{Dest.today},
  onAsk: (BuildContext key, {bool rise = false}) => showGrown(
    key,
    title: 'Ask',
    inked: true,
    radius: PaperRadius.action,
    face: AskFace(color: Paper.of(key).onInk),
    body: (BuildContext _) => PlusSheet(
      origin: key,
      doors: doors,
      answer: _chatAnswers,
      read: _plusReading,
      autofocus: false,
    ),
  ),
  // Today's ground, as the new Today paints it, so the sheet stands over
  // the same page the reader would see.
  build: (BuildContext context, Dest dest) =>
      ColoredBox(color: Paper.of(context).ground),
);

/// What the core reads the camera's words as, while they are typed.
Reading? _plusReading(String said, DateTime at) => switch (said) {
  'Remind me to call Asha at 6' => const Reading(
    title: 'Call Asha',
    line: 'Today, 6:00 pm',
    go: 'Add to To do',
  ),
  'week' => null,
  _ => null,
};

/// Two offers, as `brain_ready_with` sends them (ADR-0157).
/// The evening look-back, in `brain_ward`'s shape (`ward_test.dart`).
const String _eveningJson =
    '{"name":"Saekhi","setting":{"speaks":true,"morning":450,"evening":1260},'
    '"part":"evening","hello":"Good evening","date":"Monday 19 October",'
    '"you":"","morning":{"said":null,"lines":[],"body":null},'
    '"look_back":{"said":"Here is today, and what moves to tomorrow.",'
    '"done":["Submit the form"],"reviewed":["Ratios","Bayes","Fractions"],'
    '"reviewed_more":true,"moves":[{"task":"t-2","title":"Call Mum"}],'
    '"ask_mood":true},"paused":["morning"],"helpful":1}';

/// The week, in `brain_week`'s shape (`ward_test.dart`).
const String _weekJson =
    '{"on":true,"day":"Sunday","today":true,'
    '"said":"Here is your week, and what is still open.",'
    '"kept":["Ratios, explained","Mock plan"],"kept_more":false,'
    '"done":["Pay the fee"],"done_more":true,'
    '"open":[{"task":"t-2","title":"Call the centre"}],"open_more":false,'
    '"practised":["Ratios","Bayes"],"practised_more":false}';

/// A month's letter, in `brain_letter`'s shape (`letter_test.dart`).
String _letterJson(String month, {required bool soFar}) =>
    jsonEncode(<String, Object?>{
      'month': month,
      'so_far': soFar,
      'opening': soFar
          ? 'Here is $month so far, from your own record.'
          : 'Here is $month, from your own record.',
      'lines': <String>[
        'You practised for 4 h 15 min: Guitar 3 h 30 min, Sketching 45 min.',
        'You worked out 2 times, 1 h 45 min in all.',
      ],
      'closing': soFar
          ? 'The rest of the month is still to come.'
          : 'November starts fresh.',
      'signed': 'Saekhi',
      'empty': false,
    });

/// `brain_facts` for a hostel fee notice: a deadline, a form, an amount, and
/// a one-time code left out - in the core's own shape (`facts_test.dart`).
final String _feeFactsJson = jsonEncode(<String, Object?>{
  'title': 'Hostel notice',
  'dates': <Object?>[
    <String, Object?>{
      'note': '',
      'note_title': null,
      'block': 'line-0',
      'said': 'by 30 Nov',
      'title': 'Hostel fee',
      'line': 'Hostel fee Rs. 12,500 by 30 Nov',
      'start_ms': DateTime(2026, 11, 30).millisecondsSinceEpoch,
      'due_ms': DateTime(2026, 11, 30, 23, 59).millisecondsSinceEpoch,
      'end_ms': DateTime(2026, 11, 30).millisecondsSinceEpoch,
      'begins_ms': DateTime(2026, 11, 30).millisecondsSinceEpoch,
      'days': 1,
      'all_day': true,
      'deadline': true,
      'place': null,
      'about': 'From what you shared: Hostel fee Rs. 12,500 by 30 Nov',
      'remind': <Object?>[
        <String, Object?>{
          'label': 'The evening before',
          'at_ms': DateTime(2026, 11, 29, 20).millisecondsSinceEpoch,
        },
      ],
      'reminded_ms': null,
    },
  ],
  'facts': <Object?>[
    <String, Object?>{
      'kind': 'link',
      'said': 'forms.gle',
      'value': 'https://forms.gle/AbC123',
      'label': 'form',
      'minor': null,
      'currency': null,
    },
    <String, Object?>{
      'kind': 'amount',
      'said': 'Rs. 12,500',
      'value': 'Rs. 12,500',
      'label': null,
      'minor': 1250000,
      'currency': 'INR',
    },
  ],
  'withheld': 1,
});

const String _offersJson = '''[
  {"key":"class:phy:20396","helper":"Planner","title":"Physics",
   "said":"Ended at 10 am. Did you make it?","go":"I was there",
   "other":"Missed it","kind":"class","task":null,"course":"phy"},
  {"key":"note:n1:3","helper":"Keeper","title":"Send Riya the notes",
   "said":"From a note: Lab partners","go":"Add to To do",
   "other":null,"kind":"note","task":null,"course":null}
]''';

/// The day of `dayAnswer()` with one task that can wait (ADR-0169).
String _canWaitDay() => jsonEncode(<String, Object?>{
  ...(jsonDecode(dayAnswer()) as Map<String, dynamic>),
  'can_wait': <Object?>[
    <String, Object?>{
      'task': 'call',
      'title': 'Call home',
      'why': 'No date on it, and today is full',
      'back_ms': null,
    },
  ],
  'can_wait_said': '1 thing can wait, so today fits.',
});

/// A week of spending, as `brain_spending` sends it (ADR-0168).
final String _moneyJson = jsonEncode(<String, Object?>{
  'currency': 'INR',
  'total': 25000,
  'total_said': '₹250',
  'last_week': 30000,
  'by_kind': <Object?>[
    <String, Object?>{'kind': 'food', 'minor': 20000, 'said': '₹200'},
    <String, Object?>{'kind': 'travel', 'minor': 5000, 'said': '₹50'},
  ],
  'days': <int>[12000, 5000, 8000, 0, 0, 0, 0],
  'budget': 200000,
  'budget_said': '₹2,000',
  'left': 175000,
  'said': '₹250 of ₹2,000 this week. ₹1,750 left.',
  'lines': <String>[
    'Most on food: ₹200.',
    'About ₹350 a day keeps you inside it.',
    'Last week: ₹300.',
  ],
  'recent': <Object?>[
    <String, Object?>{
      'id': 'op-4',
      'at_ms': 1762862400000,
      'minor': 8000,
      'currency': 'INR',
      'amount': '₹80',
      'on': 'dinner',
      'kind': 'food',
    },
    <String, Object?>{
      'id': 'op-3',
      'at_ms': 1762776000000,
      'minor': 5000,
      'currency': 'INR',
      'amount': '₹50',
      'on': 'auto',
      'kind': 'travel',
    },
  ],
});

/// A guitar practised most weeks since May: quiet days, short sessions and a
/// few long ones, so the calendar shows every depth (ADR-0153).
String get _skillJson {
  final List<int> days = <int>[
    for (int i = 0; i < 182; i++)
      i < 40
          ? 0
          : switch ((i * 7 + i ~/ 9) % 11) {
              0 || 1 || 2 || 3 => 0,
              4 || 5 => 10,
              6 || 7 => 30,
              8 || 9 => 60,
              _ => 120,
            },
  ];
  return jsonEncode(<String, Object?>{
    'skills': <Object?>[
      <String, Object?>{
        'skill': 'guitar',
        'name': 'Guitar',
        'minutes': 4080,
        'target_hours': 1000,
        'level': 'Apprentice',
        'next_level': <String, Object?>{'level': 'Player', 'minutes': 1920},
        'heat': 'hot',
        'week_minutes': 165,
        'week_days': 4,
        'per_week': 4,
        'session_minutes': 45,
        'last_ms': 1793935800000,
        'next': 'F major, clean',
        'pace': 'At 2.8 hours a week, 1,000 hours in June 2033.',
        'achievements': <Object?>[
          <String, Object?>{'name': 'First session', 'at_ms': 1782000000000},
          <String, Object?>{'name': 'First hour', 'at_ms': 1782600000000},
          <String, Object?>{'name': 'Ten hours', 'at_ms': 1786000000000},
          <String, Object?>{
            'name': 'Two hours in one go',
            'at_ms': 1793935800000,
          },
        ],
        'journal': <Object?>[
          <String, Object?>{
            'at_ms': 1793935800000,
            'minutes': 45,
            'focus': 'Barre chords',
            'next': 'F major, clean',
          },
          <String, Object?>{
            'at_ms': 1793763000000,
            'minutes': 30,
            'focus': 'Strumming in 6/8',
          },
        ],
        'calendar': days,
      },
    ],
    'first_day': 20584,
    'calendar': days,
    'week_minutes': 165,
  });
}

/// A student's week: the gym three days out of four, done twice; physics
/// comfortably attended, maths under its 75% and drawn at risk; Sunday the
/// light day. Every sentence is the core's own wording (life.rs).
const String _lifeJson = """{
  "exercise": {
    "kind": "gym", "target": 4, "done": 2, "minutes": 95,
    "said": "2 of 4 this week.",
    "days": [
      {"day": "Mon", "state": "done"},
      {"day": "Tue", "state": "rest"},
      {"day": "Wed", "state": "done"},
      {"day": "Thu", "state": "planned", "start": "7:00 am", "today": true},
      {"day": "Fri", "state": "rest"},
      {"day": "Sat", "state": "planned", "start": "9:00 am"},
      {"day": "Sun", "state": "rest"}
    ]
  },
  "courses": [
    {
      "id": "c-phys", "name": "Physics", "credits": 4, "attended": 18,
      "held": 20, "percent": 90, "min_attendance": 75, "safe_misses": 4,
      "attendance": "18 of 20 attended. You can miss 4 more classes.",
      "slots": [
        {"day": "mon", "start": 600, "minutes": 60, "said": "Mon 10:00"},
        {"day": "thu", "start": 600, "minutes": 60, "said": "Thu 10:00"}
      ]
    },
    {
      "id": "c-maths", "name": "Maths", "credits": 4, "attended": 13,
      "held": 19, "percent": 68, "min_attendance": 75, "at_risk": true,
      "attendance": "13 of 19 attended, under 75%. Attend the next 6 to get back over the line.",
      "slots": [
        {"day": "tue", "start": 540, "minutes": 60, "said": "Tue 9:00"},
        {"day": "fri", "start": 540, "minutes": 60, "said": "Fri 9:00"}
      ]
    }
  ],
  "light_day": "sun"
}""";
