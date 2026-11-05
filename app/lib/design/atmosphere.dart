/// The light the app sits in, and the glass that sits in it (ADR-0152).
///
/// saekhi.com opens on first light over the horizon - periwinkle, lavender, a
/// little aqua - with frosted panes over it. The owner asked for the app to
/// stop being "wayy tooo much minimal" and to take that look (5 Nov 2026).
/// Three pieces carry it, and nothing else in the app paints atmosphere:
///
/// - [SunriseWash]: the light at the top of a destination, by day the site's
///   own, by night a deep blue with a faint aurora.
/// - [Frost]: a pane of glass for content that sits still over that light.
///   **Drawn, not computed**: what is behind it is already a soft gradient,
///   so a backdrop blur would change nothing a reader can see and would cost
///   a render pass per pane on a mid-range Android. A translucent fill, a
///   bright rim where the light catches it, an inner highlight and a soft
///   shadow. Real blur stays where it was: the bar and the sheets, which
///   float over moving content (the `glass-and-depth` skill).
/// - [kindTint]: the colour of a kind of thing in the day - a class, study, a
///   session at the gym, practice, the reader's own - always beside the word
///   that says it, never alone (I-35). Learning temperatures keep their own
///   colours, on the screens about learning.
///
/// **Every pane turns solid** when the reader asked for more contrast:
/// translucency there is decoration in the way of reading.
library;

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'metrics.dart';
import 'skin.dart';
import 'tokens.dart';

/// The atmosphere's colours for one theme.
@immutable
class Atmosphere {
  const Atmosphere._({
    required this.dawn,
    required this.dusk,
    required this.mist,
    required this.frostTop,
    required this.frostBottom,
    required this.rim,
    required this.highlight,
    required this.shadow,
  });

  /// By day: the site's periwinkle, lavender and aqua over warm paper.
  static const Atmosphere day = Atmosphere._(
    dawn: Color(0xCCC9D3FF),
    dusk: Color(0xB3E3D7F8),
    mist: Color(0x99CDEFF2),
    frostTop: Color(0xCCFFFFFF),
    frostBottom: Color(0x85FFFFFF),
    rim: Color(0xD9FFFFFF),
    highlight: Color(0xF2FFFFFF),
    shadow: Color(0x2E141C3C),
  );

  /// By night: deep blue, the aurora low and faint, glass that barely
  /// lightens what is behind it.
  static const Atmosphere night = Atmosphere._(
    dawn: Color(0x994B54B8),
    dusk: Color(0x806A4AA8),
    mist: Color(0x66287880),
    frostTop: Color(0x1FFFFFFF),
    frostBottom: Color(0x0AFFFFFF),
    rim: Color(0x24FFFFFF),
    highlight: Color(0x1FFFFFFF),
    shadow: Color(0xB3000000),
  );

  /// The theme's atmosphere.
  static Atmosphere of(BuildContext context) =>
      Skin.of(context).isDark ? night : day;

  /// The three colours of first light, left to right.
  final Color dawn;
  final Color dusk;
  final Color mist;

  /// A pane's fill, brighter at its top-left where the light comes from.
  final Color frostTop;
  final Color frostBottom;

  /// The pane's edge, and the line of light along its top.
  final Color rim;
  final Color highlight;

  /// What a solid lifted surface casts (not used under glass: see [Frost]).
  final Color shadow;
}

/// The light at the top of a destination: put it first in a `Stack` behind
/// the screen's scroll. Painted once, with plain gradients - no blur, nothing
/// that costs a frame.
class SunriseWash extends StatelessWidget {
  const SunriseWash({super.key, this.height = 360});

  /// How far down the light reaches.
  final double height;

