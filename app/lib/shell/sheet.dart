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
/// - **The drag lives on the handle, never the body.** The body scrolls; a
///   sheet that dismisses when you try to scroll its contents is a sheet that
///   fights you. The handle is the one grip that moves the whole panel.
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

import 'package:flutter/widgets.dart';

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

class _SheetState extends State<Sheet> with SingleTickerProviderStateMixin {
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
    _c.dispose();
    super.dispose();
  }

  double get _extent => _panelKey.currentContext?.size?.height ?? 1;

  void _drag(DragUpdateDetails d) {
    _c.value -= d.primaryDelta! / _extent;
  }

  /// On release, a finger's velocity decides between settling home and leaving,
  /// and either way the spring inherits the speed the finger had.
  void _release(DragEndDetails d) {
    final double v = d.primaryVelocity ?? 0; // px/s, downward positive
    final bool flung = v > 700;
    if (flung || _c.value < 0.6) {
      _close(velocity: v);
    } else {
      // Settle back up. Screen-up is negative dy, and value grows upward, so
      // the spring's velocity is the finger's, negated.
      handOff(
        _c,
        target: 1,
        pixelsPerSecond: -v,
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

    // **A route scope, declared by hand.** A modal route gives this for free;
    // this sheet is a widget in the shell's stack and is given nothing. The
    // scope is what tells a screen reader that a new surface arrived, rather
    // than that a few controls appeared out of nowhere.
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: _c,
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
                bottom: 0,
                child: FractionalTranslation(
                  translation: Offset(0, 1 - _c.value),
                  child: panel,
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
                    maxHeight: maxH,
                    minHeight: widget.tall ?? false ? maxH : 0,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(R.sheet),
                      ),
                      border: p.isDark
                          ? Border(
                              top: BorderSide(color: p.rule, width: M.hair),
                            )
                          : null,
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
                    child: Squircle(
                      radius: R.sheet,
                      topOnly: true,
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
                              physics: const BouncingScrollPhysics(),
                              padding: EdgeInsets.only(
                                left: M.margin,
                                right: M.margin,
                                top: 4,
                                bottom: bottomRoom(context),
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
