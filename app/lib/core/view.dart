/// Everything the core currently answers, and the one path that refreshes it.
///
/// **A screen never patches its own state.** After any op, [CoreHost.act] runs
/// exactly one `_reread`, which refreshes every projection from the core. A
/// surface that patches its own state is a surface holding an opinion, and it
/// will disagree with the core inside a week — usually about a count, quietly,
/// on one screen.
///
/// **Nothing here is ever on the path to a working screen.** Opening the core
/// and loading content happen after the first frame; a failure becomes a line
/// the reader can be shown, never a crash and never a blank app.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'answers.dart';
import 'brain.dart';
import 'updates.dart';

/// Every content bundle the app ships, as one.
///
/// **`brain_load_content` replaces rather than merges** — it builds a fresh
/// graph, lexicon, deck and syllabus set from what it is given, so calling it
/// twice would leave only the second bundle. Until the core grows a merge, the
/// bundles are concatenated here.
///
/// This is deliberately *only* concatenation: four arrays joined, no rule
/// applied to any of them. Nothing decides which concepts exist, what requires
/// what, or which exam covers which — the core does all of that from the
/// combined result, exactly as it would from one file. Ids are namespaced by
/// prefix (`quant/…`, `tech/…`) so nothing collides.
///
/// When there are more than a handful of these, merging belongs in the core
/// behind one call, and this goes away.
class _Bundles {
  const _Bundles({required this.json, required this.examNames});

  /// Every bundle as one, for `brain_load_content`.
  final String json;

  /// Exam id to display name, read out of the same files.
  final Map<String, String> examNames;
}

Future<_Bundles> _bundledContent([ContentCache? cache]) async {
  const List<String> bundles = [
    'content/gmat-quant.json',
    'content/tech-roles.json',
    'content/roadmaps.json',
    // **No exam overlay of its own**, deliberately: `world/…` concepts are in
    // every graph and in nobody's syllabus, which is exactly what makes them
    // the curious half rather than the assigned half. Reading one still lights
    // it, so it appears on the map beside everything else.
    'content/curious.json',
    // Twelve roadmaps for things people want to learn that are neither an exam
    // nor a job title - a language, a platform, statistics, money, writing.
    'content/study.json',
  ];

  final List<Object?> concepts = [];
  final List<Object?> edges = [];
  final List<Object?> cards = [];
  final List<Object?> exams = [];
  int format = 1;

  // Anything the server has sent supersedes the copy that shipped, file by
  // file — so a corrected `gmat-quant.json` replaces only itself and the rest
  // stay as built. A bundle the server has and this build does not is taken
  // too, which is how a new roadmap arrives without an app store review.
  final Map<String, String> cached = <String, String>{};
  if (cache != null) {
    for (final String name in cache.names()) {
      final String? body = cache.read(name);
      if (body != null) cached['content/$name'] = body;
    }
  }
  final List<String> paths = <String>[
    ...bundles,
    ...cached.keys.where((String p) => !bundles.contains(p)),
  ];

  for (final String path in paths) {
    final Object? parsed = jsonDecode(
      cached[path] ?? await rootBundle.loadString(path),
    );
    if (parsed is! Map<String, dynamic>) {
      throw StateError('$path is not a content bundle');
    }
    format = math.max(format, (parsed['format'] as num?)?.toInt() ?? 1);
    concepts.addAll((parsed['concepts'] as List?) ?? const []);
    edges.addAll((parsed['edges'] as List?) ?? const []);
    cards.addAll((parsed['cards'] as List?) ?? const []);
    exams.addAll((parsed['exams'] as List?) ?? const []);
  }

  // **The names come from the content, not from a switch on the surface.**
  // `ExamDto` in `crates/wire` ignores `name` on purpose - the core renders
  // nothing, and a display name it only carried around would be a second source
  // of truth. Its comment says the surface reads names out of this same file,
  // and this is where that finally happens. A hardcoded map on the surface was
  // why every roadmap added after it was written appeared as its own id,
  // SHOUTING.
  final Map<String, String> examNames = <String, String>{};
  for (final Object? exam in exams) {
    if (exam is! Map<String, dynamic>) continue;
    final String id = (exam['id'] as String?) ?? '';
    final String name = (exam['name'] as String?) ?? '';
    if (id.isNotEmpty && name.isNotEmpty) examNames[id] = name;
  }

  return _Bundles(
    json: jsonEncode(<String, Object?>{
      'format': format,
      'about':
          'Every bundle this build ships, concatenated. See _bundledContent.',
      'concepts': concepts,
      'edges': edges,
      'cards': cards,
      'exams': exams,
    }),
    examNames: examNames,
  );
}

