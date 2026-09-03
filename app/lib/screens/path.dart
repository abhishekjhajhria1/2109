/// Path: the syllabus as a route you can see the end of.
///
/// **The order is the argument, and it is the core's, not the screen's.** What
/// is slipping comes first — the product leads with what is about to be lost,
/// never a countdown and never a streak. Then what is ready, best first. Then
/// what is waiting. Every number here — the ordering, what unlocks what, what
/// blocks what — arrives already decided from `brain_roadmap`. This screen
/// sorts nothing and computes nothing.
///
/// ## Why a route rather than a list
///
/// It was three stacked lists of identical rows, and thirteen of them read as a
/// wall: same glyph, same shape, same subtitle, no sense of sequence. A syllabus
/// *is* a sequence, the core already knows the order, and a list threw that away.
///
/// So the concepts are strung along a line that winds down the screen, grouped
/// under the chapter they belong to. The line is not decoration: it is the order
/// the core handed over, drawn.
///
/// **Colour is never the only signal** (I-35). A node's *form* carries its state
/// as well as its hue — filled, ringed, or a faint open circle — and the subline
/// says it in words. Convert the screen to greyscale and the hierarchy survives.
///
/// The class is `PathScreen`, not `Path`, because `Path` is a painting type and
/// a screen that shadows it is a subtle import trap in every file that draws.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/concept.dart';
import 'arrival.dart' show examName;

/// The second destination. Arrives once an exam is chosen.
class PathScreen extends StatelessWidget {
  const PathScreen({super.key, required this.view});

  /// Everything the core currently says.
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final RoadmapView roadmap = view.roadmap;
    final List<_Chapter> chapters = _chapters(roadmap, view);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Measured(
            child: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.paddingOf(context).top + 12,
                bottom: bottomRoom(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: M.margin),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Path',
                          style: Typo.hero(context).copyWith(color: p.ink),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          // Which syllabus this route is of. Names the exam,
                          // not the reader — the exam is the one thing here the
                          // core did not have to word.
                          _toward(roadmap.exams),
                          style: Typo.body.copyWith(color: p.inkSoft),
                        ),
                        if (chapters.isEmpty) ...[
                          const SizedBox(height: 28),
                          Text(
                            'The path fills in as concepts come into scope.',
                            style: Typo.body.copyWith(color: p.inkSoft),
                          ),
                        ],
                      ],
                    ),
                  ),
                  for (final _Chapter chapter in chapters)
                    _ChapterRun(chapter: chapter, view: view),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// "Toward the GMAT", "Toward the GMAT and GRE", and so on. A plain join, in
  /// the exams' own order from the core.
  static String _toward(List<String> exams) {
    final List<String> names = exams.map(examName).toList(growable: false);
    final String list = switch (names.length) {
      0 => 'your exam',
      1 => names.first,
      2 => '${names.first} and ${names[1]}',
      _ => '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}',
    };
    // "Toward the GMAT" but "Toward System design": an acronym takes the
    // article and a name does not, and "Toward the System design" reads as a
    // string that was assembled rather than written.
    final bool acronym =
        names.length == 1 && names.first == names.first.toUpperCase();
    return acronym ? 'Toward the $list' : 'Toward $list';
  }
}

/// One stretch of the route: a heading and the concepts under it.
class _Chapter {
  const _Chapter({required this.title, required this.stops});

  final String title;
  final List<_Stop> stops;
}

/// One node on the line.
class _Stop {
  const _Stop({
    required this.entry,
    required this.title,
    required this.waiting,
  });

  final RoadmapEntry entry;
  final String title;

  /// It came from the roadmap's `blocked` list. Kept rather than inferred from
  /// `blockedBy`, because "waiting" is the core's classification and a concept
  /// with no listed blocker is still waiting if the core said so.
  final bool waiting;
}

/// Groups the core's three lists into chapters, **without reordering them.**
///
/// Slipping first, then ready, then waiting — the core's own priority — and a
/// chapter appears at the position of its first concept. So the route still
/// reads top-to-bottom as "this, then this", and the grouping only gives the
/// eye somewhere to rest.
///
/// **The chapter name is derived from the concept id**, which is a stand-in.
/// Ids are hierarchical (`quant/arithmetic/integers`), so the chapter is the
/// segment before the leaf. The right fix is a chapter in the content bundle
/// with a real title in the lexicon (ADR-0026); until then this formats an id
/// rather than inventing a name, which is the least-wrong version of a surface
/// wording something.
List<_Chapter> _chapters(RoadmapView roadmap, CoreView view) {
  final List<_Stop> stops = [
    for (final RoadmapEntry e in roadmap.slipping)
      _Stop(entry: e, title: view.nameOf(e.concept), waiting: false),
    for (final RoadmapEntry e in roadmap.ready)
      _Stop(entry: e, title: view.nameOf(e.concept), waiting: false),
    for (final RoadmapEntry e in roadmap.blocked)
      _Stop(entry: e, title: view.nameOf(e.concept), waiting: true),
  ];

  final Map<String, List<_Stop>> byChapter = <String, List<_Stop>>{};
  for (final _Stop s in stops) {
    byChapter.putIfAbsent(_chapterOf(s.entry.concept), () => <_Stop>[]).add(s);
  }
  return [
    for (final MapEntry<String, List<_Stop>> e in byChapter.entries)
      _Chapter(title: _chapterTitle(e.key), stops: e.value),
  ];
}

