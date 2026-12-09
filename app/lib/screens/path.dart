/// Path: the syllabus as one route, with a horizon on it.
///
/// **The order is the argument, and it is the core's, not the screen's.** What
/// is slipping comes first — the product leads with what is about to be lost,
/// never a countdown and never a streak. Then what is ready, best first. Then
/// what is waiting. Every number here — the ordering, what unlocks what, what
/// blocks what — arrives already decided from `brain_roadmap`. This screen
/// sorts nothing and computes nothing.
///
/// ## What changed, and why
///
/// It was a slalom: the line swung 21pt left and right down the margin and the
/// stops alternated with it. The swing looked designed and **claimed nothing** —
/// a node's horizontal position carried no information at all, which is the
/// definition of decoration wearing the costume of a chart. It also cost the
/// screen its density, at 74pt a row, so nine concepts filled a phone.
///
/// So the line is now **dead straight**, and the two things it does carry are
/// real:
///
/// - **It changes character at the horizon.** Solid down through what is
///   slipping and what is ready; a faint dotted line from the first thing that
///   is waiting. The length of the solid part is *the route you can actually
///   walk today*, which is the single most useful thing this screen can show
///   and was previously invisible.
/// - **The core's three bands are the structure.** They were flattened into
///   chapters grouped by concept id, so a reader could not see where "you can
///   start this now" ended and "you cannot yet" began — and the chapter titles
///   were derived from ids, which was a stand-in for a name the content does not
///   carry. Both went. The bands are what the core actually decided.
///
/// **Colour is never the only signal** (I-35). A node's *form* carries its state
/// as well as its hue — filled, ringed, or a faint open circle — the subline
/// says it in words, and the band heading says it again. Convert the screen to
/// greyscale and the hierarchy survives.
///
/// ## On paper (M5, 8 Dec 2026)
///
/// Path stands on the paper as Today does (ADR-0191, ADR-0205): the same head
/// - a quiet line, then the screen's one line in the sentence face - and the
/// same gutter, labels and rows, with nothing on glass. The review is the
/// first thing under the head, as the redo drawing put it, because it is the
/// one thing on Path a reader comes to *do*. The only colour left is a
/// concept's temperature on the route.
///
/// The class is `PathScreen`, not `Path`, because `Path` is a painting type and
/// a screen that shadows it is a subtle import trap in every file that draws.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/life.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart'
    show bottomRoom, drawScale, heatToken, temperatureColour;
import '../design/lenses.dart' show MapMiniature;
import '../design/metrics.dart';
import '../design/paper/glass.dart' show TileBand, TileFace, paperFrosted;
import '../design/paper/kit.dart';
import '../design/paper/tile.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/tokens.dart' show Temperature;
import '../design/zone.dart';
import '../sheets/concept.dart';
import '../sheets/life.dart' show Choice, showLife;
import '../sheets/goals.dart';
import '../sheets/practice.dart';
import '../sheets/roadmaps.dart' show showRoadmaps;

/// The second destination. Arrives once an exam is chosen.
class PathScreen extends StatefulWidget {
  const PathScreen({
    super.key,
    required this.view,
    this.onOpenAtlas,
    this.onReview,
  });

  /// Begins the review (ADR-0159): Path holds the row for what is due.
  final VoidCallback? onReview;

  /// Everything the core currently says.
  final CoreView view;

  /// Opens the Atlas, which left the bar for this screen (ADR-0150). Absent
  /// in a photograph of Path standing on its own.
  final VoidCallback? onOpenAtlas;

  @override
  State<PathScreen> createState() => _PathScreenState();
}

class _PathScreenState extends State<PathScreen> {
  /// The one followed path the route is narrowed to, or null for all of them.
  ///
  /// **A view, not a decision.** It narrows which of the core's steps are drawn
  /// and never reorders them, and it is not remembered: the next visit shows
  /// the whole plan, which is the one the queue is actually built from.
  String? _only;

  CoreView get view => widget.view;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final MediaQueryData mq = MediaQuery.of(context);
    final double gutter = PaperSpace.gutterFor(
      math.min(mq.size.width, measure),
    );
    final RoadmapView roadmap = view.roadmap;
    final List<PathStanding> paths = roadmap.paths;
    // **One track per path, and chips to narrow, only for somebody following
    // more than one** (ADR-0055). On one path a track would repeat the readout
    // and a chip would narrow to everything.
    final bool several = paths.length >= 2;
    // A chip for a path no longer followed narrows to nothing, so it lapses.
    final String? only = paths.any((PathStanding s) => s.exam == _only)
        ? _only
        : null;
    final List<_Row> rows = _rows(
      roadmap,
      view,
      only: only,
      tag: several && only == null,
    );

