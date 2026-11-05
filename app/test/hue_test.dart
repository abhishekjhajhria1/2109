/// The coloured tiles (ADR-0154): a white mark holds on every hue.
library;

import 'package:constellation/design/hue.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('a white mark is 3:1 or better against the deep end of every hue', () {
    for (final Hue h in Hue.values) {
      expect(
        _contrast(const Color(0xFFFFFFFF), h.deep),
        greaterThanOrEqualTo(3.0),
        reason: '${h.name} is too light to hold a white mark',
      );
    }
  });

  test('every hue runs from lighter to deeper, the light from the top left', () {
    for (final Hue h in Hue.values) {
      expect(
        h.light.computeLuminance(),
        greaterThan(h.deep.computeLuminance()),
        reason: h.name,
      );
    }
  });
}
