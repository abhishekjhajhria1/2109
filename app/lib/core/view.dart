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

import 'ai.dart';
import 'answers.dart';
import 'brain.dart';
import 'catching.dart';
import 'glance.dart';
import 'link.dart';
import 'territory.dart';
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
  const _Bundles({
    required this.json,
    required this.examNames,
    required this.examGroups,
    required this.examBlurbs,
    required this.concepts,
    required this.exams,
  });

  /// Every bundle as one, for `brain_load_content`.
  final String json;

  /// Exam id to display name, read out of the same files.
  final Map<String, String> examNames;

  /// Exam id to the shelf it sits on. Empty for a bundle written before groups
  /// existed, which the picker draws under a heading of its own rather than
  /// dropping.
  final Map<String, String> examGroups;

  /// Exam id to the curator's one line about it, from the same files.
  ///
  /// **Authored, and it was going unread.** Every one of the twenty-nine
  /// roadmaps ships a `blurb` written for precisely one moment — somebody on
  /// day one deciding which of them they want — and the picker was drawing a
  /// concept count instead. See ADR-0041.
  final Map<String, String> examBlurbs;

  /// Every concept the bundles know, already decoded.
  ///
  /// Kept rather than re-parsed so the territory can be built once the core has
  /// the content — the *edges* now come from the core (`brain_map_edges`) and
  /// only the concepts and the exam overlays are read here. Decoding half a
  /// megabyte twice on the launch path to get back what is already in memory
  /// would be the price of tidiness.
  final List<Object?> concepts;

  /// The exam overlays, which name the districts on the map.
  final List<Object?> exams;
}

