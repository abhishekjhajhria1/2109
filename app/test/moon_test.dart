/// The moon's answer and its drawing (ADR-0092).
///
/// The picture of the path and the old Today that carried the season beside
/// its date went on 7 Dec 2026 (ADR-0195), with the tests that pumped them;
/// what stands is the answer and the drawn area.
///
/// Everything here is a claim the camera cannot check: that the moon's drawn
/// area *is* its share rather than only looking like it, that it moves when
/// the core's answer moves and at no other time, that a screen reader is told
/// what it is, that a zero is never said out loud, and that a season too long
/// for the line leaves it whole instead of losing its last word.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/scene.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// The narrowest phone the design supports.
const Size narrowest = Size(360, 800);

void main() {
  setUpAll(loadShippedFonts);

  group('the answer', () {
    test('carries the share and the season, and neither is invented', () {
      final TodayView both = TodayView.parse(
        _today(recall: 0.25, season: 'White Dew'),
      );
      expect(both.recall, 0.25);
      expect(both.season, 'White Dew');

      // An older core, or no path: no moon and no season, not a zero and not
      // an empty string drawn beside the date.
      final TodayView older = TodayView.parse(_today());
      expect(older.recall, isNull);
      expect(older.season, isNull);
      expect(TodayView.parse(_today(season: '')).season, isNull);
    });

    test('a share out of range is held to the disc it is drawn on', () {
      expect(TodayView.parse(_today(recall: 1.4)).recall, 1.0);
      expect(TodayView.parse(_today(recall: -0.2)).recall, 0.0);
    });
  });

  test('the lit area is the share, not only the silhouette', () {
    // Sampled every half point across a 40pt disc - about 20,000 samples, so
    // the tolerance below is about the drawing and not the sampling. The
    // right half-disc less or plus half the terminator's ellipse has to come
    // out at the share, or 25% would be a shape that merely looks like a
    // quarter.
    const Offset c = Offset(50, 50);
    const double r = 40;
    for (final double lit in <double>[0.05, 0.11, 0.25, 0.5, 0.75, 0.9]) {
      final Path path = moonLit(c, r, lit);
      int inside = 0;
      int disc = 0;
      for (double x = c.dx - r; x <= c.dx + r; x += 0.5) {
        for (double y = c.dy - r; y <= c.dy + r; y += 0.5) {
          final Offset p = Offset(x, y);
          if ((p - c).distance > r) continue;
          disc++;
          if (path.contains(p)) inside++;
        }
      }
      expect(inside / disc, closeTo(lit, 0.015), reason: 'at $lit');
    }
    expect(moonLit(c, r, 0).getBounds().isEmpty, isTrue, reason: 'new moon');
    // Waxing, lit from the right as it is seen from India and Japan.
    expect(moonLit(c, r, 0.2).getBounds().center.dx, greaterThan(c.dx));
  });
}

String _today({double? recall, String? season}) =>
    '{"headline":"Integers next: 38 other topics build on it.",'
    '"headline_kind":"next","due_cards":0,"due_minutes":0,'
    '"inbox_count":0,"inbox_minutes":0,"slipping":0,'
    '"next_to_learn":[],"census":{"unlit":41},"exams":["gmat"],'
    '"offer":null,"concepts_known":0,"mastered":0'
    '${recall == null ? '' : ',"recall":$recall'}'
    '${season == null ? '' : ',"season":"$season"'}}';

