/// The floating navigation bar: one pane of liquid glass and a lens
/// (ADR-0154, quieted by ADR-0155).
///
/// Glass belongs to the navigation layer that floats above content (Apple's
/// Liquid Glass rule, and the `glass-and-depth` skill's). The four
/// destinations sit on one pane, with a **lens** - a slightly brighter pane -
/// under the one showing. It glides to a destination when one is tapped, and
/// follows the finger 1:1 when the reader drags along the bar, switching as it
/// passes each one, the way a lens slides under the tabs on saekhi.com.
///
/// **Quiet on purpose** (ADR-0155, the owner: the look was "very cartoonish"
/// and the glass should "have touch of minimalism"): no All button, no drop
/// shadow, a hairline rim, and the destination showing in ink rather than in
/// colour - the lens is the mark. Every other place is found by typing it in
/// Ask (`sheets/doors.dart`).
///
/// **One `BackdropFilter` for the whole bar**, never one per destination.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../design/glyph.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';

/// One of the three peers (ADR-0156).
///
/// **Today, Grow, You** since 9 Nov 2026 (the owner chose it, after Raven's
/// "more done, less time on screen"): Today is the day and the place to ask
/// - the Ask box sits at its foot and answers appear where you type; Grow is
/// what the reader is working towards, roadmaps and skills (Path, renamed);
/// You is what they kept, and Settings. Ask stopped being a tab: it is a box
/// on the screen people open most, and a room when it is used.
///
/// **Library is deliberately not here.** An inbox tab with a zero on it is a
/// chore you were given. What the reader kept lives on You, in the Desk
/// (ADR-0117), and Today's *N to read* row is a door to it.
enum Dest {
  today('Today'),
  grow('Grow'),
  you('You');

  const Dest(this.label);

  /// The word on the bar. **The labels are not optional** — an icon with no
  /// word is mystery meat, and "labels clutter" is how a navbar becomes a quiz.
  final String label;

  /// The mark above the word.
  GlyphSpec get glyph => switch (this) {
    Dest.today => Glyphs.today,
    Dest.grow => Glyphs.path,
    Dest.you => Glyphs.you,
  };
}

/// How tall the bar actually is, at this reader's text size.
///
/// **`M.navRoom` is a constant and the room the bar takes is not.** The bar
/// grows with the type — glyph, gap and word all scale — so a list padded by the
/// constant has its last rows swallowed at 200%, which is exactly what the
/// camera caught on the first frame it took.
///
/// A screen never calls this. The shell adds it to `MediaQuery.padding.bottom`
/// for the destinations it draws a bar over, so a screen reads one inset and is
/// correct whether there is a bar, a rail, or neither — which is what day one
/// needs, since it has no bar at all.
double navBarHeight(BuildContext context) {
  final double tab = _tabHeight(context, drawScale(context));
  // The bar: 5pt of inset above and below the tabs, the rim, and the 10pt it
  // floats above the safe-area inset.
  return tab + 10 + M.hair * 2 + 10;
}

/// The bar itself. Floats over the content; never inside a scroll view.
class GlassNav extends StatefulWidget {
  const GlassNav({
    super.key,
    required this.current,
    required this.onChanged,
    required this.destinations,
  });

  /// Which peer is showing.
  final Dest current;

  /// Asks the shell to cross-fade to another peer.
  final ValueChanged<Dest> onChanged;

  /// Which peers exist yet.
  ///
  /// **Nothing is ever drawn locked** (ADR-0071). Day one has no bar at all;
  /// from the first chosen path, all four are here. There is no greyed tab,
  /// because a greyed tab is a list of what you cannot have.
  final List<Dest> destinations;

  @override
  State<GlassNav> createState() => _GlassNavState();
}

class _GlassNavState extends State<GlassNav> {
  /// Where the finger is along the tabs while it drags the lens, or null.
  double? _finger;

  int get _index => math.max(0, widget.destinations.indexOf(widget.current));

  void _scrub(double x, double tabWidth) {
    final int n = widget.destinations.length;
    setState(() => _finger = x);
    final int under = (x / tabWidth).floor().clamp(0, n - 1);
    final Dest d = widget.destinations[under];
    if (d != widget.current) widget.onChanged(d);
  }

