/// A concept's page as a lesson (ADR-0097): what it is, the same idea in
/// daily life, the diagram the core laid out, one line to remember it by, and
/// questions to try before leaving.
///
/// The pages are the core's own answers: `test/fixtures/lesson.json` holds
/// `brain_concept` for three concepts - a flow, a cycle and a comparison
/// table - as the WASM core answered them for the small bundle stored beside
/// them in the same file. To regenerate, rebuild `target/wasm-nodetest` (see
/// `extension/test/smoke.cjs`), load `bundle` into a `Brain` and write
/// `concept(id, 1790380800000)` for each concept under `concept`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/diagram.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/concept.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const String bill = 'lesson/polity/bill-to-act';
const String heart = 'lesson/physiology/cardiac-cycle';
const String cells = 'lesson/biology/cell-division';

void main() {
  setUpAll(loadShippedFonts);

  late Map<String, dynamic> fixture;
  setUpAll(() {
    fixture =
        jsonDecode(File('test/fixtures/lesson.json').readAsStringSync())
            as Map<String, dynamic>;
  });

  String page(String id) =>
      jsonEncode((fixture['concept'] as Map<String, dynamic>)[id]);

  group('the answer', () {
    test(
      'carries the example, the hook, the laid-out diagram and questions',
      () {
        final ConceptView v = ConceptView.parse(page(bill));
        expect(v.example, startsWith('Planning a family trip'));
        expect(v.hook, 'Two houses, then one signature.');
        final Drawing d = v.diagram!;
        expect(d.kind, 'flow');
        expect(d.layers, 4, reason: 'the joint sitting shares a row');
        final Map<String, double> y = <String, double>{
          for (final DrawingBox b in d.boxes) b.id: b.y,
        };
        expect(y['intro']! < y['first']!, isTrue);
        expect(y['assent'], greaterThan(y['joint']!));
        expect(v.questions, hasLength(2));
      },
    );

    test('a malformed diagram is no diagram, never a thrown cast', () {
      expect(Drawing.parse(<String, dynamic>{'kind': 'venn'}), isNull);
      expect(
        Drawing.parse(<String, dynamic>{'kind': 'flow', 'nodes': 7}),
        isNull,
      );
      expect(
        ConceptView.parse('{"concept":"x","state":"unlit"}').diagram,
        isNull,
      );
    });

    test('a screen reader hears each kind in its own order', () {
      expect(
        DrawingView.spoken(ConceptView.parse(page(heart)).diagram!),
        contains('Ventricles fill, then Isovolumetric contraction'),
      );
      expect(
        DrawingView.spoken(ConceptView.parse(page(cells)).diagram!),
        contains('A table comparing Mitosis and Meiosis'),
      );
      expect(
        DrawingView.spoken(ConceptView.parse(page(bill)).diagram!),
        contains(
          'Passed by that house leads to Joint sitting (if they disagree)',
        ),
      );
    });
  });

  group('the page', () {
    testWidgets(
      'reads in a teacher\'s order: what, daily life, picture, hook',
      (WidgetTester tester) async {
        await _pump(tester, bill, page);
        final double what = tester
            .getTopLeft(find.textContaining('A bill is a proposed law'))
            .dy;
        final double life = tester.getTopLeft(find.text('In daily life')).dy;
        final double picture = tester.getTopLeft(find.byType(DrawingView)).dy;
        final double hook = tester.getTopLeft(find.text('Remember it')).dy;
        final double test = tester.getTopLeft(find.text('Test yourself')).dy;
        expect(<double>[
          what,
          life,
          picture,
          hook,
          test,
        ], orderedEquals(<double>[what, life, picture, hook, test]..sort()));
        expect(find.text('Joint sitting'), findsOneWidget);
        expect(
          find.text('if they disagree'),
          findsNothing,
          reason: 'painted on the arrow, not a widget',
        );
      },
    );

    testWidgets('a question hides its answer until asked, then counts', (
      WidgetTester tester,
    ) async {
      await _pump(tester, bill, page);
      const String answer =
          'The President, after both houses have passed it in the same form.';
      expect(find.text(answer), findsNothing);
      await tester.ensureVisible(find.text('Show the answer').first);
      await tester.tap(find.text('Show the answer').first);
      await tester.pumpAndSettle();
      expect(find.text(answer), findsOneWidget);
      await tester.tap(find.text('I knew it'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Counted.'), findsOneWidget);
      expect(find.text('I knew it'), findsNothing, reason: 'asked once');
    });

    testWidgets('a table and a cycle both draw, at 200% type too', (
      WidgetTester tester,
    ) async {
      for (final double scale in <double>[1, 2]) {
        await _pump(tester, cells, page, scale: scale);
        expect(find.text('Four, different'), findsOneWidget);
        await _pump(tester, heart, page, scale: scale);
        expect(find.text('Ejection'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}

Future<void> _pump(
  WidgetTester tester,
  String id,
  String Function(String) page, {
  double scale = 1,
}) async {
  const Size phone = Size(390, 2400);
  await tester.binding.setSurfaceSize(phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: phone, textScaler: TextScaler.linear(scale)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: ConceptSheet(
                key: UniqueKey(),
                conceptId: id,
                view: _names(),
                read: (String concept) =>
                    (concept: page(concept), workings: null),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

CoreView _names() => CoreView(
  today: TodayView.parse('{}'),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{}'),
  ladder: const <LadderRung>[],
  titles: const <String, String>{
    bill: 'How a bill becomes an Act',
    heart: 'The cardiac cycle',
    cells: 'Mitosis and meiosis',
  },
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
);
