/// A bottom sheet, and the second — and last — place glass is spent.
///
/// The shell draws whatever `pushSheet` is handed at `Positioned.fill`, so a
/// sheet owns the whole window: a scrim that dismisses on tap, and a panel that
/// rises from the bottom. Two things make it feel native rather than webby, and
/// both are the `apple-feel` rules made concrete:
///
/// - **The present is the curve; the release is a spring.** Opening is
///   system-initiated — a tap somewhere caused it, there was no finger on the
///   sheet — so it rises on `ease`. A drag is a finger, so its velocity is
///   inherited by [Springs.thrown] on release. Getting this backwards is the
///   most common motion defect in the project's history.
/// - **The body pulls the sheet once it is scrolled to the top**, as a native
///   sheet does: reading upward, the body scrolls; at the top, the same finger
///   carries on and takes the whole sheet down, and back up again before the
///   body moves. [_SheetBody] routes each part of one drag to whichever of the
///   two it belongs to, so neither ever moves while the other should.
/// - **Released, it goes where the flick was going** (`apple-feel` section 5):
///   the position is projected forward along the finger's velocity and the
///   sheet leaves or settles by where that lands, never by where it let go.
///   Pulled past its rest it resists, rubber-banded, and springs back.
/// - **The page behind recedes** to [D.behind] on the sheet's own rise.
///
/// Under Reduce Motion the panel simply appears and simply goes — the state
/// change is kept, the travel dropped.
///
/// **Two panes wide, the same sheet is a pane** (ADR-0101): drawn beside the
/// list it was opened from, with no scrim, fading in rather than rising - it
/// did not come from below, it came from the row beside it. The content is the
/// same widget in both frames; only the frame and the entrance differ, as the
/// design book asks of every panel.
library;

import 'dart:ui' as ui;

import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/widgets.dart';

import '../design/atmosphere.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import 'shell.dart';

/// Presents [child] as a bottom sheet through the shell.
///
/// A convenience so a caller writes `showSheet(context, (c) => …)` instead of
/// reaching for `ShellScope` and wrapping the content in a [Sheet] by hand —
/// the two are always used together.
void showSheet(BuildContext context, WidgetBuilder child) {
  ShellScope.of(context).pushSheet((BuildContext c) => Sheet(child: child(c)));
}

/// The scrim-and-panel chrome. The content is [child] and owns its own layout;
/// this widget owns only how the panel arrives, leaves, and follows a finger.
class Sheet extends StatefulWidget {
  const Sheet({
    super.key,
    required this.child,
    this.header,
    this.controller,
    this.tall,
  });

  /// What sits inside the panel. Given the panel's inner padding already, so a
  /// caller passes a bare `Column`.
  final Widget child;

  /// Held under the handle and **outside** the scroll, so it stays in view
  /// however far the body is read. The concept trail is the one user: the road
  /// back is worth most at the bottom of a long page.
  final Widget? header;

  /// The body's scroll, for a caller that swaps what the body shows and has to
  /// put each page back where the reader left it.
  final ScrollController? controller;

  /// **Null for a sheet that always hugs its content**, which is every sheet
  /// but one. A sheet that can grow passes `false`, then `true` when it should
  /// stand at its full height, and the change animates.
  ///
  /// Tall is what keeps a sheet whose body is swapped from jumping on every
  /// swap: each page would otherwise set a different height, and the panel's
  /// top edge would move with every step.
  final bool? tall;

  @override
  State<Sheet> createState() => _SheetState();
}

