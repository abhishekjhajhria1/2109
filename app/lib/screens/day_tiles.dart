/// Today's tiles (ADR-0195 §6, `q-in-app-tiles`): a section the reader
/// shows as a tile is drawn as the home-screen widget's shape on Today - its
/// name, one figure, a line, and at most one button.
///
/// **Every word and number on a tile is the core's** ([DayTile]): this file
/// lays tiles out and nothing else. Two tiles in a row sit side by side when
/// each still has [PaperSpace.tileMin] at the reader's text size; narrower
/// than that, each stands alone at full width, so 200% text never squeezes
/// a figure.
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../design/feel.dart';
import '../design/motion.dart' show reduced;
import '../design/paper/glass.dart';
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';

/// What a tap on a tile, or on its button, is given: the tile's own context
/// to grow a sheet from, and the tile.
typedef TileTap = void Function(BuildContext tile, DayTile what);

/// One tile, or two side by side: a run of tiles on Today, two at a time.
class DayTiles extends StatelessWidget {
  const DayTiles({
    super.key,
    required this.sections,
    required this.pastel,
    required this.onOpen,
    required this.onButton,
    required this.onHold,
  }) : assert(sections.length == 1 || sections.length == 2);

  /// One or two sections, each with a tile.
  final List<DaySection> sections;
  final bool pastel;
  final TileTap onOpen;
  final TileTap onButton;

  /// A long press: Edit Today, as on a section's name.
  final void Function(BuildContext) onHold;

  @override
  Widget build(BuildContext context) {
    Widget card(DaySection s, {required bool tall}) => DayTileCard(
      key: ValueKey<String>('tile-${s.key}'),
      name: s.name,
      tile: s.tile!,
      pastel: pastel,
      tall: tall,
      onOpen: onOpen,
      onButton: onButton,
      onHold: onHold,
    );
    if (sections.length == 1) {
      return TileBand(child: card(sections.single, tall: false));
    }
    return TileBand(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double scale = MediaQuery.textScalerOf(context).scale(1);
          final double half = (box.maxWidth - PaperSpace.tileGap) / 2;
          if (half < PaperSpace.tileMin * scale) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                card(sections[0], tall: false),
                const SizedBox(height: PaperSpace.tileGap),
                card(sections[1], tall: false),
              ],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: card(sections[0], tall: true)),
                const SizedBox(width: PaperSpace.tileGap),
                Expanded(child: card(sections[1], tall: true)),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One tile: white on the paper under Calm rows, its kind's fill under
/// Pastel, as the rows are. It presses in on touch-down; its figure rolls up
/// when it changes - a glass added - and simply changes under Reduce Motion.
class DayTileCard extends StatelessWidget {
  const DayTileCard({
    super.key,
    required this.name,
    required this.tile,
    required this.pastel,
    required this.onOpen,
    required this.onButton,
    required this.onHold,
    this.tall = false,
  });

  /// The section's name, at the top.
  final String name;
  final DayTile tile;
  final bool pastel;