    // **Today's head, so the two screens' lines sit at the same height**: a
    // quiet line, then the one line in the sentence face. On Path the quiet
    // line is what the route is towards - only when there is an exam or a
    // roadmap to name (ADR-0158): "Toward your exam" to a student with none
    // was not true - and its room is kept when there is none, so switching
    // between Today and Path never moves the title.
    final Widget head = Padding(
      padding: EdgeInsets.fromLTRB(gutter, mq.padding.top + 22, gutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 20),
            child: Text(
              roadmap.exams.isEmpty
                  ? ''
                  : roadmap.total > 0
                  ? '${_toward(roadmap)} · ${roadmap.total} concepts'
                  : _toward(roadmap),
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
          ),
          const SizedBox(height: 6),
          // **Today's sentence, on Path** (ADR-0206): where the route stands
          // in one line - the next step and what stands on it - and just
          // "Path" when there is nothing to say yet.
          Semantics(
            header: true,
            child: Text(
              _sentence(view),
              style: PaperType.say(context).copyWith(color: p.ink),
            ),
          ),
        ],
      ),
    );

    final Widget blocks = Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // **The next step, what is due and the exam, as tiles** (ADR-0206,
          // after ADR-0159): the one thing on Path a reader comes to do,
          // first, in Today's language.
          _Tiles(view: view, onReview: widget.onReview),
          // **From where you are to where you're going** (ADR-0159): a line
          // from what is held to the whole path, what is held, ready and
          // ahead, and the next thing to learn - and the Atlas under it,
          // which draws the same ground as a map (ADR-0150).
          if (roadmap.total > 0) _Horizon(view: view),
          if (widget.onOpenAtlas != null)
            Padding(
              padding: EdgeInsets.only(
                top: roadmap.total > 0 ? PaperSpace.s2 : PaperSpace.s5,
              ),
              child: _AtlasDoor(view: view, onTap: widget.onOpenAtlas!),
            ),
          // Practice towards a skill (ADR-0153): beside the syllabus, since
          // the hours are a path too.
          SkillsBlock(practice: view.practice),
          // **Goals, with a weekly check-in** (ADR-0167), where the Coming
          // card stood until they were built.
          GoalsBlock(goals: view.goals),
          // **The reader's courses** (ADR-0158): day one says they can be
          // changed "later, in Grow", and until then Grow did not show them.
          // Each opens Timetable, where they are kept.
          _Courses(courses: view.life.courses),
          if (several) ...<Widget>[
            const SizedBox(height: PaperSpace.s5),
            for (final PathStanding standing in paths)
              _Track(standing: standing, name: view.examName(standing.exam)),
            const SizedBox(height: PaperSpace.s1),
            _Chips(
              paths: paths,
              view: view,
              only: only,
              onPick: (String? exam) => setState(() => _only = exam),
            ),
          ],
          // **No exam or roadmap yet: the way to one** (ADR-0158), where a
          // sentence about scope stood.
          //
          // A reader whose days hold no study (ADR-0185) is not offered an
          // exam first.
          if (rows.isEmpty && roadmap.exams.isEmpty) ...<Widget>[
            const SizedBox(height: PaperSpace.s5),
            PaperLabel(
              view.start.notStudying ? 'A roadmap' : 'An exam or a roadmap',
              gutter: 0,
            ),
            PaperRow(
              title: view.start.notStudying
                  ? 'Add a roadmap'
                  : 'Add an exam or a roadmap',
              sub: view.start.notStudying
                  ? 'A career path or a subject - the route through it, in '
                        'order'
                  : 'GMAT, GRE, CAT, a career path - the route through it, '
                        'in order',
              subLines: 2,
              chevron: true,
              rule: false,
              onTap: (BuildContext row) => showRoadmaps(row, view),
            ),
          ] else if (rows.isEmpty) ...<Widget>[
            const SizedBox(height: PaperSpace.s5),
            Text(
              'The path fills in as concepts come into scope.',
              style: PaperType.body.copyWith(color: p.inkSoft),
            ),
          ],
        ],
      ),
    );

    return ColoredBox(
      color: p.ground,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Measured(
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomRoom(context)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    head,
                    blocks,
                    if (rows.isNotEmpty)
                      _Route(rows: rows, view: view, margin: gutter),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Which syllabus this route is of.
  String _toward(RoadmapView roadmap) {
    final List<String> names = roadmap.exams
        .map(view.examName)
        .toList(growable: false);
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

/// The reader's courses on Path (ADR-0158): each with the core's sentence
/// about its attendance, and Timetable behind every row, grown from it.
/// Absent with none.
class _Courses extends StatelessWidget {
  const _Courses({required this.courses});

  final List<CourseLine> courses;

  @override
  Widget build(BuildContext context) {
    if (courses.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: PaperSpace.s5),
        const PaperLabel('Your courses', gutter: 0),
        for (int i = 0; i < courses.length; i++)
          PaperRow(
            title: courses[i].name,
            sub: courses[i].attendance,
            subLines: 2,
            chevron: true,
            rule: i < courses.length - 1,
            onTap: (BuildContext row) => showLife(row),
          ),
      ],
    );
  }
}

/// One followed path's standing, as a ruler (ADR-0055).
///
/// One tick per concept it tests: held ones in the held temperature, the rest
/// of what has been touched in plain ink — touched is not one temperature — and
/// the untouched as the ruler's own marks. Two tracks under one readout say at
/// a glance which path is further along without ranking the reader against
/// anything but their own two plans.
class _Track extends StatelessWidget {
  const _Track({required this.standing, required this.name});

  final PathStanding standing;
  final String name;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final int held = standing.held.clamp(0, standing.total);
    final int touched = standing.lit.clamp(held, standing.total);
    return Padding(
      padding: const EdgeInsets.only(bottom: PaperSpace.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ExcludeSemantics(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PaperType.label.copyWith(color: p.inkSoft),
                  ),
                ),
                const SizedBox(width: PaperSpace.s3),
                Text(
                  '$held of ${standing.total}',
                  style: PaperType.time.copyWith(color: p.ink),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Ticks(
            lit: <Temperature?>[
              for (int i = 0; i < held; i++) Temperature.mastered,
              for (int i = held; i < touched; i++) null,
            ],
            total: standing.total,
            height: 10,
            label:
                '$name: $held of ${standing.total} learned, $touched started',
          ),
        ],
      ),
    );
  }
}

