/// The Atlas, list first (ADR-0140).
///
/// The one sentence: **what is there to know, and where do I stand in it?**
///
/// The owner, 20 Oct 2026: *"the atlas section is hard to scroll and dive
/// through the colour and graph we use to show things is hard to read and
/// access"*. The map stays one tap away; what opens is a list: a search that
/// finds a topic by half a word, the districts on the reader's paths, each
/// saying in words how much of it is held, and each opening to its concepts in
/// the order they stand on one another. One axis to scroll, every row a
/// widget TalkBack reads, every temperature a word beside its colour (I-35).
///
/// ## What is decided where
///
/// The search is the core's (`brain_find_concepts`), and every temperature is
/// the core's (`brain_map_nodes`). The districts and their order are the shape
/// of the syllabus the surface already holds for the map (`Territory`,
/// ADR-0036) - a property of the content, identical for every reader. The
/// counts under a district are the core's temperatures, added up for that
/// district and nothing more.
library;

import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/territory.dart';
import '../core/view.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/paper/kit.dart' show PaperChoice;
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/concept.dart';
import '../shell/target.dart';
import 'atlas.dart';

/// The third destination: the list, or the map behind it.
class AtlasHome extends StatefulWidget {
  const AtlasHome({super.key, required this.view});

  final CoreView view;

  @override
  State<AtlasHome> createState() => _AtlasHomeState();
}

class _AtlasHomeState extends State<AtlasHome> {
  bool _map = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // **A screen that asked for a place on the map gets the map**: Today's
    // rows aim at a concept, and the map is what flies to it.
    if (MapTarget.of(context)?.value != null && !_map) {
      _map = true;
    }
  }

  @override
  Widget build(BuildContext context) => _map
      ? Atlas(view: widget.view, onList: () => setState(() => _map = false))
      : AtlasList(view: widget.view, onMap: () => setState(() => _map = true));
}

/// The list.
class AtlasList extends StatefulWidget {
  const AtlasList({super.key, required this.view, this.onMap, this.find});

  final CoreView view;

  /// Shows the map. Null where there is none, and then no link is drawn.
  final VoidCallback? onMap;

  /// What the search finds. Null in the app, which asks the core.
  final List<FoundConcept> Function(String query)? find;

  @override
  State<AtlasList> createState() => _AtlasListState();
}

class _AtlasListState extends State<AtlasList> {
  final TextEditingController _query = TextEditingController();

  /// Whether every district shows, or only those on the reader's paths.
  bool _everything = false;

