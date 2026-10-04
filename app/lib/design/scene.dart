/// The landscape at the top of Today (ADR-0094, painted since ADR-0095).
///
/// **The core composes it; this draws it.** `brain_scene` answers which
/// elements appear, where and in what state - a mountain per path, a tree per
/// concept at its temperature, mist for what is slipping, a lantern per piece
/// of today's work, a cloud per five cards due, the season, and the hour's
/// light - and this file is the library of how each one looks. Nothing here
/// decides what a reader's scene contains.
///
/// ## Painted as an anime background is
///
/// The owner asked for the scene to be rich, in the manner of an anime
/// background (ADR-0095): a sky graded from zenith to horizon, cumulus with
/// lit rims, ranges fading into the air, a lake holding the mountains upside
/// down, hills with light along their ridges, grass against the frame. Two
/// kinds of thing are drawn and they are kept apart:
///
/// - **The stage** - the sky, the far ranges, the lake, the hills, the grass.
///   It claims nothing about the reader. Its colour is **the hour on their own
///   clock**, which is a fact, computed by the core at a latitude it chose for
///   everybody: Nogging never asks where anyone is.
/// - **The facts** - the mountains, the trees, the mist, the lanterns, the
///   clouds, the moon. Every one is something the log proves. **The only
///   colour a fact carries is a temperature** (ADR-0053): a tree's crown is
///   its concept's temperature, and the stage is kept to cool, low-chroma
///   tones so a forest of amber, teal, rust and plum is the brightest thing on
///   the hill.
///
/// ## What moves, and when
///
/// On a phone, and only there: clouds drift, the season's specks fall, the
/// lanterns breathe and the lake glints. Nothing that moves is a fact changing
/// - a cloud drifting is still the same cards due. Under Reduce Motion, in a
/// test, and in the camera the picture is still, drawn at its first instant,
/// because a picture a test cannot hold still is a picture a test cannot check.
///
/// ## Where things stand
///
/// A tree's `x` and `depth` are the core's, and they are the sky's own two
/// hashes, so a concept's tree grows beneath where its star was. Everything
/// else that needs a position - the hills' line, the clouds, the season's
/// specks - is a pure function of the scene, the size and the clock.
library;

import 'dart:math' as math;
import 'dart:typed_data' show ByteData, Uint8List;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import 'skin.dart';
import 'sky.dart' show hashToUnit;
import 'tokens.dart';

// ---------------------------------------------------------------------------
// The widget
// ---------------------------------------------------------------------------

/// Whether the scene may move on its own.
///
/// **Off unless the app says so.** The app installs one at its root; a test,
/// the camera and any other host that pumps a screen on its own gets a still
/// picture without having to know this exists - a scene that drifted forever
/// would never let `pumpAndSettle` settle.
class Ambient extends InheritedWidget {
  const Ambient({super.key, required this.on, required super.child});

  final bool on;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Ambient>()?.on ?? false;

  @override
  bool updateShouldNotify(Ambient old) => old.on != on;
}

/// Paints a [SceneView] with the [Moon] in its sky.
///
/// [stageTop] is how far down the box the land begins: the sky is painted
/// over the whole box - behind the status bar and the date, as a background
/// painting is - and the land, the trees and the moon stand in the stage below
/// it. The moon's centre is in the stage's own coordinates.
class SceneCanvas extends StatefulWidget {
  const SceneCanvas({
    super.key,
    required this.scene,
    this.moon,
    this.stageTop = 0,
  });

  final SceneView scene;

  /// The moon, or null with no path (ADR-0092).
  final Moon? moon;

  /// Where the land's box begins, from the top of this one.
  final double stageTop;

  @override
  State<SceneCanvas> createState() => _SceneCanvasState();
}

class _SceneCanvasState extends State<SceneCanvas>
    with SingleTickerProviderStateMixin {
  /// Seconds since the scene began to move. Still at 0 when it may not.
  final ValueNotifier<double> _clock = ValueNotifier<double>(0);
  Ticker? _ticker;
  Duration _last = Duration.zero;

  /// A frame every 40ms at most: drift this slow does not need sixty, and a
  /// screen people leave open should not cost a battery sixty.
  static const Duration _frame = Duration(milliseconds: 40);

  bool _moving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool moving =
        Ambient.of(context) && !MediaQuery.disableAnimationsOf(context);
    if (moving == _moving) return;
    _moving = moving;
    if (moving) {
      _ticker ??= createTicker(_tick);
      if (!_ticker!.isActive) _ticker!.start();
    } else {
      _ticker?.stop();
      _clock.value = 0;
    }
  }

  void _tick(Duration elapsed) {
    if (elapsed - _last < _frame) return;
    _last = elapsed;
    _clock.value = elapsed.inMicroseconds / 1e6;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette palette = Skin.of(context);
    ScenePainter part(ScenePart part, {ValueListenable<double>? clock}) =>
        ScenePainter(
          scene: widget.scene,
          moon: widget.moon,
          palette: palette,
          stageTop: widget.stageTop,
          part: part,
          clock: clock,
        );
    if (!_moving) {
      return RepaintBoundary(
        child: CustomPaint(painter: part(ScenePart.all), size: Size.infinite),
      );
    }
    // Four layers, so what moves repaints alone: the sky and the land are
    // pictures cached once, and only the clouds and the air are drawn again.
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        RepaintBoundary(child: CustomPaint(painter: part(ScenePart.sky))),
        RepaintBoundary(
          child: CustomPaint(painter: part(ScenePart.clouds, clock: _clock)),
        ),
        RepaintBoundary(child: CustomPaint(painter: part(ScenePart.land))),
        RepaintBoundary(
          child: CustomPaint(painter: part(ScenePart.air, clock: _clock)),
        ),
      ],
    );
  }
}

/// Where the land lies, as fractions of the stage's height.
///
/// Public so a test can check an element against the line it stands on
/// without re-deriving it.
abstract final class Land {
  /// The far shore of the lake, where the mountains stand.
  static const double shore = 0.55;

  /// The foot of the mountains, a little under the lake's surface.
  static const double peakFoot = 0.58;

  /// How tall the tallest mountain may stand above the shore, as a share of
  /// the height.
  static const double peakRise = 0.44;

  /// The far hill's ridge, on average.
  static const double farRidge = 0.645;

  /// The near hill's ridge, on average.
  static const double nearRidge = 0.785;

  /// What the foreground keeps clear at the bottom edge.
  static const double rulerRoom = 5;
}

/// Which part of the scene a painter draws. [all] is the whole still picture.
enum ScenePart { all, sky, clouds, land, air }

