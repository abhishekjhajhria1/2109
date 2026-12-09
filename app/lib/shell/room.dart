/// A room: a full screen inside a destination, with a way back (ADR-0139).
///
/// The fourth kind of place, beside a destination, a mode and a sheet. A sheet
/// rises above what the reader was doing and is pulled down; a room is a page
/// of the destination they are on, entered from a row and left by the back
/// arrow, system back, or - on iOS, where there is no back button - a swipe
/// from the leading edge. Settings is the first: it outgrew a sheet once it
/// had ten groups and a search (the owner, 20 Oct 2026: *"Settings becomes
/// its own screen"*).
///
/// **It paints its own ground.** It is pushed through `pushSheet` with no
/// panel around it, as Review and Curious are, so a room that forgot its
/// ground would show the destination through it (`docs/known-traps.md`).
///
/// **A room can hold a whole screen** (`fill`, ADR-0150): the Atlas, since it
/// left the bar, is a room opened from Path. It brings its own title and its
/// own scrolling and panning, so the room gives it the back arrow and the rest
/// of the height, and no edge swipe - a swipe from the edge of a map is a pan,
/// and a back gesture there would take the map away mid-drag.
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/widgets.dart';

import '../design/glyph.dart';
import '../design/motion.dart';
import '../design/paper/glass.dart';
import '../design/paper/kit.dart' show PaperGround;
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/zone.dart';
import 'shell.dart';

/// Pushes a room titled [title] holding [body].
void showRoom(
  BuildContext context, {
  required String title,
  required WidgetBuilder body,
  bool fill = false,
}) {
  ShellScope.of(context).pushSheet(
    (BuildContext c) => Room(title: title, fill: fill, child: body(c)),
  );
}

/// The frame: ground, a bar with the back arrow and the title, and the body in
/// one scroll.
class Room extends StatefulWidget {
  const Room({
    super.key,
    required this.title,
    required this.child,
    this.fill = false,
  });

  final String title;
  final Widget child;

  /// Whether [child] is a whole screen: it takes the height below the back
  /// arrow, draws its own title (this one is only announced), and scrolls
  /// itself.
  final bool fill;

  @override
  State<Room> createState() => _RoomState();
}

