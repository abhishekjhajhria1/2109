/// Diving from one concept into the next, and back out (ADR-0088).
///
/// **Mounted through the real shell**, because everything this file is about
/// happens between the sheet and the shell: which layer a tap lands in, what
/// system back does at each depth, and how many sheets are standing. A concept
/// page mounted on its own would pass every one of these for the wrong reason.
///
/// The pages are the core's own answers, not hand-written JSON:
/// `test/fixtures/trail.json` holds `brain_concept` and `brain_workings` for
/// three concepts of the shipped seed, as the WASM core wrote them for a reader
/// with no ops. To regenerate, from the repository root, after
/// `wasm-pack build --target nodejs` into `target/wasm-nodetest` (see
/// `extension/test/smoke.cjs`):
///
/// ```text
/// node -e "const {Brain}=require('./target/wasm-nodetest/brain.js');
///   const b=new Brain(); b.loadContent(require('fs').readFileSync(
///   'content/gmat-quant.json','utf8')); for (const id of [...])
///   console.log(b.concept(id,1758700000000), b.workings(id,1758700000000))"
/// ```
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/concept.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const Size phone = Size(412, 915);

const String integers = 'quant/arithmetic/integers';
const String factors = 'quant/arithmetic/factors-multiples';
const String primes = 'quant/arithmetic/primes';

