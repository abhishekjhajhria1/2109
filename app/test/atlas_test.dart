/// The map, against the content that actually ships.
///
/// **Not a mock anywhere in this file.** The bundles are read off disk — the
/// same five files `pubspec.yaml` declares as assets — because the bug class
/// this map can actually have is the layout and the content disagreeing: a
/// district that packs on top of another, a place with no position, a chain
/// whose depth is wrong because an edge points the way the word reads rather
/// than the way the core stores it.
///
/// The four things asserted here are the four the drawing cannot survive being
/// wrong about, and none of them is visible in a screenshot:
///
/// 1. **The world is complete.** Every concept in the content is a place, and
///    every place has a finite position.
/// 2. **The layout is deterministic.** Built twice, byte for byte the same. If
///    this ever fails, the map has stopped being memorable and the whole reason
///    for a spatial view has gone with it.
/// 3. **Depth runs the right way.** A prerequisite is shallower than the thing
///    that stands on it, for every edge in the shipped graph.
/// 4. **Districts do not overlap.** Two clusters drawn on top of each other are
///    one unreadable blob, and the packing is the only thing preventing it.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/territory.dart';
import 'package:constellation/core/view.dart';
import 'package:constellation/design/cartography.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/lenses.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/design/paper/type.dart';
import 'package:constellation/screens/atlas.dart';
import 'package:constellation/screens/atlas_list.dart';
import 'package:constellation/screens/curious.dart' show curiousTitle;
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/room.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// The whole authored syllabus.
///
/// **`../content`, not `content/`** (ADR-0082). The APK carries one seed
/// bundle now and the other seven arrive from the content site, so the
/// directory Flutter packages is no longer the syllabus — it is the floor.
/// What this file is about is the *syllabus*: the graph a reader ends up
/// with once they have followed the paths they chose. That is `content/` at
/// the repo root, which is also exactly what the site publishes, so this
/// still cannot drift away from what a phone gets.
/// The bundles the layout's numbers were measured on (ADR-0091).
///
/// The syllabus has grown past them (UPSC, careers, 27 Sep 2026), and a
/// total - crossings, road length, area - grows with it, so a bound written
/// against the whole of `content/` would fail the day a bundle landed and say
/// nothing about the layout. The bounds that are about the *algorithm* read
/// these; the ones that are about what a reader sees, per place and per
/// road, read everything.
///
/// `curious.json` left the set on 25 Oct 2026: the Polymath shelf (5 Oct)
/// grew it from 33 concepts to 175 and linked them into nearly every other
/// district - the same hub shape as the careers, and it took the road length
/// from about 20,000 to 97,000 with the packing unchanged. Without it the
/// seven measure 15,400.
const Set<String> _measured = <String>{
  'gmat-quant.json',
  'hard-won.json',
  'hardware.json',
  'roadmaps.json',
  'skills.json',
  'study.json',
  'tech-roles.json',
};

({List<Object?> concepts, List<Object?> edges, List<Object?> exams}) _shipped({
  bool measured = false,
}) {
  final List<Object?> concepts = <Object?>[];
  final List<Object?> edges = <Object?>[];
  final List<Object?> exams = <Object?>[];
  final Directory dir = Directory('../content');
  if (!dir.existsSync()) {
    throw StateError(
      'no ../content — run the suite from app/, which is where every other '
      'relative path in this suite is anchored',
    );
  }
  for (final FileSystemEntity file
      in dir.listSync()..sort(
        (FileSystemEntity a, FileSystemEntity b) => a.path.compareTo(b.path),
      )) {
    if (file is! File || !file.path.endsWith('.json')) continue;
    if (measured && !_measured.contains(file.uri.pathSegments.last)) continue;
    final Object? parsed = jsonDecode(file.readAsStringSync());
    if (parsed is! Map<String, dynamic>) continue;
    concepts.addAll((parsed['concepts'] as List?) ?? const <Object?>[]);
    edges.addAll((parsed['edges'] as List?) ?? const <Object?>[]);
    exams.addAll((parsed['exams'] as List?) ?? const <Object?>[]);
  }
  return (concepts: concepts, edges: edges, exams: exams);
}

Territory _territory({bool measured = false}) {
  final ({List<Object?> concepts, List<Object?> edges, List<Object?> exams})
  bundle = _shipped(measured: measured);
  return Territory.from(
    concepts: bundle.concepts,
    edges: bundle.edges,
    exams: bundle.exams,
  );
}

