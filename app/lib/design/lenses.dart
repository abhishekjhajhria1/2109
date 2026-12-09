/// How the atlas is drawn: two lenses over one world.
///
/// ## Two tones, and one hue
///
/// Both lenses obey the palette's only rule — **colour means a learning
/// temperature and nothing else** — and they obey it the hard way, which is
/// what makes them read as maps rather than as dashboards. The ground is drawn
/// in exactly **two tones**: the void the reader has no content for, and the
/// land they do. Districts are a second, brighter shade of the same land. That
/// is the whole background. Every hue anywhere on the screen is a concept's
/// temperature, so a person can look at the map from arm's length and see only
/// what they know, unlit by anything decorative.
///
/// This also means the map survives the greyscale test in `taste`: with the
/// colour removed the shapes, the sizes and the two tones still carry the
/// structure, and the temperature words are one tap away on the focus card.
///
/// ## Terrain, and why depth is a radius
///
/// A district is a sunflower whose centre is its foundations. So a lit rim over
/// a dark centre is a person who was taught the hard thing and never the easy
/// one — the single sentence this whole product exists to be able to say, drawn
/// rather than written. Nothing else in the app shows it at a glance.
///
/// ## Helix, and why it is not a gimmick
///
/// The third dimension buys one thing a plane cannot give: every domain visible
/// at once, at the same height, with its density legible. All six strands are
/// the same length whatever they hold, so how tightly a strand coils *is* how
/// much is in that domain, and how far up the lit part reaches is how far
/// through it the reader has come. Turning it is how you read the far side —
/// which is a thing to learn, not a thing to admire, and that is the test in
/// `taste` an interaction has to pass.
///
/// ## Performance
///
/// Everything expensive is done once and handed in: positions live in
/// `Float32List`s, `Paint`s are fields, label layouts are cached by the screen
/// and reused across frames. What happens per frame is a projection and a draw
/// call, and the pan is culled to the viewport so an off-screen district costs
/// a comparison rather than a path.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show ValueListenable, visibleForTesting;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/territory.dart';
import 'cartography.dart';
import 'kit.dart';
import 'metrics.dart';
import 'skin.dart';
import 'tokens.dart';

/// Where the reader is standing.
///
/// One object for both lenses, held in a `ValueNotifier` the painters listen
/// to — so a pan, a pinch and a spin repaint the canvas **without rebuilding a
/// single widget**. A `setState` per frame would rebuild the title, the toolbar
/// and the focus card sixty times a second to move a picture that owns none of
/// them.
@immutable
class MapCamera {
  const MapCamera({
    this.origin = Offset.zero,
    this.zoom = 1,
    this.yaw = 0,
    this.pitch = 0,
    this.focus = (0.0, 0.0, 0.0),
  });

  /// Terrain: the world point under the centre of the viewport.
  final Offset origin;

  /// Terrain: screen points per world point. Constellation: plain scale.
  final double zoom;

  /// Constellation: rotation about the vertical.
  final double yaw;

  /// Constellation: rotation about the horizontal.
  final double pitch;

  /// Constellation: the model point held at the centre of the frame.
  ///
  /// **This is what makes exploring possible.** Rotation alone can only look
  /// *at* a field from outside it; moving the point everything turns around is
  /// what lets a reader step from one star to the next and have the field
  /// rearrange itself around wherever they have got to. Animating it is the
  /// flight between two concepts.
  final (double, double, double) focus;

  /// A camera with one thing moved.
  MapCamera copyWith({
    Offset? origin,
    double? zoom,
    double? yaw,
    double? pitch,
    (double, double, double)? focus,
  }) => MapCamera(
    origin: origin ?? this.origin,
    zoom: zoom ?? this.zoom,
    yaw: yaw ?? this.yaw,
    pitch: pitch ?? this.pitch,
    focus: focus ?? this.focus,
  );
}

/// One lit place's mark, **its shape carrying its temperature** as well as
/// its colour (I-35), so the map can be read in light mode, by a reader who
/// cannot tell the hues apart, and in grey: seen is a dot in a ring, encoded a
/// solid dot, cooling a solid dot struck through, mastered a solid dot in a
/// ring of its own. Unlit, drawn by the caller, is the hollow ring alone.
void paintMark(
  Canvas canvas,
  Offset at,
  double r,
  Temperature temperature,
  Color colour,
  Color ground,
  Paint fill,
  Paint stroke,
) {
  final double width = stroke.strokeWidth;
  switch (temperature) {
    case Temperature.seen:
      stroke
        ..color = colour
        ..strokeWidth = math.max(1.1, r * 0.22);
      canvas.drawCircle(at, r * 0.9, stroke);
      fill.color = colour;
      canvas.drawCircle(at, r * 0.42, fill);
    case Temperature.cooling:
      fill.color = colour;
      canvas.drawCircle(at, r, fill);
      stroke
        ..color = ground
        ..strokeWidth = math.max(1.2, r * 0.32);
      canvas.drawLine(
        at + Offset(-r * 0.62, r * 0.62),
        at + Offset(r * 0.62, -r * 0.62),
        stroke,
      );
    case Temperature.mastered:
      fill.color = colour;
      canvas.drawCircle(at, r, fill);
      stroke
        ..color = colour
        ..strokeWidth = 1.1;
      canvas.drawCircle(at, r + 2.8, stroke);
    case Temperature.encoded:
    case Temperature.unlit:
      fill.color = colour;
      canvas.drawCircle(at, r, fill);
  }
  stroke.strokeWidth = width;
}

/// How a place stands in relation to what is selected.
///
/// Not a temperature and never drawn as one: this is about the *graph*, and it
/// is carried by ink and by width so it can never be confused with what the
/// reader knows.
abstract final class Tie {
  /// Nothing to do with the selection.
  static const int none = 0;

  /// The selection stands on this. What you would have to learn first.
  static const int under = 1;

  /// This stands on the selection. What learning it would open up.
  static const int over = 2;

  /// The selection itself.
  static const int self = 3;
}