/// Chips that narrow the route to one followed path, or show all of them.
class _Chips extends StatelessWidget {
  const _Chips({
    required this.paths,
    required this.view,
    required this.only,
    required this.onPick,
  });

  final List<PathStanding> paths;
  final CoreView view;
  final String? only;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: PaperSpace.s2,
    runSpacing: PaperSpace.s2,
    children: <Widget>[
      Choice(
        label: paths.length == 2 ? 'Both' : 'All',
        on: only == null,
        onTap: () => onPick(null),
      ),
      for (final PathStanding s in paths)
        Choice(
          label: view.examName(s.exam),
          on: only == s.exam,
          onTap: () => onPick(s.exam),
        ),
    ],
  );
}

// ---------------------------------------------------------------------------
// The route, as a flat list of rows
// ---------------------------------------------------------------------------

/// One line down the screen: a band heading, or a stop on the route.
///
/// Flat rather than nested, and that is what makes the spine possible: the line
/// has to run continuously from the first stop to the last, past the headings
/// in between, and a list of sections would give each section its own painter
/// and its own broken line.
sealed class _Row {
  const _Row();
}

/// A band's name and how many are in it.
class _Band extends _Row {
  const _Band({required this.title, required this.count, required this.first});

  /// What the core's priority means, in words.
  final String title;

  /// How many stops are under it. The count is the honest part of a heading —
  /// it says how much route is left in this state.
  final int count;

  /// Whether this is the first band on the screen, which gets no gap above it.
  final bool first;
}

/// One node on the line.
class _Stop extends _Row {
  const _Stop({
    required this.entry,
    required this.title,
    required this.waiting,
    required this.subtitleFor,
  });

  final RoadmapEntry entry;
  final String title;

  /// The subline, worked out once when the row is built.
  ///
  /// **Held here rather than computed in the label widget**, because the layout
  /// has to know whether there is a second line *before* the widget exists — and
  /// two places deciding whether a row has a subtitle is two places that will
  /// eventually disagree, which draws as a row clipped by exactly one line.
  final String subtitleFor;

  /// It came from the roadmap's `blocked` list. Kept rather than inferred from
  /// `blockedBy`, because "waiting" is the core's classification and a concept
  /// with no listed blocker is still waiting if the core said so.
  final bool waiting;
}

/// The core's three bands, in the core's own order, with nothing regrouped.
///
/// **An empty band is absent, not shown empty.** A reader with nothing slipping
/// should not be told there is a slipping section with nothing in it — that is a
/// hole advertised, and the heading would be the only thing on the screen
/// implying they ought to have some.
List<_Row> _rows(
  RoadmapView roadmap,
  CoreView view, {
  String? only,
  bool tag = false,
}) {
  final List<_Row> rows = <_Row>[];

  void band(String title, List<RoadmapEntry> entries, {required bool waiting}) {
    // Narrowed to one path, the steps it does not need are left out — never
    // moved: the core's order is kept inside what remains.
    final List<RoadmapEntry> shown = <RoadmapEntry>[
      for (final RoadmapEntry e in entries)
        if (only == null || e.paths.contains(only)) e,
    ];
    if (shown.isEmpty) return;
    rows.add(_Band(title: title, count: shown.length, first: rows.isEmpty));
    for (final RoadmapEntry e in shown) {
      rows.add(
        _Stop(
          entry: e,
          title: view.nameOf(e.concept),
          waiting: waiting,
          subtitleFor: _subtitle(e, waiting: waiting, view: view, tag: tag),
        ),
      );
    }
  }

  // The wording is the band's meaning, not its name in the code. "Slipping
  // back" states what is happening; "Blocked" would state a fact about the
  // software, and "Locked" would be a paywall's word for a prerequisite.
  band('Slipping back', roadmap.slipping, waiting: false);
  band('Ready now', roadmap.ready, waiting: false);
  band('Waiting on something', roadmap.blocked, waiting: true);
  return rows;
}

// ---------------------------------------------------------------------------
// Layout
// ---------------------------------------------------------------------------

/// Where every row sits, and how wide its words may be.
///
/// **Laid out once and handed to both the painter and the labels**, so a dot and
/// the words beside it can never disagree about where they are.
class _Layout {
  const _Layout({
    required this.tops,
    required this.heights,
    required this.spine,
    required this.radius,
    required this.width,
    required this.height,
    required this.labelLeft,
    required this.numbers,
    required this.margin,
  });

  /// The screen's gutter: the numbers start at it and the words stop at it.
  final double margin;

  /// The width of the order-number column at the margin (ADR-0054). The spine
  /// sits just past it.
  final double numbers;

