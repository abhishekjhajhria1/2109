/// The shell: four peers, a bar, and a stack of sheets.
///
/// **There is no `Navigator`.** Destinations are a cross-fade between four
/// equals, and sheets are a stack this widget owns. Two consequences have to be
/// handled by hand, and the second is how the previous build shipped broken:
///
/// - Nothing gets a route transition for free. Every one is written.
/// - **System back must close the top sheet, not the app.** That is Android-only,
///   which means the same code is correct on iOS and hostile on Android. It is
///   answered by this widget as a [WidgetsBindingObserver]. **A `PopScope` here
///   did nothing** — it hangs off a route, and with no Navigator there is none —
///   so back from the middle of a review quit the app on a real phone while
///   every test passed. `shell_test.dart` now presses back the way the platform
///   does.
library;

import 'package:flutter/services.dart';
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
    required this.claimBack,
    required this.releaseBack,
    required super.child,
  });

  /// Cross-fade to another peer.
  final void Function(Dest) go;

  /// Put a sheet on top.
  final void Function(WidgetBuilder) pushSheet;

  /// Close the top sheet. Returns false when there was nothing to close.
  final bool Function() dismissTop;

  /// Hear system back before the shell does, for as long as the caller's sheet
  /// is the top one. A mode with its own way out claims it — Review's ✕ records
  /// where a run was put down, and back has to be that same act, not a quieter
  /// second exit. The handler returns true when it dealt with back.
  final void Function(bool Function() handler) claimBack;

  /// Stop hearing back. Called from `dispose`.
  final void Function(bool Function() handler) releaseBack;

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
  const Shell({
    super.key,
    required this.destinations,
    required this.build,
    this.onGo,
  });

  /// Which peers exist yet. Nothing is ever drawn locked, so a destination that
  /// has not arrived is simply absent from this list.
  final List<Dest> destinations;

  /// A peer was switched to — once per switch, never on a rebuild. The app
  /// records the visit here when the reader allowed observing (ADR-0057).
  final ValueChanged<Dest>? onGo;

  /// Builds one peer's screen.
  final Widget Function(BuildContext, Dest) build;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  late Dest _current = widget.destinations.first;

  /// Peers that have been opened at least once.
  ///
  /// A destination is built lazily and then kept, so its scroll position and its
  /// animation state survive a switch away and back. `AnimatedSwitcher` would
  /// have thrown both away every time.
  late final Set<Dest> _visited = {_current};

  final List<WidgetBuilder> _sheets = [];

  /// How far Today has scrolled: its top is a painting (ADR-0095), and the
  /// status bar's ground stays away until the painting has left it. A
  /// notifier rather than state, so a scroll repaints the ground and not the
  /// shell.
  final ValueNotifier<double> _todayScrolled = ValueNotifier<double>(0);

  void _go(Dest d) {
    if (d == _current) return;
    setState(() {
      _current = d;
      _visited.add(d);
    });
    widget.onGo?.call(d);
  }

  void _push(WidgetBuilder builder) => setState(() => _sheets.add(builder));

  bool _dismissTop() {
    if (_sheets.isEmpty) return false;
    setState(_sheets.removeLast);
    return true;
  }

  /// Claims on back, each with the depth of the sheet that made it.
  ///
  /// **The depth is the point.** A sheet opened over a review must close before
  /// the review hears anything, so a claim only answers while its own sheet is
  /// the top one.
  final List<(int, bool Function())> _claims = [];

  void _claim(bool Function() handler) {
    _claims
      ..removeWhere((c) => c.$2 == handler)
      ..add((_sheets.length, handler));
  }

  void _release(bool Function() handler) =>
      _claims.removeWhere((c) => c.$2 == handler);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _todayScrolled.dispose();
    super.dispose();
  }

  /// System back, in the order a reader expects it: the mode on top, else the
  /// top sheet, else home to the first peer — and only from there, the app.
  @override
  Future<bool> didPopRoute() async {
    for (final (int depth, bool Function() handler) in _claims.reversed) {
      if (depth == _sheets.length && handler()) return true;
    }
    if (_dismissTop()) return true;
    if (_current != widget.destinations.first) {
      _go(widget.destinations.first);
      return true;
    }
    return false;
  }

  /// Whether back is ours to answer, as last told to the platform.
  bool? _toldPlatform;

  /// **Tell Android whether back is ours.** With predictive back, the platform
  /// only offers back to Flutter when told the framework wants it; a Navigator
  /// says so on every push, and there is no Navigator. Telling it *false* at
  /// home is as important as *true* elsewhere: it lets the system run its own
  /// leave-the-app gesture instead of a Flutter one that goes nowhere.
  void _tellPlatform() {
    final bool ours =
        _sheets.isNotEmpty || _current != widget.destinations.first;
    if (ours == _toldPlatform) return;
    _toldPlatform = ours;
    SystemNavigator.setFrameworkHandlesBack(ours);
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
                  child: d == Dest.today
                      ? NotificationListener<ScrollNotification>(
                          onNotification: (ScrollNotification n) {
                            if (n.depth == 0 &&
                                n.metrics.axis == Axis.vertical) {
                              _todayScrolled.value = n.metrics.pixels;
                            }
                            return false;
                          },
                          child: Builder(
                            builder: (BuildContext c) => widget.build(c, d),
                          ),
                        )
                      : Builder(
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

    // A platform message, not a rebuild, and sent only when the answer changes.
    _tellPlatform();

    return ShellScope(
      go: _go,
      pushSheet: _push,
      dismissTop: _dismissTop,
      claimBack: _claim,
      releaseBack: _release,
      // **The theme's own status bar, stated for the whole screen.** Today's
      // painting states light icons over its dark sky (ADR-0095) - and Android
      // keeps the last style it was told, so without a region here the icons
      // stayed white over the light page of every other destination (found on
      // the emulator, 26 Sep 2026). The painting's region is deeper and wins
      // only while it is under the clock (I-67).
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: const Color(0x00000000),
          statusBarIconBrightness: p.isDark
              ? Brightness.light
              : Brightness.dark,
          statusBarBrightness: p.isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: const Color(0x00000000),
          systemNavigationBarIconBrightness: p.isDark
              ? Brightness.light
              : Brightness.dark,
        ),
        child: ColoredBox(
          color: p.ground,
          child: Stack(
            children: [
              // **Everything under the sheets, and it leaves the semantics and
              // focus trees while one is up.** A sheet here is not a route - the
              // shell has no Navigator - so nothing hands it the boundary a modal
              // route is given for free. Without this a swipe on TalkBack walks
              // straight out of the sheet and into the destination behind it,
              // which the reader cannot see and the scrim will not let them tap,
              // and every control back there is still in the focus order.
              Positioned.fill(
                child: ExcludeFocus(
                  excluding: _sheets.isNotEmpty,
                  child: ExcludeSemantics(
                    excluding: _sheets.isNotEmpty,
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
                        // **The status bar gets ground to stand on.** Every destination
                        // scrolls under it, and with nothing there the clock and the
                        // battery sat on whatever row was passing — icons and words
                        // became one illegible line (found on the emulator, 12 Sep 2026;
                        // the camera shoots screens unscrolled and never saw it). A fade
                        // in the ground's own colour, not a bar: a scroll-edge effect
                        // rather than a header that is not there.
                        //
                        // **Solid for the bar's own height, then a short fade.** The first
                        // version faded from the top edge, and on the device a scrolled
                        // control still showed through behind the clock at 90%: a
                        // translucent ground under system icons is still two things
                        // drawn in one place.
                        //
                        // **Except over Today's painting** (ADR-0095): the hero is
                        // a sky painted up behind the status bar, whose top is dark
                        // at every hour and whose icons are light over it. The
                        // ground comes back as the painting scrolls away, so the
                        // clock never stands on a passing row.
                        if (mq.padding.top > 0)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: mq.padding.top + 20,
                            child: IgnorePointer(
                              child: ValueListenableBuilder<double>(
                                valueListenable: _todayScrolled,
                                builder:
                                    (
                                      BuildContext _,
                                      double scrolled,
                                      Widget? ground,
                                    ) {
                                      if (_current != Dest.today) {
                                        return ground!;
                                      }
                                      // The painting's foot reaches the bar's ground
                                      // at its own height less the fade.
                                      final double gone =
                                          SkyTuning.todayHero.height - 20;
                                      final double shown =
                                          ((scrolled - (gone - 28)) / 28).clamp(
                                            0.0,
                                            1.0,
                                          );
                                      return shown == 0
                                          ? const SizedBox.shrink()
                                          : Opacity(
                                              opacity: shown,
                                              child: ground,
                                            );
                                    },
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      stops: <double>[
                                        0,
                                        mq.padding.top / (mq.padding.top + 20),
                                        1,
                                      ],
                                      colors: <Color>[
                                        p.ground,
                                        p.ground,
                                        p.ground.withValues(alpha: 0),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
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
                      ],
                    ),
                  ),
                ),
              ),
              // Only the top sheet is reachable. The ones under it are drawn and
              // nothing more - a sheet opened over a sheet leaves the first one
              // visible at the edges, and a reader who cannot see that edge has
              // no way to tell the two apart.
              for (int i = 0; i < _sheets.length; i++)
                Positioned.fill(
                  child: ExcludeFocus(
                    excluding: i != _sheets.length - 1,
                    child: ExcludeSemantics(
                      excluding: i != _sheets.length - 1,
                      child: Builder(builder: _sheets[i]),
                    ),
                  ),
                ),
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