/// Everything both lenses need that is not geometry.
///
/// One object rather than a dozen arguments, so adding a fact to the drawing is
/// a field here instead of a change to two painters' signatures and two call
/// sites.
@immutable
class LensData {
  const LensData({
    required this.territory,
    required this.heat,
    required this.recall,
    required this.tie,
    required this.selected,
    required this.palette,
    required this.labels,
    this.mine = const <int>[],
  });

  /// The same, in the palette the painters draw in for this theme - read
  /// here, so the Atlas, drawn in the paper's look, never reads the old one
  /// itself (ADR-0207). The painters keep it until the old look is deleted.
  factory LensData.of(
    BuildContext context, {
    required Territory territory,
    required Uint8List heat,
    required Float32List recall,
    required Uint8List tie,
    required int? selected,
    required LabelCache labels,
    List<int> mine = const <int>[],
  }) => LensData(
    territory: territory,
    heat: heat,
    recall: recall,
    tie: tie,
    selected: selected,
    palette: Skin.of(context),
    labels: labels,
    mine: mine,
  );

  /// The world.
  final Territory territory;

  /// Per place, whether the reader has saved or written something that speaks
  /// of it (ADR-0090) - non-zero where they have. Empty when nothing was
  /// passed, which reads as nothing anywhere.
  final List<int> mine;

  /// Whether the reader has material of their own on [place].
  bool hasMine(int place) => place < mine.length && mine[place] != 0;

  /// One [Temperature] index per place. **Unlit is the default and it is the
  /// honest one** — a place the core has never mentioned is a place the reader
  /// has never been, which is most of the map on day one and is exactly what
  /// makes it a map worth crossing.
  final Uint8List heat;

  /// Probability of recall per place, 0..1, straight from the core. Zero where
  /// the core said nothing.
  final Float32List recall;

  /// One [Tie] per place.
  final Uint8List tie;

  /// The selected place, or null.
  final int? selected;

  /// Light or dark.
  final Palette palette;

  /// Laid-out titles, built lazily by the screen and reused across frames.
  final LabelCache labels;

  /// The colour of one place.
  Color colourOf(int place) => palette.of(Temperature.values[heat[place]]);

  /// Whether anything is selected, so the painters can skip the dimming pass
  /// entirely when nothing is.
  bool get tracing => selected != null;
}

/// Laid-out text, kept between frames.
///
/// A `TextPainter.layout` is one of the most expensive things that can happen
/// inside a paint, and the atlas would otherwise do a few dozen per frame while
/// panning. They are invalidated wholesale when the palette or the reader's
/// text size changes, because both change every line at once.
class LabelCache {
  LabelCache({
    required this.style,
    required this.districtStyle,
    required this.scale,
    required this.titles,
  });

  /// The style a place's name is drawn in.
  final TextStyle style;

  /// The style a district's name is drawn in — quieter and wider-tracked, the
  /// way a region is set on a printed map, so the two levels of naming are
  /// never mistaken for one another.
  final TextStyle districtStyle;

  /// The reader's text scale, so a change to it discards the cache.
  final double scale;

  /// The title for each place, by index, already resolved through the core's
  /// lexicon. Held here rather than looked up per frame so a paint never
  /// touches a map.
  final List<String> titles;

  final Map<int, TextPainter> _by = <int, TextPainter>{};

  /// The laid-out title for a place, laid out on first use.
  ///
  /// Districts are keyed negatively by the callers, which is also how the two
  /// styles are told apart — there is exactly one cache and one lookup.
  TextPainter of(int place, String text) => _by.putIfAbsent(place, () {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: place < 0 ? districtStyle : style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
      textScaler: TextScaler.linear(scale),
    )..layout(maxWidth: (place < 0 ? 170 : 132) * scale);
    return painter;
  });

  /// The title of one place.
  String textFor(int place) =>
      place >= 0 && place < titles.length ? titles[place] : '';

  /// Whether a cache built for these conditions can still be used.
  bool matches(TextStyle other, double otherScale) =>
      style == other && scale == otherScale;

  /// Frees every laid-out line.
  void dispose() {
    for (final TextPainter p in _by.values) {
      p.dispose();
    }
    _by.clear();
  }
}

/// Radius of one place's dot, in **screen** points.
///
/// The same formula the sky uses, so a concept is the same size in both
/// drawings and a reader moving between them is looking at one product. It is
/// called through [starRadius] rather than copied for the same reason.
///
/// **It does not scale with the zoom, and that is deliberate.** A pin on a map
/// is a constant size however far out you pull — the land scales, the label
/// scales, the pin does not — because the pin is not a piece of territory, it
/// is a mark saying *something is here*. Scaling it made every place
/// sub-pixel at the zoom that shows the whole world, which is the one zoom the
/// map opens at.
double placeRadius(int heat, double recall) => starRadius(
  state: switch (Temperature.values[heat]) {
    Temperature.mastered => Temp.mastered,
    Temperature.encoded => Temp.encoded,
    _ => Temp.other,
  },
  recall: recall,
  scale: 1.35,
);

// ---------------------------------------------------------------------------
// Terrain
// ---------------------------------------------------------------------------

/// The 2D lens: a local map, panned and zoomed.
class TerrainPainter extends CustomPainter {
  TerrainPainter({
    required this.data,
    required this.chart,
    required this.camera,
    required this.insetTop,
    required this.insetBottom,
  }) : super(repaint: camera);

  final LensData data;
  final Chart chart;

  /// What the title strip covers.
  final double insetTop;

  /// What the foot's lettering and the navbar cover.
  final double insetBottom;

  /// Where the reader is standing. Listened to, so a pan repaints the canvas
  /// without rebuilding anything above it.
  final ValueListenable<MapCamera> camera;

  /// Where every place landed on the last paint, for hit-testing. Read by the
  /// screen; never recomputed there, because a second copy of the projection is
  /// two projections that will disagree.
  final List<({int place, Offset at, double r})> placed =
      <({int place, Offset at, double r})>[];

  /// Where every name landed on the last paint: `key` is a place's index, or
  /// `-district - 1` for a district's name. Read by tests, because "no name
  /// crosses a star the reader knows" is a claim about every zoom and a camera
  /// photographs one.
  final List<({int key, Rect box})> named = <({int key, Rect box})>[];

