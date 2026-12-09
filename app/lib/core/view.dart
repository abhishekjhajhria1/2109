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
import 'calendar.dart';
import 'catching.dart';
import 'glance.dart';
import 'launches.dart';
import 'life.dart';
import 'lending.dart';
import 'link.dart';
import 'inbox.dart';
import 'messages.dart';
import 'nudges.dart';
import 'party.dart';
import 'practice_clock.dart';
import 'read_once.dart';
import 'rest.dart';
import 'screen.dart';
import 'sensing.dart';
import 'sleep_sensing.dart';
import 'scroll.dart';
import 'territory.dart';
import 'understanding.dart';
import 'updates.dart';
import 'worker.dart';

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

/// The bundles the APK carries, as asset keys: the floor, never the ceiling.
/// Why it is this one and only this one is written in [_bundledContent].
const List<String> _seed = <String>['content/gmat-quant.json'];

Future<_Bundles> _bundledContent([ContentCache? cache]) async {
  // **One bundle ships, and the other seven arrive** (ADR-0082).
  //
  // This used to be all eight, and an eight-bundle APK is a syllabus frozen
  // at build time: a reversed prerequisite waited for a store review, and
  // every roadmap written afterwards was invisible to everybody who had
  // already installed. They come from the content site now, per path, when a
  // reader follows one — `fetchPath` in `updates.dart`.
  //
  // **`gmat-quant.json` stays**, and the choice is not arbitrary:
  //
  // - It is the audience this product was built for, so it is the roadmap a
  //   first launch is most likely to be asked for.
  // - It is **self-contained** — `paths/gmat.json` lists it and nothing else.
  //   The core validates a bundle as a graph, so a seed that leaned on an
  //   absent bundle would be half a graph and refused, and the app would open
  //   on the failure screen with no network to fix itself with.
  // - **A first launch with no network has to work.** An APK that opens on an
  //   empty screen until it can reach a page host is a worse product than one
  //   that is 90 KB larger, and this app's whole claim is that the core is
  //   local.
  //
  // A bundle the cache holds is used instead of this copy, file by file, and
  // a bundle only the cache holds is added — see `paths` just below. So this
  // list is the floor, never the ceiling.
  const List<String> bundles = _seed;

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
    this.noteShelf = NoteShelf.none,
    this.wanted = const <String>[],
    this.usage = UsageView.none,
    this.catching = CatchingView.none,
    this.connectors = ConnectorsView.none,
    this.composition = CompositionView.none,
    this.fit = FitView.none,
    this.weightFit = WeightFitView.none,
    this.catalog = const <CatalogEntry>[],
    this.waiting = const <String>{},
    this.toDo = ToDoView.none,
    this.sources = const <String, SourceCount>{},
    this.yours = const <OwnConcept>[],
    this.scene = SceneView.empty,
    this.party = PartyView.none,
    this.day = DayView.none,
    this.ward = WardView.none,
    this.life = LifeView.none,
    this.moved = Moved.none,
    this.calendar = '',
    this.signals = const <String, bool>{},
    this.resurfaced,
    this.week = WeekView.none,
    this.ahead = WeekAhead.none,
    this.things = ThingsView.none,
    this.lendToAsk = false,
    this.tasks = TasksView.none,
    this.practice = PracticeView.none,
    this.goals = const <GoalRow>[],
    this.spending = Spending.none,
    this.letter = Letter.none,
    this.health = Health.none,
    this.letterSoFar = Letter.none,
    this.start = StartView.none,
    this.ready = const <Offer>[],
    this.firstSteps = const <FirstStep>[],
    this.scrollWatch = ScrollWatch.off,
    this.keywords = const <String>[],
    this.watching = false,
  });

  /// The rest of today, planned by the core (ADR-0103). Defaulted to nothing
  /// planned, so a screen can be tested or photographed without a core.
  final DayView day;

  /// Ward, the butler (ADR-0138).
  final WardView ward;

  /// Life around the studying (ADR-0145): exercise, courses, what cannot be
  /// missed, what keeps moving, today's size and the stop sign.
  final LifeView life;

  /// What moved in today's plan since this part of the day began (ADR-0146).
  final Moved moved;

  /// The calendar widget's copy, as the core answered it (ADR-0146): handed
  /// to the home screen whole.
  final String calendar;

  /// Which signals the reader allowed, by name (`apps`, `steps`,
  /// `calendar`; ADR-0141, ADR-0146).
  final Map<String, bool> signals;

  /// One of the reader's own things, back when it matters (ADR-0130).
  final Resurfaced? resurfaced;

  /// The week, looked back on (ADR-0131).
  final WeekView week;

  /// The week ahead (ADR-0159): seven days planned by the core, a strip and
  /// a line each, and a sentence for the week.
  final WeekAhead ahead;

  /// Your things (ADR-0159): what was kept, by kind, with dates found ahead.
  final ThingsView things;

  /// Whether the reader's own AI may word answers from cited passages
  /// (ADR-0143).
  final bool lendToAsk;

  /// What the reader means to do (ADR-0103).
  final TasksView tasks;

  /// Every skill the reader practises, with its hours, heat and level
  /// (ADR-0153).
  final PracticeView practice;

  /// The reader's goals this week (ADR-0167).
  final List<GoalRow> goals;

  /// This week's spending (ADR-0168).
  final Spending spending;

  /// Food and water, today and this week (ADR-0171).
  final Health health;

  /// A letter about the last whole month, and one about this month so far
  /// (ADR-0170).
  final Letter letter;
  final Letter letterSoFar;

  /// Day one, answered (ADR-0156): whether the reader has said what they
  /// are working towards, and when they sleep.
  final StartView start;

  /// Everything ready for the reader's go-ahead (ADR-0157).
  final List<Offer> ready;

  /// A new reader's three first steps (ADR-0176); none once all are done.
  final List<FirstStep> firstSteps;

  /// The nudge after a stretch in one app, when it is on (ADR-0157).
  final ScrollWatch scrollWatch;

  /// The words to listen for (ADR-0104), as the reader wrote them.
  final List<String> keywords;

  /// Whether the reader allowed signals from outside the app — screen time —
  /// to be used (`WatchingAllowed`, ADR-0015). False until they said yes.
  final bool watching;

  /// What of the reader's own stands behind each concept - saves filed
  /// against it, notes that name it (ADR-0090). Absent concepts have nothing.
  /// Defaulted so a screen can be photographed without a log.
  final Map<String, SourceCount> sources;

  /// The concepts the reader named for themselves, oldest first (ADR-0090).
  final List<OwnConcept> yours;

  /// The reader's study as a landscape, composed by the core (ADR-0094).
  /// Empty before a path is chosen, and in every test that does not set it.
  final SceneView scene;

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

  /// Which connectors an AI app the reader connected may read (ADR-0089).
  /// Defaulted to neither, which is what a fresh log answers.
  final ConnectorsView connectors;

  /// Who the reader studies with, and what the party may see (ADR-0096).
  final PartyView party;

  /// What Today draws, and what the composer offers (ADR-0082). Defaulted to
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

  /// Today's notes, as the core chose them: pinned first, then the newest,
  /// four of them, three lines each (ADR-0110). `total` says how many the grid
  /// holds. Empty is a reader who has written nothing, and the band is absent.
  final NoteShelf noteShelf;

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

  /// The world as content shipped it, before the reader's own topics join it,
  /// and the decoded halves it was built from - kept so a new topic of the
  /// reader's own can be put on the map without decoding the bundles again.
  Territory _shippedWorld = Territory.empty;
  List<Object?> _worldConcepts = const <Object?>[];
  List<Object?> _worldEdges = const <Object?>[];
  List<Object?> _worldExams = const <Object?>[];

  /// Which of the reader's own topics [_territory] holds, as one string, so it
  /// is rebuilt only when that list changes - the Atlas re-lays the whole
  /// world when the territory changes identity, and must not after a review.
  String _ownOnMap = '';

  /// The content cache, held so a followed path can be fetched into it.
  ContentCache? _cache;

  /// The last catalogue fetched, read from disk at launch.
  List<CatalogEntry> _catalog = const <CatalogEntry>[];

  /// The reader's other devices on the same network, listening side, or null
  /// before the core is open (ADR-0069).
  LinkListener? _link;

  /// The same, calling side (link v2): joining a device by its code and
  /// catching up with one by tap. Built beside [_link] over the same key and
  /// pins, and stopped wherever it stops.
  LinkCaller? _caller;

  /// The reader's own provider key, if they have set one up (ADR-0070).
  ///
  /// Null until the directory is known and the keyring has been opened, which
  /// is a frame or two after the first screen — so every reader of this checks
  /// for null rather than assuming.
  Assistant? _assistant;

  /// This phone's connectors, if any have been set up (ADR-0089). Opened
  /// beside [_assistant], from the same keyring, and null until then.
  Lender? _lender;

  /// The party: who the reader studies with, from this phone (ADR-0096).
  /// Opened from the keyring beside the connectors.
  Party? _party;

  /// Launches that died early, counted beside the log (ADR-0084).
  Launches? _launches;

  /// Resets [_launches] once this launch has stayed up long enough.
  Timer? _survival;

  /// **Starting safe**: two launches in a row died early, so nothing a grant
  /// would start is started this time — no watcher, no browser listener, no
  /// clipboard read, no refit. It writes no op and withdraws nothing; Today
  /// says so and offers one tap back ([leaveSafe]).
  bool _safe = false;

  /// Handles replaced after a caught panic, this run (ADR-0084). A write
  /// that failed is not counted: see [_reopen].
  int _reopens = 0;

  /// What the reader just did that was not kept - a write a full disk
  /// refused - waiting to be said at the window's foot.
  ///
  /// **The host sits above the shell**, so it cannot say anything itself:
  /// the app below listens, says it with the shell's own `say`, and sets it
  /// back to null, so it is said once. Null when there is nothing to say.
  final ValueNotifier<String?> unkept = ValueNotifier<String?>(null);

  /// Last night and today's screen time, as the phone last reported them
  /// (ADR-0103) — **held for the next question to the core and never
  /// written anywhere**. Both are arguments, like the clock.
  String _nights = '[]';
  int? _screenMinutes;

  /// Which apps today went to, and today's steps - read only with their
  /// grants in the log (ADR-0141), handed to the core, never kept.
  List<Map<String, Object?>> _apps = const <Map<String, Object?>>[];
  int? _steps;

  /// When the calendar says the reader is busy - read only with
  /// `SignalAllowed { calendar }` in the log (ADR-0146), each event's title
  /// only with meeting names allowed too (ADR-0192) - handed to the core,
  /// never kept.
  List<Map<String, Object?>> _busy = const <Map<String, Object?>>[];

  /// This week's workouts from a watch or a fitness app - read only with
  /// `SignalAllowed { workouts }` in the log (ADR-0174), handed to the core,
  /// never kept.
  List<Map<String, Object?>> _workouts = const <Map<String, Object?>>[];

  /// The plan as it stood when this part of the day began, as the core said
  /// to keep it (ADR-0146). Held in memory only: it is what the core compares
  /// against, and a fresh start simply begins a fresh comparison.
  String _kept = '';

  /// What moved since [_kept], from the core's answer, and what to keep next.
  Moved _moved(String json) {
    final Moved moved = Moved.parse(json);
    _kept = moved.kept;
    return moved;
  }

  /// Everything the phone read today, as the core takes it.
  String get _phone => jsonEncode(<String, Object?>{
    'nights': jsonDecode(_nights),
    'screen': _screenMinutes,
    'apps': _apps,
    'steps': _steps,
    'busy': _busy,
    'workouts': _workouts,
  });

  /// Today's screen time, asked only with both consents (ADR-0103 §4).
  final ScreenTime screen = ScreenTime();

  /// The day's nudges, handed to the phone to set.
  final Nudges nudges = Nudges();

  /// Stop the scroll, handed to the phone to watch (ADR-0157).
  final ScrollWatcher scroll = ScrollWatcher();

  /// Taps made outside the app, waiting to be recorded (ADR-0123).
  final Inbox inbox = Inbox();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // What this phone is capable of noticing, asked once. It answers before the
    // core is open, and nothing waits on it: a screen drawn first offers
    // nothing rather than offering something it may have to take away.
    unawaited(catching.look());
    // Whether the phone's own model is here, asked once (ADR-0180).
    unawaited(understanding.refresh());
    // Where messages while busy stand on this phone (ADR-0182).
    unawaited(messaging.look());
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

    // A launch that reached the background was not an early death, and a
    // reader swiping the app away passes through here on the way out — which
    // is what keeps two quick closes from reading as two crashes (ADR-0084).
    if (state == AppLifecycleState.paused) _launches?.survived();

    // **Permissions change behind this app's back.** A reader can revoke the
    // photo library in Android's settings while we are not running, and a
    // switch still drawn as on would be this app lying about what it can see.
    if (state == AppLifecycleState.resumed) unawaited(catching.look());

    // **Whenever Saekhi opens** is when a box goes out and the day is marked
    // (ADR-0096): coming back to the app is opening it.
    if (state == AppLifecycleState.resumed && !_safe) unawaited(_syncParty());

    // The day is planned against how the reader is living it, so the phone
    // is asked again when the app comes back - which is also when a Usage
    // access switch flipped in settings arrives. Once, shared with the
    // connectors' refresh below, and only what is due (ADR-0200).
    if (state == AppLifecycleState.resumed) unawaited(_senseAgain());

    // What Ward sent while the app was away, and whether it was opened -
    // written back so the limit can learn (ADR-0138).
    if (state == AppLifecycleState.resumed && !_safe) unawaited(_heard());

    // **Coming back is opening it** for the connectors too: *Your day*
    // (ADR-0175) read in the evening should be the evening's plan. At most
    // once an hour, and nothing for a reader with no connector.
    if (state == AppLifecycleState.resumed && !_safe) unawaited(_lendAgain());

    final LinkListener? link = _link;
    if (link == null) return;
    if (state == AppLifecycleState.resumed) {
      if (!_safe) unawaited(link.start());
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
    // Two full replays of the log is the heaviest thing this app does. A
    // launch starting safe is one that may have died doing something heavy.
    if (_safe) return;

    final FitView fit = view.fit;
    if (!fit.ready || fit.have < _fittedAt + _refitEvery) return;
    _fittedAt = fit.have;

    // `null` is the ordinary answer and is not a failure: it means the fit
    // landed on the curve already in use, so nothing was rebuilt. A fit that
    // could not run leaves the reader on the population default, which is a
    // working app rather than a broken one.
    unawaited(_fit(brain, all: false));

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

    // `null` is the ordinary answer here too, and it covers the case that
    // matters most: a fit that did not beat the population default on chains
    // it never saw. Nothing is rebuilt and nobody is rescheduled (I-25).
    unawaited(_fit(brain, all: true));
  }

  /// Runs a fit - the curve's shape, or with [all] every weight - on the
  /// core's isolate when it is up (ADR-0199), here otherwise, then shows what
  /// it rebuilt.
  ///
  /// A fit is a replay of the whole log, at least once, and it runs when the
  /// app leaves the front - which includes the shade pulled down over a
  /// screen still showing. On the core's isolate it holds no frame.
  Future<void> _fit(Brain brain, {required bool all}) async {
    final String what = all ? 'weights' : 'curve';
    final CoreWorker? worker = _worker;
    final String? fitted;
    try {
      if (worker != null && !worker.stopped) {
        fitted = await worker.fit(brain.address, all: all);
        _retired();
      } else {
        fitted = all ? brain.refitAll() : brain.refit();
      }
    } on Object catch (error) {
      debugPrint('[constellation] the $what was not refitted: $error');
      return;
    }
    // Replaced or gone meanwhile: the new handle replays what is on disk.
    if (fitted == null || !mounted || !identical(_brain, brain)) {
      if (fitted == null) {
        debugPrint('[constellation] the $what was not refitted');
      }
      return;
    }
    // `null`: the fit landed on the curve in use and nothing was rebuilt.
    if (fitted.trim() == 'null') return;
    _changes += 1;
    _reread();
  }

  /// An exchange changed the log, a device is waiting to be compared, or a
  /// link call found the core stopped.
  ///
  /// **After the frame.** This arrives from a socket, and can land while the
  /// framework is taking the pairing sheet down; re-reading then would be a
  /// setState during a build, which is an error rather than a subtle bug.
  ///
  /// **And that frame is asked for.** A socket wakes nothing: an idle app
  /// draws no frame until the reader touches it, so a core stopped by a call
  /// (ADR-0084) would be replaced only at their next tap, and every device
  /// calling meanwhile refused.
  void _linkChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reread();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _survival?.cancel();
    unawaited(_link?.stop() ?? Future<void>.value());
    _caller?.stop();
    // Something in flight frees it, and ends the core's isolate, on its way
    // back ([_retired]); otherwise both go now.
    _retire(_brain);
    _brain = null;
    if (!(_worker?.busy ?? false)) {
      _worker?.stop();
      _worker = null;
    }
    understanding.dispose();
    messaging.dispose();
    unkept.dispose();
    super.dispose();
  }

  /// Opens the core, loads the syllabus and draws the first screen.
  ///
  /// Run once per launch, and again whenever a stopped handle is replaced
  /// ([_reopen]) — which is why the launch count is only taken when
  /// [reopening] is false: a replaced handle is not a new launch.
  ///
  /// [quiet] after a write that failed: **nothing that writes on its own is
  /// started** - taps from the shade, the party's sync. On a disk still full
  /// each would fail, stop the handle and reopen it, and that would go round
  /// with nobody touching anything. They wait for the app to come back to
  /// the front, which is the reader's doing.
  Future<void> _boot({bool reopening = false, bool quiet = false}) async {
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

      // **Counted before anything that could die** (ADR-0084). If opening the
      // log, loading the syllabus or starting a watcher kills this launch, the
      // next one knows.
      if (!reopening) {
        final Launches launches = Launches(
          File('${dir.path}${Platform.pathSeparator}launch.json'),
        );
        _launches = launches;
        _safe = launches.begin();
      }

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
        _changes += 1;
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
        _changes += 1;
      }
      _examNames = bundles.examNames;
      _examGroups = bundles.examGroups;
      _examBlurbs = bundles.examBlurbs;
      // **The edges come from the core, not from the file.** The surface used
      // to parse `edges` out of the bundle itself, which made it a second
      // reader of a format the core already owns — see ADR-0037. It is asked
      // for *after* `loadContent`, because until then the core has no graph to
      // describe.
      _worldConcepts = bundles.concepts;
      _worldEdges =
          (jsonDecode(brain.mapEdges()) as List?) ?? const <Object?>[];
      _worldExams = bundles.exams;
      _shippedWorld = Territory.from(
        concepts: _worldConcepts,
        edges: _worldEdges,
        exams: _worldExams,
      );
      _territory = _shippedWorld;
      _ownOnMap = '';

      if (!mounted) {
        brain.close();
        return;
      }
      _brain = brain;

      // The key and the pins live beside the log, in app-private storage, and
      // never in the log itself (ADR-0069). One keeper for both sides: a pin
      // made by listening is one this device may call, and the other way.
      final LinkKeeper keeper = LinkKeeper(
        File('${dir.path}${Platform.pathSeparator}link.json'),
        kind: thisDeviceKind(),
      )..load();
      _link = LinkListener(
        keeper: keeper,
        brain: brain,
        onChanged: _linkChanged,
      );
      _caller = LinkCaller(
        keeper: keeper,
        brain: brain,
        onChanged: _linkChanged,
      );

      // The keyring, beside the log and never in it (ADR-0070). Opened here
      // because this is the one place that knows the app's own directory, and
      // not awaited: no screen needs it until somebody opens the sheet.
      unawaited(
        Assistant.open(dir).then((Assistant ready) {
          if (!mounted) return;
          setState(() => _assistant = ready);
        }),
      );

      // The connectors, from the same keyring. **Publishing is started by a
      // grant**, so a safe start publishes nothing, and it happens after the
      // keyring answers - which is after the first frame. It cannot throw, and
      // a copy that fails to go stays as it was on the host, saying its age.
      unawaited(
        Lender.open(dir).then((Lender ready) {
          if (!mounted) return;
          setState(() => _lender = ready);
          if (!_safe) {
            unawaited(
              ready.publish(BrainLending(brain, phone: _phone), DateTime.now()),
            );
          }
        }),
      );

      // The party, from the same keyring (ADR-0096). **After the first frame
      // and never on a safe start**, like the connectors: the roster draws
      // from the log with no network, and the exchange - boxes out, boxes in,
      // who is here today - fills in when the host answers.
      unawaited(
        Party.open(dir).then((Party ready) {
          if (!mounted) return;
          setState(() => _party = ready);
          if (!_safe && !quiet) unawaited(_syncParty());
        }),
      );

      _reread();
      if (!_safe) unawaited(_link?.start() ?? Future<void>.value());
      unawaited(sense());
      if (!_safe && !quiet) unawaited(_heard());

      // Ten seconds up and this launch was not the crash the counter guards
      // against. A timer rather than the first frame alone, because the
      // 21 Sep brick died about a second *after* its first frame.
      if (!reopening) {
        _survival?.cancel();
        _survival = Timer(Launches.survivalTime, () => _launches?.survived());
      }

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
    // Corrections to what this phone holds, and never the rest of the library:
    // a reader who chose GMAT does not download fifty other roadmaps.
    await fetchContent(
      cache,
      shipped: <String>[
        for (final String asset in _seed) asset.split('/').last,
      ],
    );
    // And whatever a path already followed has come to need since it arrived.
    // A new prerequisite edge into another bundle changes `paths/<id>.json`,
    // and without this the reader would hold half a graph until they followed
    // the path again. Written to the cache like any correction, so it is used
    // on the next launch, not mid-session.
    final CoreView? view = _view;
    for (final String exam in view?.today.exams ?? const <String>[]) {
      if (!mounted) return;
      if (view!.waiting.contains(exam)) continue;
      await fetchPath(cache, exam);
    }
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
      _changes += 1;
      _examNames = bundles.examNames;
      _examGroups = bundles.examGroups;
      _examBlurbs = bundles.examBlurbs;
      _worldConcepts = bundles.concepts;
      _worldEdges =
          (jsonDecode(brain.mapEdges()) as List?) ?? const <Object?>[];
      _worldExams = bundles.exams;
      _shippedWorld = Territory.from(
        concepts: _worldConcepts,
        edges: _worldEdges,
        exams: _worldExams,
      );
      _territory = _shippedWorld;
      _ownOnMap = '';
    } on Object {
      return;
    }
    if (mounted) _reread();
  }

  /// Runs an op and refreshes everything.
  ///
  /// The single write path. Every screen calls this and no screen calls the
  /// core directly, which is what keeps "what happens after an op" in one place.
  void act(void Function(Brain) op) => _act(op, asked: true);

  /// [act], for a write the reader [asked] for just now or not - taps on a
  /// notification, recorded as the app opens, were not just now, and a
  /// failure is said at the foot only for one that was.
  void _act(void Function(Brain) op, {required bool asked}) {
    final Brain? brain = _brain;
    if (brain == null) return;
    try {
      op(brain);
    } on BrainPoisoned catch (stopped) {
      _reopen(stopped, asked: asked);
      return;
    }
    _reread();
  }

  /// Writes the go-ahead on offer [key] - its other answer when [other] -
  /// and answers the op id, which undoing a task it made needs (ADR-0157).
  /// Null when the core is not open.
  String? goAhead(String key, {bool other = false}) {
    String? id;
    try {
      act((Brain brain) => id = brain.readyGo(key, _phone, other: other));
    } on BrainError {
      // Nothing is ready under [key] any more: a second tap on an offer the
      // first already took, before the screen caught up. Nothing to do.
      return null;
    }
    return id;
  }

  /// A job read from typed words (ADR-0157), or null when the words are not
  /// one. Writes nothing.
  Job? job(String text) => query<Job?>(
    (Brain brain) => Job.parse(brain.jobWith(DateTime.now(), _phone, text)),
  );

  /// A question about the reader's own day, answered by the core
  /// (ADR-0163), or null when the words are not one. Writes nothing.
  Told? about(String text) => query<Told?>(
    (Brain brain) => Told.parse(brain.aboutWith(DateTime.now(), _phone, text)),
  );

  /// A rule for the reader's days read from [text] (ADR-0183), offered as
  /// a deed is, or null. Writes nothing: the tap appends [Deed.op].
  Deed? rule(String text) => query<Deed?>(
    (Brain brain) => Deed.parse(brain.ruleWith(text, DateTime.now())),
  );

  /// The reader's rules, as the core says them.
  List<RuleSaid> rules() =>
      query<List<RuleSaid>>(
        (Brain brain) => RuleSaid.parseAll(brain.rules()),
      ) ??
      const <RuleSaid>[];

  /// Focus time asked for, offered as a deed is: *"focus on the deck for 2
  /// hours"* held in the longest free stretch of today's work hours, or
  /// null. Writes nothing: the tap appends [Deed.op].
  Deed? focus(String text) => query<Deed?>(
    (Brain brain) =>
        Deed.parse(brain.focusWith(text, DateTime.now(), _phone)),
  );

  /// Something said to be done to the day, as an offer (ADR-0165), or null.
  /// Writes nothing: the reader's tap appends [Deed.op] through [act].
  Deed? deed(String text) => query<Deed?>(
    (Brain brain) => Deed.parse(brain.deedWith(text, DateTime.now())),
  );

  /// What the phone's own model wrote for what the reader [said], answered
  /// by the core as the rules would answer it (ADR-0180), or null. Writes
  /// nothing.
  Understood? understood(String said, String output) => query<Understood?>(
    (Brain brain) => Understood.parse(
      brain.understoodWith(said, output, DateTime.now(), _phone),
    ),
  );

  /// The prompt the phone's own model is asked under for [said] (ADR-0180).
  String? understoodPrompt(String said) => query<String?>(
    (Brain brain) => jsonDecode(brain.understoodPrompt(said)) as String?,
  );

  /// Asks the core a question that writes nothing, and rereads nothing
  /// (ADR-0146: the draft of the next three months). Null when the core is not open.
  T? query<T>(T Function(Brain) read) {
    final Brain? brain = _brain;
    if (brain == null) return null;
    try {
      return read(brain);
    } on BrainPoisoned catch (stopped) {
      _reopen(stopped);
      return null;
    }
  }

  /// Whether this launch started safe (ADR-0084). Read by Today, which says
  /// so, and by anything that would otherwise start something in the
  /// background.
  bool get safe => _safe;

  /// Turns back on everything starting safe held back. **Writes no op** — the
  /// grants were never withdrawn, only not acted on for this launch.
  void leaveSafe() {
    if (!_safe) return;
    setState(() => _safe = false);
    _launches?.survived();
    final LinkListener? link = _link;
    if (link != null) unawaited(link.start());
    final CoreView? view = _view;
    if (view != null) unawaited(_matchWatchers(view.catching));
  }

  /// A caught panic or a write that failed stopped the handle (ADR-0084):
  /// close it and open a new one over the same log, which is the one thing
  /// neither could have touched.
  ///
  /// **Once per run, for a panic.** A second one means the log itself now
  /// leads the core into the panic on every replay, and reopening again would
  /// be a loop that looks like a frozen app. That ends on the failure screen
  /// instead, which offers the log for export — an error the reader can act
  /// on rather than a crash they cannot.
  ///
  /// **A write that failed is not counted.** It is a disk that is full, not a
  /// log that is wrong: the new handle replays only what reached the file,
  /// and works until the next write. When [asked] - the reader's own write
  /// through [act] or [withParty] - they are told at the foot that it was not
  /// kept. On a disk still full every write fails and reopens again, and
  /// each of those is something somebody did: the boot after one starts
  /// nothing that writes on its own ([_boot]'s `quiet`), and a reread writes
  /// nothing, so it cannot go round by itself.
  void _reopen(BrainPoisoned stopped, {bool asked = false}) {
    // Already being replaced: the same stop seen twice must not open a
    // second handle on the same file.
    if (_brain == null) return;
    final LinkListener? link = _link;
    _link = null;
    unawaited(link?.stop() ?? Future<void>.value());
    // Before the handle closes: a catch-up in flight would otherwise take its
    // answer into a core that is no longer there.
    final LinkCaller? caller = _caller;
    _caller = null;
    caller?.stop();
    _retire(_brain);
    _brain = null;

    final bool unwritten = stopped.unwritten != null;
    if (!unwritten) {
      if (_reopens >= 1) {
        setState(
          () => _failure =
              'The core stopped twice in one run, so it was not restarted a '
              'third time.',
        );
        return;
      }
      _reopens++;
    } else if (asked) {
      final String self = thisDeviceKind();
      unkept.value = stopped.outOfSpace
          ? 'This $self is out of space, so what you just did was not kept. '
                'Free some space, then try again.'
          : 'This $self could not save what you just did, so it was not '
                'kept. Try again.';
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_boot(reopening: true, quiet: unwritten));
    });
    // Asked for, not waited on: a stop found by a socket or a timer comes
    // with no frame of its own.
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Puts the reader's own topics on the map (ADR-0090), rebuilding the
  /// territory only when the list of them has changed.
  ///
  /// They join as concepts like any other - ids under `yours/topics/`, which
  /// the territory files as one district of their own - so the Atlas lays
  /// them out, lights them and traces them with no special case anywhere.
  void _placeOwn(List<OwnConcept> yours) {
    final String key = <String>[
      for (final OwnConcept c in yours) '${c.concept}=${c.title}',
    ].join('\n');
    if (key == _ownOnMap) return;
    _ownOnMap = key;
    _territory = yours.isEmpty
        ? _shippedWorld
        : Territory.from(
            concepts: <Object?>[
              ..._worldConcepts,
              for (final OwnConcept c in yours)
                <String, Object?>{'id': c.concept, 'title': c.title},
            ],
            edges: _worldEdges,
            exams: _worldExams,
          );
  }

  /// Refreshes every projection. Never partial.
  ///
  /// Read on the core's own isolate once it is up (ADR-0199), so the screen
  /// keeps drawing meanwhile; read here, at once, before it is - the first
  /// screen at launch - and under `flutter test`. Either way the answers come
  /// from one [readAll], and only a whole one reaches a screen.
  ///
  /// A poisoned handle (ADR-0084) is replaced rather than read: every answer it
  /// could give is suspect, so none of them reaches a screen.
  void _reread() {
    if (_brain == null) return;
    final CoreWorker? worker = _worker;
    if (worker == null) {
      _rereadHere();
      _startWorker();
      return;
    }
    _rereadAway(worker);
  }

  /// Reads every answer on this isolate and shows them.
  void _rereadHere() {
    final Stopwatch watch = Stopwatch()..start();
    try {
      final Brain? brain = _brain;
      if (brain == null) return;
      final Reading reading = readAll(brain, _asking(brain));
      final int read = watch.elapsedMicroseconds;
      _apply(reading);
      final int whole = watch.elapsedMicroseconds;
      // Read here, the whole refresh held this isolate.
      _measured(whole, whole, read: read);
    } on BrainPoisoned catch (stopped) {
      _reopen(stopped);
    }
  }

  /// Asks the core's isolate for every answer, and shows them when they come.
  ///
  /// **One read in flight at a time.** A refresh asked for meanwhile is
  /// remembered, not queued: the read that follows answers it and every one
  /// like it. And no handle is freed while a read is in flight - see
  /// [_retire].
  void _rereadAway(CoreWorker worker) {
    if (_reading) {
      _again = true;
      return;
    }
    final Brain brain = _brain!;
    final ReadAsk ask = _asking(brain);
    final int changes = _changes;
    _reading = true;
    _again = false;
    final Stopwatch watch = Stopwatch()..start();
    unawaited(
      worker.read(ask).then((Reading? reading) {
        _reading = false;
        _retired();
        if (!mounted) return;
        final bool current = identical(_brain, brain);
        if (current && reading == null) {
          // It could not be read there - a failed call, or an isolate that
          // is gone, which is not started again. Read it here, now, which
          // answers every ask meanwhile and meets the same failure - a
          // poisoned handle reopens - the way it always has.
          if (worker.stopped) _worker = null;
          _again = false;
          _rereadHere();
          return;
        }
        // Whole, and still the log as it stands: a read that finished just
        // before a tap, answered just after it, is older than the write and
        // would clear a screen's pending tick (ADR-0199).
        final bool whole =
            reading != null &&
            reading.whole &&
            _changes == changes &&
            current &&
            brain.opCount == reading.opsAfter;
        if (current && whole) {
          final int read = watch.elapsedMicroseconds;
          _apply(reading);
          final int all = watch.elapsedMicroseconds;
          _measured(all, all - read, read: read);
        }
        // A write landed meanwhile, or something asked again: read once
        // more, with what the phone knows now.
        if (_brain != null && (_again || (reading != null && !whole))) {
          _reread();
        }
      }),
    );
  }

  /// What a refresh asks the core, as of now.
  ReadAsk _asking(Brain brain) => ReadAsk(
    address: brain.address,
    now: DateTime.now(),
    phone: _phone,
    kept: _kept,
  );

  /// The core's isolate, once it is up. Null before, after a failure to
  /// start it, and always under `flutter test`.
  CoreWorker? _worker;
  bool _workerAsked = false;

  /// Whether a read is in flight on the core's isolate.
  bool _reading = false;

  /// Whether a refresh was asked for while one was in flight.
  bool _again = false;

  /// Changes made to the core that add no op - content loaded, a curve
  /// refitted - counted here, where every one of them is made. A read that
  /// one landed in is not whole, though the log's count did not move.
  int _changes = 0;

  /// Handles replaced while something was in flight on the core's isolate,
  /// freed once nothing is.
  final List<Brain> _toFree = <Brain>[];

  static final bool _offThread = offThreadAllowed(Platform.environment);

  /// Starts the core's isolate once, after the first refresh is on screen.
  /// One that cannot start leaves every refresh here, as before.
  void _startWorker() {
    if (_workerAsked || !_offThread) return;
    _workerAsked = true;
    unawaited(
      CoreWorker.start().then((CoreWorker worker) {
        if (mounted) {
          _worker = worker;
        } else {
          worker.stop();
        }
      }, onError: (Object _) {}),
    );
  }

  /// Frees [brain] - now, or once the read in flight is done with it. A read
  /// is fifty-odd calls and the gate keeps out one at a time: a handle freed
  /// between two of them would be read after it was gone.
  void _retire(Brain? brain) {
    if (brain == null) return;
    if (_worker?.busy ?? false) {
      _toFree.add(brain);
    } else {
      brain.close();
    }
  }

  /// Frees what [_retire] held back, and ends the core's isolate if the host
  /// went meanwhile - once nothing at all is in flight on it: a refit is a
  /// run of calls too.
  void _retired() {
    if (_worker?.busy ?? false) return;
    for (final Brain brain in _toFree) {
      brain.close();
    }
    _toFree.clear();
    if (!mounted) {
      _worker?.stop();
      _worker = null;
    }
  }

  /// Counts one refresh shown: [whole] from asking to shown, [here] what it
  /// held this isolate - the part that can keep a frame back - and [read]
  /// how long the core took to answer.
  void _measured(int whole, int here, {required int read}) {
    _refreshes += 1;
    _lastRefreshUs = whole;
    _lastApplyUs = here;
    _lastReadUs = read;
    if (whole > _worstRefreshUs) _worstRefreshUs = whole;
    if (here > _worstApplyUs) _worstApplyUs = here;
  }

  int _refreshes = 0;
  int _lastRefreshUs = 0;
  int _worstRefreshUs = 0;
  int _lastApplyUs = 0;
  int _worstApplyUs = 0;
  int _lastReadUs = 0;

  /// How many times every answer was re-read since launch.
  int get refreshes => _refreshes;

  /// What the last refresh took, in microseconds, from asking to shown -
  /// measured on this phone (ADR-0160).
  int get lastRefreshUs => _lastRefreshUs;

  /// The slowest refresh since launch, in microseconds.
  int get worstRefreshUs => _worstRefreshUs;

  /// What the last refresh held the screen's isolate, in microseconds: the
  /// pause in which no frame could be drawn (ADR-0199). The whole refresh
  /// when it was read here.
  int get lastApplyUs => _lastApplyUs;

  /// The longest such pause since launch, in microseconds.
  int get worstApplyUs => _worstApplyUs;

  /// How long the core took to give the last refresh's answers, in
  /// microseconds, wherever it was read.
  int get lastReadUs => _lastReadUs;

  /// What each call into the core has cost since launch (ADR-0160).
  List<CoreCost> costs() {
    final Brain? brain = _brain;
    if (brain == null) return const <CoreCost>[];
    try {
      return CoreCost.parseAll(brain.costs());
    } on BrainError {
      return const <CoreCost>[];
    }
  }

  /// Starts the meter again, so the next table is of what follows.
  void resetCosts() {
    _brain?.resetCosts();
    _worstRefreshUs = 0;
    _worstApplyUs = 0;
    _refreshes = 0;
  }

  /// Each answer as it read last time, reused while the core's words for it
  /// have not changed (ADR-0162).
  final ReadOnce _read = ReadOnce();

  T _keep<T>(String call, String json, T Function(String) parse) =>
      _read.read(call, json, parse);

  /// Shows one whole [Reading]: each answer parsed, or reused while its words
  /// have not changed, then one setState.
  void _apply(Reading reading) {
    final Map<String, String> a = reading.answers;
    T keep<T>(String call, T Function(String) parse) =>
        _keep(call, a[call]!, parse);
    final RoutineView routine = keep('routine', RoutineView.parse);
    final TodayView today = keep('today', TodayView.parse);
    final List<ExamStanding> exams = keep('exams', ExamStanding.parseAll);
    bool held(String id) => exams.any((ExamStanding e) => e.id == id);
    final List<OwnConcept> yours = keep('yours', OwnConcept.parseAll);
    _placeOwn(yours);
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
      nodes: keep('mapNodes', MapNode.parseAll),
      roadmap: keep('roadmap', RoadmapView.parse),
      ladder: keep('ladder', LadderRung.parseAll),
      titles: keep('titles', parseTitles),
      routine: routine,
      kept: keep('kept', KeptView.parse),
      // Sized to the routine, which is the reader's own answer to how long they
      // have. `routine()` always answers - the default when none is set - so
      // there is no branch here to forget.
      checkIn: keep('checkIn', CheckIn.parse),
      outlook: keep('outlook', Outlook.parse),
      opCount: reading.opsAfter,
      library: keep('library', LibraryView.parse),
      toDo: keep('toDo', ToDoView.parse),
      diagnoses: keep('diagnose', Diagnosis.parseAll),
      notes: keep('notes', NoteRow.parseAll),
      noteShelf: keep('noteShelf', NoteShelf.parse),
      wanted: keep('wantedNotes', parseWanted),
      usage: keep('usage', UsageView.parse),
      catching: keep('catching', CatchingView.parse),
      connectors: keep('connectors', ConnectorsView.parse),
      composition: keep('composition', CompositionView.parse),
      fit: keep('fitProgress', FitView.parse),
      weightFit: keep('weightFitProgress', WeightFitView.parse),
      sources: keep('sourceCounts', parseSourceCounts),
      yours: yours,
      scene: keep('scene', SceneView.parse),
      party: keep('party', PartyView.parse),
      day: keep('dayWith', DayView.parse),
      ward: keep('wardWith', WardView.parse),
      life: keep('lifeWith', LifeView.parse),
      moved: _moved(a['movedWith']!),
      calendar: a['calendarWith']!,
      resurfaced: keep('resurface', Resurfaced.parse),
      week: keep('week', WeekView.parse),
      ahead: keep('weekAhead', WeekAhead.parse),
      things: keep('things', ThingsView.parse),
      lendToAsk: Asked.parse(a['ask']!).lend,
      signals: parseSignals(a['signals']!),
      tasks: keep('tasks', TasksView.parse),
      practice: keep('practice', PracticeView.parse),
      goals: keep('goals', GoalRow.parseAll),
      spending: keep('spending', Spending.parse),
      letter: keep('letter', Letter.parse),
      health: keep('health', Health.parse),
      letterSoFar: keep('letterSoFar', Letter.parse),
      start: keep('startWith', StartView.parse),
      ready: keep('readyWith', Offer.parseAll),
      firstSteps: keep('firstSteps', FirstStep.parseAll),
      scrollWatch: keep('scrollWatch', ScrollWatch.parse),
      keywords: keep('keywords', parseKeywords),
      watching: reading.watching,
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
    //
    // **Except when starting safe** (ADR-0084): a watcher started by a grant is
    // exactly the shape of the 21 Sep brick, so this launch leaves them all
    // alone until the reader says otherwise.
    if (!_safe) unawaited(_matchWatchers(next.catching));

    // The home screen, last and unawaited: a widget that could not be told is
    // never a reason to slow down the screen the reader is looking at.
    unawaited(Glance.show(next));
    unawaited(Glance.calendar(next));

    // The day's nudges (ADR-0103), replaced whole when they change. Not on a
    // safe start, which starts nothing a log could have asked for.
    if (!_safe) unawaited(nudges.set(next.day.nudges));

    // Stop the scroll (ADR-0157), the log's answer every reread: off in the
    // log clears the phone's check, wherever it was turned off.
    if (!_safe) unawaited(scroll.set(next.scrollWatch));
  }

  /// Asks the phone for last night's sleep, today's screen time and the rest,
  /// and replans when any changed (ADR-0103) - everything, now. For a screen
  /// that just changed a grant or a permission, and for the first open.
  Future<void> sense() => _sensing(fresh: true);

  /// [sense] on coming back: only what is due (ADR-0200). The calendar every
  /// time; screen time and Health Connect when [_askAgain] has passed, a
  /// grant changed, or the last answer came back short.
  Future<void> _senseAgain() => _sensing(fresh: false);

  late final OnePass _sensing = OnePass(_sense);

  /// When each of the phone's sources was last asked.
  final Freshness _asked = Freshness();

  /// How long an answer from Health Connect or Usage access is used again on
  /// coming back. Sleep changes once a day and the plan is drawn to the
  /// quarter hour; five minutes of an old step count is not a wrong plan.
  static const Duration _askAgain = Duration(minutes: 5);

  /// The grants the last pass read under. A change makes every source due.
  String _sensedUnder = '';

  /// What the Sleep API was last told: subscribed, unsubscribed, or not yet
  /// this run (null). Told again only when the grants change it - each
  /// telling is a call into Play services, and *stop* deletes a file.
  bool? _sleepTold;

  /// One pass of [sense], [fresh] or only what is due.
  ///
  /// **Screen time only with the grant in the log** — [Brain.mayWatch] first,
  /// then the system's Usage access. Sleep only where the reader gave Health
  /// Connect the permission; the platform answers no nights otherwise. Neither
  /// is kept past the next question.
  Future<void> _sense({required bool fresh}) async {
    final Brain? brain = _brain;
    if (brain == null || _safe) return;
    final DateTime now = DateTime.now();
    final bool watching = brain.mayWatch;
    final String signals = brain.signals();
    final String under = '$watching $signals';
    if (fresh || under != _sensedUnder) _asked.forget();
    // A subscription does not survive a restart of the phone: told once a
    // run, and again whenever the reader asks for everything.
    if (fresh) _sleepTold = null;
    final bool screenDue = _asked.due('screen', _askAgain, now);
    final bool healthDue = _asked.due('health', _askAgain, now);
    final int? minutes = !watching
        ? null
        : screenDue
        ? await screen.today()
        : _screenMinutes;
    // Each only with its own grant in the log (ADR-0141): the core ignores
    // them otherwise anyway, and asking the phone would still be reading.
    final Map<String, Object?> allowed =
        jsonDecode(signals) as Map<String, Object?>;
    // Sleep too, since ADR-0174: Android's permission alone is not the
    // reader's yes.
    // And the phone's own sensing, for a reader with no watch (ADR-0181):
    // subscribed while both grants stand, and stopped - its nights deleted -
    // the moment either does not.
    final bool sensing = allowed['sleep_sensed'] == true;
    if (sensing != _sleepTold) {
      _sleepTold = sensing;
      unawaited(
        sensing
            ? SleepSensing.start().then((bool ok) {
                // No permission or no Play services yet: try again next time.
                if (!ok) _sleepTold = null;
              })
            : SleepSensing.stop(),
      );
    }
    final String nights = allowed['sleep'] != true
        ? '[]'
        : !healthDue
        ? _nights
        : Rest.encode(
            sensing
                ? SleepSensing.merged(
                    await Rest.read(),
                    await SleepSensing.nights(),
                  )
                : await Rest.read(),
          );
    final List<Map<String, Object?>> workouts = allowed['workouts'] != true
        ? const <Map<String, Object?>>[]
        : healthDue
        ? await Rest.workouts()
        : _workouts;
    final List<Map<String, Object?>> apps = allowed['apps'] != true
        ? const <Map<String, Object?>>[]
        : screenDue
        ? await screen.apps()
        : _apps;
    final int? steps = allowed['steps'] != true
        ? null
        : healthDue
        ? await Rest.steps()
        : _steps;
    if (healthDue) _asked.asked('health', now);
    // A grant with no answer is a Usage access switch still off in Android's
    // settings: asked again on the next return, which is when it arrives.
    if (screenDue && !(watching && minutes == null)) {
      _asked.asked('screen', now);
    }
    _sensedUnder = under;
    // A meeting's name only with the core's yes to names too (ADR-0192):
    // without it the phone does not even ask the calendar for one.
    final List<Map<String, Object?>> busy = allowed['calendar'] == true
        ? await calendarBusy(
            DateTime.now(),
            titles: allowed['meeting_titles'] == true,
          )
        : const <Map<String, Object?>>[];
    if (!mounted) return;
    final bool sameApps = jsonEncode(apps) == jsonEncode(_apps);
    final bool sameBusy = jsonEncode(busy) == jsonEncode(_busy);
    final bool sameWorkouts = jsonEncode(workouts) == jsonEncode(_workouts);
    if (nights == _nights &&
        minutes == _screenMinutes &&
        sameApps &&
        sameBusy &&
        sameWorkouts &&
        steps == _steps) {
      unawaited(_tellTheListener(allowed));
      return;
    }
    _nights = nights;
    _screenMinutes = minutes;
    _apps = apps;
    _steps = steps;
    _busy = busy;
    _workouts = workouts;
    _reread();
    unawaited(_tellTheListener(allowed));
  }

  /// [words] to [number] in WhatsApp, written for the reader to send
  /// (ADR-0182): the core builds the chat's address, and the phone opens it
  /// as it opens any page - no messaging code of our own. A number the core
  /// cannot use goes to the share sheet instead.
  Future<bool> openChat(String number, String words) async {
    final Brain? brain = _brain;
    final String? link = brain == null
        ? null
        : jsonDecode(brain.chatLink(number, words)) as String?;
    return link != null ? openPage(link) : shareText(words);
  }

  /// Messages while the reader is busy (ADR-0182): the core's busy stretches
  /// and replies handed to the phone's listener, which follows them while the
  /// app is closed - or, without the reader's yes, told to read nothing and
  /// delete what it kept. Then what it caught, as the core tells it.
  Future<void> _tellTheListener(Map<String, Object?> allowed) async {
    final Brain? brain = _brain;
    if (brain == null || !Platform.isAndroid) return;
    final bool read = allowed['messages'] == true;
    if (!read) {
      await messaging.configure(read: false, reply: false);
      messaging.digest = null;
      return;
    }
    final Map<String, Object?> busy =
        jsonDecode(brain.busyWith(DateTime.now(), _phone, messaging.words))
            as Map<String, Object?>;
    await messaging.configure(
      read: true,
      reply: allowed['busy_replies'] == true,
      windows: jsonEncode(busy['windows'] ?? const <Object?>[]),
      open: busy['open'] as String?,
    );
    final String caught = await messaging.caught();
    final Brain? still = _brain;
    if (!mounted || still == null) return;
    messaging.digest = BusyDigest.parse(
      still.messagesWith(DateTime.now(), caught),
    );
    // On Today until the reader clears it; deleted on the phone after a day.
    messaging.notify();
  }

  /// Writes `NudgeHeard` for each nudge the phone says has fired and been
  /// answered or let go (ADR-0138). The phone hands each over once.
  Future<void> _heard() async {
    // Done and Later answered on a notification, first: the plan the nudges
    // are set from should already know (ADR-0123).
    final List<String> taps = await inbox.read();
    // A *Stop* from the shade is matched against the running clock, which
    // an earlier launch may have left in its file (ADR-0162).
    if (taps.isNotEmpty) await PracticeClock.load();
    if (mounted && taps.isNotEmpty) {
      int read = 0;
      _act((Brain brain) {
        read = record(brain, taps, _view?.tasks.open ?? const <TaskRow>[]);
      }, asked: false);
      await inbox.clear(read);
    }
    final List<HeardNudge> heard = await nudges.heard();
    if (!mounted || heard.isEmpty) return;
    _act((Brain brain) {
      for (final HeardNudge h in heard) {
        brain.nudgeHeard(kind: h.kind, sent: h.sent, opened: h.opened);
      }
    }, asked: false);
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

  /// The phone's own small model (ADR-0180): whether it is here, and the one
  /// thing it is asked. It writes a call; the core decides the rest.
  final Understanding understanding = Understanding();

  /// Messages while the reader is busy, and texts they ask for (ADR-0182).
  final Messaging messaging = Messaging();

  /// This phone's connectors, or null before the keyring has been opened.
  Lender? get lender => _lender;

  /// Publishes the connectors again after [sense], so the day lent is the
  /// day Today shows (ADR-0175). See [Lender.publishIfStale].
  Future<void> _lendAgain() async {
    await _senseAgain();
    final Brain? brain = _brain;
    final Lender? lender = _lender;
    if (!mounted || brain == null || lender == null) return;
    await lender.publishIfStale(
      BrainLending(brain, phone: _phone),
      DateTime.now(),
    );
  }

  /// Turns a connector on, answering its address - or null when the host could
  /// not be reached, in which case nothing changed. ADR-0089.
  Future<String?> connect(String connector) async {
    final Brain? brain = _brain;
    final Lender? lender = _lender;
    if (brain == null || lender == null) return null;
    final String? address = await lender.turnOn(
      BrainLending(brain, phone: _phone),
      connector,
      DateTime.now(),
    );
    if (mounted) _reread();
    return address;
  }

  /// Turns a connector off: the withdrawal is recorded at once, and the copy is
  /// deleted from the host now or, without a network, on a later launch.
  Future<void> disconnect(String connector) async {
    final Brain? brain = _brain;
    final Lender? lender = _lender;
    if (brain == null || lender == null) return;
    await lender.turnOff(
      BrainLending(brain, phone: _phone),
      connector,
      DateTime.now(),
    );
    if (mounted) _reread();
  }

  /// The party, or null before the keyring has been opened (ADR-0096).
  Party? get party => _party;

  /// Runs [work] against the party and the core, then rereads everything:
  /// the one path by which the party writes an op - a partner pinned or
  /// released - so a screen showing the roster is never behind the log.
  Future<T?> withParty<T>(
    Future<T> Function(Party party, PartyCore core) work,
  ) async {
    final Brain? brain = _brain;
    final Party? party = _party;
    if (brain == null || party == null) return null;
    final T result;
    try {
      result = await work(party, BrainParty(brain));
    } on BrainPoisoned catch (stopped) {
      _reopen(stopped, asked: true);
      return null;
    }
    if (mounted) _reread();
    return result;
  }

  /// Sets how much the party may see, and brings the host up to date with
  /// it at once - so turning sharing off takes the boxes back now, not at the
  /// next launch.
  Future<void> share(String grain) async {
    act((Brain brain) => brain.allowSharing(grain, DateTime.now()));
    await _syncParty();
  }

  Future<void> _syncParty() async {
    final Party? party = _party;
    final Brain? brain = _brain;
    if (party == null || brain == null || !party.signedIn) return;
    await party.sync(BrainParty(brain), DateTime.now());
    if (mounted) _reread();
  }

  /// The link's listening side, for the one sheet that pairs and unpairs.
  LinkListener? get link => _link;

  /// The link's calling side, for the same sheet: join, catch up, re-address.
  LinkCaller? get caller => _caller;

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
