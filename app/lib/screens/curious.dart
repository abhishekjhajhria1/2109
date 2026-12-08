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
import '../design/glyph.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/paper/kit.dart' show PaperGround;
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../shell/shell.dart';
import '../shell/sheet.dart';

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

/// How the curious half is opened, from wherever.
///
/// One builder, so the button on Atlas and the row at the bottom of Today
/// cannot drift into opening two different things.
abstract final class CuriousDest {
  static Widget builder(BuildContext context) => _CuriousSheet();
}

class _CuriousSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Curious(view: CoreHost.of(context));
}

/// Everything in the graph that no syllabus claims.
class Curious extends StatelessWidget {
  const Curious({super.key, required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);

    // **A mode owns the whole window, so it paints the whole window.** This is
    // pushed with `pushSheet` rather than `showSheet`, which means it is handed
    // to the shell's `Positioned.fill` with no panel and no scrim around it. It
    // drew a bare scroll view for a while, and the destination underneath - a
    // full screen of its own text - showed straight through it. Review, the
    // only other mode pushed this way, has always had its ground.
    return PaperGround(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Measured(
              child: Padding(
                padding: EdgeInsets.only(
                  left: M.margin,
                  right: M.margin,
                  top: MediaQuery.paddingOf(context).top + 12,
                  bottom: bottomRoom(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // **A drawn way out, not only system back.** A mode is not
                    // a sheet: there is no scrim to tap and no handle to pull,
                    // and the shell has no Navigator, so on iOS - which has no
                    // back button and cannot edge-swipe a widget that is not a
                    // route - this screen was a room with no door.
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        button: true,
                        label: 'Close',
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => ShellScope.of(context).dismissTop(),
                          child: const Padding(
                            padding: EdgeInsets.only(right: 12, bottom: 12),
                            child: _CloseMark(),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      'How things work',
                      style: Typo.hero(context).copyWith(color: p.ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      // Says what it is for and what it is not. Nobody set
                      // this, and reading it is not studying.
                      'Nothing here is on your path. Read what you like — what '
                      'you meet still lights up on your map.',
                      style: Typo.body.copyWith(color: p.inkSoft),
                    ),
                    for (final (String prefix, String title) in curiousAreas)
                      _Area(prefix: prefix, title: title, view: view),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The X, at the weight the rest of the screen is drawn at.
class _CloseMark extends StatelessWidget {
  const _CloseMark();

  @override
  Widget build(BuildContext context) =>
      Glyph(Glyphs.close, size: 18, color: Skin.of(context).inkSoft);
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
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(title),
          Ledger(
            children: [
              for (final MapEntry<String, String> topic in topics)
                _TopicRow(
                  concept: topic.key,
                  title: topic.value,
                  heat: _heatOf(topic.key),
                ),
            ],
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
    return AppRow(
      flat: true,
      title: title,
      // Once read, say so. Before that say nothing rather than "unread", which
      // would turn a library into a list of things you have not done.
      subtitle: heat == Heat.unlit ? null : token.word,
      temperature: heat == Heat.unlit ? null : token,
      onTap: () => showCurious(context, concept, title),
    );
  }
}

/// Opens one explanation.
void showCurious(BuildContext context, String concept, String title) {
  showSheet(
    context,
    (BuildContext _) => CuriousSheet(concept: concept, title: title),
  );
}

/// One page, and the op that records it was read.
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
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.title, style: Typo.title(context).copyWith(color: p.ink)),
        const SizedBox(height: 16),
        Text(
          _page ?? 'There is no explanation for this one yet.',
          style: Typo.body.copyWith(color: p.ink, height: 1.55),
        ),
        const SizedBox(height: 18),
        Text(
          'Met. It is on your map now.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
      ],
    );
  }
}