  /// Whether the last paint drew a road longer than [farRoad]. Read by
  /// tests: at rest none is drawn, and a traced one is (ADR-0207).
  bool drewFar = false;

  final Paint _fill = Paint()..isAntiAlias = true;
  final Paint _road = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Below this zoom a title is smaller than the dot beside it, so districts
  /// carry the naming instead. Above it, places name themselves.
  static const double _titlesFrom = 0.62;

  /// Where roads begin to exist, and where they reach full strength.
  ///
  /// **A map generalises, and this one did not.** Every one of the shipped
  /// world's 672 roads was drawn at every zoom, at a stroke floored at 0.9
  /// screen points — and the whole world fits a phone at zoom 0.24. So the
  /// opening view was six hundred and seventy-two hairlines laid over four
  /// hundred and sixty specks, each road a straight chord between two points
  /// a couple of pixels apart. There is no arrangement of nodes that survives
  /// that: the eye reads the mesh, calls it random, and never sees the land
  /// underneath.
  ///
  /// No paper map draws footpaths at 1:1,000,000. Far out, the subject is the
  /// **shape of the country** — the contours, where the ground is dense, where
  /// it is empty. Roads arrive as you come down, and they are at full strength
  /// by the time places are naming themselves, because that is the zoom at
  /// which a reader has stopped surveying and started following something.
  ///
  /// The tracing pass ignores both numbers. A traced road is the answer to a
  /// question the reader just asked by tapping a star, and an answer does not
  /// wait for a zoom level.
  static const double _roadsFrom = 0.30;
  static const double _roadsFull = _titlesFrom;

  /// How present the road network is at a given zoom, 0 to 1.
  ///
  /// Public so the rule can be tested as arithmetic. A golden cannot see this
  /// — the difference between "no roads" and "roads at four percent" is a few
  /// hundred nearly-invisible pixels, which is exactly the change that slips
  /// through a photograph and is obvious on a phone.
  @visibleForTesting
  static double roadPresence(double zoom) =>
      ((zoom - _roadsFrom) / (_roadsFull - _roadsFrom)).clamp(0.0, 1.0);

  /// Above this, every place is named rather than only the notable ones.
  static const double _allTitlesFrom = 1.6;

  @override
  void paint(Canvas canvas, Size size) {
    placed.clear();
    named.clear();
    drewFar = false;
    if (size.isEmpty || data.territory.isEmpty) return;

    final Territory t = data.territory;
    final MapCamera cam = camera.value;
    final Offset origin = cam.origin;
    final double zoom = cam.zoom;
    final Offset centre = Offset(size.width / 2, size.height / 2);

    // World to screen, as one closure the whole method shares. Written once so
    // the hit-test, the labels and the dots cannot drift apart.
    Offset to(double wx, double wy) =>
        centre + Offset((wx - origin.dx) * zoom, (wy - origin.dy) * zoom);

    // What is actually on screen, in world units, with a place's own contour as
    // slack so a blob whose centre is off-screen still draws its coastline.
    final double slackX = (size.width / 2) / zoom + _contour * 2;
    final double slackY = (size.height / 2) / zoom + _contour * 2;
    final Rect view = Rect.fromLTRB(
      origin.dx - slackX,
      origin.dy - slackY,
      origin.dx + slackX,
      origin.dy + slackY,
    );

    _paintGround(canvas, size, view, origin, zoom);
    _paintRoads(canvas, t, view, to, zoom);
    _paintPlaces(canvas, t, view, to, zoom);
    _paintHorizon(canvas, size);
    _paintLabels(canvas, t, size, view, to, zoom);
  }

