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
/// ## Why the prose is in a file the surface reads
///
/// The core's content format has no field for an explanation — concepts carry a
/// title, cards carry a prompt and an answer, and that is all. Adding prose is a
/// content-format bump and an ADR. Until then the explanations live beside the
/// bundle in `content/curious-pages.json` and are read here. **This is a
/// stand-in and should not spread**: nothing else on any surface may hold
/// content, and the moment a second kind of prose wants a home the format
/// should grow instead.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/glyph.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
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

/// The explanations, loaded once.
///
/// Cached in a static rather than fetched per screen: it is a small asset that
/// never changes at runtime, and re-reading it on every open would make opening
/// a page an async operation for no reason.
class CuriousPages {
  static Map<String, String>? _pages;

  static Future<Map<String, String>> load() async {
    final Map<String, String>? had = _pages;
    if (had != null) return had;
    try {
      final Object? parsed = jsonDecode(
        await rootBundle.loadString('content/curious-pages.json'),
      );
      final Object? pages =
          parsed is Map<String, dynamic> ? parsed['pages'] : null;
      final Map<String, String> read = <String, String>{};
      if (pages is Map<String, dynamic>) {
        pages.forEach((String id, Object? text) {
          if (text is String) read[id] = text;
        });
      }
      return _pages = read;
    } on Object {
      // An app that cannot read its own explanations still runs; the list is
      // drawn and the pages say so.
      return _pages = const <String, String>{};
    }
  }

  static String? of(String conceptId) => _pages?[conceptId];
}

/// How the curious half is opened, from wherever.
///
/// One builder, so the button on Atlas and the row at the bottom of Today
/// cannot drift into opening two different things.
abstract final class CuriousDest {
  static Widget builder(BuildContext context) => _CuriousSheet();
}

class _CuriousSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Curious(view: CoreHost.of(context));
}

/// Everything in the graph that no syllabus claims.
class Curious extends StatelessWidget {
  const Curious({super.key, required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);

    return CustomScrollView(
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
                  Text(
                    'How things work',
                    style: Typo.hero(context).copyWith(color: p.ink),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    // Says what it is for and what it is not. Nobody set this,
                    // and reading it is not studying.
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
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(title),
          Panel(
            children: [
              for (int i = 0; i < topics.length; i++) ...[
                if (i > 0)
                  RowRule(inset: RowRule.forRow(context, hasTile: true)),
                _TopicRow(
                  concept: topics[i].key,
                  title: topics[i].value,
                  heat: _heatOf(topics[i].key),
                ),
              ],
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
    final Palette p = Skin.of(context);
    final Temperature token = heatToken(heat);
    return AppRow(
      title: title,
      // Once read, say so. Before that say nothing rather than "unread", which
      // would turn a library into a list of things you have not done.
      subtitle: heat == Heat.unlit ? null : token.word,
      leading: Tile(spec: Glyphs.map, color: p.of(token)),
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
  bool _loaded = false;
  bool _recorded = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final Map<String, String> pages = await CuriousPages.load();
    if (!mounted) return;
    setState(() {
      _page = pages[widget.concept];
      _loaded = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_recorded) return;
    _recorded = true;
    // **Opening is meeting it.** There is no scroll threshold and no timer,
    // because both would be guesses dressed as measurements, and `Seen` is the
    // shallowest depth there is — it claims only that the idea was in front of
    // you.
    CoreHost.maybeActOn(
      context,
    )?.act((brain) => brain.readConcept(widget.concept, DateTime.now()));
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.title,
          style: Typo.title(context).copyWith(color: p.ink),
        ),
        const SizedBox(height: 16),
        Text(
          _loaded
              ? (_page ?? 'There is no explanation for this one yet.')
              : '…',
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
