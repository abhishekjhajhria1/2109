/// Where every place sits, in two dimensions and in three.
///
/// ## The one rule this file exists to hold
///
/// **A position is a pure function of the syllabus, and of nothing else.** Not
/// of the reader, not of the clock, not of a force simulation that settles
/// differently depending on what else was on screen. Two people with the same
/// content see the same world; the same person sees the same world on Tuesday
/// as on Monday; and the map can therefore be *remembered*, which is the entire
/// reason a spatial view beats a list.
///
/// That is the same commitment the hashed sky made and it is kept a stronger
/// way. The sky bought stability by throwing the graph away — every star landed
/// where its id hashed to, so two concepts that stand on each other could be at
/// opposite corners. Here the layout is derived *from the graph* and is still
/// completely deterministic, because it is a construction rather than a
/// simulation: sunflower placement inside a district, spiral packing between
/// them, and both are functions with no state.
///
/// ## What the shapes mean
///
/// Nothing in either layout is decorative. Each of these is readable off the
/// screen without a legend, which is what earns the drawing its screen:
///
/// - **Distance from the centre of a district** is depth — how many
///   prerequisites stand behind a concept. Foundations are in the middle;
///   advanced work rings the edge. So a district whose rim is lit and whose
///   centre is dark is a person who has been taught the hard thing and never
///   the easy one, and that is visible at a glance and from nothing else in the
///   product.
/// - **How long a helix strand is** is how much is in that domain. The coil
///   pitch is held between bounds, so length reads as size the way it does on a
///   chromosome spread.
/// - **Height up a strand** is, again, depth. The bottom of a strand is where a
///   beginner starts.
///
/// ## Cost
///
/// Both layouts are built once, off the first frame that needs them, and cached
/// for the life of the screen. Nothing in here runs per frame — the painters
/// read the arrays and project them, and projection is the only per-frame
/// arithmetic. Positions are held in `Float32List`s rather than in lists of
/// `Offset` for exactly that reason: a pan at 120Hz must not allocate 277
/// objects per frame.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Path, Rect;

import '../core/territory.dart';
import 'sky.dart' show hashToUnit;

/// The golden angle, in radians.
///
/// Phyllotaxis: the angle a sunflower puts between successive seeds, and the
/// only angle that never lets successive rings line up into spokes. Any
/// rational fraction of a turn produces visible arms, which read as a pattern
/// the data does not have.
const double _golden = 2.399963229728653;

/// How far apart two places sit, at rest.
///
/// The one number the whole 2D world is scaled by. Everything else in the chart
/// is derived from it, so the map can be made denser or airier by moving this
/// alone.
const double _spacing = 27;

/// The ground one place occupies, as a multiple of [_spacing].
///
/// A sunflower is laid out so that each point *owns* a disc of [_spacing], so
/// two neighbours end up roughly `1.85 × _spacing` apart rather than
/// `_spacing` — which is why a coastline drawn at the spacing did not join up
/// and the map read as foam rather than as land. Both radii are published from
/// here so the painter cannot transcribe a number that stops being true the day
/// the spacing moves.
const double contourReach = _spacing * 1.9;

/// The brighter ground of a district, same rule.
const double shoreReach = _spacing * 1.3;

/// Clear ground between two districts, and between two regions.
const double _pad = 13;

/// One place, laid out on the plane.
///
/// Held as parallel arrays rather than as objects: the painter walks all of them
/// on every frame and dereferencing 277 objects per frame to read two doubles is
/// the difference between a smooth pan and a stuttering one.
class Chart {
  const Chart({
    required this.x,
    required this.y,
    required this.districtAt,
    required this.districtRadius,
    required this.regionAt,
    required this.regionRadius,
    required this.bounds,
    required this.contours,
  });

  /// An empty world, for day one and for the camera.
  static final Chart empty = Chart(
    x: Float32List(0),
    y: Float32List(0),
    districtAt: const <Offset>[],
    districtRadius: const <double>[],
    regionAt: const <Offset>[],
    regionRadius: const <double>[],
    bounds: Rect.zero,
    contours: const <Path>[],
  );

  /// World x, indexed by place.
  final Float32List x;

  /// World y, indexed by place.
  final Float32List y;

  /// The centre of each district, for its label and for culling.
  final List<Offset> districtAt;

  /// How far a district reaches.
  final List<double> districtRadius;

  /// The centre of each region.
  final List<Offset> regionAt;

  /// How far a region reaches.
  final List<double> regionRadius;

  /// Everything, with room to breathe. What the camera fits to.
  final Rect bounds;

