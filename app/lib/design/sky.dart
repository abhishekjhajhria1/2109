/// The sky.
///
/// **The map is not a graph layout.** Position always comes from
/// `FNV-1a(concept_id, salt)` with two salts, and a style decides only what to
/// do with those two numbers — colour, size and identity are untouched. Switch
/// styles and every star is exactly where it was, which is what stops
/// personalisation from costing the spatial memory the map exists to build.
///
/// The hash is **byte-for-byte the one the extension ships**
/// (`extension/src/popup.js`), including both salts and the 14pt inset. That is
/// not tidiness: a concept has to land in the same place on the phone as in the
/// popup, or the reader has two maps of one sky and neither is memorable.
///
/// A star whose position is a simulation is a star that cannot be relied on, so
/// the drift is a pure function of time and the star's own hash — not a particle
/// system, not force-directed. It loops seamlessly every 90 seconds, runs at
/// 30fps rather than 60 because nobody is looking directly at it, and falls back
/// to a static Constellation under Reduce Motion.
///
/// **Do not scale the sky.** It is a picture; scaling it with the reader's type
/// size would make the map mean different things to two people.
library;

import 'dart:math' as math;
import 'dart:typed_data' show ByteData, Uint8List;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import 'metrics.dart';
import 'motion.dart';
import 'skin.dart';
import 'tokens.dart';

/// FNV-1a, folded to 0..1.
///
/// Transcribed from the extension, `Math.imul` and all: the multiply is masked
/// to 32 bits so a Dart 64-bit int produces the same low word JavaScript does,
/// and `codeUnitAt` matches `charCodeAt` exactly — both are UTF-16 code units,
/// which matters the moment a concept id is not ASCII.
double hashToUnit(String text, int salt) {
  int hash = (2166136261 ^ salt) & 0xFFFFFFFF;
  for (int i = 0; i < text.length; i++) {
    hash ^= text.codeUnitAt(i);
    hash = (hash * 16777619) & 0xFFFFFFFF;
  }
  return (hash % 10000) / 10000;
}

/// How the two hashed numbers are arranged.
///
/// Every style reads the same two numbers. None of them invents a position, and
/// none of them touches colour or radius.
enum SkyStyle {
  /// Hashed scatter, threads between near neighbours. The only one that is
  /// *only* the hash.
  constellation('Constellation'),

  /// The same stars on a slow current; threads stretch and relax.
  stream('Stellar stream');

  const SkyStyle(this.label);

  /// The word in the style picker.
  final String label;
}

/// One star, placed.
///
/// Returned by the painter so hit-testing uses the coordinates the paint
/// actually used. Recomputing them at tap time would be a second copy of the
/// layout rule, and the two would drift.
class PlacedStar {
  const PlacedStar(this.node, this.at, this.radius);

  /// The concept.
  final MapNode node;

  /// Where it landed.
  final Offset at;

  /// How large it drew.
  final double radius;
}

/// The moon over Today's sky (ADR-0092).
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
class SkyMoon {
  const SkyMoon({
    required this.lit,
    required this.centre,
    required this.radius,
  });

  /// The lit share, 0..1. Waxing, lit from the right, as the moon is seen
  /// from India and Japan.
  final double lit;

  /// Where it stands, in the sky's own coordinates.
  final Offset centre;

  /// Its radius in points. **Not scaled by the reader's type size** - it is
  /// part of the picture (see the library comment).
  final double radius;

