/// The territory: every place on the map, whether or not the reader has been
/// there.
///
/// ## Why this is read on the surface and not asked of the core
///
/// `brain_map_nodes` answers **only concepts the reader has touched**, and says
/// so in its own comment: *"the unlit remainder of a syllabus is the caller's to
/// draw from its own copy — shipping thousands of untouched nodes across this
/// boundary on every render would be wasteful when none of them have changed."*
/// A map of only the places you have already been is not a map, it is a
/// scrapbook. So the surface holds the copy the core told it to hold, and joins
/// the two: the *shape* of the world comes from the content bundle, and every
/// *claim about the reader* — temperature, recall — still comes from the core
/// and from nowhere else.
///
/// The one thing genuinely missing from the boundary is **edges**. The core has
/// them (`ConceptGraph::edges`) and no wire function exposes them, so they are
/// parsed here from the same bundle text the core was handed. That is a stated
/// debt, not a design: the day `brain_map_edges` exists, [Territory.from] takes
/// its links from there and the parsing below goes away. Nothing else in this
/// file would change, because none of it is a decision — it is one shape read
/// twice.
///
/// **Nothing here is computed about a person.** Depth is a property of the
/// syllabus, districts are a property of the ids, and both are identical for
/// every reader on earth. If you find yourself wanting to put a recall or a due
/// date in this file, it belongs in the core.
library;

import 'package:flutter/foundation.dart' show immutable;

/// The district every topic a reader named for themselves is filed in.
///
/// The core mints their ids under `yours/` and the surface under
/// `yours/topics/`, so the two-segment rule that files every other concept
/// puts all of them here (ADR-0090).
const String ownDistrict = 'yours/topics';

/// A typed relation between two places.
///
/// Only [requires] constrains learning order, and only [requires] contributes to
/// [Place.depth] — an untyped "these are related" link is what made every other
/// knowledge graph's picture useless.
enum LinkKind {
  /// `from` must be understood before `to`. **`from` is the foundation**, which
  /// is the opposite of how the word reads in the JSON and is exactly how the
  /// core stores it: `prerequisites_of` walks *incoming* edges.
  requires,

  /// `to` is a piece of `from`.
  partOf,

  /// `to` is an instance of `from`.
  exampleOf,

  /// `from` and `to` are in tension — **worth surfacing, not resolving**.
  ///
  /// The core has had `EdgeKind::Contradicts` since it was written and
  /// `map_edges` has always sent the string; this enum did not have the
  /// variant, so `parse` fell through to `null` and **29 authored edges were
  /// dropped at the boundary on every launch**. Nothing failed: the drop is
  /// what the comment below describes as correct behaviour for a kind this
  /// build has no drawing for, and it had no drawing because nobody noticed it
  /// was arriving. Found 23 Sep 2026 by counting the content against what the
  /// map drew.
  ///
  /// It is the one relation that is **not** a connection. Two ideas in tension
  /// are not joined by a road; the ground between them is where the reader has
  /// to do the work, and the map says so by drawing a break rather than a link.
  contradicts;

  static LinkKind? parse(String? name) => switch (name) {
    'requires' => LinkKind.requires,
    'part_of' => LinkKind.partOf,
    'example_of' => LinkKind.exampleOf,
    'contradicts' => LinkKind.contradicts,
    // An unknown kind is dropped rather than guessed. A bundle written by a
    // newer build may carry a relation this one has no drawing for, and drawing
    // it as a prerequisite would put a road on the map that nobody laid.
    _ => null,
  };
}

/// One road between two places, by index rather than by id.
///
/// Indices, because the painter walks every link on every frame and a map
/// lookup per link per frame is the difference between a smooth pan and a
/// stuttering one.
@immutable
class Link {
  const Link(this.from, this.to, this.kind);

  /// Index into [Territory.places] of the foundation.
  final int from;

  /// Index into [Territory.places] of what stands on it.
  final int to;

  /// What kind of relation it is.
  final LinkKind kind;
}

/// One concept, as a place on the map.
@immutable
class Place {
  const Place({required this.id, required this.district, required this.depth});

  /// The concept id. The join to everything the core says about it.
  final String id;

  /// Index into [Territory.districts].
  final int district;

  /// The longest chain of prerequisites behind this place, in steps.
  ///
  /// **A property of the syllabus, never of the reader.** Zero means nothing
  /// has to be understood first — where a beginner can actually start — and it
  /// is what puts foundations at the centre of a district and advanced work at
  /// its rim.
  final int depth;
}