  /// One top edge per row.
  final List<double> tops;

  /// One height per row.
  final List<double> heights;

  /// The x the line runs down. **One number, and the whole reason the screen
  /// reads as a route rather than as a slalom.**
  final double spine;

  /// A node's radius at this text size.
  final double radius;

  final double width;
  final double height;

  /// Where the one text column starts. Clear of the spine, so a title never has
  /// the line running under it.
  final double labelLeft;

  /// Measures every row and stacks them.
  ///
  /// **The heights are measured, not assumed, and that is the whole reason this
  /// screen can be dense.** A fixed row height has to be tall enough for the
  /// worst case — a two-line title with a subline at 200% — so every short row
  /// pays for the longest one, and the screen goes back to being nine concepts
  /// on a phone. Measured, a one-line stop is one line tall and a wrapping one
  /// takes exactly what it needs.
  ///
  /// It is also the only version that cannot overflow. The first attempt used
  /// `56 * scale` and clipped a wrapped title by three pixels at 200% — caught
  /// by the camera, invisible to every assertion, and exactly the class of bug
  /// this project keeps a camera for.
  factory _Layout.lay({
    required List<_Row> rows,
    required double width,
    required double margin,
    required double scale,
    required TextScaler textScaler,
    required TextStyle title,
    required TextStyle caption,
    required TextStyle band,
  }) {
    final double radius = 5.5 * scale;
    // Each stop is numbered in a column of its own at the margin, so a reader
    // can say "I am on 12" and the spine moves right by exactly that column.
    final double numbers = 28 * scale;
    final double spine = margin + numbers + radius + 2 * scale;
    final double labelLeft = spine + radius + 16 * scale;
    final double column = math.max(80, width - margin - labelLeft);

    /// How tall [text] is in [style], wrapped to the label column.
    double tall(String text, TextStyle style, int maxLines) {
      if (text.isEmpty) return 0;
      final TextPainter painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: maxLines,
        ellipsis: '…',
        textScaler: textScaler,
      )..layout(maxWidth: column);
      final double height = painter.height;
      painter.dispose();
      return height;
    }

    // Air above and below the words. A stop is still at least a touch target
    // tall, because the whole row is the tap target and a 30pt row is not one.
    final double airStop = 18 * scale;
    final double gapBetween = 1;

    final List<double> tops = <double>[];
    final List<double> heights = <double>[];
    double y = 0;
    for (final _Row row in rows) {
      final double h = switch (row) {
        // A heading is one line plus the space that separates one band from the
        // one before it — and the first band needs no separating from a title.
        // A signpost needs air above it more than beside it: the gap is what
        // says a new stretch of route begins, and the first one has to clear
        // the screen's own title rather than crowd under it.
        // Its own words in its own style, up to two lines: measured as one
        // line of caption, "Ready now · 15" lost its count at 200% on a
        // small phone ("Ready now · ...").
        _Band(title: final String name, :final int count, :final bool first) =>
          tall(_BandLabel.words(name, count), band, 2) +
              (first ? 30 : 40) * scale,
        final _Stop stop => math.max(
          M.touch * scale,
          tall(stop.title, title, 2) +
              (stop.subtitleFor.isEmpty
                  ? 0
                  : gapBetween + tall('X', caption, 1)) +
              airStop,
        ),
      };
      tops.add(y);
      heights.add(h);
      y += h;
    }

    return _Layout(
      tops: tops,
      heights: heights,
      spine: spine,
      radius: radius,
      width: width,
      height: y,
      labelLeft: labelLeft,
      numbers: numbers,
      margin: margin,
    );
  }

  /// The centre of one stop's node.
  Offset centre(int i) => Offset(spine, tops[i] + heights[i] / 2);

  /// The box a row's words get. **The same column for every row**, so the titles
  /// and the headings stack in one straight edge.
  Rect box(int i) =>
      Rect.fromLTWH(labelLeft, tops[i], width - margin - labelLeft, heights[i]);
}

/// The line, the marks on it, and the words beside them.
class _Route extends StatelessWidget {
  const _Route({required this.rows, required this.view, required this.margin});

  final List<_Row> rows;
  final CoreView view;

