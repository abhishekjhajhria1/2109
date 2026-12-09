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

/// How long a road may run before it is left off the map at rest (ADR-0091,
/// ADR-0207: drawn faint until then), and drawn only when a tap traces it.
///
/// Nine spacings: past the neighbouring district and into the one beyond. A
/// road that long crosses ground that is not its own, and at full weight it
/// would be the loudest line on the map for no better reason than distance.
const double farRoad = _spacing * 9;

/// Clear ground between two districts, and between two regions.
const double _pad = 13;

/// The least a ring of a district's tree steps out from the one inside it.
const double _ring = _spacing * 0.3;

/// The least any two places in a district are apart, centre to centre.
///
/// A quarter more than [_spacing]. Chosen by measuring the shipped syllabus
/// (ADR-0091): at exactly the spacing the trees stay truest and dots nearly
/// touch at the whole-world zoom; at half again, places slide far enough off
/// their foundations' slices to give back a third of the crossings the tree
/// removed. This is the middle, and the old sunflower's own gap is close by.
const double _touch = _spacing * 1.25;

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
  /// Three nested placements, each deterministic (ADR-0091):
  ///
  /// 1. **Inside a district, a radial tree.** Each place hangs from the
  ///    deepest thing it stands on in the same district; a foundation owns a
  ///    slice of the circle in proportion to what stands on it, and what
  ///    stands on it sits one ring further out *inside that slice*. So a
  ///    prerequisite link is a short spoke outward rather than a chord across
  ///    the district, and distance from the middle is still depth. A district
  ///    with no link inside it has no tree to draw and keeps the sunflower.
  /// 2. **Districts beside the districts they share links with**, and regions
  ///    beside the regions they share links with. The most-connected goes
  ///    first; each next one is the one most connected to what is already down,
  ///    placed at the free spot nearest the pull of its neighbours. Size only
  ///    breaks ties. Until 26 Sep 2026 this was size alone, which put algebra
  ///    wherever it fitted and drew its links to arithmetic across the map.
  /// 3. **Each district is turned** so the places with links outside it face
  ///    the districts those links go to - a rotation about its own centre, so
  ///    nothing it was packed against moves.
  ///
  /// The result still reads as an archipelago, and it is still the same world
  /// every time: every step is a sort with a total order or a closed-form
  /// placement, and nothing holds a velocity or a clock.
  static Chart chart(Territory t) {
    if (t.isEmpty) return Chart.empty;

    final int n = t.places.length;
    final Float32List x = Float32List(n);
    final Float32List y = Float32List(n);

    // Which district each place is in, and every link counted once per pair of
    // districts - the pull that decides who sits beside whom.
    final List<int> districtOf = <int>[
      for (final Place p in t.places) p.district,
    ];

    // 1. Districts: a radial tree each (or a sunflower), in their own frame.
    final List<List<Offset>> local = <List<Offset>>[
      for (int d = 0; d < t.districts.length; d++) _district(t, d),
    ];
    final List<double> districtRadius = <double>[
      for (int d = 0; d < t.districts.length; d++)
        _extent(local[d], t.districts[d].places.length),
    ];

    final Map<int, Map<int, int>> districtPull = <int, Map<int, int>>{};
    for (final Link l in t.links) {
      final int a = districtOf[l.from];
      final int b = districtOf[l.to];
      if (a == b) continue;
      (districtPull[a] ??= <int, int>{})[b] = (districtPull[a]?[b] ?? 0) + 1;
      (districtPull[b] ??= <int, int>{})[a] = (districtPull[b]?[a] ?? 0) + 1;
    }

    // 2. Districts inside their region, most-connected first.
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
      final List<int> members = t.regions[r].districts;
      _place(
        members: members,
        radius: districtRadius,
        pull: districtPull,
        key: (int d) => t.districts[d].key,
        at: districtAt,
        squeeze: 1,
      );
      // The region's own reach, measured rather than assumed: a region of one
      // district is exactly that district, and nothing is padded into
      // existence.
      double reach = 0;
      for (final int d in members) {
        reach = math.max(reach, districtAt[d].distance + districtRadius[d]);
      }
      regionRadius[r] = reach;
    }

    // 3. Regions on the plane, the same way, pulled by the links between them.
    final Map<int, Map<int, int>> regionPull = <int, Map<int, int>>{};
    for (final Link l in t.links) {
      final int a = t.districts[districtOf[l.from]].region;
      final int b = t.districts[districtOf[l.to]].region;
      if (a == b) continue;
      (regionPull[a] ??= <int, int>{})[b] = (regionPull[a]?[b] ?? 0) + 1;
      (regionPull[b] ??= <int, int>{})[a] = (regionPull[b]?[a] ?? 0) + 1;
    }
    // **Regions pack into a portrait ellipse, not a circle.** A square world
    // fitted to a phone fills the width and leaves half the screen empty above
    // and below it. Squeezing the spiral horizontally makes the world roughly
    // the shape of the window it is read in. A constant, not the device's
    // aspect: the world must be the same world on every screen.
    _place(
      members: <int>[for (int r = 0; r < t.regions.length; r++) r],
      radius: regionRadius,
      pull: regionPull,
      key: (int r) => t.regions[r].key,
      at: regionAt,
      squeeze: 0.85,
    );

    for (int r = 0; r < t.regions.length; r++) {
      for (final int d in t.regions[r].districts) {
        districtAt[d] = districtAt[d] + regionAt[r];
      }
    }

    // 4. Each district turned to face the districts its outside links reach.
    for (int d = 0; d < t.districts.length; d++) {
      local[d] = _facing(t, d, local[d], districtAt);
    }

    // Fold the three frames into one world coordinate per place.
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = -double.infinity;
    double maxY = -double.infinity;

    for (int r = 0; r < t.regions.length; r++) {
      for (final int d in t.regions[r].districts) {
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

  /// One district's places in its own frame, in the order [District.places]
  /// lists them.
  ///
  /// ## The tree
  ///
  /// A district's `requires` links make a graph, not a tree: a concept can
  /// stand on two things. Each place hangs from **the deepest thing it stands
  /// on inside this district** (the lowest id on a tie), which is the step a
  /// reader takes last before reaching it - and depth strictly increases along
  /// every prerequisite, so the result is a forest and cannot loop.
  ///
  /// Every node gets a slice of the circle in proportion to the leaves under
  /// it, and sits at the middle of its slice on the ring for its level. That
  /// is the standard radial layout (Eades, 1992), chosen for the one property
  /// this map needs: **a child is always inside its parent's slice**, so the
  /// link between them is a spoke and never crosses a sibling's.
  ///
  /// ## The rings
  ///
  /// Each ring is at least [_spacing] beyond the last, and far enough out that
  /// the two closest neighbours on it are [_spacing] apart as a chord. Places
  /// on different rings are separated by the rings; places on one ring by the
  /// chord. So nothing overlaps, by construction rather than by relaxation.
  ///
  /// A single foundation sits in the middle. Several stand on the first ring,
  /// because a district with three places to start from has no one middle.
  static List<Offset> _district(Territory t, int d) {
    final List<int> members = t.districts[d].places;
    final int m = members.length;
    if (m == 1) return const <Offset>[Offset.zero];

    // Local index of each member, by place index.
    final Map<int, int> slot = <int, int>{
      for (int k = 0; k < m; k++) members[k]: k,
    };

    // The parent of each member: its deepest in-district prerequisite.
    final List<int> parent = List<int>.filled(m, -1);
    bool linked = false;
    for (final Link l in t.links) {
      if (l.kind != LinkKind.requires) continue;
      final int? child = slot[l.to];
      final int? under = slot[l.from];
      if (child == null || under == null) continue;
      linked = true;
      final int held = parent[child];
      if (held == -1) {
        parent[child] = under;
        continue;
      }
      final Place candidate = t.places[members[under]];
      final Place current = t.places[members[held]];
      final bool deeper =
          candidate.depth > current.depth ||
          (candidate.depth == current.depth &&
              candidate.id.compareTo(current.id) < 0);
      if (deeper) parent[child] = under;
    }

    // Nothing inside this district stands on anything else inside it: there
    // is no tree to draw, and a ring of unrelated places would claim a shape
    // the content does not have. The sunflower, as before, in id order.
    if (!linked) return _sunflower(m, _reach(m));

    final List<List<int>> children = List<List<int>>.generate(
      m,
      (_) => <int>[],
    );
    final List<int> roots = <int>[];
    for (int k = 0; k < m; k++) {
      if (parent[k] == -1) {
        roots.add(k);
      } else {
        children[parent[k]].add(k);
      }
    }
    int byId(int a, int b) =>
        t.places[members[a]].id.compareTo(t.places[members[b]].id);
    roots.sort(byId);
    for (final List<int> c in children) {
      c.sort(byId);
    }

    // Each node's level, by a walk from the roots in order - iterative, so a
    // long chain is a loop rather than a deep recursion.
    //
    // **A root starts as far out as it already stands deep.** A root has
    // nothing behind it *in this district*, but it may stand on a chain in
    // another one: the Bhakti movement rests on the six schools of philosophy,
    // which live with culture. Drawn in the middle it would claim to be where
    // medieval India starts, four steps deep. So a root's level is its depth
    // above the district's shallowest place - zero for every root in a
    // district whose foundations are its own, which is nearly all of them,
    // and those draw exactly as before. Found by `depth grows outward from the
    // middle of a district` when the UPSC bundles arrived, 28 Sep 2026.
    int shallowest = t.places[members.first].depth;
    for (final int p in members) {
      shallowest = math.min(shallowest, t.places[p].depth);
    }
    final List<int> level = List<int>.filled(m, 0);
    for (final int r in roots) {
      level[r] = t.places[members[r]].depth - shallowest;
    }
    final List<int> order = <int>[];
    final List<int> stack = <int>[...roots.reversed];
    while (stack.isNotEmpty) {
      final int k = stack.removeLast();
      order.add(k);
      for (final int c in children[k].reversed) {
        level[c] = level[k] + 1;
        stack.add(c);
      }
    }
    // Leaves under each node, children before parents.
    final List<int> leaves = List<int>.filled(m, 0);
    for (final int k in order.reversed) {
      int sum = 0;
      for (final int c in children[k]) {
        sum += leaves[c];
      }
      leaves[k] = children[k].isEmpty ? 1 : sum;
    }

    // Slices: the roots share the whole turn, each child its parent's slice.
    final List<double> angle = List<double>.filled(m, 0);
    final List<double> from = List<double>.filled(m, 0);
    final List<double> span = List<double>.filled(m, 0);
    int total = 0;
    for (final int r in roots) {
      total += leaves[r];
    }
    double cursor = -math.pi / 2;
    for (final int r in roots) {
      from[r] = cursor;
      span[r] = 2 * math.pi * leaves[r] / total;
      cursor += span[r];
    }
    for (final int k in order) {
      angle[k] = from[k] + span[k] / 2;
      double inner = from[k];
      for (final int c in children[k]) {
        from[c] = inner;
        span[c] = span[k] * leaves[c] / leaves[k];
        inner += span[c];
      }
    }

    // Rings: **equal area per place**, the sunflower's own density, so a
    // district drawn as a tree is no larger than it was drawn as a sunflower -
    // ring L sits where the places before it and half of its own would fill a
    // disc. Then two floors: a ring is always a clear step beyond the last,
    // and wide enough that its two closest neighbours do not touch.
    int deepest = 0;
    for (final int lv in level) {
      if (lv > deepest) deepest = lv;
    }
    final List<int> perLevel = List<int>.filled(deepest + 1, 0);
    for (final int lv in level) {
      perLevel[lv]++;
    }
    final List<double> ring = List<double>.filled(deepest + 1, 0);
    int before = 0;
    for (int lv = 0; lv <= deepest; lv++) {
      if (lv == 0 && roots.length == 1) {
        before += perLevel[lv];
        continue;
      }
      final List<double> here = <double>[
        for (int k = 0; k < m; k++)
          if (level[k] == lv) _turn(angle[k]),
      ]..sort();
      double need = _spacing * math.sqrt(before + perLevel[lv] / 2);
      need = math.max(need, lv == 0 ? _spacing * 0.8 : ring[lv - 1] + _ring);
      if (here.length > 1) {
        double closest = 2 * math.pi;
        for (int i = 0; i < here.length; i++) {
          final double next = i + 1 < here.length
              ? here[i + 1]
              : here[0] + 2 * math.pi;
          closest = math.min(closest, next - here[i]);
        }
        // A chord of at least [_touch]: 2r * sin(gap / 2) >= touch.
        final double half = math.sin(math.min(closest, math.pi) / 2);
        if (half > 0) need = math.max(need, _touch / (2 * half));
      }
      ring[lv] = need;
      before += perLevel[lv];
    }

    // **A chain curls instead of running straight out.** An only child sits
    // at its parent's angle, so a chain of eight is a spoke eight rings long
    // and the district is twice the size it needs to be. Where a place would
    // sit closer to its parent than [_touch], it turns along its ring - the
    // same way every time, so a chain becomes an arm of a spiral, which is the
    // shape a sunflower gave it for free - by exactly the angle that makes the
    // gap [_touch].
    for (final int k in order) {
      final int up = parent[k];
      if (up == -1) continue;
      final double r1 = ring[level[up]];
      final double r2 = ring[level[k]];
      if (r1 == 0 || r2 == 0) continue;
      final double straight = (r2 - r1).abs();
      if (straight >= _touch) continue;
      final double cosine =
          (r1 * r1 + r2 * r2 - _touch * _touch) / (2 * r1 * r2);
      final double swing = math.acos(cosine.clamp(-1.0, 1.0));
      final double delta = angle[k] - angle[up];
      if (delta.abs() < swing) angle[k] = angle[up] + swing;
    }

    // **Nothing too close, by construction.** Every place, in the order the
    // tree was walked, checks the places already down; one nearer than
    // [_touch] to any of them slides along its own ring - a little either way,
    // alternating, nearest first - to the first clear ground. A ring with no
    // clear ground left is stepped out by [_ring] and tried again. The order
    // and the steps are fixed, so this is still a construction.
    final List<Offset> out = List<Offset>.filled(m, Offset.zero);
    final List<double> radiusOf = <double>[
      for (int k = 0; k < m; k++) ring[level[k]],
    ];
    final List<int> down = <int>[];
    bool clearAt(Offset at) {
      for (final int o in down) {
        if ((out[o] - at).distanceSquared < _touch * _touch) return false;
      }
      return true;
    }

    for (final int k in order) {
      Offset? found;
      for (int tries = 0; found == null && tries < 6; tries++) {
        final double r = radiusOf[k] + tries * _ring;
        if (r == 0) {
          final Offset middle = Offset.zero;
          if (clearAt(middle)) found = middle;
          continue;
        }
        for (int step = 0; step <= 60 && found == null; step++) {
          final double shift = (step + 1) ~/ 2 * 0.05 * (step.isOdd ? 1 : -1);
          final Offset at = Offset.fromDirection(angle[k] + shift, r);
          if (clearAt(at)) found = at;
        }
      }
      out[k] = found ?? Offset.fromDirection(angle[k], radiusOf[k] + 6 * _ring);
      down.add(k);
    }
    return out;
  }

  /// An angle folded into one turn, so a ring's neighbours can be sorted.
  static double _turn(double a) {
    const double full = 2 * math.pi;
    final double folded = a % full;
    return folded < 0 ? folded + full : folded;
  }

  /// How far a district reaches: its outermost place, and the ground that
  /// place itself occupies.
  static double _extent(List<Offset> local, int count) {
    if (count <= 1) return _spacing * 0.9;
    double far = 0;
    for (final Offset o in local) {
      far = math.max(far, o.distance);
    }
    return far + _spacing * 0.35;
  }

  /// Puts [members] down one at a time, each beside what it is pulled to.
  ///
  /// The first is the one with the most links to the others; every next one is
  /// the one with the most links to what is already down, at the free spot
  /// nearest the weighted middle of those neighbours. One with no links to
  /// anything placed goes where the spiral from the origin first finds room,
  /// which is exactly the packing this replaced. Ties break by size, then by
  /// key, so every step has one answer.
  static void _place({
    required List<int> members,
    required List<double> radius,
    required Map<int, Map<int, int>> pull,
    required String Function(int) key,
    required List<Offset> at,
    required double squeeze,
  }) {
    int weightTo(int a, Iterable<int> others) {
      final Map<int, int>? row = pull[a];
      if (row == null) return 0;
      int sum = 0;
      for (final int b in others) {
        sum += row[b] ?? 0;
      }
      return sum;
    }

    // More pull wins, then the larger, then the lower key.
    bool beats(int a, int wa, int b, int wb) {
      if (wa != wb) return wa > wb;
      if (radius[a] != radius[b]) return radius[a] > radius[b];
      return key(a).compareTo(key(b)) < 0;
    }

    final List<int> down = <int>[];
    final List<Offset> placed = <Offset>[];
    final List<double> radii = <double>[];
    final List<int> left = members.toList();

    while (left.isNotEmpty) {
      int pick = left.first;
      int pickWeight = -1;
      for (final int c in left) {
        final int w = down.isEmpty
            ? weightTo(c, members.where((int o) => o != c))
            : weightTo(c, down);
        if (pickWeight < 0 || beats(c, w, pick, pickWeight)) {
          pick = c;
          pickWeight = w;
        }
      }
      left.remove(pick);

      final Offset spot = _spot(
        radius[pick],
        placed,
        radii,
        squeeze,
        neighbours: <(Offset, int)>[
          if (pickWeight > 0)
            for (final int o in down)
              if ((pull[pick]?[o] ?? 0) > 0) (at[o], pull[pick]![o]!),
        ],
      );
      at[pick] = spot;
      down.add(pick);
      placed.add(spot);
      radii.add(radius[pick]);
    }

    // Centred on its own middle, so the circle a caller draws around the
    // group is the group's and not the first member's.
    if (members.isEmpty) return;
    double left0 = double.infinity;
    double top0 = double.infinity;
    double right0 = -double.infinity;
    double bottom0 = -double.infinity;
    for (final int c in members) {
      left0 = math.min(left0, at[c].dx - radius[c]);
      top0 = math.min(top0, at[c].dy - radius[c]);
      right0 = math.max(right0, at[c].dx + radius[c]);
      bottom0 = math.max(bottom0, at[c].dy + radius[c]);
    }
    final Offset middle = Offset((left0 + right0) / 2, (top0 + bottom0) / 2);
    for (final int c in members) {
      at[c] = at[c] - middle;
    }
  }

  /// How many free spots the spiral offers before one is chosen.
  ///
  /// Enough to go most of the way round what is already down, so a district
  /// can land on the side its neighbours are on; few enough that it is still
  /// the edge of the pack and never a spot out in the sea.
  static const int _offers = 48;

  /// Where a circle of [radius] goes, given what is already down and who is
  /// pulling on it.
  ///
  /// **Compact first, then close.** The spiral from the origin is what keeps
  /// the pack tight - the free spots it finds are the edge of what is already
  /// placed - so candidates come only from there. Among the first [_offers]
  /// of them, the one chosen is nearest its neighbours by link weight, with a
  /// little weight on staying near the middle so a chain of districts curls
  /// up rather than running off in a line. With no neighbours it is simply
  /// the first free spot, which is the packing ADR-0036 described.
  static Offset _spot(
    double radius,
    List<Offset> placed,
    List<double> radii,
    double squeeze, {
    required List<(Offset, int)> neighbours,
  }) {
    if (placed.isEmpty) return Offset.zero;
    bool clear(Offset at) {
      for (int i = 0; i < placed.length; i++) {
        final double need = radius + radii[i] + _pad;
        if ((at - placed[i]).distanceSquared < need * need) return false;
      }
      return true;
    }

    int pulled = 0;
    for (final (Offset _, int w) in neighbours) {
      pulled += w;
    }

    const double turn = 0.32;
    const double growth = 2.3;
    Offset? best;
    double bestScore = double.infinity;
    int offered = 0;
    for (int step = 1; step < 8000 && offered < _offers; step++) {
      final double t = step * turn;
      final Offset at = Offset(
        math.cos(t) * growth * t * squeeze,
        math.sin(t) * growth * t,
      );
      if (!clear(at)) continue;
      if (pulled == 0) return at;
      offered++;
      double score = at.distance * 0.35 * pulled;
      for (final (Offset o, int w) in neighbours) {
        score += (at - o).distance * w;
      }
      if (score < bestScore) {
        best = at;
        bestScore = score;
      }
    }
    // Unreachable with a growing spiral and finite circles, but a map that
    // silently drops a district would be worse than one that stacks two.
    return best ??
        Offset.fromDirection(placed.length * _golden, growth * 8000 * turn);
  }

  /// A district's places turned about its centre, so the ones with links
  /// outside it face the districts those links reach.
  ///
  /// The angle is the one that brings the summed direction of those places
  /// round onto the summed direction of the districts at the other end. A
  /// district with no outside links, or whose places are balanced all round,
  /// is left as it is: a rotation with nothing to point at would be arbitrary.
  static List<Offset> _facing(
    Territory t,
    int d,
    List<Offset> local,
    List<Offset> districtAt,
  ) {
    final List<int> members = t.districts[d].places;
    final Map<int, int> slot = <int, int>{
      for (int k = 0; k < members.length; k++) members[k]: k,
    };
    double ax = 0;
    double ay = 0;
    double bx = 0;
    double by = 0;
    for (final Link l in t.links) {
      final int? a = slot[l.from];
      final int? b = slot[l.to];
      if ((a == null) == (b == null)) continue;
      final int mine = a ?? b!;
      final int other = a == null ? l.from : l.to;
      final int there = t.places[other].district;
      final Offset p = local[mine];
      if (p.distance > 0) {
        ax += p.dx / p.distance;
        ay += p.dy / p.distance;
      }
      final Offset toward = districtAt[there] - districtAt[d];
      if (toward.distance > 0) {
        bx += toward.dx / toward.distance;
        by += toward.dy / toward.distance;
      }
    }
    if (math.sqrt(ax * ax + ay * ay) < 0.5 ||
        math.sqrt(bx * bx + by * by) < 0.5) {
      return local;
    }
    final double turn = math.atan2(by, bx) - math.atan2(ay, ax);
    final double c = math.cos(turn);
    final double s = math.sin(turn);
    return <Offset>[
      for (final Offset o in local)
        Offset(o.dx * c - o.dy * s, o.dx * s + o.dy * c),
    ];
  }
}
