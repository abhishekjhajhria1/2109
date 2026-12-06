/// The redo's drawn objects (ADR-0191): bold filled pictograms on a 24 grid,
/// and the pen marks - a hand-drawn ring, a check, a strike - a row ticks
/// with.
///
/// Transcribed from the approved drawing's `PICT` table, path for path, so
/// the phone draws what the founder said yes to. **Never a font character
/// or an emoji** (`flutter-craft`): a glyph font can put a colour where the
/// page has none.
///
/// The paths are SVG path data, read by [svgPath] - a small reader for the
/// commands these use (M L H V C Q A Z, absolute and relative), not a
/// general SVG library: the app keeps its two dependencies.
library;

import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/widgets.dart';

/// One pictogram: filled paths on a 24 grid, the even-odd rule where a path
/// carries a hole.
@immutable
class Pict {
  const Pict(this.paths, {this.evenOdd = true});

  /// SVG path data, each drawn filled.
  final List<String> paths;

  /// Whether holes punch through: the photo's frame, the PDF's corner.
  final bool evenOdd;
}

String _c(double cx, double cy, double r) =>
    'M${cx - r} ${cy}a$r $r 0 1 0 ${2 * r} 0a$r $r 0 1 0 ${-2 * r} 0Z';

/// The drawing's objects, by the names its rows use.
abstract final class Picts {
  static final Pict photo = Pict(<String>[
    'M4.6 4H19.4Q22 4 22 6.6V17.4Q22 20 19.4 20H4.6Q2 20 2 17.4V6.6Q2 4 4.6 '
        '4ZM4.6 17.4L9.6 10.4L13.2 15L15.4 12.4L19.4 17.4Z${_c(16, 8.4, 1.8)}',
  ]);
  static const Pict scan = Pict(<String>[
    'M2 8V4.6Q2 2 4.6 2H8V4.4H4.4V8ZM16 2H19.4Q22 2 22 4.6V8H19.6V4.4H16ZM2 '
        '16H4.4V19.6H8V22H4.6Q2 22 2 19.4ZM19.6 16H22V19.4Q22 22 19.4 22H16V19.6'
        'H19.6Z',
    'M7.4 6.6H14.4L16.6 8.8V17.4H7.4Z',
  ], evenOdd: false);
  static const Pict mic = Pict(<String>[
    'M8.6 5.4A3.4 3.4 0 0 1 15.4 5.4V11.4A3.4 3.4 0 0 1 8.6 11.4Z',
    'M5.2 10.4H7.4A4.6 4.6 0 0 0 16.6 10.4H18.8A6.8 6.8 0 0 1 13.1 17.2V19.6'
        'H16V21.8H8V19.6H10.9V17.2A6.8 6.8 0 0 1 5.2 10.4Z',
  ], evenOdd: false);
  static const Pict pdf = Pict(<String>[
    'M6.4 2H14.2L19.6 7.4V20Q19.6 22 17.6 22H6.4Q4.4 22 4.4 20V4Q4.4 2 6.4 '
        '2ZM13.4 3.4V8.2H18.2ZM7 12.6H17V16.6H7Z',
  ]);
  static const Pict glass = Pict(<String>[
    'M4.8 2.6H19.2L17.4 20.2Q17.2 22 15.4 22H8.6Q6.8 22 6.6 20.2ZM7.2 4.8H16.8'
        'L16.2 10.8Q14.1 9.6 12 10.8Q9.9 12 7.8 10.8Z',
  ]);
  static const Pict bubble = Pict(<String>[
    'M4.6 3.4H19.4Q22 3.4 22 6V14Q22 16.6 19.4 16.6H11.2L6.2 21V16.6H4.6Q2 '
        '16.6 2 14V6Q2 3.4 4.6 3.4ZM6 7.4H18V9.2H6ZM6 11H14V12.8H6Z',
  ]);
  static const Pict calendar = Pict(<String>[
    'M5 4.6H19Q21 4.6 21 6.6V19Q21 21 19 21H5Q3 21 3 19V6.6Q3 4.6 5 4.6ZM3 9'
        'H21V10.8H3Z',
    'M7 2.2H9.2V7H7ZM14.8 2.2H17V7H14.8Z',
  ]);
  static final Pict clear = Pict(<String>[
    '${_c(12, 12, 10.4)}M7.1 12.6L8.7 11L10.9 13.2L15.6 8.4L17.2 10L10.9 '
        '16.4Z',
  ]);
  static const Pict board = Pict(<String>[
    'M3.6 3H20.4Q22 3 22 4.6V14.4Q22 16 20.4 16H3.6Q2 16 2 14.4V4.6Q2 3 3.6 '
        '3ZM5.8 7H12.8V8.9H5.8ZM5.8 10.6H16.4V12.5H5.8Z',
    'M6.6 16H8.9L7 21.6H4.7ZM15.1 16H17.4L19.3 21.6H17Z',
  ]);
  static const Pict dumbbell = Pict(<String>[
    'M7.6 10.8H16.4V13.2H7.6Z',
    'M4.7 6H7.1Q8.2 6 8.2 7.1V16.9Q8.2 18 7.1 18H4.7Q3.6 18 3.6 16.9V7.1Q3.6 '
        '6 4.7 6Z',
    'M16.9 6H19.3Q20.4 6 20.4 7.1V16.9Q20.4 18 19.3 18H16.9Q15.8 18 15.8 16.9'
        'V7.1Q15.8 6 16.9 6Z',
    'M1.6 8.6H3V15.4H1.6Q.8 15.4 .8 14.6V9.4Q.8 8.6 1.6 8.6ZM21 8.6H22.4Q23.2 '
        '8.6 23.2 9.4V14.6Q23.2 15.4 22.4 15.4H21Z',
  ], evenOdd: false);
  static const Pict flag = Pict(<String>[
    'M4.4 2.6Q4.4 1.6 5.5 1.6Q6.6 1.6 6.6 2.6V21.4H4.4Z',
    'M6.6 3.4C9.4 1.9 11.8 4.4 14.6 3.3C16.4 2.6 18 2.4 20 3V13.2C18 12.6 '
        '16.4 12.8 14.6 13.5C11.8 14.6 9.4 12.1 6.6 13.6Z',
    'M2.4 20.2H8.6Q9.6 20.2 9.6 21.2V22.4H1.4V21.2Q1.4 20.2 2.4 20.2Z',
  ], evenOdd: false);
  static const Pict note = Pict(<String>[
    'M8 2.2H18.2Q20.4 2.2 20.4 4.4V19.6Q20.4 21.8 18.2 21.8H8Q5.8 21.8 5.8 '
        '19.6V4.4Q5.8 2.2 8 2.2ZM10 7H17V8.8H10ZM10 10.8H17V12.6H10ZM10 14.6H14.6'
        'V16.4H10Z',
    'M3.2 5.2H7.6V7.4H3.2Q2.1 7.4 2.1 6.3Q2.1 5.2 3.2 5.2ZM3.2 10.9H7.6V13.1'
        'H3.2Q2.1 13.1 2.1 12Q2.1 10.9 3.2 10.9ZM3.2 16.6H7.6V18.8H3.2Q2.1 18.8 '
        '2.1 17.7Q2.1 16.6 3.2 16.6Z',
  ]);
}

