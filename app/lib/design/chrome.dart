/// The chrome every screen is drawn inside, defined once.
///
/// The app installs it at the root and the camera installs it around a single
/// screen, so a photograph is taken under exactly the conditions the reader
/// gets. A test harness that builds its own wrapper is a test harness that
/// measures a different app — most often a differently-scaled one, which is the
/// only kind of layout bug that matters here.
library;

import 'package:flutter/cupertino.dart' show CupertinoTheme, CupertinoThemeData;
import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'skin.dart';
import 'tokens.dart';
import 'type.dart';

/// Palette, clamped text scaling, the default text style, and one scroll feel.
class Chrome extends StatelessWidget {
  const Chrome({super.key, required this.palette, required this.child});

  /// Light or dark.
  final Palette palette;

  /// The app, or one screen.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Skin(
      palette: palette,
      child: MediaQuery.withClampedTextScaling(
        // Clamped, never disabled. `withNoTextScaling` makes Dynamic Type and
        // Android's font-size setting do nothing at all, and it is invisible
        // unless somebody changes the setting.
        minScaleFactor: 0.85,
        maxScaleFactor: 2.0,
        child: DefaultTextStyle(
          style: Typo.body.copyWith(color: palette.ink),
          // **The text selection handles in ink** (ADR-0205). They are the
          // Cupertino handles, which take the Cupertino theme's primary
          // colour, and with no theme that is iOS blue - the one colour on
          // a selected word that meant nothing here.
          child: CupertinoTheme(
            data: CupertinoThemeData(
              primaryColor: palette.ink,
              brightness: palette.isDark ? Brightness.dark : Brightness.light,
            ),
            child: ScrollConfiguration(
              behavior: const OneScroll(),
              child: ColoredBox(color: palette.ground, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// [Chrome] that turns from one palette to the next (ADR-0179) instead of
/// snapping, so choosing a theme is felt as the room changing light. The
/// app's root only: the camera and the tests draw [Chrome] with a fixed
/// palette and nothing to turn.
///
/// A cross-fade of colour, not travel, so it stays under Reduce Motion -
/// shorter, because the state change is what must stay legible.
class AnimatedChrome extends StatelessWidget {
  const AnimatedChrome({super.key, required this.palette, required this.child});

  final Palette palette;
  final Widget child;

  /// How long the room takes to change light.
  static const Duration turn = Duration(milliseconds: 420);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Palette>(
    tween: _PaletteTween(end: palette),
    duration: reduced(context) ? const Duration(milliseconds: 160) : turn,
    curve: ease,
    builder: (BuildContext context, Palette p, Widget? child) =>
        Chrome(palette: p, child: child!),
    child: child,
  );
}

class _PaletteTween extends Tween<Palette> {
  _PaletteTween({super.end});

  @override
  Palette lerp(double t) => Palette.lerp(begin ?? end!, end!, t);
}
