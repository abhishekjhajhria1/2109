/// Atlas: everything you know, and everything there is to know, in one place.
///
/// ## What changed, and why
///
/// This screen used to be the hashed sky with the library scrolling up over it.
/// The sky is a *picture of a state* — every concept the reader has touched,
/// scattered by a hash of its id — and it was honest about being that. What it
/// could never be is a **map**, for two reasons that no amount of drawing fixes:
/// it showed only places the reader had already been, and two concepts that
/// stand on one another could land at opposite corners.
///
/// So the atlas is now a world you move through. The whole syllabus is on it,
/// most of it unlit, and position means something: a district is a cluster of
/// related concepts, distance from its centre is how many prerequisites stand
/// behind a concept, and a road between two dots is a real `requires` edge. The
/// sky is not deleted — it is still what Today draws, where it is a band and a
/// mood rather than a map, and it is still the right thing there.
///
/// ## Two lenses, one world
///
/// **Terrain** is the plane: pan, pinch, names appearing as you come down.
/// **Helix** is the same places as a bundle of double helices, one per domain,
/// turned with a finger. Both read the same layout arrays and both draw the
/// same temperatures; neither invents a fact.
///
/// Since ADR-0207 the two lenses are a choice of two pills under the room's
/// head, the one in front filled in ink, and the list and the map are a
/// second choice at the head's far end. The owner, 9 Dec 2026: *"Two control
/// but make atlas more viable ... its not clearly visible and cool"* - the
/// readout they replace was faint words on the map.
///
/// ## Where the glass goes
///
/// The head is the room's own ([RoomHead]) and it is sharp glass over the
/// map, always, because the map is always under it (ADR-0206: glass on what
/// floats). The door at the foot floats too, so it is a glass capsule. The
/// panel about a concept is read, so it is paper - solid, no blur and no
/// shadow, under Frosted as well.
///
/// ## Selecting, and what it is for
///
/// A tap traces the chain: everything the place stands on, and everything that
/// stands on it, in ink; everything else dims. That is the product's own
/// sentence — *you are not failing this, you never learned the thing under
/// it* — drawn rather than written, and it is the reason the map is worth
/// touching rather than only worth looking at.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/territory.dart';
import '../core/view.dart';
import '../design/cartography.dart';
import '../design/kit.dart' show Pip, drawScale, heatToken;
import '../design/lenses.dart';
import '../design/metrics.dart' show starHit;
import '../design/motion.dart';
import '../design/paper/glass.dart';
import '../design/paper/kit.dart';
import '../design/paper/pict.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/tokens.dart' show Temperature;
import '../design/zone.dart';
import '../sheets/concept.dart';
import '../shell/room.dart';
import '../shell/shell.dart';
import '../shell/target.dart';
import 'curious.dart' show CuriousDest, curiousTitle;

/// Which drawing of the world is on screen.
enum Lens {
  /// The plane, from above.
  terrain('Terrain'),

  /// The same world lifted off the page: points of light and the lines between
  /// them, turned by hand.
  stars('Stars');

  const Lens(this.label);

  /// The word on its pill.
  final String label;

  /// The other one.
  Lens get other => this == Lens.terrain ? Lens.stars : Lens.terrain;
}

/// The room's name, on the head of the map and of the list.
const String atlasTitle = 'Atlas';

/// The list and the map, as the head's choice (ADR-0207).
const List<(bool, String)> atlasViews = <(bool, String)>[
  (false, 'List'),
  (true, 'Map'),
];

/// The map, as a room opened from Path.
class Atlas extends StatefulWidget {
  const Atlas({super.key, required this.view, this.onList});

  /// Everything the core currently says.
  final CoreView view;

  /// Back to the list the Atlas opens on (ADR-0140). Null where the map stands
  /// alone, and then the head offers no choice of view.
  final VoidCallback? onList;

  @override
  State<Atlas> createState() => _AtlasState();
}

class _AtlasState extends State<Atlas> with SingleTickerProviderStateMixin {
  Lens _lens = Lens.terrain;

  /// Where the reader is standing. **Not `setState`** — the painters listen to
  /// this directly, so a pan at 120Hz moves a picture without rebuilding the
  /// title, the toolbar or the focus card.
  final ValueNotifier<MapCamera> _camera = ValueNotifier<MapCamera>(
    const MapCamera(),
  );

  late final Ticker _ticker;
  Duration _lastFrame = Duration.zero;

  /// Pixels per second, still being carried after the finger left.
  Offset _drift = Offset.zero;

  /// Radians per second of spin, likewise.
  double _spin = 0;

  /// Whether a finger is down. Ambient rotation never fights one.
  bool _held = false;

  /// The camera when the current gesture began, so a pinch scales from where it
  /// started rather than compounding every frame.
  MapCamera _atGestureStart = const MapCamera();
  Offset _focalAtStart = Offset.zero;
  Offset _worldUnderFocal = Offset.zero;

  Chart? _chart;
  Starfield? _model;
  Size _canvas = Size.zero;

  int? _selected;
  Uint8List _tie = Uint8List(0);

  /// What the selection stands directly on, and what stands directly on it.
  ///
  /// **Direct, not transitive.** These are what the callout offers as the next
  /// step, and a step has to be one step: the transitive closure of a
  /// mid-syllabus concept is forty names, which is a list rather than a path.
  List<int> _under = const <int>[];
  List<int> _over = const <int>[];

  /// Where the reader has been on the way here.
  ///
  /// **The whole point of the lens.** Opening a concept, stepping into one of
  /// its foundations, and stepping into *that* one's foundations is how
  /// somebody actually finds the thing they never learnt — and it is only worth
  /// doing if they can walk back out the way they came in.
  final List<int> _trail = <int>[];

  LabelCache? _labels;
  TerrainPainter? _terrain;
  StarPainter? _stars;

  Territory get _territory => widget.view.territory;