  /// The land, as isolines — **in world coordinates**, lowest ground first.
  ///
  /// This is the shape of the map and it is drawn the way a real map draws
  /// terrain: contour lines through a density field, not filled shapes. The
  /// first attempt filled a disc around every concept and unioned them, which
  /// is technically the same information and looks like cotton wool — the eye
  /// reads soft overlapping blobs as fog, not as a place.
  ///
  /// Held in world space and drawn under a canvas transform, so a pan and a
  /// pinch cost a matrix rather than a rebuild. They change only when the
  /// content does.
  final List<Path> contours;

  /// Where one place is.
  Offset at(int place) => Offset(x[place], y[place]);
}

/// The same world, lifted off the page.
///
/// **Not a model of anything biological.** The reference for this lens was
/// never a molecule — it was the *way* somebody explores one on screen: bring a
/// thing to the middle, open a panel about it, step from that panel into a
/// neighbour, and keep going. The drawing that suits that is a constellation:
/// points of light and the lines between them, with nothing else in the frame.
///
/// So the geometry is deliberately the plainest thing that could work. It is
/// the terrain map, with **height added for prerequisite depth**:
///
/// - `x` and `y` are the terrain's own coordinates, unchanged. The two lenses
///   are the same world and a reader who has learnt where something *is* does
///   not have to learn it twice.
/// - `z` is depth: a concept with nothing behind it lies on the floor of the
///   field, and each prerequisite step lifts one layer. Turn the field and the
///   whole syllabus's layering is visible at once — which is a fact about the
///   graph and is not legible from any other screen in the app.
class Starfield {
  const Starfield({
    required this.x,
    required this.y,
    required this.z,
    required this.halfWidth,
    required this.halfHeight,
    required this.halfDepth,
  });

  /// An empty field.
  static final Starfield empty = Starfield(
    x: Float32List(0),
    y: Float32List(0),
    z: Float32List(0),
    halfWidth: 1,
    halfHeight: 1,
    halfDepth: 1,
  );

  /// Model x — the terrain's x, centred.
  final Float32List x;

  /// Model y — the terrain's y, centred.
  final Float32List y;

  /// Model z — prerequisite depth, lifted.
  final Float32List z;

  /// Half the field's extent, so a camera can frame it exactly rather than
  /// from a single radius that is wrong on two axes out of three.
  final double halfWidth;

  /// Half its height.
  final double halfHeight;

  /// Half its depth.
  final double halfDepth;

  /// Where one place sits, as three numbers.
  (double, double, double) at(int place) => (x[place], y[place], z[place]);
}