/// The painter. Public for tests and for the camera; a screen uses
/// [SceneCanvas].
class ScenePainter extends CustomPainter {
  ScenePainter({
    required this.scene,
    required this.palette,
    this.moon,
    this.stageTop = 0,
    this.part = ScenePart.all,
    this.clock,
  }) : look = SkyLook.at(scene.light.sun),
       super(repaint: clock);

  final SceneView scene;
  final Palette palette;
  final Moon? moon;
  final double stageTop;
  final ScenePart part;

  /// Seconds, for the parts that move. Null is the first instant.
  final ValueListenable<double>? clock;

  /// The hour's colours.
  final SkyLook look;

  double get _t => clock?.value ?? 0;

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

  /// Whether light falls from the right: the afternoon sun, or the moon.
  bool get _lightFromRight =>
      look.night > 0.5 ? true : scene.light.across >= 0.5;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final Size stage = Size(size.width, math.max(1, size.height - stageTop));
    final bool all = part == ScenePart.all;
    if (all || part == ScenePart.sky) _paintSky(canvas, size, stage);
    if (all || part == ScenePart.clouds) _paintClouds(canvas, size, stage);
    if (all || part == ScenePart.land) {
      canvas.save();
      canvas.translate(0, stageTop);
      _paintLand(canvas, stage);
      canvas.restore();
      _paintFade(canvas, size);
    }
    if (all || part == ScenePart.air) {
      canvas.save();
      canvas.translate(0, stageTop);
      _paintAir(canvas, stage);
      canvas.restore();
    }
  }

  // ---- the sky ------------------------------------------------------------

  /// Where the horizon is, in the whole box.
  double _horizon(Size stage) => stageTop + stage.height * Land.shore;

  void _paintSky(Canvas canvas, Size size, Size stage) {
    final double w = size.width;
    final double horizon = _horizon(stage);
    final Rect air = Rect.fromLTWH(0, 0, w, horizon);
    canvas.drawRect(Offset.zero & size, _fill..color = look.horizon);
    canvas.drawRect(
      air,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0, 0.58, 1],
          colors: <Color>[look.zenith, look.mid, look.horizon],
        ).createShader(air),
    );

    _paintStars(canvas, w, horizon);
    _paintSun(canvas, size, stage);
    _paintRanges(canvas, stage);
  }

  /// The field of stars at night, and the river of them across it. The stage,
  /// not concepts - concepts are trees - so drawn by the dark alone.
  void _paintStars(Canvas canvas, double w, double horizon) {
    final double dark = look.night;
    if (dark <= 0.02) return;
    final double top = horizon * 0.92;
    // The Milky Way: a soft band on a diagonal, then denser specks along it.
    if (dark > 0.4) {
      final Path band = Path()
        ..moveTo(-20, top * 0.95)
        ..cubicTo(w * 0.3, top * 0.55, w * 0.55, top * 0.20, w + 20, -10)
        ..lineTo(w + 20, 18)
        ..cubicTo(w * 0.58, top * 0.42, w * 0.34, top * 0.78, -20, top * 1.1)
        ..close();
      canvas.drawPath(
        band,
        Paint()
          ..color = const Color(0xFFB9C4FF).withValues(alpha: 0.10 * dark)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    final int count = (w * top / 260).round();
    for (int i = 0; i < count; i++) {
      final double u = hashToUnit('star-$i', 7);
      final double v = hashToUnit('star-$i', 13);
      final double bright = hashToUnit('star-$i', 17);
      _fill.color = const Color(
        0xFFFFFFFF,
      ).withValues(alpha: (0.25 + 0.75 * bright) * dark);
      canvas.drawCircle(
        Offset(u * w, v * top),
        bright > 0.93 ? 1.3 : (bright > 0.6 ? 0.8 : 0.55),
        _fill,
      );
    }
  }

  /// Where the sun stands, in the whole box.
  Offset _sunAt(Size size, Size stage) {
    final double horizon = _horizon(stage);
    final double high = (scene.light.sun / 62).clamp(-0.2, 1.0);
    return Offset(
      scene.light.across * size.width,
      horizon - high * (horizon - stageTop * 0.35 - 6),
    );
  }

  void _paintSun(Canvas canvas, Size size, Size stage) {
    final double sun = scene.light.sun;
    if (sun < -12) return;
    final Offset at = _sunAt(size, stage);
    final double horizon = _horizon(stage);
    // The glow, which at dusk is the whole horizon on the sun's side.
    final double strength = sun < 0 ? (1 + sun / 12).clamp(0.0, 1.0) : 1.0;
    final Offset glowAt = Offset(at.dx, math.min(at.dy, horizon));
    final double reach = size.width * (sun < 14 ? 0.62 : 0.42);
    canvas.drawCircle(
      glowAt,
      reach,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            look.glow.withValues(alpha: 0.62 * strength),
            look.glow.withValues(alpha: 0.18 * strength),
            look.glow.withValues(alpha: 0),
          ],
          stops: const <double>[0, 0.35, 1],
        ).createShader(Rect.fromCircle(center: glowAt, radius: reach)),
    );
    if (sun < -1.5) return;
    // Rays, when the sun is low enough to throw them.
    if (sun < 16) {
      final double rays = (1 - (sun / 16)).clamp(0.0, 1.0);
      for (int i = 0; i < 7; i++) {
        final double a =
            -math.pi / 2 + (i - 3) * 0.26 + hashToUnit('ray-$i', 3) * 0.08;
        final double len = size.width * (0.55 + hashToUnit('ray-$i', 5) * 0.3);
        final Path ray = Path()
          ..moveTo(at.dx, at.dy)
          ..lineTo(
            at.dx + math.cos(a - 0.035) * len,
            at.dy + math.sin(a - 0.035) * len,
          )
          ..lineTo(
            at.dx + math.cos(a + 0.035) * len,
            at.dy + math.sin(a + 0.035) * len,
          )
          ..close();
        canvas.drawPath(
          ray,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                look.glow.withValues(alpha: 0.16 * rays),
                look.glow.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: at, radius: len)),
        );
      }
    }
    final Color disc = Color.lerp(
      const Color(0xFFFFA160),
      const Color(0xFFFFFBEF),
      (sun / 22).clamp(0.0, 1.0),
    )!;
    canvas.drawCircle(
      at,
      13,
      Paint()
        ..color = disc.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(at, 7.5, _fill..color = disc);
  }

  /// Two far ranges, the stage behind the paths' mountains: faded into the
  /// air the way distance fades anything, which is what makes them far.
  void _paintRanges(Canvas canvas, Size stage) {
    final double w = stage.width;
    final double h = stage.height;
    for (int layer = 0; layer < 2; layer++) {
      final double base = stageTop + h * (Land.shore + 0.01);
      final double ridge = stageTop + h * (layer == 0 ? 0.36 : 0.44);
      final double a = hashToUnit('$_seed/range-$layer', 23);
      final double b = hashToUnit('$_seed/range-$layer', 29);
      final Path land = Path()..moveTo(0, base);
      const int steps = 36;
      for (int i = 0; i <= steps; i++) {
        final double u = i / steps;
        final double y =
            ridge +
            h *
                (0.05 * math.sin(2 * math.pi * (u * 1.6 + a)) +
                    0.03 * math.sin(2 * math.pi * (u * 3.9 + b)) +
                    0.015 * math.sin(2 * math.pi * (u * 9.1 + a + b)));
        land.lineTo(u * w, y);
      }
      land
        ..lineTo(w, base)
        ..close();
      final Color tone = Color.lerp(
        look.range,
        look.horizon,
        layer == 0 ? 0.55 : 0.30,
      )!;
      canvas.drawPath(land, _fill..color = tone);
    }
  }

  // ---- clouds -------------------------------------------------------------

  /// A cloud per five cards due (ADR-0095), drifting. **None is a clear sky**,
  /// and that is the picture a finished review leaves.
  void _paintClouds(Canvas canvas, Size size, Size stage) {
    final int n = scene.clouds;
    if (n == 0) return;
    final double w = size.width;
    final double lowest = stageTop + stage.height * 0.30;
    final double highest = math.max(8, stageTop * 0.45);
    for (int i = 0; i < n; i++) {
      final String key = 'cloud-$i';
      final double scale = 0.75 + 0.55 * hashToUnit(key, 61);
      final double span = 92 * scale;
      final double speed = 2.2 + 2.6 * hashToUnit(key, 67);
      // Spread evenly, then nudged, so six clouds are not six in a clump.
      final double start =
          ((i + 0.5) / n + (hashToUnit(key, 71) - 0.5) * 0.18) * (w + span);
      final double x = (start + _t * speed) % (w + span) - span / 2;
      final double y = highest + (lowest - highest) * hashToUnit(key, 73);
      _cumulus(canvas, Offset(x, y), scale, key);
    }
  }

  /// A cumulus: a flat base, heaped puffs, lit on the side the light is on.
  void _cumulus(Canvas canvas, Offset base, double scale, String key) {
    final Path body = Path();
    final int puffs = 4 + (hashToUnit(key, 79) * 4).floor();
    final double width = 92 * scale * (0.8 + 0.5 * hashToUnit(key, 89));
    // Where the heap is tallest, so one cloud towers left and the next right.
    final double crown = 0.3 + 0.4 * hashToUnit(key, 97);
    for (int j = 0; j < puffs; j++) {
      final double u = (j + 0.5) / puffs;
      final double lift = math.max(0.15, 1 - ((u - crown).abs() / 0.62));
      final double r =
          scale * (7 + 15 * lift) * (0.75 + 0.5 * hashToUnit('$key-$j', 83));
      final Offset c = Offset(
        base.dx - width / 2 + u * width + (hashToUnit('$key-$j', 87) - 0.5) * 6,
        base.dy - r * 0.55 - lift * 8 * scale,
      );
      body.addOval(Rect.fromCircle(center: c, radius: r));
      // A smaller heap on top of the tallest, as cumulus builds.
      if (lift > 0.8) {
        body.addOval(
          Rect.fromCircle(
            center: c.translate(
              (hashToUnit('$key-$j', 91) - 0.5) * r,
              -r * 0.7,
            ),
            radius: r * 0.62,
          ),
        );
      }
    }
    final Rect cut = Rect.fromLTRB(
      base.dx - width,
      base.dy,
      base.dx + width,
      base.dy + 60 * scale,
    );
    final Path cloud = Path.combine(
      PathOperation.difference,
      body,
      Path()..addRect(cut),
    );
    final Rect box = cloud.getBounds();
    canvas.drawPath(
      cloud,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0, 0.55, 1],
          colors: <Color>[look.cloudLit, look.cloudBody, look.cloudShade],
        ).createShader(box),
    );
    // The lit rim on the light's side: the edge a background painter picks
    // out, and what makes a cloud a volume rather than a shape.
    canvas.save();
    canvas.clipPath(cloud);
    final double side = _lightFromRight ? 1 : -1;
    canvas.drawPath(
      cloud.shift(Offset(-side * 3.0 * scale, 2.5 * scale)),
      Paint()
        ..color = look.cloudShade.withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * scale),
    );
    canvas.restore();
  }

  // ---- the land -----------------------------------------------------------

  void _paintLand(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // Tallest first, so a smaller path stands in front of a larger one.
    final List<ScenePeak> peaks = <ScenePeak>[...scene.peaks]
      ..sort((ScenePeak a, ScenePeak b) => b.height.compareTo(a.height));
    for (final ScenePeak peak in peaks) {
      _paintPeak(canvas, size, peak);
    }

    _paintLake(canvas, size, peaks);

    // The moon after the mountains and the water, so a range never clips the
    // share it shows.
    final Moon? m = moon;
    if (m != null) _paintMoon(canvas, m, look);

    _paintMist(canvas, w, h * (Land.shore - 0.12), h * Land.farRidge + 4);
    _paintHill(canvas, size, far: true);

    final List<SceneTree> far = <SceneTree>[];
    final List<SceneTree> near = <SceneTree>[];
    for (final SceneTree t in scene.trees) {
      (t.depth < 0.5 ? far : near).add(t);
    }
    for (final SceneTree t in far) {
      _paintTree(canvas, size, t);
    }

    _paintMist(canvas, w, h * Land.nearRidge - 14, h * Land.nearRidge + 2);
    _paintHill(canvas, size, far: false);
    for (final SceneTree t in near) {
      _paintTree(canvas, size, t);
    }

    _paintLanterns(canvas, size);
    _paintGrass(canvas, size);
  }

  /// One path's mountain, darker and more defined the more of the path the
  /// reader could recall, lit on the light's side.
  void _paintPeak(Canvas canvas, Size size, ScenePeak peak) {
    final double h = size.height;
    final double foot = h * Land.peakFoot;
    final double rise = math.max(18, peak.height * h * Land.peakRise);
    final double cx = peak.x * size.width;
    final Path ridge = _mountain(cx, foot, rise, peak.form, peak.exam);
    final Path outline = Path.from(ridge)..close();

    final Rect box = Rect.fromLTRB(0, foot - rise, size.width, foot);
    // Recall is how far the mountain stands out of the air: at nothing it is
    // nearly the haze, fully held it is the deep tone.
    final Color top = Color.lerp(
      look.peak,
      look.peakDeep,
      0.25 + 0.75 * peak.recall,
    )!;
    canvas.drawPath(
      outline,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[top, Color.lerp(top, look.horizon, 0.55)!],
        ).createShader(box),
    );

    canvas.save();
    canvas.clipPath(outline);
    // The side away from the light, in shade: a gradient across the whole
    // mountain that turns at its summit, so the two faces meet as a fold
    // rather than a seam.
    final double bw = rise * (peak.form == 2 ? 2.6 : 1.9);
    final Rect across = Rect.fromLTRB(cx - bw, foot - rise - 4, cx + bw, foot);
    final Color deep = look.peakDeep.withValues(alpha: 0.34);
    final Color clear = look.peakDeep.withValues(alpha: 0);
    final Color sunlit = look.rim.withValues(alpha: 0.10 + 0.12 * look.night);
    canvas.drawRect(
      across,
      Paint()
        ..shader = LinearGradient(
          stops: const <double>[0, 0.44, 0.56, 1],
          colors: _lightFromRight
              ? <Color>[deep, deep.withValues(alpha: 0.22), clear, sunlit]
              : <Color>[sunlit, clear, deep.withValues(alpha: 0.22), deep],
        ).createShader(across),
    );
    // Gullies: a few strokes down from the summit, the lines a background
    // painter uses to say rock rather than paper.
    _line
      ..strokeWidth = 0.9
      ..color = look.peakDeep.withValues(alpha: 0.10 + 0.10 * peak.recall);
    for (int i = 0; i < 4; i++) {
      final double a = hashToUnit('${peak.exam}-g$i', 3);
      final double b = hashToUnit('${peak.exam}-g$i', 5);
      final double side = (a - 0.5) * 1.6;
      final double from = cx + side * 0.30 * bw;
      final double start = foot - rise * (0.78 - 0.30 * side.abs());
      final double length = rise * (0.22 + 0.30 * b);
      final Path gully = Path()
        ..moveTo(from, start)
        ..quadraticBezierTo(
          from + side * 0.10 * bw + (b - 0.5) * 6,
          start + length * 0.5,
          from + side * 0.22 * bw,
          start + length,
        );
      canvas.drawPath(gully, _line);
    }
    if (scene.season == 'winter') {
      // Snow on the upper third, cut to the mountain's own outline, with a
      // ragged lower edge as snow lies on rock.
      final Path snow = Path()..moveTo(0, foot - rise - 4);
      snow.lineTo(size.width, foot - rise - 4);
      const int teeth = 24;
      for (int i = teeth; i >= 0; i--) {
        final double x = size.width * i / teeth;
        final double y =
            foot - rise * (0.66 + 0.08 * hashToUnit('${peak.exam}-snow-$i', 7));
        snow.lineTo(x, y);
      }
      snow.close();
      canvas.drawPath(
        snow,
        _fill..color = Color.lerp(look.rim, const Color(0xFFFFFFFF), 0.6)!,
      );
    }
    canvas.restore();

    // The ridge picked out in light.
    _line
      ..strokeWidth = 1.0
      ..color = look.rim.withValues(alpha: 0.25 + 0.35 * peak.recall);
    canvas.drawPath(ridge, _line);
  }

  /// The stored outlines: a cone, twin summits, a long ridge - as the open
  /// line a brush draws, foot to foot.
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

  // ---- the lake -----------------------------------------------------------

  /// The lake under the mountains: the sky's colour, the ranges upside down
  /// in it, and a path of light under the sun or the moon.
  void _paintLake(Canvas canvas, Size size, List<ScenePeak> peaks) {
    final double w = size.width;
    final double h = size.height;
    final double shore = h * Land.shore;
    final double bottom = h * (Land.farRidge + 0.06);
    final Rect lake = Rect.fromLTRB(0, shore, w, bottom);
    canvas.drawRect(
      lake,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color.lerp(look.lake, look.horizon, 0.35)!,
            Color.lerp(look.lake, look.mid, 0.35)!,
          ],
        ).createShader(lake),
    );

    canvas.save();
    canvas.clipRect(lake);
    // The mountains, upside down and fainter, as still water holds them.
    canvas.save();
    canvas.translate(0, 2 * shore);
    canvas.scale(1, -1);
    for (final ScenePeak peak in peaks) {
      final double foot = shore;
      final double rise = math.max(18, peak.height * h * Land.peakRise);
      final Path outline = Path.from(
        _mountain(peak.x * w, foot, rise * 0.9, peak.form, peak.exam),
      )..close();
      canvas.drawPath(
        outline,
        _fill
          ..color = Color.lerp(
            look.peak,
            look.peakDeep,
            0.25 + 0.75 * peak.recall,
          )!.withValues(alpha: 0.32),
      );
    }
    canvas.restore();

    // The path of light on the water.
    final double sun = scene.light.sun;
    final Moon? m = moon;
    double? column;
    Color? gleam;
    if (sun > -3 && sun < 30) {
      column = scene.light.across * w;
      gleam = look.glow;
    } else if (look.night > 0.5 && m != null && m.lit > 0.05) {
      column = m.centre.dx;
      gleam = const Color(0xFFFFF4D6);
    }
    if (column != null && gleam != null) {
      final Rect glow = Rect.fromCenter(
        center: Offset(column, shore + (bottom - shore) * 0.45),
        width: 34,
        height: (bottom - shore) * 1.3,
      );
      canvas.drawOval(
        glow,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              gleam.withValues(alpha: 0.38),
              gleam.withValues(alpha: 0),
            ],
          ).createShader(glow),
      );
      for (int i = 0; i < 12; i++) {
        final double v = hashToUnit('gleam-$i', 3);
        final double y = shore + 2 + v * (bottom - shore - 3);
        final double half = 1.5 + 5 * v * hashToUnit('gleam-$i', 5);
        final double off = (hashToUnit('gleam-$i', 7) - 0.5) * (6 + 14 * v);
        _line
          ..strokeWidth = 0.9
          ..color = gleam.withValues(alpha: 0.75 * (1 - v * 0.5));
        canvas.drawLine(
          Offset(column + off - half, y),
          Offset(column + off + half, y),
          _line,
        );
      }
    }

    // Ripples: the few lines that make a colour into water.
    for (int i = 0; i < 7; i++) {
      final double y =
          shore + 3 + hashToUnit('ripple-$i', 3) * (bottom - shore - 4);
      final double x = hashToUnit('ripple-$i', 7) * w;
      final double len = 18 + 40 * hashToUnit('ripple-$i', 11);
      _line
        ..strokeWidth = 0.7
        ..color = Color.lerp(
          look.lake,
          const Color(0xFFFFFFFF),
          0.5,
        )!.withValues(alpha: 0.35);
      canvas.drawLine(Offset(x, y), Offset(x + len, y), _line);
    }
    canvas.restore();

    // The far shore, a thin light line where water meets land.
    _line
      ..strokeWidth = 0.8
      ..color = look.rim.withValues(alpha: 0.45);
    canvas.drawLine(Offset(0, shore), Offset(w, shore), _line);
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
    final Path land = Path()..moveTo(0, h + 1);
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
      ..lineTo(w, h + 1)
      ..close();

    final Color hill = far ? look.hillFar : look.hillNear;
    final double top = h * (far ? Land.farRidge : Land.nearRidge) - 8;
    final Rect box = Rect.fromLTRB(0, top, w, h);
    canvas.drawPath(
      land,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            hill,
            Color.lerp(hill, const Color(0xFF05070F), far ? 0.18 : 0.32)!,
          ],
        ).createShader(box),
    );

    // Light along the ridge, the line an anime background always has.
    _line
      ..strokeWidth = far ? 1.0 : 1.3
      ..color = (scene.season == 'winter' ? const Color(0xFFF4F7FF) : look.rim)
          .withValues(
            alpha: scene.season == 'winter' ? 0.8 : (far ? 0.35 : 0.45),
          );
    canvas.drawPath(ridge, _line);

    if (!far) {
      // Grass on the near hill: short strokes leaning with the wind.
      _line
        ..strokeWidth = 0.7
        ..color = Color.lerp(hill, look.rim, 0.28)!.withValues(alpha: 0.55);
      for (int i = 0; i < (w / 6).round(); i++) {
        final double x = hashToUnit('grass-$i', 3) * w;
        final double ground = ridgeAt(x, size, far: false);
        final double y =
            ground + 3 + hashToUnit('grass-$i', 7) * (h - ground - 10);
        final double len = 2.5 + 2.5 * hashToUnit('grass-$i', 11);
        canvas.drawLine(Offset(x, y), Offset(x + len * 0.35, y - len), _line);
      }
    }
  }

  /// Blades against the frame's lower edge, dark, as a foreground is.
  void _paintGrass(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Color blade = Color.lerp(
      look.hillNear,
      const Color(0xFF03050B),
      0.45,
    )!;
    final Path blades = Path();
    for (double x = -2; x < w + 2; x += 3.2) {
      final int i = (x * 10).round();
      final double tall = 3 + 7 * hashToUnit('blade-$i', 3);
      final double lean = (hashToUnit('blade-$i', 5) - 0.4) * 3.5;
      blades
        ..moveTo(x - 1.2, h + 1)
        ..quadraticBezierTo(x + lean * 0.3, h - tall * 0.6, x + lean, h - tall)
        ..quadraticBezierTo(x + 0.4, h - tall * 0.5, x + 1.2, h + 1)
        ..close();
    }
    canvas.drawPath(blades, _fill..color = blade);
  }

  // ---- trees --------------------------------------------------------------

  /// Where a tree's root is, and how large it is drawn.
  ({Offset root, double scale}) placeTree(SceneTree t, Size size) {
    final double x = 6 + t.x * (size.width - 12);
    final double farY = ridgeAt(x, size, far: true);
    final double nearY = ridgeAt(x, size, far: false);
    // Drawn at their first size on a 148pt stage, and in proportion to a
    // taller one, so a forest keeps its place in the picture.
    final double grow = (size.height / 148).clamp(0.8, 1.4);
    if (t.depth < 0.5) {
      final double d = t.depth / 0.5;
      final double y = farY + 3 + d * math.max(0, nearY - farY - 11);
      return (root: Offset(x, y), scale: (0.66 + 0.18 * d) * grow);
    }
    final double d = (t.depth - 0.5) / 0.5;
    final double bottom = size.height - Land.rulerRoom;
    final double y = nearY + 4 + d * math.max(0, bottom - nearY - 4);
    return (root: Offset(x, y), scale: (0.88 + 0.30 * d) * grow);
  }

  /// A temperature, as the scene's light falls on it: its own colour, a
  /// little into the dark at night, and never another hue.
  Color _crown(Temperature t) =>
      Color.lerp(palette.of(t), const Color(0xFF0A0E1C), look.night * 0.28)!;

  void _paintTree(Canvas canvas, Size size, SceneTree t) {
    final ({Offset root, double scale}) at = placeTree(t, size);
    final Offset r = at.root;
    final double s = at.scale;
    // Each tree leans and differs a little by its own concept, so a forest is
    // not one stamp repeated.
    final double lean = (hashToUnit(t.concept, 31) - 0.5) * 2.4 * s;
    final double vary = 0.88 + 0.24 * hashToUnit(t.concept, 37);
    final Color trunk = Color.lerp(
      look.hillNear,
      const Color(0xFF05070F),
      0.55,
    )!;

    // A partner's tree with no warmth shared (ADR-0096): a tree, drawn in ink
    // and nothing else, because no temperature travelled and colour here
    // would claim one.
    if (!t.known) {
      _conifer(
        canvas,
        r,
        16 * s * vary,
        8.4 * s,
        2,
        lean,
        trunk,
        Color.lerp(look.hillNear, const Color(0xFFFFFFFF), 0.34)!,
      );
      return;
    }

    if (t.stage != Heat.unlit) {
      // Its shadow on the grass, away from the light.
      canvas.drawOval(
        Rect.fromCenter(
          center: r.translate((_lightFromRight ? -3 : 3) * s, 0.4),
          width: 9 * s,
          height: 2.2 * s,
        ),
        _fill..color = const Color(0xFF05070F).withValues(alpha: 0.22),
      );
    }

    switch (t.stage) {
      case Heat.unlit:
        // A seed: the outline of a thing not yet grown - the same grammar as
        // an unlit star's ring.
        _line
          ..strokeWidth = 0.8
          ..color = Color.lerp(
            look.hillNear,
            const Color(0xFFFFFFFF),
            0.42,
          )!.withValues(alpha: 0.85);
        canvas.drawCircle(r.translate(0, -1.1 * s), 1.1 * s, _line);
      case Heat.seen:
        // A sapling: a stem and its first two leaves.
        final double tall = 7 * s * vary;
        final Offset tip = r.translate(lean * 0.4, -tall);
        _stem(canvas, r, tip, 0.8 * s, trunk);
        final Color leaf = _crown(Temperature.seen);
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
          _crown(Temperature.encoded),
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
          _crown(Temperature.mastered),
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
        final Color leaf = _crown(Temperature.cooling);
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

  /// A conifer in [tiers], its crown the temperature's colour, cel-shaded:
  /// the side toward the light lifted, an edge in the hill's own dark.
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
    final Color lit = Color.lerp(crown, const Color(0xFFFFFFFF), 0.28)!;
    final Color edge = Color.lerp(crown, const Color(0xFF05070F), 0.55)!;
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
      canvas.save();
      canvas.clipPath(tier);
      canvas.drawRect(
        _lightFromRight
            ? Rect.fromLTRB(x + half * 0.05, apex, x + half, base + step)
            : Rect.fromLTRB(x - half, apex, x - half * 0.05, base + step),
        _fill..color = lit.withValues(alpha: 0.55),
      );
      canvas.restore();
      _line
        ..strokeWidth = 0.55
        ..color = edge.withValues(alpha: 0.7);
      canvas.drawPath(tier, _line);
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
    final Color mist = look.mist;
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
            mist.withValues(alpha: 0.85 * strength),
            mist.withValues(alpha: 0.45 * strength),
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
      paintLantern(
        canvas,
        root,
        palette,
        stone: look.stone,
        glow: 0.35 + 0.65 * look.night,
      );
    }
  }

  // ---- the air ------------------------------------------------------------

  /// What moves: the season's specks, the lanterns breathing, glints on the
  /// water. Drawn at the first instant when nothing may move.
  void _paintAir(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double t = _t;

    // The lanterns breathe: a halo a little brighter and dimmer.
    final List<Offset> roots = lanternRoots(size);
    for (int i = 0; i < roots.length; i++) {
      final double breath = 0.5 + 0.5 * math.sin(t * 1.7 + i * 1.3);
      final Offset window = roots[i].translate(0, -8.9);
      canvas.drawCircle(
        window,
        7,
        Paint()
          ..color = _lanternLight.withValues(
            alpha: (0.10 + 0.14 * breath) * (0.4 + 0.6 * look.night),
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }

    // Glints on the lake.
    final double shore = h * Land.shore;
    final double lakeLow = h * Land.farRidge - 6;
    for (int i = 0; i < 6; i++) {
      final double twinkle = math.max(0, math.sin(t * 2.1 + i * 2.4));
      if (twinkle <= 0.05) continue;
      final Offset at = Offset(
        hashToUnit('glint-$i', 3) * w,
        shore +
            3 +
            hashToUnit('glint-$i', 7) * math.max(1, lakeLow - shore - 3),
      );
      _line
        ..strokeWidth = 0.9
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.5 * twinkle);
      canvas.drawLine(at.translate(-2.5, 0), at.translate(2.5, 0), _line);
    }

    _paintSeason(canvas, w, h, t);
  }

  /// The season's specks. Winter is snow falling and lying on the ridges;
  /// spring petals; summer fireflies after dark and seeds on the air by day;
  /// autumn leaves.
  void _paintSeason(Canvas canvas, double w, double h, double t) {
    final String? season = scene.season;
    if (season == null) return;
    final double fall = h - 16;
    final int count = season == 'winter' ? 26 : 14;
    for (int i = 0; i < count; i++) {
      final String key = '$season-$i';
      final double u = hashToUnit(key, 41);
      final double v = hashToUnit(key, 43);
      final double turn = (hashToUnit(key, 47) - 0.5) * 2.4 + t * (0.6 + v);
      switch (season) {
        case 'spring':
          final double y = (v * fall + t * (7 + 5 * u)) % fall;
          final double x = (u * w + t * 5 + 6 * math.sin(t * 0.7 + i)) % w;
          _petal(canvas, Offset(x, y), turn);
        case 'summer':
          if (look.night > 0.3) {
            final double glow = 0.5 + 0.5 * math.sin(t * 1.9 + i * 2.1);
            final Offset at = Offset(
              u * w + 6 * math.sin(t * 0.4 + i),
              h * (Land.nearRidge - 0.10 + 0.14 * v) +
                  4 * math.cos(t * 0.5 + i),
            );
            _firefly(canvas, at, glow * look.night);
          } else {
            final double y = fall - ((v * fall + t * (3 + 2 * u)) % fall);
            final double x = (u * w + 4 * math.sin(t * 0.5 + i)) % w;
            _fill.color = const Color(0xFFFFFFFF).withValues(alpha: 0.7);
            canvas.drawCircle(Offset(x, y), 0.9, _fill);
          }
        case 'winter':
          final double y = (v * fall + t * (6 + 6 * u)) % fall;
          final double x = (u * w + 5 * math.sin(t * 0.6 + i)) % w;
          _fill.color = const Color(0xFFFFFFFF).withValues(alpha: 0.85);
          canvas.drawCircle(
            Offset(x, y),
            0.7 + 0.8 * hashToUnit(key, 53),
            _fill,
          );
        default:
          // Autumn: leaves, in a muted tone that is no temperature's.
          final double y = (v * fall + t * (6 + 4 * u)) % fall;
          final double x = (u * w + t * 4 + 8 * math.sin(t * 0.8 + i)) % w;
          _leaf(
            canvas,
            Offset(x, y),
            4.2,
            2.0,
            turn,
            const Color(0xFFB09A86).withValues(alpha: 0.9),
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
      width: 3.0,
      height: 1.8,
    );
    canvas.drawOval(oval, _fill..color = const Color(0xFFFCE8EF));
    _line
      ..strokeWidth = 0.4
      ..color = const Color(0xFFE9B8C8);
    canvas.drawOval(oval, _line);
    canvas.restore();
  }

  void _firefly(Canvas canvas, Offset c, double glow) {
    const Color spark = Color(0xFFF1FFA8);
    canvas.drawCircle(
      c,
      3.4,
      Paint()
        ..color = spark.withValues(alpha: 0.45 * glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6),
    );
    canvas.drawCircle(
      c,
      0.9,
      _fill..color = spark.withValues(alpha: 0.4 + 0.6 * glow),
    );
  }

  /// The painting meets the page: its last points dissolve into the ground,
  /// the way a title card's picture does.
  void _paintFade(Canvas canvas, Size size) {
    const double fade = 9;
    final Rect band = Rect.fromLTWH(0, size.height - fade, size.width, fade);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[palette.ground.withValues(alpha: 0), palette.ground],
        ).createShader(band),
    );
  }

  @override
  bool shouldRepaint(ScenePainter old) =>
      !identical(old.scene, scene) ||
      old.palette != palette ||
      old.moon != moon ||
      old.stageTop != stageTop ||
      old.part != part;
}