  /// Beside another tile: at least [PaperSpace.tileHeight], its foot at the
  /// bottom, so a pair lines up.
  final bool tall;
  final TileTap onOpen;
  final TileTap onButton;
  final void Function(BuildContext) onHold;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    // Frosted (ADR-0206): the tile is glass over a band, which carries the
    // colour, so the words read as they do on a fill.
    final bool frosted = paperFrosted(context);
    final Color? fill = pastel && !frosted ? p.fill(tile.fill) : null;
    final bool onColour = fill != null || frosted;
    final String? line = tile.line;
    final DayButton? button = tile.button;
    final int? progress = tile.progress;
    final bool foot =
        progress != null || tile.days.isNotEmpty || button != null;
    // The track under a bar or a dot: the sunk paper on white, a little ink
    // on a fill, so it shows on both.
    final Color track = onColour ? p.ink.withValues(alpha: 0.13) : p.sunk;

    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: tall ? MainAxisSize.max : MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PaperType.small.copyWith(
              color: onColour ? p.inkSoft : p.inkFaint,
              fontWeight: FontWeight.w600,
              fontVariations: const <FontVariation>[FontVariation('wght', 600)],
            ),
          ),
        ),
        const SizedBox(height: 3),
        _Figure(figure: tile.figure, words: tile.words),
        if (line != null && line.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: ExcludeSemantics(
              child: Text(
                line,
                // Three lines: the end of a sentence (*You can miss 1 more
                // class*) is often the part that matters, and at 200% two
                // lines cut it off.
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: PaperType.small.copyWith(color: p.inkSoft),
              ),
            ),
          ),
        if (foot) ...<Widget>[
          if (tall) const Spacer() else const SizedBox(height: 8),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              if (progress != null)
                Expanded(
                  child: _Bar(progress: progress, track: track, ink: p.inkSoft),
                )
              else if (tile.days.isNotEmpty)
                _Dots(days: tile.days, track: track, ink: p.inkSoft)
              else
                const Spacer(),
              if (button != null) ...<Widget>[
                if (progress != null || tile.days.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 10),
                  if (tile.days.isNotEmpty) const Spacer(),
                ],
                Builder(
                  builder: (BuildContext c) => _TileButton(
                    button: button,
                    onTap: () => onButton(c, tile),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );

    // One node to a screen reader: the name, the figure and the line, a
    // tap to open and a hold for Edit Today. Only the button is its own.
    return Builder(
      builder: (BuildContext c) => Semantics(
        container: true,
        button: true,
        label: <String>[name, tile.figure, ?line].join(', '),
        onLongPressHint: 'Edit Today',
        child: GestureDetector(
          onLongPress: () {
            Feel.step();
            onHold(c);
          },
          child: PaperPress(
            squish: true,
            button: false,
            onTap: () => onOpen(c, tile),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: tall ? PaperSpace.tileHeight : 0,
              ),
              child: TileFace(
                fill: fill,
                child: Padding(
                  padding: const EdgeInsets.all(PaperSpace.tilePad),
                  child: words,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The figure, rolling up from below when it changes.
class _Figure extends StatelessWidget {
  const _Figure({required this.figure, required this.words});

  final String figure;
  final bool words;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Widget text = ExcludeSemantics(
      child: Text(
        figure,
        key: ValueKey<String>(figure),
        maxLines: words ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        style: PaperType.body.copyWith(
          color: p.ink,
          fontSize: words ? PaperSize.figureWords : PaperSize.figure,
          height: words ? 1.25 : 1.15,
          letterSpacing: words ? 0 : -0.3,
          fontWeight: FontWeight.w600,
          fontVariations: const <FontVariation>[FontVariation('wght', 600)],
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );
    if (reduced(context)) return text;
    return ClipRect(
      child: AnimatedSwitcher(
        duration: PaperMs.of(PaperMs.rowIn),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
          alignment: Alignment.centerLeft,
          children: <Widget>[...previous, ?current],
        ),
        transitionBuilder: (Widget child, Animation<double> t) {
          final bool incoming = child.key == ValueKey<String>(figure);
          return SlideTransition(
            position: Tween<Offset>(
              begin: Offset(0, incoming ? 0.6 : -0.6),
              end: Offset.zero,
            ).animate(t),
            child: FadeTransition(opacity: t, child: child),
          );
        },
        child: text,
      ),
    );
  }
}

/// How far along, as a thin bar.
class _Bar extends StatelessWidget {
  const _Bar({required this.progress, required this.track, required this.ink});

  final int progress;
  final Color track;
  final Color ink;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 6,
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: ColoredBox(color: track)),
            FractionallySizedBox(
              widthFactor: progress.clamp(0, 100) / 100,
              heightFactor: 1,
              child: ColoredBox(color: ink),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The last seven days, oldest first: a filled dot for a day with practice.
class _Dots extends StatelessWidget {
  const _Dots({required this.days, required this.track, required this.ink});

  final List<bool> days;
  final Color track;
  final Color ink;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < days.length; i++)
          Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
            child: SizedBox.square(
              dimension: 9,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: days[i] ? ink : track,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A tile's one button: an ink pill with its word, or an ink circle with a
/// plus drawn as two strokes. 48 by 48 to a finger, whatever it shows.
class _TileButton extends StatelessWidget {
  const _TileButton({required this.button, required this.onTap});

  final DayButton button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Widget face = button.plus
        ? SizedBox.square(
            dimension: 36,
            child: DecoratedBox(
              decoration: BoxDecoration(color: p.ink, shape: BoxShape.circle),
              child: CustomPaint(painter: _Plus(p.onInk)),
            ),
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              color: p.ink,
              borderRadius: BorderRadius.circular(PaperRadius.action),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              child: Text(
                button.said,
                maxLines: 1,
                style: PaperType.small.copyWith(
                  color: p.onInk,
                  fontWeight: FontWeight.w600,
                  fontVariations: const <FontVariation>[
                    FontVariation('wght', 600),
                  ],
                ),
              ),
            ),
          );
    return Semantics(
      container: true,
      button: true,
      label: button.said,
      onTap: onTap,
      excludeSemantics: true,
      child: PaperPress(
        squish: true,
        button: false,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Align(
            alignment: Alignment.centerRight,
            widthFactor: 1,
            heightFactor: 1,
            child: face,
          ),
        ),
      ),
    );
  }
}

/// A plus, two strokes on a 24-unit grid scaled to the circle.
class _Plus extends CustomPainter {
  _Plus(this.color)
    : _paint = Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;

  final Color color;
  final Paint _paint;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double arm = size.shortestSide * 7 / 24;
    canvas
      ..drawLine(c.translate(-arm, 0), c.translate(arm, 0), _paint)
      ..drawLine(c.translate(0, -arm), c.translate(0, arm), _paint);
  }

  @override
  bool shouldRepaint(_Plus old) => old.color != color;
}
