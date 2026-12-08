/// Panes on the frost, and the colour of a kind of block in the day.
///
/// ADR-0152 put first light and frosted glass here; ADR-0156 took them out;
/// ADR-0159 brought frost back over a moving light (`light.dart`), the look
/// the owner chose on the design canvas. What is here:
///
/// - [Frost]: a pane of glass, painted by [GlassPaint] with a graded fill, a
///   lit rim and a shadow outside it (ADR-0164) - no blur of its own,
///   because the light under it is already frosted.
/// - [kindTint]: the colour of a kind of thing in the day - a class, study,
///   the gym, practice, the reader's own - always beside the word that says
///   it, never alone (I-35).
library;

import 'package:flutter/widgets.dart';

import '../shell/prefs.dart';

import 'metrics.dart';
import 'skin.dart';
import 'tokens.dart';

/// A pane on the frost (ADR-0159): translucent, so the moving light shows
/// through it, with a rim lighter than the pane.
///
/// ADR-0152 made panes frost over first light, ADR-0156 made them solid
/// paper; the owner chose frost over moving light on the design canvas.
/// [strong] is the pane that leads a screen - the Now card - a step more
/// opaque. **High contrast turns every pane solid**, with a rule round it:
/// translucency is the first thing a reader who asked for contrast loses.
/// Whether panes are drawn solid rather than as glass: under high contrast,
/// and on Paper - the earlier look's cards (ADR-0161).
bool solidPanes(BuildContext context) =>
    MediaQuery.highContrastOf(context) ||
    SettingsHost.maybeOf(context)?.backdrop == Backdrop.paper;

class Frost extends StatelessWidget {
  const Frost({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = R.card,
    this.strong = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// The pane that leads the screen.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    if (solidPanes(context)) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: p.rule, width: M.hair * 2),
        ),
        child: Padding(padding: padding, child: child),
      );
    }
    // **Only the pane that leads the screen casts a shadow** (ADR-0178).
    // A shadow under every card was depth spent on texture: nothing was
    // above anything. The rest sit in the frost, flat, with their lit rim.
    return CustomPaint(
      painter: GlassPaint(
        dark: p.isDark,
        radius: radius,
        strong: strong,
        lift: strong,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// One pane of glass, painted (ADR-0164).
///
/// A flat translucent fill with a hairline reads as a grey box, not as
/// glass. What makes a pane read as glass is depth, and depth is three
/// things, all painted here and none of them a blur:
///
/// - **A graded fill**: brighter where the light falls on it (the top
///   left), thinner toward the far corner.
/// - **A lit rim**: bright along the top edge, fading down the sides, the
///   way an edge of glass catches light.
/// - **A soft shadow outside the pane only.** A `BoxShadow` under a
///   translucent fill shows through it as a darker box (ADR-0152), so the
///   shadow is drawn as rings *between* the pane's edge and a larger
///   outline - never under the glass itself.
///
/// Cheap by construction: two gradients and five ring fills, no
/// `BackdropFilter`, no `MaskFilter`, no layer.
class GlassPaint extends CustomPainter {
  const GlassPaint({
    required this.dark,
    required this.radius,
    this.strong = false,
    this.lift = true,
  });

  /// A dark theme (Dark or Dusk): the glass is a faint light on dark.
  final bool dark;
  final double radius;

  /// The pane that leads a screen: a step more opaque.
  final bool strong;

  /// Whether to draw the shadow. False for glass inside glass (a tile on a
  /// pane), which sits in the pane and casts nothing on the ground.
  final bool lift;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final RRect pane = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    if (lift) {
      // The shadow, outside the pane only: rings, each a little wider and
      // lower than the last, so the dark gathers at the pane's foot. Tight
      // and faint on a light ground, where five wide rings read as a grey
      // smear under every card (ADR-0164, redrawn 11 Nov).
      final int rings = dark ? 5 : 3;
      final double step = dark ? 2.0 : 1.5;
      final double drop = dark ? 1.6 : 1.0;
      final Paint shade = Paint()
        ..color = dark ? const Color(0x12000000) : const Color(0x081C2B5E);
      for (int i = 1; i <= rings; i++) {
        final RRect outer = RRect.fromRectAndRadius(
          rect.inflate(i * step).shift(Offset(0, i * drop)),
          Radius.circular(radius + i * step),
        );
        canvas.drawDRRect(outer, pane, shade);
      }
    }

    final List<Color> fill = dark
        ? (strong
              ? const <Color>[Color(0x2EFFFFFF), Color(0x14FFFFFF)]
              : const <Color>[Color(0x1FFFFFFF), Color(0x0AFFFFFF)])
        : (strong
              ? const <Color>[Color(0xEBFFFFFF), Color(0xBFFFFFFF)]
              : const <Color>[Color(0xC2FFFFFF), Color(0x80FFFFFF)]);
    canvas.drawRRect(
      pane,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: fill,
        ).createShader(rect),
    );

    // The rim: the light it catches along the top, fading down the sides.
    canvas.drawRRect(
      pane.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const <Color>[Color(0x52FFFFFF), Color(0x14FFFFFF)]
              : const <Color>[Color(0xFFFFFFFF), Color(0x73FFFFFF)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(GlassPaint old) =>
      old.dark != dark ||
      old.radius != radius ||
      old.strong != strong ||
      old.lift != lift;
}

/// The colour of a kind of block in the day, or null for a kind with none
/// (a rest, a break, a review, which keep the ground). Always drawn beside
/// the block's own words (I-35).
Color? kindTint(BuildContext context, String kind) {
  final bool dark = Skin.of(context).isDark;
  return switch (kind) {
    'class' => dark ? const Color(0xFF7FB2F0) : const Color(0xFF2F6FC2),
    'learn' ||
    'study' ||
    'revise' => dark ? const Color(0xFFB9A2F2) : const Color(0xFF6A4BC4),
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
  'learn' || 'study' || 'revise' => 'Study',
  'exercise' => 'Exercise',
  'practice' => 'Practice',
  'task' => 'Task',
  'busy' => 'Busy',
  _ => null,
};
