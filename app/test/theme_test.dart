/// The two themes, and the control that chooses between them (ADR-0098,
/// ADR-0205).
///
/// Dusk went with ADR-0205 (one look, light and dark): what is pinned here is
/// that a reader who chose it opens in Dark, that every theme's words are
/// readable on its own ground, and that the picker can still be read at 200%
/// on the narrowest phone.
library;

import 'dart:math' as math;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// WCAG relative luminance.
double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final double x = _luminance(a);
  final double y = _luminance(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

Future<void> _mountPicker(WidgetTester tester, double scale) async {
  tester.view
    ..physicalSize = const Size(360, 400)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 400),
        textScaler: TextScaler.linear(scale),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.dark,
          child: const SettingsHost(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Align(
                alignment: Alignment.topCenter,
                child: ThemePicker(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(loadShippedFonts);

  test('a reader who chose Dusk opens in Dark, and Automatic follows the '
      'phone', () {
    // ADR-0205: Dusk is gone. A settings file that says it opens as Dark,
    // in both looks, and is written back as Dark.
    final Settings dusk = Settings.fromJson('{"theme":"dusk"}');
    expect(dusk.theme, ThemeChoice.dark);
    expect(dusk.paletteFor(Brightness.light), same(Palette.dark));
    expect(dusk.paperFor(Brightness.light).isDark, isTrue);
    expect(Settings.fromJson(dusk.toJson()).theme, ThemeChoice.dark);
    expect(ThemeChoice.values.map((ThemeChoice t) => t.label), <String>[
      'Automatic',
      'Light',
      'Dark',
    ]);

    const Settings auto = Settings();
    expect(auto.paletteFor(Brightness.light), same(Palette.light));
    expect(auto.paletteFor(Brightness.dark), same(Palette.dark));

    // An older build's file, and a word this build does not know, are both
    // Automatic rather than an error.
    expect(Settings.fromJson('{"theme":"sepia"}').theme, ThemeChoice.system);
  });

  test('every theme keeps its words readable on its own ground', () {
    for (final (String name, Palette p) in <(String, Palette)>[
      ('light', Palette.light),
      ('dark', Palette.dark),
    ]) {
      for (final Color under in <Color>[p.ground, p.surface]) {
        expect(
          _contrast(p.ink, under),
          greaterThanOrEqualTo(7),
          reason: '$name: body copy',
        );
        expect(
          _contrast(p.inkSoft, under),
          greaterThanOrEqualTo(4.5),
          reason: '$name: a subline is still a sentence',
        );
        // ADR-0118: the faint grey was 2.85-4.47:1 in every theme and coloured
        // whole sentences. It is a caption, and a caption is still read.
        expect(
          _contrast(p.inkFaint, under),
          greaterThanOrEqualTo(4.5),
          reason: '$name: a caption is still read',
        );
        // "Not started" is most of a new reader's screen; at 1.5:1 it was not
        // there at all.
        expect(
          _contrast(p.unlit, under),
          greaterThanOrEqualTo(3),
          reason: '$name: a not-started mark',
        );
        expect(
          _contrast(p.accent, under),
          greaterThanOrEqualTo(4.5),
          reason: '$name: the action colour, as a link',
        );
        // A temperature is a mark, not a sentence, and it always travels with
        // its word (I-35) - so the bar is the one for graphics.
        for (final Temperature t in Temperature.values) {
          if (t == Temperature.unlit) continue;
          expect(
            _contrast(p.of(t), under),
            greaterThanOrEqualTo(3),
            reason: '$name: ${t.word}',
          );
        }
      }
    }
  });

  test('the words on an action are readable on the action', () {
    for (final Palette p in <Palette>[Palette.light, Palette.dark]) {
      expect(_contrast(p.onAccent, p.accent), greaterThanOrEqualTo(4.5));
    }
  });

  test('more known reads as more ink on paper and more light at night', () {
    // ADR-0118: ordered by lightness, so a reader who cannot tell the hues
    // apart - or who sees the screen in greyscale - still gets the order.
    double l(Color c) => _luminance(c);
    final Palette paper = Palette.light;
    expect(l(paper.seen), greaterThan(l(paper.encoded)));
    expect(l(paper.encoded), greaterThan(l(paper.mastered)));
    final Palette night = Palette.dark;
    expect(l(night.seen), lessThan(l(night.encoded)));
    expect(l(night.encoded), lessThan(l(night.mastered)));
  });

  test('the old palette draws the paper look\'s colours (ADR-0205)', () {
    // The bridge: a screen still drawn from Palette sits beside a paper one
    // without a seam, and nothing is indigo any more.
    expect(Palette.light.ground, const Color(0xFFFAF8F4));
    expect(Palette.light.surface, const Color(0xFFFFFFFF));
    expect(Palette.dark.ground, const Color(0xFF1A1917));
    expect(Palette.dark.surface, const Color(0xFF25231F));
    for (final Palette p in <Palette>[Palette.light, Palette.dark]) {
      expect(p.accent, p.ink, reason: 'an action is ink, as in paper');
      expect(p.orbs, isEmpty, reason: 'no orbs (dec-one-new-look)');
    }
  });

  test('a change of theme turns through the colours between (ADR-0179)', () {
    expect(
      identical(Palette.lerp(Palette.light, Palette.dark, 0), Palette.light),
      isTrue,
    );
    expect(
      identical(Palette.lerp(Palette.light, Palette.dark, 1), Palette.dark),
      isTrue,
    );
    final Palette half = Palette.lerp(Palette.light, Palette.dark, 0.5);
    final double mid = _luminance(half.ground);
    expect(mid, lessThan(_luminance(Palette.light.ground)));
    expect(mid, greaterThan(_luminance(Palette.dark.ground)));
    expect(Palette.lerp(Palette.light, Palette.dark, 0.4).isDark, isFalse);
    expect(Palette.lerp(Palette.light, Palette.dark, 0.6).isDark, isTrue);
  });

  testWidgets('the three choices share one row of pictures at ordinary size', (
    WidgetTester tester,
  ) async {
    await _mountPicker(tester, 1.0);
    final double y = tester.getCenter(find.text('Automatic')).dy;
    for (final String word in <String>['Light', 'Dark']) {
      expect(tester.getCenter(find.text(word)).dy, y, reason: word);
    }
  });

  testWidgets(
    'at 200% on the narrow phone they go two to a row, and every word is whole',
    (WidgetTester tester) async {
      // Three pictures leave about ninety-seven points a name here;
      // *Automatic* at 200% needs more, and on one row it would come out as
      // *Autom…* (ADR-0179: the pictures go two by two instead).
      await _mountPicker(tester, 2.0);
      final List<String> words = <String>['Automatic', 'Light', 'Dark'];
      for (final String word in words) {
        final RenderParagraph text = tester.renderObject(find.text(word));
        expect(
          text.didExceedMaxLines,
          isFalse,
          reason: '$word is cut off at 200%',
        );
      }
      final double top = tester.getCenter(find.text('Automatic')).dy;
      expect(tester.getCenter(find.text('Light')).dy, top, reason: 'a pair');
      expect(
        tester.getCenter(find.text('Dark')).dy,
        greaterThan(top),
        reason: 'the second row below',
      );

      // And the choice still works from the second row.
      await tester.tap(find.text('Dark'));
      await tester.pump(const Duration(milliseconds: 400));
      final BuildContext context = tester.element(find.byType(ThemePicker));
      expect(SettingsHost.of(context).theme, ThemeChoice.dark);
    },
  );
}
