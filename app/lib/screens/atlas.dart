/// Atlas: everything you have, and everything you know, in one place.
///
/// An atlas is a bound collection *and* a set of maps, which is exactly the two
/// things this screen holds. They belong together because they are the same
/// object graph seen twice: a capture is saved *about* concepts, and a concept
/// is lit *by* captures. Two destinations would have made a reader hop between
/// halves of one idea.
///
/// ## The shape
///
/// The sky is the hero and takes the top of the window — full-bleed, the
/// metaphor of the whole product, with the glass navbar floating over stars
/// passing underneath. It is the one place the app's blur is spent.
///
/// Under it, what you saved. Not a second screen: a sheet of ground that scrolls
/// up over the sky, so the two are one surface.
///
/// **The sky is a picture and is never scaled** by the reader's type size — two
/// people at different sizes must read the same map. So the chrome scales and
/// the canvas does not.
///
/// **A star's meaning is decoded by tapping it**, never by a legend. An
/// always-on key competes with the sky for the screen and teaches nothing that
/// one tap does not.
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
import '../shell/prefs.dart';
import '../shell/shell.dart';
import 'curious.dart' show CuriousDest;

/// The third destination. Arrives at rung 4, once ten concepts are lit.
class Atlas extends StatelessWidget {
  const Atlas({super.key, required this.view});

  /// Everything the core currently says.
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final SkyStyle style = SettingsHost.skyOf(context);
    final double top = MediaQuery.paddingOf(context).top;
    final double skyHeight = MediaQuery.sizeOf(context).height * 0.52;

    return Stack(
      fit: StackFit.expand,
      children: [
        // The sky sits behind everything and is tappable wherever it shows.
        // Nearest star within the hit radius wins.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: skyHeight,
          child: SkyView(
            nodes: view.nodes,
            tuning: SkyTuning.mapTab,
            style: style,
            fadeBottom: true,
            onStarTapped: (MapNode node) => showConcept(context, node.id),
          ),
        ),
        // The library scrolls up over the sky. `ClampingScrollPhysics` would be
        // the platform default on Android; this app has one scroll feel and it
        // is Apple's (ADR-0024).
        Positioned.fill(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // The gap the sky shows through. Not a widget with a colour —
              // nothing is drawn here at all, which is what lets the stars be
              // seen and tapped.
              SliverToBoxAdapter(
                child: IgnorePointer(child: SizedBox(height: skyHeight - 40)),
              ),
              SliverToBoxAdapter(
                child: Measured(
                  child: Container(
                    decoration: BoxDecoration(
                      color: p.ground,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(R.panel),
                      ),
                    ),
                    padding: EdgeInsets.only(
                      left: M.margin,
                      right: M.margin,
                      top: 22,
                      bottom: bottomRoom(context),
                    ),
                    child: _Library(view: view),
                  ),
                ),
              ),
            ],
          ),
        ),
        // A vignette so the title holds up over a bright star that lands behind
        // it. Ignores pointers, so the stars under it stay live.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          // **Not `IgnorePointer` any more.** It used to ignore everything so
          // the stars beneath stayed tappable; now it holds a button, and the
          // gradient itself is `HitTestBehavior.translucent`-free, so only the
          // button takes a tap and the rest of the strip still lets the sky
          // through.
          child: IgnorePointer(
            ignoring: false,
            child: Container(
              padding: EdgeInsets.only(
                left: M.margin,
                right: M.margin,
                top: top + 12,
                bottom: 26,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [p.ground, p.ground.withValues(alpha: 0)],
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Atlas',
                      style: Typo.hero(context).copyWith(color: p.ink),
                    ),
                  ),
                  // **The other half of the atlas.** This one is what a reader
                  // took on; the other is everything the graph knows that
                  // nobody assigned. A button rather than a fifth tab: it is a
                  // door out of this screen, not a peer of Today.
                  //
                  // Outside the `IgnorePointer` below, or the vignette would
                  // swallow the tap along with the star taps it is protecting.
                  const _ToCurious(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The way through to the curious half.
class _ToCurious extends StatelessWidget {
  const _ToCurious();

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => ShellScope.of(context).pushSheet(CuriousDest.builder),
      child: Container(
        constraints: BoxConstraints(
          minHeight: M.touch * drawScale(context),
          minWidth: M.touch * drawScale(context),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(R.chip),
          border: p.isDark ? Border.all(color: p.rule, width: M.hair) : null,
        ),
        child: Text(
          'Curious',
          maxLines: 1,
          style: Typo.label.copyWith(color: p.ink),
        ),
      ),
    );
  }
}

/// What has been saved, by where it sits in the queue.
class _Library extends StatelessWidget {
  const _Library({required this.view});

  final CoreView view;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final LibraryView library = view.library;

    if (library.isEmpty) {
      // **The absence is stated, not dressed up.** There is nothing to triage
      // and pretending otherwise with a placeholder row would be a hole
      // advertised. It says where saving happens, because that is the one thing
      // a reader needs to know here.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Heading('Nothing saved yet'),
          Text(
            'Things you save while reading arrive here, and the concepts they '
            'touch light up above.',
            style: Typo.body.copyWith(color: p.inkSoft),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Shelf(
          title: 'To deal with',
          count: library.inboxCount,
          items: library.inbox,
          view: view,
        ),
        _Shelf(
          title: 'Later',
          count: library.laterCount,
          items: library.later,
          view: view,
        ),
        _Shelf(
          title: 'Archived',
          count: library.archivedCount,
          items: library.archived,
          view: view,
        ),
      ],
    );
  }
}

/// One triage state, or nothing when it holds nothing.
///
/// A heading with no rows under it is a promise the screen did not keep, so an
/// empty shelf is absent rather than shown empty.
class _Shelf extends StatelessWidget {
  const _Shelf({
    required this.title,
    required this.count,
    required this.items,
    required this.view,
  });

  final String title;
  final int count;
  final List<Item> items;
  final CoreView view;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // **The count is the core's**, never `items.length` — the list may be
          // capped and the number never is.
          Heading('$title · $count'),
          Panel(
            children: [
              for (int i = 0; i < items.length; i++) ...[
                if (i > 0)
                  RowRule(inset: RowRule.forRow(context, hasTile: true)),
                _ItemRow(item: items[i]),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return AppRow(
      title: item.title.isEmpty ? item.url : item.title,
      subtitle: _subtitle(),
      leading: Tile(spec: Glyphs.map, color: p.of(heatToken(item.heat))),
      chevron: false,
    );
  }

  /// How long it is, and how much of it has been worked.
  ///
  /// **No reading time is invented for an image.** A screenshot has no word
  /// count and never will, so the core reports none and this says nothing rather
  /// than guessing a couple of minutes.
  String _subtitle() {
    final List<String> parts = [];
    final int? minutes = item.minutes;
    if (minutes != null && minutes > 0) parts.add('$minutes min');
    if (item.highlights > 0) {
      parts.add(
        item.highlights == 1 ? '1 highlight' : '${item.highlights} highlights',
      );
    }
    if (parts.isEmpty) return heatToken(item.heat).word;
    return parts.join(' · ');
  }
}
