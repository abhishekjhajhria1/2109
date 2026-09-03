/// Path: the syllabus as an ordered spine.
///
/// **The order is the argument, and it is the core's, not the screen's.** What
/// is slipping comes first — the product leads with what is about to be lost,
/// never a countdown and never a streak. Then what is ready, best first. Then
/// what is waiting, and on each waiting row the thing it is waiting on, because
/// "blocked" with no reason is a locked door with no key beside it.
///
/// Every number here — the ordering, what unlocks what, what blocks what —
/// arrives already decided from `brain_roadmap`. This screen sorts nothing and
/// computes nothing; it draws three lists the core handed it in the order the
/// core handed them.
///
/// The class is `PathScreen`, not `Path`, because `Path` is a painting type and
/// a screen that shadows it is a subtle import trap in every file that draws.
library;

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
import '../sheets/concept.dart';
import 'arrival.dart' show examName;

/// The second destination. Arrives once an exam is chosen.
class PathScreen extends StatelessWidget {
  const PathScreen({super.key, required this.view});

  /// Everything the core currently says.
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final RoadmapView roadmap = view.roadmap;

    final bool anything =
        roadmap.slipping.isNotEmpty ||
        roadmap.ready.isNotEmpty ||
        roadmap.blocked.isNotEmpty;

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
                    'Path',
                    style: Typo.hero(context).copyWith(color: p.ink),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    // Chrome: which syllabus this spine is of. Names the exam,
                    // not the reader — the exam is the one thing here the core
                    // did not have to word.
                    _toward(roadmap.exams),
                    style: Typo.body.copyWith(color: p.inkSoft),
                  ),
                  if (!anything) ...[
                    const SizedBox(height: 28),
                    Text(
                      'The path fills in as concepts come into scope.',
                      style: Typo.body.copyWith(color: p.inkSoft),
                    ),
                  ],
                  // Slipping first — what is about to be lost, always ahead of
                  // what there is to gain.
                  _Section(
                    title: 'Slipping',
                    entries: roadmap.slipping,
                    view: view,
                    kind: _RowKind.temperature,
                  ),
                  _Section(
                    title: 'Ready to learn',
                    entries: roadmap.ready,
                    view: view,
                    kind: _RowKind.temperature,
                  ),
                  _Section(
                    title: 'Waiting',
                    entries: roadmap.blocked,
                    view: view,
                    kind: _RowKind.blocked,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// "Toward the GMAT", "Toward the GMAT and GRE", and so on. A plain join, in
  /// the exams' own order from the core.
  static String _toward(List<String> exams) {
    final List<String> names = exams.map(examName).toList(growable: false);
    final String list = switch (names.length) {
      0 => 'your exam',
      1 => names.first,
      2 => '${names.first} and ${names[1]}',
      _ => '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}',
    };
    return 'Toward the $list';
  }
}

/// Whether a row's subline states a temperature-and-reason or what it waits on.
enum _RowKind { temperature, blocked }

/// One titled group, or nothing when the group is empty. A heading with no rows
/// under it is a promise the screen did not keep.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.entries,
    required this.view,
    required this.kind,
  });

  final String title;
  final List<RoadmapEntry> entries;
  final CoreView view;
  final _RowKind kind;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(title),
          Panel(
            children: [
              for (int i = 0; i < entries.length; i++) ...[
                if (i > 0)
                  RowRule(inset: RowRule.forRow(context, hasTile: true)),
                _SpineRow(entry: entries[i], view: view, kind: kind),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SpineRow extends StatelessWidget {
  const _SpineRow({
    required this.entry,
    required this.view,
    required this.kind,
  });

  final RoadmapEntry entry;
  final CoreView view;
  final _RowKind kind;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Temperature token = heatToken(entry.heat);
    return AppRow(
      title: view.nameOf(entry.concept),
      subtitle: _subtitle(),
      leading: Tile(spec: Glyphs.map, color: p.of(token)),
      // Blocked concepts are tappable too. Nothing is drawn locked: a waiting
      // concept's sheet is exactly where a reader learns what it is waiting on
      // and goes to clear it.
      onTap: () => showConcept(context, entry.concept),
    );
  }

  String _subtitle() {
    if (kind == _RowKind.blocked) {
      final List<String> names = entry.blockedBy
          .map(view.nameOf)
          .toList(growable: false);
      return switch (names.length) {
        0 => 'Waiting',
        1 => 'Needs ${names.first}',
        _ => 'Needs ${names.first} +${names.length - 1}',
      };
    }
    // Lead with what learning it buys — the honest measure — and fall back to
    // its temperature word when it is a leaf that opens nothing.
    return entry.unlocks > 0
        ? 'Unlocks ${entry.unlocks}'
        : heatToken(entry.heat).word;
  }
}
