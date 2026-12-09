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
/// ## In Today's language (ADR-0207)
///
/// The room's own head carries the name, with one ink *Map* at its far end,
/// and turns to glass once the list scrolls under it. On the map the head's
/// arrow comes back here, and so does system back (ADR-0208) - the owner, 9
/// Dec 2026: *"Once map is opened a small back arrow next to atlas can to the
/// work of getting back to list"*. A List and Map choice on both heads said
/// the same thing as that arrow. The search is
/// a paper field, and each district is a block: its name, what is held of it
/// in words, a thin bar in the temperatures' colours, and its concepts as
/// rows when opened.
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
import '../design/kit.dart'
    show Pip, bottomRoom, drawScale, heatToken, temperatureColour;
import '../design/paper/kit.dart';
import '../design/paper/pict.dart';
import '../design/paper/tile.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/zone.dart';
import '../sheets/concept.dart';
import '../shell/room.dart';
import '../shell/shell.dart' show ShellScope;
import '../shell/target.dart';
import 'atlas.dart';

/// The Atlas room: the list, or the map behind it.
///
/// **Back from the map is the list** (ADR-0208): the map's arrow, and system
/// back while the map is up, come here, and only back from the list leaves
/// the room. A screen that asked for a place on the map gets the same: one
/// back to the list, one more to leave.
class AtlasHome extends StatefulWidget {
  const AtlasHome({super.key, required this.view});

  final CoreView view;

  @override
  State<AtlasHome> createState() => _AtlasHomeState();
}

class _AtlasHomeState extends State<AtlasHome> {
  bool _map = false;

  /// The shell system back was claimed from, kept for [dispose], where an
  /// inherited lookup is no longer allowed. Null where the room stands
  /// without a shell, as in a test or the camera.
  ShellScope? _shell;