  /// The screen's gutter, so the route's edge is the rows' edge above it.
  final double margin;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double scale = drawScale(context);
    // The one colour on Path: a concept's temperature (I-35).
    final Map<Temperature, Color> heat = <Temperature, Color>{
      for (final Temperature t in Temperature.values)
        t: temperatureColour(context, t),
    };

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final _Layout layout = _Layout.lay(
          rows: rows,
          width: c.maxWidth,
          margin: margin,
          scale: scale,
          // The exact styles the labels draw in, so the measurement and the
          // drawing cannot disagree.
          textScaler: MediaQuery.textScalerOf(context),
          title: _title.copyWith(color: p.ink),
          caption: PaperType.small.copyWith(color: p.inkFaint),
          band: _BandLabel.style,
        );
        // Stops numbered in route order, headings skipped.
        final List<(int, int)> numbered = <(int, int)>[];
        for (int i = 0, n = 0; i < rows.length; i++) {
          if (rows[i] is _Stop) numbered.add((i, ++n));
        }
        return SizedBox(
          height: layout.height,
          child: Stack(
            children: [
              // One painter for the whole route. A `RepaintBoundary` per node
              // would be dozens of layers for a picture that never animates,
              // and a painter per band would break the line at every heading —
              // which is the one thing the line must not do.
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _RoutePainter(
                      layout: layout,
                      rows: rows,
                      paper: p,
                      heat: heat,
                    ),
                  ),
                ),
              ),
              for (final (int i, int n) in numbered)
                Positioned(
                  left: margin,
                  top: layout.tops[i],
                  width: layout.numbers,
                  height: layout.heights[i],
                  child: Align(
                    alignment: Alignment.centerLeft,
                    // The row's own label already says where it is in words;
                    // the number is for the eye.
                    child: ExcludeSemantics(
                      child: Text(
                        '$n',
                        maxLines: 1,
                        softWrap: false,
                        style: PaperType.time.copyWith(color: p.inkFaint),
                      ),
                    ),
                  ),
                ),
              for (int i = 0; i < rows.length; i++)
                switch (rows[i]) {
                  _Band(:final String title, :final int count) =>
                    Positioned.fromRect(
                      rect: layout.box(i),
                      child: _BandLabel(title: title, count: count),
                    ),
                  final _Stop stop => Positioned.fromRect(
                    rect: layout.box(i),
                    child: _StopLabel(stop: stop, view: view),
                  ),
                },
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Painting
// ---------------------------------------------------------------------------

/// The line and the marks on it.
class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.layout,
    required this.rows,
    required this.paper,
    required this.heat,
  });

  final _Layout layout;
  final List<_Row> rows;
  final Paper paper;

  /// The four temperatures' colours, for the marks.
  final Map<Temperature, Color> heat;

  /// Cached rather than allocated per frame — the most common jank source in
  /// this kind of drawing, even for a picture that repaints rarely.
  late final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round
    ..color = paper.rule;
  late final Paint _fill = Paint()..style = PaintingStyle.fill;
  late final Paint _ring = Paint()..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    // Where the walkable route ends: the first thing that is waiting. Null when
    // nothing is blocked, and then the whole line is solid — which is a real
    // state and reads correctly without a special case.
    int? horizon;
    for (int i = 0; i < rows.length; i++) {
      final _Row row = rows[i];
      if (row is _Stop && row.waiting) {
        horizon = i;
        break;
      }
    }

    final List<int> stops = <int>[
      for (int i = 0; i < rows.length; i++)
        if (rows[i] is _Stop) i,
    ];
    if (stops.isEmpty) return;

    final double top = layout.centre(stops.first).dy;
    final double bottom = layout.centre(stops.last).dy;
    final double x = layout.spine;
    final double edge = horizon == null ? bottom : layout.tops[horizon] - 2;

    // **Solid to the horizon, dotted past it.** The solid length is the route
    // that can be walked today, and it is the one thing on this screen a reader
    // can read without looking at a single word.
    if (edge > top) {
      canvas.drawLine(Offset(x, top), Offset(x, math.min(edge, bottom)), _line);
    }
    if (horizon != null && bottom > edge) {
      _dotted(canvas, x, math.max(edge, top), bottom);
    }

    for (final int i in stops) {
      _mark(canvas, layout.centre(i), rows[i] as _Stop);
    }
  }

  /// The part of the route that is not walkable yet.
  ///
  /// Dots rather than a lighter solid line, because a lighter line is a line
  /// somebody has to compare against another line to read. A dotted line is
  /// unambiguous at a glance and survives greyscale, which a two-value grey
  /// does not.
  void _dotted(Canvas canvas, double x, double from, double to) {
    const double dot = 1.6;
    const double gap = 5.5;
    final Paint faint = Paint()
      ..style = PaintingStyle.fill
      ..color = paper.rule;
    for (double y = from; y <= to; y += dot + gap) {
      canvas.drawCircle(Offset(x, y), dot / 2 + 0.4, faint);
    }
  }

  /// A node's mark.
  ///
  /// **Form carries the state as well as colour** (I-35): held things are
  /// solid, met things are ringed, untouched things are a faint open circle, and
  /// something waiting on a prerequisite is drawn hollow on the ground colour so
  /// it reads as a gap in the line rather than a stop on it.
  void _mark(Canvas canvas, Offset at, _Stop stop) {
    final Temperature token = heatToken(stop.entry.heat);
    final Color colour = heat[token] ?? paper.inkFaint;
    final double r = layout.radius;

    // Punch the line out from under the mark so it does not show through a
    // hollow node.
    canvas.drawCircle(at, r + 3, _fill..color = paper.ground);

    switch (token) {
      case Temperature.mastered:
      case Temperature.encoded:
        canvas.drawCircle(at, r, _fill..color = colour);
      case Temperature.cooling:
        // Slipping: a ring with a core, so it reads as urgent at a glance and
        // still reads at all in greyscale.
        canvas.drawCircle(
          at,
          r,
          _ring
            ..color = colour
            ..strokeWidth = 2,
        );
        canvas.drawCircle(at, r * 0.42, _fill..color = colour);
      case Temperature.seen:
        canvas.drawCircle(
          at,
          r * 0.86,
          _ring
            ..color = colour
            ..strokeWidth = 2,
        );
      case Temperature.unlit:
        canvas.drawCircle(
          at,
          stop.waiting ? r * 0.7 : r * 0.62,
          _ring
            ..color = colour
            ..strokeWidth = stop.waiting ? 1.25 : 2,
        );
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.layout.height != layout.height ||
      old.paper.ground != paper.ground ||
      old.paper.ink != paper.ink ||
      old.rows.length != rows.length;
}

// ---------------------------------------------------------------------------
// Words
// ---------------------------------------------------------------------------

/// A band's heading.
///
/// A caption rather than a `Heading`, deliberately: the screen already has one
/// display-face title and three more would make four things competing to be
/// read first. These are signposts on a route, and a signpost is small.
class _BandLabel extends StatelessWidget {
  const _BandLabel({required this.title, required this.count});

  final String title;
  final int count;

  /// What it says, and the style it says it in - one place, so the route's
  /// measurement and the drawing cannot disagree.
  static String words(String title, int count) => '$title · $count';
  static final TextStyle style = PaperType.label;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: 10 * drawScale(context)),
        child: Text(
          words(title, count),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(color: p.inkSoft),
        ),
      ),
    );
  }
}