  @override
  Widget build(BuildContext context) {
    final Atmosphere a = Atmosphere.of(context);
    final Palette p = Skin.of(context);
    final Color clear = p.ground.withAlpha(0);
    // First light from the top, a lavender pool to the right and a little
    // aqua low on the left: the site's sunrise, as three plain gradients.
    return IgnorePointer(
      // Painted once and never again while the page scrolls over it.
      child: RepaintBoundary(
        child: SizedBox(
          height: height,
          width: double.infinity,
          // **Faded out at its foot as a whole.** The two pools reach past
          // the wash's own height, and without this they stopped in a hard
          // line across the page - plain on Night, where the ground under
          // them is dark (found in the camera, 5 Nov 2026).
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: <double>[0, 0.55, 1],
              colors: <Color>[
                Color(0xFFFFFFFF),
                Color(0xFFFFFFFF),
                Color(0x00FFFFFF),
              ],
            ).createShader(r),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[a.dawn, clear],
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0.9, -0.5),
                      radius: 0.95,
                      colors: <Color>[a.dusk, clear],
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-1, 0.2),
                      radius: 0.8,
                      colors: <Color>[a.mist, clear],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A pane of glass over soft light. See the library comment for why it is
/// drawn rather than blurred.
class Frost extends StatelessWidget {
  const Frost({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = R.card,
    this.blur = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// **Real glass**, for the one pane that sits over a picture rather than
  /// soft light - Today's card over the reader's own sky. A drawn frost over
  /// a detailed landscape leaves its words on the trees; a blur behind it is
  /// what real glass does. One per screen at most: each is a render pass.
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Atmosphere a = Atmosphere.of(context);
    // More contrast asked for: a plain surface, edge and all.
    final bool solid = MediaQuery.highContrastOf(context);
    final BorderRadius corners = BorderRadius.circular(radius);
    // **No drop shadow under a translucent pane.** Flutter paints a shadow
    // under the whole box, not only outside it as the web does, so through
    // glass it shows as a darker box inside the pane. The rim and the line of
    // light carry the edge instead.
    final bool real = blur && !solid;
    final bool dark = p.isDark;
    final Widget pane = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        color: solid ? p.surface : null,
        gradient: solid
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                // Over a blur the tint carries the reading; over soft light
                // the pane only needs to lighten what is behind it.
                colors: real
                    ? (dark
                          ? const <Color>[Color(0xA6151830), Color(0x80151830)]
                          : const <Color>[Color(0xC7FFFFFF), Color(0x9EFFFFFF)])
                    : <Color>[a.frostTop, a.frostBottom],
              ),
        border: Border.all(color: solid ? p.rule : a.rim, width: M.hair * 2),
      ),
      child: DecoratedBox(
        // The line of light along the top edge.
        decoration: BoxDecoration(
          borderRadius: corners,
          gradient: solid
              ? null
              : LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: <Color>[
                    a.highlight.withAlpha(60),
                    a.highlight.withAlpha(0),
                  ],
                ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
    if (!real) return pane;
    return ClipRRect(
      borderRadius: corners,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: pane,
      ),
    );
  }
}

/// The colour of a kind of block in the day, or null for a kind with none
/// (a rest, a break, a review, which keep the ground). Always drawn beside
/// the block's own words (I-35).
Color? kindTint(BuildContext context, String kind) {
  final bool dark = Skin.of(context).isDark;
  return switch (kind) {
    'class' => dark ? const Color(0xFF7FB2F0) : const Color(0xFF2F6FC2),
    'learn' ||
    'study' => dark ? const Color(0xFFB9A2F2) : const Color(0xFF6A4BC4),
    'exercise' => dark ? const Color(0xFF6FD3C4) : const Color(0xFF1C7F72),
    'practice' => dark ? const Color(0xFFF0C26B) : const Color(0xFF9A6200),
    'task' => dark ? const Color(0xFFEFA3BE) : const Color(0xFFB0416C),
    'busy' => dark ? const Color(0xFF8C91A8) : const Color(0xFF7A7F8C),
    _ => null,
  };
}

/// The word for a kind, when its colour is drawn: what the tint means.
String? kindWord(String kind) => switch (kind) {
  'class' => 'Class',
  'learn' || 'study' => 'Study',
  'exercise' => 'Exercise',
  'practice' => 'Practice',
  'task' => 'Task',
  'busy' => 'Busy',
  _ => null,
};
