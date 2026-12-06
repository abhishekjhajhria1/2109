/// A sheet that grows out of what was tapped, and goes back into it
/// (ADR-0191; the drawing's one sheet).
///
/// Tap a row and its sheet opens from the row; tap the + Ask key and the
/// sheet opens out of the key. Three layers move on one spring
/// ([PaperSprings.open]), all inside one clip that runs from the tapped
/// thing's rectangle to the sheet's:
///
/// - **the ink** of an ink control (the key, Start) fills the clip at first
///   and fades over the first [PaperGrow.inkOut] - the key becoming paper;
/// - **the paper** is opaque from the first frame out of ink, and fades in
///   over [PaperGrow.paperIn] out of a plain row, which had none;
/// - **the content** is laid out at its final size from the first frame -
///   nothing reflows - and fades in from [PaperGrow.contentFrom] to
///   [PaperGrow.contentTo].
///
/// Closed by Close, the scrim, system back or a predictive back, it shrinks
/// back into where it came from, measured again on the way out; if that is
/// gone (the row it came from was ticked away) it leaves downward. A drag
/// down follows the finger, the body handing over to the sheet at its top
/// as the old sheets do ([SheetBody]), and a release goes where the flick
/// was going.
///
/// It paints its own ground and closes through `removeSheet`, never
/// `dismissTop` (both are in `docs/known-traps.md`). Under Reduce Motion it
/// fades in and out in [PaperMs.fade], with no growing at all.
///
/// The old `Sheet` (about forty-five sheets) is untouched: this is the new
/// look's, used by Today, + Ask and the item sheet until R3 converts the
/// rest.
library;

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/widgets.dart';

import '../design/motion.dart' show reduced;
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import 'sheet.dart' show SheetBody;
import 'shell.dart';

/// Opens [body] in a sheet grown from [origin], the tapped thing's own
/// context.
///
/// [inked] for an ink control - the key, Start - whose ink the sheet grows
/// out of, showing [face] (the control's own words) while it fades. [from]
/// is the colour the origin stands on (a Pastel row's fill), [radius] its
/// corner.
void showGrown(
  BuildContext origin, {
  required String title,
  required WidgetBuilder body,
  bool inked = false,
  Widget? face,
  Color? from,
  double radius = PaperRadius.fill,
  VoidCallback? onClosed,
}) {
  ShellScope.of(origin).pushSheet(
    (BuildContext _) => Grown(
      origin: origin,
      title: title,
      inked: inked,
      face: face,
      from: from,
      radius: radius,
      onClosed: onClosed,
      body: body,
    ),
  );
}

/// The way a grown sheet's body closes it: `Grown.close(context)`.
class GrownScope extends InheritedWidget {
  const GrownScope({super.key, required this.close, required super.child});

  /// Shrinks the sheet back into where it came from, then runs [then].
  final void Function({VoidCallback? then}) close;

  static GrownScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GrownScope>();

  @override
  bool updateShouldNotify(GrownScope old) => false;
}

/// The grown sheet itself. Built by [showGrown].
class Grown extends StatefulWidget {
  const Grown({
    super.key,
    required this.origin,
    required this.title,
    required this.body,
    this.inked = false,
    this.face,
    this.from,
    this.radius = PaperRadius.fill,
    this.onClosed,
  });

  final BuildContext origin;
  final String title;
  final WidgetBuilder body;
  final bool inked;
  final Widget? face;
  final Color? from;
  final double radius;
  final VoidCallback? onClosed;

  /// Closes the grown sheet [context] is inside, then runs [then] - after
  /// the sheet has gone home, so what it changed lands in view.
  static void close(BuildContext context, {VoidCallback? then}) =>
      GrownScope.maybeOf(context)?.close(then: then);

  @override
  State<Grown> createState() => _GrownState();
}

class _GrownState extends State<Grown> with TickerProviderStateMixin {
  /// 0 is the tapped thing, 1 the sheet at rest.
  late final AnimationController _t = AnimationController.unbounded(
    vsync: this,
  );

  /// How far a finger or a throw has carried the sheet down, in points.
  late final AnimationController _drop = AnimationController.unbounded(
    vsync: this,
  );