  @override
  bool operator ==(Object other) =>
      other is SkyMoon &&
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
void _paintMoon(Canvas canvas, SkyMoon moon, Palette palette) {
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

/// Draws a sky, and stops when nothing is watching.
class SkyView extends StatefulWidget {
  const SkyView({
    super.key,
    required this.nodes,
    required this.tuning,
    this.style = SkyStyle.constellation,
    this.fadeBottom = false,
    this.onStarTapped,
    this.moon,
  });

  /// The moon, on Today only (ADR-0092). Null everywhere else, and on Today
  /// before a path is chosen.
  final SkyMoon? moon;

  /// Every concept this reader has touched. **Empty is a real answer** — day
  /// one has no stars, and the painter draws an empty sky rather than an empty
  /// box.
  final List<MapNode> nodes;

  /// Which of the five places this sky is being drawn.
  final SkyTuning tuning;

  /// How the hash is arranged.
  final SkyStyle style;

  /// Fade into the ground over the last quarter — the Today band, which is
  /// full-bleed and never a card.
  final bool fadeBottom;

  /// A star was tapped. Nearest wins, within [starHit].
  final void Function(MapNode)? onStarTapped;

  @override
  State<SkyView> createState() => _SkyViewState();
}

class _SkyViewState extends State<SkyView> with SingleTickerProviderStateMixin {
  /// One ticker for the whole sky, never one per star.
  ///
  /// **Created eagerly in [initState], not lazily in the field initialiser.**
  /// `createTicker` looks up the `TickerMode` inherited widget, and a lazy field
  /// that is first touched in [dispose] — which is exactly what a Constellation
  /// sky does, since it never starts its ticker — performs that lookup on a
  /// deactivated element and trips the framework's ancestor-lookup assertion. A
  /// stopped ticker costs nothing, so there is no reason to defer it.
  late final Ticker _ticker;

  /// The painter listens to this instead of the widget rebuilding. A `setState`
  /// per frame would rebuild the subtree thirty times a second to move a
  /// picture that owns no widgets.
  final ValueNotifier<double> _phase = ValueNotifier<double>(0);

  Duration _lastFrame = Duration.zero;

  /// Where every star landed on the last paint, for hit-testing.
  List<PlacedStar> _placed = const [];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    if (widget.style == SkyStyle.stream) _ticker.start();
  }

  @override
  void didUpdateWidget(SkyView old) {
    super.didUpdateWidget(old);
    final bool wants = widget.style == SkyStyle.stream;
    if (wants && !_ticker.isActive) _ticker.start();
    if (!wants && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    // A leaked ticker keeps the sky painting after the screen is gone, and
    // shows up as battery drain nobody can reproduce.
    _ticker.dispose();
    _phase.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    // 30fps, not 60. It is ambient drift, and doubling the frame rate doubles
    // the cost for motion nobody is looking directly at.
    if (elapsed - _lastFrame < const Duration(milliseconds: 33)) return;
    _lastFrame = elapsed;
    // Seamless: the phase is the fraction of a 90-second loop, so the last
    // frame of a cycle is the first frame of the next one.
    _phase.value = (elapsed.inMilliseconds % 90000) / 90000;
  }

  void _tapped(Offset local) {
    final void Function(MapNode)? onTap = widget.onStarTapped;
    if (onTap == null || _placed.isEmpty) return;
    PlacedStar? best;
    double bestDistance = starHit * starHit;
    for (final PlacedStar star in _placed) {
      final double dx = star.at.dx - local.dx;
      final double dy = star.at.dy - local.dy;
      final double d = dx * dx + dy * dy;
      // Nearest wins. A star draws at 2.6-4.8pt and hit-tests at 22, and the
      // gap between the two is not slack: a 3pt target is unhittable, and
      // growing the drawing to meet the finger would make the map lie about
      // what is known.
      if (d < bestDistance) {
        bestDistance = d;
        best = star;
      }
    }
    if (best != null) onTap(best.node);
  }

  @override
  Widget build(BuildContext context) {
    final Palette palette = Skin.of(context);
    final bool still = reduced(context);

    Widget sky = RepaintBoundary(
      child: CustomPaint(
        painter: _SkyPainter(
          nodes: widget.nodes,
          tuning: widget.tuning,
          // Reduce Motion renders as a static Constellation. The state is
          // unchanged; only the travel is gone.
          style: still ? SkyStyle.constellation : widget.style,
          palette: palette,
          fadeBottom: widget.fadeBottom,
          moon: widget.moon,
          phase: _phase,
          onPlaced: (List<PlacedStar> placed) => _placed = placed,
        ),
        size: Size.infinite,
      ),
    );

    if (widget.onStarTapped != null) {
      sky = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (TapDownDetails d) => _tapped(d.localPosition),
        child: sky,
      );
    }
    return sky;
  }
}

/// The sky as a still picture, for a surface that cannot run Flutter: the home
/// screen's *Sky* widget (ADR-0078).
///
/// **The same painter Today uses**, at phase zero because a widget is a still,
/// with [SkyTuning.widget] — so the widget is this app seen from far away, not
/// a second drawing of the same data that could come to disagree with it. It
/// claims exactly what the map claims: a star lit at the temperature the core
/// answered, a ring for everything on the path not yet learned, and no number,
/// name or count at all (the table in `core/glance.dart`).
///
/// Returns PNG bytes, or null if the engine could not encode them. [size] is
/// in logical points and [pixelRatio] multiplies it into pixels.
Future<Uint8List?> paintSkyPng({
  required List<MapNode> nodes,
  required Palette palette,
  required Size size,
  double pixelRatio = 3,
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder)..scale(pixelRatio);
  final ValueNotifier<double> still = ValueNotifier<double>(0);
  try {
    // The app's own ground under everything: the widget's background is the
    // launcher's, and this picture must stand on graphite in both themes.
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.ground);
    _SkyPainter(
      nodes: nodes,
      tuning: SkyTuning.widget,
      style: SkyStyle.constellation,
      palette: palette,
      fadeBottom: false,
      phase: still,
      onPlaced: (_) {},
    ).paint(canvas, size);
  } finally {
    still.dispose();
  }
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

class _SkyPainter extends CustomPainter {
  _SkyPainter({
    required this.nodes,
    required this.tuning,
    required this.style,
    required this.palette,
    required this.fadeBottom,
    required this.phase,
    required this.onPlaced,
    this.moon,
  }) : super(repaint: phase);

