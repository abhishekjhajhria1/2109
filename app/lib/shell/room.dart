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
/// left the bar, is a room opened from Path. It brings its own scrolling and
/// panning, so the room gives it the height under the status bar - clipped,
/// so a map never paints under the clock (I-86) - and the way back
/// ([RoomScope]), and the screen draws the same [RoomHead] every room has,
/// over its own picture (ADR-0207). No edge swipe: a swipe from the edge of
/// a map is a pan, and a back gesture there would take the map away
/// mid-drag.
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

  /// Whether [child] is a whole screen: it takes the height below the
  /// status bar, draws its own [RoomHead] (this title is only announced),
  /// and scrolls itself.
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

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double top = MediaQuery.paddingOf(context).top;
    final double width = MediaQuery.sizeOf(context).width;
    // The paper's gutter, as Today and Path have it: one margin everywhere.
    final double gutter = PaperSpace.gutterFor(width);
    final bool calm = reduced(context);

    final Widget page;
    if (widget.fill) {
      // **The status bar's inset is solid ground and the screen is clipped
      // under it** (I-86, ADR-0207). The Atlas's map is painted at the size
      // of the window; with nothing clipping it, it drew over the clock and
      // through the head (the owner's screenshot, 9 Dec 2026).
      page = PaperGround(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(height: top),
            Expanded(
              child: ClipRect(
                // The screen pads for the status bar itself; the solid
                // inset above has taken that already.
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: RoomScope(back: _back, child: widget.child),
                ),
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
      final double head = RoomHead.heightFor(context, title: widget.title);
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
                  RoomHead(title: widget.title, onBack: _back, under: _under),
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

/// The way back, for a screen that draws its own head (`Room.fill`).
class RoomScope extends InheritedWidget {
  const RoomScope({super.key, required this.back, required super.child});

  /// Leaves the room, as the arrow and system back do.
  final VoidCallback back;

  /// The room's way back, or the shell's top dismissal where the screen
  /// stands without a room (a test's camera).
  static VoidCallback backOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RoomScope>()?.back ??
      () => ShellScope.maybeOf(context)?.dismissTop();

  @override
  bool updateShouldNotify(RoomScope old) => old.back != back;
}

/// A room's head: the back arrow and the title, and - where the room has
/// them - a control at the far end and a row of its own below (ADR-0207).
///
/// **One head for every room.** The Atlas drew a second one of its own, a
/// display-size title over a fade, under the room's arrow; two heads on one
/// screen was the inconsistency the owner sent a picture of. Now a screen
/// that draws its own head draws this one.
///
/// **At least 56, never exactly 56** (one look, M6): a long title at 200%
/// takes a second line rather than being cut by the bar. A [trailing]
/// control stands beside the title while the two fit on one line at the
/// reader's size, and steps onto a row of its own beneath it when they do
/// not; [below] always has its own row. [heightFor] measures the same rule,
/// so what scrolls or pans under the head starts below it on the first
/// frame.
///
/// [under] says something is under it: then it is sharp glass (ADR-0206),
/// and clear paper when not.
class RoomHead extends StatelessWidget {
  const RoomHead({
    super.key,
    required this.title,
    required this.onBack,
    this.under = false,
    this.backLabel = 'Back',
    this.trailing,
    this.trailingWidth = 0,
    this.trailingHeight = _arrow,
    this.below,
    this.belowHeight = 0,
  });

  final String title;
  final VoidCallback onBack;
  final bool under;

  /// What TalkBack says the arrow does: *Back*, or where it goes when that
  /// is not out of the room - the Atlas's map goes back to its list
  /// (ADR-0208).
  final String backLabel;

  /// A control one pill high at the far end: the Atlas's lenses on the map,
  /// its Map button on the list.
  final Widget? trailing;

  /// How wide [trailing] stands at the reader's size
  /// (`PaperChoice.rowWidth`).
  final double trailingWidth;

  /// How tall [trailing] stands at the reader's size
  /// (`PaperChoice.heightFor`): a pill is 44 at 100% and taller at 200%.
  final double trailingHeight;

  /// A row of its own under the title. No room passes one since ADR-0208,
  /// when the Atlas's lenses moved up beside its title; it stays for the
  /// next room that has more than one control.
  final Widget? below;

  /// How tall [below] stands (`PaperChoice.heightFor`).
  final double belowHeight;

  static const double _arrow = 44;
  static const double _row = 56;

  /// How tall the head stands on this window at the reader's size, without
  /// the status bar.
  static double heightFor(
    BuildContext context, {
    required String title,
    double trailingWidth = 0,
    double trailingHeight = _arrow,
    double belowHeight = 0,
  }) => _measure(
    context,
    title,
    trailingWidth,
    trailingHeight,
    belowHeight,
  ).height;

  /// Whether a control [trailingWidth] wide stands beside the title at the
  /// reader's size; when it does not, it has a row of its own the column's
  /// width, and a choice of pills may wrap there.
  static bool fitsBeside(
    BuildContext context, {
    required String title,
    required double trailingWidth,
  }) => _measure(context, title, trailingWidth, _arrow, 0).beside;

  /// Whether a trailing control fits beside the title, and the height of
  /// the whole head.
  static ({bool beside, double height}) _measure(
    BuildContext context,
    String title,
    double trailingWidth,
    double trailingHeight,
    double belowHeight,
  ) {
    final double width = MediaQuery.sizeOf(context).width;
    final double gutter = PaperSpace.gutterFor(width);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double room = math.max(
      0,
      width - (gutter - 12) - _arrow - 4 - gutter,
    );
    bool beside = false;
    if (trailingWidth > 0) {
      final TextPainter line = TextPainter(
        text: TextSpan(text: title, style: PaperType.sheet),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      beside = line.width + PaperSpace.s3 + trailingWidth <= room;
      line.dispose();
    }
    final TextPainter words =
        TextPainter(
          text: TextSpan(text: title, style: PaperType.sheet),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 2,
        )..layout(
          maxWidth: math.max(
            0,
            beside ? room - PaperSpace.s3 - trailingWidth : room,
          ),
        );
    double height = math.max(_row, words.height + 16);
    words.dispose();
    if (trailingWidth > 0 && beside) height = math.max(height, trailingHeight);
    if (trailingWidth > 0 && !beside) height += trailingHeight + PaperSpace.s2;
    if (belowHeight > 0) height += belowHeight + PaperSpace.s2;
    return (beside: beside, height: height);
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final double gutter = PaperSpace.gutterFor(width);
    final Widget? end = trailing;
    final Widget? low = below;
    final bool beside =
        end != null &&
        _measure(
          context,
          title,
          trailingWidth,
          trailingHeight,
          belowHeight,
        ).beside;

    Widget head = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _row),
      child: Row(
        children: <Widget>[
          SizedBox(width: gutter - 12),
          Semantics(
            container: true,
            button: true,
            label: backLabel,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBack,
              child: SizedBox(
                width: _arrow,
                height: _arrow,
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
          Expanded(
            child: Semantics(
              header: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PaperType.sheet.copyWith(color: p.ink),
                ),
              ),
            ),
          ),
          if (beside) ...<Widget>[const SizedBox(width: PaperSpace.s3), end],
          SizedBox(width: gutter),
        ],
      ),
    );
    if ((end != null && !beside) || low != null) {
      head = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          head,
          if (end != null && !beside)
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, PaperSpace.s2),
              child: Align(alignment: Alignment.centerLeft, child: end),
            ),
          if (low != null)
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, PaperSpace.s2),
              child: low,
            ),
        ],
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: under ? 1 : 0),
      duration: reduced(context) ? D.toast : D.reveal,
      curve: ease,
      builder: (BuildContext context, double t, Widget? row) =>
          PaperGlass(edge: GlassEdge.bottom, shown: t, child: row!),
      child: head,
    );
  }
}
