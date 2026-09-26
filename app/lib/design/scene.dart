/// The landscape at the top of Today (ADR-0094).
///
/// **The core composes it; this draws it.** `brain_scene` answers which
/// elements appear, where and in what state - a mountain per path, a tree per
/// concept at its temperature, mist for what is slipping, a lantern per piece
/// of today's work, the season - and this file is the library of how each one
/// looks. Nothing here decides what a reader's scene contains.
///
/// ## Ink, and colour only where it means something
///
/// Drawn as ink-wash landscape is drawn: mountains as washes that fade into
/// paper at their feet, hills as a brush line with a little tone under it,
/// mist as the paper itself showing through. **The only colour is foliage**,
/// and foliage is a concept's temperature - a mastered pine is the mastered
/// teal, a young one the encoded amber, a sapling the seen rust, a bare tree's
/// falling leaves the cooling plum. Colour means how well something is known
/// and nothing else (ADR-0053), so a forest in autumn tones is simply what a
/// reader who is learning looks like.
///
/// On paper the land is paper; at night the land is the dark and the sky above
/// it is faintly lit, because a night landscape is silhouettes against a
/// glowing horizon, not white lines on black.
///
/// ## Where things stand
///
/// A tree's `x` and `depth` are the core's, and they are the sky's own two
/// hashes, so a concept's tree grows beneath where its star was. Everything
/// else that needs a position - the hills' line, the season's specks - is a
/// pure function of the scene and the size, so the same answer paints the same
/// picture every time. Nothing here moves on its own.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import 'skin.dart';
import 'sky.dart' show hashToUnit;
import 'tokens.dart';

// ---------------------------------------------------------------------------
// The widget
// ---------------------------------------------------------------------------

/// Paints a [SceneView] with the [Moon] in its sky.
class SceneCanvas extends StatelessWidget {
  const SceneCanvas({super.key, required this.scene, this.moon});

  final SceneView scene;

  /// The moon, or null with no path (ADR-0092).
  final Moon? moon;

  @override
  Widget build(BuildContext context) {
    final Palette palette = Skin.of(context);
    return RepaintBoundary(
      child: CustomPaint(
        painter: ScenePainter(scene: scene, moon: moon, palette: palette),
        size: Size.infinite,
      ),
    );
  }
}

/// Where the land lies, as fractions of the scene's height.
///
/// Public so a test can check an element against the line it stands on
/// without re-deriving it.
abstract final class Land {
  /// The foot of the mountains, hidden behind the hills.
  static const double peakFoot = 0.74;

  /// How tall the tallest mountain may stand, as a share of the height.
  static const double peakRise = 0.56;

  /// The far hill's ridge, on average.
  static const double farRidge = 0.57;

  /// The near hill's ridge, on average.
  static const double nearRidge = 0.72;

  /// What the foreground keeps clear at the bottom edge.
  static const double rulerRoom = 5;
}

/// The painter. Public for tests and for the camera; a screen uses
/// [SceneCanvas].
class ScenePainter extends CustomPainter {
  ScenePainter({required this.scene, required this.palette, this.moon});

  final SceneView scene;
  final Palette palette;
  final Moon? moon;

  /// Cached, never allocated per element.
  final Paint _fill = Paint()..isAntiAlias = true;
  final Paint _line = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// A number per reader for the hills' line: their paths, so two readers on
  /// two paths do not stand in the same valley, and one reader's valley does
  /// not change until what they follow does.
  late final String _seed = scene.peaks.isEmpty
      ? 'valley'
      : scene.peaks.map((ScenePeak p) => p.exam).join('+');

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final double w = size.width;
    final double h = size.height;

    _paintSky(canvas, size);

    // Tallest first, so a smaller path stands in front of a larger one.
    final List<ScenePeak> peaks = <ScenePeak>[...scene.peaks]
      ..sort((ScenePeak a, ScenePeak b) => b.height.compareTo(a.height));
    for (final ScenePeak peak in peaks) {
      _paintPeak(canvas, size, peak);
    }

    // **The moon is left unpainted in the wash**, as an ink painter leaves
    // it: a clear circle of ground a little wider than the moon, then the
    // moon. So a range that runs under it never clips the share it shows.
    final Moon? m = moon;
    if (m != null) {
      canvas.drawCircle(m.centre, m.radius + 3, _fill..color = palette.ground);
      _paintMoon(canvas, m, palette);
    }