/// The landscape as a still picture, for the home-screen widget (ADR-0078,
/// ADR-0095), in the light of the home screen's own theme: noon on a light
/// one and night on a dark one, because a picture the launcher keeps cannot
/// know the hour it is looked at. Today's lanterns and the clouds of what is
/// due are left out for the same reason (see [SceneView.still]); the moon is
/// the recall the app last answered.
Future<Uint8List?> paintScenePng({
  required SceneView scene,
  required double? recall,
  required Palette palette,
  required Size size,
  double pixelRatio = 3,
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder)..scale(pixelRatio);
  const double radius = 18;
  ScenePainter(
    scene: scene.still(palette.isDark ? SceneLight.midnight : SceneLight.noon),
    palette: palette,
    moon: recall == null
        ? null
        : Moon(
            lit: recall,
            centre: Offset(size.width - 14 - radius, 10 + radius),
            radius: radius,
          ),
  ).paint(canvas, size);
  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage(
    (size.width * pixelRatio).round(),
    (size.height * pixelRatio).round(),
  );
  picture.dispose();
  final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png?.buffer.asUint8List();
}

/// The light in a lantern's window: warm, and pale enough that it is never
/// mistaken for the amber of a learned concept.
const Color _lanternLight = Color(0xFFFFF0C8);

