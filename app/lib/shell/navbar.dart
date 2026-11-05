/// The floating navigation bar, and the app's entire glass budget.
///
/// Glass belongs to the navigation layer that floats above content, and never to
/// the content itself. In this app that layer is exactly two things: this bar,
/// and a sheet. Both are already spent — a blurred row, a blurred card or a
/// blurred sky is content wearing the navigation layer's clothes, and on a
/// mid-range Android it is that plus a dropped frame.
///
/// **One `BackdropFilter` for the whole bar**, never one per destination. Each
/// backdrop filter is its own render pass on Impeller, and glass sampling glass
/// is the muddy grey rectangle that reads as a rendering fault.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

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
  final double k = drawScale(context);
  final double labelLine = MediaQuery.textScalerOf(context).scale(13) * 1.2;
  // The tab: 7pt of padding above and below, a 22pt glyph, a 3pt gap, the word.
  final double tab = math.max(M.touch * k, 14 * k + 22 * k + 3 * k + labelLine);
  // The bar: 5pt of inset above and below the tabs, the rim, and the 10pt it
  // floats above the safe-area inset.
  return tab + 10 + M.hair * 2 + 10;
}

/// The bar itself. Floats over the content; never inside a scroll view.
class GlassNav extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    // Flutter exposes no Reduce Transparency flag on any platform, so the
    // closest honest signal is Increase Contrast: both ask for the blur to stop
    // carrying meaning. Stated rather than silently unhandled — a real Reduce
    // Transparency binding needs a platform channel, and does not exist yet.
    final bool solid = MediaQuery.highContrastOf(context);
    final double k = drawScale(context);

    return Padding(
      padding: EdgeInsets.only(
        left: M.margin,
        right: M.margin,
        // The safe-area inset, read rather than hardcoded. 34 is one phone.
        bottom: MediaQuery.paddingOf(context).bottom + 10,
      ),
      child: Squircle(
        radius: R.navbar,
        child: BackdropFilter(
          // One filter, for the group. Skipped entirely when the glass is not
          // doing a job, because a blur with nothing behind it is a grey box
          // with a GPU bill.
          filter: solid
              ? ui.ImageFilter.blur()
              : ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: solid ? p.surface : p.glass,
              borderRadius: BorderRadius.circular(R.navbar),
              // `--lift`: an outer drop, plus the light catching the top rim.
              // Removing the rim is what makes glass look like a flat grey
              // rectangle, and it is the detail nobody can name.
              border: Border(
                top: BorderSide(
                  color: p.isDark ? p.glassEdge : const Color(0xF2FFFFFF),
                  width: M.hair * 2,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: p.isDark
                      ? const Color(0x9E000000)
                      : const Color(0x24171A22),
                  blurRadius: p.isDark ? 34 : 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Padding(
              // 5 of inset inside a 24 corner is what makes the pill 19.
              padding: const EdgeInsets.all(5),
              child: Row(
                children: [
                  for (final Dest d in destinations)
                    Expanded(
                      child: _Tab(
                        dest: d,
                        selected: d == current,
                        scale: k,
                        onTap: () => onChanged(d),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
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
    // in contrast, never lighter. Ink for the selected peer, inkSoft for the
    // rest — and never inkFaint, which disappears against a bright star field
    // passing under the glass.
    final Color tint = selected ? p.ink : p.inkSoft;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: travel(context, D.destination),
        curve: ease,
        // The pill is a near-solid sub-layer, which is what lets the selected
        // word sit legibly on a translucent bar at all.
        decoration: BoxDecoration(
          color: selected
              ? (p.isDark ? p.surfaceHover : const Color(0x8FFFFFFF))
              : const Color(0x00000000),
          borderRadius: BorderRadius.circular(R.navPill),
        ),
        // 44pt minimum, reached with padding inside the detector rather than by
        // drawing something bigger.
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
    );
  }
}