/// The pen marks, stroked rather than filled.
abstract final class PenMarks {
  /// A circle drawn in one go: it does not quite close, it runs on past its
  /// start (the drawing's `loop(12, 12, 8.6, ...)`).
  static final Path ring = _loop(
    12,
    12,
    8.6,
    start: -2.2,
    sweep: math.pi * 2 * 1.07,
    wob: 0.04,
    drift: -0.045,
  );

  /// The check, one stroke.
  static final Path check = svgPath(
    'M7.3 12.5C8.7 13.8 9.8 15 10.8 16.6C12.7 12.8 14.9 9.9 17.9 7',
  );

  /// The strike through a ticked title, on a 100 x 10 box stretched to the
  /// title's width.
  static final Path strike = svgPath(
    'M1 6.4C16 5.2 30 6.9 47 5.8C64 4.8 82 6.2 99 4.9',
  );

  /// The small chevron on a row that opens a page of its own, 20 x 20.
  static final Path chevron = svgPath(
    'M7.6 4.8C9.6 6.5 11.3 8.2 12.8 10C11.3 11.8 9.6 13.5 7.6 15.2',
  );

  /// The plus on the + Ask key, 18 x 18.
  static final Path plus = svgPath('M9 3.2V14.8M3.2 9H14.8');

  static Path _loop(
    double cx,
    double cy,
    double r, {
    required double start,
    required double sweep,
    required double wob,
    required double drift,
    int steps = 36,
  }) {
    final List<Offset> p = <Offset>[
      for (int i = 0; i <= steps; i++)
        () {
          final double t = i / steps;
          final double a = start + sweep * t;
          final double rr = r * (1 + wob * math.sin(a * 2 + 0.8) + drift * t);
          return Offset(cx + rr * math.cos(a), cy + rr * math.sin(a));
        }(),
    ];
    // Catmull-Rom through the points, as cubic Beziers.
    final Path path = Path()..moveTo(p[0].dx, p[0].dy);
    for (int i = 0; i < p.length - 1; i++) {
      final Offset p0 = i > 0 ? p[i - 1] : p[i];
      final Offset p1 = p[i];
      final Offset p2 = p[i + 1];
      final Offset p3 = i + 2 < p.length ? p[i + 2] : p2;
      final Offset c1 = p1 + (p2 - p0) / 6;
      final Offset c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path;
  }
}

/// The first [fraction] of [path]'s length, as a pen would have drawn it so
/// far.
Path drawnPart(Path path, double fraction) {
  final Path out = Path();
  if (fraction <= 0) return out;
  for (final PathMetric m in path.computeMetrics()) {
    out.addPath(
      m.extractPath(0, m.length * fraction.clamp(0.0, 1.0)),
      Offset.zero,
    );
  }
  return out;
}

/// Draws a [Pict] at [size], in [color].
class PictView extends StatelessWidget {
  const PictView(this.pict, {super.key, this.size = 32, this.color});