  /// System back while the map is up: the list, as the arrow does. Not
  /// ours on the list, where back leaves the room as in every other.
  bool _toList() {
    if (!mounted || !_map) return false;
    setState(() => _map = false);
    return true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shell == null) {
      _shell = context.getInheritedWidgetOfExactType<ShellScope>();
      _shell?.claimBack(_toList);
    }
    // **A screen that asked for a place on the map gets the map**: Today's
    // rows aim at a concept, and the map is what flies to it.
    if (MapTarget.of(context)?.value != null && !_map) {
      _map = true;
    }
  }

  @override
  void dispose() {
    _shell?.releaseBack(_toList);
    super.dispose();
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

  /// Shows the map. Null where there is none, and then the head offers no
  /// choice of view.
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

  /// Whether the list has scrolled under the head, which is glass while it
  /// has.
  bool _under = false;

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
    final Paper p = Paper.of(context);
    final CoreView view = widget.view;
    final Territory t = view.territory;
    final double top = MediaQuery.paddingOf(context).top;
    final double gutter = PaperSpace.gutterFor(
      MediaQuery.sizeOf(context).width,
    );
    final String query = _query.text.trim();
    final VoidCallback? onMap = widget.onMap;
    final Size mapButton = onMap == null
        ? Size.zero
        : InkButton.sizeFor(context, _mapWord);
    final double head = RoomHead.heightFor(
      context,
      title: atlasTitle,
      trailingWidth: mapButton.width,
      trailingHeight: mapButton.height,
    );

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

    return PaperGround(
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (ScrollUpdateNotification n) {
                final bool under = n.metrics.pixels > 0.5;
                if (under != _under) setState(() => _under = under);
                return false;
              },
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: <Widget>[
                  SliverToBoxAdapter(
                    child: Measured(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: gutter,
                          right: gutter,
                          top: top + head + PaperSpace.s2,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            PaperField(
                              controller: _query,
                              hint: 'Find a topic',
                              action: TextInputAction.search,
                              capitalization: TextCapitalization.none,
                              clear: true,
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: PaperSpace.s4),
                            if (query.isEmpty &&
                                followed.isNotEmpty) ...<Widget>[
                              PaperChoice<bool>(
                                options: const <(bool, String)>[
                                  (false, 'Your paths'),
                                  (true, 'Everything'),
                                ],
                                chosen: _everything,
                                onChoose: (bool all) =>
                                    setState(() => _everything = all),
                              ),
                              const SizedBox(height: PaperSpace.s4),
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
                            left: gutter,
                            right: gutter,
                            bottom: bottomRoom(context) + PaperSpace.s5,
                          ),
                          child: _Found(found: _find(query)),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.only(
                        bottom: bottomRoom(context) + PaperSpace.s5,
                      ),
                      sliver: SliverList.builder(
                        itemCount: districts.length,
                        itemBuilder: (BuildContext context, int i) {
                          final District d = districts[i];
                          return Measured(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                gutter,
                                0,
                                gutter,
                                PaperSpace.tileGap,
                              ),
                              child: _DistrictBlock(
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
              ),
            ),
          ),
          // The room's head, glass once the list is under it; the status
          // bar's inset solid above it (I-86).
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ColoredBox(
                  color: p.ground,
                  child: SizedBox(height: top),
                ),
                RoomHead(
                  title: atlasTitle,
                  onBack: RoomScope.backOf(context),
                  under: _under,
                  trailing: onMap == null
                      ? null
                      : Semantics(
                          hint: 'Every concept as a map',
                          child: InkButton(label: _mapWord, onTap: onMap),
                        ),
                  trailingWidth: mapButton.width,
                  trailingHeight: mapButton.height,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The list's way to the map: one ink button at the head's far end
/// (ADR-0208).
const String _mapWord = 'Map';

/// What the search found, as rows in a block.
class _Found extends StatelessWidget {
  const _Found({required this.found});

  final List<FoundConcept> found;

  @override
  Widget build(BuildContext context) {
    if (found.isEmpty) return const PaperEmpty('No topic is called that.');
    final double pip = 6 * drawScale(context);
    return PaperBlock(
      pad: const EdgeInsets.symmetric(horizontal: PaperSpace.tilePad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < found.length; i++)
            PaperRow(
              title: found[i].title,
              // The temperature as a dot and its word (I-35).
              sub: heatToken(found[i].heat).word,
              mark: Pip(heatToken(found[i].heat), size: pip),
              chevron: true,
              rule: i < found.length - 1,
              onTap: (_) => showConcept(context, found[i].id),
            ),
        ],
      ),
    );
  }
}

/// One district, as a block: its name, what is held of it in words and as a
/// thin bar, and its concepts as rows when open.
class _DistrictBlock extends StatelessWidget {
  const _DistrictBlock({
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

  /// The order the temperatures are said and drawn in: what is held first.
  static const List<Heat> _order = <Heat>[
    Heat.mastered,
    Heat.encoded,
    Heat.seen,
    Heat.cooling,
    Heat.unlit,
  ];

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double pip = 6 * drawScale(context);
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
      for (final Heat h in _order)
        if ((counts[h] ?? 0) > 0)
          '${counts[h]} ${heatToken(h).word.toLowerCase()}',
    ].join(' · ');

    final Widget head = Semantics(
      button: true,
      expanded: open,
      label: '$name, $held',
      excludeSemantics: true,
      child: PaperPress(
        button: false,
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: PaperSpace.tilePad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PaperType.body.copyWith(
                        color: p.ink,
                        fontWeight: FontWeight.w600,
                        fontVariations: const <FontVariation>[
                          FontVariation('wght', 600),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: PaperSpace.s2),
                  // Turns down when open: the block has opened, not left.
                  AnimatedRotation(
                    turns: open ? 0.25 : 0,
                    duration: PaperMs.of(PaperMs.fade),
                    child: PenView(
                      PenMarks.chevron,
                      size: 20,
                      color: p.inkFaint,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                held,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PaperType.small.copyWith(color: p.inkSoft),
              ),
              const SizedBox(height: PaperSpace.s2),
              // The same counts as a bar, each temperature in its colour,
              // its word in the line above (I-35).
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 6,
                  // **Stretched**: a `ColoredBox` with no child takes the
                  // least height it is offered, and a `Row` offers none.
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final Heat h in _order)
                        if ((counts[h] ?? 0) > 0)
                          Expanded(
                            flex: counts[h]!,
                            child: ColoredBox(
                              color: h == Heat.unlit
                                  ? p.sunk
                                  : temperatureColour(context, heatToken(h)),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return PaperBlock(
      pad: const EdgeInsets.symmetric(horizontal: PaperSpace.tilePad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          head,
          if (open) ...<Widget>[
            Container(height: 1, color: p.hairline),
            for (int i = 0; i < places.length; i++)
              PaperRow(
                title: _title(places[i].id),
                sub: heatToken(heat[places[i].id] ?? Heat.unlit).word,
                mark: Pip(
                  heatToken(heat[places[i].id] ?? Heat.unlit),
                  size: pip,
                ),
                chevron: true,
                rule: i < places.length - 1,
                onTap: (_) => showConcept(context, places[i].id),
              ),
          ],
        ],
      ),
    );
  }
}