  final List<MapNode> nodes;
  final SkyTuning tuning;
  final SkyStyle style;
  final Palette palette;
  final bool fadeBottom;
  final SkyMoon? moon;
  final ValueNotifier<double> phase;
  final void Function(List<PlacedStar>) onPlaced;

  /// Cached as fields. Allocating a `Paint` per frame is the most common jank
  /// source in this kind of drawing.
  final Paint _star = Paint()..isAntiAlias = true;
  final Paint _thread = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  final Paint _dust = Paint()..isAntiAlias = true;
  final Paint _knockout = Paint()..isAntiAlias = true;

  /// An unlit concept is drawn as an outline rather than a disc.
  ///
  /// **The one distinction on this map that is not a colour.** Every other
  /// difference between two stars is hue, and hue alone fails three ways at
  /// once: in light, where `unlit` at `#C8CCD8` sits six points of luminance
  /// off the ground it is painted on and simply disappears; in greyscale, where
  /// the whole sequence collapses into one value; and for the eight percent of
  /// men who cannot separate the teal from the amber four points across on a
  /// phone in daylight.
  ///
  /// Filled versus hollow survives all three, because it is a difference of
  /// *shape*. It is also the honest drawing: something not yet learned is an
  /// outline of a thing rather than a dimmer copy of it, and a sky where the
  /// lit stars are the only solid marks is a sky whose subject is what the
  /// reader knows.
  final Paint _ring = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke;

