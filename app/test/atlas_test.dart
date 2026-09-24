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
import 'package:constellation/design/tokens.dart';
import 'package:constellation/design/type.dart';
import 'package:constellation/screens/atlas.dart';
import 'package:constellation/shell/prefs.dart';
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
({List<Object?> concepts, List<Object?> edges, List<Object?> exams})
_shipped() {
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
    final Object? parsed = jsonDecode(file.readAsStringSync());
    if (parsed is! Map<String, dynamic>) continue;
    concepts.addAll((parsed['concepts'] as List?) ?? const <Object?>[]);
    edges.addAll((parsed['edges'] as List?) ?? const <Object?>[]);
    exams.addAll((parsed['exams'] as List?) ?? const <Object?>[]);
  }
  return (concepts: concepts, edges: edges, exams: exams);
}

Territory _territory() {
  final ({List<Object?> concepts, List<Object?> edges, List<Object?> exams})
  bundle = _shipped();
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
    // The switch names both lenses, the one in front in ink (ADR-0058), and
    // says in words which one is showing.
    expect(find.textContaining('TERRAIN'), findsOneWidget);
    expect(find.textContaining('STARS'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Showing terrain. Switch to stars'),
      findsOneWidget,
    );

    // Resting state: the two doors out of the map, and they are **lettering
    // rather than a panel**. The callout's glass is anchored to a star by a
    // leader line, and with nothing selected there is no star - so a panel
    // there was a tray at the bottom of the screen above a navbar that is also
    // a tray. On a map, chrome is type, which is what the lens switch above
    // already is.
    expect(find.text('CURIOUS'), findsOneWidget);
    expect(find.text('What no syllabus claims'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Curious. What no syllabus claims'),
      findsOneWidget,
      reason: 'the reader of a screen reader gets the sentence, not the caps',
    );

    // A tap in the middle lands on or near a place, because the world is framed
    // to fit and the middle of the world is dense. Whatever it hits, the screen
    // must not throw and must still be drawing afterwards.
    await tester.tapAt(const Offset(206, 440));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect(find.byType(Atlas), findsOneWidget);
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
        found = find.text('Everything about this').evaluate().isNotEmpty;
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
    Finder headings = find.text('STANDS ON');
    if (headings.evaluate().isEmpty) headings = find.text('OPENS UP');
    for (double y = 140; headings.evaluate().isEmpty && y < 640; y += 14) {
      for (double x = 30; headings.evaluate().isEmpty && x < 390; x += 14) {
        await tester.tapAt(Offset(x, y));
        await tester.pump(const Duration(milliseconds: 600));
        headings = find.text('STANDS ON');
        if (headings.evaluate().isEmpty) headings = find.text('OPENS UP');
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
    expect(find.text('Everything about this'), findsOneWidget);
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

  testWidgets(
    'at 200% on the narrow phone the lens switch steps below the title',
    (WidgetTester tester) async {
      // The defect found 22 Sep 2026 and left as a design call: *Atlas* wrapped
      // to three lines and TERRAIN · STARS drew across the second. The call is
      // that the title keeps its size and the switch takes its own line.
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

      final Rect title = tester.getRect(find.text('Atlas'));
      final Rect lenses = tester.getRect(
        find.bySemanticsLabel('Showing terrain. Switch to stars'),
      );
      expect(
        title.overlaps(lenses),
        isFalse,
        reason: 'the switch is drawn across the title: $title vs $lenses',
      );
      expect(lenses.top, greaterThanOrEqualTo(title.bottom - 1));
      // And the word is one word again, not three lines of it.
      expect(
        title.height,
        lessThan(
          Typo.hero(tester.element(find.text('Atlas'))).fontSize! * 2 * 2,
        ),
        reason: '*Atlas* wrapped: ${title.height}',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('at ordinary size the title and the switch still share a line', (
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

    final Rect title = tester.getRect(find.text('Atlas'));
    final Rect lenses = tester.getRect(
      find.bySemanticsLabel('Showing terrain. Switch to stars'),
    );
    expect(
      lenses.top,
      lessThan(title.bottom),
      reason: 'the switch left the title line',
    );
    // The title fills its `Expanded`, so its box ends exactly where the switch
    // begins.
    expect(lenses.left, greaterThanOrEqualTo(title.right));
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
    await tester.tap(find.textContaining('STARS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    expect(
      find.bySemanticsLabel('Showing stars. Switch to terrain'),
      findsOneWidget,
      reason: 'the switch flipped',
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
Widget _mount(Palette palette, Widget screen) => Directionality(
  textDirection: TextDirection.ltr,
  child: Chrome(
    palette: palette,
    child: SettingsHost(child: screen),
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
