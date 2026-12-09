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

  // ── The marks on the doors' tiles (ADR-0154) ──────────────────────────────
  //
  // One per kind of place a reader can go, each a line drawing on the same
  // grid and at the same weight as the marks above, so a tile on the
  // row in Settings and a place in Ask's *Go to* speak one language.

  /// Searching: a lens and its handle.
  static final GlyphSpec search = GlyphSpec(
    build: () => Path()
      ..addOval(Rect.fromCircle(center: const Offset(10.5, 10.5), radius: 6))
      ..moveTo(15, 15)
      ..lineTo(20, 20),
  );

  /// A list of things to do: three lines, the first two ticked.
  static final GlyphSpec list = GlyphSpec(
    build: () => Path()
      ..moveTo(4, 7)
      ..lineTo(5.6, 8.6)
      ..lineTo(8.4, 5.6)
      ..moveTo(11, 7)
      ..lineTo(20, 7)
      ..moveTo(4, 13)
      ..lineTo(5.6, 14.6)
      ..lineTo(8.4, 11.6)
      ..moveTo(11, 13)
      ..lineTo(20, 13)
      ..moveTo(11, 19)
      ..lineTo(20, 19),
    dots: const [Offset(6.2, 19)],
    dotRadius: 1.3,
  );

  /// A week: a calendar page with its rings and a row of days.
  static final GlyphSpec calendar = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 5, 17, 15.5),
          const Radius.circular(3),
        ),
      )
      ..moveTo(3.5, 10)
      ..lineTo(20.5, 10)
      ..moveTo(8, 3)
      ..lineTo(8, 6.5)
      ..moveTo(16, 3)
      ..lineTo(16, 6.5),
    dots: const [Offset(8, 14.5), Offset(12, 14.5), Offset(16, 14.5)],
    dotRadius: 1.3,
  );

  /// Months ahead: three pages fanned, the front one dated.
  static final GlyphSpec months = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 8, 13, 12.5),
          const Radius.circular(2.5),
        ),
      )
      ..moveTo(7, 5.5)
      ..lineTo(17.5, 5.5)
      ..quadraticBezierTo(19, 5.5, 19, 7)
      ..lineTo(19, 17)
      ..moveTo(10, 3)
      ..lineTo(20, 3)
      ..quadraticBezierTo(21.5, 3, 21.5, 4.5)
      ..lineTo(21.5, 14)
      ..moveTo(3.5, 12)
      ..lineTo(16.5, 12),
  );

  /// The evening: a crescent moon.
  static final GlyphSpec moon = GlyphSpec(
    build: () => Path()
      ..moveTo(15.5, 4)
      ..cubicTo(9.5, 4.2, 5.5, 8.5, 5.5, 13)
      ..cubicTo(5.5, 17.4, 9.1, 20.5, 13.5, 20.5)
      ..cubicTo(16.6, 20.5, 19.2, 18.9, 20.5, 16.5)
      ..cubicTo(14.5, 17.5, 10.5, 11, 15.5, 4)
      ..close(),
  );

  /// A week looked back on: bars of different heights on a base line.
  static final GlyphSpec bars = GlyphSpec(
    build: () => Path()
      ..moveTo(3.5, 20)
      ..lineTo(20.5, 20)
      ..moveTo(7, 20)
      ..lineTo(7, 13)
      ..moveTo(12, 20)
      ..lineTo(12, 6)
      ..moveTo(17, 20)
      ..lineTo(17, 10),
  );

  /// A quiet phone: rings closing on one point.
  static final GlyphSpec focus = GlyphSpec(
    build: () => Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8.5))
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 4.5)),
    dots: const [Offset(12, 12)],
    dotRadius: 1.4,
  );

  /// Something to keep: a plus in a rounded square.
  static final GlyphSpec plus = GlyphSpec(
    build: () => Path()
      ..moveTo(12, 6)
      ..lineTo(12, 18)
      ..moveTo(6, 12)
      ..lineTo(18, 12),
  );

  /// A room recorded: a waveform.
  static final GlyphSpec wave = GlyphSpec(
    build: () => Path()
      ..moveTo(4, 10.5)
      ..lineTo(4, 13.5)
      ..moveTo(8, 7)
      ..lineTo(8, 17)
      ..moveTo(12, 4)
      ..lineTo(12, 20)
      ..moveTo(16, 8)
      ..lineTo(16, 16)
      ..moveTo(20, 10.5)
      ..lineTo(20, 13.5),
  );

  /// Words to listen for: a tag on a string.
  static final GlyphSpec tag = GlyphSpec(
    build: () => Path()
      ..moveTo(4, 4)
      ..lineTo(11.5, 4)
      ..lineTo(20.5, 13)
      ..lineTo(13, 20.5)
      ..lineTo(4, 11.5)
      ..close(),
    dots: const [Offset(8.5, 8.5)],
    dotRadius: 1.6,
  );

  /// One's own topic: a four-pointed star.
  static final GlyphSpec star = GlyphSpec(
    build: () => Path()
      ..moveTo(12, 3)
      ..quadraticBezierTo(13, 11, 21, 12)
      ..quadraticBezierTo(13, 13, 12, 21)
      ..quadraticBezierTo(11, 13, 3, 12)
      ..quadraticBezierTo(11, 11, 12, 3)
      ..close(),
  );

  /// A card of one's own: two cards, one over the other.
  static final GlyphSpec cards = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 8, 13, 12),
          const Radius.circular(2.5),
        ),
      )
      ..moveTo(7.5, 5)
      ..lineTo(18, 5)
      ..quadraticBezierTo(20.5, 5, 20.5, 7.5)
      ..lineTo(20.5, 16),
  );

  /// People together: two heads and shoulders.
  static final GlyphSpec people = GlyphSpec(
    build: () => Path()
      ..addOval(Rect.fromCircle(center: const Offset(9, 8.5), radius: 3.5))
      ..moveTo(2.5, 20)
      ..cubicTo(2.5, 16, 5.5, 14, 9, 14)
      ..cubicTo(12.5, 14, 15.5, 16, 15.5, 20)
      ..moveTo(15.5, 5.5)
      ..cubicTo(17.5, 5.5, 19, 7, 19, 8.8)
      ..cubicTo(19, 10.6, 17.5, 12, 15.5, 12)
      ..moveTo(17.5, 14.4)
      ..cubicTo(19.8, 15, 21.5, 16.8, 21.5, 20),
  );

  /// Handing something on: an arrow leaving a tray.
  static final GlyphSpec share = GlyphSpec(
    build: () => Path()
      ..moveTo(12, 14)
      ..lineTo(12, 3.5)
      ..moveTo(8, 7.5)
      ..lineTo(12, 3.5)
      ..lineTo(16, 7.5)
      ..moveTo(8.5, 10.5)
      ..lineTo(5.5, 10.5)
      ..lineTo(5.5, 20.5)
      ..lineTo(18.5, 20.5)
      ..lineTo(18.5, 10.5)
      ..lineTo(15.5, 10.5),
  );

  /// An AI: a spark with a smaller one beside it.
  static final GlyphSpec spark = GlyphSpec(
    build: () => Path()
      ..moveTo(10, 4)
      ..quadraticBezierTo(11, 11, 17, 12)
      ..quadraticBezierTo(11, 13, 10, 20)
      ..quadraticBezierTo(9, 13, 3, 12)
      ..quadraticBezierTo(9, 11, 10, 4)
      ..close()
      ..moveTo(18, 3)
      ..lineTo(18, 7)
      ..moveTo(16, 5)
      ..lineTo(20, 5),
  );

  /// Another app, connected: a plug.
  static final GlyphSpec plug = GlyphSpec(
    build: () => Path()
      ..moveTo(9, 3.5)
      ..lineTo(9, 8)
      ..moveTo(15, 3.5)
      ..lineTo(15, 8)
      ..moveTo(6, 8)
      ..lineTo(18, 8)
      ..lineTo(18, 11)
      ..cubicTo(18, 14.3, 15.3, 17, 12, 17)
      ..cubicTo(8.7, 17, 6, 14.3, 6, 11)
      ..close()
      ..moveTo(12, 17)
      ..lineTo(12, 21),
  );

  /// The browser: a window with its bar.
  static final GlyphSpec window = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3, 4.5, 18, 15),
          const Radius.circular(3),
        ),
      )
      ..moveTo(3, 9)
      ..lineTo(21, 9),
    dots: const [Offset(6, 6.8), Offset(8.8, 6.8)],
    dotRadius: 0.9,
  );

  /// What the app may read: a shield.
  static final GlyphSpec shield = GlyphSpec(
    build: () => Path()
      ..moveTo(12, 3)
      ..lineTo(19.5, 6)
      ..lineTo(19.5, 11.5)
      ..cubicTo(19.5, 16, 16.4, 19.4, 12, 21)
      ..cubicTo(7.6, 19.4, 4.5, 16, 4.5, 11.5)
      ..lineTo(4.5, 6)
      ..close()
      ..moveTo(8.8, 12)
      ..lineTo(11.2, 14.4)
      ..lineTo(15.4, 9.8),
  );

  /// How it looks: a drop of colour.
  static final GlyphSpec drop = GlyphSpec(
    build: () => Path()
      ..moveTo(12, 3.5)
      ..cubicTo(12, 3.5, 5.5, 10.5, 5.5, 14.5)
      ..cubicTo(5.5, 18.1, 8.4, 21, 12, 21)
      ..cubicTo(15.6, 21, 18.5, 18.1, 18.5, 14.5)
      ..cubicTo(18.5, 10.5, 12, 3.5, 12, 3.5)
      ..close(),
  );

  /// A photo: a camera's body and its lens (ADR-0177's *Photo*).
  static final GlyphSpec photo = GlyphSpec(
    build: () => Path()
      ..moveTo(4, 8)
      ..lineTo(7.5, 8)
      ..lineTo(9, 5.5)
      ..lineTo(15, 5.5)
      ..lineTo(16.5, 8)
      ..lineTo(20, 8)
      ..lineTo(20, 19)
      ..lineTo(4, 19)
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(12, 13.2), radius: 3.4)),
  );

  /// A rhythm: a clock face.
  static final GlyphSpec clock = GlyphSpec(
    build: () => Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8.5))
      ..moveTo(12, 7)
      ..lineTo(12, 12)
      ..lineTo(15.5, 14),
  );

  /// A reminder: a bell, its clapper under it. Day one's *Remind you at the
  /// right moment* (ADR-0209).
  static final GlyphSpec bell = GlyphSpec(
    build: () => Path()
      ..moveTo(12, 4)
      ..arcToPoint(
        const Offset(7, 9),
        radius: const Radius.circular(5),
        clockwise: false,
      )
      ..lineTo(7, 13)
      ..lineTo(5, 16)
      ..lineTo(19, 16)
      ..lineTo(17, 13)
      ..lineTo(17, 9)
      ..arcToPoint(
        const Offset(12, 4),
        radius: const Radius.circular(5),
        clockwise: false,
      )
      ..close()
      ..moveTo(10, 19)
      ..arcToPoint(
        const Offset(14, 19),
        radius: const Radius.circular(2),
        clockwise: false,
      ),
  );

  /// Practice: a flame, the heat a skill keeps (ADR-0153).
  static final GlyphSpec flame = GlyphSpec(
    build: () => Path()
      ..moveTo(12, 21)
      ..cubicTo(8.1, 21, 5.5, 18.3, 5.5, 14.8)
      ..cubicTo(5.5, 10.5, 9.5, 8.5, 10.5, 3)
      ..cubicTo(13.5, 5, 15, 8, 14.6, 10.8)
      ..cubicTo(15.8, 10.3, 16.6, 9.2, 16.9, 8)
      ..cubicTo(18, 9.6, 18.5, 12.2, 18.5, 14.8)
      ..cubicTo(18.5, 18.3, 15.9, 21, 12, 21)
      ..close(),
  );

  /// Your data: a drawer, opened.
  static final GlyphSpec archive = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 4, 17, 5),
          const Radius.circular(1.5),
        ),
      )
      ..moveTo(5, 9)
      ..lineTo(5, 20)
      ..lineTo(19, 20)
      ..lineTo(19, 9)
      ..moveTo(10, 13)
      ..lineTo(14, 13),
  );

  /// A document: a page with a line of title and two of text.
  static final GlyphSpec page = GlyphSpec(
    build: () => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(5, 3, 14, 18),
          const Radius.circular(2.5),
        ),
      )
      ..moveTo(8.5, 8)
      ..lineTo(15.5, 8)
      ..moveTo(8.5, 12)
      ..lineTo(15.5, 12)
      ..moveTo(8.5, 16)
      ..lineTo(12.5, 16),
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