/// A cluster of places that share the first two segments of their id.
///
/// `quant/arithmetic/primes` and `quant/arithmetic/remainders` are in the same
/// district; `quant/algebra/…` is next door. The id is doing this work because
/// the id is the only grouping the content actually authors, and inventing a
/// second one on the surface would be a second source of truth about what
/// belongs with what.
@immutable
class District {
  const District({
    required this.key,
    required this.region,
    required this.name,
    required this.places,
  });

  /// `tech/dsa`.
  final String key;

  /// `tech` — index into [Territory.regions].
  final int region;

  /// What to call it, or null when nothing in the content names it.
  ///
  /// **Read from the exam that covers it**, exactly as exam names themselves
  /// are read from the bundle rather than from a table on the surface. A
  /// district no exam covers is drawn with no name rather than with a word
  /// assembled from its id — `Db`, `Ml`, `Pm` and `Cs` are what that assembly
  /// produces, and an unnamed shape is better than four wrong ones.
  final String? name;

  /// Indices into [Territory.places], in drawing order.
  final List<int> places;
}

/// The top-level segment of an id: `quant`, `tech`, `world`, `life`.
@immutable
class Region {
  const Region({
    required this.key,
    required this.districts,
    required this.places,
  });

  /// `tech`.
  final String key;

  /// Indices into [Territory.districts].
  final List<int> districts;

  /// Every place in the region, for the outermost contour.
  final List<int> places;
}

/// Every place the content knows, grouped, ordered and joined.
///
/// Built once when the content is loaded and never rebuilt, because it cannot
/// change without the content changing.
@immutable
class Territory {
  const Territory({
    required this.places,
    required this.links,
    required this.districts,
    required this.regions,
    required this.indexOf,
    required this.maxDepth,
    this.syllabi = const <String, List<String>>{},
  });

  /// A world with nothing in it. Day one, before the bundle has parsed, and the
  /// only thing the camera needs to photograph an empty map.
  static const Territory empty = Territory(
    places: <Place>[],
    links: <Link>[],
    districts: <District>[],
    regions: <Region>[],
    indexOf: <String, int>{},
    maxDepth: 0,
  );

  /// Every concept, ordered by id so the layout is identical on every device.
  final List<Place> places;

  /// Every road, by place index.
  final List<Link> links;

  /// Clusters, ordered by key.
  final List<District> districts;

  /// Territories, ordered by key.
  final List<Region> regions;

  /// Concept id to index into [places].
  final Map<String, int> indexOf;

  /// The deepest chain anywhere, so a caller can normalise without a second
  /// pass over the graph.
  final int maxDepth;

  /// Each roadmap's own concepts, by exam id, sorted — what a sigil is drawn
  /// from (ADR-0054).
  ///
  /// **Read from the overlay, never inferred from ids**, for the reason
  /// districts are named from exams: which concepts a roadmap teaches is what
  /// its curator wrote, and a concept from another bundle it leans on is on it
  /// as much as one of its own.
  final Map<String, List<String>> syllabi;

  /// Whether there is anything to draw.
  bool get isEmpty => places.isEmpty;

  /// What [concept] stands on: the foundations of its `requires` links, by id,
  /// sorted so the answer is the same on every device.
  ///
  /// The same edges the Atlas traces, which is the point — the neighbourhood
  /// drawn above a review question must be the one the map would draw.
  List<String> standsOn(String concept) {
    final int? at = indexOf[concept];
    if (at == null) return const <String>[];
    return <String>[
      for (final Link l in links)
        if (l.kind == LinkKind.requires && l.to == at) places[l.from].id,
    ]..sort();
  }