  /// The whole sheet's opacity under Reduce Motion; 1 otherwise.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: PaperMs.of(PaperMs.fade),
  );

  final GlobalKey _layer = GlobalKey();
  final GlobalKey _panel = GlobalKey();

  /// Where the sheet came from, in window coordinates; re-measured on close.
  Rect? _from;

  bool _presented = false;
  bool _closing = false;
  bool _pulling = false;
  bool _reduced = false;
  VoidCallback? _then;

  late final SheetBody _body = SheetBody(
    lowered: () => _drop.value > 0.5,
    pulling: () => _pulling,
    pull: _pullFromBody,
    release: _release,
  );

  Rect? _measure(BuildContext c) {
    if (!c.mounted) return null;
    final RenderObject? box = c.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_presented) return;
    _presented = true;
    _reduced = reduced(context);
    _from = _measure(widget.origin);
    ShellScope.of(context).holdSheet?.call(
      context,
      SheetHandle(close: _close, follow: _followBack, settle: _settleBack),
    );
    if (_reduced || _from == null) {
      _t.value = 1;
      _fade.forward();
    } else {
      _fade.value = 1;
      springTo(_t, 1, PaperSprings.open);
    }
  }

  @override
  void dispose() {
    _t.dispose();
    _drop.dispose();
    _fade.dispose();
    super.dispose();
  }

  /// The panel's height when last measured. Read in gesture handlers and
  /// after a frame, never during build, where a render box has no size yet.
  double _restHeight = 400;

  double get _height {
    final RenderObject? box = _panel.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) _restHeight = box.size.height;
    return _restHeight;
  }

  // ---- dragging ----

  void _move(double dy) {
    // Once closing, a finger cannot catch it: stopping the close spring part
    // way left the sheet half-sized on screen, with every way to close it
    // already spent (`_closing` turns each one away).
    if (_closing) return;
    _height;
    _t.stop();
    _drop.stop();
    final double next = _drop.value + dy;
    // Up past the rest gives a little and no more: a band, not a wall.
    _drop.value = next < 0 ? -math.min(24.0, -next * 0.3) : next;
  }

  double _pullFromBody(double offset) {
    _pulling = true;
    if (offset < 0 && _drop.value > 0) {
      final double used = math.min(-offset, _drop.value);
      _move(-used);
      return offset + used;
    }
    _move(offset);
    return 0;
  }

  void _release(double velocity) {
    _pulling = false;
    if (_closing) return;
    // Projected along the flick, as a scroll's decay would carry it.
    final double projected = _drop.value + velocity * 0.25;
    if (projected > _height * 0.5) {
      _throwAway(velocity);
    } else {
      _drop.animateWith(
        SpringSimulation(
          PaperSprings.thrown.description,
          _drop.value,
          0,
          velocity,
        ),
      );
    }
  }

  /// Thrown down: it goes on down, at the finger's speed, and is gone.
  void _throwAway(double velocity) {
    if (_closing) return;
    _closing = true;
    final double end = _height + 48;
    _drop.animateWith(
      SpringSimulation(
        PaperSprings.thrown.description,
        _drop.value,
        end,
        math.max(velocity, 600),
      ),
    );
    void watch() {
      if (_drop.value >= _height) {
        _drop.removeListener(watch);
        _pop();
      }
    }

    _drop.addListener(watch);
  }

  // ---- predictive back ----

  void _followBack(double progress) {
    if (_closing || _reduced) return;
    _drop.stop();
    _drop.value = _height * 0.12 * progress;
  }

  void _settleBack() {
    if (_closing || _reduced) return;
    springTo(_drop, 0, PaperSprings.thrown);
  }

  // ---- closing ----

  void _close({VoidCallback? then}) {
    if (then != null) _then = then;
    if (_closing) return;
    _closing = true;
    if (_reduced) {
      _fade.reverse().whenComplete(_pop);
      return;
    }
    // Home to where it came from, as it is now; gone, then down.
    final Rect? back = _measure(widget.origin);
    final Size window = MediaQuery.sizeOf(context);
    _from =
        back ??
        Rect.fromLTWH(0, window.height + 8, window.width, _height * 0.6);
    _drop.stop();
    springTo(_t, 0, PaperSprings.open);
    void watch() {
      if (_t.value <= 0.02) {
        _t.removeListener(watch);
        _pop();
      }
    }

    _t.addListener(watch);
  }

  void _pop() {
    if (!mounted) return;
    final ShellScope scope = ShellScope.of(context);
    final VoidCallback? then = _then;
    final VoidCallback? closed = widget.onClosed;
    final void Function(BuildContext)? remove = scope.removeSheet;
    if (remove != null) {
      remove(context);
    } else {
      scope.dismissTop();
    }
    closed?.call();
    if (then != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => then());
    }
  }

  // ---- drawing ----

  static double _between(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final MediaQueryData mq = MediaQuery.of(context);
    final double keyboard = mq.viewInsets.bottom;
    final double maxH = mq.size.height - keyboard - mq.padding.top - 12;
    final double gutter = PaperSpace.gutterFor(mq.size.width);

    final Widget panel = Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 560, maxHeight: maxH),
          child: KeyedSubtree(
            key: _panel,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _Grab(onDrag: _move, onRelease: _release, onClose: _close),
                _Head(
                  title: widget.title,
                  gutter: gutter,
                  onClose: _close,
                  onDrag: _move,
                  onRelease: _release,
                ),
                Flexible(
                  child: SingleChildScrollView(
                    physics: _body,
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      4,
                      gutter,
                      28 + (keyboard > 0 ? 0 : mq.padding.bottom),
                    ),
                    child: GrownScope(
                      close: _close,
                      child: Builder(builder: widget.body),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: FadeTransition(
        opacity: _fade,
        child: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[_t, _drop]),
          builder: (BuildContext context, Widget? panel) {
            final double t = _t.value.clamp(0.0, 1.0);
            final double drop = math.max(0.0, _drop.value);
            final double down = 1 - (drop / _restHeight).clamp(0.0, 1.0);
            final double ink = widget.inked
                ? 1 - _between(t, 0, PaperGrow.inkOut)
                : 0;
            final double paper = widget.inked
                ? 1
                : _between(t, 0, PaperGrow.paperIn);
            final double content = _between(
              t,
              PaperGrow.contentFrom,
              PaperGrow.contentTo,
            );
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: Semantics(
                    button: true,
                    label: 'Dismiss',
                    onTap: _close,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _close,
                      child: ColoredBox(
                        color: p.scrim.withValues(alpha: p.scrim.a * t * down),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Transform.translate(
                    offset: Offset(0, _drop.value),
                    child: ClipPath(
                      key: _layer,
                      clipper: _GrowClip(
                        t: t,
                        from: _from,
                        fromRadius: widget.radius,
                        layer: _layer,
                        panel: _panel,
                      ),
                      child: Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: ColoredBox(
                              color: Color.lerp(
                                widget.from ?? p.sheet.withValues(alpha: 0),
                                p.sheet,
                                paper,
                              )!,
                            ),
                          ),
                          Positioned.fill(
                            child: Opacity(opacity: content, child: panel),
                          ),
                          if (ink > 0)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: ColoredBox(
                                  color: p.ink.withValues(alpha: ink),
                                ),
                              ),
                            ),
                          if (ink > 0 && widget.face != null && _from != null)
                            Positioned.fromRect(
                              rect: _from!,
                              child: IgnorePointer(
                                child: Opacity(
                                  opacity: ink,
                                  child: Center(child: widget.face),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          child: panel,
        ),
      ),
    );
  }
}

/// The clip the sheet grows inside: from the tapped thing's rectangle to the
/// panel's own, corners from the thing's to the sheet's.
class _GrowClip extends CustomClipper<Path> {
  _GrowClip({
    required this.t,
    required this.from,
    required this.fromRadius,
    required this.layer,
    required this.panel,
  });

  final double t;
  final Rect? from;
  final double fromRadius;
  final GlobalKey layer;
  final GlobalKey panel;

  @override
  Path getClip(Size size) {
    final RenderBox? layerBox =
        layer.currentContext?.findRenderObject() as RenderBox?;
    final RenderBox? panelBox =
        panel.currentContext?.findRenderObject() as RenderBox?;
    Rect to = Offset.zero & size;
    if (layerBox != null &&
        panelBox != null &&
        layerBox.hasSize &&
        panelBox.hasSize) {
      final Offset at = panelBox.localToGlobal(Offset.zero, ancestor: layerBox);
      // To the window's foot: the paper runs under the gesture bar.
      to = Rect.fromLTRB(
        at.dx,
        at.dy,
        at.dx + panelBox.size.width,
        size.height,
      );
    }
    Rect start = to;
    if (from != null && layerBox != null && layerBox.attached) {
      final Offset o = layerBox.globalToLocal(from!.topLeft);
      start = o & from!.size;
    }
    final Rect r = Rect.lerp(start, to, t)!;
    final double r0 = math.min(fromRadius, start.shortestSide / 2);
    final double top = lerpDouble(r0, PaperRadius.sheet, t)!;
    final double bottom = lerpDouble(r0, 0, t)!;
    return Path()..addRRect(
      RRect.fromRectAndCorners(
        r,
        topLeft: Radius.circular(top),
        topRight: Radius.circular(top),
        bottomLeft: Radius.circular(bottom),
        bottomRight: Radius.circular(bottom),
      ),
    );
  }

  @override
  bool shouldReclip(_GrowClip old) => true;
}

/// The grip: a short bar, the first thing a screen reader hears as Close.
class _Grab extends StatelessWidget {
  const _Grab({
    required this.onDrag,
    required this.onRelease,
    required this.onClose,
  });

  final ValueChanged<double> onDrag;
  final ValueChanged<double> onRelease;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Semantics(
      button: true,
      label: 'Close',
      onTap: onClose,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (DragUpdateDetails d) => onDrag(d.delta.dy),
        onVerticalDragEnd: (DragEndDetails d) =>
            onRelease(d.primaryVelocity ?? 0),
        child: SizedBox(
          height: 20,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: p.ink.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The title and the one way back, and a second place to grab the sheet.
class _Head extends StatelessWidget {
  const _Head({
    required this.title,
    required this.gutter,
    required this.onClose,
    required this.onDrag,
    required this.onRelease,
  });

  final String title;
  final double gutter;
  final VoidCallback onClose;
  final ValueChanged<double> onDrag;
  final ValueChanged<double> onRelease;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: (DragUpdateDetails d) => onDrag(d.delta.dy),
      onVerticalDragEnd: (DragEndDetails d) =>
          onRelease(d.primaryVelocity ?? 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: EdgeInsets.fromLTRB(gutter, 2, gutter - 12, 0),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: PaperType.sheet.copyWith(color: p.ink),
                  ),
                ),
              ),
              WordButton(label: 'Close', onTap: onClose),
            ],
          ),
        ),
      ),
    );
  }
}
