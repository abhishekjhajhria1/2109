/// Glyphs, as stroke paths on a 24-unit grid.
///
/// **Never a font character, and never an emoji.** An icon font can draw a
/// coloured glyph where a temperature was meant to be the only colour on the
/// screen, which breaks the one rule the palette has — and it breaks it on some
/// devices and not others, which is worse than breaking it everywhere.
///
/// Every glyph here is square. The one that is not — the chevron — carries its
/// own aspect and is scaled by *height*, because scaling a 8x13 box by width
/// makes it 23% too big and 23% too heavy. That was a real bug.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'metrics.dart';

/// One glyph: strokes on a 24 grid, plus any filled dots.
///
/// Dots are separate from the path because a filled 2-unit disc and a 2-unit
/// stroke are different marks, and a `Path` cannot hold both fill and stroke.
@immutable
class GlyphSpec {
  const GlyphSpec({
    required this.build,
    this.dots = const [],
    this.dotRadius = 2.0,
  });

  /// Draws the strokes into a fresh path on the 24 grid.
  final Path Function() build;

  /// Filled discs, on the same grid.
  final List<Offset> dots;

  /// The radius of each dot, on the same grid.
  final double dotRadius;
}

/// The glyph set. Four destinations and the handful of marks a row needs.
abstract final class Glyphs {
  /// Today: something above the horizon. A day, stated as a sky.
  static final GlyphSpec today = GlyphSpec(
    build: () => Path()
      ..moveTo(3, 19)
      ..lineTo(21, 19),
    dots: const [Offset(12, 10)],
    dotRadius: 4,
  );

  /// Path: a route with a start and an end, climbing.
  static final GlyphSpec path = GlyphSpec(
    build: () => Path()
      ..moveTo(5, 19)
      ..cubicTo(5, 13.5, 9.5, 13.5, 12, 12)
      ..cubicTo(14.5, 10.5, 19, 10.5, 19, 5),
    dots: const [Offset(5, 19), Offset(19, 5)],
    dotRadius: 2.2,
  );

  /// Map: three stars and the threads between them. A constellation, which is
  /// the whole metaphor in one mark.
  static final GlyphSpec map = GlyphSpec(
    build: () => Path()
      ..moveTo(5, 17)
      ..lineTo(11.5, 6.5)
      ..lineTo(19, 13.5),
    dots: const [Offset(5, 17), Offset(11.5, 6.5), Offset(19, 13.5)],
    dotRadius: 2.4,
  );

  /// Ask: a word bubble with a point in it - somebody to ask, and the one
  /// thing that matters in the answer (ADR-0150).
  static final GlyphSpec ask = GlyphSpec(
    build: () => Path()
      ..moveTo(7, 5)
      ..lineTo(17, 5)
      ..arcToPoint(const Offset(20, 8), radius: const Radius.circular(3))
      ..lineTo(20, 13)
      ..arcToPoint(const Offset(17, 16), radius: const Radius.circular(3))
      ..lineTo(12, 16)
      ..lineTo(8, 19.5)
      ..lineTo(8, 16)
      ..lineTo(7, 16)
      ..arcToPoint(const Offset(4, 13), radius: const Radius.circular(3))
      ..lineTo(4, 8)
      ..arcToPoint(const Offset(7, 5), radius: const Radius.circular(3))
      ..close(),
    dots: const [Offset(12, 10.5)],
    dotRadius: 1.7,
  );