  /// The cap the extension uses. Past a couple of hundred stars the picture
  /// stops gaining information and starts costing frames.
  static const int _cap = 220;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // **The dust is always the bed, not only the empty state.** It used to draw
    // when there were no stars at all, which meant a reader with four lit
    // concepts got four dots in a void — honest, and it reads as a rendering
    // fault rather than as a beginning. The dust is not concepts and never
    // becomes any; it is the ground the map is drawn on, so there is no reason
    // for it to appear only when the map is empty. With it, four lit stars read
    // as four bright things in a field, which is what they are.
    _paintDust(canvas, size);
    if (nodes.isEmpty) {
      final SkyMoon? m = moon;
      if (m != null) _paintMoon(canvas, m, palette);
      if (fadeBottom) _paintFade(canvas, size);
      onPlaced(const []);
      return;
    }

    final double scale = tuning.scale;
    final double inset = 14 * scale;
    final double w = size.width - inset * 2;
    final double h = size.height - inset * 2;
    final double t = phase.value;

    final List<PlacedStar> placed = <PlacedStar>[];
    for (final MapNode node in nodes.take(_cap)) {
      double x = inset + hashToUnit(node.id, 3) * w;
      double y = inset + hashToUnit(node.id, 11) * h;

      if (style == SkyStyle.stream) {
        // A pure function of time and the star's own hash. Each star carries
        // its own offset into the loop, so the field breathes instead of
        // sliding as one sheet — and nothing anywhere holds a velocity.
        final double own = hashToUnit(node.id, 17);
        x += 18 * math.sin(2 * math.pi * (t + own));
        y += 9 * math.cos(2 * math.pi * (t + own * 1.7));
      }

      placed.add(
        PlacedStar(
          node,
          Offset(x, y),
          starRadius(
            state: _sizeOf(node.heat),
            recall: node.recall,
            scale: scale,
          ),
        ),
      );
    }

    // Threads first, so they pass behind the stars they join.
    _thread.color = palette.link.withValues(alpha: palette.link.a * 0.6);
    for (int i = 0; i < placed.length; i++) {
      for (int j = i + 1; j < placed.length; j++) {
        final double dx = placed[i].at.dx - placed[j].at.dx;
        final double dy = placed[i].at.dy - placed[j].at.dy;
        if (dx * dx + dy * dy < tuning.density) {
          canvas.drawLine(placed[i].at, placed[j].at, _thread);
        }
      }
    }

    // The moon, over the threads and under the stars (ADR-0092). Under them
    // because a star is a thing that can be tapped and the moon is not: a
    // star the moon hid would be a concept the map had quietly dropped.
    final SkyMoon? m = moon;
    if (m != null) _paintMoon(canvas, m, palette);

    for (final PlacedStar star in placed) {
      final Color fill = palette.of(_heatToken(star.node.heat));

      // A star that falls on the moon is cut out of it first - a ring of
      // ground around it, the way a manga artist clears tone from behind a
      // figure - so a ring stays a ring on the dots and a lit star does not
      // sink into moonlight.
      if (m != null &&
          (star.at - m.centre).distance < m.radius + star.radius + 1.5) {
        canvas.drawCircle(
          star.at,
          star.radius + 1.8,
          _knockout..color = palette.ground,
        );
      }

      // Unlit is a ring, and every temperature above it is a disc. See [_ring].
      if (star.node.heat == Heat.unlit) {
        _ring
          ..color = fill
          // Scaled with the star so the outline stays an outline rather than
          // becoming a filled dot at the map's zoom and a hairline at the
          // band's.
          ..strokeWidth = (star.radius * 0.52).clamp(0.7, 1.6);
        // Inset by half the stroke, so a ring and a disc of the same radius
        // occupy the same circle rather than the ring sitting outside it.
        canvas.drawCircle(star.at, star.radius - _ring.strokeWidth / 2, _ring);
        continue;
      }

      _star.color = fill;
      // **Stars glow in the sky and do not glow on paper** — a glow on paper is
      // a smudge. `palette.glow` is 1 in dark and 0 in light, so this is one
      // expression rather than a theme branch.
      final double blur = switch (star.node.heat) {
        Heat.mastered => 11 * scale,
        Heat.encoded => 6 * scale,
        _ => 0,
      };
      _star.maskFilter = (palette.glow > 0 && blur > 0)
          ? MaskFilter.blur(BlurStyle.normal, blur / 2)
          : null;
      canvas.drawCircle(star.at, star.radius, _star);
    }
    _star.maskFilter = null;