  /// The edges fall away.
  ///
  /// A wash of the ground's own colour at the corners, in dark only. It is not
  /// decoration: it is what stops a map that runs off all four sides from
  /// reading as a texture, and it puts the middle of the window — where the
  /// reader is looking and where the pan is centred — in front of the rest.
  ///
  /// A gradient in the ground colour rather than a blend mode, for the same
  /// reason the sky's fade is: a blend inside a painter composites against the
  /// whole canvas and draws a bar instead of a fade.
  void _paintHorizon(Canvas canvas, Size size) {
    final Palette p = data.palette;
    if (!p.isDark) return;
    final Rect rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                p.ground.withValues(alpha: 0),
                p.ground.withValues(alpha: 0.72),
              ],
              stops: const <double>[0.5, 1],
            ).createShader(
              Rect.fromCircle(
                center: rect.center,
                radius: math.max(size.width, size.height) * 0.72,
              ),
            ),
    );
  }

  /// The furthest a contour is allowed to sit from a place, for culling only.
  static const double _contour = contourReach;

  /// How far the district shade reaches past a place. Kept for placing a
  /// district's name clear of its own ground.
  static const double _shore = shoreReach;

  /// The graticule's spacing, in world units, before it is doubled to stay
  /// legible as the reader pulls back.
  static const double _gridBase = 132;

  /// How present each contour line is, lowest ground first.
  ///
  /// Rising, so the eye reads height without a legend, and the last one is the
  /// **index contour** — the heavier line a printed topographic map draws every
  /// fifth interval, which is what gives a ridge its edge.
  static const List<double> _contourInk = <double>[
    0.14,
    0.21,
    0.30,
    0.42,
    0.66,
  ];

  /// The ground: a graticule, and the land as contour lines.
  ///
  /// Both are drawn **under a canvas transform**, in world coordinates, because
  /// the contours were built once with the layout and must not be rebuilt or
  /// re-projected point by point on every frame of a pan. The stroke widths are
  /// divided by the zoom so a hairline stays a hairline at every scale — the
  /// one thing a naive transform gets wrong, and the reason a zoomed-out map
  /// otherwise turns into a smear.
  void _paintGround(
    Canvas canvas,
    Size size,
    Rect view,
    Offset origin,
    double zoom,
  ) {
    final Palette p = data.palette;
    final Offset centre = Offset(size.width / 2, size.height / 2);

    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.scale(zoom);
    canvas.translate(-origin.dx, -origin.dy);

    // **The graticule.** Every map is drawn on a coordinate space and says so;
    // without it a pan is content sliding on nothing and the eye has no way to
    // read how far it moved. It doubles as the reader pulls back, so the lines
    // never crowd into a grey wash — the same rule an atlas uses when it drops
    // from a ten-degree grid to a thirty.
    double step = _gridBase;
    while (step * zoom < 46) {
      step *= 2;
    }
    _road
      ..color = p.rule.withValues(alpha: p.isDark ? 0.55 : 0.75)
      ..strokeWidth = M.hair / zoom;
    final double firstX = (view.left / step).floorToDouble() * step;
    final double firstY = (view.top / step).floorToDouble() * step;
    final Path grid = Path();
    for (double gx = firstX; gx <= view.right; gx += step) {
      grid
        ..moveTo(gx, view.top)
        ..lineTo(gx, view.bottom);
    }
    for (double gy = firstY; gy <= view.bottom; gy += step) {
      grid
        ..moveTo(view.left, gy)
        ..lineTo(view.right, gy);
    }
    canvas.drawPath(grid, _road);

    // **The land, as height.** Contour lines through the density of the
    // syllabus: close together where a domain is dense, far apart on open
    // ground, absent where there is no content at all. Nothing is filled — a
    // filled shape carries none of the gradient and reads as fog.
    for (int i = 0; i < chart.contours.length; i++) {
      final bool index = i == chart.contours.length - 1;
      _road
        ..color = p.ink.withValues(alpha: _contourInk[i])
        ..strokeWidth = (index ? 1.25 : 0.9) / zoom;
      canvas.drawPath(chart.contours[i], _road);
    }

    canvas.restore();
  }

  /// Roads: the prerequisite graph, drawn.
  void _paintRoads(
    Canvas canvas,
    Territory t,
    Rect view,
    Offset Function(double, double) to,
    double zoom,
  ) {
    final Palette p = data.palette;
    final bool tracing = data.tracing;

    // How present the network is at this scale. See `_roadsFrom`.
    final double presence = roadPresence(zoom);

    // Nothing to draw and nothing being traced: leave, before walking 672
    // links to build two empty paths.
    if (presence <= 0 && !tracing) return;

    _road
      ..color = p.link
      ..strokeWidth = math.max(0.9, 1.1 * zoom);

    // Traced roads are drawn in a second pass so they sit over everything
    // else — a highlight under the thing it is highlighting is not a highlight.
    final Path plain = Path();
    final Path traced = Path();

    for (final Link l in t.links) {
      final Offset a = Offset(chart.x[l.from], chart.y[l.from]);
      final Offset b = Offset(chart.x[l.to], chart.y[l.to]);
      if (!view.overlaps(Rect.fromPoints(a, b).inflate(1))) continue;
      final bool lit =
          tracing && data.tie[l.from] != Tie.none && data.tie[l.to] != Tie.none;
      final Offset sa = to(a.dx, a.dy);
      final Offset sb = to(b.dx, b.dy);
      // **A long road is not a more important road** (ADR-0091). The eye reads
      // a line across the whole map as the loudest thing on it, and a link to
      // a district three regions away is no more important than one next door.
      // Since ADR-0207 one beyond [farRoad] is not drawn at rest at all - drawn
      // faint, they were the scribble across the owner's screenshot - and it
      // is drawn in full when a tap traces it.
      final bool distant = (a - b).distance > farRoad;
      if (distant && !lit) continue;
      if (distant) drewFar = true;
      (lit ? traced : plain)
        ..moveTo(sa.dx, sa.dy)
        ..lineTo(sb.dx, sb.dy);
    }

    // Roads are the prerequisite graph and the graph is the product's whole
    // claim, so they are drawn to be followed rather than to be sensed. `link`
    // is the tone for a thread behind a star; a road on a map is a road.
    // Subordinate to the terrain. The contours are the ground and the roads are
    // what is built on it; drawn at equal weight the map reads as a wireframe
    // scribble with hills behind it rather than as a place with routes across
    // it.
    //
    // `presence` is what makes the far view a country rather than a mesh: it
    // is zero until the reader has come down far enough for a link between two
    // places to be a thing they could follow rather than a scratch between two
    // specks.
    final double near = (tracing ? 0.12 : (p.isDark ? 0.22 : 0.30)) * presence;
    _road.color = p.inkFaint.withValues(alpha: near);
    if (presence > 0) canvas.drawPath(plain, _road);

    if (tracing) {
      _road
        ..color = p.ink.withValues(alpha: 0.5)
        ..strokeWidth = math.max(1.0, 1.7 * zoom);
      canvas.drawPath(traced, _road);
    }
  }

  void _paintPlaces(
    Canvas canvas,
    Territory t,
    Rect view,
    Offset Function(double, double) to,
    double zoom,
  ) {
    final Palette p = data.palette;
    final bool tracing = data.tracing;

    for (int i = 0; i < t.places.length; i++) {
      final double wx = chart.x[i];
      final double wy = chart.y[i];
      if (!view.contains(Offset(wx, wy))) continue;

      final Offset at = to(wx, wy);
      final int tie = data.tie[i];
      final double r = placeRadius(data.heat[i], data.recall[i]);
      placed.add((place: i, at: at, r: r));

      // Dimming is opacity on the *fill*, never a different hue: the
      // temperature must survive being out of focus, or the map would be lying
      // about what is known whenever anything is selected.
      final double alpha = !tracing || tie != Tie.none ? 1.0 : 0.26;
      final Color colour = data.colourOf(i);

      // Stars glow in the sky and do not glow on paper. One expression rather
      // than a theme branch, because `glow` is 1 in dark and 0 in light.
      final double blur = switch (Temperature.values[data.heat[i]]) {
        Temperature.mastered => 13,
        Temperature.encoded => 8,
        Temperature.cooling => 6,
        Temperature.seen => 5,
        Temperature.unlit => 0,
      };
      if (p.glow > 0 && blur > 0 && alpha > 0.5) {
        _fill
          ..color = colour.withValues(alpha: 0.55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2);
        canvas.drawCircle(at, r * 1.15, _fill);
      }

      // **An unlit place is drawn hollow.** Two hundred and seventy solid dots
      // is a rash; two hundred and seventy fine rings is a map with a lot of
      // towns on it, and the dozen places the reader has actually been are the
      // only solid marks on the whole screen. It is also the honest drawing:
      // unlit is an absence, and an outline is what an absence looks like.
      if (data.heat[i] == Temperature.unlit.index) {
        _road
          ..color = colour.withValues(alpha: colour.a * alpha)
          ..strokeWidth = 1.1;
        canvas.drawCircle(at, r, _road);
      } else {
        // A socket in the void's own colour, so a lit pin is punched out of the
        // ground rather than floating on it.
        _fill
          ..color = p.ground.withValues(alpha: 0.9 * alpha)
          ..maskFilter = null;
        canvas.drawCircle(at, r + 2.2, _fill);

        paintMark(
          canvas,
          at,
          r,
          Temperature.values[data.heat[i]],
          colour.withValues(alpha: colour.a * alpha),
          p.ground.withValues(alpha: alpha),
          _fill,
          _road,
        );
      }

      // **Something of the reader's own is here** (ADR-0090): a saved page, a
      // note. A small ink mark beside the pin, like a footnote number - ink,
      // never a hue, because every hue on this map is a temperature and this
      // is not one. It dims with its place when something else is traced.
      if (data.hasMine(i)) {
        _fill
          ..color = p.ink.withValues(alpha: 0.75 * alpha)
          ..maskFilter = null;
        canvas.drawCircle(at + Offset(r + 3.2, -(r + 3.2)), 1.9, _fill);
      }

      if (tie == Tie.self) {
        // The selection ring is ink, and it is a ring rather than a larger dot:
        // growing the dot would make the map claim the concept is better known
        // than it is.
        _road
          ..color = p.ink
          ..strokeWidth = 1.6;
        canvas.drawCircle(at, r + 6, _road);
      }
    }
  }

  /// Names, at the zoom each kind of name earns.
  ///
  /// A map that labels everything at every zoom is unreadable, and one that
  /// labels nothing is a picture. The ladder is the ordinary one: far out, the
  /// districts that content has named; closer, the places that are worth
  /// stopping at; closest, everything.
  void _paintLabels(
    Canvas canvas,
    Territory t,
    Size size,
    Rect view,
    Offset Function(double, double) to,
    double zoom,
  ) {
    // **Nothing is drawn over anything.** A map that lets two names overlap has
    // made both unreadable and looks like a rendering fault; every real map
    // drops the less important label instead. So labels are laid down in
    // priority order and one that would collide is simply not drawn — which is
    // also why the order below is a decision rather than a loop over an array.
    final List<Rect> taken = <Rect>[];

    // **The chrome is laid down first, because it is the same rule.**
    //
    // The title, the lens switch and the two words at the foot are widgets in
    // the screen's stack, not names in this list, so the collision test above
    // could not see them - and the map went on printing names underneath them.
    // At 100% that drew "What no syllabus claims" through "The filesystem
    // tree"; at 200% on a 360pt phone, through "Theory of DSA". Both are
    // exactly the fault the paragraph above refuses, only against chrome
    // rather than against another name, and no assertion in this project can
    // see either - it took the camera.
    //
    // The bands are the ones the camera is already framed into, so what the
    // map declines to *name* and what it declines to *place* cannot drift
    // apart. At the foot the band is a row taller than the lettering whenever
    // nothing has been saved, because the reservation is sized for both words:
    // one name fewer is the cheap side of this trade, and a name under the
    // navbar's blur was never readable anyway.
    if (insetTop > 0) {
      taken.add(Rect.fromLTWH(0, 0, size.width, insetTop));
    }
    if (insetBottom > 0) {
      taken.add(
        Rect.fromLTWH(0, size.height - insetBottom, size.width, insetBottom),
      );
    }

    // **And no name runs through a star the reader knows** (ADR-0091). The
    // same rule again, against the pins: every lit or traced place holds its
    // own ground before any name is laid, so a label that would cross one is
    // the label that goes. Until the districts were packed by their links the
    // places sat far enough apart that nobody noticed this was missing; packed,
    // "Factors and multiples" ran straight through Integers and Integers lost
    // its name. An unlit ring does not reserve - there are hundreds, and at the
    // closest zoom a name over a ring is the price of every place having one.
    // A place's own name sits below its pin, clear of the reservation.
    for (final ({int place, Offset at, double r}) spot in placed) {
      final int i = spot.place;
      if (data.heat[i] == Temperature.unlit.index && data.tie[i] == Tie.none) {
        continue;
      }
      taken.add(Rect.fromCircle(center: spot.at, radius: spot.r + 2));
    }

    bool lay(int key, TextPainter painter, Offset topLeft) {
      final Rect box = Rect.fromLTWH(
        topLeft.dx,
        topLeft.dy,
        painter.width,
        painter.height,
      ).inflate(2);
      // **Fully on screen or not at all.** A name clipped by the edge of the
      // window reads as a rendering fault rather than as a map that continues,
      // and "Ratio and proport" is worse than no label at all — the shape it
      // belongs to is still there to be panned to.
      if (box.left < 6 ||
          box.top < 6 ||
          box.right > size.width - 6 ||
          box.bottom > size.height - 6) {
        return false;
      }
      for (final Rect held in taken) {
        if (held.overlaps(box)) return false;
      }
      taken.add(box);
      named.add((key: key, box: box));
      painter.paint(canvas, topLeft);
      return true;
    }

    // District names go down first, so they win a collision against a place —
    // the bigger thing on a map is the one that keeps its name. They stop
    // entirely once every place is named, because at that scale the district is
    // off the edge of the screen anyway.
    if (zoom < _allTitlesFrom) {
      for (int d = 0; d < t.districts.length; d++) {
        final String? name = t.districts[d].name;
        if (name == null) continue;
        final Offset centre = chart.districtAt[d];
        if (!_touches(centre, chart.districtRadius[d], view)) continue;
        // A district too small on screen to hold its own name does not get one.
        if (chart.districtRadius[d] * zoom < 26) continue;
        final TextPainter painter = data.labels.of(-d - 1, name);
        final Offset at = to(centre.dx, centre.dy);
        lay(
          -d - 1,
          painter,
          at -
              Offset(
                painter.width / 2,
                (chart.districtRadius[d] + _shore) * zoom + painter.height,
              ),
        );
      }
    }

    if (zoom < _titlesFrom) return;

    final bool everything = zoom >= _allTitlesFrom;
    // Priority: what is selected, then the chain around it, then places the
    // reader has actually been, then where a beginner could start, then the
    // rest. The eye gets the important names and the map keeps its air.
    final List<({int place, Offset at, double r})> byWorth = placed.toList()
      ..sort((
        ({int place, Offset at, double r}) a,
        ({int place, Offset at, double r}) b,
      ) {
        int rank(int i) {
          if (data.tie[i] == Tie.self) return 0;
          if (data.tie[i] != Tie.none) return 1;
          if (data.heat[i] != Temperature.unlit.index) return 2;
          if (t.places[i].depth == 0) return 3;
          return 4;
        }

        final int byRank = rank(a.place).compareTo(rank(b.place));
        return byRank != 0
            ? byRank
            : t.places[a.place].id.compareTo(t.places[b.place].id);
      });

    for (final ({int place, Offset at, double r}) spot in byWorth) {
      final int i = spot.place;
      // Below the "everything" threshold, a place has to be worth the ink: it
      // is either somewhere the reader has been, somewhere they could start, or
      // whatever they have selected.
      final bool notable =
          everything ||
          data.heat[i] != Temperature.unlit.index ||
          t.places[i].depth == 0 ||
          data.tie[i] != Tie.none;
      if (!notable) continue;

      // A place outside the traced chain loses its name rather than being
      // greyed: a dimmed label is still a label competing for the eye, and the
      // whole point of tracing is that the chain is the only thing left to
      // read.
      if (data.tracing && data.tie[i] == Tie.none) continue;

      // **A place whose title is still its id gets no label.** `nameOf` falls
      // back to the concept id when the lexicon has no title, which is right on
      // a row — an id on screen is obviously a missing title, and a word
      // assembled from it would not be. On a map it is not right: a slash-path
      // is unreadable at caption size, it is three times as wide as a real
      // name, and it wins collisions against names that would have been legible.
      // The shape is still drawn and the focus card still names it on a tap.
      final String title = data.labels.textFor(i);
      if (title.isEmpty || title.contains('/')) continue;
      final TextPainter painter = data.labels.of(i, title);
      final double w = painter.width;
      final double h = painter.height;
      final double gap = spot.r + 5;
      // Below first, the map's own habit; then to the right, the left and
      // above - the order a cartographer tries before giving a name up. Three
      // lit places in a knot used to leave two of them nameless, because below
      // was the only place a name was ever offered.
      for (final Offset topLeft in <Offset>[
        spot.at - Offset(w / 2, -gap),
        spot.at + Offset(gap, -h / 2),
        spot.at - Offset(gap + w, h / 2),
        spot.at - Offset(w / 2, gap + h),
      ]) {
        if (lay(i, painter, topLeft)) break;
      }
    }
  }

  static bool _touches(Offset centre, double radius, Rect view) =>
      view.overlaps(Rect.fromCircle(center: centre, radius: radius));

  @override
  bool shouldRepaint(TerrainPainter old) =>
      !identical(old.data, data) ||
      !identical(old.chart, chart) ||
      old.camera != camera ||
      old.insetTop != insetTop ||
      old.insetBottom != insetBottom;
}