void main() {
  setUpAll(loadShippedFonts);

  test('the shipped content makes a world with something in it', () {
    final Territory t = _territory();
    expect(t.isEmpty, isFalse);
    expect(t.places.length, greaterThan(200), reason: 'the shipped syllabus');
    expect(t.links, isNotEmpty);
    expect(t.regions.length, greaterThan(1));

    // Every place belongs to a district, every district to a region, and every
    // link to two places that exist. A dangling index is a crash on the first
    // paint rather than a wrong picture, so it is worth stating.
    for (final Place place in t.places) {
      expect(place.district, inInclusiveRange(0, t.districts.length - 1));
      expect(t.indexOf[place.id], isNotNull);
    }
    for (final District d in t.districts) {
      expect(d.region, inInclusiveRange(0, t.regions.length - 1));
      expect(d.places, isNotEmpty);
    }
    for (final Link l in t.links) {
      expect(l.from, inInclusiveRange(0, t.places.length - 1));
      expect(l.to, inInclusiveRange(0, t.places.length - 1));
    }

    // Every place appears in exactly one district's list.
    final Set<int> seen = <int>{};
    for (final District d in t.districts) {
      for (final int i in d.places) {
        expect(seen.add(i), isTrue, reason: '${t.places[i].id} placed twice');
      }
    }
    expect(seen.length, t.places.length, reason: 'nobody left off the map');
  });

  test('a prerequisite is always shallower than what stands on it', () {
    final Territory t = _territory();
    int checked = 0;
    for (final Link l in t.links) {
      if (l.kind != LinkKind.requires) continue;
      checked++;
      expect(
        t.places[l.from].depth,
        lessThan(t.places[l.to].depth),
        reason:
            '${t.places[l.from].id} is a prerequisite of ${t.places[l.to].id}, '
            'so it must sit closer to the middle of its district. A failure '
            'here means the edge direction was read the way the English reads '
            'rather than the way the core stores it.',
      );
    }
    expect(checked, greaterThan(100), reason: 'the shipped prerequisites');
    expect(t.maxDepth, greaterThan(1));
  });

  test('the layout is the same world twice', () {
    // The whole argument for a spatial map is that it can be remembered. A
    // layout that differs between two builds of the same content — because
    // something iterated a hash map, or sorted unstably — is a map that has to
    // be relearnt every launch, and nothing about the drawing would show it.
    final Territory a = _territory();
    final Territory b = _territory();
    final Chart one = Cartography.chart(a);
    final Chart two = Cartography.chart(b);

    expect(one.x.length, two.x.length);
    for (int i = 0; i < one.x.length; i++) {
      expect(one.x[i], two.x[i]);
      expect(one.y[i], two.y[i]);
      expect(one.x[i].isFinite, isTrue, reason: a.places[i].id);
      expect(one.y[i].isFinite, isTrue, reason: a.places[i].id);
    }
    expect(one.bounds, two.bounds);
    expect(one.bounds.width, greaterThan(0));

    final Starfield ha = Cartography.stars(a, one);
    final Starfield hb = Cartography.stars(b, two);
    for (int i = 0; i < ha.x.length; i++) {
      expect(ha.x[i], hb.x[i]);
      expect(ha.y[i], hb.y[i]);
      expect(ha.z[i], hb.z[i]);
      expect(ha.x[i].isFinite && ha.y[i].isFinite && ha.z[i].isFinite, isTrue);
    }
    expect(ha.halfWidth, greaterThan(0));
    expect(ha.halfHeight, greaterThan(0));
    expect(ha.halfDepth, greaterThan(0));
  });

  test('two districts never sit on top of one another', () {
    final Territory t = _territory();
    final Chart chart = Cartography.chart(t);
    for (int i = 0; i < t.districts.length; i++) {
      for (int j = i + 1; j < t.districts.length; j++) {
        final double apart =
            (chart.districtAt[i] - chart.districtAt[j]).distance;
        final double need = chart.districtRadius[i] + chart.districtRadius[j];
        expect(
          apart,
          greaterThan(need * 0.98),
          reason:
              '${t.districts[i].key} and ${t.districts[j].key} overlap, which '
              'draws as one blob nobody can read',
        );
      }
    }
  });

  test('every place lands inside its own district', () {
    final Territory t = _territory();
    final Chart chart = Cartography.chart(t);
    for (int i = 0; i < t.places.length; i++) {
      final int d = t.places[i].district;
      final double out = (chart.at(i) - chart.districtAt[d]).distance;
      expect(
        out,
        lessThanOrEqualTo(chart.districtRadius[d] + 0.5),
        reason: '${t.places[i].id} is outside ${t.districts[d].key}',
      );
    }
  });

  // ---- What ADR-0091 changed, held by numbers measured on the shipped
  // syllabus. Each bound sits between what the tree layout draws and what the
  // sunflower drew, so a change that quietly brings the old picture back
  // fails here rather than in somebody's eyes a month later. ----

  test('a place sits beside the thing it stands on', () {
    // The sunflower put a concept wherever its id sorted, so a prerequisite
    // was a chord across the district: a median of 71 world units. The tree
    // puts it outward from its foundation - about 43.
    final Territory t = _territory();
    final Chart chart = Cartography.chart(t);
    final List<double> lengths = <double>[
      for (final Link l in t.links)
        if (t.places[l.from].district == t.places[l.to].district)
          (chart.at(l.from) - chart.at(l.to)).distance,
    ]..sort();
    expect(lengths, isNotEmpty);
    expect(lengths[lengths.length ~/ 2], lessThan(55));
  });

  test('links inside a district rarely cross each other', () {
    // 649 crossings under the sunflower; about 150 as a tree. Each crossing is
    // a place where a reader following one road can take the wrong one.
    final Territory t = _territory();
    final Chart chart = Cartography.chart(t);
    final List<Link> inside = <Link>[
      for (final Link l in t.links)
        if (t.places[l.from].district == t.places[l.to].district) l,
    ];
    int crossings = 0;
    for (int i = 0; i < inside.length; i++) {
      for (int j = i + 1; j < inside.length; j++) {
        final Link a = inside[i];
        final Link b = inside[j];
        if (t.places[a.from].district != t.places[b.from].district) continue;
        if (_crosses(
          chart.at(a.from),
          chart.at(a.to),
          chart.at(b.from),
          chart.at(b.to),
        )) {
          crossings++;
        }
      }
    }
    // Per road inside a district: about one crossing in four roads, measured
    // at 460 places (153 of 608) and at 762 (215 of 865). The sunflower was
    // more than one per road.
    expect(crossings / inside.length, lessThan(250 / 608));
  });

  test('districts that share links are drawn near each other', () {
    // Packed by size alone, algebra landed wherever it fitted and its links to
    // arithmetic ran across the map: 35,000 world units of road between
    // districts in all. Pulled by their links, about 20,000.
    //
    // **Measured on the eight bundles it was calibrated on**, because what it
    // guards is the packing, and the career roadmaps (27 Sep 2026) link one
    // district into nearly every other: a hub no packing can put beside
    // everything, which lengthens the average road whatever the algorithm
    // does. See known-traps.
    final Territory t = _territory(measured: true);
    final Chart chart = Cartography.chart(t);
    double across = 0;
    for (final Link l in t.links) {
      if (t.places[l.from].district == t.places[l.to].district) continue;
      across += (chart.at(l.from) - chart.at(l.to)).distance;
    }
    expect(across, lessThan(27000));
  });

  test('no two places in a district are drawn on top of each other', () {
    final Territory t = _territory();
    final Chart chart = Cartography.chart(t);
    for (final District d in t.districts) {
      for (int i = 0; i < d.places.length; i++) {
        for (int j = i + 1; j < d.places.length; j++) {
          final double apart =
              (chart.at(d.places[i]) - chart.at(d.places[j])).distance;
          expect(
            apart,
            greaterThan(30),
            reason:
                '${t.places[d.places[i]].id} and ${t.places[d.places[j]].id}',
          );
        }
      }
    }
  });

  test('the world is not much larger than the sunflower drew it', () {
    // A radial tree is famously wasteful of area, and the first version of
    // this one drew the world three times the size. Chains curl, rings are
    // equal-area, and the pack stays compact; about 1.15x.
    // Per place, so it holds however large the syllabus grows: about 10,600
    // world units of ground each, measured at 460 and again at 762, and
    // 12,400 at 2,045 (25 Oct 2026, the Polymath shelf's hubs spreading the
    // pack a little). 1.4x still refuses the 3x the first version drew.
    final Territory t = _territory();
    final Chart chart = Cartography.chart(t);
    expect(
      chart.bounds.width * chart.bounds.height / t.places.length,
      lessThan(1612 * 2630 * 1.4 / 460),
    );
  });

  test("the reader's own topics are one district of their own, named", () {
    // ADR-0090: a topic the reader named is a concept like any other, so it
    // joins the map through the same door - and lands where no curator's
    // district is, under the one name on the map a curator did not write.
    final ({List<Object?> concepts, List<Object?> edges, List<Object?> exams})
    bundle = _shipped();
    final Territory t = Territory.from(
      concepts: <Object?>[
        ...bundle.concepts,
        <String, Object?>{'id': 'yours/topics/venn-k1', 'title': 'Venn'},
        <String, Object?>{'id': 'yours/topics/sets-k2', 'title': 'Sets'},
      ],
      edges: bundle.edges,
      exams: bundle.exams,
    );
    final District own = t.districts.firstWhere(
      (District d) => d.key == ownDistrict,
    );
    expect(own.places, hasLength(2));
    expect(own.name, 'Your own topics');
    expect(t.regions.map((Region r) => r.key), contains('yours'));
    final Chart chart = Cartography.chart(t);
    for (final int i in own.places) {
      expect(chart.x[i].isFinite && chart.y[i].isFinite, isTrue);
    }
  });

  test('depth grows outward from the middle of a district', () {
    // The single fact the picture claims and the only one a reader has to
    // learn: the centre of a cluster is where you start. If the sort ever comes
    // apart, the map keeps drawing and starts lying.
    final Territory t = _territory();
    final Chart chart = Cartography.chart(t);
    for (final District d in t.districts) {
      if (d.places.length < 4) continue;
      double innerDepth = 0;
      double outerDepth = 0;
      int inner = 0;
      int outer = 0;
      for (final int i in d.places) {
        final double r =
            (chart.at(i) -
                    chart.districtAt[d.region == -1 ? 0 : t.places[i].district])
                .distance;
        if (r < chart.districtRadius[t.places[i].district] * 0.5) {
          innerDepth += t.places[i].depth;
          inner++;
        } else {
          outerDepth += t.places[i].depth;
          outer++;
        }
      }
      if (inner == 0 || outer == 0) continue;
      expect(
        innerDepth / inner,
        lessThanOrEqualTo(outerDepth / outer),
        reason: '${d.key} has its foundations at the rim',
      );
    }
  });

  testWidgets('the map draws, and a tap on a place selects it', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Territory t = _territory();
    final CoreView view = _view(t);

    await tester.pumpWidget(_mount(Palette.dark, Atlas(view: view)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    expect(find.text('Atlas'), findsOneWidget);
    // The two lenses are a choice of two pills (ADR-0207), the one in front
    // filled - and said to a screen reader as chosen, not only drawn so.
    expect(find.text('Terrain'), findsOneWidget);
    expect(find.text('Stars'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Terrain')),
      isSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('Stars')),
      isSemantics(isSelected: false),
    );

    // Resting state: one door out of the map, named as the room it opens is
    // named (ADR-0207) - not a panel, since nothing is selected and a panel
    // is anchored to a star.
    expect(find.text(curiousTitle), findsOneWidget);
    expect(find.bySemanticsLabel(curiousTitle), findsOneWidget);

    // A tap in the middle lands on or near a place, because the world is framed
    // to fit and the middle of the world is dense. Whatever it hits, the screen
    // must not throw and must still be drawing afterwards.
    await tester.tapAt(const Offset(206, 440));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect(find.byType(Atlas), findsOneWidget);
  });

  testWidgets('the map names itself, for a reader who cannot see it', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _mount(Palette.light, Atlas(view: _view(_territory()))),
    );
    await tester.pump();
    expect(
      find.bySemanticsLabel(RegExp(r'^Map of \d+ concepts\. Choose List')),
      findsOneWidget,
    );
  });

  testWidgets('no name is drawn across a star the reader knows', (
    WidgetTester tester,
  ) async {
    // ADR-0091. Packing districts by their links put lit places close enough
    // that a name laid below one ran through the next - "Factors and
    // multiples" straight through Integers, which then lost its own name. The
    // camera caught it once, at one zoom; this holds at every one it is asked.
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Territory t = _territory();
    await tester.pumpWidget(_mount(Palette.light, Atlas(view: _view(t))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    final TerrainPainter painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint c) => c.painter)
        .whereType<TerrainPainter>()
        .first;

    // Closer, onto the lit knot, at each zoom where places are named - the
    // notable ones from 0.62, every one from 1.6. The camera is the screen's
    // own notifier; moving it is what a pinch does.
    final ValueNotifier<MapCamera> camera =
        painter.camera as ValueNotifier<MapCamera>;
    final int first = painter.placed
        .firstWhere(
          (({int place, Offset at, double r}) p) =>
              painter.data.heat[p.place] != Temperature.unlit.index,
        )
        .place;
    int placeNames = 0;
    for (final double zoom in <double>[0.8, 1.2, 1.7, 2.4]) {
      camera.value = camera.value.copyWith(
        origin: Offset(painter.chart.x[first], painter.chart.y[first]),
        zoom: zoom,
      );
      await tester.pump();
      _noNameCrossesALitPlace(painter);
      placeNames += painter.named
          .where((({int key, Rect box}) n) => n.key >= 0)
          .length;
    }
    expect(
      placeNames,
      greaterThan(0),
      reason: 'places were named, so the check had something to check',
    );
  });

  testWidgets('the panel sits just above the bar, and Close puts it away', (
    WidgetTester tester,
  ) async {
    // The owner's "pop-up and gap", 26 Sep 2026: the panel added the navbar's
    // height to a bottom inset the shell had already grown by the navbar, and
    // floated about seventy points above it with the map showing through.
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // What the shell hands a destination under a bar: the safe area and the
    // bar's own height, already added together.
    const double bar = 34 + 90;
    final Territory t = _territory();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(412, 915),
          padding: EdgeInsets.only(bottom: bar),
          viewPadding: EdgeInsets.only(bottom: bar),
        ),
        child: _mount(Palette.light, Atlas(view: _view(t))),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    bool found = false;
    for (double y = 140; y < 640 && !found; y += 18) {
      for (double x = 30; x < 390 && !found; x += 18) {
        await tester.tapAt(Offset(x, y));
        await tester.pump(const Duration(milliseconds: 600));
        found = find.text('Open').evaluate().isNotEmpty;
      }
    }
    expect(found, isTrue, reason: 'no star anywhere on the map was tappable');

    // The panel's foot is its Open button's, inside the card's own padding,
    // and the card sits 12 points above the bar.
    final double foot = tester.getBottomLeft(find.text('Open')).dy;
    final double gap = (915 - bar) - foot;
    expect(
      gap,
      lessThan(12 + 40),
      reason: 'the panel floats $gap pt above the bar',
    );
    expect(gap, greaterThan(12), reason: 'and never runs under it');

    await tester.tap(find.text('Close'));
    // Two frames: the cross-fade ends in the first, and the switcher lets go
    // of the outgoing panel in the next.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Open'), findsNothing);
    expect(find.text(curiousTitle), findsOneWidget, reason: 'the map is back');
  });

  testWidgets('a star opens a callout, and the callout is a way in', (
    WidgetTester tester,
  ) async {
    // **The interaction this lens exists for**, driven end to end: find a star,
    // open it, step into one of its neighbours, and walk back out. None of it
    // is reachable except through taps, and none of it is caught by a golden —
    // a callout that draws perfectly and whose rows do nothing photographs the
    // same as one that works.
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Territory t = _territory();
    await tester.pumpWidget(_mount(Palette.dark, Atlas(view: _view(t))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    // Hunt for a star rather than assuming where one landed: the layout is
    // deterministic but it is not this test's business to know it, and a test
    // that hardcodes a coordinate breaks every time the packing improves.
    bool found = false;
    for (double y = 140; y < 640 && !found; y += 18) {
      for (double x = 30; x < 390 && !found; x += 18) {
        await tester.tapAt(Offset(x, y));
        await tester.pump(const Duration(milliseconds: 600));
        found = find.text('Open').evaluate().isNotEmpty;
      }
    }
    expect(found, isTrue, reason: 'no star anywhere on the map was tappable');

    expect(
      find.text('Back'),
      findsNothing,
      reason: 'nowhere to go back to yet',
    );

    // Step into a neighbour. Whichever list it comes from, the callout has to
    // change to that concept and a way back has to appear.
    // A star with no neighbours at all is a legitimate concept and a useless
    // one to test against, so hunt on until one with a way out is found.
    Finder headings = find.text('Stands on');
    if (headings.evaluate().isEmpty) headings = find.text('Opens up');
    for (double y = 140; headings.evaluate().isEmpty && y < 640; y += 14) {
      for (double x = 30; headings.evaluate().isEmpty && x < 390; x += 14) {
        await tester.tapAt(Offset(x, y));
        await tester.pump(const Duration(milliseconds: 600));
        headings = find.text('Stands on');
        if (headings.evaluate().isEmpty) headings = find.text('Opens up');
      }
    }
    expect(headings, findsOneWidget, reason: 'no concept with a neighbour');

    // The row under the heading is the first step.
    final Offset heading = tester.getBottomLeft(headings);
    await tester.tapAt(Offset(206, heading.dy + 22));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text('Back'),
      findsOneWidget,
      reason: 'stepping into a neighbour must leave a way back',
    );
    expect(tester.takeException(), isNull);

    // And back out again. Two pumps: the first finishes the flight and the
    // cross-fade, the second lets the switcher drop the outgoing panel — which
    // still holds a `Back` of its own until it is gone.
    await tester.tap(find.text('Back'));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Back'), findsNothing, reason: 'the trail is empty again');
    expect(find.text('Open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the map survives 200% type on the narrow phone', (
    WidgetTester tester,
  ) async {
    // 360 is the width that breaks things, and 200% is where a fixed height
    // clips. The map itself never scales — it is a picture — but every word
    // over it does, and the toolbar has to keep fitting.
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: _mount(Palette.light, Atlas(view: _view(_territory()))),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('at 200% on the narrow phone the lenses step below the title', (
    WidgetTester tester,
  ) async {
    // The defect found 22 Sep 2026: *Atlas* wrapped to three lines and the
    // lens readout drew across the second. Since ADR-0207 the head is the
    // room's, and its rule is the same call: the title keeps its line and
    // the lenses take a row of their own when they do not fit beside it.
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: _mount(
          Palette.light,
          Atlas(view: _view(_territory()), onList: () {}),
        ),
      ),
    );
    await tester.pump();

    final Rect title = tester.getRect(find.text('Atlas'));
    final Rect terrain = tester.getRect(find.text('Terrain'));
    final Rect stars = tester.getRect(find.text('Stars'));
    for (final Rect r in <Rect>[terrain, stars]) {
      expect(
        title.overlaps(r),
        isFalse,
        reason: 'a lens is drawn across the title: $title vs $r',
      );
      expect(r.right, lessThanOrEqualTo(360), reason: 'cut at the edge: $r');
      expect(r.top, greaterThanOrEqualTo(title.bottom - 1));
    }
    // And the word is one word, not three lines of it.
    expect(
      title.height,
      lessThan(PaperType.sheet.fontSize! * 2 * 2),
      reason: '*Atlas* wrapped: ${title.height}',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('at ordinary size the title and the lenses share a line', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _mount(Palette.light, Atlas(view: _view(_territory()), onList: () {})),
    );
    await tester.pump();

    final Rect title = tester.getRect(find.text('Atlas'));
    final Rect terrain = tester.getRect(find.text('Terrain'));
    expect(
      terrain.top,
      lessThan(title.bottom),
      reason: 'the lenses left the title line',
    );
    // The title fills its `Expanded`, so its box ends where the lenses
    // begin.
    expect(terrain.left, greaterThanOrEqualTo(title.right));
    // ADR-0208: the arrow is the way to the list, so the map's head holds
    // no List and Map choice.
    expect(find.text('List'), findsNothing);
    expect(find.text('Map'), findsNothing);
  });

  testWidgets('in its room the Atlas has one head: one arrow, one name', (
    WidgetTester tester,
  ) async {
    // The owner's screenshot, 9 Dec 2026: the room's arrow, and under it a
    // second, display-size *Atlas* of the screen's own over a fade.
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(412, 915),
          padding: EdgeInsets.only(top: 40),
          viewPadding: EdgeInsets.only(top: 40),
        ),
        child: _mount(
          Palette.light,
          Room(
            title: 'Atlas',
            fill: true,
            child: AtlasHome(view: _view(_territory())),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    // The list first, with its Map; then the map, whose arrow says where it
    // goes.
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    expect(find.text('Atlas'), findsOneWidget);
    await tester.tap(find.text('Map'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.byType(Atlas), findsOneWidget);
    expect(find.bySemanticsLabel('Back to the list'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsNothing);
    expect(find.text('Atlas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('on the map the arrow goes back to the list, and so does back', (
    WidgetTester tester,
  ) async {
    // The owner, 9 Dec 2026 (ADR-0208): *"Once map is opened a small back
    // arrow next to atlas can to the work of getting back to list"*.
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    bool Function()? back;
    int left = 0;
    await tester.pumpWidget(
      _mount(
        Palette.light,
        RoomScope(
          back: () => left++,
          child: AtlasHome(view: _view(_territory())),
        ),
        claim: (bool Function() handler) => back = handler,
      ),
    );
    await tester.pump();
    expect(back, isNotNull, reason: 'the Atlas never heard system back');
    expect(back!(), isFalse, reason: 'on the list back leaves the room');

    await tester.tap(find.text('Map'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Back to the list'));
    await tester.pump();
    expect(find.byType(AtlasList), findsOneWidget, reason: 'the arrow');
    expect(left, 0, reason: 'the arrow left the room instead');

    await tester.tap(find.text('Map'));
    await tester.pump();
    expect(back!(), isTrue);
    await tester.pump();
    expect(find.byType(AtlasList), findsOneWidget, reason: 'system back');
    expect(left, 0);

    await tester.tap(find.bySemanticsLabel('Back'));
    expect(left, 1, reason: 'the list\'s arrow leaves the room');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the map is clipped, and nothing of it is under the clock', (
    WidgetTester tester,
  ) async {
    // I-86 and ADR-0207: the painter is given an infinite size, and with
    // nothing clipping it the map drew over the status bar and the head.
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const double clock = 40;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(412, 915),
          padding: EdgeInsets.only(top: clock),
          viewPadding: EdgeInsets.only(top: clock),
        ),
        child: _mount(
          Palette.dark,
          Room(
            title: 'Atlas',
            fill: true,
            child: Atlas(view: _view(_territory())),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    final Finder canvas = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is TerrainPainter,
    );
    expect(canvas, findsOneWidget);
    expect(
      find.ancestor(of: canvas, matching: find.byType(ClipRect)),
      findsWidgets,
      reason: 'nothing clips the map',
    );
    expect(
      tester.getRect(canvas).top,
      greaterThanOrEqualTo(clock),
      reason: 'the map starts under the clock',
    );
  });

  testWidgets('a long road is left off at rest and drawn when traced', (
    WidgetTester tester,
  ) async {
    // ADR-0207, after ADR-0091: drawn faint, the roads between far districts
    // were the scribble across the owner's screenshot.
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final Territory t = _territory();
    await tester.pumpWidget(_mount(Palette.light, Atlas(view: _view(t))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    TerrainPainter painter() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint c) => c.painter)
        .whereType<TerrainPainter>()
        .first;
    final Chart chart = painter().chart;
    Link? far;
    for (final Link l in t.links) {
      if (l.kind != LinkKind.requires) continue;
      final Offset a = Offset(chart.x[l.from], chart.y[l.from]);
      final Offset b = Offset(chart.x[l.to], chart.y[l.to]);
      if ((a - b).distance > farRoad) {
        far = l;
        break;
      }
    }
    expect(far, isNotNull, reason: 'the world has no long road to test');

    final ValueNotifier<MapCamera> camera =
        painter().camera as ValueNotifier<MapCamera>;
    final Offset from = Offset(chart.x[far!.from], chart.y[far.from]);
    final Offset to = Offset(chart.x[far.to], chart.y[far.to]);
    camera.value = camera.value.copyWith(
      origin: Offset.lerp(from, to, 0.5),
      zoom: 1,
    );
    await tester.pump();
    expect(painter().drewFar, isFalse, reason: 'a long road drawn at rest');

    // Trace it: bring one end to the middle and tap it.
    camera.value = camera.value.copyWith(origin: from, zoom: 1);
    await tester.pump();
    final ({int place, Offset at, double r}) spot = painter().placed.firstWhere(
      (({int place, Offset at, double r}) p) => p.place == far!.from,
    );
    await tester.tapAt(spot.at);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 100));
    expect(painter().drewFar, isTrue, reason: 'the traced road is not drawn');
  });

  testWidgets('switching to the stars keeps drawing', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _mount(Palette.dark, Atlas(view: _view(_territory()))),
    );
    await tester.pump();
    await tester.tap(find.text('Stars'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    expect(
      tester.getSemantics(find.text('Stars')),
      isSemantics(isSelected: true),
      reason: 'the choice moved',
    );
    expect(tester.takeException(), isNull);

    // A drag turns it, and the turn must not throw or leave the ticker stuck.
    await tester.drag(find.byType(Atlas), const Offset(-120, 20));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
  });
}

/// The chrome a destination is drawn inside, plus the one thing `WidgetsApp`
/// would have supplied and a bare `pumpWidget` does not.
/// The rule, checked against whatever the painter laid on its last frame.
void _noNameCrossesALitPlace(TerrainPainter painter) {
  final List<({int place, Offset at, double r})> known = painter.placed
      .where(
        (({int place, Offset at, double r}) p) =>
            painter.data.heat[p.place] != Temperature.unlit.index,
      )
      .toList();
  for (final ({int key, Rect box}) name in painter.named) {
    for (final ({int place, Offset at, double r}) pin in known) {
      expect(
        name.box.overlaps(Rect.fromCircle(center: pin.at, radius: pin.r)),
        isFalse,
        reason: 'name ${name.key} crosses lit place ${pin.place}',
      );
    }
  }
}

/// The Atlas under a shell that does nothing, because it is always under one:
/// a hunt that taps its way across the map lands on the callout's buttons too,
/// and *Open* opens a sheet through the shell. With a bigger
/// syllabus (28 Sep 2026) the stars moved and one of those taps began landing
/// there, which threw here and never could on a phone.
Widget _mount(
  Palette palette,
  Widget screen, {
  void Function(bool Function() handler)? claim,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Chrome(
    palette: palette,
    child: SettingsHost(
      child: ShellScope(
        go: (Dest _) {},
        pushSheet: (WidgetBuilder _) {},
        dismissTop: () => false,
        claimBack: claim ?? (bool Function() _) {},
        releaseBack: (bool Function() _) {},
        child: screen,
      ),
    ),
  ),
);

/// A view with a real world in it and a handful of lit places.
///
/// The temperatures are a literal core answer in the shape `brain_map_nodes`
/// returns, and the ids are real ids from the shipped bundle — so the join
/// between the two halves of the map is the join the app actually does.
CoreView _view(Territory t) {
  final List<String> lit = t.places
      .take(24)
      .map((Place p) => p.id)
      .toList(growable: false);
  final String nodes = jsonEncode(<Map<String, Object?>>[
    for (int i = 0; i < lit.length; i++)
      <String, Object?>{
        'id': lit[i],
        'state': const <String>[
          'seen',
          'encoded',
          'mastered',
          'cooling',
        ][i % 4],
        'recall': 0.3 + 0.6 * (i / math.max(1, lit.length)),
      },
  ]);

  return CoreView(
    today: TodayView.parse('{}'),
    exams: const <ExamStanding>[],
    nodes: MapNode.parseAll(nodes),
    roadmap: RoadmapView.parse('{}'),
    ladder: const <LadderRung>[],
    titles: <String, String>{
      for (final Place p in t.places) p.id: _title(p.id),
    },
    routine: RoutineView.parse('{}'),
    kept: null,
    checkIn: null,
    outlook: null,
    opCount: 0,
    library: LibraryView.parse('{}'),
    examNames: const <String, String>{},
    examGroups: const <String, String>{},
    territory: t,
  );
}

/// A stand-in title. The app reads the core's lexicon; the shape is what
/// matters here, not the words.
String _title(String id) {
  final String last = id.split('/').last.replaceAll('-', ' ');
  return last.isEmpty ? id : last[0].toUpperCase() + last.substring(1);
}

/// Whether two segments cross at a point inside both. Segments that share an
/// end - two roads out of one town - do not cross.
bool _crosses(Offset a, Offset b, Offset c, Offset d) {
  if (a == c || a == d || b == c || b == d) return false;
  double side(Offset p, Offset q, Offset r) =>
      (q.dx - p.dx) * (r.dy - p.dy) - (q.dy - p.dy) * (r.dx - p.dx);
  return (side(a, b, c) > 0) != (side(a, b, d) > 0) &&
      (side(c, d, a) > 0) != (side(c, d, b) > 0);
}