class _SheetState extends State<Sheet> with TickerProviderStateMixin {
  /// 0 is fully below the screen, 1 is at rest. The panel translates by
  /// `1 - value` of its **own** height, so nothing here needs to measure it in
  /// advance — [FractionalTranslation] does that against the laid-out child.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: D.sheet,
    value: 0,
  );

  /// Measured on demand from the panel, so a drag is normalised against the
  /// distance actually on screen rather than against the whole window.
  final GlobalKey _panelKey = GlobalKey();

  bool _presented = false;
  bool _closing = false;

  /// Whether the shell has been told this sheet drew itself as the pane.
  bool _claimed = false;

  /// How far past its rest the panel has been pulled up, in points - already
  /// rubber-banded. Springs back to 0 on [Springs.move]: it was placed, not
  /// thrown.
  late final AnimationController _over = AnimationController.unbounded(
    vsync: this,
  );

  /// The finger's own travel past the rest, before the band is applied.
  double _overRaw = 0;

  /// The page behind, which recedes as this rises. Null for a pane.
  Lift? _lift;

  /// The body's scroll physics, holding the routing between body and sheet.
  late final _SheetBody _body = _SheetBody(
    lowered: () => _c.value < 0.999 || _overRaw > 0,
    pulling: () => _pulling,
    pull: _pullFromBody,
    release: _settle,
  );

  /// Whether a drag on the body has moved the sheet since it began. Only then
  /// is the body's next fling the sheet's: the body's physics are also asked
  /// for a fling on every layout, with no finger anywhere.
  bool _pulling = false;

  /// The pane to draw in, when the window is two panes wide.
  Rect? get _pane => PaneHost.of(context)?.region;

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
    if (host?.region == null) {
      _lift = ShellScope.of(context).lift?..attach(_c);
    }
    // The present is system-initiated — the curve, not a spring. Reduce Motion
    // keeps the state change and drops the rise.
    if (reduced(context)) {
      _c.value = 1;
    } else {
      _c.animateTo(1, curve: ease, duration: D.sheet);
    }
  }

  @override
  void dispose() {
    _lift?.detach(_c);
    _c.dispose();
    _over.dispose();
    super.dispose();
  }

  double get _extent => _panelKey.currentContext?.size?.height ?? 1;

  /// How far a pull past the rest may go before it stops giving: a third of
  /// the panel, which the band approaches and never reaches.
  double get _bandRoom => (_extent / 3).clamp(40.0, 160.0);

  void _drag(DragUpdateDetails d) => _move(d.primaryDelta!);

  /// Moves the sheet by [dy] points, downward positive: first out of any pull
  /// past the rest, then down the window - or up, into the band.
  void _move(double dy) {
    _c.stop();
    _over.stop();
    if (dy < 0 && _c.value >= 1) {
      _overRaw -= dy;
    } else if (dy > 0 && _overRaw > 0) {
      final double back = dy.clamp(0.0, _overRaw);
      _overRaw -= back;
      _c.value -= (dy - back) / _extent;
    } else {
      _c.value -= dy / _extent;
    }
    _over.value = _band(_overRaw);
  }

  /// `apple-feel` section 6: progressive resistance, never a hard stop.
  double _band(double raw) {
    final double room = _bandRoom;
    return raw * room * 0.55 / (room + 0.55 * raw);
  }

  /// A drag on the body that belongs to the sheet. Returns what is left over
  /// for the body to scroll, in the scroll's own sign (positive = finger down).
  double _pullFromBody(double offset) {
    _pulling = true;
    // Finger moving up with the sheet lowered: raise it, and only what is left
    // once it is home goes to the body.
    if (offset < 0 && _c.value < 1) {
      final double room = (1 - _c.value) * _extent;
      final double used = (-offset).clamp(0.0, room);
      _move(-used);
      return offset + used;
    }
    if (offset < 0 && _overRaw > 0) return offset;
    _move(offset);
    return 0;
  }

  void _release(DragEndDetails d) => _settle(d.primaryVelocity ?? 0);

  /// Where the sheet goes when the finger leaves, at [velocity] points per
  /// second, downward positive.
  ///
  /// **Projected, not nearest** (`apple-feel` section 5): the exponential
  /// decay a system scroll uses carries the release about half a second's
  /// travel forward, and the sheet leaves if that lands below its middle. So a
  /// short hard flick dismisses, and a long slow drag let go with an upward
  /// flick comes home.
  void _settle(double velocity) {
    _pulling = false;
    if (_overRaw > 0) {
      _overRaw = 0;
      _over.animateWith(
        SpringSimulation(Springs.move, _over.value, 0, -velocity),
      );
      return;
    }
    final double projected = _c.value - (velocity / _extent) * 0.499;
    if (projected < 0.5) {
      _close(velocity: velocity);
    } else {
      // Settle home. Screen-up is negative dy, and value grows upward, so the
      // spring's velocity is the finger's, negated.
      handOff(
        _c,
        target: 1,
        pixelsPerSecond: -velocity,
        extent: _extent,
        spring: Springs.thrown,
      );
    }
  }

  void _pop() {
    if (mounted) ShellScope.of(context).dismissTop();
  }

  void _close({double velocity = 0}) {
    if (_closing) return;
    _closing = true;
    if (reduced(context)) {
      _pop();
      return;
    }
    // A pane leaves the way it came: it fades, on the curve. Nothing threw it.
    if (_pane != null) {
      _c.animateTo(0, curve: ease, duration: D.sheet).whenComplete(_pop);
      return;
    }
    handOff(
      _c,
      target: 0,
      pixelsPerSecond: -velocity,
      extent: _extent,
      spring: Springs.thrown,
    );
    // Pop the moment the panel is essentially gone, rather than waiting for the
    // spring's last settling millimetres off-screen.
    void watch() {
      if (_c.value <= 0.02) {
        _c.removeListener(watch);
        _pop();
      }
    }

    _c.addListener(watch);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Rect? pane = _pane;
    if (pane != null) return _asPane(context, p, pane);
    // **The keyboard, which a sheet anchored to the bottom is otherwise under.**
    // Nothing in this app took text inside a sheet until the notes editor, so
    // this was correct and untested at the same time. The panel is lifted by the
    // inset and its ceiling drops by it, so a tall note still stops short of the
    // status bar rather than growing behind the keyboard.
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final double maxH = (MediaQuery.sizeOf(context).height - keyboard) * 0.9;
    // The panel's surface runs this far below the window, so a sheet pulled up
    // into its band shows more of itself rather than daylight under its foot.
    const double under = 160;

    // **A route scope, declared by hand.** A modal route gives this for free;
    // this sheet is a widget in the shell's stack and is given nothing. The
    // scope is what tells a screen reader that a new surface arrived, rather
    // than that a few controls appeared out of nowhere.
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[_c, _over]),
        builder: (BuildContext context, Widget? panel) {
          // `panel` is the child below, built once and only slid by this builder.
          return Stack(
            children: [
              // The scrim deepens as the panel rises and dismisses on a tap. Its
              // opacity is tied to the panel's position, so dragging the sheet
              // down lightens the room in step.
              //
              // **Announced, because a full-screen tap target that says nothing
              // is worse than not having one.** The wording is the platform's own
              // for a barrier, so the reader is told there is a way out before
              // they are told what is in front of them.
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
                      color: const Color(
                        0xFF000000,
                      ).withValues(alpha: 0.44 * _c.value),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: -under,
                child: Transform.translate(
                  offset: Offset(0, -_over.value),
                  child: FractionalTranslation(
                    translation: Offset(0, 1 - _c.value),
                    child: panel,
                  ),
                ),
              ),
            ],
          );
        },
        // Built once and slid by the builder — the content does not rebuild per
        // frame of the animation.
        child: Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: Align(
            alignment: Alignment.bottomCenter,
            // A sheet holds itself narrower than a phone on a wide window rather
            // than stretching a column of prose across it.
            child: Measured(
              width: 560,
              child: _growing(
                context,
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: maxH + under,
                    minHeight: widget.tall ?? false ? maxH + under : 0,
                  ),
                  child: _Glass(
                    child: Column(
                      key: _panelKey,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _Handle(
                          onDrag: _drag,
                          onRelease: _release,
                          onClose: _close,
                        ),
                        ?widget.header,
                        Flexible(
                          child: SingleChildScrollView(
                            controller: widget.controller,
                            physics: _body,
                            padding: EdgeInsets.only(
                              left: M.margin,
                              right: M.margin,
                              top: 4,
                              bottom: bottomRoom(context),
                            ),
                            child: widget.child,
                          ),
                        ),
                        // The surface below the window - see `under`.
                        const SizedBox(height: under),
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
  }

  /// The same content as a pane beside the list (ADR-0101).
  ///
  /// **No scrim**: the list is meant to stay in reach, and tapping another row
  /// replaces what this shows. Full height, the status bar's room above the
  /// close and the gesture bar's below the last line; the keyboard lifts the
  /// scroll rather than the pane. Not a route - a region - so it announces
  /// itself as a container, not as a new screen.
  Widget _asPane(BuildContext context, Palette p, Rect pane) {
    final MediaQueryData mq = MediaQuery.of(context);
    return Stack(
      children: [
        Positioned.fromRect(
          rect: pane,
          child: FadeTransition(
            opacity: _c,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(
                    left: BorderSide(color: p.rule, width: M.hair),
                  ),
                ),
                child: MediaQuery(
                  // The pane's own width, so what is inside measures against
                  // the room it has rather than the whole window.
                  data: mq.copyWith(size: pane.size),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: mq.padding.top),
                      _PaneClose(onClose: _close),
                      ?widget.header,
                      Expanded(
                        child: SingleChildScrollView(
                          controller: widget.controller,
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.only(
                            left: M.margin,
                            right: M.margin,
                            top: 4,
                            bottom: bottomRoom(context) + mq.viewInsets.bottom,
                          ),
                          child: widget.child,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The panel, animating its height when [Sheet.tall] changes and only then.
  ///
  /// **Not every sheet**, which is why [Sheet.tall] is nullable: an
  /// `AnimatedSize` would also ease every other change of height a sheet has,
  /// and the note editor's panel rising with the keyboard must track the
  /// keyboard, not trail it. Under Reduce Motion the height simply changes.
  Widget _growing(BuildContext context, Widget panel) {
    if (widget.tall == null) return panel;
    return AnimatedSize(
      duration: reduced(context) ? Duration.zero : D.trail,
      curve: ease,
      alignment: Alignment.bottomCenter,
      child: panel,
    );
  }
}

/// The sheet's panel: glass, with first light at its top (ADR-0154).
///
/// **A thick material** (`glass-and-depth`): the page behind has receded and
/// dimmed, and the blur is what says it is still there - the reader half
/// sees the screen they came from move as the sheet is dragged. The tint is
/// near-opaque so every word on the sheet sits on something solid. The
/// sunrise the destinations open on (ADR-0152) lights its top, so a sheet
/// belongs to the same morning as the screen under it.
///
/// **No drop shadow under the glass**: Flutter paints it under the whole
/// box, and through translucency it shows as a darker panel. More contrast
/// asked for: the plain surface, its shadow, no blur.
class _Glass extends StatelessWidget {
  const _Glass({required this.child});

  final Widget child;

  static const BorderRadius _top = BorderRadius.vertical(
    top: Radius.circular(R.sheet),
  );

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool solid = MediaQuery.highContrastOf(context);
    if (solid) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: _top,
          border: Border(
            top: BorderSide(color: p.rule, width: M.hair * 2),
          ),
          boxShadow: [
            BoxShadow(
              color: p.isDark
                  ? const Color(0xB3000000)
                  : const Color(0x33171A22),
              blurRadius: 40,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: Squircle(radius: R.sheet, topOnly: true, child: child),
      );
    }
    return Squircle(
      radius: R.sheet,
      topOnly: true,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: _top,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: p.isDark
                  ? <Color>[
                      p.surface.withAlpha(0xD6),
                      p.surface.withAlpha(0xF0),
                    ]
                  : const <Color>[Color(0xE6FFFFFF), Color(0xF7FFFFFF)],
            ),
            border: Border(
              top: BorderSide(
                color: p.isDark
                    ? const Color(0x33FFFFFF)
                    : const Color(0xFFFFFFFF),
                width: M.hair * 2,
              ),
            ),
          ),
          child: Stack(
            children: <Widget>[
              // A breath of it, not the destination's full sunrise
              // (ADR-0155): the sheet is for reading.
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Opacity(opacity: 0.45, child: SunriseWash(height: 200)),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// The way out of a pane: a word, at the top, where a sheet has its handle.
///
/// A pane cannot be dragged away - it did not rise, and a drag across a pane
/// beside a list is a scroll - so it says *Close*, as the Atlas callout does.
class _PaneClose extends StatelessWidget {
  const _PaneClose({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: Semantics(
        button: true,
        label: 'Close',
        excludeSemantics: true,
        onTap: onClose,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onClose,
          // Sized to the word, not the row: a `Container` with an alignment
          // grows to the whole width and centred *Close* in the pane.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: M.touch),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: M.margin),
              child: Center(
                widthFactor: 1,
                child: Text(
                  'Close',
                  maxLines: 1,
                  style: Typo.label.copyWith(color: p.inkSoft),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The grip. A short bar, and the only part of the sheet that a drag moves —
/// the body underneath is free to scroll.
class _Handle extends StatelessWidget {
  const _Handle({
    required this.onDrag,
    required this.onRelease,
    required this.onClose,
  });

  final ValueChanged<DragUpdateDetails> onDrag;
  final ValueChanged<DragEndDetails> onRelease;

  /// What a reader who cannot drag does instead.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    // **A drag is not an affordance a screen reader can use.** The handle is
    // the one grip on the panel and it is drawn as a bar, which announces
    // nothing and cannot be flung by anybody navigating with a swipe gesture
    // that already means something else. As a button it is the first thing in
    // the panel, so the way out is heard before the contents.
    return Semantics(
      button: true,
      label: 'Close',
      onTap: onClose,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: onDrag,
        onVerticalDragEnd: onRelease,
        child: SizedBox(
          // A comfortable grab target above the content, reached with height
          // rather than by drawing a bar anyone could mistake for content.
          height: 26,
          child: Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: p.inkFaint.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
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
class _SheetBody extends BouncingScrollPhysics {
  const _SheetBody({
    required this.lowered,
    required this.pulling,
    required this.pull,
    required this.release,
    super.parent,
  });

  /// Whether the sheet is anywhere but at rest.
  final bool Function() lowered;

  /// Whether this drag has moved the sheet - see `_SheetState._pulling`.
  final bool Function() pulling;

  /// Hands the sheet a piece of the drag; returns what the body keeps.
  final double Function(double offset) pull;

  /// Hands the sheet the release, downward positive.
  final void Function(double velocity) release;

  @override
  _SheetBody applyTo(ScrollPhysics? ancestor) => _SheetBody(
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