/// Builds both layouts. Pure, and slow enough that a caller must cache it.
abstract final class Cartography {
  /// The 2D world.
  ///
  /// Three nested placements, each deterministic:
  ///
  /// 1. **Inside a district**, places go on a sunflower — `r ∝ √k`, `θ = k·φ`.
  ///    The places arrive already sorted by depth, so radius *is* depth, and
  ///    the golden angle keeps the ring spacing even without ever producing the
  ///    spokes a rational angle would.
  /// 2. **Districts inside their region**, and **regions on the plane**, are
  ///    packed by walking an Archimedean spiral out from the origin and taking
  ///    the first position that touches nothing already placed. Largest first,
  ///    which is what makes the packing tight rather than merely valid.
  /// 3. Everything is then translated so a region's districts sit around the
  ///    region's own centre.
  ///
  /// The result reads as an archipelago: dense continents of related work with
  /// open ground between them, and the open ground is real — it is content that
  /// does not exist rather than a gap a spring failed to close.
  static Chart chart(Territory t) {
    if (t.isEmpty) return Chart.empty;

    final int n = t.places.length;
    final Float32List x = Float32List(n);
    final Float32List y = Float32List(n);

    // 1. Districts: a sunflower each, in their own local frame.
    final List<double> districtRadius = <double>[
      for (final District d in t.districts) _reach(d.places.length),
    ];
    final List<List<Offset>> local = <List<Offset>>[
      for (int i = 0; i < t.districts.length; i++)
        _sunflower(t.districts[i].places.length, districtRadius[i]),
    ];

    // 2. Districts inside their region, largest first so the packing closes up.
    final List<Offset> districtAt = List<Offset>.filled(
      t.districts.length,
      Offset.zero,
    );
    final List<Offset> regionAt = List<Offset>.filled(
      t.regions.length,
      Offset.zero,
    );
    final List<double> regionRadius = List<double>.filled(t.regions.length, 0);

    for (int r = 0; r < t.regions.length; r++) {
      final List<int> order = t.regions[r].districts.toList()
        ..sort((int a, int b) {
          final int bySize = districtRadius[b].compareTo(districtRadius[a]);
          return bySize != 0
              ? bySize
              : t.districts[a].key.compareTo(t.districts[b].key);
        });
      final List<Offset> placed = <Offset>[];
      final List<double> radii = <double>[];
      for (final int d in order) {
        final Offset at = _pack(districtRadius[d], placed, radii, 1);
        districtAt[d] = at;
        placed.add(at);
        radii.add(districtRadius[d]);
      }
      // The region's own reach, measured rather than assumed: a region of one
      // district is exactly that district, and nothing is padded into
      // existence.
      double reach = 0;
      for (int i = 0; i < placed.length; i++) {
        reach = math.max(reach, placed[i].distance + radii[i]);
      }
      regionRadius[r] = reach;
    }

    // 3. Regions on the plane, same packing.
    final List<int> regionOrder =
        <int>[for (int r = 0; r < t.regions.length; r++) r]
          ..sort((int a, int b) {
            final int bySize = regionRadius[b].compareTo(regionRadius[a]);
            return bySize != 0
                ? bySize
                : t.regions[a].key.compareTo(t.regions[b].key);
          });
    final List<Offset> placedRegions = <Offset>[];
    final List<double> regionRadii = <double>[];
    for (final int r in regionOrder) {
      // **Regions pack into a portrait ellipse, not a circle.** A square world
      // fitted to a phone fills the width and leaves half the screen empty
      // above and below it — the map opened looking like a diagram on a page
      // rather than like a place. Squeezing the top-level spiral horizontally
      // makes the world roughly the shape of the window it is read in, so
      // "show me everything" and "fill the screen" stop being opposites.
      //
      // It is a constant, not the device's aspect: the world must be the same
      // world on every screen or the map stops being memorable.
      final Offset at = _pack(
        regionRadius[r],
        placedRegions,
        regionRadii,
        0.85,
      );
      regionAt[r] = at;
      placedRegions.add(at);
      regionRadii.add(regionRadius[r]);
    }

    // Fold the three frames into one world coordinate per place.
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = -double.infinity;
    double maxY = -double.infinity;

    for (int r = 0; r < t.regions.length; r++) {
      final Offset origin = regionAt[r];
      for (final int d in t.regions[r].districts) {
        districtAt[d] = districtAt[d] + origin;
        final List<int> ps = t.districts[d].places;
        for (int k = 0; k < ps.length; k++) {
          final Offset at = districtAt[d] + local[d][k];
          x[ps[k]] = at.dx;
          y[ps[k]] = at.dy;
          if (at.dx < minX) minX = at.dx;
          if (at.dy < minY) minY = at.dy;
          if (at.dx > maxX) maxX = at.dx;
          if (at.dy > maxY) maxY = at.dy;
        }
      }
    }

    // The margin is a place's own contour, not a round number: the ground a
    // place occupies extends past its dot, and a bounds that stopped at the dot
    // would let the camera clip the coastline it draws.
    const double margin = _spacing * 2.4;
    final Rect bounds = Rect.fromLTRB(
      minX - margin,
      minY - margin,
      maxX + margin,
      maxY + margin,
    );
    return Chart(
      x: x,
      y: y,
      districtAt: districtAt,
      districtRadius: districtRadius,
      regionAt: regionAt,
      regionRadius: regionRadius,
      bounds: bounds,
      contours: _contours(x, y, bounds),
    );
  }