/// The id one level above the leaf, or the whole id when there is no level.
String _chapterOf(String conceptId) {
  final List<String> parts = conceptId.split('/');
  if (parts.length < 2) return conceptId;
  return parts.sublist(0, parts.length - 1).join('/');
}

/// `quant/arithmetic` → `Arithmetic`, `tech/hld` → `HLD`. Formatting, not
/// naming — see [_chapters].
///
/// **A leaf of four characters or fewer is an acronym**, and `Hld` is worse than
/// either `HLD` or a real title. It is a heuristic and it is here because the
/// chapter has no name of its own yet; when chapters carry titles in the content
/// bundle, this whole function goes.
String _chapterTitle(String chapterId) {
  final String leaf = chapterId.split('/').last.replaceAll('-', ' ');
  if (leaf.isEmpty) return chapterId;
  if (leaf.length <= 4 && !leaf.contains(' ')) return leaf.toUpperCase();
  return leaf[0].toUpperCase() + leaf.substring(1);
}

/// A chapter heading, then the line and its stops.
class _ChapterRun extends StatelessWidget {
  const _ChapterRun({required this.chapter, required this.view});

  final _Chapter chapter;
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double scale = drawScale(context);

    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The same `Heading` every other screen uses. One of everything: a
          // second heading treatment is a second voice, and the eye hears both.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: M.margin),
            child: Heading(chapter.title),
          ),
          SizedBox(height: 4 * scale),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final _Route route = _Route.lay(
                count: chapter.stops.length,
                width: c.maxWidth,
                scale: scale,
              );
              return SizedBox(
                height: route.height,
                child: Stack(
                  children: [
                    // The line itself, and the marks on it. One painter for the
                    // whole run: a `RepaintBoundary` per node would be dozens of
                    // layers for a picture that never animates.
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _RoutePainter(
                            route: route,
                            stops: chapter.stops,
                            palette: p,
                          ),
                        ),
                      ),
                    ),
                    for (int i = 0; i < chapter.stops.length; i++)
                      _StopLabel(
                        stop: chapter.stops[i],
                        view: view,
                        route: route,
                        index: i,
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Where every node in one chapter sits, and how wide its label may be.
///
/// **Laid out once and handed to both the painter and the labels**, so a dot and
/// the words beside it can never disagree about where they are.
class _Route {
  const _Route({
    required this.centres,
    required this.width,
    required this.height,
    required this.radius,
    required this.rowHeight,
    required this.labelLeft,
  });

  /// One stop per node, in order.
  ///
  /// **The line moves and the words do not.** The first version swung the curve
  /// across the whole width and mirrored each label to the far side of it, so
  /// the text alternated between left- and right-aligned all the way down.
  /// Every title began in a different place, the eye had nowhere to rest, and
  /// the screen read as busy however few things were on it.
  ///
  /// So the swing is a narrow spine down the left and every label sits in one
  /// left-aligned column beside it. The route still winds — that is the part
  /// worth having — and nothing crosses the words.
  factory _Route.lay({
    required int count,
    required double width,
    required double scale,
  }) {
    // Everything that sits beside text grows with the text, or at 200% the dot
    // is smaller than the word next to it.
    final double rowHeight = 74 * scale;
    final double radius = 6.5 * scale;
    // Narrow, and a fixed size rather than a fraction of the width: the spine
    // is a margin ornament, and on a tablet a proportional swing would stretch
    // it into a slalom.
    final double amplitude = 21 * scale;
    final double cx = M.margin + amplitude;
    return _Route(
      centres: [
        for (int i = 0; i < count; i++)
          Offset(
            cx + (i.isEven ? -amplitude : amplitude),
            rowHeight / 2 + i * rowHeight,
          ),
      ],
      width: width,
      height: rowHeight * count,
      radius: radius,
      rowHeight: rowHeight,
      labelLeft: cx + amplitude + 18 * scale,
    );
  }

  final List<Offset> centres;
  final double width;
  final double height;
  final double radius;
  final double rowHeight;

  /// Where the one text column starts. Clear of the spine's widest swing, so a
  /// title never has the line running under it.
  final double labelLeft;

  /// The box a node's words get. **The same column for every node**, so the
  /// titles stack in a straight edge and only the line weaves.
  Rect labelBox(int i) {
    final double top = centres[i].dy - rowHeight / 2;
    return Rect.fromLTRB(labelLeft, top, width - M.margin, top + rowHeight);
  }
}

/// The line and the marks on it.
class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.route,
    required this.stops,
    required this.palette,
  });

  final _Route route;
  final List<_Stop> stops;
  final Palette palette;

  /// Cached rather than allocated per frame — the most common jank source in
  /// this kind of drawing, even for a picture that repaints rarely.
  late final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round
    ..color = palette.rule;
  late final Paint _fill = Paint()..style = PaintingStyle.fill;
  late final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  @override
  void paint(Canvas canvas, Size size) {
    if (route.centres.isEmpty) return;
    canvas.drawPath(_ribbon(), _line);
    for (int i = 0; i < route.centres.length; i++) {
      _mark(canvas, route.centres[i], stops[i]);
    }
  }

  /// A smooth S between each pair of stops. The control points sit directly
  /// above and below their own node, which is what makes the curve leave and
  /// arrive vertically rather than cutting the corner.
  Path _ribbon() {
    final Path path = Path()
      ..moveTo(route.centres.first.dx, route.centres.first.dy);
    for (int i = 1; i < route.centres.length; i++) {
      final Offset a = route.centres[i - 1];
      final Offset b = route.centres[i];
      final double bend = (b.dy - a.dy) * 0.5;
      path.cubicTo(a.dx, a.dy + bend, b.dx, b.dy - bend, b.dx, b.dy);
    }
    return path;
  }

  /// A node's mark.
  ///
  /// **Form carries the state as well as colour** (I-35): held things are
  /// solid, met things are ringed, untouched things are a faint open circle, and
  /// something waiting on a prerequisite is drawn hollow on the ground colour so
  /// it reads as a gap in the line rather than a stop on it.
  void _mark(Canvas canvas, Offset at, _Stop stop) {
    final Temperature token = heatToken(stop.entry.heat);
    final Color colour = palette.of(token);
    final double r = route.radius;

    // Punch the line out from under the mark so the ribbon does not show
    // through a hollow node.
    canvas.drawCircle(at, r + 3, _fill..color = palette.ground);

    switch (token) {
      case Temperature.mastered:
      case Temperature.encoded:
        canvas.drawCircle(at, r, _fill..color = colour);
      case Temperature.cooling:
        // Slipping: a ring with a core, so it reads as urgent at a glance and
        // still reads at all in greyscale.
        canvas.drawCircle(at, r, _ring..color = colour);
        canvas.drawCircle(at, r * 0.42, _fill..color = colour);
      case Temperature.seen:
        canvas.drawCircle(at, r * 0.86, _ring..color = colour);
      case Temperature.unlit:
        canvas.drawCircle(
          at,
          stop.waiting ? r * 0.7 : r * 0.62,
          _ring
            ..color = colour
            ..strokeWidth = stop.waiting ? 1.25 : 2,
        );
    }
    // Reset, since the ring paint is shared across every node in the run.
    _ring.strokeWidth = 2;
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.route.height != route.height ||
      old.palette != palette ||
      old.stops.length != stops.length;
}