/// One snapshot of what the core says. Immutable; replaced whole on a reread.
@immutable
class CoreView {
  const CoreView({
    required this.today,
    required this.exams,
    required this.nodes,
    required this.roadmap,
    required this.ladder,
    required this.titles,
    required this.routine,
    required this.kept,
    required this.opCount,
    required this.library,
    required this.examNames,
  });

  /// Today's answer.
  final TodayView today;

  /// The exams the content knows.
  final List<ExamStanding> exams;

  /// Every concept this reader has touched.
  final List<MapNode> nodes;

  /// What to study next.
  final RoadmapView roadmap;

  /// The disclosure ladder, as the core holds it.
  final List<LadderRung> ladder;

  /// Concept id to title, from the core's lexicon (ADR-0026).
  final Map<String, String> titles;

  /// When the reader said they mean to work.
  final RoutineView routine;

  /// What that routine came to. **Null when nothing was ever promised**, and
  /// the surface must draw that absence rather than zeroes — see ADR-0035.
  final KeptView? kept;

  /// Everything saved, by where it sits in the queue.
  final LibraryView library;

  /// Exam id to display name, from the content bundles.
  final Map<String, String> examNames;

  /// What an exam is called.
  ///
  /// Falls back to the id rather than to a name assembled from it, for the same
  /// reason [nameOf] does: an id on screen is obviously a missing name, and
  /// `BACKEND` is not.
  String examName(String examId) => examNames[examId] ?? examId;

  /// How many ops are in the log.
  ///
  /// **Part of the snapshot, not read live.** It used to be fetched straight off
  /// the handle inside the backup row, which registered no dependency on the
  /// core — and since that row was a `const` widget, Flutter reused the same
  /// canonicalised instance and never rebuilt it. The count froze at whatever it
  /// was when the screen was first drawn, so a reader who had done twenty things
  /// was told their backup held one.
  final int opCount;

  /// What a concept is called.
  ///
  /// Falls back to the id rather than to a name assembled from it: an id on
  /// screen is obviously a missing title, and "Factors multiples" is not.
  String nameOf(String conceptId) => titles[conceptId] ?? conceptId;

  /// Which peers belong in the navbar right now.
  ///
  /// **Map is not in the list until it arrives** (rung 4, ten concepts lit). A
  /// feature that has not arrived is not in the widget tree at all — there is no
  /// greyed tab, because a greyed tab is a list of what you cannot have, which
  /// is a paywall with no price.
  bool get mapArrived => hasArrived(ladder, 'map');
}

/// Opens the core, holds it, and hands its answers down the tree.
class CoreHost extends StatefulWidget {
  const CoreHost({
    super.key,
    required this.child,
    required this.loading,
    required this.failed,
  });

  /// The app, once the core is open.
  final Widget Function(BuildContext, CoreView) child;

  /// What to show before the first answer arrives. One frame, usually.
  final Widget loading;

  /// What to show when the core could not be opened at all.
  final Widget Function(BuildContext, String) failed;

  @override
  State<CoreHost> createState() => CoreHostState();

  /// The current answers.
  static CoreView of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CoreScope>()!.view;

  /// The host, for running an op.
  static CoreHostState actOn(BuildContext context) =>
      context.findAncestorStateOfType<CoreHostState>()!;

  /// The host if there is one.
  ///
  /// **For a screen that must also render with no core above it** — the camera
  /// photographs destinations standalone, and a `!` on a missing host turns a
  /// photograph into a crash. A widget that only *reads* something optional
  /// (how many ops there are, say) should ask this and draw the absence, rather
  /// than force the whole screen to have a live log behind it.
  static CoreHostState? maybeActOn(BuildContext context) =>
      context.findAncestorStateOfType<CoreHostState>();
}

