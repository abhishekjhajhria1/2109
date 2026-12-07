// Needs you (ADR-0184): the sheet reads the same answer the row counts. The
// row on the new Today is tested in your_day_test.dart.
import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/needs_you.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'day_answer.dart';

const String _offers = '''[
  {"key":"class:phy:20396","helper":"Planner","title":"Physics",
   "said":"Ended at 10 am. Did you make it?","go":"I was there",
   "other":"Missed it","kind":"class","task":null,"course":"phy"},
  {"key":"note:n1:3","helper":"Keeper","title":"Send Riya the notes",
   "said":"From a note: Lab partners","go":"Add to my list",
   "other":null,"kind":"note","task":null,"course":null}
]''';

CoreView _view({
  List<Offer> ready = const <Offer>[],
  Resurfaced? resurfaced,
  DayView day = DayView.none,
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
  test('the row counts in words', () {
    expect(NeedsYouRow.title(1), '1 thing needs you');
    expect(NeedsYouRow.title(3), '3 things need you');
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
    expect(find.text('Needs you'), findsOneWidget);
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