  /// Builds the territory from the parsed halves of a content bundle.
  ///
  /// Takes the already-decoded lists rather than the JSON text, because the
  /// bundle has been decoded once already to be concatenated for the core and
  /// decoding it a second time on the launch path is a second parse of half a
  /// megabyte for nothing.
  static Territory from({
    required List<Object?> concepts,
    required List<Object?> edges,
    required List<Object?> exams,
  }) {
    // Sorted, and sorted here rather than relied on from the file. The layout is
    // a pure function of this order, so two bundles concatenated in a different
    // sequence must still produce the same map — otherwise a reader who gets a
    // corrected bundle from the server wakes up to a world that has moved, and
    // the spatial memory the map exists to build is gone.
    final List<String> ids = <String>{
      for (final Object? c in concepts)
        if (c is Map<String, dynamic> && c['id'] is String) c['id'] as String,
    }.toList()..sort();
    if (ids.isEmpty) return empty;

    final Map<String, int> indexOf = <String, int>{
      for (int i = 0; i < ids.length; i++) ids[i]: i,
    };

    // Links, dropping anything with an end this build has never heard of. A
    // bundle may reference a concept another bundle was meant to provide, and a
    // half-loaded road is worse than no road: it draws a line to a place that
    // is not on the map.
    final List<Link> links = <Link>[];
    for (final Object? e in edges) {
      if (e is! Map<String, dynamic>) continue;
      final int? from = indexOf[e['from']];
      final int? to = indexOf[e['to']];
      final LinkKind? kind = LinkKind.parse(e['kind'] as String?);
      if (from == null || to == null || kind == null || from == to) continue;
      links.add(Link(from, to, kind));
    }

    final List<int> depth = _depths(ids.length, links);

    // Districts and regions, from the id. Two segments make a district and one
    // makes a region; an id with a single segment is its own district inside
    // its own region rather than being dropped, because a concept that exists
    // must appear somewhere on the map.
    final Map<String, List<int>> byDistrict = <String, List<int>>{};
    for (int i = 0; i < ids.length; i++) {
      final List<String> parts = ids[i].split('/');
      final String key = parts.length >= 2
          ? '${parts[0]}/${parts[1]}'
          : parts.first;
      (byDistrict[key] ??= <int>[]).add(i);
    }

    final List<String> districtKeys = byDistrict.keys.toList()..sort();
    final Map<String, String> named = _namesFromExams(
      exams: exams,
      indexOf: indexOf,
      byDistrict: byDistrict,
    );
    // **The reader's own topics** (ADR-0090) are one district no exam covers,
    // so no exam can name it. It is named for whose it is - the one district
    // on the map a curator did not draw.
    if (byDistrict.containsKey(ownDistrict)) {
      named[ownDistrict] = 'Your own topics';
    }

    final Map<String, List<int>> byRegion = <String, List<int>>{};
    for (int d = 0; d < districtKeys.length; d++) {
      (byRegion[districtKeys[d].split('/').first] ??= <int>[]).add(d);
    }
    final List<String> regionKeys = byRegion.keys.toList()..sort();
    final Map<String, int> regionIndex = <String, int>{
      for (int i = 0; i < regionKeys.length; i++) regionKeys[i]: i,
    };

    final List<District> districts = <District>[
      for (final String key in districtKeys)
        District(
          key: key,
          region: regionIndex[key.split('/').first]!,
          name: named[key],
          // Sorted by depth then id: the sunflower that places them puts the
          // first at the centre, so foundations land in the middle of a district
          // and the advanced work rings its edge.
          places: byDistrict[key]!.toList()
            ..sort((int a, int b) {
              final int byDepth = depth[a].compareTo(depth[b]);
              return byDepth != 0 ? byDepth : ids[a].compareTo(ids[b]);
            }),
        ),
    ];

    final Map<String, int> districtOf = <String, int>{
      for (int i = 0; i < districts.length; i++) districts[i].key: i,
    };

    final List<Place> places = <Place>[
      for (int i = 0; i < ids.length; i++)
        Place(
          id: ids[i],
          district:
              districtOf[ids[i].split('/').length >= 2
                  ? '${ids[i].split('/')[0]}/${ids[i].split('/')[1]}'
                  : ids[i].split('/').first]!,
          depth: depth[i],
        ),
    ];

    return Territory(
      places: places,
      links: links,
      districts: districts,
      regions: <Region>[
        for (final String key in regionKeys)
          Region(
            key: key,
            districts: byRegion[key]!,
            places: <int>[
              for (final int d in byRegion[key]!) ...districts[d].places,
            ],
          ),
      ],
      indexOf: indexOf,
      maxDepth: depth.isEmpty ? 0 : depth.reduce((a, b) => a > b ? a : b),
      syllabi: <String, List<String>>{
        for (final Object? e in exams)
          if (e is Map<String, dynamic> && e['id'] is String)
            e['id'] as String: <String>{
              for (final Object? row in (e['concepts'] as List?) ?? const [])
                if (row is Map<String, dynamic> &&
                    indexOf.containsKey(row['concept']))
                  row['concept'] as String,
            }.toList()..sort(),
      },
    );
  }

