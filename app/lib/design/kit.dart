/// The primitives every screen is assembled from.
///
/// Nothing here decides anything. A row is handed a title and a subline that
/// arrived already worded from the core; it chooses no text of its own, computes
/// no duration, and reads no field it was not given.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import 'glyph.dart';
import 'metrics.dart';
import 'motion.dart';
import 'skin.dart';
import 'tokens.dart';
import 'type.dart';

/// The palette token for a wire [Heat].
///
/// [Heat] is how the core names a temperature on the wire; [Temperature] is how
/// the palette draws one and carries its word. They are parallel by design —
/// the wire is not an enum ordinal — and this is the single place the two are
/// joined, so a new temperature is mapped once rather than in every screen that
/// draws a star, a pip or a tile.
Temperature heatToken(Heat h) => switch (h) {
  Heat.unlit => Temperature.unlit,
  Heat.seen => Temperature.seen,
  Heat.encoded => Temperature.encoded,
  Heat.mastered => Temperature.mastered,
  Heat.cooling => Temperature.cooling,
};

/// How much larger than default this reader's text is, as a multiplier.
///
/// **Anything drawn beside text must grow with the text.** At 200% a fixed 32pt
/// tile is smaller than the word next to it, and the row reads as a mistake. So
/// the tile, the glyph inside it and the hairline inset that follows the tile
/// are all this number times their base — one function, so they can never move
/// independently.
double drawScale(BuildContext context) =>
    (MediaQuery.textScalerOf(context).scale(M.tile) / M.tile).clamp(1.0, 2.0);

/// An Apple corner, not a circular one.
///
/// A circular radius meets the straight edge at a discontinuity of curvature,
/// and the eye reads the join even when it cannot name it. `RSuperellipse` is
/// the real squircle and it landed in the framework — there is no reason left to
/// use `ContinuousRectangleBorder`, which was only ever an approximation.
class Squircle extends StatelessWidget {
  const Squircle({
    super.key,
    required this.radius,
    required this.child,
    this.topOnly = false,
  });

  /// The outer radius. Children inset inside it use `R.inner`.
  final double radius;

  /// Rounded at the top only — a sheet, whose bottom runs off the screen.
  final bool topOnly;

  /// What is clipped.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Radius r = Radius.circular(radius);
    return ClipRSuperellipse(
      borderRadius: topOnly
          ? BorderRadius.only(topLeft: r, topRight: r)
          : BorderRadius.all(r),
      child: child,
    );
  }
}

/// A grouped-inset list: one filled surface on a slightly sunk ground, with
/// hairlines *inside* it.
///
/// Containment is fine; fencing is not. Six rounded rectangles with six outlines
/// read as six separate things competing for attention. One panel with rules
/// inside it reads as a list, which is what it is.
///
/// Three details do the work and all three are easy to get subtly wrong:
///
/// - **The panel has no outline.** It separates from the ground by its fill
///   being lighter, not by a stroke. Dark gets a whisper of a ring only because
///   two near-black fills cannot separate on value alone.
/// - **Dividers start where the text starts.** A rule running into the corner
///   radius makes the corner look broken, and a rule under the tile column makes
///   the tiles look like a table.
/// - **Colour lives in the tile, not in the row.** The row stays neutral, so
///   five differently-coloured rows still read as one list.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children});

  /// The rows. Hairlines are drawn between them, never above the first or below
  /// the last.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Squircle(
      radius: R.panel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface,
          // The ring exists only in dark, and only because two near-black fills
          // cannot separate on value alone.
          border: p.isDark ? Border.all(color: p.rule, width: M.hair) : null,
          borderRadius: BorderRadius.circular(R.panel),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// The hairline between two rows in a [Panel].
///
/// [inset] is where the text above it starts, so the rule travels when the tile
/// grows with the reader's type size. Passing a literal 58 here is exactly the
/// bug that shipped: at 200% the tile moved and the hairline did not.
class RowRule extends StatelessWidget {
  const RowRule({super.key, required this.inset});

  /// Where the text starts on the row above.
  final double inset;

  /// The inset for a row, from the rule that produces it rather than from the
  /// number it comes to.
  ///
  /// `15 + tile + 11` is 58 with a tile and 15 without — both published numbers,
  /// from one expression, so they cannot drift apart.
  static double forRow(BuildContext context, {required bool hasTile}) =>
      hasTile ? padH + M.tile * drawScale(context) + gap : padH;

  /// A panel's inner horizontal padding.
  static const double padH = 15;

  /// The space between a tile and the text beside it.
  static const double gap = 11;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: EdgeInsets.only(left: inset),
      child: Container(height: M.hair, color: p.rule),
    );
  }
}

/// A temperature dot beside a label.
///
/// Never drawn without the word next to it (I-35). The widget takes the
/// [Temperature] rather than a colour so the two arrive together.
class Pip extends StatelessWidget {
  const Pip(this.temperature, {super.key, this.size = M.pip});

