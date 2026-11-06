/// The doors' tiles (ADR-0155): a soft tint, the mark a deeper shade of it.
library;

import 'package:constellation/design/hue.dart';
import 'package:constellation/design/tokens.dart';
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
  test('the mark holds 3:1 on its tint, by day and by night', () {
    for (final (Palette ground, bool dark) in <(Palette, bool)>[
      (Palette.light, false),
      (Palette.dark, true),
      (Palette.dusk, true),
    ]) {
      for (final Hue h in Hue.values) {
        // The tint as it lands on the ground under it.
        final Color well = Color.alphaBlend(
          HueTile.well(h, dark: dark),
          ground.ground,
        );
        expect(
          _contrast(HueTile.mark(h, dark: dark), well),
          greaterThanOrEqualTo(3.0),
          reason: '${h.name} on ${dark ? 'a dark' : 'the light'} ground',
        );
      }
    }
  });

  test('the tint is a whisper: never louder than a fifth of the colour by day',
      () {
    for (final Hue h in Hue.values) {
      expect(HueTile.well(h, dark: false).a, lessThanOrEqualTo(0.2));
    }
  });
}