void main() {
  setUpAll(loadShippedFonts);

  late Map<String, dynamic> fixture;
  late CoreView names;

  setUpAll(() {
    fixture =
        jsonDecode(File('test/fixtures/trail.json').readAsStringSync())
            as Map<String, dynamic>;
    // Real names, off the seed the APK carries, so a row is found by what a
    // reader would actually read on it.
    final Map<String, dynamic> seed =
        jsonDecode(File('content/gmat-quant.json').readAsStringSync())
            as Map<String, dynamic>;
    names = _view(<String, String>{
      for (final Object? c in seed['concepts'] as List<Object?>)
        (c! as Map<String, dynamic>)['id'] as String:
            (c as Map<String, dynamic>)['title'] as String,
    });
  });

  /// The two answers for one concept, as the core gave them, or null for a
  /// concept the fixture does not hold — which draws a page saying so.
  ({String? concept, String? workings}) read(String id) {
    final Object? c = (fixture['concept'] as Map<String, dynamic>)[id];
    final Object? w = (fixture['workings'] as Map<String, dynamic>)[id];
    return (
      concept: c == null ? null : jsonEncode(c),
      workings: w == null ? null : jsonEncode(w),
    );
  }

  Future<WidgetsBindingObserver> open(WidgetTester tester) async {
    late BuildContext inner;
    await _shell(tester, (BuildContext context) {
      inner = context;
      return const SizedBox.expand();
    });
    // As `showConcept` opens it: a grown sheet titled with the concept.
    showGrown(
      inner,
      title: names.nameOf(integers),
      page: (BuildContext _) =>
          ConceptTrail(start: integers, view: names, read: read),
    );
    await tester.pumpAndSettle();
    return tester.state(find.byType(Shell)) as WidgetsBindingObserver;
  }

  Future<void> tapRow(WidgetTester tester, String name) async {
    final Finder row = find.text(name).last;
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  Finder backTo(String name) => find.bySemanticsLabel('Back to $name');

  testWidgets('a neighbour opens in the same sheet, under a trail home', (
    WidgetTester tester,
  ) async {
    await open(tester);
    expect(find.text('Integers'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^Back to')),
      findsNothing,
      reason: 'a trail of one is not a trail, and draws nothing',
    );

    await tapRow(tester, 'Factors and multiples');
    // The sheet's title follows the page.
    expect(find.text('Factors and multiples'), findsWidgets);

    // **One sheet, not two.** This is the whole change: before it, this tap
    // stood a second panel and a second scrim on top of the first.
    expect(find.byType(Grown), findsOneWidget);
    expect(
      find.textContaining('A factor divides into a number exactly'),
      findsOneWidget,
    );
    expect(
      find.textContaining('The whole numbers and their negatives'),
      findsNothing,
      reason: 'the page is replaced, not covered',
    );
    expect(backTo('Integers'), findsWidgets);
  });

  testWidgets('a page that changes in place is announced', (
    WidgetTester tester,
  ) async {
    await open(tester);
    tester.takeAnnouncements();
    await tapRow(tester, 'Factors and multiples');
    expect(
      tester.takeAnnouncements().map((a) => a.message),
      contains('Factors and multiples'),
      reason:
          'a sheet arriving is announced by its route scope; a page swapped '
          'inside one is not, and TalkBack would otherwise hear nothing',
    );
  });

  testWidgets('each concept is on the trail once', (WidgetTester tester) async {
    await open(tester);
    await tapRow(tester, 'Factors and multiples');
    await tapRow(tester, 'Prime numbers');
    expect(backTo('Factors and multiples'), findsWidgets);
    expect(backTo('Integers'), findsOneWidget);

    // Primes is built on factors, which is already on the trail. Going there
    // goes *back* there: the trail stays the road home instead of growing a
    // loop the reader would have to unwind one tap at a time.
    await tapRow(tester, 'Factors and multiples');
    expect(
      find.textContaining('A factor divides into a number exactly'),
      findsOneWidget,
    );
    expect(backTo('Prime numbers'), findsNothing);
    expect(backTo('Factors and multiples'), findsNothing);
    expect(backTo('Integers'), findsWidgets);
  });

  testWidgets(
    'back steps out one concept at a time, and only the first closes it',
    (WidgetTester tester) async {
      final WidgetsBindingObserver shell = await open(tester);
      await tapRow(tester, 'Factors and multiples');
      await tapRow(tester, 'Prime numbers');

      // Pressed the way the platform presses it (see `shell_test.dart`).
      expect(await shell.didPopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('A factor divides into a number exactly'),
        findsOneWidget,
      );
      expect(find.byType(Grown), findsOneWidget);

      expect(await shell.didPopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Integers'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Back to')), findsNothing);

      expect(await shell.didPopRoute(), isTrue, reason: 'the sheet closes');
      await tester.pumpAndSettle();
      expect(find.byType(Grown), findsNothing);
    },
  );

  testWidgets('the chevron and a name on the trail both go back', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tapRow(tester, 'Factors and multiples');
    await tapRow(tester, 'Prime numbers');

    // The chevron: one step.
    await tester.tap(backTo('Factors and multiples').first);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('A factor divides into a number exactly'),
      findsOneWidget,
    );

    await tapRow(tester, 'Prime numbers');
    // A name: straight there, however far back.
    await tester.tap(backTo('Integers').last);
    await tester.pumpAndSettle();
    expect(find.text('Integers'), findsOneWidget);
    expect(find.byType(Grown), findsOneWidget);
  });

  testWidgets('one tap behind the panel leaves from any depth', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tapRow(tester, 'Factors and multiples');
    await tapRow(tester, 'Prime numbers');

    // The panel stands at its full height from the first step, under the
    // status bar, so the strip above it is the scrim. Before, this took one
    // tap per level.
    await tester.tapAt(const Offset(206, 30));
    await tester.pumpAndSettle();
    expect(find.byType(Grown), findsNothing);
  });

  testWidgets('going back returns to the line the reader left', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tapRow(tester, 'Factors and multiples');

    // Read down the page to a row near its end, and step deeper from there.
    final Finder deeper = find.text('Prime numbers').last;
    await tester.ensureVisible(deeper);
    await tester.pumpAndSettle();
    final double left = _page(tester).pixels;
    expect(
      left,
      greaterThan(0),
      reason: 'the page must be long enough to read',
    );

    await tester.tap(deeper);
    await tester.pumpAndSettle();
    expect(_page(tester).pixels, 0, reason: 'a new page opens at its top');

    await tester.tap(backTo('Factors and multiples').first);
    await tester.pumpAndSettle();
    expect(_page(tester).pixels, left);
  });

  testWidgets('the sheet grows once, on the first step, and then holds', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tapRow(tester, 'Factors and multiples');
    final double tall = tester.getTopLeft(find.byType(ConceptSheet)).dy;

    await tapRow(tester, 'Prime numbers');
    expect(
      tester.getTopLeft(find.byType(ConceptSheet)).dy,
      tall,
      reason:
          'a panel whose top edge moved on every page is the jump this '
          'exists to prevent',
    );
  });
}

/// The page's vertical scroll — not the trail's sideways one.
ScrollPosition _page(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.byWidgetPredicate(
        (Widget w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .position;

CoreView _view(Map<String, String> titles) => CoreView(
  today: TodayView.parse('{}'),
  exams: const <ExamStanding>[],
  nodes: const <MapNode>[],
  roadmap: RoadmapView.parse('{}'),
  ladder: const <LadderRung>[],
  titles: titles,
  routine: RoutineView.parse('{}'),
  kept: null,
  checkIn: null,
  outlook: null,
  opCount: 0,
  library: LibraryView.parse('{}'),
  examNames: const <String, String>{},
  examGroups: const <String, String>{},
);

Future<void> _shell(WidgetTester tester, WidgetBuilder screen) async {
  await tester.binding.setSurfaceSize(phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: phone,
        devicePixelRatio: 1,
        padding: EdgeInsets.only(top: 48, bottom: 24),
        viewPadding: EdgeInsets.only(top: 48, bottom: 24),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: Shell(
            destinations: const <Dest>[Dest.today],
            build: (BuildContext context, Dest _) => screen(context),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