    _paintMist(canvas, w, h * (Land.peakFoot - 0.20), h * Land.farRidge + 6);
    _paintHill(canvas, size, far: true);

    final List<SceneTree> far = <SceneTree>[];
    final List<SceneTree> near = <SceneTree>[];
    for (final SceneTree t in scene.trees) {
      (t.depth < 0.5 ? far : near).add(t);
    }
    for (final SceneTree t in far) {
      _paintTree(canvas, size, t);
    }

    _paintMist(canvas, w, h * Land.nearRidge - 16, h * Land.nearRidge + 2);
    _paintHill(canvas, size, far: false);
    for (final SceneTree t in near) {
      _paintTree(canvas, size, t);
    }

    _paintLanterns(canvas, size);
    _paintSeason(canvas, size);
  }

  // ---- the sky ------------------------------------------------------------

  void _paintSky(Canvas canvas, Size size) {
    final Rect all = Offset.zero & size;
    // The ground first, always: a blur further down samples the layer, and
    // with nothing opaque under it a glow can pull in whatever else the layer
    // holds (see `_paintDust` in `sky.dart`).
    canvas.drawRect(all, _fill..color = palette.ground);
    if (palette.isDark) {
      // Night: the horizon faintly lit, so the land can stand against it.
      final Rect glow = Rect.fromLTWH(0, 0, size.width, size.height * 0.82);
      canvas.drawRect(
        glow,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              palette.ground,
              Color.lerp(palette.ground, palette.ink, 0.075)!,
            ],
          ).createShader(glow),
      );
    }
    // A few specks in the upper sky: the field, not concepts - concepts are
    // trees now - and fainter than anything that means something.
    _fill.color = palette.unlit.withValues(alpha: palette.isDark ? 0.7 : 0.5);
    final int count = (size.width * size.height * 0.42 / 1400).round();
    for (int i = 0; i < count; i++) {
      canvas.drawCircle(
        Offset(
          hashToUnit('sky-$i', 7) * size.width,
          hashToUnit('sky-$i', 13) * size.height * 0.42,
        ),
        palette.isDark ? 1.0 : 0.9,
        _fill,
      );
    }
  }

  // ---- mountains ----------------------------------------------------------

  /// One path's mountain: a wash that is darker the more of the path the
  /// reader could recall, fading into paper at its feet.
  void _paintPeak(Canvas canvas, Size size, ScenePeak peak) {
    final double h = size.height;
    final double foot = h * Land.peakFoot;
    final double rise = math.max(18, peak.height * h * Land.peakRise);
    final double cx = peak.x * size.width;
    final Path ridge = _mountain(cx, foot, rise, peak.form, peak.exam);
    final Path outline = Path.from(ridge)..close();

    final double ink = 0.10 + 0.18 * peak.recall;
    final Rect box = Rect.fromLTRB(0, foot - rise, size.width, foot);
    final Color top = palette.isDark
        ? Color.lerp(palette.ground, palette.ink, 0.10 + 0.12 * peak.recall)!
        : palette.ink.withValues(alpha: ink);
    final Color bottom = palette.isDark
        ? Color.lerp(palette.ground, palette.ink, 0.075)!
        : palette.ink.withValues(alpha: 0);
    canvas.drawPath(
      outline,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[top, bottom],
        ).createShader(box),
    );

    if (scene.season == 'winter') {
      // Snow on the upper third, cut to the mountain's own outline.
      canvas.save();
      canvas.clipPath(outline);
      canvas.drawRect(
        Rect.fromLTRB(0, foot - rise - 2, size.width, foot - rise * 0.70),
        _fill
          ..color = palette.isDark
              ? Color.lerp(palette.ground, palette.ink, 0.55)!
              : palette.surface,
      );
      canvas.restore();
    }

    // The ridge: the one line a brush would put down for a mountain.
    _line
      ..strokeWidth = 1.0
      ..color = palette.isDark
          ? palette.inkFaint.withValues(alpha: 0.55 + 0.35 * peak.recall)
          : palette.ink.withValues(alpha: 0.26 + 0.34 * peak.recall);
    canvas.drawPath(ridge, _line);
  }

  /// The stored outlines: a cone, twin summits, a long ridge - as the open
  /// line a brush draws, foot to foot. Closing it along the foot, which the
  /// hills cover, makes the shape that is washed.
  Path _mountain(double cx, double foot, double rise, int form, String id) {
    final double bw = rise * (form == 2 ? 2.6 : 1.9);
    final double lean = (hashToUnit(id, 19) - 0.5) * 0.12 * bw;
    final Path p = Path()..moveTo(cx - bw, foot);
    switch (form) {
      case 1:
        // Twin summits with a saddle between.
        final double a = cx - 0.18 * bw + lean;
        final double b = cx + 0.26 * bw + lean;
        p
          ..cubicTo(
            cx - 0.70 * bw,
            foot - 0.10 * rise,
            a - 0.20 * bw,
            foot - 0.80 * rise,
            a,
            foot - rise,
          )
          ..quadraticBezierTo(
            (a + b) / 2,
            foot - 0.62 * rise,
            b,
            foot - 0.84 * rise,
          )
          ..cubicTo(
            b + 0.22 * bw,
            foot - 0.62 * rise,
            cx + 0.70 * bw,
            foot - 0.08 * rise,
            cx + bw,
            foot,
          );
      case 2:
        // A long ridge of lesser summits.
        const List<(double, double)> steps = <(double, double)>[
          (-0.78, 0.46),
          (-0.46, 0.86),
          (-0.14, 0.66),
          (0.20, 1.0),
          (0.52, 0.70),
          (0.80, 0.40),
        ];
        Offset last = Offset(cx - bw, foot);
        for (final (double dx, double dy) in steps) {
          final Offset next = Offset(cx + dx * bw + lean, foot - dy * rise);
          p.quadraticBezierTo(
            (last.dx + next.dx) / 2,
            math.min(last.dy, next.dy) - rise * 0.06,
            next.dx,
            next.dy,
          );
          last = next;
        }
        p.quadraticBezierTo(cx + 0.92 * bw, foot - 0.14 * rise, cx + bw, foot);
      default:
        // A single cone, concave as a volcano is, with a flat crown.
        final double top = cx + lean;
        p
          ..cubicTo(
            cx - 0.55 * bw,
            foot - 0.10 * rise,
            top - 0.14 * bw,
            foot - 0.86 * rise,
            top - 0.07 * bw,
            foot - rise,
          )
          ..lineTo(top + 0.07 * bw, foot - rise)
          ..cubicTo(
            top + 0.14 * bw,
            foot - 0.86 * rise,
            cx + 0.55 * bw,
            foot - 0.10 * rise,
            cx + bw,
            foot,
          );
    }
    return p;
  }

  // ---- hills --------------------------------------------------------------

  /// Where a hill's ridge lies at [x]. Two slow waves, their phases from the
  /// reader's own paths.
  double ridgeAt(double x, Size size, {required bool far}) {
    final double u = x / size.width;
    final double h = size.height;
    final String key = far ? 'far' : 'near';
    final double a = hashToUnit('$_seed/$key', 23);
    final double b = hashToUnit('$_seed/$key', 29);
    return far
        ? h * Land.farRidge +
              4.5 * math.sin(2 * math.pi * (u * 1.3 + a)) +
              2.5 * math.sin(2 * math.pi * (u * 2.9 + b))
        : h * Land.nearRidge +
              3.5 * math.sin(2 * math.pi * (u * 1.1 + a)) +
              2.0 * math.sin(2 * math.pi * (u * 3.7 + b));
  }

  void _paintHill(Canvas canvas, Size size, {required bool far}) {
    final double w = size.width;
    final double h = size.height;
    final Path ridge = Path();
    final Path land = Path()..moveTo(0, h);
    const int steps = 48;
    for (int i = 0; i <= steps; i++) {
      final double x = w * i / steps;
      final double y = ridgeAt(x, size, far: far);
      if (i == 0) {
        ridge.moveTo(x, y);
      } else {
        ridge.lineTo(x, y);
      }
      land.lineTo(x, y);
    }
    land
      ..lineTo(w, h)
      ..close();

    // The land is opaque: it stands in front of what is behind it.
    canvas.drawPath(
      land,
      _fill
        ..color = palette.isDark
            ? (far
                  ? Color.lerp(palette.ground, palette.ink, 0.045)!
                  : palette.ground)
            : palette.ground,
    );

    // A little tone under the brush line, as ink settles against a stroke.
    final double top = h * (far ? Land.farRidge : Land.nearRidge) - 8;
    final Rect wash = Rect.fromLTWH(0, top, w, 20);
    canvas.save();
    canvas.clipPath(land);
    canvas.drawRect(
      wash,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            palette.ink.withValues(alpha: palette.isDark ? 0.035 : 0.055),
            palette.ink.withValues(alpha: 0),
          ],
        ).createShader(wash),
    );
    canvas.restore();

    _line
      ..strokeWidth = far ? 0.9 : 1.1
      ..color = palette.isDark
          ? palette.inkFaint.withValues(alpha: far ? 0.55 : 0.8)
          : (far ? palette.inkFaint : palette.inkSoft).withValues(alpha: 0.75);
    canvas.drawPath(ridge, _line);
  }

  // ---- trees --------------------------------------------------------------

  /// Where a tree's root is, and how large it is drawn.
  ({Offset root, double scale}) placeTree(SceneTree t, Size size) {
    final double x = 6 + t.x * (size.width - 12);
    final double farY = ridgeAt(x, size, far: true);
    final double nearY = ridgeAt(x, size, far: false);
    if (t.depth < 0.5) {
      final double d = t.depth / 0.5;
      final double y = farY + 3 + d * math.max(0, nearY - farY - 11);
      return (root: Offset(x, y), scale: 0.66 + 0.18 * d);
    }
    final double d = (t.depth - 0.5) / 0.5;
    final double bottom = size.height - Land.rulerRoom;
    final double y = nearY + 4 + d * math.max(0, bottom - nearY - 4);
    return (root: Offset(x, y), scale: 0.88 + 0.30 * d);
  }

  void _paintTree(Canvas canvas, Size size, SceneTree t) {
    final ({Offset root, double scale}) at = placeTree(t, size);
    final Offset r = at.root;
    final double s = at.scale;
    // Each tree leans and differs a little by its own concept, so a forest is
    // not one stamp repeated.
    final double lean = (hashToUnit(t.concept, 31) - 0.5) * 2.4 * s;
    final double vary = 0.88 + 0.24 * hashToUnit(t.concept, 37);

    final Color trunk = palette.isDark
        ? palette.inkSoft.withValues(alpha: 0.9)
        : palette.ink.withValues(alpha: 0.72);

    switch (t.stage) {
      case Heat.unlit:
        // A seed: the outline of a thing not yet grown - the same grammar as
        // an unlit star's ring.
        _line
          ..strokeWidth = 0.8
          ..color = palette.inkFaint.withValues(alpha: 0.7);
        canvas.drawCircle(r.translate(0, -1.1 * s), 1.1 * s, _line);
      case Heat.seen:
        // A sapling: a stem and its first two leaves.
        final double tall = 7 * s * vary;
        final Offset tip = r.translate(lean * 0.4, -tall);
        _stem(canvas, r, tip, 0.8 * s, trunk);
        final Color leaf = palette.of(Temperature.seen);
        _leaf(
          canvas,
          tip.translate(-1.8 * s, 0.6 * s),
          3.0 * s,
          1.5 * s,
          -0.6,
          leaf,
        );
        _leaf(canvas, tip.translate(1.8 * s, 0.0), 3.0 * s, 1.5 * s, 0.6, leaf);
      case Heat.encoded:
        // A young tree: two tiers.
        _conifer(
          canvas,
          r,
          14 * s * vary,
          7.4 * s,
          2,
          lean,
          trunk,
          palette.of(Temperature.encoded),
        );
      case Heat.mastered:
        // A grown tree: three tiers, the tallest thing on the hill.
        _conifer(
          canvas,
          r,
          21 * s * vary,
          10.5 * s,
          3,
          lean,
          trunk,
          palette.of(Temperature.mastered),
        );
      case Heat.cooling:
        // Bare: what was learned is slipping, and its leaves are falling -
        // not dead, and one review brings them back.
        final double tall = 15 * s * vary;
        final Offset tip = r.translate(lean, -tall);
        _stem(canvas, r, tip, 1.1 * s, trunk);
        _line
          ..strokeWidth = 0.8 * s
          ..color = trunk;
        for (final (double at, double dx, double dy)
            in <(double, double, double)>[
              (0.45, -4.0, -4.2),
              (0.62, 3.8, -3.6),
              (0.80, -2.6, -3.0),
            ]) {
          final Offset from = Offset.lerp(r, tip, at)!;
          canvas.drawLine(from, from.translate(dx * s, dy * s), _line);
        }
        final Color leaf = palette.of(Temperature.cooling);
        _leaf(
          canvas,
          tip.translate(4.2 * s, 5.0 * s),
          2.6 * s,
          1.3 * s,
          0.9,
          leaf,
        );
        _leaf(
          canvas,
          tip.translate(6.0 * s, 10.5 * s),
          2.6 * s,
          1.3 * s,
          -0.4,
          leaf,
        );
        _leaf(
          canvas,
          tip.translate(-3.0 * s, 12.0 * s),
          2.4 * s,
          1.2 * s,
          0.3,
          leaf,
        );
    }
  }

  /// A conifer in [tiers], its crown the temperature's colour: the outline a
  /// brush makes for a tree at a distance, and the one that still reads as a
  /// tree at thirteen points, where clouds of needles read as mushrooms.
  void _conifer(
    Canvas canvas,
    Offset r,
    double tall,
    double wide,
    int tiers,
    double lean,
    Color trunk,
    Color crown,
  ) {
    // A short trunk under the lowest tier.
    _stem(canvas, r, r.translate(lean * 0.2, -tall * 0.30), wide * 0.13, trunk);
    final double step = tall * 0.72 / tiers;
    for (int i = 0; i < tiers; i++) {
      final double base = r.dy - tall * 0.20 - i * step;
      final double apex = base - step * 1.55;
      final double half = wide / 2 * (1 - i * 0.26);
      final double x = r.dx + lean * (0.3 + 0.35 * i);
      final Path tier = Path()
        ..moveTo(x - half, base)
        // Sides drawn in slightly, as branches droop.
        ..quadraticBezierTo(x - half * 0.35, base - step * 0.55, x, apex)
        ..quadraticBezierTo(x + half * 0.35, base - step * 0.55, x + half, base)
        ..quadraticBezierTo(x, base + step * 0.16, x - half, base)
        ..close();
      canvas.drawPath(tier, _fill..color = crown);
      if (!palette.isDark) {
        _line
          ..strokeWidth = 0.6
          ..color = palette.ink.withValues(alpha: 0.32);
        canvas.drawPath(tier, _line);
      }
    }
  }

  void _stem(Canvas canvas, Offset from, Offset to, double width, Color color) {
    final Offset mid = Offset.lerp(from, to, 0.5)!;
    final Offset bend = mid.translate((to.dx - from.dx) * 0.4, 0);
    _line
      ..strokeWidth = width
      ..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(bend.dx, bend.dy, to.dx, to.dy),
      _line,
    );
  }

  void _leaf(
    Canvas canvas,
    Offset c,
    double w,
    double h,
    double turn,
    Color color,
  ) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(turn);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      _fill..color = color,
    );
    canvas.restore();
  }

  // ---- mist ---------------------------------------------------------------

  /// A band of mist between [top] and [bottom], as thick as the share of what
  /// was learned that is slipping. None at all when nothing is.
  void _paintMist(Canvas canvas, double w, double top, double bottom) {
    if (scene.mist <= 0) return;
    final double strength = scene.mist.clamp(0.0, 1.0);
    final Color mist = palette.isDark
        ? Color.lerp(palette.ground, palette.ink, 0.22)!
        : palette.ground;
    final Rect band = Rect.fromLTRB(0, top, w, bottom);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0, 0.55, 1],
          colors: <Color>[
            mist.withValues(alpha: 0),
            mist.withValues(alpha: 0.92 * strength),
            mist.withValues(alpha: 0.55 * strength),
          ],
        ).createShader(band),
    );
  }

  // ---- lanterns -----------------------------------------------------------

  /// Where the lanterns stand: along the near hill under the moon, from the
  /// right. Public so a test can count them.
  List<Offset> lanternRoots(Size size) {
    final double bottom = size.height - Land.rulerRoom;
    return <Offset>[
      for (int i = 0; i < scene.lanterns; i++)
        () {
          // A little uneven, as stones set by hand are.
          final double x =
              size.width - 22 - i * 19.0 - hashToUnit('lantern-$i', 53) * 5;
          final double y = math.min(
            bottom,
            ridgeAt(x, size, far: false) + 7 + hashToUnit('lantern-$i', 59) * 8,
          );
          return Offset(x, y);
        }(),
    ];
  }

  void _paintLanterns(Canvas canvas, Size size) {
    for (final Offset root in lanternRoots(size)) {
      paintLantern(canvas, root, palette);
    }
  }

  // ---- the season ---------------------------------------------------------

  /// The season's mark: petals, fireflies or falling leaves in the air. Winter
  /// is the snow on the peaks, drawn with them.
  void _paintSeason(Canvas canvas, Size size) {
    final String? season = scene.season;
    if (season == null || season == 'winter') return;
    final double w = size.width;
    final double h = size.height;
    const int count = 9;
    for (int i = 0; i < count; i++) {
      final double u = hashToUnit('$season-$i', 41);
      final double v = hashToUnit('$season-$i', 43);
      final double turn = (hashToUnit('$season-$i', 47) - 0.5) * 2.4;
      switch (season) {
        case 'spring':
          // Petals, paper-white, drifting across the whole valley.
          final Offset at = Offset(u * w, h * (0.30 + 0.45 * v));
          _petal(canvas, at, turn);
        case 'summer':
          // Fireflies over the near hill.
          final Offset at = Offset(
            u * w,
            h * (Land.nearRidge - 0.12 + 0.12 * v),
          );
          _firefly(canvas, at);
        default:
          // Autumn: a few leaves in the air, in ink.
          final Offset at = Offset(u * w, h * (0.34 + 0.40 * v));
          _leaf(
            canvas,
            at,
            2.6,
            1.2,
            turn,
            palette.inkFaint.withValues(alpha: palette.isDark ? 0.8 : 0.7),
          );
      }
    }
  }

  void _petal(Canvas canvas, Offset c, double turn) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(turn);
    final Rect oval = Rect.fromCenter(
      center: Offset.zero,
      width: 2.6,
      height: 1.6,
    );
    canvas.drawOval(
      oval,
      _fill
        ..color = palette.isDark
            ? Color.lerp(palette.ground, palette.ink, 0.8)!
            : palette.surface,
    );
    _line
      ..strokeWidth = 0.5
      ..color = palette.inkFaint.withValues(alpha: 0.6);
    canvas.drawOval(oval, _line);
    canvas.restore();
  }

  void _firefly(Canvas canvas, Offset c) {
    final Color spark = palette.isDark
        ? Color.lerp(palette.ground, palette.ink, 0.9)!
        : palette.inkSoft;
    if (palette.glow > 0) {
      canvas.drawCircle(
        c,
        3.2,
        Paint()
          ..color = spark.withValues(alpha: 0.35 * palette.glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
      );
    }
    canvas.drawCircle(c, 0.9, _fill..color = spark);
  }

  @override
  bool shouldRepaint(ScenePainter old) =>
      !identical(old.scene, scene) ||
      old.palette != palette ||
      old.moon != moon;
}

