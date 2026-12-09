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
/// ([SheetBody]), and a release goes where the flick was going.
///
/// It paints its own ground and closes through `removeSheet`, never
/// `dismissTop` (both are in `docs/known-traps.md`). Under Reduce Motion it
/// fades in and out in [PaperMs.fade], with no growing at all.
///
/// **The templates' sheet** (ADR-0198). The list, form and picker sheets
/// (`design/paper/sheets.dart`) all open here, so it also does what the old
/// `Sheet` did for them:
///
/// - **two panes wide it is the pane** (ADR-0101, I-76): beside the list, no
///   scrim, fading in on [PaperMs.fade] rather than growing, closed by its
///   *Close*;
/// - **opened over a sheet it stacks**, growing out of the row tapped inside
///   that sheet and back into it, and lays no second shade ([UnderSheet]):
///   the page darkens once, however deep;
/// - **opened with nothing tapped** (`rise`: a shortcut, a notification, Ask
///   with its key not drawn) it rises from the window's foot;
/// - **a [foot]** holds what must stay in reach - a form's *Save* - under the
///   scroll and above the keyboard.
///
/// Since M6 it is the only sheet: the old `Sheet` went with its last caller,
/// the concept trail, which taught this one two things - a title that
/// follows the page ([Grown.retitle]) and a scroll that can stand at the
/// full height ([SheetScroll.tall]).
library;

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/widgets.dart';

import '../design/motion.dart' show reduced;
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import 'shell.dart';

/// Opens [body] in a sheet grown from [origin], the tapped thing's own
/// context.
///
/// [inked] for an ink control - the key, Start - whose ink the sheet grows
/// out of, showing [face] (the control's own words) while it fades. [from]
/// is the colour the origin stands on (a Pastel row's fill), [radius] its
/// corner.
///
/// [rise] when nothing on screen was tapped: [origin] is then only somewhere
/// under the shell, and the sheet rises from the window's foot and goes back
/// down into it. [foot] is drawn under the scroll, above the keyboard - a
/// form's *Save*, which must not scroll out of reach.
///
/// [page] in place of [body] and [foot] builds everything under the title
/// itself - a [SheetScroll] and a [SheetFoot] in a column - so one widget's
/// state can hold what both show: a form, whose *Save* reads what was typed
/// in its fields.
void showGrown(
  BuildContext origin, {
  required String title,
  WidgetBuilder? body,
  WidgetBuilder? foot,
  WidgetBuilder? page,
  bool inked = false,
  bool rise = false,
  Widget? face,
  Color? from,
  double radius = PaperRadius.fill,
  VoidCallback? onClosed,
}) {
  assert((body == null) != (page == null));
  ShellScope.of(origin).pushSheet(
    (BuildContext _) => Grown(
      origin: origin,
      title: title,
      inked: inked,
      rise: rise,
      face: face,
      from: from,
      radius: radius,
      onClosed: onClosed,
      body: body,
      foot: foot,
      page: page,
    ),
  );
}

/// The way a grown sheet's body closes it: `Grown.close(context)`.
class GrownScope extends InheritedWidget {
  const GrownScope({
    super.key,
    required this.close,
    required this.origin,
    required this.retitle,
    required super.child,
  });

  /// Shrinks the sheet back into where it came from, then runs [then].
  final void Function({VoidCallback? then}) close;

  /// Gives the sheet a new title - see [Grown.retitle].
  final ValueChanged<String> retitle;

