/// A tile, as Today draws one (ADR-0195 §6), for every screen (ADR-0206).
///
/// The owner, 8 Dec 2026: *"Make them look like today section"*. Today's
/// language is a sentence, then tiles that each carry one big number, then
/// rows. Path, You, Settings and the sheets now say their key facts as
/// these tiles: a name, one figure, a line, and at most one ink button.
///
/// **The words are the caller's, from the core** - a tile lays out what it
/// is given and decides nothing. Its face is [TileFace]: plain paper under
/// Sharp, frosted glass over a band under Frosted.
///
/// [PaperTiles] puts tiles two to a row while each still has
/// [PaperSpace.tileMin] at the reader's text size, and one to a row below
/// that, so 200% never squeezes a figure. An odd last tile stands alone,
/// as a third does on Today.
library;

import 'package:flutter/widgets.dart';

import 'glass.dart';
import 'kit.dart';
import 'tokens.dart';
import 'type.dart';

/// A tile's one button: a word on an ink pill, or a plus on an ink circle.
@immutable
class TileAction {
  const TileAction({
    required this.label,
    required this.onTap,
    this.plus = false,
  });

  /// What it says, or what a screen reader says for a plus.
  final String label;
  final void Function(BuildContext button) onTap;

  /// Drawn as a plus in a circle rather than a word.
  final bool plus;
}

/// One tile.
class PaperTile extends StatelessWidget {
  const PaperTile({
    super.key,
    required this.name,
    required this.figure,
    this.words = false,
    this.line,
    this.kind,
    this.progress,
    this.action,
    this.onTap,
  });

  /// The tile's name, at the top: *Review*, *Money*.
  final String name;

  /// The one figure: *14*, *₹240*, *23:00*.
  final String figure;

  /// The figure is words (*Nothing yet*), drawn smaller and on two lines.
  final bool words;

  /// The line under the figure, up to three lines.
  final String? line;

  /// The kind's fill, taken under Pastel; Calm draws white.
  final Color? kind;

  /// How far along, 0 to 100: a thin bar at the foot.
  final int? progress;

  final TileAction? action;

  /// A tap on the tile itself, given the tile's context to grow a sheet from.
  final void Function(BuildContext tile)? onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final bool tall =
        context.dependOnInheritedWidgetOfExactType<_Paired>() != null;
    final bool frosted = paperFrosted(context);
    final Color? fill = paperPastel(context) && !frosted ? kind : null;
    final bool onColour = fill != null || frosted;
    final String? line = this.line;
    final TileAction? action = this.action;
    final int? progress = this.progress;
    // **A tile on its own row keeps its button beside the words**, low on
    // the right, rather than on a foot of its own: a full-width tile with an
    // empty middle read as two things.
    final bool beside = !tall && progress == null && action != null;
    final bool foot = progress != null || (action != null && !beside);
    final Color track = onColour ? p.ink.withValues(alpha: 0.13) : p.sunk;

    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: tall ? MainAxisSize.max : MainAxisSize.min,
      children: <Widget>[
        if (name.isNotEmpty) ...<Widget>[
          ExcludeSemantics(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PaperType.label.copyWith(
                color: onColour ? p.inkSoft : p.inkFaint,
              ),
            ),
          ),
          const SizedBox(height: 3),
        ],
        ExcludeSemantics(
          child: Text(
            figure,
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
        ),
        if (line != null && line.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: ExcludeSemantics(
              child: Text(
                line,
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
              else
                const Spacer(),
              if (action != null && !beside) ...<Widget>[
                if (progress != null) const SizedBox(width: 10),
                _Action(action: action),
              ],
            ],
          ),
        ],
      ],
    );

    final Widget face = ConstrainedBox(
      // Today's height for a pair that has a foot to line up; a tile with
      // only words (a kind with nothing kept) is as tall as its words.
      constraints: BoxConstraints(
        minHeight: tall && foot ? PaperSpace.tileHeight : 0,
      ),
      child: TileFace(
        fill: fill,
        child: Padding(
          padding: const EdgeInsets.all(PaperSpace.tilePad),
          child: beside
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Expanded(child: body),
                    const SizedBox(width: PaperSpace.s3),
                    _Action(action: action),
                  ],
                )
              : body,
        ),
      ),
    );

    // One node to a screen reader: the name, the figure and the line, and
    // a tap where there is one. Only the button is its own.
    return Builder(
      builder: (BuildContext c) => Semantics(
        container: true,
        button: onTap != null,
        label: <String>[if (name.isNotEmpty) name, figure, ?line].join(', '),
        child: onTap == null
            ? face
            : PaperPress(
                squish: true,
                button: false,
                onTap: () => onTap!(c),
                child: face,
              ),
      ),
    );
  }
}

/// Marks a tile as one of a pair, so it fills the row's height and puts its
/// foot at the bottom.
class _Paired extends InheritedWidget {
  const _Paired({required super.child});

  @override
  bool updateShouldNotify(_Paired old) => false;
}

/// Tiles, two to a row where each fits, on one band.
class PaperTiles extends StatelessWidget {
  const PaperTiles({super.key, required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    return TileBand(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double scale = MediaQuery.textScalerOf(context).scale(1);
          final double half = (box.maxWidth - PaperSpace.tileGap) / 2;
          final bool pairs = half >= PaperSpace.tileMin * scale;
          final List<Widget> rows = <Widget>[];
          for (int i = 0; i < tiles.length; i += pairs ? 2 : 1) {
            if (rows.isNotEmpty) {
              rows.add(const SizedBox(height: PaperSpace.tileGap));
            }
            if (pairs && i + 1 < tiles.length) {
              rows.add(
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Expanded(child: _Paired(child: tiles[i])),
                      const SizedBox(width: PaperSpace.tileGap),
                      Expanded(child: _Paired(child: tiles[i + 1])),
                    ],
                  ),
                ),
              );
            } else {
              rows.add(tiles[i]);
            }
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          );
        },
      ),
    );
  }
}

/// A block: a rounded panel holding rows, on the same face as a tile - the
/// grouped card of a Settings room, Path's next step. Under Pastel it takes
/// [kind]; under Frosted it is frosted and stands on a band.
class PaperBlock extends StatelessWidget {
  const PaperBlock({super.key, required this.child, this.kind, this.pad});

  final Widget child;
  final Color? kind;

  /// Inside the face; rows bring their own, so none by default.
  final EdgeInsets? pad;

  @override
  Widget build(BuildContext context) {
    final bool frosted = paperFrosted(context);
    final Color? fill = paperPastel(context) && !frosted ? kind : null;
    return TileBand(
      child: TileFace(
        fill: fill,
        radius: PaperRadius.card,
        child: Padding(
          padding: pad ?? const EdgeInsets.symmetric(horizontal: 4),
          child: child,
        ),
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

/// The tile's one button: 48 by 48 to a finger, whatever it shows.
class _Action extends StatelessWidget {
  const _Action({required this.action});

  final TileAction action;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Widget face = action.plus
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
                action.label,
                maxLines: 1,
                style: PaperType.label.copyWith(color: p.onInk),
              ),
            ),
          );
    return Builder(
      builder: (BuildContext c) => Semantics(
        container: true,
        button: true,
        label: action.label,
        onTap: () => action.onTap(c),
        excludeSemantics: true,
        child: PaperPress(
          squish: true,
          button: false,
          onTap: () => action.onTap(c),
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