  /// The longest prerequisite chain behind every place.
  ///
  /// Longest rather than shortest: a concept that can be reached in one step
  /// down one branch and five down another is five deep, because a reader has
  /// to have walked *both*. Shortest-path would draw a foundation at the rim of
  /// a district on the strength of one easy route in.
  ///
  /// Iterative relaxation rather than a topological sort with a recursion, for
  /// one reason: the core guarantees the graph is acyclic and this file does
  /// not. A cycle here is a bounded number of passes and a slightly wrong
  /// number; a cycle in a recursive walk is a stack overflow on the launch
  /// path.
  static List<int> _depths(int count, List<Link> links) {
    final List<int> depth = List<int>.filled(count, 0);
    final List<Link> requires = <Link>[
      for (final Link l in links)
        if (l.kind == LinkKind.requires) l,
    ];
    // Each pass can extend every chain by at least one, so `count` passes is the
    // true bound and the early exit is what makes it cheap in practice — the
    // deepest chain in the shipped content is single digits.
    for (int pass = 0; pass < count; pass++) {
      bool moved = false;
      for (final Link l in requires) {
        final int candidate = depth[l.from] + 1;
        if (candidate > depth[l.to]) {
          depth[l.to] = candidate;
          moved = true;
        }
      }
      if (!moved) break;
    }
    return depth;
  }

  /// A district's name, from the exam that covers it.
  ///
  /// An exam is a syllabus overlay onto concepts, so an exam whose concepts are
  /// mostly one district is, in effect, that district's name written by the
  /// person who authored the content.
  ///
  /// **One exam names at most one district**, and that is the rule the first
  /// version got wrong: *CAT Quant* covers arithmetic, algebra, geometry and
  /// statistics at once, so naming every district it reaches drew the same two
  /// words four times across the map and named none of them. An exam names the
  /// district it has the most concepts in, and only when it covers at least
  /// half of it — an exam that touches three concepts of twenty is not a name
  /// for anything.
  ///
  /// Deterministic on every tie — most concepts covered wins, then the lower
  /// exam id — so the same content never produces two different maps.
  static Map<String, String> _namesFromExams({
    required List<Object?> exams,
    required Map<String, int> indexOf,
    required Map<String, List<int>> byDistrict,
  }) {
    final Map<String, ({String name, int covered})> best =
        <String, ({String name, int covered})>{};

    final List<Map<String, dynamic>> rows =
        <Map<String, dynamic>>[
          for (final Object? e in exams)
            if (e is Map<String, dynamic>) e,
        ]..sort(
          (Map<String, dynamic> a, Map<String, dynamic> b) =>
              ((a['id'] as String?) ?? '').compareTo(
                (b['id'] as String?) ?? '',
              ),
        );

    for (final Map<String, dynamic> exam in rows) {
      final String name = (exam['name'] as String?) ?? '';
      if (name.isEmpty) continue;

      final Map<String, int> hits = <String, int>{};
      for (final Object? row in (exam['concepts'] as List?) ?? const []) {
        if (row is! Map<String, dynamic>) continue;
        final String id = (row['concept'] as String?) ?? '';
        if (!indexOf.containsKey(id)) continue;
        final List<String> parts = id.split('/');
        final String key = parts.length >= 2
            ? '${parts[0]}/${parts[1]}'
            : parts.first;
        hits[key] = (hits[key] ?? 0) + 1;
      }

      // The one district this exam is most about, ties broken by key so the
      // choice does not depend on map iteration order.
      String? home;
      int most = 0;
      for (final MapEntry<String, int> hit in hits.entries) {
        if (hit.value > most ||
            (hit.value == most &&
                home != null &&
                hit.key.compareTo(home) < 0)) {
          most = hit.value;
          home = hit.key;
        }
      }
      if (home == null) continue;
      final int size = byDistrict[home]?.length ?? 0;
      if (size == 0 || most * 2 < size) continue;
      final ({String name, int covered})? held = best[home];
      if (held == null || most > held.covered) {
        best[home] = (name: name, covered: most);
      }
    }

    return <String, String>{
      for (final MapEntry<String, ({String name, int covered})> e
          in best.entries)
        e.key: e.value.name,
    };
  }
}