Future<_Bundles> _bundledContent([ContentCache? cache]) async {
  const List<String> bundles = [
    'content/gmat-quant.json',
    'content/tech-roles.json',
    'content/roadmaps.json',
    // **No exam overlay of its own**, deliberately: `world/…` concepts are in
    // every graph, which is what makes them the curious half rather than the
    // assigned half. Reading one still lights it, so it appears on the map
    // beside everything else. Four of them - the `world/signal/…` set - are
    // now *weighted* by `information` in `hard-won.json`; the overlay lives
    // there rather than here, so this bundle still ships no exam of its own.
    'content/curious.json',
    // Twelve roadmaps for things people want to learn that are neither an exam
    // nor a job title - a language, a platform, statistics, money, writing.
    'content/study.json',
    // Eight more, and the first bundle where **every concept carries prose**:
    // two systems topics, two languages, and four that are not about code.
    'content/skills.json',
    // Ten roadmaps for electrical and hardware engineering - the discipline
    // this syllabus had no concept of at all until 8 Sep 2026. One shared
    // spine: circuits under analog, signals under DSP and control, both under
    // layout and firmware.
    'content/hardware.json',
    // Three for what is known but rarely assigned: the representations that
    // lie (floating point, Unicode, time), the diagnostic method, and
    // information theory - which is mostly an overlay on `curious.json`.
    'content/hard-won.json',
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
  final Map<String, String> examGroups = <String, String>{};
  final Map<String, String> examBlurbs = <String, String>{};
  for (final Object? exam in exams) {
    if (exam is! Map<String, dynamic>) continue;
    final String id = (exam['id'] as String?) ?? '';
    final String name = (exam['name'] as String?) ?? '';
    if (id.isNotEmpty && name.isNotEmpty) examNames[id] = name;
    // Authored beside the name, and for the same reason: the core renders
    // nothing, so which shelf a roadmap sits on is a fact about the content
    // rather than about the code. Deriving it from the id prefix would have
    // put Statistics under maths and left nobody able to move it.
    final String group = (exam['group'] as String?) ?? '';
    if (id.isNotEmpty && group.isNotEmpty) examGroups[id] = group;
    // Read here for the same reason the name and the shelf are: the core
    // renders nothing, so a sentence about a roadmap is a fact about the
    // content rather than about the code.
    final String blurb = (exam['blurb'] as String?) ?? '';
    if (id.isNotEmpty && blurb.isNotEmpty) examBlurbs[id] = blurb;
  }

  return _Bundles(
    concepts: concepts,
    exams: exams,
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
    examGroups: examGroups,
    examBlurbs: examBlurbs,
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
    required this.checkIn,
    required this.outlook,
    required this.opCount,
    required this.library,
    required this.examNames,
    required this.examGroups,
    this.examBlurbs = const <String, String>{},
    this.territory = Territory.empty,
    this.diagnoses = const <Diagnosis>[],
    this.notes = const <NoteRow>[],
    this.wanted = const <String>[],
    this.usage = UsageView.none,
    this.catching = CatchingView.none,
    this.composition = CompositionView.none,
    this.fit = FitView.none,
    this.weightFit = WeightFitView.none,
    this.catalog = const <CatalogEntry>[],
    this.waiting = const <String>{},
    this.toDo = ToDoView.none,
  });

  /// Roadmaps the database lists that this phone does not hold (ADR-0055) —
  /// offered in the picker beside the ones that shipped, and fetched the moment
  /// one is followed. Empty for a build with no server, which is the default.
  final List<CatalogEntry> catalog;

  /// Paths the reader follows whose content has not arrived yet — followed
  /// offline, fetched later. **A state to say, not an error**: the row says it
  /// downloads when the phone is online, and everything already held works.
  final Set<String> waiting;

  /// What is waiting on the reader today (ADR-0068). Defaulted to nothing, so
  /// a screen can be tested or photographed without a core.
  final ToDoView toDo;

  /// What the app has noticed and the two switches over it (ADR-0056/0057).
  /// Defaulted to a reader who was never asked, so a screen can be tested or
  /// photographed without a core.
  final UsageView usage;

  /// What this app may notice elsewhere on the phone (ADR-0080). Defaulted to
  /// nothing granted and nothing asked, which is what a fresh log answers.
  final CatchingView catching;

  /// What Today draws, and what the composer offers (ADR-0081). Defaulted to
  /// the standard composition, so a screen drawn before the first reply — or
  /// in a test, or by the camera — looks exactly like a reader who never
  /// opened the composer.
  final CompositionView composition;

  /// How close this reader is to their own forgetting curve (ADR-0017).
  /// Defaulted to nothing known, so a screen can be tested without a core.
  final FitView fit;

  /// How close they are to a fit of the **whole** weight set — the expensive
  /// one, which needs chains rather than points and so counts cards as well as
  /// reviews. Defaulted to nothing known.
  final WeightFitView weightFit;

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

  /// What the companion has to say, and what to do with the time.
  ///
  /// Read at the routine's own length, so the plan is sized to the minutes the
  /// reader themselves said they could give — never to a number the app picked.
  final CheckIn? checkIn;

  /// The exam outlook, or null when no date has been set. A horizon nobody
  /// named is not a horizon, and the surface draws nothing rather than zeroes.
  final Outlook? outlook;

  /// Everything saved, by where it sits in the queue.
  final LibraryView library;

  /// Exam id to display name, from the content bundles.
  final Map<String, String> examNames;

  /// Exam id to the shelf it sits on, from the same files.
  final Map<String, String> examGroups;

  /// Exam id to the curator's one line about it.
  ///
  /// Defaulted rather than required, so a screen can be photographed or tested
  /// without a bundle behind it — and an absent blurb draws as an absence
  /// rather than as an empty line.
  final Map<String, String> examBlurbs;

  /// Why the repeatedly-failed cards are being failed.
  ///
  /// **Usually empty, and empty is the honest answer** — a reader who is not
  /// struggling is told nothing rather than told they are fine. Defaulted so a
  /// screen can be photographed or tested without one.
  final List<Diagnosis> diagnoses;

  /// Everything the reader has written, newest work first.
  ///
  /// Defaulted rather than required so a screen can be photographed without a
  /// log behind it. Empty is the honest day-one answer.
  final List<NoteRow> notes;

  /// Titles that are linked to and have not been written.
  ///
  /// Obsidian's unresolved links, and here also a writing prompt: a name
  /// somebody reached for is a note they already believe should exist.
  final List<String> wanted;

  /// Every place the content knows, grouped and ordered, for the Atlas.
  ///
  /// Defaulted to [Territory.empty] rather than required, so a screen can be
  /// photographed or tested against a literal core answer without also having
  /// to stand up a content bundle. An empty world draws as an empty world,
  /// which is exactly what day one is.
  final Territory territory;

  /// The reader's sky: **every concept on the paths they follow**, touched ones
  /// at the temperature the core reports and the rest unlit (ADR-0058).
  ///
  /// `nodes` answers only what the reader has touched — the core says so, and
  /// says the untouched remainder of a syllabus is the caller's to draw from its
  /// own copy, which is what the Atlas has always done. A sky of touched nodes
  /// alone was one star in a field of dust for a reader's whole first week, on
  /// the screen with the most expensive space in the product. With the path
  /// drawn in as rings, day one shows the territory about to be walked, and
  /// every ring that fills is a review that happened.
  ///
  /// Touched concepts come first, so a painter that caps how many it draws can
  /// never drop one the reader has actually been to.
  List<MapNode> get sky {
    final List<MapNode> out = <MapNode>[...nodes];
    final Set<String> held = <String>{for (final MapNode n in nodes) n.id};
    for (final String exam in today.exams) {
      for (final String id in territory.syllabi[exam] ?? const <String>[]) {
        if (held.add(id)) {
          out.add(MapNode(id: id, heat: Heat.unlit, recall: 0));
        }
      }
    }
    return out;
  }

  /// What an exam is called.
  ///
  /// Falls back to the id rather than to a name assembled from it, for the same
  /// reason [nameOf] does: an id on screen is obviously a missing name, and
  /// `BACKEND` is not.
  String examName(String examId) => examNames[examId] ?? examId;

  /// Which shelf a roadmap sits on.
  ///
  /// Falls back to a heading of its own rather than to an empty string, so a
  /// bundle written before groups existed still draws under something a person
  /// can read instead of under a blank line.
  String examGroup(String examId) {
    final String named = examGroups[examId] ?? '';
    return named.isEmpty ? 'More' : named;
  }

  /// What a roadmap is, in the curator's own words.
  ///
  /// **Empty rather than a fallback.** Every other lookup here falls back to the
  /// id, because an id on screen is obviously a missing name. A missing
  /// *sentence* is different: there is nothing an id could stand in for, and a
  /// row is better with no second line than with `tech/frontend` under it.
  String examBlurb(String examId) => examBlurbs[examId] ?? '';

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
  /// feature nobody has reached yet is still on screen — there is no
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

  /// The current answers, or null when there is no core above this widget.
  ///
  /// **Subscribes, unlike [maybeActOn]** — a widget reading this rebuilds when
  /// the core answers differently, which is what a switch reading a consent out
  /// of the log needs. The nullable half is for the same reason [maybeActOn]
  /// exists: the camera photographs destinations standing alone, and a `!` on a
  /// missing host turns a photograph into a crash.
  static CoreView? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CoreScope>()?.view;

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
class CoreHostState extends State<CoreHost> with WidgetsBindingObserver {
  Brain? _brain;
  CoreView? _view;
  String? _failure;
  Map<String, String> _examNames = const <String, String>{};
  Map<String, String> _examGroups = const <String, String>{};
  Map<String, String> _examBlurbs = const <String, String>{};
  Territory _territory = Territory.empty;

  /// The content cache, held so a followed path can be fetched into it.
  ContentCache? _cache;

  /// The last catalogue fetched, read from disk at launch.
  List<CatalogEntry> _catalog = const <CatalogEntry>[];

  /// The browser on the same network, or null before the core is open
  /// (ADR-0069).
  LinkListener? _link;

  /// The reader's own provider key, if they have set one up (ADR-0070).
  ///
  /// Null until the directory is known and the keyring has been opened, which
  /// is a frame or two after the first screen — so every reader of this checks
  /// for null rather than assuming.
  Assistant? _assistant;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // What this phone is capable of noticing, asked once. It answers before the
    // core is open, and nothing waits on it: a screen drawn first offers
    // nothing rather than offering something it may have to take away.
    unawaited(catching.look());
    _boot();
  }

  /// What the app may notice elsewhere on the phone (ADR-0080).
  ///
  /// **One for the whole app**, not one per screen, because two of them would
  /// disagree about what has already been offered and the reader would be shown
  /// the same paragraph twice.
  final Catching catching = Catching();

  /// **The listener runs only while the app is in front of the reader.**
  /// Android stops background servers and iOS will not accept connections for a
  /// background app, so anything else would be a socket that looks open and is
  /// not. It is also the only time somebody could compare the six digits.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // **Put down is when the curve gets fitted.** A refit replays the whole
    // log, so it may never happen on a screen somebody is looking at.
    if (state != AppLifecycleState.resumed) _fitTheCurve();

    // **Permissions change behind this app's back.** A reader can revoke the
    // photo library in Android's settings while we are not running, and a
    // switch still drawn as on would be this app lying about what it can see.
    if (state == AppLifecycleState.resumed) unawaited(catching.look());

    final LinkListener? link = _link;
    if (link == null) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(link.start());
    } else {
      unawaited(link.stop());
    }
  }

  /// How many review outcomes existed the last time a fit was attempted.
  ///
  /// Held for this run only. Getting it wrong costs a wasted replay on a phone
  /// nobody is holding, so it is not worth a file — and after a restart, one
  /// extra attempt is the correct price for not having written anything down.
  int _fittedAt = 0;

  /// Outcomes that must accumulate before trying again.
  ///
  /// A refit is a full replay, and the core already refuses one that would
  /// land on the curve already in use — but it refuses it *after* doing the
  /// fit. This is the cheap guard in front of the expensive answer.
  static const int _refitEvery = 20;

  /// Fits this reader's own forgetting curve, if there is anything to gain.
  ///
  /// **Nothing happens for most readers, for months**, which is correct: the
  /// core wants a real number of outcomes before it will claim to know the
  /// shape of somebody's forgetting, and it answers `null` until then (I-29).
  ///
  /// Skipped entirely when the reader switched adapting off. The switch says
  /// *"the plain plan — the same one anybody starting today would get"*, and a
  /// curve fitted to their own history is precisely not that (ADR-0056).
  void _fitTheCurve() {
    final Brain? brain = _brain;
    final CoreView? view = _view;
    if (brain == null || view == null) return;
    if (!view.usage.adapting) return;

    final FitView fit = view.fit;
    if (!fit.ready || fit.have < _fittedAt + _refitEvery) return;
    _fittedAt = fit.have;

    try {
      // `null` is the ordinary answer and is not a failure: it means the fit
      // landed on the curve already in use, so nothing was rebuilt.
      final String fitted = brain.refit();
      if (fitted.trim() != 'null' && mounted) _reread();
    } on Object catch (error) {
      // A fit that could not run leaves the reader on the population default,
      // which is a working app rather than a broken one.
      debugPrint('[constellation] the curve was not refitted: $error');
    }

    _fitTheWholeModel();
  }

  /// How many reviews were held the last time the whole model was fitted.
  int _weightsFittedAt = 0;

  /// Reviews that must accumulate before the expensive fit is tried again.
  ///
  /// Five times [_refitEvery], because this one costs roughly eight times as
  /// much and the answer moves far more slowly: twenty-one weights fitted to
  /// four hundred reviews do not meaningfully change over the next twenty.
  static const int _refitAllEvery = 100;

  /// **Fits all twenty-one weights**, which is the real learner model.
  ///
  /// [_fitTheCurve] fits the *shape* of the forgetting curve — one parameter,
  /// scorable from loose observations. The other twenty describe how a memory
  /// evolves, which can only be seen by replaying whole cards, and until this
  /// was bound on 20 Sep 2026 nothing had ever called it.
  ///
  /// Run after the shape fit and on the same trigger — the app leaving the
  /// front — because it is a full replay twice over and must never happen on
  /// a screen somebody is looking at. The core refuses it outright until there
  /// are 400 reviews across 40 cards, so for most readers this does nothing
  /// for months, which is correct (I-29).
  void _fitTheWholeModel() {
    final Brain? brain = _brain;
    final CoreView? view = _view;
    if (brain == null || view == null) return;
    if (!view.usage.adapting) return;

    final WeightFitView weights = view.weightFit;
    if (!weights.ready) return;
    if (weights.reviews < _weightsFittedAt + _refitAllEvery) return;
    _weightsFittedAt = weights.reviews;

    try {
      // `null` is the ordinary answer here too, and it covers the case that
      // matters most: a fit that did not beat the population default on chains
      // it never saw. Nothing is rebuilt and nobody is rescheduled (I-25).
      final String fitted = brain.refitAll();
      if (fitted.trim() != 'null' && mounted) _reread();
    } on Object catch (error) {
      debugPrint('[constellation] the weights were not refitted: $error');
    }
  }

  /// An exchange changed the log, or a browser is waiting to be compared.
  ///
  /// **After the frame.** This arrives from a socket, and can land while the
  /// framework is taking the pairing sheet down; re-reading then would be a
  /// setState during a build, which is an error rather than a subtle bug.
  void _linkChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reread();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_link?.stop() ?? Future<void>.value());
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
      _cache = cache;
      _catalog = cache.catalog();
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
      _examGroups = bundles.examGroups;
      _examBlurbs = bundles.examBlurbs;
      // **The edges come from the core, not from the file.** The surface used
      // to parse `edges` out of the bundle itself, which made it a second
      // reader of a format the core already owns — see ADR-0037. It is asked
      // for *after* `loadContent`, because until then the core has no graph to
      // describe.
      _territory = Territory.from(
        concepts: bundles.concepts,
        edges: (jsonDecode(brain.mapEdges()) as List?) ?? const <Object?>[],
        exams: bundles.exams,
      );

      if (!mounted) {
        brain.close();
        return;
      }
      _brain = brain;

      // The key and the pins live beside the log, in app-private storage, and
      // never in the log itself (ADR-0069).
      final LinkListener listener = LinkListener(
        keeper: LinkKeeper(
          File('${dir.path}${Platform.pathSeparator}link.json'),
        )..load(),
        brain: brain,
        onChanged: _linkChanged,
      );
      _link = listener;

      // The keyring, beside the log and never in it (ADR-0070). Opened here
      // because this is the one place that knows the app's own directory, and
      // not awaited: no screen needs it until somebody opens the sheet.
      unawaited(
        Assistant.open(dir).then((Assistant ready) {
          if (!mounted) return;
          setState(() => _assistant = ready);
        }),
      );

      _reread();
      unawaited(listener.start());

      // **After the screen is up, never before it.** What arrives is written to
      // disk and read on the next launch: a syllabus that reshuffled itself
      // mid-session would be worse than a stale one, and a reader part-way
      // through a review would watch their queue change underneath them.
      // Unawaited on purpose, and it cannot throw — see `updates.dart`.
      unawaited(_refresh(cache));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _failure = '$e');
    }
  }

  /// Everything the network does, after the first frame, in order.
  ///
  /// Corrections for bundles already held wait for the next launch. The
  /// catalogue is applied at once, because it only adds rows to a picker. And a
  /// path followed on a day the phone was offline is fetched now — the reader
  /// asked for it then, and has been told on its row that it was coming.
  Future<void> _refresh(ContentCache cache) async {
    await fetchContent(cache);
    if (await fetchCatalog(cache) > 0 && mounted) {
      _catalog = cache.catalog();
      _reread();
    }
    for (final String exam in _view?.waiting ?? const <String>{}) {
      if (!mounted) return;
      await follow(exam);
    }
  }

  /// Brings a followed path's content onto the phone and loads it **at once**
  /// (ADR-0055) — the one time content changes mid-session, because the reader
  /// just asked for it.
  ///
  /// Does nothing for a path already here, or with no server. Offline, nothing
  /// changes and the path's row keeps saying it is waiting; the next launch
  /// tries again. Never throws.
  Future<void> follow(String exam) async {
    final ContentCache? cache = _cache;
    final CoreView? view = _view;
    if (cache == null || view == null) return;
    if (view.exams.any((ExamStanding e) => e.id == exam)) return;
    if (await fetchPath(cache, exam) == 0 || !mounted) return;
    await _reload(cache);
  }

  /// Hands the core every bundle again — shipped and cached — and re-derives
  /// the names and the map from them.
  ///
  /// **A reload that fails keeps what was running.** The core validates before
  /// it replaces, so content it refuses leaves the current graph in place; the
  /// followed path stays waiting, and the launch-time safety net deals with a
  /// cache that will not load.
  Future<void> _reload(ContentCache cache) async {
    final Brain? brain = _brain;
    if (brain == null) return;
    try {
      final _Bundles bundles = await _bundledContent(cache);
      brain.loadContent(bundles.json);
      _examNames = bundles.examNames;
      _examGroups = bundles.examGroups;
      _examBlurbs = bundles.examBlurbs;
      _territory = Territory.from(
        concepts: bundles.concepts,
        edges: (jsonDecode(brain.mapEdges()) as List?) ?? const <Object?>[],
        exams: bundles.exams,
      );
    } on Object {
      return;
    }
    if (mounted) _reread();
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
    // Read once and used twice: the snapshot carries it, and the check-in is
    // sized by it. Two calls would be two reads of the same log for the same
    // answer, and a snapshot whose two halves could disagree.
    final RoutineView routine = RoutineView.parse(brain.routine());
    final TodayView today = TodayView.parse(brain.today(now));
    final List<ExamStanding> exams = ExamStanding.parseAll(brain.exams());
    bool held(String id) => exams.any((ExamStanding e) => e.id == id);
    final CoreView next = CoreView(
      today: today,
      exams: exams,
      // What the database lists that is not on the phone, and what is followed
      // and not on the phone — both answered against the core's own list of
      // loaded syllabi, so they cannot disagree with it.
      catalog: <CatalogEntry>[
        for (final CatalogEntry c in _catalog)
          if (!held(c.id)) c,
      ],
      waiting: <String>{
        for (final String id in today.exams)
          if (!held(id)) id,
      },
      nodes: MapNode.parseAll(brain.mapNodes(now)),
      roadmap: RoadmapView.parse(brain.roadmap(now)),
      ladder: LadderRung.parseAll(brain.ladder(now)),
      titles: parseTitles(brain.titles()),
      routine: routine,
      kept: KeptView.parse(brain.kept(now)),
      // Sized to the routine, which is the reader's own answer to how long they
      // have. `routine()` always answers - the default when none is set - so
      // there is no branch here to forget.
      checkIn: CheckIn.parse(brain.checkIn(now, routine.minutes)),
      outlook: Outlook.parse(brain.outlook(now)),
      opCount: brain.opCount,
      library: LibraryView.parse(brain.library()),
      toDo: ToDoView.parse(brain.toDo(now)),
      diagnoses: Diagnosis.parseAll(brain.diagnose(now)),
      notes: NoteRow.parseAll(brain.notes()),
      wanted: parseWanted(brain.wantedNotes()),
      usage: UsageView.parse(brain.usage()),
      catching: CatchingView.parse(brain.catching()),
      composition: CompositionView.parse(brain.composition()),
      fit: FitView.parse(brain.fitProgress()),
      weightFit: WeightFitView.parse(brain.weightFitProgress()),
      // A roadmap only the catalogue knows is still named, shelved and
      // described — by the catalogue, until its own bundle arrives and wins.
      examNames: <String, String>{
        for (final CatalogEntry c in _catalog) c.id: c.name,
        ..._examNames,
      },
      examGroups: <String, String>{
        for (final CatalogEntry c in _catalog)
          if (c.group.isNotEmpty) c.id: c.group,
        ..._examGroups,
      },
      examBlurbs: <String, String>{
        for (final CatalogEntry c in _catalog)
          if (c.blurb.isNotEmpty) c.id: c.blurb,
        ..._examBlurbs,
      },
      // The same instance every reread, deliberately: the Atlas rebuilds its
      // layout when this changes identity, and that is a 277-place packing it
      // must not redo after every review.
      territory: _territory,
    );
    setState(() => _view = next);

    // **The watcher follows the log, not a switch.** The grant is an op, so it
    // survives a restart, arrives from another device and can be withdrawn from
    // anywhere; the service has to be told either way, every reread, or a
    // reader who allowed this yesterday gets nothing today.
    unawaited(_matchWatchers(next.catching));

    // The home screen, last and unawaited: a widget that could not be told is
    // never a reason to slow down the screen the reader is looking at.
    unawaited(Glance.show(next));
  }

  /// Starts or stops each watcher to match what the log says is allowed.
  ///
  /// Idempotent on the host side — starting one already running is a no-op —
  /// so this can be called on every reread without keeping a second copy of
  /// the state here to compare against. **The log is the state**, and a
  /// remembered flag beside it is a second answer that can be wrong.
  Future<void> _matchWatchers(CatchingView allowed) async {
    for (final String source in Catch.both) {
      await catching.watch(source, on: allowed.granted(source));
    }
  }

  /// The open core, for the one screen that needs a call this class does not
  /// wrap — the review queue, which asks for cards as it goes.
  Brain? get brain => _brain;

  /// The reader's own AI, or null before it has been opened.
  Assistant? get assistant => _assistant;

  /// The browser link, for the one sheet that pairs and unpairs.
  LinkListener? get link => _link;

  /// The last answers, for the few places that need them outside a build.
  ///
  /// **`CoreHost.of` is still the way a widget reads this** — it subscribes, so
  /// the widget rebuilds when the core answers differently. This getter does
  /// not, and exists for callbacks that fire outside a build and only want to
  /// know what is true right now: an app-resume asking whether the reader has
  /// allowed the clipboard, say. Null before the core has opened.
  CoreView? get view => _view;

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
