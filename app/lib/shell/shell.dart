/// The shell: four peers, a bar, and a stack of sheets.
///
/// **There is no `Navigator`.** Destinations are a cross-fade between four
/// equals, and sheets are a stack this widget owns. Two consequences have to be
/// handled by hand, and the second is how the previous build shipped broken:
///
/// - Nothing gets a route transition for free. Every one is written.
/// - **System back must close the top sheet, not the app.** That is Android-only,
///   which means the same code is correct on iOS and hostile on Android unless
///   `PopScope` is wired here and `enableOnBackInvokedCallback` is set in the
///   manifest.
library;

import 'package:flutter/widgets.dart';

import '../design/glyph.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../design/zone.dart';
import 'navbar.dart';

/// What a screen may ask the shell to do.
///
/// A screen never navigates itself and never patches its own state; it asks,
/// and the shell decides. That is what keeps "which destination is showing" in
/// one place rather than in four.
class ShellScope extends InheritedWidget {
  const ShellScope({
    super.key,
    required this.go,
    required this.pushSheet,
    required this.dismissTop,
    required super.child,
  });

  /// Cross-fade to another peer.
  final void Function(Dest) go;

  /// Put a sheet on top.
  final void Function(WidgetBuilder) pushSheet;

  /// Close the top sheet. Returns false when there was nothing to close.
  final bool Function() dismissTop;

  /// The shell in scope.
  static ShellScope of(BuildContext context) {
    final ShellScope? scope = context
        .dependOnInheritedWidgetOfExactType<ShellScope>();
    assert(scope != null, 'No ShellScope in scope. Shell installs one.');
    return scope!;
  }

  @override
  bool updateShouldNotify(ShellScope old) => false;
}

/// The four peers and the layer above them.
class Shell extends StatefulWidget {
  const Shell({super.key, required this.destinations, required this.build});

  /// Which peers exist yet. Nothing is ever drawn locked, so a destination that
  /// has not arrived is simply absent from this list.
  final List<Dest> destinations;

  /// Builds one peer's screen.
  final Widget Function(BuildContext, Dest) build;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late Dest _current = widget.destinations.first;

  /// Peers that have been opened at least once.
  ///
  /// A destination is built lazily and then kept, so its scroll position and its
  /// animation state survive a switch away and back. `AnimatedSwitcher` would
  /// have thrown both away every time.
  late final Set<Dest> _visited = {_current};

  final List<WidgetBuilder> _sheets = [];

  void _go(Dest d) {
    if (d == _current) return;
    setState(() {
      _current = d;
      _visited.add(d);
    });
  }

  void _push(WidgetBuilder builder) => setState(() => _sheets.add(builder));