  final Pict pict;
  final double size;

  /// Ink when null - the caller reads the palette.
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _PictPainter(pict, color ?? const Color(0xFF1F2328)),
    ),
  );
}

class _PictPainter extends CustomPainter {
  _PictPainter(this.pict, this.color);

  final Pict pict;
  final Color color;

  static final Map<String, Path> _read = <String, Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    final double k = size.width / 24;
    canvas.save();
    canvas.scale(k, k);
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    for (final String d in pict.paths) {
      final Path path = _read.putIfAbsent(d, () => svgPath(d))
        ..fillType = pict.evenOdd ? PathFillType.evenOdd : PathFillType.nonZero;
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PictPainter old) =>
      old.pict != pict || old.color != color;
}

/// Reads SVG path data into a [Path]: M L H V C Q A Z, absolute and relative,
/// with implicit repeats. Enough for the drawing's paths and no more.
Path svgPath(String d) {
  final Path path = Path();
  final RegExp token = RegExp(
    r'[MmLlHhVvCcQqAaZz]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
  );
  final List<String> t = token
      .allMatches(d)
      .map((Match m) => m.group(0)!)
      .toList();
  int i = 0;
  String cmd = 'M';
  double x = 0, y = 0, sx = 0, sy = 0;
  bool isCmd(String s) => RegExp(r'^[A-Za-z]$').hasMatch(s);
  double n() => double.parse(t[i++]);
  bool flag() {
    // Arc flags can run together with what follows ("01" is 0 then 1); the
    // tokenizer keeps them apart because each is followed by a space here.
    return n() != 0;
  }

  while (i < t.length) {
    if (isCmd(t[i])) cmd = t[i++];
    final bool rel = cmd == cmd.toLowerCase();
    switch (cmd.toUpperCase()) {
      case 'M':
        x = (rel ? x : 0) + n();
        y = (rel ? y : 0) + n();
        path.moveTo(x, y);
        sx = x;
        sy = y;
        // Further pairs after a move are lines.
        cmd = rel ? 'l' : 'L';
      case 'L':
        x = (rel ? x : 0) + n();
        y = (rel ? y : 0) + n();
        path.lineTo(x, y);
      case 'H':
        x = (rel ? x : 0) + n();
        path.lineTo(x, y);
      case 'V':
        y = (rel ? y : 0) + n();
        path.lineTo(x, y);
      case 'C':
        final double x1 = (rel ? x : 0) + n(), y1 = (rel ? y : 0) + n();
        final double x2 = (rel ? x : 0) + n(), y2 = (rel ? y : 0) + n();
        final double ex = (rel ? x : 0) + n(), ey = (rel ? y : 0) + n();
        path.cubicTo(x1, y1, x2, y2, ex, ey);
        x = ex;
        y = ey;
      case 'Q':
        final double x1 = (rel ? x : 0) + n(), y1 = (rel ? y : 0) + n();
        final double ex = (rel ? x : 0) + n(), ey = (rel ? y : 0) + n();
        path.quadraticBezierTo(x1, y1, ex, ey);
        x = ex;
        y = ey;
      case 'A':
        final double rx = n(), ry = n(), rot = n();
        final bool large = flag(), sweep = flag();
        final double ex = (rel ? x : 0) + n(), ey = (rel ? y : 0) + n();
        path.arcToPoint(
          Offset(ex, ey),
          radius: Radius.elliptical(rx, ry),
          rotation: rot,
          largeArc: large,
          clockwise: sweep,
        );
        x = ex;
        y = ey;
      case 'Z':
        path.close();
        x = sx;
        y = sy;
      default:
        i++;
    }
  }
  return path;
}

/// Strokes one of the [PenMarks] at [size], drawn on a [box] x [box] grid -
/// the row's chevron, 20 x 20.
class PenView extends StatelessWidget {
  const PenView(
    this.mark, {
    super.key,
    this.box = 20,
    this.size = 20,
    this.stroke = 1.8,
    required this.color,
  });

  final Path mark;
  final double box;
  final double size;
  final double stroke;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _PenPainter(mark, box, stroke, color)),
  );
}

class _PenPainter extends CustomPainter {
  _PenPainter(this.mark, this.box, this.stroke, Color color)
    : _paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = stroke
        ..color = color;

  final Path mark;
  final double box;
  final double stroke;
  final Paint _paint;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / box);
    canvas.drawPath(mark, _paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PenPainter old) =>
      old.mark != mark ||
      old.box != box ||
      old.stroke != stroke ||
      old._paint.color != _paint.color;
}
