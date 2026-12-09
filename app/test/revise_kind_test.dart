/// A course's revision block (ADR-0201) is study on the page: the same tint
/// and the same word as a block of the path, in every theme, and never the
/// untinted row an unknown kind falls to.
library;

import 'package:constellation/design/atmosphere.dart';
import 'package:constellation/design/skin.dart';
import 'package:constellation/design/tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (String name, Palette palette) in <(String, Palette)>[
    ('light', Palette.light),
    ('dark', Palette.dark),
    ('dusk', Palette.dusk),
  ]) {
    testWidgets('revision is drawn as study on $name', (WidgetTester t) async {
      late BuildContext seen;
      await t.pumpWidget(
        Skin(
          palette: palette,
          child: Builder(
            builder: (BuildContext c) {
              seen = c;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(kindTint(seen, 'revise'), isNotNull);
      expect(kindTint(seen, 'revise'), kindTint(seen, 'learn'));
    });
  }

  test('revision is called study', () {
    expect(kindWord('revise'), 'Study');
    expect(kindWord('revise'), kindWord('learn'));
  });
}