    if (fadeBottom) _paintFade(canvas, size);
    onPlaced(placed);
  }

  /// The ground the map is drawn on.
  ///
  /// These dots are **not concepts** and never become any — they are the field,
  /// seeded from their own index so they hold still between openings exactly as
  /// the real stars do. Drawn under every sky at every stage, so an empty sky is
  /// an empty *sky* rather than an empty box, and a nearly-empty one is a
  /// beginning rather than a fault.
  ///
  /// Fainter than any real star at any temperature, so nothing here can ever be
  /// mistaken for something the reader knows.
  void _paintDust(Canvas canvas, Size size) {
    // **The sky paints its own ground first, and that is not redundant.**
    //
    // A glowing star is drawn with a `MaskFilter.blur`, and a blur in a
    // `CustomPainter` samples the *layer* rather than this painter's own
    // output — the same hazard `_paintFade` records for blend modes. With
    // nothing opaque underneath, a glow inside a scroll view can pull in
    // whatever else that layer holds, including content scrolled past the
    // viewport, and smear a ghost of it across the sky. It is dark-only,
    // because `glow` is 0 in light, and it is exactly the kind of fault that
    // shows up in a golden and nowhere else.
    //
    // One `drawRect` per paint makes the sky self-contained wherever it is
    // drawn, which it always was in intent — every caller already sits on the
    // ground.
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.ground);
    _dust
      ..color = palette.unlit.withValues(alpha: 0.55)
      ..maskFilter = null;
    final int count = ((size.width * size.height) / 900).round();
    for (int i = 0; i < count; i++) {
      canvas.drawCircle(
        Offset(
          hashToUnit('empty-$i', 7) * size.width,
          hashToUnit('empty-$i', 13) * size.height,
        ),
        1.3,
        _dust,
      );
    }
  }

  /// The band fades into the ground over its last quarter, which is what lets it
  /// be full-bleed with a radius of zero and still not end in a hard edge.
  ///
  /// Painted as a gradient **in the ground's own colour**, not as a `dstOut`
  /// blend. A blend mode in a `CustomPainter` composites against the whole
  /// canvas rather than against this painter's own output, because there is no
  /// isolated layer to erase from — which drew a bright grey bar across the
  /// bottom of the band instead of a fade. The alternative is a `saveLayer` per
  /// frame, and that is a full-screen offscreen buffer for something a two-stop
  /// gradient does exactly.
  void _paintFade(Canvas canvas, Size size) {
    final Rect rect = Rect.fromLTWH(
      0,
      size.height * 0.7,
      size.width,
      size.height * 0.3,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.ground.withValues(alpha: 0), palette.ground],
        ).createShader(rect),
    );
  }

  static Temp _sizeOf(Heat heat) => switch (heat) {
    Heat.mastered => Temp.mastered,
    Heat.encoded => Temp.encoded,
    _ => Temp.other,
  };

  static Temperature _heatToken(Heat heat) => switch (heat) {
    Heat.unlit => Temperature.unlit,
    Heat.seen => Temperature.seen,
    Heat.encoded => Temperature.encoded,
    Heat.mastered => Temperature.mastered,
    Heat.cooling => Temperature.cooling,
  };

  @override
  bool shouldRepaint(_SkyPainter old) =>
      // Never unconditionally true: that repaints the sky on every unrelated
      // rebuild anywhere above it. The phase drives its own repaints through
      // `super.repaint`.
      !identical(old.nodes, nodes) ||
      old.style != style ||
      old.palette != palette ||
      old.fadeBottom != fadeBottom ||
      old.tuning != tuning ||
      old.moon != moon;
}
