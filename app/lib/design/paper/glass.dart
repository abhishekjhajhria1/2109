/// Glass, sharp and minimal (ADR-0206): the one place the paper look is
/// translucent.
///
/// The owner, 8 Dec 2026: *"we may use frost and glass morphism but more
/// shrp and minimal like today section"*; on the two drawings, 9 Dec:
/// *"Both in customisation options"*. So there are two kinds of glass here:
///
/// - **[PaperGlass]**, on what floats: the bar, and a room's head once its
///   page has scrolled under it. Under both settings - it is the navigation
///   layer, where Apple's own rule puts glass, and something is always
///   moving under it.
/// - **[TileFace] frosted**, only when the reader chose Frosted: a tile on
///   soft glass over a band of coloured bars ([TileBand]). Under Sharp a tile
///   is plain paper, as Today's always were.
///
/// **No shadow under any of it**, a 1px rim, and a line of light along the
/// edge that faces up: without it glass reads as a flat grey box. With high
/// contrast on, every pane is solid ground with a stronger rule - legibility
/// beats material (`glass-and-depth`). Flutter exposes no Reduce
/// Transparency, so high contrast is the switch.
///
/// **Not measured on a phone.** A frosted tile is a backdrop filter inside a
/// scroll view. The tiles of one band share one pass ([BackdropGroup]); if a
/// phone shows jank scrolling Frosted, the fallback in ADR-0206 is to paint
/// the band already blurred inside each tile and sample nothing.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../shell/prefs.dart';
import 'tokens.dart';

/// Whether glass may be drawn at all: not with high contrast on.
bool glassAllowed(BuildContext context) => !MediaQuery.highContrastOf(context);

/// Whether this reader's tiles are frosted: they chose Frosted, and glass is
/// allowed. False where there is no settings host (a widget on its own).
bool paperFrosted(BuildContext context) =>
    SettingsHost.maybeOf(context)?.surfaces == Surfaces.frosted &&
    glassAllowed(context);

/// Whether this reader chose Pastel (ADR-0191): a tile takes its kind's fill.
bool paperPastel(BuildContext context) =>
    SettingsHost.maybeOf(context)?.rows == RowColour.pastel;

/// The filter under every pane: a blur of [sigma], then the colour lifted by
/// [saturate], as CSS's `blur() saturate()` - the colour behind glass reads
/// a little richer, never greyed.
ui.ImageFilter _glass(double sigma, double saturate) {
  final double s = saturate;
  final double r = 0.2126 * (1 - s);
  final double g = 0.7152 * (1 - s);
  final double b = 0.0722 * (1 - s);
  return ui.ImageFilter.compose(
    outer: ui.ImageFilter.blur(
      sigmaX: sigma,
      sigmaY: sigma,
      tileMode: TileMode.mirror,
    ),
    inner: ui.ColorFilter.matrix(<double>[
      r + s, g, b, 0, 0, //
      r, g + s, b, 0, 0, //
      r, g, b + s, 0, 0, //
      0, 0, 0, 1, 0, //
    ]),
  );
}

/// Which edge of a pane meets the page: the bar's top, a head's foot.
enum GlassEdge { top, bottom }

/// A pane of glass on the navigation layer: the paper at 72% over a blur of
/// what passes under it, a hairline rim on [edge] and a line of light inside
/// the rim. [shown] fades it in and out - a room's head is clear at rest and
/// becomes glass as its page scrolls under it.
///
/// With a [radius] it is a floating capsule rather than a band - the
/// Atlas's door at its foot (ADR-0207): rimmed all round, the light along
/// its top between the corners, as a frosted tile's is.
class PaperGlass extends StatelessWidget {
  const PaperGlass({
    super.key,
    required this.child,
    this.edge = GlassEdge.top,
    this.shown = 1,
    this.radius = 0,
  });

  final Widget child;
  final GlassEdge edge;

  /// 0 is no pane at all; 1 is the whole pane.
  final double shown;

  /// Rounded and rimmed all round when above 0.
  final double radius;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double t = shown.clamp(0, 1);
    if (t == 0) return child;
    final bool round = radius > 0;
    final BorderRadius? corners = round ? BorderRadius.circular(radius) : null;
    BorderSide side(Color c) => BorderSide(color: c);
    Border rim(Color c) => round
        ? Border.all(color: c)
        : edge == GlassEdge.top
        ? Border(top: side(c))
        : Border(bottom: side(c));
    if (!glassAllowed(context)) {
      // Solid, with an edge that is a rule rather than a hairline.
      return DecoratedBox(
        decoration: BoxDecoration(
          color: p.ground.withValues(alpha: t),
          borderRadius: corners,
          border: rim(p.rule.withValues(alpha: t)),
        ),
        child: child,
      );
    }
    final Color light = _light(p).withValues(alpha: _light(p).a * t);
    final Widget pane = BackdropFilter(
      filter: _glass(20 * t, 1 + 0.5 * t),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.ground.withValues(alpha: 0.72 * t),
          borderRadius: corners,
          border: rim(p.hairline.withValues(alpha: t)),
        ),
        child: CustomPaint(
          foregroundPainter: round
              ? _TopLight(colour: light, radius: radius)
              : _Light(colour: light, edge: edge),
          child: child,
        ),
      ),
    );
    return RepaintBoundary(
      child: round
          ? ClipRRect(borderRadius: corners!, child: pane)
          : ClipRect(child: pane),
    );
  }
}

/// The line of light: white on light paper, a little ink on dark.
Color _light(Paper p) =>
    p.isDark ? p.ink.withValues(alpha: 0.07) : p.sheet.withValues(alpha: 0.75);