  /// What was tapped to open it: it outlives the sheet, so a sheet that
  /// hands off to another opens that one from here ([Grown.handOff]).
  final BuildContext origin;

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
    this.body,
    this.foot,
    this.page,
    this.inked = false,
    this.rise = false,
    this.face,
    this.from,
    this.radius = PaperRadius.fill,
    this.onClosed,
  });

  final BuildContext origin;
  final String title;
  final WidgetBuilder? body;
  final WidgetBuilder? foot;

  /// Everything under the title, in place of [body] and [foot].
  final WidgetBuilder? page;
  final bool inked;
  final bool rise;
  final Widget? face;
  final Color? from;
  final double radius;
  final VoidCallback? onClosed;

  /// Closes the grown sheet [context] is inside, then runs [then] - after
  /// the sheet has gone home, so what it changed lands in view.
  static void close(BuildContext context, {VoidCallback? then}) =>
      GrownScope.maybeOf(context)?.close(then: then);

  /// Gives the grown sheet [context] is inside the title [title].
  ///
  /// For a sheet whose page changes under one title bar - the concept trail,
  /// stepping from one concept to the next in the same panel (ADR-0088) - so
  /// the bar names the page shown, not the one it opened on. Called from an
  /// event, never from a build. Standing alone, it does nothing.
  static void retitle(BuildContext context, String title) =>
      context.getInheritedWidgetOfExactType<GrownScope>()?.retitle(title);

  /// Swaps this sheet for the one [open] shows: this one goes home, then
  /// [open] runs from what was tapped to open it - this sheet's context is
  /// gone by then. Replaced rather than stacked, so closing the next one
  /// lands where the reader started, in one press. Standing alone - a test,
  /// the camera - [open] runs at once from [context].
  ///
  /// **When what was tapped has gone too, [open] runs from the window**, and
  /// the next sheet rises. Two panes wide that is the usual case: To do's
  /// pane is replaced by the task's (ADR-0101), so the task's row is gone,
  /// and *Open the note* did nothing at all.
  static void handOff(
    BuildContext context,
    void Function(BuildContext from) open,
  ) {
    final GrownScope? scope = GrownScope.maybeOf(context);
    if (scope == null) {
      open(context);
      return;
    }
    final BuildContext from = scope.origin;
    final BuildContext? Function()? window = ShellScope.maybeOf(
      context,
    )?.window;
    scope.close(
      then: () {
        final BuildContext? at = from.mounted ? from : window?.call();
        if (at != null && at.mounted) open(at);
      },
    );
  }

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

  /// The title in the bar: [Grown.title], until [Grown.retitle] says another.
  late final ValueNotifier<String> _title = ValueNotifier<String>(widget.title);

  /// Ticks whenever the panel's height changes, so the clip - which is the
  /// paper's edge - follows it. **The clip is not laid out with the panel**:
  /// it fills the window, so a panel that grew (the concept trail standing
  /// to its full height) or shrank (a row ticked away) kept its old edge,
  /// cutting off what grew and leaving paper where nothing was.
  final ValueNotifier<int> _resized = ValueNotifier<int>(0);

  /// Where the sheet came from, in window coordinates; re-measured on close.
  Rect? _from;

  bool _presented = false;
  bool _closing = false;

  /// Whether the shell has been told this sheet drew itself as the pane.
  bool _claimed = false;

  /// The pane to draw in, when the window is two panes wide (ADR-0101).
  Rect? get _pane => PaneHost.of(context)?.region;
  bool _pulling = false;
  bool _reduced = false;
  VoidCallback? _then;

  late final SheetBody _body = SheetBody(
    lowered: () => _drop.value > 0.5,
    pulling: () => _pulling,
    pull: _pullFromBody,
    release: _release,
  );

  /// Where a sheet with nothing tapped comes from: a line along the window's
  /// foot, so it rises out of the bottom edge and goes back into it.
  Rect _foot() {
    final Size window = MediaQuery.sizeOf(context);
    return Rect.fromLTWH(0, window.height, window.width, 0);
  }

  Rect? _measure(BuildContext c) {
    if (!c.mounted) return null;
    final RenderObject? box = c.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Where the sheet grows from and goes back into: the tapped thing, or
  /// the window's foot when it [Grown.rise]s - or when the origin is too
  /// big to have been the thing tapped. A screen not yet in the new look
  /// hands its whole page as the origin (an old row's tap gives no context
  /// of its own); growing out of the whole page would read as the page
  /// shrinking into a sheet, so it rises instead.
  Rect? _origin() {
    if (widget.rise) return _foot();
    final Rect? at = _measure(widget.origin);
    if (at != null && at.height > MediaQuery.sizeOf(context).height * 0.4) {
      return _foot();
    }
    return at;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final PaneHost? host = PaneHost.of(context);
    if (!_claimed && host?.region != null) {
      _claimed = true;
      host!.claim();
    }
    if (_presented) return;
    _presented = true;
    _reduced = reduced(context);
    _from = _origin();
    ShellScope.of(context).holdSheet?.call(
      context,
      SheetHandle(
        close: _close,
        follow: _followBack,
        settle: _settleBack,
        dims: true,
      ),
    );
    // A pane fades in where it stands: it came from the row beside it, not
    // out of it (ADR-0101). At rest underneath, should the window narrow.
    if (host?.region != null || _reduced || _from == null) {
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
    _title.dispose();
    _resized.dispose();
    super.dispose();
  }

  void _retitle(String title) => _title.value = title;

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
    _letGoOfTheKeyboard();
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
    if (_closing || _reduced || _pane != null) return;
    _drop.stop();
    _drop.value = _height * 0.12 * progress;
  }

  void _settleBack() {
    if (_closing || _reduced || _pane != null) return;
    springTo(_drop, 0, PaperSprings.thrown);
  }

  // ---- closing ----

  void _close({VoidCallback? then}) {
    if (then != null) _then = then;
    if (_closing) return;
    // **Nothing inside answers once it is going** - a rebuild, so the
    // contents stop taking taps for the whole way home. A second tap on
    // *Log it* during the close spring logged the spend twice.
    setState(() => _closing = true);
    _letGoOfTheKeyboard();
    // A pane leaves the way it came: it fades. Nothing threw it.
    if (_reduced || _pane != null) {
      _fade.reverse().whenComplete(_pop);
      return;
    }
    // Home to where it came from, as it is now; gone, then down.
    final Rect? back = _origin();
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

  /// Lets go of a field inside as the sheet starts to go, not once it is
  /// gone. Until its node is disposed a focused field keeps the keyboard up
  /// over a sheet already closing and blinks its cursor - a frame twice a
  /// second - so the keyboard now leaves with the sheet (the 8 Dec plan,
  /// step 6). A field anywhere else keeps its focus.
  void _letGoOfTheKeyboard() {
    final FocusNode? focused = FocusManager.instance.primaryFocus;
    final BuildContext? at = focused?.context;
    if (focused == null || at == null || !at.mounted) return;
    if (at.findAncestorStateOfType<_GrownState>() != this) return;
    focused.unfocus();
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

  /// What is under the title: the [page], or the [body] scrolling with the
  /// [foot] under it.
  Widget _page(BuildContext context) {
    final WidgetBuilder? page = widget.page;
    if (page != null) return page(context);
    final WidgetBuilder? foot = widget.foot;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SheetScroll(
          footed: foot != null,
          child: Builder(builder: widget.body!),
        ),
        if (foot != null) SheetFoot(child: Builder(builder: foot)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final Rect? pane = _pane;
    if (pane != null) return _asPane(context, p, pane);
    final bool dimmed = UnderSheet.dimmedOf(context);
    final MediaQueryData mq = MediaQuery.of(context);
    final double keyboard = mq.viewInsets.bottom;
    final double safe = keyboard > 0 ? 0 : mq.padding.bottom;
    final double maxH = mq.size.height - keyboard - mq.padding.top - 12;
    final double gutter = PaperSpace.gutterFor(mq.size.width);

    final Widget panel = Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 560, maxHeight: maxH),
          child: NotificationListener<SizeChangedLayoutNotification>(
            onNotification: (SizeChangedLayoutNotification _) {
              _resized.value++;
              return true;
            },
            child: SizeChangedLayoutNotifier(
              child: KeyedSubtree(
                key: _panel,
                child: GrownScope(
                  close: _close,
                  origin: widget.origin,
                  retitle: _retitle,
                  child: IgnorePointer(
                    ignoring: _closing,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _Grab(
                          onDrag: _move,
                          onRelease: _release,
                          onClose: _close,
                        ),
                        _Head(
                          title: _title,
                          gutter: gutter,
                          onClose: _close,
                          onDrag: _move,
                          onRelease: _release,
                        ),
                        Flexible(
                          child: _GrownLayout(
                            gutter: gutter,
                            bottom: safe,
                            physics: _body,
                            pane: false,
                            child: Builder(builder: _page),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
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
                      // Clear over a sheet that already dims (ADR-0198): the
                      // page darkens once, however deep.
                      child: ColoredBox(
                        color: p.scrim.withValues(
                          alpha: dimmed ? 0 : p.scrim.a * t * down,
                        ),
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
                        reclip: _resized,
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

  /// The same sheet as the pane beside the list (ADR-0101, I-76): no scrim -
  /// the list stays in reach, and a tap on another row replaces what this
  /// shows - the window's height, the status bar's room above the title and
  /// the gesture bar's under the last line. The keyboard lifts the body and
  /// the foot, not the pane. A region, not a route, so it is announced as a
  /// container.
  Widget _asPane(BuildContext context, Paper p, Rect pane) {
    final MediaQueryData mq = MediaQuery.of(context);
    final double keyboard = mq.viewInsets.bottom;
    final double safe = keyboard > 0 ? 0 : mq.padding.bottom;
    final double gutter = PaperSpace.gutterFor(pane.width);
    return Stack(
      children: <Widget>[
        Positioned.fromRect(
          rect: pane,
          child: FadeTransition(
            opacity: _fade,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.sheet,
                  border: Border(left: BorderSide(color: p.hairline)),
                ),
                child: MediaQuery(
                  // The pane's own width, so what is inside measures against
                  // the room it has rather than the whole window.
                  data: mq.copyWith(size: pane.size),
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: mq.padding.top,
                      bottom: keyboard,
                    ),
                    child: GrownScope(
                      close: _close,
                      origin: widget.origin,
                      retitle: _retitle,
                      child: IgnorePointer(
                        ignoring: _closing,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _Head(
                              title: _title,
                              gutter: gutter,
                              onClose: _close,
                            ),
                            Expanded(
                              child: _GrownLayout(
                                gutter: gutter,
                                bottom: safe,
                                physics: const BouncingScrollPhysics(),
                                pane: true,
                                child: Builder(builder: _page),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The clip the sheet grows inside: from the tapped thing's rectangle to the
/// panel's own, corners from the thing's to the sheet's.
class _GrowClip extends CustomClipper<Path> {
  _GrowClip({
    required Listenable reclip,
    required this.t,
    required this.from,
    required this.fromRadius,
    required this.layer,
    required this.panel,
  }) : super(reclip: reclip);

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
    this.onDrag,
    this.onRelease,
  });

  /// The sheet's title, which a trail of pages changes ([Grown.retitle]).
  final ValueListenable<String> title;
  final double gutter;
  final VoidCallback onClose;

  /// Null in a pane, which cannot be dragged away: it did not rise, and a
  /// drag across a pane beside a list is a scroll.
  final ValueChanged<double>? onDrag;
  final ValueChanged<double>? onRelease;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final ValueChanged<double>? drag = onDrag;
    final ValueChanged<double>? release = onRelease;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: drag == null
          ? null
          : (DragUpdateDetails d) => drag(d.delta.dy),
      onVerticalDragEnd: release == null
          ? null
          : (DragEndDetails d) => release(d.primaryVelocity ?? 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: EdgeInsets.fromLTRB(gutter, 2, gutter - 12, 0),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  child: ValueListenableBuilder<String>(
                    valueListenable: title,
                    builder: (BuildContext context, String said, Widget? _) =>
                        Text(
                          said,
                          style: PaperType.sheet.copyWith(color: p.ink),
                        ),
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

/// How a grown sheet lays out what is under its title, for [SheetScroll]
/// and [SheetFoot]: its margins, the room under the last line, the scroll's
/// physics, and whether it is the pane.
class _GrownLayout extends InheritedWidget {
  const _GrownLayout({
    required this.gutter,
    required this.bottom,
    required this.physics,
    required this.pane,
    required super.child,
  });

  final double gutter;

  /// The gesture bar's room, when the keyboard is down.
  final double bottom;

  /// The body handing a drag down to the sheet at its top, as a sheet; a
  /// plain bounce as the pane.
  final ScrollPhysics physics;

  /// The window's height to fill, with the foot at its bottom.
  final bool pane;

  static _GrownLayout? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GrownLayout>();

  @override
  bool updateShouldNotify(_GrownLayout old) =>
      old.gutter != gutter ||
      old.bottom != bottom ||
      old.physics != physics ||
      old.pane != pane;
}

/// What scrolls under a grown sheet's title, in its margins. A child of the
/// page's column: as a sheet it is as tall as what it holds, up to the room
/// there is; as the pane it fills the window's height.
///
/// Standing alone - a test, the camera - it is only its child.
class SheetScroll extends StatelessWidget {
  const SheetScroll({
    super.key,
    required this.child,
    this.footed = false,
    this.controller,
    this.tall = false,
  });

  final Widget child;

  /// A [SheetFoot] follows, so the last line needs no room for the gesture
  /// bar: the foot keeps it.
  final bool footed;

  /// The scroll, for a page that swaps what it shows and puts each one back
  /// where the reader left it - the concept trail.
  final ScrollController? controller;

  /// Stand at the sheet's full height rather than hugging the content. The
  /// concept trail turns it on at its first step, so the panel's top edge
  /// moves once and not with every page after.
  final bool tall;

  /// The grown sheet's gutter around [context], or the paper's own outside
  /// one - for what a [Grown.page] draws above its scroll, such as the
  /// concept trail's road back, which lines up with the text below it.
  static double gutterOf(BuildContext context) =>
      _GrownLayout.of(context)?.gutter ?? PaperSpace.gutter;

  @override
  Widget build(BuildContext context) {
    final _GrownLayout? layout = _GrownLayout.of(context);
    if (layout == null) return child;
    return Flexible(
      fit: layout.pane || tall ? FlexFit.tight : FlexFit.loose,
      child: SingleChildScrollView(
        controller: controller,
        physics: layout.physics,
        padding: EdgeInsets.fromLTRB(
          layout.gutter,
          4,
          layout.gutter,
          footed ? PaperSpace.s3 : 28 + layout.bottom,
        ),
        child: child,
      ),
    );
  }
}

/// What must stay in reach under the scroll - a form's *Save* - above the
/// keyboard, with a hairline between. Standing alone it follows what is
/// above it.
class SheetFoot extends StatelessWidget {
  const SheetFoot({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final _GrownLayout? layout = _GrownLayout.of(context);
    if (layout == null) {
      return Padding(
        padding: const EdgeInsets.only(top: PaperSpace.s5),
        child: child,
      );
    }
    final Paper p = Paper.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.hairline)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          layout.gutter,
          PaperSpace.s3,
          layout.gutter,
          PaperSpace.s4 + layout.bottom,
        ),
        child: child,
      ),
    );
  }
}

/// The body's scroll, with one drag shared between it and the sheet.
///
/// **Physics, because that is where a drag's every point passes.** A
/// `GestureDetector` beside the scroll view would fight it for the same
/// finger; this sits inside it and decides, point by point, how much of the
/// finger's travel is the body's. While the sheet is lowered, or the body is
/// at its top and the finger moves down, the travel is the sheet's and the
/// body does not move. Released while lowered, the fling is the sheet's too.
///
/// Always scrollable, so a short body that does not scroll still carries the
/// pull - otherwise only the handle could take a short sheet away.
class SheetBody extends BouncingScrollPhysics {
  const SheetBody({
    required this.lowered,
    required this.pulling,
    required this.pull,
    required this.release,
    super.parent,
  });

  /// Whether the sheet is anywhere but at rest.
  final bool Function() lowered;

  /// Whether this drag has moved the sheet - see `_GrownState._pulling`.
  final bool Function() pulling;

  /// Hands the sheet a piece of the drag; returns what the body keeps.
  final double Function(double offset) pull;

  /// Hands the sheet the release, downward positive.
  final void Function(double velocity) release;

  @override
  SheetBody applyTo(ScrollPhysics? ancestor) => SheetBody(
    lowered: lowered,
    pulling: pulling,
    pull: pull,
    release: release,
    parent: buildParent(
      const AlwaysScrollableScrollPhysics().applyTo(ancestor),
    ),
  );

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    // `offset` > 0 is the finger moving down, toward the top of the body.
    final bool atTop = position.pixels <= position.minScrollExtent;
    if (lowered() || (atTop && offset > 0)) {
      final double kept = pull(offset);
      if (kept == 0) return 0;
      return super.applyPhysicsToUserOffset(position, kept);
    }
    return super.applyPhysicsToUserOffset(position, offset);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (pulling()) {
      // A scroll's velocity is positive towards the end of the body, which is
      // the finger moving up: the sheet's downward velocity is its negative.
      release(-velocity);
      return null;
    }
    return super.createBallisticSimulation(position, velocity);
  }
}