/// The words beside one node, and the whole row's tap target.
class _StopLabel extends StatelessWidget {
  const _StopLabel({
    required this.stop,
    required this.view,
    required this.route,
    required this.index,
  });

  final _Stop stop;
  final CoreView view;
  final _Route route;
  final int index;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Rect box = route.labelBox(index);
    final String state = heatToken(stop.entry.heat).word;
    final String subtitle = _subtitle();

    return Positioned.fromRect(
      rect: box,
      child: Semantics(
        button: true,
        // The state is in the label as well as the mark, because a screen
        // reader gets neither the colour nor the shape.
        label: '${stop.title}. $state. $subtitle',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Waiting concepts are tappable too. Nothing is drawn locked: a
          // waiting concept's sheet is exactly where a reader learns what it is
          // waiting on and goes to clear it.
          onTap: () => showConcept(context, stop.entry.concept),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stop.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Typo.row.copyWith(color: p.ink),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Typo.caption.copyWith(color: p.inkFaint),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _subtitle() {
    if (stop.waiting) {
      final List<String> names = stop.entry.blockedBy
          .map(view.nameOf)
          .toList(growable: false);
      return switch (names.length) {
        0 => 'Waiting',
        1 => 'Needs ${names.first}',
        _ => 'Needs ${names.first} +${names.length - 1}',
      };
    }
    // Lead with what learning it buys — the honest measure — and fall back to
    // its temperature word when it is a leaf that opens nothing.
    return stop.entry.unlocks > 0
        ? 'Unlocks ${stop.entry.unlocks}'
        : heatToken(stop.entry.heat).word;
  }
}