// ---------------------------------------------------------------------------
// Constellation
// ---------------------------------------------------------------------------

/// The 3D lens: the world as points of light and the lines between them.
///
/// ## What it is for
///
/// A plane can show where things are. It cannot show a *hierarchy* — and the
/// prerequisite graph is a hierarchy, four or five layers deep, which is the
/// single most important structural fact about the syllabus and is invisible on
/// every other screen. Lifting each layer and letting the reader turn the field
/// puts that on screen in one gesture.
///
/// ## Why it is drawn with almost nothing in it
///
/// No floor, no grid, no box, no axes. Every one of those was tried and every
/// one of them turns a constellation into a laboratory diagram. What is left is
/// stars, the lines between them, and haze — and the restraint is what makes it
/// read as somewhere rather than as a chart of somewhere.
///
/// The projection is written out rather than pulled from a matrix library: it
/// is a translation, a yaw, a pitch and a perspective divide, and a dependency
/// for eleven lines is a dependency to audit forever.
class StarPainter extends CustomPainter {
  StarPainter({
    required this.data,
    required this.model,
    required this.camera,
    required this.insetTop,
    required this.insetBottom,
  }) : super(repaint: camera);

  final LensData data;
  final Starfield model;

  /// Yaw, pitch, scale and the point held at the centre.
  final ValueListenable<MapCamera> camera;