/// The words beside one node, and the whole row's tap target.
class _StopLabel extends StatelessWidget {
  const _StopLabel({required this.stop, required this.view});

  final _Stop stop;
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final String state = heatToken(stop.entry.heat).word;
    final String subtitle = stop.subtitleFor;

    return Semantics(
      button: true,
      // The state is in the label as well as the mark, because a screen reader
      // gets neither the colour nor the shape.
      label: '${stop.title}. $state. $subtitle',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Waiting concepts are tappable too. Nothing is drawn locked: a waiting
        // concept's sheet is exactly where a reader learns what it is waiting
        // on and goes to clear it.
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
                style: _title.copyWith(color: p.ink),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PaperType.small.copyWith(color: p.inkFaint),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The one thing worth saying about a stop that its mark does not say.
///
/// **Not "Unlocks 3" on every row.** Ten identical sublines is the wall this
/// screen was rebuilt to stop being, and a number that is 3 on nine rows out of
/// ten is not information — it is texture that happens to be made of digits. So
/// leverage is stated only where it is genuinely worth crossing the screen for,
/// and the band heading already says the rest.
///
/// Top-level rather than a method, because the *layout* needs to know whether a
/// row has a second line before any widget for that row exists.
String _subtitle(
  RoadmapEntry entry, {
  required bool waiting,
  required CoreView view,
  bool tag = false,
}) {
  final String need = _need(entry, waiting: waiting, view: view);
  if (!tag) return need;
  // **Which followed paths want this step** (ADR-0055) — "both" where they
  // all do, and the names where not. It changes what a step says, never where
  // it sits.
  final int followed = view.roadmap.paths.length;
  final List<String> wanting = entry.paths;
  final String which = wanting.isEmpty
      ? ''
      : wanting.length >= followed
      ? (followed == 2 ? 'Both' : 'All')
      : wanting.map(view.examName).join(' + ');
  if (which.isEmpty) return need;
  return need.isEmpty ? which : '$need · $which';
}

/// What a stop needs, or opens, in a phrase — or nothing.
String _need(
  RoadmapEntry entry, {
  required bool waiting,
  required CoreView view,
}) {
  if (waiting) {
    final List<String> names = entry.blockedBy
        .map(view.nameOf)
        .toList(growable: false);
    return switch (names.length) {
      0 => '',
      1 => 'Needs ${names.first}',
      _ => 'Needs ${names.first} +${names.length - 1}',
    };
  }
  // Five. Below that the number is noise on a screen where almost everything
  // opens two or three things; above it, the concept genuinely is a gateway and
  // a reader would want to know before choosing what to do next.
  // "Unlocks", not "Opens" (ADR-0158): what learning it leads to, said so a
  // student reads it without the map's vocabulary.
  if (entry.unlocks >= 5) return 'Unlocks ${entry.unlocks}';
  // **And otherwise nothing.** The first pass fell back to the syllabus weight,
  // which put "Core" on four consecutive rows — the same wall of identical
  // sublines in a different word. Most concepts in a syllabus are core; a label
  // almost everything carries distinguishes nothing, and the row is better as
  // one clean line. The band heading has already said these are all ready.
  return '';
}

/// A stop's title: a row's title, as every row on the paper has it.
final TextStyle _title = PaperType.body.copyWith(
  fontWeight: FontWeight.w500,
  fontVariations: const <FontVariation>[FontVariation('wght', 500)],
);

/// The way to the Atlas (ADR-0150): every concept as a map, which is how far
/// along the reader is drawn as a place rather than a route. Not a tab since
/// 5 Nov 2026: Ask has the Atlas's place in the bar.
///
/// **A tile holding the reader's own map, still, since ADR-0207.** It was a
/// plain row, and the owner could not see it: *"make atlas more viable ...
/// its not clearly visible and cool"* (9 Dec 2026). Now it is the picture of
/// where they have been, then the name, the line and an ink Open, on the
/// tile face every tile has. No count: the whole map's number beside the
/// path's own *41 concepts* would be two numbers for one word.
class _AtlasDoor extends StatelessWidget {
  const _AtlasDoor({required this.view, required this.onTap});

  final CoreView view;
  final VoidCallback onTap;

  /// How tall the picture stands. A picture, so it does not grow with the
  /// reader's text size; the words under it do.
  static const double _picture = 132;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    // **No picture without a world to draw** - before the content has
    // loaded there is nothing to show, and an empty frame reads as broken.
    final bool picture = !view.territory.isEmpty;
    return Semantics(
      container: true,
      button: true,
      label: 'Open the Atlas: every concept as a map',
      excludeSemantics: true,
      child: PaperPress(
        squish: true,
        button: false,
        onTap: onTap,
        child: TileBand(
          child: TileFace(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (picture)
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(PaperRadius.tile),
                    ),
                    child: SizedBox(
                      height: _picture,
                      child: MapMiniature(
                        territory: view.territory,
                        nodes: view.nodes,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(PaperSpace.tilePad),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Atlas',
                              maxLines: 1,
                              style: PaperType.body.copyWith(
                                color: p.ink,
                                fontSize: PaperSize.figureWords,
                                height: 1.25,
                                fontWeight: FontWeight.w600,
                                fontVariations: const <FontVariation>[
                                  FontVariation('wght', 600),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Every concept as a map',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: PaperType.small.copyWith(color: p.inkSoft),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: PaperSpace.s3),
                      InkButton(label: 'Open', onTap: onTap),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// From where you are to where you're going (ADR-0159): the line from what
/// is held to the whole path, then held, ready and ahead in words, and the
/// next concept to learn. Every number is the core's.
class _Horizon extends StatelessWidget {
  const _Horizon({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final RoadmapView roadmap = view.roadmap;
    final int total = roadmap.total;
    final int held = (roadmap.mastery * total).round().clamp(0, total);
    final int ready = roadmap.ready.length;
    final int ahead = math.max(0, total - held - ready);
    final TextStyle figureStyle = PaperType.sheet.copyWith(
      color: p.ink,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    final TextStyle wordStyle = PaperType.small.copyWith(color: p.inkSoft);
    // A figure on the sunk paper, as a sheet's boxes are (ADR-0198).
    // On frosted glass a faint ink, not the sunk paper, which reads as a
    // hole in the glass in dark (ADR-0206).
    final bool frosted = paperFrosted(context);
    BoxDecoration sunk() => BoxDecoration(
      color: frosted ? p.ink.withValues(alpha: 0.06) : p.sunk,
      borderRadius: BorderRadius.circular(PaperRadius.field),
    );
    Widget figure(int n, String word) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 12),
        decoration: sunk(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('$n', style: figureStyle),
            Text(word, style: wordStyle),
          ],
        ),
      ),
    );
    // **In one block** (ADR-0206): the line and its three figures on a
    // tile's face, as Today groups what belongs together.
    final Widget inside = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          label: '$held of $total learned',
          excludeSemantics: true,
          child: SizedBox(
            height: 28,
            child: CustomPaint(
              painter: _HorizonLine(
                held: total == 0 ? 0 : held / total,
                ready: total == 0 ? 0 : (held + ready) / total,
                ink: p.ink,
                track: p.rule,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        const SizedBox(height: PaperSpace.s1),
        // **A wrap, not a row** (ADR-0176): at 200% on a small phone the
        // two did not fit side by side, and the first was squeezed until it
        // broke mid-word ("1 hel / d"). Each keeps its words; the second
        // moves under the first when it must.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: PaperSpace.s3,
          runSpacing: 2,
          children: <Widget>[
            Text(
              'You · $held learned',
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
            Text(
              'The whole path · $total',
              style: PaperType.small.copyWith(color: p.inkFaint),
            ),
          ],
        ),
        const SizedBox(height: PaperSpace.s3),
        // One height for all three, the numbers on one line: "ready to
        // learn" wraps, and three boxes of different heights read as a
        // mistake. **Stacked when a word would not fit whole** (ADR-0176):
        // at 200% on a small phone a third of the row is narrower than
        // "learned", and the boxes broke words in half ("ahea / d").
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            final double box = (c.maxWidth - 2 * PaperSpace.s2) / 3;
            final TextScaler scaler = MediaQuery.textScalerOf(context);
            double widest = 0;
            for (final String w in <String>[
              'learned',
              'ready',
              'learn',
              'ahead',
            ]) {
              final TextPainter tp = TextPainter(
                text: TextSpan(text: w, style: wordStyle),
                textDirection: TextDirection.ltr,
                textScaler: scaler,
              )..layout();
              widest = math.max(widest, tp.width);
              tp.dispose();
            }
            if (widest + 26 <= box) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    figure(held, 'learned'),
                    const SizedBox(width: PaperSpace.s2),
                    figure(ready, 'ready to learn'),
                    const SizedBox(width: PaperSpace.s2),
                    figure(ahead, 'ahead'),
                  ],
                ),
              );
            }
            Widget line(int n, String word) => Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
              decoration: sunk(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text('$n', style: figureStyle),
                  const SizedBox(width: 10),
                  Expanded(child: Text(word, style: wordStyle)),
                ],
              ),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                line(held, 'learned'),
                const SizedBox(height: PaperSpace.s2),
                line(ready, 'ready to learn'),
                const SizedBox(height: PaperSpace.s2),
                line(ahead, 'ahead'),
              ],
            );
          },
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: PaperSpace.s5),
        const PaperLabel("From where you are to where you're going", gutter: 0),
        const SizedBox(height: PaperSpace.s3),
        // The next step is the first tile under the sentence now, so the
        // block does not say it twice.
        PaperBlock(
          pad: const EdgeInsets.all(PaperSpace.tilePad),
          child: inside,
        ),
      ],
    );
  }
}