  /// Which temperature. Carries its own word.
  final Temperature temperature;

  /// The diameter.
  final double size;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.of(temperature),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// A tile at the leading edge of a row: a saturated square holding a glyph.
///
/// Colour lives here rather than in the row, which is what lets five
/// differently-coloured rows still read as one list.
class Tile extends StatelessWidget {
  const Tile({super.key, required this.spec, required this.color});

  /// The mark.
  final GlyphSpec spec;

  /// The tile's fill. A temperature, or ink where the row is not about one.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double k = drawScale(context);
    final double side = M.tile * k;
    return Squircle(
      // 9 at 32pt square is a 0.28 ratio, and the ratio is what survives
      // scaling. A literal 9 on a 64pt tile is a rectangle with dented corners.
      radius: R.tile * k,
      child: Container(
        width: side,
        height: side,
        color: color,
        alignment: Alignment.center,
        child: Glyph(spec, size: M.glyph * k, color: const Color(0xFFFFFFFF)),
      ),
    );
  }
}

/// A row. The unit every list in this app is made of.
///
/// **The whole row is the target**, never the chevron inside it. A chevron is an
/// affordance drawn *on* a target, and at 8x13 it is less than a third of the
/// 44pt minimum in either direction.
class AppRow extends StatefulWidget {
  const AppRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.chevron = true,
  });

  /// One line, then ellipsis. Already worded by the core.
  final String title;

  /// One line, then ellipsis.
  final String? subtitle;

  /// A [Tile], usually.
  final Widget? leading;

  /// A count, a temperature word — anything at the trailing edge before the
  /// chevron.
  final Widget? trailing;

  /// What the row does. A row with no tap draws no chevron, whatever [chevron]
  /// says: an affordance for an action that does not exist is a lie.
  final VoidCallback? onTap;

  /// Whether to draw the chevron. Ignored when [onTap] is null.
  final bool chevron;

  @override
  State<AppRow> createState() => _AppRowState();
}

class _AppRowState extends State<AppRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final bool tappable = widget.onTap != null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: tappable ? (_) => setState(() => _down = true) : null,
      onTapUp: tappable ? (_) => setState(() => _down = false) : null,
      onTapCancel: tappable ? () => setState(() => _down = false) : null,
      onTap: widget.onTap,
      child: AnimatedContainer(
        // The asymmetry is the point: acknowledgement is immediate, and only
        // the recovery is allowed to take time.
        duration: _down ? D.pressIn : D.pressOut,
        curve: ease,
        color: _down ? p.surfaceHover : p.surface,
        constraints: BoxConstraints(minHeight: M.rowMin * k),
        padding: EdgeInsets.symmetric(
          horizontal: RowRule.padH,
          vertical: 10 * k,
        ),
        child: Row(
          children: [
            if (widget.leading != null) ...[
              widget.leading!,
              SizedBox(width: RowRule.gap),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.title,
                    style: Typo.row.copyWith(color: p.ink),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (widget.subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle!,
                      style: Typo.sub.copyWith(color: p.inkSoft),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (widget.trailing != null) ...[
              const SizedBox(width: 10),
              widget.trailing!,
            ],
            if (tappable && widget.chevron) ...[
              const SizedBox(width: 8),
              // Scaled by HEIGHT, not width. The chevron's box is 8x13, and
              // scaling a non-square glyph by width makes it 23% too big and
              // 23% too heavy — right for every square glyph, wrong for this
              // one. That was a real bug.
              Glyph(Glyphs.chevron, size: 13 * k, grid: 13, color: p.inkFaint),
            ],
          ],
        ),
      ),
    );
  }
}

/// Clear space under the last thing on a screen.
///
/// One number, read from the inset the shell already worked out: the gesture
/// bar, plus the navigation bar when there is one, plus room to breathe. A
/// screen that adds `M.navRoom` itself is a screen that will be wrong on the
/// day it is shown without a bar.
double bottomRoom(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom + M.bareRoom;

/// One figure: a number in the voice, its label beneath in a caption.
///
/// The number is always the core's — a recall, a count, a fraction it worked
/// out — and only the short label under it is written on the surface. Used on
/// the concept sheet and in You, so the two state a standing the same way.
class Figure extends StatelessWidget {
  const Figure({super.key, required this.value, required this.label});

  /// The figure, already formatted from a core number.
  final String value;

  /// What it counts. A caption, never a sentence.
  final String label;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 2),
        Text(label, style: Typo.caption.copyWith(color: p.inkFaint)),
      ],
    );
  }
}

/// A block heading above a [Panel].
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});

  /// The words. Already worded by the core where the core has an opinion.
  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text, style: Typo.title(context).copyWith(color: p.ink)),
    );
  }
}