  /// The height of the land at every point, as isolines.
  ///
  /// ## Why a field and not a shape
  ///
  /// A concept is a point and a map needs an area. The honest way to get one is
  /// to say how *much* is here: every place contributes a bump, the bumps add
  /// up, and the result is a height. Where a lot of related work sits close
  /// together the ground is high; a lone concept is a hillock; the space
  /// between domains is sea. That is a real quantity — the density of the
  /// syllabus — rather than a decoration, and it is the same quantity a
  /// population map draws.
  ///
  /// ## Why lines and not fills
  ///
  /// Contour lines are what makes a topographic map legible: they are crisp at
  /// every scale, they never turn the page to mush, and their *spacing* carries
  /// the gradient — lines close together is a steep edge, far apart is a plain.
  /// Filled blobs carry none of that and read as fog.
  ///
  /// ## Cost
  ///
  /// Marching squares over a grid whose cell is a fraction of the place
  /// spacing, computed **once** with the layout. Each place splats into a small
  /// window rather than the whole grid, so this is a few tens of thousands of
  /// additions rather than places × cells.
  static List<Path> _contours(Float32List x, Float32List y, Rect bounds) {
    if (x.isEmpty) return const <Path>[];

    // Fine enough that a contour reads as a curve rather than as stairs, coarse
    // enough that the whole field is a few thousand cells.
    const double cell = _spacing * 0.5;
    // How far one place's influence reaches. Two neighbours in a district must
    // merge into one hill, or every concept is its own island.
    const double sigma = _spacing * 1.15;
    const double cut = sigma * 2.6;

    final int cols = (bounds.width / cell).ceil() + 1;
    final int rows = (bounds.height / cell).ceil() + 1;
    if (cols < 2 || rows < 2 || cols * rows > 400000) return const <Path>[];

    final Float32List field = Float32List(cols * rows);
    final double twoSigmaSq = 2 * sigma * sigma;
    final int reach = (cut / cell).ceil();

    for (int i = 0; i < x.length; i++) {
      final double px = x[i];
      final double py = y[i];
      final int cx = ((px - bounds.left) / cell).round();
      final int cy = ((py - bounds.top) / cell).round();
      for (int gy = cy - reach; gy <= cy + reach; gy++) {
        if (gy < 0 || gy >= rows) continue;
        final double wy = bounds.top + gy * cell - py;
        for (int gx = cx - reach; gx <= cx + reach; gx++) {
          if (gx < 0 || gx >= cols) continue;
          final double wx = bounds.left + gx * cell - px;
          final double d2 = wx * wx + wy * wy;
          if (d2 > cut * cut) continue;
          field[gy * cols + gx] += math.exp(-d2 / twoSigmaSq);
        }
      }
    }

    // Five lines. Fewer reads as a bald outline; more turns a dense district
    // into a moiré. The levels are geometric rather than even, because the
    // field itself is: a district's middle is many multiples of its edge.
    const List<double> levels = <double>[0.20, 0.45, 0.95, 1.9, 3.4];
    return <Path>[
      for (final double level in levels)
        _isoline(field, cols, rows, cell, bounds.topLeft, level),
    ];
  }

  /// Marching squares: every segment where the field crosses [level].
  ///
  /// The segments are not chained into loops, because nothing fills them —
  /// stroking a path of loose segments draws exactly the same picture as
  /// stroking the closed curves, and chaining is where this algorithm gets
  /// long, slow and wrong on the ambiguous cases.
  static Path _isoline(
    Float32List field,
    int cols,
    int rows,
    double cell,
    Offset origin,
    double level,
  ) {
    final Path path = Path();

    // Where along an edge the crossing sits, so a contour is a smooth curve
    // rather than a staircase on the grid.
    Offset lerp(
      double ax,
      double ay,
      double av,
      double bx,
      double by,
      double bv,
    ) {
      final double t = (level - av) / (bv - av);
      final double k = t.isFinite ? t.clamp(0.0, 1.0) : 0.5;
      return Offset(ax + (bx - ax) * k, ay + (by - ay) * k);
    }

    for (int gy = 0; gy < rows - 1; gy++) {
      for (int gx = 0; gx < cols - 1; gx++) {
        final double v00 = field[gy * cols + gx];
        final double v10 = field[gy * cols + gx + 1];
        final double v11 = field[(gy + 1) * cols + gx + 1];
        final double v01 = field[(gy + 1) * cols + gx];

        int mask = 0;
        if (v00 > level) mask |= 1;
        if (v10 > level) mask |= 2;
        if (v11 > level) mask |= 4;
        if (v01 > level) mask |= 8;
        if (mask == 0 || mask == 15) continue;

        final double x0 = origin.dx + gx * cell;
        final double y0 = origin.dy + gy * cell;
        final double x1 = x0 + cell;
        final double y1 = y0 + cell;

        final Offset top = lerp(x0, y0, v00, x1, y0, v10);
        final Offset right = lerp(x1, y0, v10, x1, y1, v11);
        final Offset bottom = lerp(x0, y1, v01, x1, y1, v11);
        final Offset left = lerp(x0, y0, v00, x0, y1, v01);

        void seg(Offset a, Offset b) {
          path
            ..moveTo(a.dx, a.dy)
            ..lineTo(b.dx, b.dy);
        }

        switch (mask) {
          case 1:
          case 14:
            seg(left, top);
          case 2:
          case 13:
            seg(top, right);
          case 3:
          case 12:
            seg(left, right);
          case 4:
          case 11:
            seg(right, bottom);
          case 6:
          case 9:
            seg(top, bottom);
          case 7:
          case 8:
            seg(left, bottom);
          // The two saddles. Both segments are drawn rather than resolved by
          // sampling the centre: at this cell size the difference is a pixel,
          // and picking wrong leaves a visible gap in a contour line.
          case 5:
            seg(left, top);
            seg(right, bottom);
          case 10:
            seg(top, right);
            seg(left, bottom);
        }
      }
    }
    return path;
  }