/// The line from what is held to the whole path, in ink: solid to what is
/// held, a lighter stroke on to what is ready, dots for the rest.
class _HorizonLine extends CustomPainter {
  _HorizonLine({
    required this.held,
    required this.ready,
    required this.ink,
    required this.track,
  });

  final double held;
  final double ready;
  final Color ink;
  final Color track;

  late final Paint _dots = Paint()..color = track;
  late final Paint _ready = Paint()
    ..color = ink.withValues(alpha: 0.3)
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  late final Paint _held = Paint()
    ..color = ink
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  late final Paint _halo = Paint()..color = ink.withValues(alpha: 0.12);
  late final Paint _dot = Paint()..color = ink;
  late final Paint _end = Paint()
    ..color = track
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final double y = size.height / 2;
    const double inset = 8;
    final double w = size.width - inset * 2;
    for (double x = inset; x <= inset + w; x += 7) {
      canvas.drawCircle(Offset(x, y), 1, _dots);
    }
    final double h = inset + w * held;
    final double r = inset + w * ready;
    canvas.drawLine(Offset(h, y), Offset(r, y), _ready);
    canvas.drawLine(Offset(inset, y), Offset(h, y), _held);
    canvas.drawCircle(Offset(h, y), 13, _halo);
    canvas.drawCircle(Offset(h, y), 6, _dot);
    canvas.drawCircle(Offset(inset + w, y), 5, _end);
  }

  @override
  bool shouldRepaint(_HorizonLine old) =>
      old.held != held ||
      old.ready != ready ||
      old.ink != ink ||
      old.track != track;
}

