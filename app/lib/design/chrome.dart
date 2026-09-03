/// The chrome every screen is drawn inside, defined once.
///
/// The app installs it at the root and the camera installs it around a single
/// screen, so a photograph is taken under exactly the conditions the reader
/// gets. A test harness that builds its own wrapper is a test harness that
/// measures a different app — most often a differently-scaled one, which is the
/// only kind of layout bug that matters here.
library;

import 'package:flutter/widgets.dart';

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
          child: ScrollConfiguration(
            behavior: const OneScroll(),
            child: ColoredBox(color: palette.ground, child: child),
          ),
        ),
      ),
    );
  }
}