/// A stone lantern, lit, standing on [r]. Only lit ones are ever drawn: there
/// are no empty ones waiting to be filled, because a row of dark lanterns is a
/// quota (ADR-0094).
///
/// Public so the legend's key is this same drawing, smaller. In the scene the
/// stone takes the hour's own dark, and the window glows more as the sky goes
/// down; in the legend it is ink on the page.
void paintLantern(
  Canvas canvas,
  Offset r,
  Palette palette, {
  double scale = 1,
  Color? stone,
  double? glow,
}) {
  canvas.save();
  canvas.translate(r.dx, r.dy);
  canvas.scale(scale);
  final Paint fill = Paint()..isAntiAlias = true;
  final Color rock =
      stone ??
      (palette.isDark
          ? palette.inkFaint.withValues(alpha: 0.95)
          : palette.ink.withValues(alpha: 0.78));
  fill.color = rock;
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
  final Color light = stone != null
      ? _lanternLight
      : (palette.isDark
            ? Color.lerp(palette.ground, palette.ink, 0.92)!
            : palette.surface);
  final double halo = glow ?? palette.glow;
  if (halo > 0) {
    canvas.drawCircle(
      window.center,
      6,
      Paint()
        ..color = light.withValues(alpha: 0.42 * halo)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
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
    fill..color = rock,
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
// The hour's colours (ADR-0095)
// ---------------------------------------------------------------------------

/// The scene's colours at one height of the sun.
///
/// **The stage's colour is the hour, and nothing else.** Keyed by the sun's
/// height the core answers, and blended between keys, so the sky moves
/// through the day continuously rather than jumping at a phase's edge. The
/// hills stay cool and low in chroma at every hour, which is what keeps a
/// temperature the brightest colour on the land.
class SkyLook {
  const SkyLook({
    required this.zenith,
    required this.mid,
    required this.horizon,
    required this.glow,
    required this.cloudLit,
    required this.cloudBody,
    required this.cloudShade,
    required this.range,
    required this.peak,
    required this.peakDeep,
    required this.lake,
    required this.hillFar,
    required this.hillNear,
    required this.rim,
    required this.mist,
    required this.stone,
    required this.night,
  });

  final Color zenith;
  final Color mid;
  final Color horizon;

  /// The sun's glow, and the path of light it lays on the water.
  final Color glow;
  final Color cloudLit;
  final Color cloudBody;
  final Color cloudShade;

  /// The far ranges, before distance fades them.
  final Color range;

  /// A path's mountain with nothing recalled, and fully held.
  final Color peak;
  final Color peakDeep;
  final Color lake;
  final Color hillFar;
  final Color hillNear;

  /// Light along a ridge.
  final Color rim;
  final Color mist;

  /// A lantern's stone.
  final Color stone;

  /// 0 by day to 1 in deep night: how much the stars, the lanterns and the
  /// moonlight show.
  final double night;

  /// The look at a sun [sun] degrees above the horizon.
  static SkyLook at(double sun) {
    if (sun <= _keys.first.$1) return _keys.first.$2;
    if (sun >= _keys.last.$1) return _keys.last.$2;
    for (int i = 1; i < _keys.length; i++) {
      final (double hi, SkyLook b) = _keys[i];
      if (sun <= hi) {
        final (double lo, SkyLook a) = _keys[i - 1];
        return _mix(a, b, (sun - lo) / (hi - lo));
      }
    }
    return _keys.last.$2;
  }

  static SkyLook _mix(SkyLook a, SkyLook b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    return SkyLook(
      zenith: c(a.zenith, b.zenith),
      mid: c(a.mid, b.mid),
      horizon: c(a.horizon, b.horizon),
      glow: c(a.glow, b.glow),
      cloudLit: c(a.cloudLit, b.cloudLit),
      cloudBody: c(a.cloudBody, b.cloudBody),
      cloudShade: c(a.cloudShade, b.cloudShade),
      range: c(a.range, b.range),
      peak: c(a.peak, b.peak),
      peakDeep: c(a.peakDeep, b.peakDeep),
      lake: c(a.lake, b.lake),
      hillFar: c(a.hillFar, b.hillFar),
      hillNear: c(a.hillNear, b.hillNear),
      rim: c(a.rim, b.rim),
      mist: c(a.mist, b.mist),
      stone: c(a.stone, b.stone),
      night: a.night + (b.night - a.night) * t,
    );
  }
}

/// The keys, by the sun's height in degrees: deep night, the blue hour, the
/// sun on the horizon, the golden hour, late morning, full day.
const List<(double, SkyLook)> _keys = <(double, SkyLook)>[
  (
    -18,
    SkyLook(
      zenith: Color(0xFF060A1C),
      mid: Color(0xFF111C44),
      horizon: Color(0xFF2B3A74),
      glow: Color(0xFF2B3566),
      cloudLit: Color(0xFF4A5A94),
      cloudBody: Color(0xFF1E2750),
      cloudShade: Color(0xFF0F1533),
      range: Color(0xFF1A2550),
      peak: Color(0xFF223062),
      peakDeep: Color(0xFF060A1D),
      lake: Color(0xFF111A3C),
      hillFar: Color(0xFF111834),
      hillNear: Color(0xFF0A0F22),
      rim: Color(0xFF6E83C8),
      mist: Color(0xFF3A4676),
      stone: Color(0xFF151A30),
      night: 1,
    ),
  ),
  (
    -8,
    SkyLook(
      zenith: Color(0xFF131C48),
      mid: Color(0xFF2F3D7C),
      horizon: Color(0xFF7670AC),
      glow: Color(0xFFA886C0),
      cloudLit: Color(0xFFC3A4D2),
      cloudBody: Color(0xFF454C88),
      cloudShade: Color(0xFF262D5E),
      range: Color(0xFF3E4884),
      peak: Color(0xFF465290),
      peakDeep: Color(0xFF161D4A),
      lake: Color(0xFF2C3670),
      hillFar: Color(0xFF272F60),
      hillNear: Color(0xFF171C42),
      rim: Color(0xFFA698D8),
      mist: Color(0xFF7479AE),
      stone: Color(0xFF12162F),
      night: 0.75,
    ),
  ),
  (
    -1,
    SkyLook(
      zenith: Color(0xFF2B4488),
      mid: Color(0xFFB07AA4),
      horizon: Color(0xFFFFA874),
      glow: Color(0xFFFFB872),
      cloudLit: Color(0xFFFFC593),
      cloudBody: Color(0xFFA27CA4),
      cloudShade: Color(0xFF5E4E84),
      range: Color(0xFF7C6FA2),
      peak: Color(0xFF786CA0),
      peakDeep: Color(0xFF3B3668),
      lake: Color(0xFFC88FA6),
      hillFar: Color(0xFF4B4376),
      hillNear: Color(0xFF2B2754),
      rim: Color(0xFFFFBE90),
      mist: Color(0xFFDDAFC0),
      stone: Color(0xFF1C1936),
      night: 0.32,
    ),
  ),
  (
    6,
    SkyLook(
      zenith: Color(0xFF3468B6),
      mid: Color(0xFF93A9D8),
      horizon: Color(0xFFFFD6A0),
      glow: Color(0xFFFFD592),
      cloudLit: Color(0xFFFFEBC8),
      cloudBody: Color(0xFFF1DDD2),
      cloudShade: Color(0xFFA995B4),
      range: Color(0xFF95A5CE),
      peak: Color(0xFF8391C2),
      peakDeep: Color(0xFF4A5A90),
      lake: Color(0xFFE2C8B0),
      hillFar: Color(0xFF6C7CA8),
      hillNear: Color(0xFF414E7C),
      rim: Color(0xFFFFDCA4),
      mist: Color(0xFFF4E4D6),
      stone: Color(0xFF23283E),
      night: 0.06,
    ),
  ),
  (
    16,
    SkyLook(
      zenith: Color(0xFF2869C6),
      mid: Color(0xFF7FB1E8),
      horizon: Color(0xFFE4F0F4),
      glow: Color(0xFFFFF3D2),
      cloudLit: Color(0xFFFFFFFF),
      cloudBody: Color(0xFFF7F6F4),
      cloudShade: Color(0xFFB9C6DE),
      range: Color(0xFF9FB9DC),
      peak: Color(0xFF88A2CE),
      peakDeep: Color(0xFF4C6A9E),
      lake: Color(0xFFBBD6EE),
      hillFar: Color(0xFF7894BA),
      hillNear: Color(0xFF4C6690),
      rim: Color(0xFFFFF4DA),
      mist: Color(0xFFF0F5F9),
      stone: Color(0xFF283044),
      night: 0,
    ),
  ),
  (
    40,
    SkyLook(
      zenith: Color(0xFF1B5DC2),
      mid: Color(0xFF5EA2EC),
      horizon: Color(0xFFD2EAFA),
      glow: Color(0xFFFFFFFF),
      cloudLit: Color(0xFFFFFFFF),
      cloudBody: Color(0xFFFFFFFF),
      cloudShade: Color(0xFFBDD1EC),
      range: Color(0xFFA6C3E4),
      peak: Color(0xFF8EAAD6),
      peakDeep: Color(0xFF506FA2),
      lake: Color(0xFFA6CEF0),
      hillFar: Color(0xFF82A2C6),
      hillNear: Color(0xFF52729A),
      rim: Color(0xFFFFFFFF),
      mist: Color(0xFFF2F7FB),
      stone: Color(0xFF2A3246),
      night: 0,
    ),
  ),
];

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
/// Drawn the way a manga artist draws one: a hairline limb, **screentone** on
/// the side in shadow - dots on a 45° grid, the printed way to make a tone
/// with nothing but ink - and the lit side clean. Since ADR-0095 it hangs in
/// a painted sky, so its shadow is that sky a shade lighter, as the unlit moon
/// is by day, and its light glows more as the sky goes down.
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

/// Draws [moon] in the hour's sky.
void _paintMoon(Canvas canvas, Moon moon, SkyLook look) {
  final Offset c = moon.centre;
  final double r = moon.radius;
  final Rect disc = Rect.fromCircle(center: c, radius: r);
  final Path whole = Path()..addOval(disc);
  final Path lit = moonLit(c, r, moon.lit);
  final bool anyLit = moon.lit > 0.004;
  const Color white = Color(0xFFFFFFFF);

  // The unlit disc: the sky a shade lighter, so a new moon is still a moon.
  final Color shadow = Color.lerp(look.mid, white, 0.16 + 0.06 * look.night)!;
  canvas.drawCircle(c, r, Paint()..color = shadow);

  const Color light = Color(0xFFFFF7E2);
  if (anyLit) {
    canvas.drawPath(
      lit,
      Paint()
        ..color = light.withValues(alpha: 0.18 + 0.42 * look.night)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.5),
    );
  }

  // The side in shadow, in screentone.
  canvas.save();
  canvas.clipPath(
    anyLit ? Path.combine(PathOperation.difference, whole, lit) : whole,
  );
  final Paint dot = Paint()
    ..isAntiAlias = true
    ..color = Color.lerp(
      look.mid,
      const Color(0xFF05070F),
      0.25,
    )!.withValues(alpha: 0.55);
  const double pitch = 3.1;
  const double dotR = 0.6;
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

  // The limb: a hairline round the whole disc.
  canvas.drawCircle(
    c,
    r - 0.45,
    Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = light.withValues(alpha: 0.55),
  );

  if (!anyLit) return;
  canvas.drawPath(lit, Paint()..color = light);

  // A few craters on the lit side, as rings - the line a pen makes, and the
  // difference between a moon and a pie chart. Fixed, like the real moon's.
  canvas.save();
  canvas.clipPath(lit);
  final Paint crater = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8
    ..color = const Color(0xFFD9CCB0).withValues(alpha: 0.7);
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
