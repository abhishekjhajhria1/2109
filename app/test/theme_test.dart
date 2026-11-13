/// The three themes, and the control that chooses between them (ADR-0098).
///
/// Dusk is a palette nothing else exercises: the camera shoots light and dark,
/// and `Automatic` can never land on it because a phone only ever says one or
/// the other. So what it has to hold is pinned here - that it survives a
/// restart, that the system never picks it, that its words are readable on its
/// own ground, and that the picker offering four options can still be read at
/// 200% on the narrowest phone.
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
          palette: Palette.dusk,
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

  test('dusk survives a restart, and Automatic never chooses it', () {
    const Settings chosen = Settings(theme: ThemeChoice.dusk);
    final Settings back = Settings.fromJson(chosen.toJson());
    expect(back.theme, ThemeChoice.dusk);
    expect(back.paletteFor(Brightness.light), same(Palette.dusk));
    expect(back.paletteFor(Brightness.dark), same(Palette.dusk));

    // The phone says light or dark and nothing between, so a reader who never
    // chose Dusk never gets it.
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
      ('dusk', Palette.dusk),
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
    for (final Palette p in <Palette>[
      Palette.light,
      Palette.dusk,
      Palette.dark,
    ]) {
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
    for (final Palette night in <Palette>[Palette.dusk, Palette.dark]) {
      expect(l(night.seen), lessThan(l(night.encoded)));
      expect(l(night.encoded), lessThan(l(night.mastered)));
    }
  });

  test('dusk narrows the range: softer than night at both ends', () {
    // The design book's whole argument for the theme. If Dusk ever ends up
    // with night's black or paper's white, it is one of those two again.
    expect(
      _contrast(Palette.dusk.ink, Palette.dusk.ground),
      lessThan(_contrast(Palette.dark.ink, Palette.dark.ground)),
    );
    // Night is itself warm charcoal since ADR-0118, not black; dusk sits
    // above it.
    expect(
      _luminance(Palette.dusk.ground),
      greaterThan(_luminance(Palette.dark.ground) * 1.4),
      reason: 'lifted off night',
    );
    expect(Palette.dusk.glow, 0.5, reason: 'the stars have begun to glow');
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

  test('dusk is of the cool family now, not the warm paper (ADR-0179)', () {
    final Color g = Palette.dusk.ground;
    expect(g.b, greaterThan(g.r), reason: 'a slate, blue over red');
  });

  testWidgets('four themes share one row of pictures at ordinary size', (
    WidgetTester tester,
  ) async {
    await _mountPicker(tester, 1.0);
    final double y = tester.getCenter(find.text('Automatic')).dy;
    for (final String word in <String>['Light', 'Dusk', 'Dark']) {
      expect(tester.getCenter(find.text(word)).dy, y, reason: word);
    }
  });

  testWidgets(
    'at 200% on the narrow phone they go two by two, and every word is whole',
    (WidgetTester tester) async {
      // Four pictures leave about seventy points a name here; *Automatic* at
      // 200% needs more, and on one row it would come out as *Autom…*
      // (ADR-0179: the pictures go two by two instead).
      await _mountPicker(tester, 2.0);
      final List<String> words = <String>['Automatic', 'Light', 'Dusk', 'Dark'];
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
        tester.getCenter(find.text('Dusk')).dy,
        greaterThan(top),
        reason: 'the second pair below',
      );

      // And the choice still works from the second row.
      await tester.tap(find.text('Dusk'));
      await tester.pump(const Duration(milliseconds: 400));
      final BuildContext context = tester.element(find.byType(ThemePicker));
      expect(SettingsHost.of(context).theme, ThemeChoice.dusk);
    },
  );
}
