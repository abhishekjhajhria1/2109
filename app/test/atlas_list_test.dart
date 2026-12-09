// The Atlas, list first (ADR-0140): the districts on the reader's paths, each
// saying in words how much is held, opening to their concepts in the order
// they stand on one another; a search that answers half a word; and the map
// one tap away.

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/territory.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/kit.dart' show InkButton, PaperField;
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/atlas_list.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final Territory _world = Territory.from(
  concepts: <Object?>[
    <String, Object?>{'id': 'quant/arith/numbers', 'title': 'Numbers'},
    <String, Object?>{'id': 'quant/arith/ratios', 'title': 'Ratios'},
    <String, Object?>{
      'id': 'quant/algebra/linear',
      'title': 'Linear equations',
    },
    <String, Object?>{'id': 'world/rivers/ganga', 'title': 'The Ganga'},
  ],
  edges: <Object?>[
    <String, Object?>{
      'from': 'quant/arith/numbers',
      'to': 'quant/arith/ratios',
      'kind': 'requires',
    },
  ],
  exams: <Object?>[
    <String, Object?>{
      'id': 'gmat',
      'name': 'GMAT Quant',
      'concepts': <Object?>[
        <String, Object?>{'concept': 'quant/arith/numbers'},
        <String, Object?>{'concept': 'quant/arith/ratios'},
        <String, Object?>{'concept': 'quant/algebra/linear'},
      ],
    },
  ],
);

CoreView _view() => CoreView(
  today: TodayView.parse(
    '{"headline":"Nothing due.","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,"next_to_learn":[],'
    '"census":{"unlit":4},"exams":["gmat"],"offer":null,"concepts_known":1,'
    '"mastered":1}',
  ),
  exams: const <ExamStanding>[],
  nodes: MapNode.parseAll(
    '[{"id":"quant/arith/numbers","state":"mastered","recall":0.95}]',
  ),
  roadmap: RoadmapView.parse('{"slipping":[],"ready":[],"blocked":[]}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{
    'quant/arith/numbers': 'Numbers',
    'quant/arith/ratios': 'Ratios',
    'quant/algebra/linear': 'Linear equations',
    'world/rivers/ganga': 'The Ganga',
  },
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
  territory: _world,
);

void main() {
  testWidgets('it opens on the districts of the reader\'s paths, in words', (
    WidgetTester tester,
  ) async {
    bool mapped = false;
    await _pump(tester, AtlasList(view: _view(), onMap: () => mapped = true));

    // GMAT names the district it is most about; the other is named by its
    // first topics, never by its id.
    expect(find.text('GMAT Quant'), findsOneWidget);
    expect(find.text('Linear equations'), findsOneWidget);
    expect(find.textContaining('quant/'), findsNothing);
    expect(find.text('1 mastered · 1 unlit'), findsOneWidget);
    // Off the paths until asked for.
    expect(find.textContaining('Ganga'), findsNothing);
    await tester.tap(find.text('Everything'));
    await tester.pump();
    expect(find.text('The Ganga'), findsOneWidget);

    // The head's one ink button (ADR-0208): the map is a tap away, and the
    // map's own arrow is the way back, so there is no List to choose here.
    expect(find.text('List'), findsNothing);
    await tester.tap(find.text('Map'));
    expect(mapped, isTrue);
  });

  testWidgets('a district opens to its concepts, foundations first', (
    WidgetTester tester,
  ) async {
    await _pump(tester, AtlasList(view: _view()));
    await tester.tap(find.text('GMAT Quant'));
    await tester.pump();
    final double numbers = tester.getTopLeft(find.text('Numbers')).dy;
    final double ratios = tester.getTopLeft(find.text('Ratios')).dy;
    expect(numbers, lessThan(ratios), reason: 'what Ratios stands on, first');
    expect(find.textContaining('Mastered', findRichText: true), findsOneWidget);
  });

  testWidgets('the search answers from the core, as the reader types', (
    WidgetTester tester,
  ) async {
    final List<String> asked = <String>[];
    await _pump(
      tester,
      AtlasList(
        view: _view(),
        find: (String q) {
          asked.add(q);
          return q == 'rat'
              ? const <FoundConcept>[
                  FoundConcept(
                    id: 'quant/arith/ratios',
                    title: 'Ratios',
                    heat: Heat.unlit,
                  ),
                ]
              : const <FoundConcept>[];
        },
      ),
    );
    await tester.enterText(find.byType(EditableText), 'rat');
    await tester.pump();
    expect(asked.last, 'rat');
    expect(find.text('Ratios'), findsOneWidget);
    expect(find.text('GMAT Quant'), findsNothing, reason: 'the list gives way');

    await tester.enterText(find.byType(EditableText), 'zebra');
    await tester.pump();
    expect(find.text('No topic is called that.'), findsOneWidget);
  });

  testWidgets('at 200% on the narrow phone nothing starts under the head', (
    WidgetTester tester,
  ) async {
    // ADR-0207: the head measured a pill as 44 high, and at 200% a pill is
    // taller, so the search field began under List and Map. The same holds
    // for the one Map button that replaced them (ADR-0208).
    await _pump(
      tester,
      AtlasList(view: _view(), onMap: () {}),
      size: const Size(360, 800),
      scale: 2,
    );
    // The pill, not its word: the word sits a dozen points inside it.
    final Rect map = tester.getRect(
      find.ancestor(of: find.text('Map'), matching: find.byType(InkButton)),
    );
    final Rect title = tester.getRect(find.text('Atlas'));
    final Rect field = tester.getRect(find.byType(PaperField));
    expect(title.overlaps(map), isFalse, reason: '$title vs $map');
    expect(map.right, lessThanOrEqualTo(360), reason: 'cut at the edge');
    expect(
      field.top,
      greaterThanOrEqualTo(map.bottom),
      reason: 'the search begins under the head: $field vs $map',
    );
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(412, 915),
  double scale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.light,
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
    ),
  );
  await tester.pump();
}