  bool _dismissTop() {
    if (_sheets.isEmpty) return false;
    setState(_sheets.removeLast);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Zone zone = Zone.of(context);
    final List<Dest> dests = widget.destinations;

    // Whether a bar is drawn at all. One destination is not navigation — it is
    // a decision — so day one gets no bar and the screen under it gets the whole
    // window.
    final bool barred = !zone.railed && dests.length > 1;

    final Widget peers = Stack(
      fit: StackFit.expand,
      children: [
        for (final Dest d in dests)
          if (_visited.contains(d))
            // **`AnimatedOpacity` OUTSIDE `TickerMode`, and the order is the
            // whole bug.** `TickerMode(enabled: false)` mutes every ticker in
            // its subtree - including the one `AnimatedOpacity` needs to run.
            // With the wrapping the other way round, a peer stopped being
            // current and was muted in the same frame its opacity target
            // became 0, so the fade could never run and it **froze at fully
            // visible**. Every destination you had ever opened stayed painted
            // on top of the others; the app read as one garbled screen after
            // two taps. Nothing failed - the goldens shoot screens standalone,
            // never through the shell.
            //
            // Inside, `TickerMode` still does its job: the sky stops painting
            // behind a screen nobody is looking at, which is the battery
            // complaint nobody can reproduce.
            AnimatedOpacity(
              // Destinations CROSS-FADE because they are peers. A slide
              // between siblings implies one is inside the other, and these
              // four are not nested.
              duration: D.destination,
              curve: ease,
              opacity: d == _current ? 1 : 0,
              child: TickerMode(
                enabled: d == _current,
                child: IgnorePointer(
                  ignoring: d != _current,
                  // **A `Builder`, so the screen is built BELOW the
                  // `ShellScope` this method returns.** `context` here is this
                  // `State`'s own, which sits *above* the scope — a destination
                  // built with it cannot see the shell, and every
                  // `ShellScope.of` in a callback throws the moment a finger
                  // lands on it. Nothing catches that at build time: the
                  // screens draw perfectly and only the taps are dead. The
                  // sheets below have always had this `Builder`; the peers did
                  // not.
                  child: Builder(
                    builder: (BuildContext c) => widget.build(c, d),
                  ),
                ),
              ),
            ),
      ],
    );

    // The shell owns the bar, so the shell owns the room it takes. Every screen
    // then reads exactly one number — `MediaQuery.paddingOf(context).bottom` —
    // and is correct with a bar, with a rail, and with neither. The alternative,
    // a `navRoom` constant each screen adds for itself, is four places to get it
    // wrong and the reason the last row of a list ended up under the bar.
    final MediaQueryData mq = MediaQuery.of(context);
    final Widget inset = MediaQuery(
      data: mq.copyWith(
        padding: mq.padding.copyWith(
          bottom: mq.padding.bottom + (barred ? navBarHeight(context) : 0),
        ),
      ),
      child: peers,
    );

    return ShellScope(
      go: _go,
      pushSheet: _push,
      dismissTop: _dismissTop,
      child: PopScope(
        // Back closes the top sheet. It closes the app only when there is no
        // sheet, which is the behaviour an Android reader expects and the one
        // that has to be written by hand in an app with no Navigator.
        canPop: _sheets.isEmpty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _dismissTop();
        },
        child: ColoredBox(
          color: p.ground,
          child: Stack(
            children: [
              Positioned.fill(
                child: zone.railed
                    ? Row(
                        children: [
                          _Rail(
                            current: _current,
                            onChanged: _go,
                            destinations: dests,
                          ),
                          Expanded(child: inset),
                        ],
                      )
                    : inset,
              ),
              // The bar floats OVER the content and outside every scroll view.
              // A BackdropFilter inside a list re-renders on every frame of
              // every scroll.
              if (barred)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: GlassNav(
                    current: _current,
                    onChanged: _go,
                    destinations: dests,
                  ),
                ),
              for (final WidgetBuilder sheet in _sheets)
                Positioned.fill(child: Builder(builder: sheet)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The bar, moved to the leading edge above 840pt.
///
/// **Width alone decides this** — a fold stays on the bar even though it is two
/// panes wide, because the reach of a hand is not a function of pixels.
class _Rail extends StatelessWidget {
  const _Rail({
    required this.current,
    required this.onChanged,
    required this.destinations,
  });

  final Dest current;
  final ValueChanged<Dest> onChanged;
  final List<Dest> destinations;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Container(
      width: 88,
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + M.margin,
        bottom: MediaQuery.paddingOf(context).bottom + M.margin,
      ),
      decoration: BoxDecoration(
        color: p.ground,
        border: Border(
          right: BorderSide(color: p.rule, width: M.hair),
        ),
      ),
      child: Column(
        children: [
          for (final Dest d in destinations)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
              child: _RailTab(
                dest: d,
                selected: d == current,
                onTap: () => onChanged(d),
              ),
            ),
        ],
      ),
    );
  }
}

/// A rail tab. **Deliberately not glass.**
///
/// The rail sits on a solid ground with nothing moving behind it, and a blur
/// with nothing behind it is a grey box with a GPU bill. The bar is glass
/// because content scrolls under it; the rail is not, because nothing does.
/// Same design, different layer — which is the whole point of asking what a
/// blur is *for* rather than which surfaces get one.
class _RailTab extends StatelessWidget {
  const _RailTab({
    required this.dest,
    required this.selected,
    required this.onTap,
  });

  final Dest dest;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final double k = drawScale(context);
    final Color tint = selected ? p.ink : p.inkSoft;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: travel(context, D.destination),
        curve: ease,
        decoration: BoxDecoration(
          color: selected ? p.surface : const Color(0x00000000),
          borderRadius: BorderRadius.circular(R.navPill),
        ),
        constraints: BoxConstraints(minHeight: M.touch * k),
        padding: EdgeInsets.symmetric(vertical: 8 * k),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Glyph(dest.glyph, size: 22 * k, color: tint),
            SizedBox(height: 3 * k),
            Text(
              dest.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: weighted(
                Typo.label,
                selected ? 600 : 500,
              ).copyWith(color: tint),
            ),
          ],
        ),
      ),
    );
  }
}