/// Path's one sentence (ADR-0206): the next step and how much stands on
/// it, the cards due when nothing is ready, or the screen's name.
String _sentence(CoreView view) {
  final RoadmapView roadmap = view.roadmap;
  if (roadmap.ready.isNotEmpty) {
    final RoadmapEntry next = roadmap.ready.first;
    final String name = view.nameOf(next.concept);
    // Five, as a stop's line has it: below that "stand on it" is noise.
    return next.unlocks >= 5
        ? '$name next: ${next.unlocks} concepts stand on it.'
        : '$name is next.';
  }
  final int due = view.today.dueCards;
  if (due > 0) return '$due ${due == 1 ? 'card' : 'cards'} to review.';
  return 'Path';
}

/// The tiles under Path's sentence (ADR-0206): the next step on its own,
/// then what is due and the exam side by side where both fit. **The exam's
/// figure is its date, never a count of days** - a countdown grows more
/// frightening every morning whatever the reader does, and a date can be
/// checked (ADR-0029).
class _Tiles extends StatelessWidget {
  const _Tiles({required this.view, required this.onReview});

  final CoreView view;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final RoadmapView roadmap = view.roadmap;
    final RoadmapEntry? next = roadmap.ready.isEmpty
        ? null
        : roadmap.ready.first;
    final int due = view.today.dueCards;
    final List<PathStanding> dated = <PathStanding>[
      for (final PathStanding s in roadmap.paths)
        if (s.goal != null) s,
    ]..sort((PathStanding a, PathStanding b) => a.goal!.compareTo(b.goal!));
    final PathStanding? exam = dated.isEmpty ? null : dated.first;

    final List<Widget> pair = <Widget>[
      if (due > 0 && onReview != null)
        PaperTile(
          name: 'Review',
          figure: '$due ${due == 1 ? 'card' : 'cards'}',
          line: 'About ${view.today.dueMinutes} min',
          kind: p.fillStudy,
          action: TileAction(label: 'Start', onTap: (_) => onReview!()),
          onTap: (_) => onReview!(),
        ),
      if (exam != null)
        PaperTile(
          name: 'The exam',
          figure: _day(exam.goal!),
          line: view.examName(exam.exam),
          kind: p.fillDeadline,
        ),
    ];
    if (next == null && pair.isEmpty) return const SizedBox.shrink();
    final String why = next == null
        ? ''
        : _need(next, waiting: false, view: view);
    return Padding(
      padding: const EdgeInsets.only(top: PaperSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (next != null)
            PaperTiles(
              tiles: <Widget>[
                PaperTile(
                  name: 'Next',
                  figure: view.nameOf(next.concept),
                  words: true,
                  line: why.isEmpty ? 'Ready to learn' : why,
                  kind: p.fillStudy,
                  action: TileAction(
                    label: 'Open',
                    onTap: (BuildContext c) => showConcept(c, next.concept),
                  ),
                  onTap: (BuildContext c) => showConcept(c, next.concept),
                ),
              ],
            ),
          if (next != null && pair.isNotEmpty)
            const SizedBox(height: PaperSpace.tileGap),
          PaperTiles(tiles: pair),
        ],
      ),
    );
  }

  /// A date as a reader writes it: *24 Jan*.
  static String _day(DateTime d) {
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]}';
  }
}
