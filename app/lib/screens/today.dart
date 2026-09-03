/// Today: what to do right now.
///
/// Built against a literal core answer (`test/fixtures/week-in.json`), so every
/// field on this screen is one the core actually sends.
///
/// **The order is the argument.** What is about to be lost comes first — never a
/// countdown, never a streak, never a forecast about the person. Then what is
/// due, then what is waiting, then what is next. A reader who opens this on a
/// day with nothing due should get a screen that says so plainly and lets them
/// close it: an app that will tell you to go away is an app you believe.
///
/// **No screen computes anything.** The headline, the minutes and the ordering
/// all arrive already worded and already sorted from the core. A screen that
/// divides words by 200 has made a second source of truth, and the extension
/// will disagree with it within a week.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/view.dart';
import '../design/glyph.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/sky.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import '../sheets/concept.dart';
import '../shell/shell.dart';
import 'curious.dart' show CuriousDest, showCurious;

/// The first destination.
class Today extends StatelessWidget {
  const Today({
    super.key,
    required this.view,
    required this.onOpenMap,
    required this.onReview,
  });

  /// Everything the core currently says.
  final CoreView view;

  /// The band was tapped.
  final VoidCallback? onOpenMap;

  /// The review row was tapped.
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final TodayView today = view.today;

    return CustomScrollView(
      slivers: [
        // The band is full-bleed and sits *above* the safe area, because a sky
        // that stops at the status bar is a picture in a box. Radius zero: it is
        // never a card.
        SliverToBoxAdapter(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenMap,
            child: SizedBox(
              // 84pt is a tenth of an 844pt frame, and the size decides the
              // interaction: at this height it cannot be the map, so it gets
              // **one gesture, a tap**. That deletes the focus state, the
              // hairline, the gesture capture, the scroll lock and every
              // tap-to-explore hint in one decision.
              height:
                  SkyTuning.todayBand.height +
                  MediaQuery.paddingOf(context).top,
              child: SkyView(
                nodes: view.nodes,
                tuning: SkyTuning.todayBand,
                fadeBottom: true,
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Measured(
            child: Padding(
              padding: EdgeInsets.only(
                left: M.margin,
                right: M.margin,
                top: 10,
                bottom: bottomRoom(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    // Already worded by the core. Never composed here.
                    today.headline,
                    style: Typo.hero(context).copyWith(color: p.ink),
                  ),
                  const SizedBox(height: M.blockGap),
                  Census(census: today.census),
                  const SizedBox(height: M.blockGap),
                  _Actions(today: today, onReview: onReview),
                  if (today.nextToLearn.isNotEmpty) ...[
                    const SizedBox(height: M.blockGap + 6),
                    const Heading('Next'),
                    Panel(
                      children: [
                        for (int i = 0; i < today.nextToLearn.length; i++) ...[
                          if (i > 0)
                            RowRule(
                              inset: RowRule.forRow(context, hasTile: true),
                            ),
                          _NextRow(
                            concept: today.nextToLearn[i],
                            name: view.nameOf(today.nextToLearn[i]),
                            heat: _heatOf(view, today.nextToLearn[i]),
                          ),
                        ],
                      ],
                    ),
                  ],
                  // **Underneath the work, not instead of it.** Curiosity sits
                  // below whatever is due, so a reader who came to study reaches
                  // it by scrolling past their own queue — and a reader who has
                  // cleared the queue finds it is what is left on the screen.
                  //
                  // It grows as the day empties without anything being animated
                  // or announced, because the rest of the screen shrinking is
                  // the whole mechanism.
                  const SizedBox(height: M.blockGap + 10),
                  _Curiosity(view: view),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// A concept's temperature, if the reader has touched it.
  ///
  /// Absent from `nodes` means untouched, which is [Heat.unlit] — the same
  /// answer the census gives, from the same source, rather than a second guess.
  static Heat _heatOf(CoreView view, String concept) {
    for (final MapNode node in view.nodes) {
      if (node.id == concept) return node.heat;
    }
    return Heat.unlit;
  }
}

/// The way out of the day's work, and into anything at all.
///
/// Three things a reader has not met, drawn from the part of the graph no
/// syllabus claims. **Not a recommendation and not a nudge**: they are simply
/// what is there, and the row above them says so. Nothing here is scheduled,
/// counted, or held against anybody.
class _Curiosity extends StatelessWidget {
  const _Curiosity({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Set<String> met = {for (final MapNode n in view.nodes) n.id};

    // Stable rather than random: a list that reshuffles on every rebuild makes
    // the screen feel like it is fidgeting, and a reader who half-remembers
    // seeing something should be able to find it again.
    final List<MapEntry<String, String>> unmet =
        view.titles.entries
            .where(
              (MapEntry<String, String> e) =>
                  e.key.startsWith('world/') && !met.contains(e.key),
            )
            .toList()
          ..sort(
            (MapEntry<String, String> a, MapEntry<String, String> b) =>
                a.key.compareTo(b.key),
          );
    if (unmet.isEmpty) return const SizedBox.shrink();

    final List<MapEntry<String, String>> few = unmet.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('While you are here'),
        Text(
          'Nothing below is on your path.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        const SizedBox(height: 10),
        Panel(
          children: [
            for (int i = 0; i < few.length; i++) ...[
              if (i > 0) RowRule(inset: RowRule.forRow(context, hasTile: true)),
              AppRow(
                title: few[i].value,
                leading: Tile(spec: Glyphs.map, color: p.of(Temperature.unlit)),
                onTap: () => showCurious(context, few[i].key, few[i].value),
              ),
            ],
            RowRule(inset: RowRule.forRow(context, hasTile: false)),
            AppRow(
              title: 'How things work',
              subtitle: unmet.length == 1
                  ? '1 more'
                  : '${unmet.length} more',
              onTap: () =>
                  ShellScope.of(context).pushSheet(CuriousDest.builder),
            ),
          ],
        ),
      ],
    );
  }
}

/// The whole sky, counted.
///
/// A single bar segmented by temperature, with the words underneath. **The words
/// are not optional** (I-35): teal and amber four points across on a phone in
/// daylight may be the same dot twice, and eight percent of men would then be
/// reading a bar with no key.
///
/// The bar re-flexes when the counts change; it never counts up. A number that
/// is a claim about a person may cross-fade, but a rolling odometer turns a fact
/// into a slot machine.
class Census extends StatelessWidget {
  const Census({super.key, required this.census});

  /// Temperature to how many concepts sit at it.
  final Map<Heat, int> census;

  /// The order the sequence runs in, which is not the enum's order: unlit is the
  /// ground everything starts from, and cooling is the one that has fallen back.
  static const List<Heat> order = [
    Heat.mastered,
    Heat.encoded,
    Heat.seen,
    Heat.cooling,
    Heat.unlit,
  ];

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final List<Heat> present = order
        .where((Heat h) => (census[h] ?? 0) > 0)
        .toList(growable: false);
    if (present.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(M.censusBar / 2),
          child: SizedBox(
            height: M.censusBar,
            child: Row(
              children: [
                for (final Heat h in present)
                  Expanded(
                    flex: census[h] ?? 0,
                    child: ColoredBox(color: p.of(_token(h))),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final Heat h in present)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Optically centred on the label's cap height rather than on
                  // its line box, which is what stops the pip from floating
                  // above the word at 200%.
                  Padding(
                    padding: const EdgeInsets.only(bottom: 1),
                    child: Pip(_token(h)),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${census[h]} ${_token(h).word.toLowerCase()}',
                    style: Typo.caption.copyWith(color: p.inkSoft),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  static Temperature _token(Heat h) => switch (h) {
    Heat.unlit => Temperature.unlit,
    Heat.seen => Temperature.seen,
    Heat.encoded => Temperature.encoded,
    Heat.mastered => Temperature.mastered,
    Heat.cooling => Temperature.cooling,
  };
}

class _Actions extends StatelessWidget {
  const _Actions({required this.today, required this.onReview});

  final TodayView today;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);

    final List<Widget> rows = [];

    if (today.dueCards > 0) {
      rows.add(
        AppRow(
          // "Review", not the count again. The headline above already says how
          // many are due, in the core's own words, and a row repeating it makes
          // the screen look like it is padding.  A row is a verb; the headline
          // is the finding.
          title: 'Review',
          subtitle:
              'about ${today.dueMinutes} ${today.dueMinutes == 1 ? "minute" : "minutes"}',
          leading: Tile(spec: Glyphs.review, color: p.of(Temperature.encoded)),
          onTap: onReview,
        ),
      );
    }

    // **The library is a row on Today when the inbox has contents, and lives in
    // You when it does not.** An inbox tab with a zero on it is a chore you were
    // given rather than a place you wanted to go.
    if (today.inboxCount > 0) {
      if (rows.isNotEmpty) {
        rows.add(RowRule(inset: RowRule.forRow(context, hasTile: true)));
      }
      rows.add(
        AppRow(
          title: '${today.inboxCount} to read',
          subtitle: 'about ${today.inboxMinutes} minutes',
          leading: Tile(spec: Glyphs.inbox, color: p.of(Temperature.seen)),
          onTap: () {},
        ),
      );
    }

    // A finished sentence, not a hedge, and deliberately terminal: there is no
    // action under it and none is invented. Filling an empty queue with busywork
    // is what spends the credibility every honest sentence depends on.
    if (rows.isEmpty) {
      return Text(
        'Nothing is due, and nothing is slipping.',
        style: Typo.body.copyWith(color: p.inkSoft),
      );
    }

    return Panel(children: rows);
  }
}

class _NextRow extends StatelessWidget {
  const _NextRow({
    required this.concept,
    required this.name,
    required this.heat,
  });

  final String concept;
  final String name;
  final Heat heat;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Temperature token = Census._token(heat);
    return AppRow(
      // From the core's lexicon. Never derived from the id (ADR-0026).
      title: name,
      // The word travels with the colour, from the one place that draws each.
      subtitle: token.word,
      leading: Tile(spec: Glyphs.map, color: p.of(token)),
      onTap: () => showConcept(context, concept),
    );
  }
}