/// A stone lantern, lit, standing on [r]. Only lit ones are ever drawn: there
/// are no empty ones waiting to be filled, because a row of dark lanterns is a
/// quota (ADR-0094).
///
/// Public so the legend's key is this same drawing, smaller.
void paintLantern(
  Canvas canvas,
  Offset r,
  Palette palette, {
  double scale = 1,
}) {
  canvas.save();
  canvas.translate(r.dx, r.dy);
  canvas.scale(scale);
  final Paint fill = Paint()..isAntiAlias = true;
  final Color stone = palette.isDark
      ? palette.inkFaint.withValues(alpha: 0.95)
      : palette.ink.withValues(alpha: 0.78);
  fill.color = stone;
  // Foot, pillar, shelf.
  canvas.drawRect(
    Rect.fromCenter(center: const Offset(0, -0.8), width: 7, height: 1.6),
    fill,
  );
  canvas.drawRect(
    Rect.fromCenter(center: const Offset(0, -3.6), width: 2.2, height: 4.2),
    fill,
  );
  canvas.drawRect(
    Rect.fromCenter(center: const Offset(0, -6.2), width: 6, height: 1.2),
    fill,
  );
  // The fire box, and its window.
  final Rect box = Rect.fromCenter(
    center: const Offset(0, -8.9),
    width: 5.2,
    height: 4.0,
  );
  final Rect window = Rect.fromCenter(
    center: box.center,
    width: 2.8,
    height: 2.4,
  );
  canvas.drawRect(box, fill);
  final Color light = palette.isDark
      ? Color.lerp(palette.ground, palette.ink, 0.92)!
      : palette.surface;
  if (palette.glow > 0) {
    canvas.drawCircle(
      window.center,
      5.5,
      Paint()
        ..color = light.withValues(alpha: 0.28 * palette.glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }
  canvas.drawRect(window, fill..color = light);
  // The roof, eaves turned up, and the jewel on top.
  final double top = box.top;
  canvas.drawPath(
    Path()
      ..moveTo(-5.2, top + 0.4)
      ..quadraticBezierTo(-2.6, top - 0.6, 0, top - 3.0)
      ..quadraticBezierTo(2.6, top - 0.6, 5.2, top + 0.4)
      ..close(),
    fill..color = stone,
  );
  canvas.drawCircle(Offset(0, top - 3.8), 0.9, fill);
  canvas.restore();
}

/// The lanterns' key in the legend: one lantern, the same drawing, smaller.
class LanternPip extends StatelessWidget {
  const LanternPip({super.key, required this.size});

  /// Its height.
  final double size;

  @override
  Widget build(BuildContext context) {
    final Palette palette = Skin.of(context);
    return SizedBox(
      width: size * 0.62,
      height: size,
      child: CustomPaint(painter: _LanternPipPainter(palette)),
    );
  }
}

class _LanternPipPainter extends CustomPainter {
  _LanternPipPainter(this.palette);

  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    // The lantern is 13.7 points from foot to jewel.
    paintLantern(
      canvas,
      Offset(size.width / 2, size.height),
      palette,
      scale: size.height / 13.7,
    );
  }

  @override
  bool shouldRepaint(_LanternPipPainter old) => old.palette != palette;
}

// ---------------------------------------------------------------------------
// The moon (ADR-0092)
// ---------------------------------------------------------------------------

/// The moon over Today's scene (ADR-0092).
///
/// **Its lit share is a number the core answers**: how much of what the
/// reader's paths cover they could recall right now, weighted by exam weight
/// (`TodayView.recall`). It is new on day one, waxes with every answer, and
/// wanes between them because memory does - 満ち欠け, waxing and waning, which
/// is the product's whole subject in one shape. It is never the real moon: in
/// a sky where every star is data, a moon that was not would be the one mark
/// that lies.
///
/// Drawn the way a manga artist draws one, which is the reason it can live on
/// both themes: a hairline limb, **screentone** on the side in shadow - ink
/// dots on a 45° grid, the printed way to make a tone with nothing but ink -
/// and the lit side clean. On paper the lit side is the whitest thing on the
/// page; in the sky it is moonlight, and it glows, because stars glow in the
/// sky and never on paper.
class Moon {
  const Moon({required this.lit, required this.centre, required this.radius});

  /// The lit share, 0..1. Waxing, lit from the right, as the moon is seen
  /// from India and Japan.
  final double lit;

  /// Where it stands, in the scene's own coordinates.
  final Offset centre;

  /// Its radius in points. **Not scaled by the reader's type size** - it is
  /// part of the picture (see the library comment).
  final double radius;

  @override
  bool operator ==(Object other) =>
      other is Moon &&
      other.lit == lit &&
      other.centre == centre &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(lit, centre, radius);
}

/// The lit part of a moon at [lit], as a path: the right limb, then back up
/// the terminator, which is half an ellipse whose width is `r · |1 − 2·lit|`.
///
/// That width is what makes the *area* come out right rather than only the
/// silhouette: the right half-disc less (or plus) half the ellipse is exactly
/// `lit` of the whole, so 25% looks like a quarter of the moon because it is.
Path moonLit(Offset c, double r, double lit) {
  if (lit <= 0.004) return Path();
  final Rect disc = Rect.fromCircle(center: c, radius: r);
  if (lit >= 0.996) return Path()..addOval(disc);
  final double a = r * (1 - 2 * lit);
  return Path()
    ..moveTo(c.dx, c.dy - r)
    ..arcTo(disc, -math.pi / 2, math.pi, false)
    ..arcTo(
      Rect.fromCenter(
        center: c,
        width: math.max(0.02, 2 * a.abs()),
        height: 2 * r,
      ),
      math.pi / 2,
      // A crescent's terminator bulges towards the light; a gibbous one away.
      a > 0 ? -math.pi : math.pi,
      false,
    )
    ..close();
}

/// Draws [moon] as the sky does.
void _paintMoon(Canvas canvas, Moon moon, Palette palette) {
  final Offset c = moon.centre;
  final double r = moon.radius;
  final Rect disc = Rect.fromCircle(center: c, radius: r);
  final Path whole = Path()..addOval(disc);
  final Path lit = moonLit(c, r, moon.lit);
  final bool anyLit = moon.lit > 0.004;

  // The disc stands on ground: nothing behind the moon shows through it.
  canvas.drawCircle(c, r, Paint()..color = palette.ground);

  // Moonlight, in the sky only. The glow is the lit shape blurred, drawn
  // before anything else so the disc's own edge stays crisp over it.
  final Color light = palette.isDark
      ? Color.lerp(palette.ground, palette.ink, 0.84)!
      : palette.surface;
  if (anyLit && palette.glow > 0) {
    canvas.drawPath(
      lit,
      Paint()
        ..color = light.withValues(alpha: 0.30 * palette.glow)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.42),
    );
  }

  // The side in shadow, in screentone.
  canvas.save();
  canvas.clipPath(
    anyLit ? Path.combine(PathOperation.difference, whole, lit) : whole,
  );
  final Paint dot = Paint()
    ..isAntiAlias = true
    ..color = palette.inkFaint.withValues(alpha: palette.isDark ? 0.55 : 0.62);
  const double pitch = 3.1;
  final double dotR = palette.isDark ? 0.62 : 0.58;
  final int n = (r / pitch).ceil() + 2;
  const double k = math.sqrt1_2;
  for (int u = -n; u <= n; u++) {
    for (int v = -n; v <= n; v++) {
      // The grid turned 45°, as a sheet of tone is laid.
      final Offset at = c + Offset((u - v) * pitch * k, (u + v) * pitch * k);
      if ((at - c).distanceSquared < (r + 1) * (r + 1)) {
        canvas.drawCircle(at, dotR, dot);
      }
    }
  }
  canvas.restore();

  // The limb: a hairline round the whole disc, so a new moon is still a moon.
  //
  // **Over the light on paper, under it in the sky.** On paper the lit side
  // is the page's own white a few points off the ground, and without a pen
  // line round it a crescent is a gap in the dots rather than a shape - so
  // the line goes on top, as a manga artist inks the edge of a moon. In the
  // sky moonlight is its own edge, and a grey line over it would dull the
  // one bright thing in the picture.
  final Paint limb = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.9
    ..color = palette.isDark
        ? palette.inkFaint.withValues(alpha: 0.9)
        : palette.inkSoft.withValues(alpha: 0.8);
  if (palette.isDark || !anyLit) canvas.drawCircle(c, r - 0.45, limb);

  if (!anyLit) return;
  canvas.drawPath(lit, Paint()..color = light);
  if (!palette.isDark) canvas.drawCircle(c, r - 0.45, limb);

  // A few craters on the lit side, as rings - the line a pen makes, and the
  // difference between a moon and a pie chart. Fixed, like the real moon's.
  canvas.save();
  canvas.clipPath(lit);
  final Paint crater = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8
    ..color = palette.isDark
        ? palette.ground.withValues(alpha: 0.16)
        : palette.rule;
  for (final (double dx, double dy, double size) in _craters) {
    canvas.drawCircle(c + Offset(dx * r, dy * r), size * r, crater);
  }
  canvas.restore();
}