/// One line of light, one pixel inside the rim.
class _Light extends CustomPainter {
  _Light({required this.colour, required this.edge})
    : _paint = Paint()
        ..color = colour
        ..strokeWidth = 1;

  final Color colour;
  final GlassEdge edge;
  final Paint _paint;

  @override
  void paint(Canvas canvas, Size size) {
    final double y = edge == GlassEdge.top ? 1.5 : size.height - 1.5;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), _paint);
  }

  @override
  bool shouldRepaint(_Light old) => old.colour != colour || old.edge != edge;
}

/// A tile's face. **Sharp**: white with a hairline under Calm, its kind's
/// [fill] under Pastel - Today's tile exactly. **Frosted**: the sheet at
/// about half over a blur of the band behind it, a soft rim and a line of
/// light along the top, whatever the fill; the band carries the colour.
class TileFace extends StatelessWidget {
  const TileFace({
    super.key,
    required this.child,
    this.fill,
    this.radius = PaperRadius.tile,
  });

  final Widget child;

  /// The kind's fill, under Pastel; null under Calm.
  final Color? fill;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final BorderRadius round = BorderRadius.circular(radius);
    if (!paperFrosted(context)) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: fill ?? p.sheet,
          borderRadius: round,
          border: fill == null ? Border.all(color: p.hairline) : null,
        ),
        child: child,
      );
    }
    return ClipRRect(
      borderRadius: round,
      child: BackdropFilter.grouped(
        filter: _glass(16, 1.4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.sheet.withValues(alpha: p.isDark ? 0.48 : 0.52),
            borderRadius: round,
            border: Border.all(
              color: p.ink.withValues(alpha: p.isDark ? 0.12 : 0.08),
            ),
          ),
          child: CustomPaint(
            foregroundPainter: _TopLight(colour: _light(p), radius: radius),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The line of light along a frosted tile's top, between its corners.
class _TopLight extends CustomPainter {
  _TopLight({required this.colour, required this.radius})
    : _paint = Paint()
        ..color = colour
        ..strokeWidth = 1;

  final Color colour;
  final double radius;
  final Paint _paint;

  @override
  void paint(Canvas canvas, Size size) {
    final double inset = math.min(radius, size.width / 2);
    canvas.drawLine(
      Offset(inset, 1.5),
      Offset(size.width - inset, 1.5),
      _paint,
    );
  }

  @override
  bool shouldRepaint(_TopLight old) =>
      old.colour != colour || old.radius != radius;
}

/// What a run of frosted tiles stands on: a band of soft bars, tilted, in
/// the kinds' fills under Pastel and in the paper's own greys under Calm, so
/// Calm keeps its promise of ink and greys. One shared backdrop for every
/// tile in it. Under Sharp it is its child and nothing more.
class TileBand extends StatelessWidget {
  const TileBand({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!paperFrosted(context)) return child;
    final Paper p = Paper.of(context);
    final List<Color> bars = paperPastel(context)
        ? <Color>[
            p.fillClass,
            p.fillStudy,
            p.fillExercise,
            p.fillPersonal,
            p.fillDeadline,
          ]
        : <Color>[p.sunk, p.hairline, p.sunk, p.rule.withValues(alpha: 0.35)];
    return RepaintBoundary(
      child: CustomPaint(
        painter: _Band(bars),
        child: BackdropGroup(child: child),
      ),
    );
  }
}

/// The bars: 70 tall, 14 apart, tilted nine degrees, each starting at its
/// own place and running off the right edge. **They stay with their
/// tiles**: across the page's width (the scroll view clips the sides) but
/// only 12 above and below the tiles, fading out there, so the rows above
/// and below a band stand on plain paper - a band bleeding under a row was
/// the first render's mistake.
class _Band extends CustomPainter {
  _Band(this.colours)
    : _paints = <Paint>[for (final Color c in colours) Paint()..color = c];

  final List<Color> colours;
  final List<Paint> _paints;
  final Paint _layer = Paint();

  /// Where each bar starts, from the band's left, as the drawing has them.
  static const List<double> _starts = <double>[40, 120, 0, 90, 20];

  /// How far the band reaches past its tiles, above and below.
  static const double _reach = 12;

  @override
  void paint(Canvas canvas, Size size) {
    const double bar = 70;
    const double gap = 14;
    const double over = 48;
    const double left = -96;
    final double right = size.width + 140;
    final Rect bounds = Rect.fromLTRB(
      -400,
      -_reach,
      size.width + 400,
      size.height + _reach,
    );
    final int count = ((size.height + over * 2) / (bar + gap)).ceil() + 1;
    canvas
      ..saveLayer(bounds, _layer)
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-9 * math.pi / 180)
      ..translate(-size.width / 2, -size.height / 2);
    for (int i = 0; i < count; i++) {
      final double top = -over + i * (bar + gap);
      canvas.drawRRect(
        RRect.fromLTRBR(
          left + _starts[i % _starts.length],
          top,
          right,
          top + bar,
          const Radius.circular(22),
        ),
        _paints[i % _paints.length],
      );
    }
    canvas.restore();
    // The fade: everything outside the reach goes, and the last 20 points
    // at each end fall away rather than stopping on a line.
    final double h = bounds.height;
    canvas
      ..drawRect(
        bounds,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // A mask: only the alpha counts, so any of the bars will do.
            colors: <Color>[
              colours.first.withValues(alpha: 0),
              colours.first.withValues(alpha: 1),
              colours.first.withValues(alpha: 1),
              colours.first.withValues(alpha: 0),
            ],
            stops: <double>[0, 20 / h, 1 - 20 / h, 1],
          ).createShader(bounds),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Band old) {
    if (old.colours.length != colours.length) return true;
    for (int i = 0; i < colours.length; i++) {
      if (old.colours[i] != colours[i]) return true;
    }
    return false;
  }
}