  /// What the title strip covers.
  final double insetTop;

  /// What the toolbar and the navbar cover.
  final double insetBottom;

  /// Where every star landed, for hit-testing.
  final List<({int place, Offset at, double r})> placed =
      <({int place, Offset at, double r})>[];

  final Paint _fill = Paint()..isAntiAlias = true;
  final Paint _stroke = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Screen positions and depths for this frame. Fields rather than locals so
  /// they are allocated once per painter instead of once per frame.
  Float32List _sx = Float32List(0);
  Float32List _sy = Float32List(0);
  Float32List _sd = Float32List(0);

  @override
  void paint(Canvas canvas, Size size) {
    placed.clear();
    if (size.isEmpty || data.territory.isEmpty) return;

    final int n = model.x.length;
    if (_sx.length != n) {
      _sx = Float32List(n);
      _sy = Float32List(n);
      _sd = Float32List(n);
    }

    final MapCamera cam = camera.value;
    final Offset centre = Offset(size.width / 2, size.height / 2);

    // Framed into the clear band rather than into the window, and the star in
    // focus is held **above** the middle of that band so the callout below it
    // has somewhere to be. A panel that covers the thing it is about is the
    // most common way this kind of screen goes wrong.
    final double band = math.max(
      size.height * 0.4,
      size.height - insetTop - insetBottom,
    );
    final double focal = math.min(size.width, size.height) * 1.6;
    final double reach = math.max(
      model.halfWidth,
      math.max(model.halfHeight, model.halfDepth),
    );
    // Close enough that the field fills the frame. Pulled further back it is a
    // diagram of a constellation rather than a place inside one.
    final double distance = reach * 1.75;
    final double drop = (insetTop - insetBottom) / 2;

    final double cy = math.cos(cam.yaw);
    final double sy = math.sin(cam.yaw);
    final double cp = math.cos(cam.pitch);
    final double sp = math.sin(cam.pitch);
    final (double fx, double fy, double fz) = cam.focus;

    double near = double.infinity;
    double far = -double.infinity;

    for (int i = 0; i < n; i++) {
      final double x0 = model.x[i] - fx;
      final double y0 = model.y[i] - fy;
      final double z0 = model.z[i] - fz;

      final double x1 = x0 * cy + z0 * sy;
      final double z1 = -x0 * sy + z0 * cy;
      final double y2 = y0 * cp - z1 * sp;
      final double z2 = y0 * sp + z1 * cp;

      final double depth = z2 + distance;
      _sd[i] = depth;
      if (depth <= 1) {
        _sx[i] = double.nan;
        continue;
      }
      final double k = (focal / depth) * cam.zoom;
      _sx[i] = centre.dx + x1 * k;
      _sy[i] = centre.dy + y2 * k + drop;
      if (depth < near) near = depth;
      if (depth > far) far = depth;
    }

    final double span = far - near < 1 ? 1 : far - near;
    double nearness(double depth) =>
        (1 - (depth - near) / span).clamp(0.0, 1.0);

    _paintThreads(canvas, nearness);
    _paintStars(canvas, size, nearness, cam.zoom);
    _paintHaze(canvas, size, centre);
    _paintName(canvas, size);

    // The band the camera is framed to is used by the screen too; publishing it
    // is cheaper than working it out twice and having the two disagree.
    _band = band;
  }

