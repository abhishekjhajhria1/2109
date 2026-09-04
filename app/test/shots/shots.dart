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

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/screens/arrival.dart';
import 'package:constellation/screens/atlas.dart';
import 'package:constellation/screens/path.dart';
import 'package:constellation/screens/review.dart';
import 'package:constellation/screens/today.dart';
import 'package:constellation/screens/you.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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

  testWidgets('arrival', (WidgetTester tester) async {
    final List<ExamStanding> exams = ExamStanding.parseAll(
      jsonEncode(dayOne['exams']),
    );

    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'arrival',
            child: Shell(
              // Day one has one destination and therefore no bar.
              destinations: const [Dest.today],
              build: (BuildContext context, Dest dest) => Arrival(
                exams: exams,
                // The camera has no core, so it stands in for the lexicon the
                // same way it stands in for the queue.
                names: (String id) => _examNames[id] ?? id,
                onChoose: (_) {},
              ),
            ),
          );
        }
      }
    }
  });

  testWidgets('today', (WidgetTester tester) async {
    // A real reader a week in: GMAT chosen, seven cards reviewed, three
    // concepts lit. Every number on the screen was computed by the core.
    final CoreView view = CoreView(
      today: TodayView.parse(jsonEncode(weekIn['today'])),
      exams: ExamStanding.parseAll(jsonEncode(weekIn['exams'])),
      nodes: MapNode.parseAll(jsonEncode(weekIn['mapNodes'])),
      roadmap: RoadmapView.parse(jsonEncode(weekIn['roadmap'])),
      ladder: LadderRung.parseAll(jsonEncode(weekIn['ladder'])),
      titles: parseTitles(jsonEncode(weekIn['titles'])),
      // Nothing set, which is what the core answers for a reader who has not
      // chosen one - and the state worth photographing, since it is the one
      // every reader starts in.
      routine: RoutineView.parse('{}'),
      kept: null,
      opCount: 12,
      library: LibraryView.parse('{}'),
      examNames: _examNames,
    );

    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'today',
            child: Shell(
              destinations: const [Dest.today, Dest.path, Dest.you],
              build: (BuildContext context, Dest dest) =>
                  Today(view: view, onOpenMap: () {}, onReview: () {}),
            ),
          );
        }
      }
    }
  });

  testWidgets('destinations', (WidgetTester tester) async {
    final CoreView base = _weekView(weekIn);
    // The Map wants the whole sky, not the three-node slice the raw fixture
    // ships. Assembled from the reader's own roadmap so every star stands for a
    // real concept at the real temperature.
    final CoreView view = _weekView(weekIn, nodes: _fullSky(base));

    final Map<String, Widget> screens = <String, Widget>{
      'atlas': Atlas(view: view),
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
      child: SettingsHost(child: You(view: view)),
      // **Scrolled to it**, because the frame is a viewport and at 200% the
      // mirror is a screen and a half below the fold. A golden of the part of
      // the page that was already fine proves nothing.
      drive: (WidgetTester t) async {
        await t.scrollUntilVisible(find.text('kept, over the last four weeks'), 300);
      },
    );
  });

  testWidgets('path', (WidgetTester tester) async {
    // **The full matrix, because Path is laid out rather than listed.** Nodes
    // are placed on a curve and their labels take whatever is left; at 200% on
    // a 360pt phone a two-line title has to fit a box that the swing already
    // narrowed. That is exactly the interaction a single shot at one size
    // cannot see.
    final CoreView view = _weekView(weekIn, nodes: _fullSky(_weekView(weekIn)));

    for (final Phone phone in phones) {
      for (final bool dark in [false, true]) {
        for (final double scale in scales) {
          await _shoot(
            tester,
            phone: phone,
            dark: dark,
            scale: scale,
            name: 'path',
            child: PathScreen(view: view),
          );
        }
      }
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

    Widget session(List<DueCard> cards) =>
        Review(previewCards: cards, previewTitles: titles, previewNodes: sky);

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
      // The end of a session, driven for real: reveal, grade, and the sky
      // rises. A one-card queue so it takes one grade rather than ten.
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
      // Nothing due. A different sentence and no sky — there is nothing to
      // celebrate about an empty queue, and this is the one screen that says
      // closing the app is the right move.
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
}

/// What the shipped bundles call each exam, for a camera that cannot read them.
const Map<String, String> _examNames = {
  'gmat': 'GMAT Focus',
  'gre': 'GRE',
  'cat': 'CAT',
};

/// A week-in reader, as a [CoreView], with the sky swappable for a fuller one.
CoreView _weekView(Map<String, dynamic> weekIn, {List<MapNode>? nodes}) =>
    CoreView(
      today: TodayView.parse(jsonEncode(weekIn['today'])),
      exams: ExamStanding.parseAll(jsonEncode(weekIn['exams'])),
      nodes: nodes ?? MapNode.parseAll(jsonEncode(weekIn['mapNodes'])),
      roadmap: RoadmapView.parse(jsonEncode(weekIn['roadmap'])),
      ladder: LadderRung.parseAll(jsonEncode(weekIn['ladder'])),
      titles: parseTitles(jsonEncode(weekIn['titles'])),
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
      opCount: 12,
      library: LibraryView.parse('{}'),
      examNames: _examNames,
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

Future<void> _shoot(
  WidgetTester tester, {
  required Phone phone,
  required bool dark,
  required double scale,
  required String name,
  required Widget child,
  Future<void> Function(WidgetTester)? drive,
}) async {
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
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: dark ? Palette.dark : Palette.light,
          // **A fresh subtree per shot.** `pumpWidget` reuses the element tree
          // when the widget types match, so a stateful screen carries its state
          // from one photograph into the next: the answer revealed for the 85%
          // shot was still revealed in the 100% one, and the shot after that
          // could not find the button it had already pressed. A camera
          // photographs a screen as a reader first meets it.
          child: KeyedSubtree(key: UniqueKey(), child: child),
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

Map<String, dynamic> _fixture(String file) =>
    jsonDecode(File('test/fixtures/$file').readAsStringSync())
        as Map<String, dynamic>;