/// Public so a screen can call [act] without reaching through a private type.
class CoreHostState extends State<CoreHost> {
  Brain? _brain;
  CoreView? _view;
  String? _failure;
  Map<String, String> _examNames = const <String, String>{};

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _brain?.close();
    super.dispose();
  }

  Future<void> _boot() async {
    try {
      // `getApplicationSupportDirectory` **is** `filesDir` on Android, so the
      // log goes straight into it. Appending another "files" gave
      // `files/files/ops.jsonl` on the device — which worked, and quietly wrote
      // to the wrong place, beside the previous build's log rather than at it.
      // Caught by listing the directory on a real emulator; nothing in a test
      // would have noticed, because a wrong path that the core happily creates
      // is indistinguishable from a right one until you go and look.
      final Directory dir = await getApplicationSupportDirectory();
      if (!dir.existsSync()) dir.createSync(recursive: true);

      final Brain brain = Brain.open(
        '${dir.path}${Platform.pathSeparator}ops.jsonl',
      );
      // The bundled syllabi are the offline floor. The server's copy supersedes
      // them when there is one, which is how a corrected prerequisite reaches a
      // reader without an app store review.
      final ContentCache cache = ContentCache(
        Directory('${dir.path}${Platform.pathSeparator}content'),
      );
      _Bundles bundles = await _bundledContent(cache);
      try {
        brain.loadContent(bundles.json);
      } on Object {
        // **A bad bundle must not brick the app.** The core refuses content it
        // cannot make a graph of — a cycle formed across two files, a weight
        // that is not a weight — and a cached copy that fails would otherwise
        // fail at every launch forever, on a phone, with nothing a reader could
        // do about it. One bad start throws the cache away and comes up on what
        // the app shipped with.
        cache.clear();
        bundles = await _bundledContent();
        brain.loadContent(bundles.json);
      }
      _examNames = bundles.examNames;

      if (!mounted) {
        brain.close();
        return;
      }
      _brain = brain;
      _reread();

      // **After the screen is up, never before it.** What arrives is written to
      // disk and read on the next launch: a syllabus that reshuffled itself
      // mid-session would be worse than a stale one, and a reader part-way
      // through a review would watch their queue change underneath them.
      // Unawaited on purpose, and it cannot throw — see `fetchContent`.
      unawaited(fetchContent(cache));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _failure = '$e');
    }
  }

  /// Runs an op and refreshes everything.
  ///
  /// The single write path. Every screen calls this and no screen calls the
  /// core directly, which is what keeps "what happens after an op" in one place.
  void act(void Function(Brain) op) {
    final Brain? brain = _brain;
    if (brain == null) return;
    op(brain);
    _reread();
  }

  /// Refreshes every projection. Never partial.
  void _reread() {
    final Brain? brain = _brain;
    if (brain == null) return;
    final DateTime now = DateTime.now();
    final CoreView next = CoreView(
      today: TodayView.parse(brain.today(now)),
      exams: ExamStanding.parseAll(brain.exams()),
      nodes: MapNode.parseAll(brain.mapNodes(now)),
      roadmap: RoadmapView.parse(brain.roadmap(now)),
      ladder: LadderRung.parseAll(brain.ladder(now)),
      titles: parseTitles(brain.titles()),
      routine: RoutineView.parse(brain.routine()),
      kept: KeptView.parse(brain.kept(now)),
      opCount: brain.opCount,
      library: LibraryView.parse(brain.library()),
      examNames: _examNames,
    );
    setState(() => _view = next);
  }

  /// The open core, for the one screen that needs a call this class does not
  /// wrap — the review queue, which asks for cards as it goes.
  Brain? get brain => _brain;

  @override
  Widget build(BuildContext context) {
    final String? failure = _failure;
    if (failure != null) return widget.failed(context, failure);
    final CoreView? view = _view;
    if (view == null) return widget.loading;
    return _CoreScope(
      view: view,
      child: Builder(builder: (c) => widget.child(c, view)),
    );
  }
}

class _CoreScope extends InheritedWidget {
  const _CoreScope({required this.view, required super.child});

  final CoreView view;

  @override
  bool updateShouldNotify(_CoreScope old) => !identical(old.view, view);
}
