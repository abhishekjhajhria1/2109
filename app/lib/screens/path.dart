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
/// The class is `PathScreen`, not `Path`, because `Path` is a painting type and
/// a screen that shadows it is a subtle import trap in every file that draws.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/life.dart';
import '../core/view.dart';
import '../design/atmosphere.dart';
import '../design/glyph.dart';
import '../design/hue.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/concept.dart';
import '../sheets/life.dart' show Act, showLife;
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
    final Palette p = Skin.of(context);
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

    return Stack(
      children: <Widget>[
        CustomScrollView(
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: M.margin,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // The title and the held count on one line where they
                            // fit, and the count under the title where they do
                            // not — at 200% on the narrow phone they do not.
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.end,
                              // A gap when they share the line: the narrower
                              // sentence face (ADR-0205) fits both at 200%,
                              // and they read as "Path1" without it.
                              spacing: 16,
                              runSpacing: 4,
                              children: [
                                Text(
                                  'Path',
                                  style: Typo.hero(
                                    context,
                                  ).copyWith(color: p.ink),
                                ),
                                if (roadmap.total > 0) _Held(roadmap: roadmap),
                              ],
                            ),
                            // What it is towards - only when there is an exam
                            // or a roadmap to name (ADR-0158): "Toward your
                            // exam" to a student with none was not true.
                            if (roadmap.exams.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 6),
                              Text(
                                _toward(roadmap),
                                style: Typo.body.copyWith(color: p.inkSoft),
                              ),
                            ],
                            // **The picture of the path** (ADR-0158): the
                            // landscape, the moon and what it holds, moved
                            // here from Today. A tap opens the Atlas.
                            // **From where you are to where you're going**
                            // (ADR-0159): a line from what is held to the
                            // whole path, what is held, ready and ahead,
                            // and the next thing to learn.
                            if (roadmap.total > 0) ...<Widget>[
                              const SizedBox(height: 16),
                              _Horizon(view: view, onOpen: widget.onOpenAtlas),
                            ],
                            // **What is due, one tap from here** (ADR-0159).
                            if (view.today.dueCards > 0 &&
                                widget.onReview != null) ...<Widget>[
                              const SizedBox(height: 10),
                              _ReviewRow(
                                cards: view.today.dueCards,
                                minutes: view.today.dueMinutes,
                                onBegin: widget.onReview!,
                              ),
                            ],
                            if (widget.onOpenAtlas != null)
                              _AtlasDoor(onTap: widget.onOpenAtlas!),
                            // **The reader's courses** (ADR-0158): day one
                            // says they can be changed "later, in Grow", and
                            // until now Grow did not show them. Each opens
                            // Timetable, where they are kept.
                            _Courses(courses: view.life.courses),
                            // Practice towards a skill (ADR-0153): beside
                            // the syllabus, since the hours are a path too.
                            SkillsBlock(practice: view.practice),
                            // **Goals, with a weekly check-in** (ADR-0167),
                            // where the Coming card stood until they were
                            // built.
                            GoalsBlock(goals: view.goals),
                            if (several) ...[
                              const SizedBox(height: 18),
                              for (final PathStanding standing in paths)
                                _Track(
                                  standing: standing,
                                  name: view.examName(standing.exam),
                                ),
                              const SizedBox(height: 8),
                              _Chips(
                                paths: paths,
                                view: view,
                                only: only,
                                onPick: (String? exam) =>
                                    setState(() => _only = exam),
                              ),
                            ],
                            // **No exam or roadmap yet: the way to one**
                            // (ADR-0158), where a sentence about scope stood.
                            //
                            // A reader whose days hold no study (ADR-0185)
                            // is not offered an exam first.
                            if (rows.isEmpty && roadmap.exams.isEmpty) ...[
                              const SizedBox(height: 28),
                              Heading(
                                view.start.notStudying
                                    ? 'A roadmap'
                                    : 'An exam or a roadmap',
                              ),
                              Frost(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 2,
                                ),
                                child: AppRow(
                                  flat: true,
                                  leading: HueTile(
                                    hue: Hue.indigo,
                                    glyph: Glyphs.path,
                                  ),
                                  title: view.start.notStudying
                                      ? 'Add a roadmap'
                                      : 'Add an exam or a roadmap',
                                  subtitle: view.start.notStudying
                                      ? 'A career path or a subject - the '
                                            'route through it, in order'
                                      : 'GMAT, GRE, CAT, a career path - the '
                                            'route through it, in order',
                                  subtitleLines: 2,
                                  onTap: () => showRoadmaps(context, view),
                                ),
                              ),
                            ] else if (rows.isEmpty) ...[
                              const SizedBox(height: 28),
                              Text(
                                'The path fills in as concepts come into scope.',
                                style: Typo.body.copyWith(color: p.inkSoft),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (rows.isNotEmpty) _Route(rows: rows, view: view),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Which syllabus this route is of.
  ///
  /// How long it is moved into [_Held], the readout beside the title
  /// (ADR-0054): the one figure on the screen, set where a figure is read at a
  /// glance rather than at the end of a sentence.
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

/// The reader's courses on Grow (ADR-0158): each with the core's sentence
/// about its attendance, and Timetable behind every row. Absent with none.
class _Courses extends StatelessWidget {
  const _Courses({required this.courses});

  final List<CourseLine> courses;

  @override
  Widget build(BuildContext context) {
    if (courses.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Heading('Your courses'),
          Frost(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Ledger(
              children: <Widget>[
                for (final CourseLine course in courses)
                  AppRow(
                    flat: true,
                    title: course.name,
                    subtitle: course.attendance,
                    subtitleLines: 2,
                    onTap: () => showLife(context),
                  ),
              ],
            ),
          ),
        ],
      ),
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
    final Palette p = Skin.of(context);
    final int held = standing.held.clamp(0, standing.total);
    final int touched = standing.lit.clamp(held, standing.total);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Typo.instrument.copyWith(color: p.inkSoft),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${padded(held)}/${padded(standing.total)}',
                  style: Typo.instrument.copyWith(color: p.ink),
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
    spacing: 6,
    runSpacing: 2,
    children: [
      _Chip(
        label: paths.length == 2 ? 'Both' : 'All',
        on: only == null,
        onTap: () => onPick(null),
      ),
      for (final PathStanding s in paths)
        _Chip(
          label: view.examName(s.exam),
          on: only == s.exam,
          onTap: () => onPick(s.exam),
        ),
    ],
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // The drawn chip is 32pt; the padding makes the target 44.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              // Chosen is ink, and the only filled mark on Path. Unchosen is an
              // outline, so the difference survives greyscale (I-35).
              color: on ? p.ink : null,
              borderRadius: BorderRadius.circular(R.chip),
              border: on ? null : Border.all(color: p.rule),
            ),
            child: Text(
              label,
              maxLines: 1,
              style: Typo.label.copyWith(color: on ? p.ground : p.inkSoft),
            ),
          ),
        ),
      ),
    );
  }
}