  /// You: one point at the centre of its own sky.
  static final GlyphSpec you = GlyphSpec(
    build: () =>
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8)),
    dots: const [Offset(12, 12)],
    dotRadius: 2.6,
  );

  /// An inbox: a tray with an opening.
  static final GlyphSpec inbox = GlyphSpec(
    build: () => Path()
      ..moveTo(4, 12)
      ..lineTo(8.5, 12)
      ..lineTo(10, 15)
      ..lineTo(14, 15)
      ..lineTo(15.5, 12)
      ..lineTo(20, 12)
      ..moveTo(4, 12)
      ..lineTo(6.5, 5.5)
      ..lineTo(17.5, 5.5)
      ..lineTo(20, 12)
      ..lineTo(20, 18)
      ..lineTo(4, 18)
      ..close(),
  );

  /// A card to review: a rectangle with a fold.
  static final GlyphSpec review = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 6, 17, 12),
          const Radius.circular(2.5),
        ),
      )
      ..moveTo(3.5, 10.5)
      ..lineTo(20.5, 10.5),
  );

  /// A note: a leaf of paper, its corner turned, with writing on it.
  static final GlyphSpec note = GlyphSpec(
    build: () => Path()
      ..moveTo(6, 3.5)
      ..lineTo(14.5, 3.5)
      ..lineTo(18.5, 7.5)
      ..lineTo(18.5, 20.5)
      ..lineTo(6, 20.5)
      ..close()
      ..moveTo(14.5, 3.5)
      ..lineTo(14.5, 7.5)
      ..lineTo(18.5, 7.5)
      ..moveTo(9, 12)
      ..lineTo(15.5, 12)
      ..moveTo(9, 16)
      ..lineTo(13, 16),
  );

  /// A voice: a capsule on a stand. A microphone, drawn as one line.
  static final GlyphSpec voice = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(9, 3, 6, 11),
          const Radius.circular(3),
        ),
      )
      ..moveTo(5.5, 11.5)
      ..cubicTo(5.5, 15.6, 8.4, 18, 12, 18)
      ..cubicTo(15.6, 18, 18.5, 15.6, 18.5, 11.5)
      ..moveTo(12, 18)
      ..lineTo(12, 21),
  );

  /// A link: two threads holding on to each other. What points at a note.
  static final GlyphSpec thread = GlyphSpec(
    build: () => Path()
      ..moveTo(10.5, 13.5)
      ..cubicTo(12, 15, 14.4, 15, 15.9, 13.5)
      ..lineTo(18.4, 11)
      ..cubicTo(19.9, 9.5, 19.9, 7.1, 18.4, 5.6)
      ..cubicTo(16.9, 4.1, 14.5, 4.1, 13, 5.6)
      ..moveTo(13.5, 10.5)
      ..cubicTo(12, 9, 9.6, 9, 8.1, 10.5)
      ..lineTo(5.6, 13)
      ..cubicTo(4.1, 14.5, 4.1, 16.9, 5.6, 18.4)
      ..cubicTo(7.1, 19.9, 9.5, 19.9, 11, 18.4),
  );

  /// The arrow that ends a row on the ground rather than in a panel
  /// (ADR-0054). Square, and drawn rather than typed: a `→` from a font is a
  /// character a fallback font may replace with a coloured one.
  static final GlyphSpec arrow = GlyphSpec(
    build: () => Path()
      ..moveTo(5, 12)
      ..lineTo(19, 12)
      ..moveTo(13.5, 6.5)
      ..lineTo(19, 12)
      ..lineTo(13.5, 17.5),
  );

  /// The way out of a mode - a small X on the same 24 grid, so its stroke
  /// weight matches every other mark rather than a font's idea of an X.
  ///
  /// Here rather than in one screen because two modes need it and a mode with
  /// no drawn way out is one a reader can only leave with system back, which
  /// iOS does not have.
  static final GlyphSpec close = GlyphSpec(
    build: () => Path()
      ..moveTo(6, 6)
      ..lineTo(18, 18)
      ..moveTo(18, 6)
      ..lineTo(6, 18),
  );

  /// A box in a note, not ticked (ADR-0110). Drawn rather than typed, as
  /// [arrow] is: a `☐` from a font is a character a fallback may colour.
  static final GlyphSpec box = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(4.5, 4.5, 15, 15),
          const Radius.circular(3.5),
        ),
      ),
  );

  /// The same box, ticked. **Shape, never colour**, says it is done: the tick
  /// is ink like the box around it (I-35).
  static final GlyphSpec ticked = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(4.5, 4.5, 15, 15),
          const Radius.circular(3.5),
        ),
      )
      ..moveTo(8.2, 12.3)
      ..lineTo(10.9, 15)
      ..lineTo(15.9, 9.2),
  );

  /// Settings: a gear (ADR-0117), the one mark everybody already reads as
  /// *the switches*. Eight teeth around a hub, drawn as one closed stroke so
  /// it weighs what the other marks weigh.
  static final GlyphSpec gear = GlyphSpec(
    build: () {
      const int teeth = 8;
      const double outer = 9.6;
      const double inner = 7.2;
      const Offset c = Offset(12, 12);
      final Path path = Path();
      for (int i = 0; i < teeth * 4; i++) {
        // Each tooth is four corners: rising flank, top, top, falling flank.
        final double a = (i / (teeth * 4)) * 2 * math.pi - math.pi / 2;
        final bool high = i % 4 == 1 || i % 4 == 2;
        final double r = high ? outer : inner;
        final Offset at = c + Offset(math.cos(a) * r, math.sin(a) * r);
        if (i == 0) {
          path.moveTo(at.dx, at.dy);
        } else {
          path.lineTo(at.dx, at.dy);
        }
      }
      return path
        ..close()
        ..addOval(Rect.fromCircle(center: c, radius: 3));
    },
  );

  /// The chevron that ends a row. **Not square** — an 8x13 box.
  static final GlyphSpec chevron = GlyphSpec(
    build: () => Path()
      ..moveTo(2.5, 1.5)
      ..lineTo(8, 6.5)
      ..lineTo(2.5, 11.5),
  );
}