  /// The 3D field: the terrain, with prerequisite depth for height.
  ///
  /// Takes the [Chart] rather than rebuilding a layout, because the two lenses
  /// must be the same world — a second placement pass would be a second world
  /// that happened to look similar, and the reader would have to learn both.
  ///
  /// **The lift is scaled to the terrain, not chosen.** A field whose height is
  /// unrelated to its footprint reads as a flat sheet from one angle and a
  /// column from another; tying it to the world's own size keeps the volume
  /// roughly cubic however much content there is.
  static Starfield stars(Territory t, Chart chart) {
    if (t.isEmpty || chart.x.isEmpty) return Starfield.empty;

    final int n = t.places.length;
    final Float32List x = Float32List(n);
    final Float32List y = Float32List(n);
    final Float32List z = Float32List(n);

    final Offset centre = chart.bounds.center;
    final int layers = math.max(1, t.maxDepth);
    final double lift =
        math.min(chart.bounds.width, chart.bounds.height) * 0.42 / layers;

    double halfZ = 1;
    for (int i = 0; i < n; i++) {
      x[i] = chart.x[i] - centre.dx;
      y[i] = chart.y[i] - centre.dy;
      // **A little thickness on every layer, from the id's own hash.** Depth is
      // an integer, so without this the two hundred concepts that stand on
      // nothing land on one perfectly flat plane and the field reads as a stack
      // of sheets. The jitter is a fraction of one step, so nothing ever
      // crosses into a neighbouring layer, and it is a pure function of the id
      // — the same star is in the same place for ever, which is the one thing
      // this whole layout exists to guarantee.
      final double wobble = (hashToUnit(t.places[i].id, 29) - 0.5) * lift * 0.5;
      z[i] = (t.places[i].depth - layers / 2) * lift + wobble;
      halfZ = math.max(halfZ, z[i].abs());
    }

    return Starfield(
      x: x,
      y: y,
      z: z,
      halfWidth: math.max(1, chart.bounds.width / 2),
      halfHeight: math.max(1, chart.bounds.height / 2),
      halfDepth: halfZ,
    );
  }

  /// How far a district of [count] places reaches.
  ///
  /// Area per place is constant, so a district of twenty is not five times the
  /// radius of a district of four — it is `√5`. Anything else makes a large
  /// domain swallow the map.
  static double _reach(int count) =>
      count <= 1 ? _spacing * 0.9 : _spacing * math.sqrt(count.toDouble());

  /// [count] points on a sunflower of the given reach.
  static List<Offset> _sunflower(int count, double reach) {
    if (count == 1) return const <Offset>[Offset.zero];
    return <Offset>[
      for (int k = 0; k < count; k++)
        Offset.fromDirection(
          k * _golden,
          // `√((k+½)/n)` rather than `k/n`: equal area per ring, which is what
          // keeps the spacing even instead of crowding the rim.
          reach * math.sqrt((k + 0.5) / count),
        ),
    ];
  }

  /// The first spot on an outward spiral where a circle of [radius] touches
  /// nothing.
  ///
  /// Deterministic, and it terminates: the step is a fraction of the smallest
  /// thing being placed, so the spiral cannot walk past a gap it would have fit
  /// in, and the loop is bounded rather than trusting that it always finds one.
  static Offset _pack(
    double radius,
    List<Offset> placed,
    List<double> radii,
    double squeeze,
  ) {
    if (placed.isEmpty) return Offset.zero;
    const double turn = 0.32;
    const double growth = 2.3;
    for (int step = 1; step < 4000; step++) {
      final double t = step * turn;
      final Offset at = Offset(
        math.cos(t) * growth * t * squeeze,
        math.sin(t) * growth * t,
      );
      bool clear = true;
      for (int i = 0; i < placed.length; i++) {
        final double need = radius + radii[i] + _pad;
        if ((at - placed[i]).distanceSquared < need * need) {
          clear = false;
          break;
        }
      }
      if (clear) return at;
    }
    // Unreachable with a growing spiral and finite circles, but a map that
    // silently drops a district would be worse than one that stacks two.
    return Offset.fromDirection(placed.length * _golden, growth * 4000 * turn);
  }
}