  /// The clear height of the last frame, so the screen can place a callout
  /// against the same band the picture was framed into.
  double _band = 0;

  /// The clear height the last paint framed into.
  double get band => _band;

  /// The lines between stars: real `requires` edges and nothing else.
  ///
  /// A constellation line is a claim that two things belong together, so it may
  /// only ever be drawn where the content says one stands on the other.
  /// Proximity threads — two stars joined because they happened to land near
  /// each other — are what made every other knowledge graph's picture
  /// meaningless, and they are refused here.
  void _paintThreads(Canvas canvas, double Function(double) nearness) {
    final Palette p = data.palette;
    final bool tracing = data.tracing;

    final Path plain = Path();
    final Path traced = Path();
    for (final Link l in data.territory.links) {
      if (l.kind != LinkKind.requires) continue;
      if (_sx[l.from].isNaN || _sx[l.to].isNaN) continue;
      final bool lit =
          tracing && data.tie[l.from] != Tie.none && data.tie[l.to] != Tie.none;
      (lit ? traced : plain)
        ..moveTo(_sx[l.from], _sy[l.from])
        ..lineTo(_sx[l.to], _sy[l.to]);
    }

    _stroke
      ..color = p.ink.withValues(
        alpha: tracing ? 0.05 : (p.isDark ? 0.10 : 0.13),
      )
      ..strokeWidth = 1;
    canvas.drawPath(plain, _stroke);

    if (tracing) {
      _stroke
        ..color = p.ink.withValues(alpha: 0.55)
        ..strokeWidth = 1.6;
      canvas.drawPath(traced, _stroke);
    }
  }

  /// The stars, back to front.
  void _paintStars(
    Canvas canvas,
    Size size,
    double Function(double) nearness,
    double zoom,
  ) {
    final Palette p = data.palette;
    final int n = model.x.length;

    final List<int> order = List<int>.generate(n, (int i) => i)
      ..sort((int a, int b) => _sd[b].compareTo(_sd[a]));

    for (final int i in order) {
      if (_sx[i].isNaN) continue;
      final double sx = _sx[i];
      final double sy = _sy[i];
      if (sx < -40 ||
          sy < -40 ||
          sx > size.width + 40 ||
          sy > size.height + 40) {
        continue;
      }

      final double front = nearness(_sd[i]);
      // **A star is a constant size, made bigger by being near.**
      //
      // Scaled by the raw perspective factor instead, every star in a field
      // this wide comes out one or two pixels across — the whole thing draws as
      // a web of lines with nothing at the joints, which is exactly what it did
      // on the first pass. The nearness term keeps the depth cue; the base is
      // the same radius the terrain and the sky use, so a concept is the same
      // size everywhere in the app.
      final double r =
          placeRadius(data.heat[i], data.recall[i]) *
          (0.7 + 0.9 * front) *
          zoom;
      placed.add((place: i, at: Offset(sx, sy), r: r));

      final int tie = data.tie[i];
      final bool unlit = data.heat[i] == Temperature.unlit.index;
      final Color colour = data.colourOf(i);
      // Depth is carried by mixing towards the ground rather than by alpha: a
      // star behind another star has to read as further away, not as partly
      // transparent, or the lines behind it show through and the field flattens.
      final Color shaded =
          Color.lerp(p.ground, colour, 0.3 + 0.7 * front) ?? colour;
      final double dim = !data.tracing || tie != Tie.none ? 1.0 : 0.18;

      if (unlit) {
        // **Depth is carried by size here, not by fading.** `unlit` is already
        // a hair above the ground, so mixing it further towards the ground for
        // distance takes it below the floor and two hundred stars disappear —
        // which is most of the field, and the field is then a wireframe of
        // lines with nothing at the joints. The near ones are bigger; all of
        // them are visible.
        _fill
          ..color = colour.withValues(alpha: (0.7 + 0.3 * front) * dim)
          ..maskFilter = null;
        canvas.drawCircle(Offset(sx, sy), r * 0.82, _fill);
      } else {
        final double blur = switch (Temperature.values[data.heat[i]]) {
          Temperature.mastered => 16,
          Temperature.encoded => 11,
          _ => 8,
        };
        if (p.glow > 0 && dim > 0.5) {
          _fill
            ..color = colour.withValues(alpha: 0.55 * (0.5 + 0.5 * front))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2);
          canvas.drawCircle(Offset(sx, sy), r * 1.25, _fill);
        }
        _fill.maskFilter = null;
        paintMark(
          canvas,
          Offset(sx, sy),
          r,
          Temperature.values[data.heat[i]],
          shaded.withValues(alpha: dim),
          p.ground.withValues(alpha: dim),
          _fill,
          _stroke,
        );
      }

      if (tie == Tie.self) {
        // Two rings, and the gap between them is the point: one hugging the
        // star and one standing off it, which is the reticle a sight draws and
        // reads instantly as *this one is being looked at*.
        _stroke
          ..color = p.ink.withValues(alpha: 0.9)
          ..strokeWidth = 1.4;
        canvas.drawCircle(Offset(sx, sy), r + 6, _stroke);
        _stroke
          ..color = p.ink.withValues(alpha: 0.28)
          ..strokeWidth = 1;
        canvas.drawCircle(Offset(sx, sy), r + 15, _stroke);
      }
    }
  }

  /// Haze, so the field has air in it.
  void _paintHaze(Canvas canvas, Size size, Offset centre) {
    final Palette p = data.palette;
    if (!p.isDark) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                p.ground.withValues(alpha: 0),
                p.ground.withValues(alpha: 0.6),
              ],
              stops: const <double>[0.45, 1],
            ).createShader(
              Rect.fromCircle(
                center: centre,
                radius: math.max(size.width, size.height) * 0.78,
              ),
            ),
    );
  }

  /// The name of the star in focus, and nothing else's.
  ///
  /// A field with every star labelled is a cloud of text with a structure
  /// hidden inside it. The callout carries every other name the reader needs.
  void _paintName(Canvas canvas, Size size) {
    final int? chosen = data.selected;
    if (chosen == null || chosen >= _sx.length || _sx[chosen].isNaN) return;
    final String title = data.labels.textFor(chosen);
    if (title.isEmpty || title.contains('/')) return;
    final TextPainter painter = data.labels.of(chosen, title);
    canvas.drawParagraphAt(painter, _sx[chosen], _sy[chosen]);
  }

  @override
  bool shouldRepaint(StarPainter old) =>
      !identical(old.data, data) ||
      !identical(old.model, model) ||
      old.camera != camera ||
      old.insetTop != insetTop ||
      old.insetBottom != insetBottom;
}

