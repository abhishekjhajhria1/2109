/// Curious: the half of the atlas nobody assigned.
///
/// The main Atlas is the syllabus — what a reader took on. This is everything
/// else the graph knows: how a fridge works, why the sky is blue, what a queue
/// actually is. **Same concept graph, same sky.** Reading one writes a
/// `ConceptTouched` at the shallowest depth, so a star lights here exactly as it
/// would from a review, and curiosity and coursework end up on one map.
///
/// It is deliberately *not* a review. Having read an explanation says nothing
/// about being able to recall it a week later, so nothing here touches a
/// schedule and nothing claims you have learned anything. The star is warm
/// because you met the idea, which is all `Seen` has ever meant.
///
/// ## Where the prose comes from
///
/// The core, like every other thing on every other screen. An explanation is a
/// field on the concept in the content bundle and the core answers with it on
/// `brain_concept` — ADR-0034. This screen held its own file of pages for one
/// day, said in this comment that it was a stand-in, and the format grew before
/// a second surface copied it.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/kit.dart' show Pip, drawScale, heatToken;
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/tokens.dart' show Temperature;
import '../shell/grow.dart';
import '../shell/room.dart';

/// The areas, in the order a person browses them rather than alphabetically.
/// Physical first, built second, human last — nearest to furthest from a thing
/// you can touch.
const List<(String, String)> curiousAreas = [
  ('world/light', 'Light and colour'),
  ('world/heat', 'Heat and cold'),
  ('world/motion', 'Motion and forces'),
  ('world/earth', 'Earth and sky'),
  ('world/life', 'Bodies and life'),
  ('world/made', 'Things we built'),
  ('world/signal', 'Signals and secrets'),
  ('world/money', 'Money and people'),
];

/// What the room is called, in its bar.
const String curiousTitle = 'How things work';

/// How the curious half is opened, from wherever.
///
/// One builder, so every way in opens the same thing. **A room since M6**:
/// it is a page of the Atlas it is opened from, left by the back arrow, system
/// back or an edge swipe, with the room's paper ground under it - not a mode
/// with a hand-drawn X of its own (`docs/known-traps.md`, the Curious trap).
abstract final class CuriousDest {
  static Widget builder(BuildContext context) => room(CoreHost.of(context));

  /// The room itself, for a test or the camera to stand up without a core.
  static Widget room(CoreView view) => Room(
    title: curiousTitle,
    child: Curious(view: view),
  );
}

/// Everything in the graph that no syllabus claims: the room's body.
class Curious extends StatelessWidget {
  const Curious({super.key, required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          // Says what it is for and what it is not. Nobody set this, and
          // reading it is not studying.
          'Nothing here is on your path. Read what you like — what you meet '
          'still lights up on your map.',
          style: PaperType.body.copyWith(color: p.inkSoft),
        ),
        for (final (String prefix, String title) in curiousAreas)
          _Area(prefix: prefix, title: title, view: view),
      ],
    );
  }
}

/// One area and the things in it.
class _Area extends StatelessWidget {
  const _Area({required this.prefix, required this.title, required this.view});

  final String prefix;
  final String title;
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    // **The lexicon is the source of what exists.** The surface holds the
    // order of the eight areas and nothing else — no list of topics lives here,
    // so a concept added to the bundle appears without an app change.
    final List<MapEntry<String, String>> topics =
        view.titles.entries
            .where((MapEntry<String, String> e) => e.key.startsWith('$prefix/'))
            .toList()
          ..sort(
            (MapEntry<String, String> a, MapEntry<String, String> b) =>
                a.key.compareTo(b.key),
          );
    if (topics.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: PaperSpace.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PaperLabel(title, gutter: 0),
          for (final MapEntry<String, String> topic in topics)
            _TopicRow(
              concept: topic.key,
              title: topic.value,
              heat: _heatOf(topic.key),
            ),
        ],
      ),
    );
  }

  /// How warm this reader already is on it. Unlit is the ordinary answer and it
  /// is not a reproach — nobody was ever asked to read any of this.
  Heat _heatOf(String concept) {
    for (final MapNode n in view.nodes) {
      if (n.id == concept) return n.heat;
    }
    return Heat.unlit;
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    required this.concept,
    required this.title,
    required this.heat,
  });

  final String concept;
  final String title;
  final Heat heat;

  @override
  Widget build(BuildContext context) {
    final Temperature token = heatToken(heat);
    final bool met = heat != Heat.unlit;
    return PaperRow(
      title: title,
      titleLines: 2,
      // Once read, say so, with the temperature's pip before its word (I-35).
      // Before that say nothing rather than "unread", which would turn a
      // library into a list of things you have not done.
      sub: met ? token.word : null,
      mark: met ? Pip(token, size: 6 * drawScale(context)) : null,
      chevron: true,
      onTap: (BuildContext row) => showCurious(row, concept, title),
    );
  }
}

/// Opens one explanation, grown out of the row it was tapped on.
void showCurious(BuildContext origin, String concept, String title) {
  showGrown(
    origin,
    title: title,
    body: (BuildContext _) => CuriousSheet(concept: concept, title: title),
  );
}

/// One page, and the op that records it was read. The title is the sheet's.
class CuriousSheet extends StatefulWidget {
  const CuriousSheet({super.key, required this.concept, required this.title});

  final String concept;
  final String title;

  @override
  State<CuriousSheet> createState() => _CuriousSheetState();
}

class _CuriousSheetState extends State<CuriousSheet> {
  String? _page;
  bool _recorded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_recorded) return;
    _recorded = true;

    final CoreHostState? host = CoreHost.maybeActOn(context);
    final DateTime now = DateTime.now();

    // `brain_concept` is a synchronous FFI read, like the concept sheet's, so
    // the page is here before the first frame and there is no loading state to
    // draw. Read once rather than on every rebuild this sheet is subject to.
    final String? json = host?.brain?.concept(widget.concept, now);
    if (json != null) _page = ConceptView.parse(json).explanation;

    // **Opening is meeting it.** There is no scroll threshold and no timer,
    // because both would be guesses dressed as measurements, and `Seen` is the
    // shallowest depth there is — it claims only that the idea was in front of
    // you.
    //
    // Deferred to after this frame: `act` re-reads every projection and calls
    // setState on the CoreHost, and doing that while this sheet is still
    // mounting is a setState-during-build error that breaks the frame and
    // repeats every frame into a hang. `now` is captured here on purpose — it
    // is the moment the sheet opened, not the moment the callback runs.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) host?.act((brain) => brain.readConcept(widget.concept, now));
    });
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _page ?? 'There is no explanation for this one yet.',
          style: PaperType.body.copyWith(color: p.ink, height: 1.55),
        ),
        const SizedBox(height: PaperSpace.s4),
        Text(
          'Met. It is on your map now.',
          style: PaperType.small.copyWith(color: p.inkSoft),
        ),
      ],
    );
  }
}
