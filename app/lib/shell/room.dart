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
library;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/widgets.dart';

import '../design/glyph.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import 'shell.dart';

/// Pushes a room titled [title] holding [body].
void showRoom(
  BuildContext context, {
  required String title,
  required WidgetBuilder body,
}) {
  ShellScope.of(
    context,
  ).pushSheet((BuildContext c) => Room(title: title, child: body(c)));
}

/// The frame: ground, a bar with the back arrow and the title, and the body in
/// one scroll.
class Room extends StatefulWidget {
  const Room({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_in.status == AnimationStatus.dismissed) {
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

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double top = MediaQuery.paddingOf(context).top;
    final double width = MediaQuery.sizeOf(context).width;
    final bool calm = reduced(context);

    final Widget page = ColoredBox(
      color: p.ground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(height: top),
          SizedBox(
            height: 56,
            child: Row(
              children: <Widget>[
                const SizedBox(width: M.margin - 12),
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
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Typo.title(context).copyWith(color: p.ink),
                    ),
                  ),
                ),
                const SizedBox(width: M.margin),
              ],
            ),
          ),
          Expanded(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: <Widget>[
                SliverToBoxAdapter(
                  child: Measured(
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: M.margin,
                        right: M.margin,
                        top: 8,
                        bottom: MediaQuery.paddingOf(context).bottom + 32,
                      ),
                      child: widget.child,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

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

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: widget.title,
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: _in,
        child: swiped,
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