  /// The districts opened, by key. Kept while the destination is alive.
  final Set<String> _open = <String>{};

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<FoundConcept> _find(String query) {
    final List<FoundConcept> Function(String)? find = widget.find;
    if (find != null) return find(query);
    final String? raw = CoreHost.maybeActOn(
      context,
    )?.brain?.findConcepts(query);
    return raw == null ? const <FoundConcept>[] : FoundConcept.parseAll(raw);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final CoreView view = widget.view;
    final Territory t = view.territory;
    final double top = MediaQuery.paddingOf(context).top;
    final String query = _query.text.trim();

    final Map<String, Heat> heat = <String, Heat>{
      for (final MapNode n in view.nodes) n.id: n.heat,
    };
    // **On your paths**: the concepts the followed roadmaps name.
    final Set<String> followed = <String>{
      for (final String exam in view.today.exams) ...?t.syllabi[exam],
    };
    final bool scoped = !_everything && followed.isNotEmpty;
    final List<District> districts = <District>[
      for (final District d in t.districts)
        if (!scoped ||
            d.places.any((int i) => followed.contains(t.places[i].id)))
          d,
    ];

    return CustomScrollView(
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Measured(
            child: Padding(
              padding: EdgeInsets.only(
                left: M.margin,
                right: M.margin,
                top: top + 18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Atlas',
                          style: Typo.hero(context).copyWith(color: p.ink),
                        ),
                      ),
                      if (widget.onMap != null) _MapLink(onTap: widget.onMap!),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Writing(
                    controller: _query,
                    hint: 'Find a topic',
                    action: TextInputAction.search,
                    capitalization: TextCapitalization.none,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  if (query.isEmpty && followed.isNotEmpty) ...<Widget>[
                    PaperChoice<bool>(
                      options: const <(bool, String)>[
                        (false, 'Your paths'),
                        (true, 'Everything'),
                      ],
                      chosen: _everything,
                      onChoose: (bool all) => setState(() => _everything = all),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (query.isNotEmpty)
          SliverToBoxAdapter(
            child: Measured(
              child: Padding(
                padding: EdgeInsets.only(
                  left: M.margin,
                  right: M.margin,
                  bottom: bottomRoom(context) + 24,
                ),
                child: _Found(found: _find(query)),
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.only(bottom: bottomRoom(context) + 24),
            sliver: SliverList.builder(
              itemCount: districts.length,
              itemBuilder: (BuildContext context, int i) {
                final District d = districts[i];
                return Measured(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: M.margin),
                    child: _DistrictRows(
                      territory: t,
                      district: d,
                      heat: heat,
                      titles: view.titles,
                      open: _open.contains(d.key),
                      onToggle: () => setState(() {
                        if (!_open.remove(d.key)) _open.add(d.key);
                      }),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// *Map*, in the action colour: the other view of the same world.
class _MapLink extends StatelessWidget {
  const _MapLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: 'Show the map',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: M.touch * drawScale(context)),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          child: Text(
            'Map',
            style: weighted(Typo.body, 600).copyWith(color: p.accent),
          ),
        ),
      ),
    );
  }
}

/// What the search found.
class _Found extends StatelessWidget {
  const _Found({required this.found});

  final List<FoundConcept> found;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    if (found.isEmpty) {
      return Text(
        'No topic is called that.',
        style: Typo.body.copyWith(color: p.inkSoft),
      );
    }
    return Ledger(
      children: <Widget>[
        for (final FoundConcept c in found)
          AppRow(
            flat: true,
            title: c.title,
            temperature: heatToken(c.heat),
            subtitle: heatToken(c.heat).word,
            onTap: () => showConcept(context, c.id),
          ),
      ],
    );
  }
}

/// One district: its name and what is held of it, and its concepts when open.
class _DistrictRows extends StatelessWidget {
  const _DistrictRows({
    required this.territory,
    required this.district,
    required this.heat,
    required this.titles,
    required this.open,
    required this.onToggle,
  });

  final Territory territory;
  final District district;
  final Map<String, Heat> heat;
  final Map<String, String> titles;
  final bool open;
  final VoidCallback onToggle;

  String _title(String id) => titles[id] ?? id.split('/').last;

  @override
  Widget build(BuildContext context) {
    final List<Place> places = <Place>[
      for (final int i in district.places) territory.places[i],
    ]..sort((Place a, Place b) => a.depth.compareTo(b.depth));
    final Map<Heat, int> counts = <Heat, int>{};
    for (final Place place in places) {
      final Heat h = heat[place.id] ?? Heat.unlit;
      counts[h] = (counts[h] ?? 0) + 1;
    }
    // **The name the content gives it, or its first two topics**: an id made
    // into words is what drew `Db` and `Ml` on the map (ADR-0036).
    final String name =
        district.name ??
        places.take(2).map((Place pl) => _title(pl.id)).join(', ');
    final String held = <String>[
      for (final Heat h in <Heat>[
        Heat.mastered,
        Heat.encoded,
        Heat.seen,
        Heat.cooling,
        Heat.unlit,
      ])
        if ((counts[h] ?? 0) > 0)
          '${counts[h]} ${heatToken(h).word.toLowerCase()}',
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          expanded: open,
          child: AppRow(
            flat: true,
            title: name,
            subtitle: held,
            subtitleLines: 2,
            onTap: onToggle,
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: Ledger(
              children: <Widget>[
                for (final Place place in places)
                  AppRow(
                    flat: true,
                    title: _title(place.id),
                    temperature: heatToken(heat[place.id] ?? Heat.unlit),
                    subtitle: heatToken(heat[place.id] ?? Heat.unlit).word,
                    onTap: () => showConcept(context, place.id),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
