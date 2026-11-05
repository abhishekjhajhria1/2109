/// The floating navigation bar: liquid glass, a lens, and the way to
/// everything (ADR-0154).
///
/// Glass belongs to the navigation layer that floats above content (Apple's
/// Liquid Glass rule, and the `glass-and-depth` skill's). Since 5 Nov 2026 the
/// bar is two islands of it, as iOS 26 draws a tab bar beside its search:
///
/// - **the four destinations**, with a **lens** - a brighter pane of glass -
///   under the one showing. It glides to a destination when one is tapped, and
///   follows the finger 1:1 when the reader drags along the bar, switching as
///   it passes each one, the way a lens slides under the tabs on saekhi.com;
/// - **All**, a round island that opens Everything - every place in the app on
///   one sheet, like a phone's app drawer. A swipe up from the bar opens it
///   too, as an app drawer opens on Android.
///
/// **One `BackdropFilter` for both islands**, clipped to their two shapes: each
/// backdrop filter is its own render pass on Impeller, and two side by side
/// would sample each other's edges.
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

/// One of the four peers.
///
/// **Ask took the Atlas's place on 5 Nov 2026** (ADR-0150): the owner wanted
/// the conversation one tap away, and the Atlas moved to a button on Path,
/// which is about the same thing - how far along the reader is - and opens it
/// as a full room.
///
/// **Library is deliberately not here.** An inbox tab with a zero on it is a
/// chore you were given. What the reader kept lives on You, in the Desk
/// (ADR-0117), and Today's *N to read* row is a door to it.
enum Dest {
  today('Today'),
  path('Path'),
  ask('Ask'),
  you('You');

  const Dest(this.label);

  /// The word on the bar. **The labels are not optional** — an icon with no
  /// word is mystery meat, and "labels clutter" is how a navbar becomes a quiz.
  final String label;

  /// The mark above the word.
  GlyphSpec get glyph => switch (this) {
    Dest.today => Glyphs.today,
    Dest.path => Glyphs.path,
    Dest.ask => Glyphs.ask,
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
    this.onEverything,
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

  /// Opens Everything. Null draws no All button and ignores a swipe up.
  final VoidCallback? onEverything;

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
    final VoidCallback? everything = widget.onEverything;
    // At a large text size the round island keeps to its mark alone, so the
    // four words beside it still fit.
    final bool roomy = k < 1.3;
    final double island = everything == null
        ? 0
        : (roomy ? tall : math.min(tall, 64.0 * k));
    final double gap = everything == null ? 0 : 10;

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
            final double barWidth = box.maxWidth - gap - island;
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
            final Widget islands = Row(
              children: <Widget>[
                SizedBox(width: barWidth, child: bar),
                if (everything != null) ...<Widget>[
                  SizedBox(width: gap),
                  SizedBox(
                    width: island,
                    child: _All(
                      onTap: everything,
                      solid: solid,
                      scale: k,
                      worded: roomy,
                    ),
                  ),
                ],
              ],
            );
            return GestureDetector(
              // A swipe up from the bar opens Everything, as an app drawer
              // opens from the foot of an Android home screen.
              onVerticalDragEnd: everything == null
                  ? null
                  : (DragEndDetails d) {
                      if ((d.primaryVelocity ?? 0) < -250) everything();
                    },
              child: ClipPath(
                clipper: _Islands(
                  bar: barWidth,
                  gap: gap,
                  island: island,
                  radius: R.navbar,
                ),
                child: solid
                    ? islands
                    : BackdropFilter(
                        // One filter, for both islands. Skipped entirely when
                        // more contrast was asked for: a blur behind a solid
                        // fill is a GPU bill for nothing.
                        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                        child: islands,
                      ),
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

/// The two islands' outline: the bar's rounded rectangle and All's circle.
class _Islands extends CustomClipper<Path> {
  const _Islands({
    required this.bar,
    required this.gap,
    required this.island,
    required this.radius,
  });

  final double bar;
  final double gap;
  final double island;
  final double radius;

  @override
  Path getClip(Size size) {
    final Path path = Path()
      ..addRSuperellipse(
        RSuperellipse.fromRectAndRadius(
          Rect.fromLTWH(0, 0, bar, size.height),
          Radius.circular(radius),
        ),
      );
    if (island > 0) {
      path.addRSuperellipse(
        RSuperellipse.fromRectAndRadius(
          Rect.fromLTWH(bar + gap, 0, island, size.height),
          Radius.circular(math.min(island, size.height) / 2),
        ),
      );
    }
    return path;
  }

  @override
  bool shouldReclip(_Islands old) =>
      old.bar != bar ||
      old.gap != gap ||
      old.island != island ||
      old.radius != radius;
}

/// One island's glass: a tint over the blur, a rim all round and the light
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
                    ? const <Color>[Color(0x33FFFFFF), Color(0x14FFFFFF)]
                    : const <Color>[Color(0xFFFFFFFF), Color(0xB3FFFFFF)],
              ),
        border: Border.all(
          color: solid
              ? p.accent
              : (dark ? const Color(0x47FFFFFF) : const Color(0xFFFFFFFF)),
          width: M.hair * 2,
        ),
        boxShadow: solid || dark
            ? null
            : const <BoxShadow>[
                // The lens is opaque enough to cast: a soft shade under its
                // foot, the one thing that lifts it off the bar by day.
                BoxShadow(
                  color: Color(0x1F1F2A5C),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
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
    // in contrast, never lighter. The destination showing takes the accent,
    // as a selected tab does in Liquid Glass; the rest inkSoft - never
    // inkFaint, which disappears against a bright sky passing under the glass.
    final Color tint = selected ? p.accent : p.inkSoft;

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
                  selected ? 650 : 500,
                ).copyWith(color: tint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// All: the round island that opens Everything.
class _All extends StatelessWidget {
  const _All({
    required this.onTap,
    required this.solid,
    required this.scale,
    required this.worded,
  });

  final VoidCallback onTap;
  final bool solid;
  final double scale;

  /// Whether the word sits under the mark; at large text sizes the island
  /// keeps its mark alone and the word goes to the screen reader only.
  final bool worded;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      container: true,
      button: true,
      label: 'All of Saekhi',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        builder: (BuildContext context, bool down, Duration follow) =>
            AnimatedScale(
              scale: down && !reduced(context) ? D.pressScale : 1,
              duration: follow,
              curve: ease,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  _Pane(radius: 999, solid: solid),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Glyph(Glyphs.all, size: 22 * scale, color: p.ink),
                      if (worded) ...<Widget>[
                        SizedBox(height: 3 * scale),
                        Text(
                          'All',
                          maxLines: 1,
                          style: weighted(
                            Typo.label,
                            600,
                          ).copyWith(color: p.ink),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
      ),
    );
  }
}