/// How much of the route is held, as a readout.
///
/// **Counts, never a percentage.** `mastery` is a fraction and it would set
/// beautifully as "23%" — which is a score, and this product refuses scores for
/// the same reason it refuses streaks and ranks: the moment a number can be
/// compared it becomes a thing to protect rather than a thing to read. "03 / 44
/// held" is the same fact and cannot be a leaderboard entry.
///
/// The scale matters on this screen specifically: a route with no length is a
/// list, and a reader eleven stops down a route has no idea whether that is
/// most of it or none of it. Monospaced, so the figure never makes the line
/// beside it jump as it changes.
class _Held extends StatelessWidget {
  const _Held({required this.roadmap});

  final RoadmapView roadmap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final int total = roadmap.total;
    final int held = (roadmap.mastery * total).round().clamp(0, total);
    // **Words a student reads, not an instrument's** (ADR-0158): "1 of 41
    // held", the count in the readout's face and the rest in sentence case,
    // where it was "01 / 41 HELD".
    return Semantics(
      label: '$held of $total learned',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: '$held',
              style: Typo.readout.copyWith(color: p.ink),
            ),
            TextSpan(
              text: ' of $total learned',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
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
  });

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
    required double scale,
    required TextScaler textScaler,
    required TextStyle title,
    required TextStyle caption,
  }) {
    final double radius = 5.5 * scale;
    // Each stop is numbered in a column of its own at the margin, so a reader
    // can say "I am on 12" and the spine moves right by exactly that column.
    final double numbers = 24 * scale;
    final double spine = M.margin + numbers + radius + 2 * scale;
    final double labelLeft = spine + radius + 16 * scale;
    final double column = math.max(80, width - M.margin - labelLeft);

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
        _Band(:final bool first) =>
          tall('X', caption, 1) + (first ? 30 : 40) * scale,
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
    );
  }

  /// The centre of one stop's node.
  Offset centre(int i) => Offset(spine, tops[i] + heights[i] / 2);

  /// The box a row's words get. **The same column for every row**, so the titles
  /// and the headings stack in one straight edge.
  Rect box(int i) => Rect.fromLTWH(
    labelLeft,
    tops[i],
    width - M.margin - labelLeft,
    heights[i],
  );
}

