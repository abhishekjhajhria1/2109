/// The doors' tiles (ADR-0156): ink on the app's own well, in every theme.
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
  test('the mark holds 4.5:1 on its well in Dawn, Night and Dusk', () {
    for (final Palette p in <Palette>[
      Palette.light,
      Palette.dark,
      Palette.dusk,
    ]) {
      expect(
        _contrast(HueTile.mark(p), HueTile.well(p)),
        greaterThanOrEqualTo(4.5),
      );
    }
  });
}