  @override
  Widget build(BuildContext context) {
    // Flutter exposes no Reduce Transparency flag on any platform, so the
    // closest honest signal is Increase Contrast: both ask for the blur to stop
    // carrying meaning. Stated rather than silently unhandled — a real Reduce
    // Transparency binding needs a platform channel, and does not exist yet.
    final bool solid = MediaQuery.highContrastOf(context);
    final double k = drawScale(context);
    final double tab = _tabHeight(context, k);
    // The bar's own height: 5pt of inset above and below the tabs, the rim.
    final double tall = tab + 10 + M.hair * 2;
    final List<Dest> dests = widget.destinations;

    return Padding(
      padding: EdgeInsets.only(
        left: M.margin,
        right: M.margin,
        // The safe-area inset, read rather than hardcoded. 34 is one phone.
        bottom: MediaQuery.paddingOf(context).bottom + 10,
      ),
      child: SizedBox(
        height: tall,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final double barWidth = box.maxWidth;
            final double tabWidth = (barWidth - 10) / dests.length;
            final double lensAt = _finger == null
                ? _index * tabWidth
                : (_finger! - tabWidth / 2).clamp(
                    0.0,
                    (dests.length - 1) * tabWidth,
                  );
            final Widget bar = GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onHorizontalDragStart: (DragStartDetails d) =>
                  _scrub(d.localPosition.dx - 5, tabWidth),
              onHorizontalDragUpdate: (DragUpdateDetails d) =>
                  _scrub(d.localPosition.dx - 5, tabWidth),
              onHorizontalDragEnd: (_) => setState(() => _finger = null),
              onHorizontalDragCancel: () => setState(() => _finger = null),
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: _Pane(radius: R.navbar, solid: solid),
                  ),
                  AnimatedPositioned(
                    // 1:1 under a finger; on the curve once let go or tapped.
                    duration: _finger != null
                        ? Duration.zero
                        : travel(context, D.lens),
                    curve: ease,
                    left: 5 + lensAt,
                    top: 5,
                    bottom: 5,
                    width: tabWidth,
                    child: AnimatedScale(
                      // Held, the lens swells a little, as glass under a
                      // finger does on iOS 26.
                      scale: _finger != null && !reduced(context) ? 1.06 : 1,
                      duration: travel(context, D.pressOut),
                      curve: ease,
                      child: _Lens(solid: solid),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(5),
                    child: Row(
                      children: [
                        for (final Dest d in dests)
                          Expanded(
                            child: _Tab(
                              dest: d,
                              selected: d == widget.current,
                              scale: k,
                              onTap: () => widget.onChanged(d),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
            return Squircle(
              radius: R.navbar,
              child: solid
                  ? bar
                  : BackdropFilter(
                      // One filter, for the whole bar. Skipped entirely when
                      // more contrast was asked for: a blur behind a solid
                      // fill is a GPU bill for nothing.
                      filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: bar,
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// The tab's height at this text size: 7pt of padding above and below, a
/// 22pt glyph, a 3pt gap, the word - and never under the 44pt target.
double _tabHeight(BuildContext context, double k) {
  final double labelLine = MediaQuery.textScalerOf(context).scale(13) * 1.2;
  return math.max(M.touch * k, 14 * k + 22 * k + 3 * k + labelLine);
}

/// The bar's glass: a tint over the blur, a rim all round and the light
/// catching its top edge. **No drop shadow** - under translucency Flutter
/// paints it through the pane as a darker box (ADR-0152).
class _Pane extends StatelessWidget {
  const _Pane({required this.radius, required this.solid});

  final double radius;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final BorderRadius corners = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        color: solid ? p.surface : null,
        gradient: solid
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: p.isDark
                    ? <Color>[p.glass.withAlpha(0xC4), p.glass.withAlpha(0xE0)]
                    : const <Color>[Color(0xB8FFFFFF), Color(0xD1FFFFFF)],
              ),
        border: Border.all(
          color: solid
              ? p.rule
              : (p.isDark ? const Color(0x2EFFFFFF) : const Color(0xF2FFFFFF)),
          width: M.hair * 2,
        ),
      ),
      child: solid
          ? const SizedBox.expand()
          : DecoratedBox(
              // The light along the top rim: removing it is what makes glass
              // look like a flat grey rectangle.
              decoration: BoxDecoration(
                borderRadius: corners,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: <Color>[
                    Color(p.isDark ? 0x1FFFFFFF : 0x80FFFFFF),
                    const Color(0x00FFFFFF),
                  ],
                ),
              ),
              child: const SizedBox.expand(),
            ),
    );
  }
}

/// The lens under the destination showing: a brighter, thicker pane of glass
/// inside the bar, its corner concentric with the bar's (24 - 5 = 19).
class _Lens extends StatelessWidget {
  const _Lens({required this.solid});

  final bool solid;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool dark = p.isDark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(R.navPill),
        color: solid ? p.surfaceHover : null,
        gradient: solid
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? const <Color>[Color(0x24FFFFFF), Color(0x0FFFFFFF)]
                    : const <Color>[Color(0xF2FFFFFF), Color(0xA6FFFFFF)],
              ),
        border: Border.all(
          color: solid
              ? p.accent
              : (dark ? const Color(0x33FFFFFF) : const Color(0x141F2A5C)),
          width: M.hair,
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.dest,
    required this.selected,
    required this.scale,
    required this.onTap,
  });

  final Dest dest;
  final bool selected;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    // Vibrancy: text on translucency goes one step heavier and one step higher
    // in contrast, never lighter. The destination showing is ink and a step
    // heavier, the lens under it says the rest (ADR-0155); the others inkSoft
    // - never inkFaint, which disappears against a bright sky passing under.
    final Color tint = selected ? p.ink : p.inkSoft;

    return Semantics(
      // Its own node: under the bar's swipe it would otherwise merge into
      // one node the width of the bar.
      container: true,
      selected: selected,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          // 44pt minimum, reached with padding inside the detector rather than
          // by drawing something bigger.
          constraints: BoxConstraints(minHeight: M.touch * scale),
          padding: EdgeInsets.symmetric(vertical: 7 * scale),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Glyph(dest.glyph, size: 22 * scale, color: tint),
              SizedBox(height: 3 * scale),
              Text(
                dest.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: weighted(
                  Typo.label,
                  selected ? 600 : 500,
                ).copyWith(color: tint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
