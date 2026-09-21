/// What the map draws at what scale, and the numbers that decide it.
///
/// A map that draws everything at every scale is not a map, it is a plot. The
/// shipped world is **460 places and 672 links in a world 1,612 by 2,630 units
/// across**, which fits a phone at zoom **0.24** — while a place does not put
/// its own name on the map until **0.62**. Every road was drawn at every zoom,
/// at a stroke floored at 0.9 screen points, so the opening view was 672
/// hairlines over 460 specks a couple of pixels apart. The eye reads the mesh,
/// calls it random, and never sees the land underneath.
///
/// Nothing caught it. It is not an exception, not a layout overflow, and not
/// visible in a golden of a screen at one scale — it is a drawing that is
/// correct at one zoom and noise at another, which only a person holding the
/// phone or a test about *scale* can see. This is that test.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/territory.dart';
import 'package:constellation/design/cartography.dart';
import 'package:constellation/design/lenses.dart';
import 'package:flutter_test/flutter_test.dart';

/// The whole authored syllabus.
///
/// **`../content`, not `content/`** (ADR-0082). The APK carries one seed
/// bundle now and the other seven arrive from the content site, so the
/// directory Flutter packages is no longer the syllabus — it is the floor.
/// What this file is about is the *syllabus*: the graph a reader ends up
/// with once they have followed the paths they chose. That is `content/` at
/// the repo root, which is also exactly what the site publishes, so this
/// still cannot drift away from what a phone gets.
Territory _shipped() {
  final List<Object?> concepts = <Object?>[];
  final List<Object?> edges = <Object?>[];
  final List<Object?> exams = <Object?>[];
  final Directory dir = Directory('../content');
  if (!dir.existsSync()) {
    throw StateError('no ../content — run the suite from app/');
  }
  for (final FileSystemEntity file in dir.listSync()) {
    if (file is! File || !file.path.endsWith('.json')) continue;
    final Object? parsed = jsonDecode(file.readAsStringSync());
    if (parsed is! Map<String, dynamic>) continue;
    concepts.addAll((parsed['concepts'] as List?) ?? const <Object?>[]);
    edges.addAll((parsed['edges'] as List?) ?? const <Object?>[]);
    exams.addAll((parsed['exams'] as List?) ?? const <Object?>[]);
  }
  return Territory.from(concepts: concepts, edges: edges, exams: exams);
}

void main() {
  group('the world this has to draw', () {
    late Territory t;
    late Chart chart;

    setUpAll(() {
      t = _shipped();
      chart = Cartography.chart(t);
    });

    test('is big enough that drawing all of it at once is a texture', () {
      // Not an assertion about taste. These are the numbers the thresholds
      // below are derived from, and if the syllabus grows past them the
      // derivation needs looking at again rather than silently going on.
      expect(t.places.length, greaterThan(400));
      expect(t.links.length, greaterThan(600));

      // The whole world, fitted to a 412-point phone.
      final double fit = 412 / chart.bounds.width * 0.94;
      expect(
        fit,
        lessThan(0.3),
        reason:
            'the opening zoom on a phone with nothing lit — if this ever rises '
            'above the road threshold the reasoning below stops holding',
      );
    });

    test('a place is a speck at that scale, which is why names wait', () {
      // 460 places over a world 1,612 wide, at 0.24, is a dot every couple of
      // points. Nothing can be labelled there and nothing should be.
      final double fit = 412 / chart.bounds.width * 0.94;
      final double acrossOnScreen = chart.bounds.width * fit;
      expect(acrossOnScreen, lessThan(412 + 1));
      expect(
        acrossOnScreen / t.places.length,
        lessThan(2.0),
        reason: 'points of screen per place, across',
      );
    });
  });

  group('roads generalise', () {
    test('the opening view of the whole world has none at all', () {
      // The one that matters. A map at 1:1,000,000 does not draw footpaths.
      expect(TerrainPainter.roadPresence(0.24), 0.0);
      expect(TerrainPainter.roadPresence(0.16), 0.0, reason: 'the zoom floor');
      expect(TerrainPainter.roadPresence(0.30), 0.0, reason: 'the threshold');
    });

    test('they arrive on the way down rather than switching on', () {
      // A hard switch at a zoom boundary reads as a glitch during a pinch,
      // which is the one gesture this screen is built around.
      final double half = TerrainPainter.roadPresence(0.46);
      expect(half, greaterThan(0.4));
      expect(half, lessThan(0.6));

      // Monotonic across the band, so a pinch never makes the map busier and
      // then quieter again.
      double last = -1;
      for (double z = 0.16; z <= 1.2; z += 0.02) {
        final double now = TerrainPainter.roadPresence(z);
        expect(now, greaterThanOrEqualTo(last));
        last = now;
      }
    });

    test('and are whole by the time places name themselves', () {
      // The two thresholds are tied together on purpose: a reader close enough
      // to read a name has stopped surveying and started following something.
      expect(TerrainPainter.roadPresence(0.62), 1.0);
      expect(TerrainPainter.roadPresence(1.0), 1.0);
      expect(TerrainPainter.roadPresence(3.4), 1.0, reason: 'the zoom ceiling');
    });

    test('it is a fraction, never a negative or a number over one', () {
      // It multiplies an alpha. A value outside 0..1 is either an invisible
      // road or an assertion in the engine, and both arrive far from here.
      for (final double z in <double>[-5, 0, 0.29, 0.31, 0.61, 0.63, 99]) {
        final double at = TerrainPainter.roadPresence(z);
        expect(at, greaterThanOrEqualTo(0.0));
        expect(at, lessThanOrEqualTo(1.0));
      }
    });
  });
}
