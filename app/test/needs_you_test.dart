// Needs you (ADR-0184): the sheet reads the same answer the row counts. The
// row on the new Today is tested in your_day_test.dart. On the list template
// since ADR-0198: grown out of a row, each kind the row counts a section.
import 'dart:convert';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/life.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/needs_you.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'day_answer.dart';

const String _offers = '''[
  {"key":"class:phy:20396","helper":"Planner","title":"Physics",
   "said":"Ended at 10 am. Did you make it?","go":"I was there",
   "other":"Missed it","kind":"class","task":null,"course":"phy"},
  {"key":"note:n1:3","helper":"Keeper","title":"Send Riya the notes",
   "said":"From a note: Lab partners","go":"Add to To do",
   "other":null,"kind":"note","task":null,"course":null}
]''';

CoreView _view({
  List<Offer> ready = const <Offer>[],
  Resurfaced? resurfaced,
  DayView day = DayView.none,
  LifeView life = LifeView.none,
}) => CoreView(
  today: TodayView.parse(
    '{"headline":"Nothing is due.","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":2},"exams":[],"offer":null,"concepts_known":0,'
    '"mastered":0}',
  ),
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
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
  ready: ready,
  resurfaced: resurfaced,
  day: day,
  life: life,
);

/// A day with one task that can wait, as `brain_day` sends it.
final DayView _waiting = DayView.parse(
  jsonEncode(<String, Object?>{
    'said': null,
    'blocks': <Object?>[],
    'nudges': <Object?>[],
    'can_wait': <Object?>[
      <String, Object?>{
        'task': 'essay',
        'title': 'Essay draft',
        'why': 'Due Friday, and today is full',
        'back_ms': null,
      },
    ],
    'can_wait_said': '1 thing can wait, so today fits.',
  }),
);

const Resurfaced _back = Resurfaced(
  kind: 'note',
  id: 'n1',
  title: 'Lab partners',
  concept: '',
  why: 'Your physics lab is tomorrow',
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 2000)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final ValueNotifier<String?> channel = ValueNotifier<String?>(null);
  addTearDown(channel.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Chrome(
        palette: Palette.dark,
        child: SettingsHost(
          child: MapTarget(target: channel, child: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('grown out of a row, each kind the row counts is a section '
      'under the name Today gives it', (WidgetTester tester) async {
    final CoreView v = _view(
      ready: Offer.parseAll(_offers),
      resurfaced: _back,
      day: _waiting,
      life: LifeView.parse(
        '{"ask":[{"task":"t-1","title":"Essay","laters":3}]}',
      ),
    );
    await _inShell(
      tester,
      (BuildContext row) => showGrown(
        row,
        title: 'Needs you',
        body: (BuildContext _) => NeedsYouSheet(view: v),
      ),
    );
    expect(find.byType(Grown), findsOneWidget);
    expect(find.text('Needs you'), findsOneWidget, reason: 'the title');

    final List<(String, int)> kinds = needsYou(
      tester.element(find.byType(NeedsYouSheet)),
      v,
    );
    expect(kinds.map(((String, int) k) => k.$1), <String>[
      'Ready for your go-ahead',
      "What's in the way",
      'Saekhi',
      'What can wait',
    ]);
    for (final (String kind, int _) in kinds) {
      // The assistant's own kind reads *From Saekhi*, on Today and here.
      final String named = kind == v.ward.name ? 'From $kind' : kind;
      expect(find.text(named), findsOneWidget, reason: named);
    }
    expect(find.text('“Essay” has moved 3 times.'), findsOneWidget);
    expect(find.text('1 thing can wait, so today fits.'), findsOneWidget);
    expect(find.text('Lab partners'), findsOneWidget);
  });

  testWidgets('a note Today already shows in Come back to is not offered '
      'again in Needs you', (WidgetTester tester) async {
    final DayView without = DayView.parse(dayAnswer());
    final DayView withIt = DayView.parse(
      dayAnswer(
        sections: <Map<String, Object?>>[
          <String, Object?>{
            'key': 'come_back',
            'name': 'Come back to',
            'look': 'rows',
            'lines': <Object?>[
              <String, Object?>{
                'title': 'Lab partners',
                'said': 'Your physics lab is tomorrow',
                'open': 'come_back',
                'id': null,
              },
            ],
          },
        ],
      ),
    );
    expect(withIt.sections.single.key, 'come_back', reason: 'the fixture');
    final CoreView shown = _view(resurfaced: _back, day: withIt);
    final CoreView offered = _view(resurfaced: _back, day: without);
    expect(backHere(offered), same(_back));
    expect(backHere(shown), isNull);

    await _pump(
      tester,
      SingleChildScrollView(child: NeedsYouSheet(view: offered)),
    );
    expect(find.text('Lab partners'), findsOneWidget);
    await _pump(
      tester,
      SingleChildScrollView(child: NeedsYouSheet(view: shown)),
    );
    expect(find.text('Lab partners'), findsNothing);
  });

  testWidgets('the sheet holds the offers the row counted', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      SingleChildScrollView(
        child: NeedsYouSheet(view: _view(ready: Offer.parseAll(_offers))),
      ),
    );
    expect(find.text('Ready for your go-ahead'), findsOneWidget);
    expect(find.text('2'), findsOneWidget, reason: 'two offers, counted');
    expect(find.text('Send Riya the notes'), findsOneWidget);
    expect(find.text('Physics'), findsOneWidget);
    expect(find.textContaining('Nothing waits on you'), findsNothing);
  });

  testWidgets('an emptied sheet says so rather than going blank', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      SingleChildScrollView(child: NeedsYouSheet(view: _view())),
    );
    expect(find.textContaining('Nothing waits on you'), findsOneWidget);
  });
}

/// A real shell whose page is one row; a tap on it runs [open].
Future<void> _inShell(
  WidgetTester tester,
  void Function(BuildContext row) open,
) async {
  const Size phone = Size(412, 915);
  await tester.binding.setSurfaceSize(phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: phone, devicePixelRatio: 1),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: Shell(
            destinations: const <Dest>[Dest.today, Dest.path],
            build: (BuildContext context, Dest dest) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SizedBox(height: 80),
                Builder(
                  builder: (BuildContext row) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => open(row),
                    child: const SizedBox(height: 56, child: Text('open')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}