class _RoomState extends State<Room> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: D.room,
  );

  /// Where an edge swipe began, while one is under way.
  double? _dragFrom;

  /// Whether it has been asked to leave. It slides out, then removes itself.
  bool _leaving = false;

  bool _held = false;

  /// Whether the page has scrolled under the head, which is glass while it
  /// has.
  bool _under = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_held) {
      _held = true;
      // Every way out moves (R0): the arrow, system back and a predictive
      // back swipe all slide the room off the way it came.
      ShellScope.of(context).holdSheet?.call(
        context,
        SheetHandle(close: _leave, follow: _followBack, settle: _settleBack),
      );
    }
    if (_in.status == AnimationStatus.dismissed && !_leaving) {
      _in.duration = reduced(context) ? D.destination : D.room;
      _in.forward();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  void _back() => ShellScope.of(context).dismissTop();

  /// Slides out from wherever it is - mid-swipe included - on the curve it
  /// came in on, then removes itself. Without a shell to remove it from (a
  /// test's hand-built scope) it asks to be dismissed as before.
  void _leave() {
    if (_leaving) return;
    final ShellScope scope = ShellScope.of(context);
    final void Function(BuildContext)? remove = scope.removeSheet;
    if (remove == null) {
      scope.dismissTop();
      return;
    }
    _leaving = true;
    _dragFrom = null;
    _in.duration = reduced(context) ? D.destination : D.room;
    _in.reverse().whenComplete(() {
      if (mounted) remove(context);
    });
  }

  /// A predictive back swipe moves the room a third of the way off.
  void _followBack(double progress) {
    if (_leaving || reduced(context)) return;
    _in.stop();
    _in.value = 1 - progress / 3;
  }

  void _settleBack() {
    if (_leaving) return;
    _in.forward();
  }

  /// The head's height without the status bar: 56, or the title's two
  /// lines and their padding at the reader's size, whichever is taller.
  double _headHeight(BuildContext context, double width, double gutter) {
    final TextPainter title = TextPainter(
      text: TextSpan(text: widget.title, style: PaperType.sheet),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout(maxWidth: math.max(0, width - (gutter - 12) - 44 - 4 - gutter));
    final double height = math.max(56, math.max(44, title.height + 16));
    title.dispose();
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double top = MediaQuery.paddingOf(context).top;
    final double width = MediaQuery.sizeOf(context).width;
    final bool calm = reduced(context);
    // The paper's gutter, as Today and Path have it: one margin everywhere.
    final double gutter = PaperSpace.gutterFor(width);

    // The back arrow and the title. **At least 56, never exactly 56** (one
    // look, M6): a long title at 200% takes a second line rather than being
    // cut by the bar.
    final Widget headRow = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: <Widget>[
          SizedBox(width: gutter - 12),
          Semantics(
            container: true,
            button: true,
            label: 'Back',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _back,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Transform.flip(
                    flipX: true,
                    child: Glyph(Glyphs.arrow, size: 20, color: p.ink),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          if (!widget.fill)
            Expanded(
              child: Semantics(
                header: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    widget.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PaperType.sheet.copyWith(color: p.ink),
                  ),
                ),
              ),
            ),
          SizedBox(width: gutter),
        ],
      ),
    );

    final Widget page;
    if (widget.fill) {
      page = PaperGround(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(height: top),
            headRow,
            // The screen pads for the status bar itself; the arrow's row has
            // taken that already.
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: widget.child,
              ),
            ),
          ],
        ),
      );
    } else {
      // **The page scrolls under the head, and the head turns to glass**
      // (ADR-0206): clear at rest, so a room opens as plain paper, and sharp
      // glass once something is under it. The status bar's inset stays
      // solid ground, scrolled or not (I-86). The head's height is measured
      // from the title at the reader's size, so the page starts below it on
      // the first frame rather than jumping on the second.
      final double head = _headHeight(context, width, gutter);
      page = PaperGround(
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
                            top: top + head + 8,
                            bottom: MediaQuery.paddingOf(context).bottom + 32,
                          ),
                          child: widget.child,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: _under ? 1 : 0),
                    duration: calm ? D.toast : D.reveal,
                    curve: ease,
                    builder: (BuildContext context, double t, Widget? row) =>
                        PaperGlass(
                          edge: GlassEdge.bottom,
                          shown: t,
                          child: row!,
                        ),
                    child: headRow,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // **A swipe from the leading edge goes back** - iOS has no back button,
    // and a room with only a drawn arrow is the Curious trap. It tracks the
    // finger, and a release past half the width, or a flick, leaves.
    final Widget swiped = GestureDetector(
      behavior: HitTestBehavior.translucent,
      // Where the finger went down, not where the drag was recognised: the
      // edge is the first 20pt, and slop alone would carry a start past it.
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (DragStartDetails d) {
        _dragFrom = d.globalPosition.dx <= 20 ? d.globalPosition.dx : null;
      },
      onHorizontalDragUpdate: (DragUpdateDetails d) {
        if (_dragFrom == null) return;
        _in.value = (1 - (d.globalPosition.dx - _dragFrom!) / width).clamp(
          0,
          1,
        );
      },
      onHorizontalDragEnd: (DragEndDetails d) {
        if (_dragFrom == null) return;
        _dragFrom = null;
        final double v = d.primaryVelocity ?? 0;
        if (_in.value < 0.5 || v > 700) {
          _back();
        } else {
          _in.forward();
        }
      },
      child: page,
    );
    final Widget framed = widget.fill ? page : swiped;

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: widget.title,
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: _in,
        child: framed,
        builder: (BuildContext context, Widget? child) {
          final double t = ease.transform(_in.value);
          if (calm) return Opacity(opacity: t, child: child);
          return FractionalTranslation(
            translation: Offset(1 - t, 0),
            child: child,
          );
        },
      ),
    );
  }
}