/// Draws a [GlyphSpec] at [size], stroked at the weight the grid implies.
///
/// The stroke is 2.0 units on a 24 grid, so it scales with the glyph: at an
/// 18pt glyph the line is 1.5pt, which is what keeps a small mark from looking
/// like a heavy one. Passing the weight as a logical constant instead is how a
/// glyph ends up correct at one size and wrong at every other.
class Glyph extends StatelessWidget {
  const Glyph(
    this.spec, {
    super.key,
    required this.size,
    required this.color,
    this.grid = 24,
    this.weight,
  });

  /// Which mark.
  final GlyphSpec spec;

  /// The drawn size, in logical points. For a non-square glyph this is the
  /// **height**, and the width follows from the grid's aspect.
  final double size;

  /// The colour. Ink, unless the mark is itself a temperature.
  final Color color;

  /// The coordinate space the spec was drawn in. 24 for everything square; the
  /// chevron overrides it.
  final double grid;

  /// The stroke weight in **device** points.
  ///
  /// Defaults to what 2.0-on-a-24-grid comes to at this [size]. It has to be
  /// stated in device points rather than grid units, because a glyph on a
  /// 13-unit grid drawn at 13pt would otherwise get a 2.0pt stroke where an
  /// 18pt square glyph gets 1.5 — the same nominal weight rendering 33% heavier,
  /// which is what made the chevron the loudest mark on a quiet row.
  final double? weight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GlyphPainter(
        spec: spec,
        color: color,
        grid: grid,
        size: size,
        weight: weight ?? M.stroke * size / 24,
      ),
      isComplex: false,
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter({
    required this.spec,
    required this.color,
    required this.grid,
    required this.size,
    required this.weight,
  });

  final GlyphSpec spec;
  final Color color;
  final double grid;
  final double size;
  final double weight;

  /// Cached, not allocated per paint. Allocating a `Paint` per frame is the most
  /// common jank source in this kind of drawing.
  ///
  /// The width is converted back out of grid space, so the mark lands at
  /// [weight] device points whatever grid it was drawn on.
  late final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true
    ..color = color
    ..strokeWidth = weight * grid / size;

  late final Paint _fill = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = true
    ..color = color;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final double k = size / grid;
    canvas.save();
    canvas.scale(k);
    canvas.drawPath(spec.build(), _stroke);
    for (final Offset dot in spec.dots) {
      canvas.drawCircle(dot, spec.dotRadius, _fill);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.color != color ||
      old.size != size ||
      old.weight != weight ||
      !identical(old.spec, spec);
}