/// Where the craters sit, as fractions of the radius: `(x, y, size)`.
const List<(double, double, double)> _craters = <(double, double, double)>[
  (0.34, -0.30, 0.17),
  (0.52, 0.22, 0.11),
  (-0.16, 0.36, 0.13),
  (0.08, -0.02, 0.07),
  (-0.42, -0.26, 0.08),
];

/// The moon's key in the legend: a crescent, always the same one.
///
/// **A symbol, not a small copy of tonight's moon.** At legend size a copy
/// cannot hold its share - eleven percent of eight points is a sliver under a
/// point wide - and what is left is a grey ring, which is the one shape that
/// means *unlit* everywhere else in this app. A fixed crescent says *moon* at
/// any size; the number beside it says how much.
class MoonPip extends StatelessWidget {
  const MoonPip({super.key, required this.size});

  /// Its diameter.
  final double size;

  @override
  Widget build(BuildContext context) {
    final Palette palette = Skin.of(context);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _MoonPipPainter(palette)),
    );
  }
}

class _MoonPipPainter extends CustomPainter {
  _MoonPipPainter(this.palette);

  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      moonLit(size.center(Offset.zero), size.shortestSide / 2, 0.34),
      Paint()
        ..isAntiAlias = true
        ..color = palette.inkSoft,
    );
  }

  @override
  bool shouldRepaint(_MoonPipPainter old) => old.palette != palette;
}