/// The line, the marks on it, and the words beside them.
class _Route extends StatelessWidget {
  const _Route({required this.rows, required this.view});

  final List<_Row> rows;
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double scale = drawScale(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final _Layout layout = _Layout.lay(
          rows: rows,
          width: c.maxWidth,
          scale: scale,
          // The exact styles the labels draw in, so the measurement and the
          // drawing cannot disagree.
          textScaler: MediaQuery.textScalerOf(context),
          title: Typo.row.copyWith(color: p.ink),
          caption: Typo.instrument.copyWith(color: p.inkFaint),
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
                      palette: p,
                    ),
                  ),
                ),
              ),
              for (final (int i, int n) in numbered)
                Positioned(
                  left: M.margin,
                  top: layout.tops[i],
                  width: layout.numbers,
                  height: layout.heights[i],
                  child: Align(
                    alignment: Alignment.centerLeft,
                    // The row's own label already says where it is in words;
                    // the number is for the eye.
                    child: ExcludeSemantics(
                      child: Text(
                        padded(n),
                        maxLines: 1,
                        softWrap: false,
                        style: Typo.instrument.copyWith(color: p.inkFaint),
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
    required this.palette,
  });

  final _Layout layout;
  final List<_Row> rows;
  final Palette palette;

  /// Cached rather than allocated per frame — the most common jank source in
  /// this kind of drawing, even for a picture that repaints rarely.
  late final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round
    ..color = palette.rule;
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
      ..color = palette.rule;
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
    final Color colour = palette.of(token);
    final double r = layout.radius;

    // Punch the line out from under the mark so it does not show through a
    // hollow node.
    canvas.drawCircle(at, r + 3, _fill..color = palette.ground);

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
      old.palette != palette ||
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

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: 10 * drawScale(context)),
        child: Text(
          '$title · $count',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Typo.section.copyWith(color: p.inkSoft),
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
    final Palette p = Skin.of(context);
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
                style: Typo.row.copyWith(color: p.ink),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 1),
                // In the instrument voice, like every other label on a
                // readout (ADR-0054). Drawn in capitals, announced as words.
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Typo.instrument.copyWith(color: p.inkFaint),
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

/// The way to the Atlas (ADR-0150): every concept as a map, which is how far
/// along the reader is drawn as a place rather than a route. A button, not a
/// tab, since 5 Nov 2026: Ask has the Atlas's place in the bar.
class _AtlasDoor extends StatelessWidget {
  const _AtlasDoor({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: 'Open the Atlas: every concept as a map',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        // The Atlas's own tile (ADR-0155), on a pane of
        // frost: a door with a colour and a name, not a line of blue text.
        child: Pressable(
          onTap: onTap,
          builder: (BuildContext context, bool down, Duration follow) =>
              AnimatedOpacity(
                opacity: down ? 0.7 : 1,
                duration: follow,
                child: Frost(
                  padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
                  child: Row(
                    children: <Widget>[
                      HueTile(hue: Hue.indigo, glyph: Glyphs.map, size: 40),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Open the Atlas',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: weighted(
                                Typo.body,
                                600,
                              ).copyWith(color: p.ink),
                            ),
                            Text(
                              'Every concept as a map',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Typo.sub.copyWith(color: p.inkSoft),
                            ),
                          ],
                        ),
                      ),
                      Glyph(
                        Glyphs.arrow,
                        size: 18 * drawScale(context),
                        color: p.inkSoft,
                      ),
                    ],
                  ),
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
  const _Horizon({required this.view, this.onOpen});

  final CoreView view;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final RoadmapView roadmap = view.roadmap;
    final int total = roadmap.total;
    final int held = (roadmap.mastery * total).round().clamp(0, total);
    final int ready = roadmap.ready.length;
    final int ahead = math.max(0, total - held - ready);
    final String? next = roadmap.ready.isEmpty
        ? null
        : view.nameOf(roadmap.ready.first.concept);
    Widget figure(int n, String word, {bool lead = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: lead ? p.accent.withValues(alpha: 0.10) : p.pane,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '$n',
              style: weighted(
                Typo.row,
                600,
              ).copyWith(color: p.ink, fontSize: 20),
            ),
            Text(word, style: Typo.caption.copyWith(color: p.inkSoft)),
          ],
        ),
      ),
    );
    return Frost(
      strong: true,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            "From where you are to where you're going",
            style: Typo.title(context).copyWith(color: p.ink),
          ),
          const SizedBox(height: 14),
          Semantics(
            label: '$held of $total learned',
            excludeSemantics: true,
            child: SizedBox(
              height: 28,
              child: CustomPaint(
                painter: _HorizonLine(
                  held: total == 0 ? 0 : held / total,
                  ready: total == 0 ? 0 : (held + ready) / total,
                  accent: p.accent,
                  track: p.inkFaint.withValues(alpha: 0.4),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          const SizedBox(height: 4),
          // **A wrap, not a row** (ADR-0176): at 200% on a small phone the
          // two did not fit side by side, and the first was squeezed until it
          // broke mid-word ("1 hel / d"). Each keeps its words; the second
          // moves under the first when it must.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 2,
            children: <Widget>[
              Text(
                'You · $held learned',
                style: Typo.caption.copyWith(color: p.inkFaint),
              ),
              Text(
                'The whole path · $total',
                style: Typo.caption.copyWith(color: p.inkFaint),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // One height for all three, the numbers on one line: "ready to
          // learn" wraps, and three boxes of different heights read as a
          // mistake. **Stacked when a word would not fit whole** (ADR-0176):
          // at 200% on a small phone a third of the card is narrower than
          // "learned", and the boxes broke words in half ("ahea / d").
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final double box = (c.maxWidth - 16) / 3;
              final TextStyle style = Typo.caption.copyWith(color: p.inkSoft);
              final TextScaler scaler = MediaQuery.textScalerOf(context);
              double widest = 0;
              for (final String w in <String>[
                'learned',
                'ready',
                'learn',
                'ahead',
              ]) {
                final TextPainter tp = TextPainter(
                  text: TextSpan(text: w, style: style),
                  textDirection: TextDirection.ltr,
                  textScaler: scaler,
                )..layout();
                widest = math.max(widest, tp.width);
                tp.dispose();
              }
              if (widest + 24 <= box) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      figure(held, 'learned', lead: true),
                      const SizedBox(width: 8),
                      figure(ready, 'ready to learn'),
                      const SizedBox(width: 8),
                      figure(ahead, 'ahead'),
                    ],
                  ),
                );
              }
              Widget line(int n, String word, {bool lead = false}) => Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: lead ? p.accent.withValues(alpha: 0.10) : p.pane,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Text(
                      '$n',
                      style: weighted(
                        Typo.row,
                        600,
                      ).copyWith(color: p.ink, fontSize: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(word, style: style)),
                  ],
                ),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  line(held, 'learned', lead: true),
                  const SizedBox(height: 8),
                  line(ready, 'ready to learn'),
                  const SizedBox(height: 8),
                  line(ahead, 'ahead'),
                ],
              );
            },
          ),
          if (next != null) ...<Widget>[
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(
                          text: 'Next to learn: ',
                          style: Typo.body.copyWith(color: p.inkSoft),
                        ),
                        TextSpan(
                          text: next,
                          style: weighted(
                            Typo.body,
                            550,
                          ).copyWith(color: p.ink),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HorizonLine extends CustomPainter {
  _HorizonLine({
    required this.held,
    required this.ready,
    required this.accent,
    required this.track,
  });

  final double held;
  final double ready;
  final Color accent;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final double y = size.height / 2;
    const double inset = 8;
    final double w = size.width - inset * 2;
    final Paint dots = Paint()..color = track;
    for (double x = inset; x <= inset + w; x += 7) {
      canvas.drawCircle(Offset(x, y), 1, dots);
    }
    final double h = inset + w * held;
    final double r = inset + w * ready;
    canvas.drawLine(
      Offset(h, y),
      Offset(r, y),
      Paint()
        ..color = accent.withValues(alpha: 0.35)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(inset, y),
      Offset(h, y),
      Paint()
        ..color = accent
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(h, y),
      13,
      Paint()..color = accent.withValues(alpha: 0.16),
    );
    canvas.drawCircle(Offset(h, y), 6, Paint()..color = accent);
    canvas.drawCircle(
      Offset(inset + w, y),
      5,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_HorizonLine old) =>
      old.held != held || old.ready != ready || old.accent != accent;
}

/// What is due, with the one filled button on Path (ADR-0159).
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({
    required this.cards,
    required this.minutes,
    required this.onBegin,
  });

  final int cards;
  final int minutes;
  final VoidCallback onBegin;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Frost(
      padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$cards ${cards == 1 ? 'card' : 'cards'} ready',
                  style: Typo.row.copyWith(color: p.ink),
                ),
                Text(
                  'About $minutes min',
                  style: Typo.sub.copyWith(color: p.inkFaint),
                ),
              ],
            ),
          ),
          Act(label: 'Begin review', onTap: onBegin, main: true),
        ],
      ),
    );
  }
}

/// Something decided and not built, said quietly where it will live.