/// Paints a laid-out line centred under a point.
extension on Canvas {
  void drawParagraphAt(TextPainter painter, double x, double y) {
    painter.paint(this, Offset(x - painter.width / 2, y + 20));
  }
}

/// The map at card size, for an image that leaves the app.
///
/// **A separate painter rather than `TerrainPainter` with the labels turned
/// off**, and the reason is scope: the terrain painter takes a camera, a label
/// cache and a `LensData` full of selection state, none of which a static
/// 320-point picture has or wants. Giving it a fourth mode would make the
/// screen's painter carry an argument only the share card ever sets.
///
/// What it keeps is the part that reads at this size — the contours and the lit
/// places. Roads and names are for a screen somebody can pan; at 320 points
/// they are noise over the shape of the land.
class MiniaturePainter extends CustomPainter {
  MiniaturePainter({
    required this.territory,
    required this.nodes,
    required this.palette,
  });

  final Territory territory;
  final List<MapNode> nodes;
  final Palette palette;

  final Paint _fill = Paint()..isAntiAlias = true;
  final Paint _line = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Built once per painter. A share card is drawn a handful of times, so the
  /// layout cost is paid where nobody is waiting on a frame.
  Chart? _chart;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || territory.isEmpty) return;
    final Chart chart = _chart ??= Cartography.chart(territory);
    final Rect bounds = chart.bounds;
    if (bounds.isEmpty) return;

    // Fit the whole world, always. A card is not somewhere to be lost.
    final double zoom = math.min(
      size.width / bounds.width,
      size.height / bounds.height,
    );
    final Offset centre = Offset(size.width / 2, size.height / 2);
    Offset to(double wx, double wy) =>
        centre +
        Offset((wx - bounds.center.dx) * zoom, (wy - bounds.center.dy) * zoom);

    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.scale(zoom);
    canvas.translate(-bounds.center.dx, -bounds.center.dy);
    for (int i = 0; i < chart.contours.length; i++) {
      _line
        ..color = palette.ink.withValues(
          alpha: <double>[0.10, 0.15, 0.22, 0.30, 0.44][i.clamp(0, 4)],
        )
        ..strokeWidth = (i == chart.contours.length - 1 ? 1.2 : 0.9) / zoom;
      canvas.drawPath(chart.contours[i], _line);
    }
    canvas.restore();

    // Only what is lit. An unlit place is a ring on the map because the map is
    // for navigating; on a card it is 300 grey dots over the contours.
    for (final MapNode node in nodes) {
      if (node.heat == Heat.unlit) continue;
      final int? at = territory.indexOf[node.id];
      if (at == null) continue;
      final Temperature t = heatToken(node.heat);
      final Color colour = palette.of(t);
      final Offset spot = to(chart.x[at], chart.y[at]);
      final double r = placeRadius(t.index, node.recall);

      if (palette.glow > 0) {
        _fill
          ..color = colour.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
        canvas.drawCircle(spot, r * 1.2, _fill);
      }
      _fill
        ..color = colour
        ..maskFilter = null;
      canvas.drawCircle(spot, r, _fill);
    }
  }

  @override
  bool shouldRepaint(MiniaturePainter old) =>
      !identical(old.territory, territory) ||
      !identical(old.nodes, nodes) ||
      old.palette != palette;
}

/// The reader's own map at the size of a tile - the contours and the lit
/// places, still - for Path's door to the Atlas (ADR-0207). Read here, so
/// Path never reads the old palette; no ticker and its own layer, so it
/// costs one paint.
class MapMiniature extends StatelessWidget {
  const MapMiniature({super.key, required this.territory, required this.nodes});

  final Territory territory;
  final List<MapNode> nodes;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: MiniaturePainter(
        territory: territory,
        nodes: nodes,
        palette: Skin.of(context),
      ),
    ),
  );
}