  @override
  void initState() {
    super.initState();
    // Created eagerly rather than lazily: `createTicker` looks up `TickerMode`,
    // and a lazy field first touched in `dispose` performs that lookup on a
    // deactivated element. A stopped ticker costs nothing.
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A screen elsewhere has asked for a concept. Consumed rather than read:
    // leaving it set would re-fly to it on every later visit.
    final ValueNotifier<String?>? target = MapTarget.of(context);
    final String? wanted = target?.value;
    if (wanted == null) return;
    final int? place = _territory.indexOf[wanted];
    // **After the frame, never during it.** This runs inside a build, and both
    // `setState` and touching the camera notifier here would mutate the tree
    // while it is being laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      target!.value = null;
      if (place != null) _select(place);
    });
  }

  @override
  void didUpdateWidget(Atlas old) {
    super.didUpdateWidget(old);
    // The world only changes when the content does, which is once per launch —
    // but identity is what says so, and rebuilding a 277-place layout on every
    // op would be a visible stall after every review.
    if (!identical(old.view.territory, widget.view.territory)) {
      _chart = null;
      _model = null;
      _selected = null;
      _trail.clear();
      _labels?.dispose();
      _labels = null;
    }
  }

  @override
  void dispose() {
    // A leaked ticker keeps the map turning after the screen is gone, and shows
    // up as battery drain nobody can reproduce.
    _ticker.dispose();
    _camera.dispose();
    _labels?.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // The world, built once
  // -------------------------------------------------------------------------

  Chart get _chartFor {
    return _chart ??= Cartography.chart(_territory);
  }

  Starfield get _modelFor {
    return _model ??= Cartography.stars(_territory, _chartFor);
  }

  /// Frames the whole world in the space actually available.
  ///
  /// **The canvas is the whole window and the clear space is not.** The head
  /// and the foot cover the top and the bottom, so fitting the world
  /// to the window put a third of it under the chrome and left a band of empty
  /// ground above. This fits to what is actually clear and then shifts the
  /// camera so the middle of the world sits in the middle of that band.
  ///
  /// Called when the canvas is measured and again when it changes shape — a
  /// rotation, a fold, a window resize. It sets the camera outright rather than
  /// animating: nothing has moved from the reader's point of view, the screen
  /// simply became a different shape.
  void _frame(Size size) {
    if (size.isEmpty) return;
    final Rect bounds = _home() ?? _chartFor.bounds;
    if (bounds.isEmpty) return;

    final double clearTop = _chromeTop;
    final double clearBottom = _chromeBottom;
    final double usable = math.max(
      size.height * 0.4,
      size.height - clearTop - clearBottom,
    );
    final double fit = math.min(
      size.width / bounds.width,
      usable / bounds.height,
    );
    // **Capped well above 1, or a small world cannot fill the screen.**
    //
    // This was 1.1, which is fine for the 338-concept world and wrong for a
    // nine-concept one: the fit it wants is about 1.4, so the whole roadmap
    // drew as a blob in the corner with the rest of the window empty. A reader
    // who picks a short roadmap is exactly the reader least able to tell that
    // from a broken screen.
    //
    // The `_home` floor is what stops this over-zooming in the other
    // direction — it never frames a rect smaller than about twenty places
    // across, so there is nothing here to protect against.
    final double zoom = (fit * 0.94).clamp(_minZoom, 2.4);

    // Where the clear band's middle is, relative to the middle of the canvas.
    final double drop = (clearTop - clearBottom) / 2;
    _camera.value = MapCamera(
      origin: bounds.center - Offset(0, drop / zoom),
      zoom: zoom,
      pitch: -0.18,
    );
  }

  /// The part of the world worth opening on: where the reader has actually
  /// been.
  ///
  /// **A map opens on where you are, not on the whole planet.** Framing all 277
  /// places at once put the entire syllabus on a phone at a quarter scale,
  /// where nothing is named, every pin is a speck and the picture is a texture
  /// rather than a place. Opening on the lit neighbourhood instead means the
  /// first thing on screen is *this reader's* corner of the world at a scale
  /// where the names are readable — and everything else is one pinch away,
  /// which is the direction the gesture already goes.
  ///
  /// Null on day one, when nothing is lit and the honest answer is the whole
  /// world: somebody who has been nowhere has no neighbourhood, and framing
  /// them onto an arbitrary corner would be the app pretending they had.
  Rect? _home() {
    final Territory t = _territory;
    final Chart chart = _chartFor;
    Rect? seen;
    int count = 0;
    for (final MapNode node in widget.view.nodes) {
      if (node.heat == Heat.unlit) continue;
      final int? at = t.indexOf[node.id];
      if (at == null) continue;
      count++;
      final Rect dot = Rect.fromCircle(center: chart.at(at), radius: 1);
      seen = seen == null ? dot : seen.expandToInclude(dot);
    }
    // One lit place is a point, not a neighbourhood, and framing to it would
    // zoom to the maximum on a single dot. Too early for a neighbourhood, the
    // map opens on the reader's **path** instead (ADR-0058) — the whole world
    // at arrival zoom was an unlabelled grey shape with one dot in it, which is
    // the first impression of this screen for everybody in their first week.
    if (seen == null || count < 2) return _path();
    // Room around it, and a generous floor on that room. A reader with three
    // lit places has a neighbourhood the size of a full stop, and framing to it
    // would open the map at maximum magnification on three dots with nothing
    // around them. The floor is about twenty places wide — near enough to read
    // the names, far enough that what is *next* is already on screen, which is
    // the whole reason to open here rather than on the whole world.
    return seen.inflate(math.max(250, math.max(seen.width, seen.height) * 0.6));
  }

  /// Where the roadmaps the reader follows lie, or null with none followed —
  /// and then the whole world is the honest opening.
  Rect? _path() {
    final Territory t = _territory;
    final Chart chart = _chartFor;
    Rect? path;
    for (final String exam in widget.view.today.exams) {
      for (final String id in t.syllabi[exam] ?? const <String>[]) {
        final int? at = t.indexOf[id];
        if (at == null) continue;
        final Rect dot = Rect.fromCircle(center: chart.at(at), radius: 1);
        path = path == null ? dot : path.expandToInclude(dot);
      }
    }
    // A little room past the outermost place, so the coastline is on screen
    // and the path reads as a region rather than as a crop.
    return path?.inflate(math.max(80, path.shortestSide * 0.12));
  }

  /// How much of the top and the bottom the chrome covers.
  ///
  /// Measured from the same numbers that lay it out rather than guessed, so it
  /// travels when the reader's text size does — at 200% the head's controls
  /// take a row of their own and a fixed inset would frame the world under
  /// it.
  double _chromeTop = 0;
  double _chromeBottom = 0;

  /// How far out the reader may pull back: far enough to see the whole world
  /// and no further, because past that the map is a smudge and the pinch has
  /// stopped being informative.
  static const double _minZoom = 0.16;
  static const double _maxZoom = 3.4;

  /// The size of the map's lettering, before the reader's text scale.
  static const double _lettering = 13;

  // -------------------------------------------------------------------------
  // Gestures
  // -------------------------------------------------------------------------

  void _onScaleStart(ScaleStartDetails d) {
    _held = true;
    _drift = Offset.zero;
    _spin = 0;
    _flight = 1;
    _atGestureStart = _camera.value;
    _focalAtStart = d.localFocalPoint;
    _worldUnderFocal = _screenToWorld(d.localFocalPoint, _atGestureStart);
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (_lens == Lens.terrain) {
      final double zoom = (_atGestureStart.zoom * d.scale).clamp(
        _minZoom,
        _maxZoom,
      );
      // The world point that was under the fingers stays under the fingers.
      // Anything else makes a pinch feel like the map is sliding away from the
      // gesture, which is the single most common way a pannable canvas feels
      // wrong and is almost never noticed as *this*.
      final Offset centre = Offset(_canvas.width / 2, _canvas.height / 2);
      final Offset origin =
          _worldUnderFocal - (d.localFocalPoint - centre) / zoom;
      _camera.value = _atGestureStart.copyWith(
        origin: _rubber(origin, zoom),
        zoom: zoom,
      );
    } else {
      final Offset moved = d.localFocalPoint - _focalAtStart;
      // A drag turns the field around whatever is in focus. Yaw is free — a
      // constellation has no front — and pitch is clamped short of the poles,
      // where the layers stack behind each other and the picture stops being
      // one. A flight cannot survive a finger, so it is abandoned here.
      _flight = 1;
      _camera.value = _atGestureStart.copyWith(
        yaw: _atGestureStart.yaw + moved.dx * 0.0075,
        pitch: (_atGestureStart.pitch - moved.dy * 0.005).clamp(-1.15, 1.15),
        zoom: (_atGestureStart.zoom * d.scale).clamp(0.55, 3.4),
      );
    }
  }

  void _onScaleEnd(ScaleEndDetails d) {
    _held = false;
    final Offset v = d.velocity.pixelsPerSecond;
    if (_lens == Lens.terrain) {
      _drift = v;
    } else {
      // A flick spins the structure. The sign matches the drag, because a model
      // that carried on in the opposite direction from the finger would read as
      // a bug rather than as momentum.
      _spin = v.dx * 0.0075;
    }
    _wake();
  }

  void _onTapUp(TapUpDetails d) {
    final List<({int place, Offset at, double r})> placed =
        (_lens == Lens.terrain ? _terrain?.placed : _stars?.placed) ??
        const <({int place, Offset at, double r})>[];

    int? best;
    double bestDistance = starHit * starHit;
    for (final ({int place, Offset at, double r}) spot in placed) {
      final double dx = spot.at.dx - d.localPosition.dx;
      final double dy = spot.at.dy - d.localPosition.dy;
      final double distance = dx * dx + dy * dy;
      // Nearest wins. A place draws at a few points and is touched at
      // twenty-two, and the gap is not slack: growing the drawing to meet the
      // finger would make the map lie about how well something is known.
      if (distance < bestDistance) {
        bestDistance = distance;
        best = spot.place;
      }
    }
    _select(best);
  }

  /// Brings a place into focus, or lets go of everything.
  ///
  /// [remember] is what separates a **step** from a **jump**: stepping into a
  /// neighbour from the callout pushes where you were onto the trail, so there
  /// is a way back; tapping a star somewhere else on the map is a new
  /// expedition and starts a fresh one.
  void _select(int? place, {bool remember = false}) {
    if (place == null) {
      if (_selected == null) return;
      setState(() {
        _selected = null;
        _tie = Uint8List(0);
        _under = const <int>[];
        _over = const <int>[];
        _trail.clear();
      });
      return;
    }
    if (place == _selected) {
      // A second tap on the same star opens everything about it. The first tap
      // said *what is this connected to*; the second says *tell me about it*,
      // and both are things a reader wants from the same dot.
      showConcept(context, _territory.places[place].id);
      return;
    }

    final ({List<int> over, List<int> under}) next = _neighbours(place);
    setState(() {
      if (remember && _selected != null) {
        _trail.add(_selected!);
      } else if (!remember) {
        _trail.clear();
      }
      _selected = place;
      _tie = _trace(place);
      _under = next.under;
      _over = next.over;
    });
    _flyTo(place);
  }

  /// Steps out of the current concept and back into the one before it.
  void _back() {
    if (_trail.isEmpty) return;
    final int previous = _trail.removeLast();
    final ({List<int> over, List<int> under}) next = _neighbours(previous);
    setState(() {
      _selected = previous;
      _tie = _trace(previous);
      _under = next.under;
      _over = next.over;
    });
    _flyTo(previous);
  }

  /// What a place stands directly on, and what stands directly on it.
  ///
  /// Sorted by id so the callout offers the same two lists in the same order
  /// every time — a panel whose rows move between visits cannot be learnt.
  ({List<int> under, List<int> over}) _neighbours(int place) {
    final Territory t = _territory;
    final List<int> under = <int>[];
    final List<int> over = <int>[];
    for (final Link l in t.links) {
      if (l.kind != LinkKind.requires) continue;
      if (l.to == place) under.add(l.from);
      if (l.from == place) over.add(l.to);
    }
    int byId(int a, int b) => t.places[a].id.compareTo(t.places[b].id);
    under.sort(byId);
    over.sort(byId);
    return (under: under, over: over);
  }

  // -------------------------------------------------------------------------
  // Flight
  // -------------------------------------------------------------------------

  /// How far through a flight the camera is, 0 to 1.
  double _flight = 1;
  MapCamera? _flightFrom;
  MapCamera? _flightTo;

  /// Moves the camera so [place] is the thing in focus.
  ///
  /// **The world comes to the reader, not the other way round.** Every step
  /// through the graph ends with the concept in the same spot on screen, with
  /// its panel in the same spot under it, so a chain of five steps is five
  /// readings of one layout rather than five hunts across a moving picture.
  ///
  /// It is a *flight* rather than a jump because the movement is the only thing
  /// that says the new concept is somewhere else in the same world — cut
  /// straight to it and the map might as well have been a list. It is
  /// system-driven, so it runs on the curve; nothing was being dragged, and a
  /// spring would invent physics that did not happen.
  void _flyTo(int place) {
    final MapCamera from = _camera.value;
    final MapCamera to;
    if (_lens == Lens.terrain) {
      final double zoom = math.max(from.zoom, 0.85).clamp(_minZoom, _maxZoom);
      to = from.copyWith(
        origin: _chartFor.at(place) - Offset(0, _drop / zoom),
        zoom: zoom,
      );
    } else {
      to = from.copyWith(focus: _modelFor.at(place));
    }

    if (_still) {
      // Keep the state change, drop the travel.
      _flight = 1;
      _camera.value = to;
      return;
    }
    _flightFrom = from;
    _flightTo = to;
    _flight = 0;
    _wake();
  }

  /// How far above the middle of the canvas the thing in focus sits.
  ///
  /// **A third of the way down the clear band, not the middle of it.** The
  /// callout is five or six rows tall when a concept has neighbours, so
  /// centring the star in the band puts it behind its own panel — the reader
  /// reads about a thing they cannot see. A third down leaves the star, its
  /// reticle, its name and the chain around it in clear air with the panel
  /// hanging below.
  double get _drop {
    final double height = _canvas.height;
    if (height <= 0) return (_chromeTop - _chromeBottom) / 2;
    final double band = math.max(
      height * 0.4,
      height - _chromeTop - _chromeBottom,
    );
    return _chromeTop + band * 0.3 - height / 2;
  }

  static MapCamera _between(MapCamera a, MapCamera b, double t) => MapCamera(
    origin: Offset.lerp(a.origin, b.origin, t) ?? b.origin,
    zoom: a.zoom + (b.zoom - a.zoom) * t,
    yaw: a.yaw + (b.yaw - a.yaw) * t,
    pitch: a.pitch + (b.pitch - a.pitch) * t,
    focus: (
      a.focus.$1 + (b.focus.$1 - a.focus.$1) * t,
      a.focus.$2 + (b.focus.$2 - a.focus.$2) * t,
      a.focus.$3 + (b.focus.$3 - a.focus.$3) * t,
    ),
  );

  /// Everything under a place and everything over it, breadth-first.
  ///
  /// Both directions, because the two answers are the two halves of what a
  /// person wants to know about a concept: what would I have to learn first,
  /// and what does learning this buy me.
  Uint8List _trace(int start) {
    final Territory t = _territory;
    final Uint8List tie = Uint8List(t.places.length);
    tie[start] = Tie.self;

    // An adjacency pass per selection rather than a stored index: it is one
    // walk over 274 links, it happens on a tap and never on a frame, and an
    // index would be a second copy of the graph to keep in step.
    for (final int direction in <int>[Tie.under, Tie.over]) {
      final List<int> queue = <int>[start];
      while (queue.isNotEmpty) {
        final int at = queue.removeLast();
        for (final Link l in t.links) {
          if (l.kind != LinkKind.requires) continue;
          final int from = direction == Tie.under ? l.to : l.from;
          final int to = direction == Tie.under ? l.from : l.to;
          if (from != at || tie[to] != Tie.none) continue;
          tie[to] = direction;
          queue.add(to);
        }
      }
    }
    return tie;
  }

  Offset _screenToWorld(Offset local, MapCamera cam) {
    final Offset centre = Offset(_canvas.width / 2, _canvas.height / 2);
    return cam.origin + (local - centre) / cam.zoom;
  }

  /// Resistance at the edge of the world.
  ///
  /// The map may be pulled past its coastline and comes back — the same
  /// rubber-band a scroll view has, for the same reason: a hard stop reads as a
  /// broken gesture, and a band reads as an edge.
  Offset _rubber(Offset origin, double zoom) {
    final Rect b = _chartFor.bounds;
    final double slackX = (_canvas.width / 2) / zoom;
    final double slackY = (_canvas.height / 2) / zoom;
    return Offset(
      _band(origin.dx, b.left + slackX * 0.35, b.right - slackX * 0.35),
      _band(origin.dy, b.top + slackY * 0.35, b.bottom - slackY * 0.35),
    );
  }

  static double _band(double value, double low, double high) {
    if (low > high) return (low + high) / 2;
    if (value < low) return low - (low - value) * 0.42;
    if (value > high) return high + (value - high) * 0.42;
    return value;
  }

  // -------------------------------------------------------------------------
  // The ticker: momentum, settling, and the slow turn
  // -------------------------------------------------------------------------

  void _wake() {
    if (!_ticker.isActive) {
      _lastFrame = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    if (_lastFrame == Duration.zero) {
      _lastFrame = elapsed;
      return;
    }
    final double dt = (elapsed - _lastFrame).inMicroseconds / 1e6;
    if (dt <= 0) return;

    // A flight owns the camera while it lasts. Nothing else may touch it, or
    // the terrain's settle pulls against the arrival and the last third of
    // every flight drifts.
    final bool live;
    if (_flight < 1) {
      _flight = math.min(1, _flight + dt / 0.46);
      _camera.value = _between(
        _flightFrom ?? _camera.value,
        _flightTo ?? _camera.value,
        ease.transform(_flight),
      );
      live = _flight < 1;
    } else {
      live = _lens == Lens.terrain ? _tickTerrain(dt) : _tickStars(dt);
    }
    if (!live) _ticker.stop();
    _lastFrame = elapsed;
  }

  bool _tickTerrain(double dt) {
    MapCamera cam = _camera.value;
    bool live = false;

    if (_drift.distanceSquared > 400) {
      cam = cam.copyWith(origin: cam.origin - _drift * dt / cam.zoom);
      // Exponential decay rather than a fixed subtraction, so the throw feels
      // the same whatever the frame rate — a per-frame decrement is a different
      // deceleration at 60Hz and at 120Hz.
      _drift *= math.exp(-4.2 * dt);
      live = true;
    } else {
      _drift = Offset.zero;
    }

    // Settle back inside the coastline. Only when nothing is being thrown, so a
    // fling past the edge is allowed to finish before it is pulled back.
    final Offset home = _rubber(cam.origin, cam.zoom);
    if (!_held && (home - cam.origin).distanceSquared > 0.04) {
      cam = cam.copyWith(
        origin:
            Offset.lerp(cam.origin, home, 1 - math.exp(-11 * dt)) ?? cam.origin,
      );
      live = true;
    }

    if (live) _camera.value = cam;
    return live;
  }

  /// How far through the entry turn the structure is, 0 to 1.
  ///
  /// **The helix does not rotate on its own, and that was a real decision.**
  /// A structure turning forever is a screensaver: it never stops where the
  /// reader wants to read, it makes a still screen impossible, and it is the
  /// exact shape of the toy `taste` warns about — delight that does not decay
  /// into efficiency becomes friction by the fourth use, which in a daily app
  /// is Thursday.
  ///
  /// What it does instead is arrive turning and come to rest. One swing, on the
  /// curve, because entering a lens is a system-driven change and there was no
  /// finger on it. After that the structure is exactly where it was left, and it
  /// only moves when a finger moves it.
  double _entry = 1;
  double _entryFrom = 0;
  double _entryTo = 0;

  bool _tickStars(double dt) {
    if (_held) return true;

    if (_spin.abs() > 0.004) {
      _camera.value = _camera.value.copyWith(
        yaw: _camera.value.yaw + _spin * dt,
      );
      // Exponential decay, so a throw slows the same way at 60Hz and 120Hz.
      _spin *= math.exp(-1.7 * dt);
      return true;
    }
    _spin = 0;

    if (_entry < 1) {
      _entry = math.min(1, _entry + dt / 0.72);
      _camera.value = _camera.value.copyWith(
        yaw: _entryFrom + (_entryTo - _entryFrom) * ease.transform(_entry),
      );
      return _entry < 1;
    }
    return false;
  }

  /// Puts the field in front, turning into place.
  ///
  /// Keeps whatever is selected in focus across the switch, so changing lens is
  /// a change of *drawing* and never a change of place — the reader is looking
  /// at the same concept from a different angle, which is the only reason to
  /// have two lenses at all.
  void _enterStars() {
    _spin = 0;
    _flight = 1;
    final int? held = _selected;
    final (double, double, double) focus = held == null
        ? _starHome()
        : _modelFor.at(held);

    // **The field is entered at an angle, and that is not decoration.** Height
    // is prerequisite depth, so looked at square-on the layers stack along the
    // line of sight and the third dimension carries nothing at all — the same
    // picture as the flat map, with the lines longer. Tilted, the layers
    // separate and the shape of the syllabus is on screen. The entry turn is
    // what shows that they are layers rather than scatter.
    const double rest = -0.28;
    const double from = -0.95;
    if (_still) {
      _entry = 1;
      _camera.value = MapCamera(zoom: 1, pitch: _tilt, yaw: rest, focus: focus);
      return;
    }
    _entry = 0;
    _entryFrom = from;
    _entryTo = rest;
    _camera.value = MapCamera(zoom: 1, pitch: _tilt, yaw: from, focus: focus);
    _wake();
  }

  /// How far the field is tilted at rest.
  static const double _tilt = -0.62;

  /// The middle of everything the reader has lit, in model space.
  ///
  /// The same argument as the terrain's `_home`: a field opens on where
  /// somebody has been, not on the origin of a coordinate system. Falls back to
  /// the middle of the world on day one, when there is nowhere to open on and
  /// pretending otherwise would be the app inventing a history.
  (double, double, double) _starHome() {
    final Starfield model = _modelFor;
    final Territory t = _territory;
    double x = 0;
    double y = 0;
    double z = 0;
    int count = 0;
    for (final MapNode node in widget.view.nodes) {
      if (node.heat == Heat.unlit) continue;
      final int? at = t.indexOf[node.id];
      if (at == null || at >= model.x.length) continue;
      x += model.x[at];
      y += model.y[at];
      z += model.z[at];
      count++;
    }
    if (count == 0) return (0.0, 0.0, 0.0);
    return (x / count, y / count, z / count);
  }

  bool _still = false;

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  /// Puts the other lens in front, keeping whatever is selected in focus.
  void _setLens(Lens lens) {
    if (lens == _lens) return;
    setState(() {
      _lens = lens;
      _spin = 0;
      _drift = Offset.zero;
      if (_lens == Lens.terrain) {
        _frame(_canvas);
        final int? held = _selected;
        if (held != null) _flyTo(held);
      } else {
        _enterStars();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Territory t = _territory;
    _still = reduced(context);

    final double width = MediaQuery.sizeOf(context).width;
    final double top = MediaQuery.paddingOf(context).top;
    final double bottom = MediaQuery.paddingOf(context).bottom;
    final double gutter = PaperSpace.gutterFor(width);
    final VoidCallback? onList = widget.onList;
    final List<String> lenses = <String>[
      for (final Lens lens in Lens.values) lens.label,
    ];
    final double trailing = onList == null
        ? 0
        : PaperChoice.rowWidth(context, <String>[
            for (final (bool _, String word) in atlasViews) word,
          ]);
    final double lensRow = PaperChoice.heightFor(
      context,
      lenses,
      width - 2 * gutter,
    );
    final double viewsRow = PaperChoice.heightFor(context, <String>[
      for (final (bool _, String word) in atlasViews) word,
    ], double.infinity);
    // **The head is measured, not guessed** (ADR-0207): the room's own rule
    // for when the choice of view steps under the title, at this reader's
    // size, so the world is framed below the head on the first frame.
    _chromeTop =
        top +
        RoomHead.heightFor(
          context,
          title: atlasTitle,
          trailingWidth: trailing,
          trailingHeight: viewsRow,
          belowHeight: lensRow,
        );
    // The door at the foot and its margin. **The navbar is already in
    // `paddingOf(context).bottom`** where a shell draws one.
    _chromeBottom =
        bottom + PaperSpace.s3 + _Foot.heightFor(context) + PaperSpace.s3;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double height = box.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: [
            // The canvas is full-bleed and runs under the head and the foot,
            // which is the whole reason they are glass - and it is **clipped
            // to its box** (ADR-0207): a painter given an infinite size draws
            // past it, and drew over the clock and through the head.
            Positioned.fill(
              child: ClipRect(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final Size size = constraints.biggest;
                    if (size != _canvas) {
                      _canvas = size;
                      // After the frame, never during it: setting the camera
                      // inside a build would mark the painter dirty while the
                      // tree is being laid out.
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _frame(size);
                      });
                    }
                    if (t.isEmpty) return const SizedBox.expand();
                    // **The canvas says what it is** (ADR-0140): a picture
                    // TalkBack cannot walk, so it names itself and points at
                    // the list, which reads every concept in order.
                    return Semantics(
                      label:
                          'Map of ${t.places.length} concepts. Choose List to '
                          'hear them one by one.',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onScaleStart: _onScaleStart,
                        onScaleUpdate: _onScaleUpdate,
                        onScaleEnd: _onScaleEnd,
                        onTapUp: _onTapUp,
                        child: RepaintBoundary(child: _canvasFor(context)),
                      ),
                    );
                  },
                ),
              ),
            ),

            // The panel, under whatever is in focus.
            //
            // **Anchored, not docked.** The star being read is always brought
            // to the same spot, so the panel can hang from a leader line
            // beneath it rather than sitting in a tray at the bottom of the
            // screen with no relationship to the thing it is about. That line
            // is the difference between a caption and a callout, and it is
            // what makes a chain of steps feel like moving through one place.
            Positioned(
              left: 0,
              right: 0,
              top: math.max(_chromeTop, height / 2 + _drop + 26),
              // **Just above the bar, the way Today's foot sits** (12pt).
              bottom: bottom + PaperSpace.s3,
              child: Measured(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints room) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          // **The leader takes what is left, and the panel is
                          // not flexible.** With both of them flexible they
                          // split the column evenly, the panel gets half the
                          // room it needs, and its header - the name, the
                          // temperature, the way back - is scrolled out of the
                          // viewport and stops being tappable.
                          if (_selected != null)
                            Expanded(
                              child: Center(
                                // **`height: double.infinity`**: a `SizedBox`
                                // given only a width, inside a `Center`, is
                                // laid out against loose constraints and drew
                                // nothing at all.
                                child: SizedBox(
                                  width: 1.5,
                                  height: double.infinity,
                                  child: ColoredBox(
                                    color: p.ink.withValues(alpha: 0.26),
                                  ),
                                ),
                              ),
                            )
                          else
                            const Expanded(child: SizedBox.shrink()),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: math.max(120, room.maxHeight * 0.88),
                            ),
                            child: SingleChildScrollView(
                              // **Not reversed.** A callout taller than the
                              // room it has must show its *head* - the
                              // temperature, the name - and let the steps be
                              // scrolled to.
                              physics: const BouncingScrollPhysics(),
                              child: AnimatedSwitcher(
                                // A cross-fade, not a slide: one slot saying
                                // two things, and neither is inside the other.
                                duration: travel(context, D.destination),
                                switchInCurve: ease,
                                switchOutCurve: ease,
                                child: _selected == null
                                    ? Align(
                                        key: const ValueKey<String>('foot'),
                                        alignment: Alignment.centerLeft,
                                        child: _Foot(
                                          onTap: () => ShellScope.of(
                                            context,
                                          ).pushSheet(CuriousDest.builder),
                                        ),
                                      )
                                    : _Callout(
                                        key: ValueKey<int>(_selected!),
                                        onClose: () => _select(null),
                                        view: widget.view,
                                        territory: t,
                                        place: _selected!,
                                        heat: _heatOf(t.places[_selected!].id),
                                        recall: _recallOf(
                                          t.places[_selected!].id,
                                        ),
                                        under: _under,
                                        over: _over,
                                        opens: _countOf(Tie.over),
                                        canGoBack: _trail.isNotEmpty,
                                        heatOfPlace: (int i) =>
                                            _heatOf(t.places[i].id),
                                        onStep: (int i) =>
                                            _select(i, remember: true),
                                        onBack: _back,
                                        onOpen: () => showConcept(
                                          context,
                                          t.places[_selected!].id,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),

            // **One head, the room's, on sharp glass** (ADR-0207): the back
            // arrow, the name and the choice of view, then the two lenses.
            // Glass always, because the map is always under it. Over the
            // status bar's inset, solid ground (I-86) - nothing there inside
            // a room, which has taken the inset already.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ColoredBox(
                    color: p.ground,
                    child: SizedBox(height: top),
                  ),
                  RoomHead(
                    title: atlasTitle,
                    onBack: RoomScope.backOf(context),
                    under: true,
                    trailing: onList == null
                        ? null
                        : PaperChoice<bool>(
                            options: atlasViews,
                            chosen: true,
                            heard: 'Atlas view',
                            onChoose: (bool map) {
                              if (!map) onList();
                            },
                          ),
                    trailingWidth: trailing,
                    trailingHeight: viewsRow,
                    below: PaperChoice<Lens>(
                      options: <(Lens, String)>[
                        for (final Lens lens in Lens.values) (lens, lens.label),
                      ],
                      chosen: _lens,
                      heard: 'Lens',
                      onChoose: _setLens,
                    ),
                    belowHeight: lensRow,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// What the core says about how well this is held, or null when it has never
  /// said anything. **Null is not zero** — a concept never met has nothing to
  /// have forgotten.
  double? _recallOf(String id) {
    for (final MapNode node in widget.view.nodes) {
      if (node.id == id) return node.recall;
    }
    return null;
  }

  int _countOf(int tie) {
    int n = 0;
    for (int i = 0; i < _tie.length; i++) {
      if (_tie[i] == tie) n++;
    }
    return n;
  }

  Heat _heatOf(String id) {
    for (final MapNode node in widget.view.nodes) {
      if (node.id == id) return node.heat;
    }
    return Heat.unlit;
  }

  /// The painter for the lens in front, rebuilt each frame the widget rebuilds
  /// — which is on a selection or a theme change, never on a pan.
  Widget _canvasFor(BuildContext context) {
    final Paper p = Paper.of(context);
    final Territory t = _territory;
    final double scale = MediaQuery.textScalerOf(context).scale(1);
    // **The paper's face, set small** (ADR-0207), as a printed map sets its
    // towns, in place of the instrument caption it was.
    final TextStyle style = PaperType.small.copyWith(
      fontSize: _lettering,
      color: p.inkSoft,
    );

    if (_labels == null || !_labels!.matches(style, scale)) {
      _labels?.dispose();
      _labels = LabelCache(
        style: style,
        // A region's name on a printed map is quieter and heavier than a
        // town's, which is how the eye reads them as two levels rather than as
        // one crowded list.
        districtStyle: PaperType.label.copyWith(
          fontSize: _lettering,
          color: p.inkFaint,
          letterSpacing: 0.4,
        ),
        scale: scale,
        titles: <String>[
          for (final Place place in t.places) widget.view.nameOf(place.id),
        ],
      );
    }

    // Temperatures, joined to the world by id. The core answers only what the
    // reader has touched; everything else is unlit, which is the honest default
    // and most of the map.
    final Uint8List heat = Uint8List(t.places.length);
    final Float32List recall = Float32List(t.places.length);
    for (final MapNode node in widget.view.nodes) {
      final int? at = t.indexOf[node.id];
      if (at == null) continue;
      heat[at] = heatToken(node.heat).index;
      recall[at] = node.recall;
    }

    // What the reader has saved or written about, per place (ADR-0090) -
    // the core's count, drawn as a mark, never as a number on the map.
    final Uint8List mine = Uint8List(t.places.length);
    for (final MapEntry<String, SourceCount> e in widget.view.sources.entries) {
      final int? at = t.indexOf[e.key];
      if (at != null && e.value.total > 0) mine[at] = 1;
    }

    final LensData data = LensData.of(
      context,
      territory: t,
      heat: heat,
      recall: recall,
      tie: _tie.length == t.places.length ? _tie : Uint8List(t.places.length),
      selected: _selected,
      labels: _labels!,
      mine: mine,
    );

    if (_lens == Lens.terrain) {
      _terrain = TerrainPainter(
        data: data,
        chart: _chartFor,
        camera: _camera,
        insetTop: _chromeTop,
        insetBottom: _chromeBottom,
      );
      _stars = null;
      return CustomPaint(painter: _terrain, size: Size.infinite);
    }
    _stars = StarPainter(
      data: data,
      model: _modelFor,
      camera: _camera,
      insetTop: _chromeTop,
      insetBottom: _chromeBottom,
    );
    _terrain = null;
    return CustomPaint(painter: _stars, size: Size.infinite);
  }
}

/// The door at the foot, while nothing is in focus: *How things work*, what
/// no syllabus claims (ADR-0207).
///
/// **Named as the room it opens is named.** It said *Curious* over *What no
/// syllabus claims* while the room it opened had been called *How things
/// work* since M6 - two names for one place.
///
/// **A glass capsule, because it floats** (ADR-0206): it is not about a
/// place, so it is not a callout, and it sits over a map that moves. Small,
/// at the left, so the map stays the thing on the screen.
class _Foot extends StatelessWidget {
  const _Foot({required this.onTap});

  final VoidCallback onTap;

  static TextStyle _style(Paper p) => PaperType.control.copyWith(
    color: p.ink,
    fontWeight: FontWeight.w600,
    fontVariations: const <FontVariation>[FontVariation('wght', 600)],
  );

  /// How tall it stands at the reader's size: 44, or its words and their
  /// padding.
  static double heightFor(BuildContext context) {
    final TextPainter words = TextPainter(
      text: TextSpan(text: curiousTitle, style: _style(Paper.of(context))),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final double height = math.max(44, words.height + 20);
    words.dispose();
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Semantics(
      button: true,
      label: curiousTitle,
      excludeSemantics: true,
      child: PaperPress(
        squish: true,
        button: false,
        onTap: onTap,
        child: PaperGlass(
          radius: PaperRadius.action,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      curiousTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _style(p),
                    ),
                  ),
                  const SizedBox(width: PaperSpace.s1),
                  PenView(PenMarks.chevron, size: 18, color: p.inkSoft),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The concept in focus, and the two steps out of it.
///
/// ## Why this is not a summary
///
/// The reference for this screen was somebody in a film turning a structure
/// over, opening a panel about one piece of it, and stepping from that panel
/// into the next piece. The panel is the half that makes it exploration rather
/// than sightseeing: it has to name the neighbours and it has to be possible to
/// *go* to one.
///
/// So the two lists are **steps, not information**. Each is one tap, and taking
/// it flies the map to that concept and opens its panel with the one you came
/// from on the trail behind you. Six taps in, `Back` walks out the way you came.
///
/// ## What it may claim
///
/// Everything on it is either the content graph — what stands on what, and how
/// many concepts open up — or a number the core answered. Recall is `null` for
/// somewhere never visited and is drawn as an absence rather than as `0%`,
/// because a concept never met has nothing to have forgotten. Every temperature
/// carries its word beside its colour (I-35).
///
/// ## A paper card (ADR-0207)
///
/// It was glass with a drop shadow and a white rim. It is read, so it is
/// paper: the sheet's colour, a hairline, the card's radius, no blur and no
/// shadow - and solid under Frosted too, because a frosted tile is a tile
/// and this is a page. One ink button opens everything about the concept.
class _Callout extends StatelessWidget {
  const _Callout({
    super.key,
    required this.view,
    required this.territory,
    required this.place,
    required this.heat,
    required this.recall,
    required this.under,
    required this.over,
    required this.opens,
    required this.canGoBack,
    required this.heatOfPlace,
    required this.onStep,
    required this.onBack,
    required this.onOpen,
    required this.onClose,
  });

  final CoreView view;
  final Territory territory;

  /// Index into [Territory.places].
  final int place;

  final Heat heat;

  /// Probability of recall now, or null when the core has never mentioned it.
  final double? recall;

  /// What it stands directly on.
  final List<int> under;

  /// What stands directly on it.
  final List<int> over;

  /// How many concepts open up in total — the transitive count, which is the
  /// honest measure of what learning this buys.
  final int opens;

  /// Whether there is a way back.
  final bool canGoBack;

  final Heat Function(int) heatOfPlace;
  final void Function(int) onStep;
  final VoidCallback onBack;
  final VoidCallback onOpen;

  /// Puts the panel away and lets go of the place. The same as a tap on
  /// empty map, which nobody guesses; this is the way that can be seen.
  final VoidCallback onClose;

  /// How many neighbours a list offers before it hands over to the full sheet.
  ///
  /// Three. A panel is a junction, not an index: past about this many the
  /// reader is choosing from a list rather than taking a step, and the concept
  /// sheet is already the place that shows everything.
  static const int _steps = 3;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Temperature t = heatToken(heat);
    final double pip = 8 * drawScale(context);

    // **A downward swipe puts it away**, as a sheet is put away. Flung, not
    // dragged: the panel does not follow the finger, so only a deliberate
    // throw closes it, and a slow drag inside its list still scrolls the list.
    return GestureDetector(
      onVerticalDragEnd: (DragEndDetails d) {
        if ((d.primaryVelocity ?? 0) > 320) onClose();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.sheet,
          borderRadius: BorderRadius.circular(PaperRadius.card),
          border: Border.all(color: p.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            PaperSpace.s4,
            PaperSpace.s1,
            PaperSpace.s1,
            PaperSpace.s4,
          ),
          // Stretched, so every child starts at the same left edge.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Pip(t, size: pip),
                  const SizedBox(width: PaperSpace.s2),
                  Expanded(
                    child: Text(
                      t.word,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PaperType.label.copyWith(color: p.inkSoft),
                    ),
                  ),
                  if (canGoBack) WordButton(label: 'Back', onTap: onBack),
                  WordButton(label: 'Close', onTap: onClose),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: PaperSpace.s3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        view.nameOf(territory.places[place].id),
                        style: PaperType.sheet.copyWith(color: p.ink),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _standing(),
                      style: PaperType.small.copyWith(color: p.inkSoft),
                    ),
                    if (under.isNotEmpty)
                      _Steps(
                        heading: 'Stands on',
                        places: under,
                        view: view,
                        territory: territory,
                        heatOfPlace: heatOfPlace,
                        onStep: onStep,
                        onMore: onOpen,
                      ),
                    if (over.isNotEmpty)
                      _Steps(
                        heading: 'Opens up',
                        places: over,
                        view: view,
                        territory: territory,
                        heatOfPlace: heatOfPlace,
                        onStep: onStep,
                        onMore: onOpen,
                      ),
                    const SizedBox(height: PaperSpace.s4),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InkButton(label: 'Open', onTap: onOpen),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Where the reader stands with it, in one line.
  ///
  /// **The absence is said plainly** rather than hedged into a zero. Somewhere
  /// with nothing behind it is the other fact worth stating: it is a place a
  /// beginner can actually start.
  String _standing() {
    final List<String> parts = <String>[];
    final double? r = recall;
    if (r != null) {
      parts.add('${(r * 100).round()}% recall');
    } else {
      parts.add('never opened');
    }
    if (under.isEmpty) parts.add('nothing comes first');
    if (opens > 0) parts.add(opens == 1 ? 'opens 1 more' : 'opens $opens more');
    return parts.join(' · ');
  }
}

/// One of the two lists of neighbours, capped, with a way to the rest: a
/// name over paper rows, each a step.
class _Steps extends StatelessWidget {
  const _Steps({
    required this.heading,
    required this.places,
    required this.view,
    required this.territory,
    required this.heatOfPlace,
    required this.onStep,
    required this.onMore,
  });

  final String heading;
  final List<int> places;
  final CoreView view;
  final Territory territory;
  final Heat Function(int) heatOfPlace;
  final void Function(int) onStep;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double pip = 6 * drawScale(context);
    final int shown = math.min(places.length, _Callout._steps);
    final bool more = places.length > shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: PaperSpace.s4),
          child: Semantics(
            header: true,
            child: Text(
              heading,
              style: PaperType.label.copyWith(color: p.inkSoft),
            ),
          ),
        ),
        for (int i = 0; i < shown; i++)
          PaperRow(
            title: view.nameOf(territory.places[places[i]].id),
            // The temperature as a dot and its word (I-35).
            sub: heatToken(heatOfPlace(places[i])).word,
            mark: Pip(heatToken(heatOfPlace(places[i])), size: pip),
            chevron: true,
            rule: i < shown - 1 || more,
            onTap: (_) => onStep(places[i]),
          ),
        if (more)
          PaperRow(
            title: '${places.length - shown} more',
            chevron: true,
            rule: false,
            onTap: (_) => onMore(),
          ),
      ],
    );
  }
}
