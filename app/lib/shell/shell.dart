/// The shell: three peers, a bar with the + Ask key, and a stack of sheets.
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

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureType;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../design/glyph.dart';
import '../design/kit.dart';
import '../design/light.dart';
import '../design/metrics.dart';
import '../design/motion.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../design/zone.dart';
import 'bar.dart';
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
    this.say,
    this.lift,
    this.foot,
    this.holdSheet,
    this.removeSheet,
    this.ask,
    this.window,
    required super.child,
  });

  /// A context under this scope that outlives every sheet: the whole
  /// window. A sheet opened from it rises, as nothing on screen was tapped
  /// (ADR-0198) - for a hand-off whose tapped row has gone, which two panes
  /// wide is every row of the pane the next sheet replaced (ADR-0101). Null
  /// in a test that builds a scope by hand.
  final BuildContext? Function()? window;

  /// Opens Ask grown out of the + Ask key (ADR-0191), wherever the asking
  /// came from - a row's *Ask about this*, a box on a screen. Null where
  /// there is no key: day one, a test that builds a scope by hand.
  final VoidCallback? ask;

  /// A sheet or room hands the shell its own way out (R0, 5 Dec 2026), so
  /// system back, [dismissTop] and a predictive back swipe close it **with
  /// its animation** - before this, every one of them was a cut. `sheet` is
  /// the caller's own context, which is how the shell knows which sheet it
  /// is. Null in a test that builds a scope by hand.
  final void Function(BuildContext sheet, SheetHandle handle)? holdSheet;

  /// A sheet that has finished animating out removes **itself**, by
  /// identity: a tap that closes one sheet and opens the next has already
  /// put the next on top, and removing "the top one" would remove that.
  /// Null in a test that builds a scope by hand; use [dismissTop] then.
  final void Function(BuildContext sheet)? removeSheet;

  /// How tall whatever floats at the current destination's foot stands - the
  /// capsule and the capture key - so what [say] says rises above it rather
  /// than being drawn into it (found on the emulator, 4 Oct 2026: *Done ·
  /// Undo* inside *Begin review*). Written by [ShellFoot].
  final Foot? foot;

  /// The shell in scope, or null - for a widget that also lives outside one.
  static ShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>();

  /// Says one short thing at the foot of the window, and offers one way back
  /// from it - *Done · Undo* (`mobile-ux`: undo beats confirm). Null in a test
  /// that builds a scope by hand, where nothing is said.
  final void Function(String said, {String? action, VoidCallback? onAction})?
  say;

  /// How far the first sheet has risen, for the page behind to recede by.
  /// Null outside the shell, where there is no page behind.
  final Lift? lift;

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

/// How far the sheets have risen, for the page behind them to recede by.
///
/// **The first sheet's rise, not the top one's.** Dragging the top sheet of
/// two moves that sheet only; the page behind the first stays where it went.
/// Kept as a list rather than a single owner, because a sheet replaced by the
/// next in one frame (`capture` swaps itself for the recorder) attaches the new
/// one before the old one is disposed - and a page that sprang back while the
/// new sheet rose would be the hand-off made visible.
class Lift extends ChangeNotifier implements ValueListenable<double> {
  final List<Animation<double>> _rising = <Animation<double>>[];

  bool _gone = false;

  /// A sheet's own position, 0 below the window and 1 at rest.
  ///
  /// **Says nothing now**: a sheet attaches from its own build, where telling
  /// the page to rebuild would be a rebuild requested mid-build. The sheet
  /// starts below the window, so its first frame of rising is the first news.
  void attach(Animation<double> rise) {
    if (_rising.contains(rise)) return;
    _rising.add(rise);
    rise.addListener(notifyListeners);
  }

  /// A sheet leaving. Said after the frame, because a sheet detaches as it is
  /// disposed, when the tree is locked against rebuilds.
  void detach(Animation<double> rise) {
    if (!_rising.remove(rise)) return;
    rise.removeListener(notifyListeners);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_gone) notifyListeners();
    });
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }

  @override
  double get value =>
      _rising.isEmpty ? 0 : _rising.first.value.clamp(0.0, 1.0).toDouble();
}

/// How tall the current destination's foot stands. A value that knows when
/// it has gone, because a foot reports after the frame and the shell can be
/// disposed in between.
class Foot extends ValueNotifier<double> {
  Foot() : super(0);

  bool _gone = false;

  /// Whether the shell that held this has been disposed.
  bool get gone => _gone;

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// One thing said at the foot of the window.
class _Said {
  _Said(this.said, this.action, this.onAction);

  final String said;
  final String? action;
  final VoidCallback? onAction;
  final Key key = UniqueKey();
}

/// Where a sheet is drawn when the window is two panes wide (ADR-0101).
///
/// The shell puts one above every sheet it holds. A [Sheet] that finds a
/// [region] draws itself there - a pane beside the content, with no scrim, so
/// the list it was opened from stays in reach - and calls [claim] so the shell
/// knows this sheet is a pane rather than a room. Anything else pushed through
/// `pushSheet` (a review, Curious) ignores this and still covers the window:
/// **a mode is not a detail**, and only a detail belongs beside the list.
class PaneHost extends InheritedWidget {
  const PaneHost({
    super.key,
    required this.region,
    required this.claim,
    required super.child,
  });

  /// The pane, in the shell's coordinates, or null when the window is one pane.
  final Rect? region;

  /// Called once by a sheet that draws itself in [region].
  final VoidCallback claim;

  /// The host above this context, if any. Null in a test that mounts a screen
  /// with no shell, which then presents every sheet as a sheet.
  static PaneHost? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaneHost>();

  @override
  bool updateShouldNotify(PaneHost old) => old.region != region;
}

/// One thing the shell is holding above the peers.
/// What a sheet or room gives the shell so that every way out of it moves.
class SheetHandle {
  const SheetHandle({
    required this.close,
    required this.follow,
    required this.settle,
    this.dims = false,
  });

  /// Whether it darkens what is under it with a scrim. A sheet does, a room
  /// (opaque, the whole window) does not. A sheet opened over one that dims
  /// darkens nothing more (ADR-0198): the page darkens once, however deep.
  final bool dims;

  /// Animate out, then remove itself through [ShellScope.removeSheet].
  final VoidCallback close;

  /// A predictive back swipe's progress, 0 to 1 (Android 14 and up): the
  /// sheet gives way under the finger, and the page behind starts to return.
  /// Letting go past the system's threshold calls [close]; short of it,
  /// [settle].
  final void Function(double progress) follow;

  /// The swipe was let go short: back to rest.
  final VoidCallback settle;
}

/// Whether a sheet under this one already darkens the page (ADR-0198). A
/// sheet that finds one draws its scrim clear - still a *Dismiss* button
/// (I-48), only no second shade - so the page darkens once, however deep
/// the stack: Money, then a spend over it, reads as one step down, not two.
class UnderSheet extends InheritedWidget {
  const UnderSheet({super.key, required this.dimmed, required super.child});

  /// True when a sheet below has already laid its shade.
  final bool dimmed;

  /// False outside the shell, where a sheet is always the first.
  static bool dimmedOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<UnderSheet>()?.dimmed ?? false;

  @override
  bool updateShouldNotify(UnderSheet old) => old.dimmed != dimmed;
}

/// Which held sheet a subtree belongs to, so [ShellScope.holdSheet] and
/// [ShellScope.removeSheet] can name it from a context.
class _HeldScope extends InheritedWidget {
  const _HeldScope({required this.held, required super.child});

  final _Held held;

  static _Held? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_HeldScope>()?.held;

  @override
  bool updateShouldNotify(_HeldScope old) => held != old.held;
}

class _Held {
  _Held(this.build);

  final WidgetBuilder build;

  /// Keyed, because a new pane replaces the one under it (ADR-0101) and the
  /// sheets above must keep their own state when one below them goes.
  final Key key = UniqueKey();

  /// Whether it drew itself as the pane. A sheet does; a mode never does.
  bool paned = false;

  /// Its own way out, when it gave one. A mode that gave none is removed at
  /// once, as every sheet was before.
  SheetHandle? handle;

  /// Whether it is on its way out. It stays drawn until it removes itself,
  /// and the next back goes to the sheet under it.
  bool closing = false;
}

/// The four peers and the layer above them.
class Shell extends StatefulWidget {
  const Shell({
    super.key,
    required this.destinations,
    required this.build,
    this.onGo,
    this.onAsk,
    this.paper = const <Dest>{},
  });

  /// The peers drawn in the new look (ADR-0191), which stand on its paper
  /// band under the clock (I-86). **By what is drawn, not by name**: day one
  /// runs under [Dest.today] too, in the old look, and a paper band over it
  /// was a warm stripe across the first screen a reader sees.
  final Set<Dest> paper;

  /// Opens Ask from the bar's + Ask key (ADR-0191), given the key's own
  /// context to grow from - or, with [rise], a context under the shell when
  /// the key is not drawn, to rise from the window's foot (ADR-0198). Null
  /// draws no key, as on day one.
  final void Function(BuildContext origin, {bool rise})? onAsk;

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
  /// The app opens on Today whatever the bar's order (ADR-0159: Ask comes
  /// first on the bar, Today is where the day starts).
  late Dest _current = widget.destinations.contains(Dest.today)
      ? Dest.today
      : widget.destinations.first;

  /// Peers that have been opened at least once.
  ///
  /// A destination is built lazily and then kept, so its scroll position and its
  /// animation state survive a switch away and back. `AnimatedSwitcher` would
  /// have thrown both away every time.
  late final Set<Dest> _visited = {_current};

  /// The + Ask key, on the bar or the rail, whichever is drawn.
  final GlobalKey _askKey = GlobalKey();

  /// A context under [ShellScope], for Ask when the key is not drawn: this
  /// State's own context is above the scope it builds, and a sheet opened
  /// from it found no shell at all (known-traps: *Every destination drew
  /// perfectly and none of its taps worked*).
  final GlobalKey _below = GlobalKey();

  /// Ask, grown out of the key when it is on screen; rising from the
  /// window's foot otherwise (ADR-0198), as nothing on screen was tapped.
  void _ask() {
    final BuildContext? key = _askKey.currentContext;
    final BuildContext? below = _below.currentContext;
    if (key != null) {
      widget.onAsk?.call(key);
    } else if (below != null) {
      widget.onAsk?.call(below, rise: true);
    }
  }

  final List<_Held> _sheets = [];

  /// The first sheet's rise, which the page recedes by. See [Lift].
  final Lift _lift = Lift();

  /// The current destination's foot, as [ShellFoot] reports it.
  final Foot _foot = Foot();

  /// What is being said at the foot, if anything. One at a time: a new one
  /// replaces the last rather than queueing behind it.
  _Said? _said;

  void _say(String said, {String? action, VoidCallback? onAction}) {
    setState(() => _said = _Said(said, action, onAction));
  }

  /// Each peer as it was last built while it was showing (R0, 5 Dec 2026).
  ///
  /// **A hidden peer is handed the same widget again, so it does not
  /// rebuild.** Every write re-reads the core and rebuilds this shell with a
  /// new `build`; before this, all four peers rebuilt each time while one was
  /// on screen - three whole screens laid out for nothing on every tick of a
  /// task. A peer is rebuilt with the latest answer the frame it is shown.
  final Map<Dest, Widget> _shown = <Dest, Widget>{};

  void _go(Dest d) {
    if (d == _current) return;
    setState(() {
      _current = d;
      _visited.add(d);
    });
    widget.onGo?.call(d);
  }

  void _push(WidgetBuilder builder) =>
      setState(() => _sheets.add(_Held(builder)));

  /// A sheet drew itself as the pane.
  ///
  /// **Selection lives in the list; the pane never navigates** (the design
  /// book, and ADR-0100 section 6 before it). So a new pane replaces whatever
  /// pane was directly under it rather than stacking on it: tapping a second
  /// row shows that row, and back goes to the list, not to the first row.
  /// After the frame, because a sheet claims from its own build.
  void _claimPane(_Held held) {
    if (held.paned) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final int at = _sheets.indexOf(held);
      if (at < 0 || held.paned) return;
      setState(() {
        held.paned = true;
        int below = at - 1;
        while (below >= 0 && _sheets[below].paned) {
          _sheets.removeAt(below);
          below--;
        }
      });
    });
  }

  /// Closes the topmost sheet not already leaving - with its own animation
  /// when it gave the shell a way out, at once when it did not.
  bool _dismissTop() {
    final int at = _sheets.lastIndexWhere((_Held h) => !h.closing);
    // Everything up is already leaving: back is still ours, not the app's.
    if (at < 0) return _sheets.isNotEmpty;
    final _Held held = _sheets[at];
    final SheetHandle? handle = held.handle;
    if (handle != null) {
      held.closing = true;
      handle.close();
      return true;
    }
    setState(() => _sheets.removeAt(at));
    return true;
  }

  void _holdSheet(BuildContext sheet, SheetHandle handle) {
    final _Held? held = _HeldScope.of(sheet);
    if (held == null) return;
    held.handle = handle;
    // A sheet already above this one was told nothing under it dims; tell
    // it again now that this one has said it does.
    if (handle.dims && _sheets.isNotEmpty && _sheets.last != held) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  /// Whether a sheet under the one at [i] has laid its shade (ADR-0198),
  /// walking down from it to the first thing that is drawn over the page:
  ///
  /// - **a pane lays none** while the window is two panes wide ([panes]) -
  ///   it sits beside the list. `paned` stays set when a fold closes, and
  ///   the same sheet then draws a scrim like any other, so the flag alone
  ///   would let the sheet above it lay a second;
  /// - **a sheet already leaving lays none**: its shade is fading, so the
  ///   one opened as it goes lays its own. Counted, the page brightened as
  ///   the old shade went and the new one snapped in a frame after;
  /// - **a room or a mode stops the walk**: it covers the window, shade and
  ///   all, so a sheet opened over Settings still darkens Settings.
  bool _dimmedUnder(int i, {required bool panes}) {
    for (int j = i - 1; j >= 0; j--) {
      final _Held h = _sheets[j];
      if (h.closing || (panes && h.paned)) continue;
      return h.handle?.dims ?? false;
    }
    return false;
  }

  void _removeSheet(BuildContext sheet) {
    final _Held? held = _HeldScope.of(sheet);
    if (held == null || !mounted || !_sheets.contains(held)) return;
    if (_following == held) _following = null;
    setState(() => _sheets.remove(held));
  }

  /// The sheet a predictive back swipe is moving, while one is under way.
  _Held? _following;

  /// **A predictive back swipe moves the top sheet** (Android 14 and up).
  /// Followed only when back would close that sheet: a mode inside it that
  /// claimed back (Review's put-down) hears the committed back instead,
  /// through [didPopRoute], and nothing moves under the finger that would
  /// not then leave.
  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    final int depth = _sheets.length;
    if (depth == 0) return false;
    if (_claims.any(((int, bool Function()) c) => c.$1 == depth)) {
      return false;
    }
    final _Held top = _sheets.last;
    if (top.closing || top.handle == null) return false;
    _following = top;
    top.handle!.follow(0);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      _following?.handle?.follow(backEvent.progress);

  @override
  void handleCommitBackGesture() {
    final _Held? held = _following;
    _following = null;
    if (held == null || held.closing) return;
    held.closing = true;
    held.handle?.close();
  }

  @override
  void handleCancelBackGesture() {
    final _Held? held = _following;
    _following = null;
    held?.handle?.settle();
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
    _lift.dispose();
    _foot.dispose();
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

  /// One peer.
  ///
  /// **A `Builder`, so the screen is built BELOW the `ShellScope` this state
  /// returns.** `context` here is this `State`'s own, which sits *above* the
  /// scope - a destination built with it cannot see the shell, and every
  /// `ShellScope.of` in a callback throws the moment a finger lands on it.
  /// Nothing catches that at build time: the screens draw perfectly and only
  /// the taps are dead. The sheets have always had this `Builder`; the peers
  /// did not.
  Widget _peer(Dest d) =>
      Builder(builder: (BuildContext c) => widget.build(c, d));

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Zone zone = Zone.of(context);
    final List<Dest> dests = widget.destinations;

    // Whether a bar is drawn at all. One destination is not navigation — it is
    // a decision — so day one gets no bar and the screen under it gets the whole
    // window.
    final bool barred = !zone.railed && dests.length > 1;

    // **Two panes** (ADR-0101): at 840 and up, or from 600 when a fold's hinge
    // runs down the window - a single column there would run across the seam.
    // The pane takes 46% of what the rail leaves, never more than 460; on a
    // fold it is exactly the far side of the seam, so nothing spans it.
    final MediaQueryData window = MediaQuery.of(context);
    final Rect? seam = _seamOf(window);
    final bool twoPanes = zone.panes(hinged: seam != null);
    final double railWidth = zone.railed ? _Rail.width : 0;
    final double width = window.size.width;
    final Rect? pane;
    final double mainWidth;
    if (!twoPanes) {
      pane = null;
      mainWidth = width - railWidth;
    } else if (seam != null) {
      pane = Rect.fromLTRB(seam.right, 0, width, window.size.height);
      mainWidth = seam.left - railWidth;
    } else {
      final double paneWidth = ((width - railWidth) * 0.46).clamp(0.0, 460.0);
      pane = Rect.fromLTRB(width - paneWidth, 0, width, window.size.height);
      mainWidth = width - railWidth - paneWidth;
    }
    final _Held? top = _sheets.isEmpty ? null : _sheets.last;
    // The peers leave the semantics and focus trees under a sheet, and stay in
    // them beside a pane: the list a pane was opened from is still the list.
    final bool covered = top != null && !(pane != null && top.paned);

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
                  child: d == _current
                      ? (_shown[d] = _peer(d))
                      : (_shown[d] ??= _peer(d)),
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
    final MediaQueryData mq = window;
    final bool onPaper = widget.paper.contains(_current);
    final Widget inset = MediaQuery(
      data: mq.copyWith(
        // **The main pane's own width**, beside a rail or a pane: a
        // `Measured` column centres in the room it has, not in a window whose
        // far edge it cannot see.
        size: railWidth > 0 || pane != null
            ? Size(mainWidth, mq.size.height)
            : mq.size,
        padding: mq.padding.copyWith(
          bottom: mq.padding.bottom + (barred ? paperBarHeight(context) : 0),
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
      holdSheet: _holdSheet,
      removeSheet: _removeSheet,
      ask: widget.onAsk == null ? null : _ask,
      window: () => _below.currentContext,
      say: _say,
      lift: _lift,
      foot: _foot,
      // **The theme's own status bar, stated for the whole screen.** Today's
      // painting states light icons over its dark sky (ADR-0095) - and Android
      // keeps the last style it was told, so without a region here the icons
      // stayed white over the light page of every other destination (found on
      // the emulator, 26 Sep 2026). The painting's region is deeper and wins
      // only while it is under the clock (I-67, superseded by I-86 now that
      // Today is drawn in the new look, ADR-0191).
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
        // The paper's ground behind everything (ADR-0205). It was black while
        // a page shrank under a sheet and needed something darker to stand
        // on; the page holds still now, and only dims.
        child: ColoredBox(
          key: _below,
          color: Paper.of(context).ground,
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
                child: _Receding(
                  lift: _lift,
                  moving: !covered,
                  child: ExcludeFocus(
                    excluding: covered,
                    child: ExcludeSemantics(
                      excluding: covered,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: zone.railed || pane != null
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (zone.railed)
                                        _Rail(
                                          current: _current,
                                          onChanged: _go,
                                          destinations: dests,
                                          onAsk: widget.onAsk,
                                          askKey: _askKey,
                                        ),
                                      SizedBox(width: mainWidth, child: inset),
                                      // The seam itself: nothing is drawn on it.
                                      if (seam != null && pane != null)
                                        SizedBox(width: pane.left - seam.left),
                                      if (pane != null)
                                        SizedBox(
                                          width: pane.width,
                                          child: const _PaneAtRest(),
                                        ),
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
                          // **On a screen in the new look, solid ground under
                          // the whole inset, then a 14pt fade** (ADR-0191,
                          // I-86): content never sits under the clock. Day
                          // one, Path and You keep their own band until they
                          // convert.
                          if (mq.padding.top > 0)
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: mq.padding.top + (onPaper ? 14 : 20),
                              child: IgnorePointer(
                                child: onPaper
                                    ? _PaperBand(inset: mq.padding.top)
                                    : DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            // One smooth fall, no flat
                                            // stretch (ADR-0164): a band of
                                            // ground held at 90% drew as a
                                            // hard stripe across the lit
                                            // backgrounds. The clock still
                                            // stands on ground where rows
                                            // pass under it.
                                            colors: <Color>[
                                              p.ground.withValues(alpha: 0.72),
                                              p.ground.withValues(alpha: 0),
                                            ],
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          // The bar floats OVER the content and outside every scroll view.
                          // A BackdropFilter inside a list re-renders on every frame of
                          // every scroll.
                          // Under the list on a fold, never across the seam.
                          if (barred)
                            Positioned(
                              left: 0,
                              right: pane == null ? 0 : width - mainWidth,
                              bottom: 0,
                              child: PaperBar(
                                current: _current,
                                onChanged: _go,
                                destinations: dests,
                                onAsk: widget.onAsk,
                                askKey: _askKey,
                              ),
                            ),
                        ],
                      ),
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
                  key: _sheets[i].key,
                  child: ExcludeFocus(
                    excluding: i != _sheets.length - 1,
                    child: ExcludeSemantics(
                      excluding: i != _sheets.length - 1,
                      child: _HeldScope(
                        held: _sheets[i],
                        child: UnderSheet(
                          dimmed: _dimmedUnder(i, panes: pane != null),
                          child: PaneHost(
                            region: pane,
                            claim: () => _claimPane(_sheets[i]),
                            child: Builder(builder: _sheets[i].build),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              // **What was just done, and the way back from it**, above every
              // sheet - the sheet that did it has usually just closed.
              if (_said != null)
                ValueListenableBuilder<double>(
                  valueListenable: _foot,
                  builder: (BuildContext context, double foot, Widget? toast) =>
                      Positioned(
                        left: 0,
                        right: pane == null ? 0 : width - mainWidth,
                        // A foot is measured from the window's bottom, bar and
                        // gesture inset included, with 28pt of fade above its
                        // capsule - so 12pt over the capsule is its height
                        // less 16. With no foot, 12pt over the bar.
                        //
                        // **Under a sheet, at the window's own foot**: the
                        // destination's foot and its bar are covered, and a
                        // word placed over them would sit on the sheet's rows.
                        bottom: covered
                            ? mq.padding.bottom + 12
                            : math.max(
                                mq.padding.bottom +
                                    (barred ? paperBarHeight(context) : 0) +
                                    12,
                                foot - 16,
                              ),
                        child: toast!,
                      ),
                  child: _Toast(
                    key: _said!.key,
                    said: _said!,
                    onGone: () {
                      if (mounted) setState(() => _said = null);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Something floating at a destination's foot, reporting how tall it stands
/// so the shell can say things above it (see [ShellScope.foot]).
///
/// **Only while its destination is the one showing.** Every destination
/// visited stays built, faded out; a hidden one runs with its tickers muted,
/// and that is the signal - a foot behind another screen says nothing, and
/// says zero as it goes behind one.
class ShellFoot extends StatefulWidget {
  const ShellFoot({super.key, required this.child});

  final Widget child;

  @override
  State<ShellFoot> createState() => _ShellFootState();
}

class _ShellFootState extends State<ShellFoot> {
  double _height = 0;
  bool _showing = false;
  Foot? _foot;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _foot = ShellScope.maybeOf(context)?.foot;
    _showing = TickerMode.valuesOf(context).enabled;
    _tell();
  }

  @override
  void dispose() {
    final Foot? foot = _foot;
    final double was = _height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (foot != null && !foot.gone && foot.value == was) foot.value = 0;
    });
    super.dispose();
  }

  void _measured(double height) {
    if (height == _height) return;
    _height = height;
    _tell();
  }

  /// After the frame: the notifier rebuilds the shell, and this is called
  /// from inside a layout or a build.
  void _tell() {
    final Foot? foot = _foot;
    if (foot == null) return;
    final bool showing = _showing;
    final double height = _height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || foot.gone) return;
      if (showing) {
        foot.value = height;
      } else if (foot.value == height) {
        foot.value = 0;
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      _Probe(onHeight: _measured, child: widget.child);
}

/// Hands its laid-out height to [onHeight] - the one thing a widget cannot
/// otherwise learn about itself without a frame's delay and a key.
class _Probe extends SingleChildRenderObjectWidget {
  const _Probe({required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderProbe(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderProbe renderObject) =>
      renderObject.onHeight = onHeight;
}

class _RenderProbe extends RenderProxyBox {
  _RenderProbe(this.onHeight);

  ValueChanged<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}

/// The page, receding while a sheet stands over it (the duration table:
/// *push a sheet - page behind to 0.92*).
///
/// Scaled about its centre and rounded as it goes, on the first sheet's own
/// position, so a sheet dragged halfway down brings the page halfway back -
/// one movement, not two that happen to coincide. **Travel, so Reduce Motion
/// drops it**: the scrim still says a sheet is up.
class _Receding extends StatelessWidget {
  const _Receding({
    required this.lift,
    required this.moving,
    required this.child,
  });

  final Lift lift;

  /// Whether the light under the page may drift: not while a room or a sheet
  /// covers it (ADR-0159), so only the light in front is moving.
  final bool moving;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool still = reduced(context);
    return ValueListenableBuilder<double>(
      valueListenable: lift,
      // The page's own ground travels with it, because the shell's is black:
      // since ADR-0159 the ground is the moving light, orbs under frost.
      child: MovingLight(moving: moving, child: child),
      builder: (BuildContext context, double t, Widget? page) {
        final double at = still ? 0 : t;
        // **The same two parents at every value, rest included.** Returning
        // the bare page at rest and a scaled one under a sheet swaps the
        // page's parent type, and Flutter takes that as a different subtree:
        // every destination was torn down and built again each time a sheet
        // rose, losing its scroll and its state. `shell_test` caught it.
        return Transform.scale(
          scale: 1 - (1 - D.behind) * at,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(R.sheet * at),
            clipBehavior: at > 0 ? Clip.antiAlias : Clip.none,
            child: page,
          ),
        );
      },
    );
  }
}

/// One thing said at the foot, with its one way back.
///
/// **Rises 10pt and holds 2.4 seconds** (the duration table's toast), then
/// leaves the way it came. Announced as a live region, because a confirmation
/// that only the eyes can find is one a screen-reader user never gets.
class _Toast extends StatefulWidget {
  const _Toast({super.key, required this.said, required this.onGone});

  final _Said said;
  final VoidCallback onGone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: D.toast,
  );

  bool _leaving = false;

  /// The hold, cancelled with the toast so nothing fires after it has gone.
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _hold = Timer(D.toast + D.toastHold, _leave);
  }

  void _leave() {
    if (!mounted || _leaving) return;
    _leaving = true;
    _c.reverse().whenComplete(() {
      if (mounted) widget.onGone();
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The paper look's ink pill (ADR-0205): ink, words in on-ink, Plex.
    final Paper p = Paper.of(context);
    final bool still = reduced(context);
    final String? action = widget.said.action;
    final VoidCallback? onAction = widget.said.onAction;
    final TextStyle said = PaperType.small.copyWith(color: p.onInk);

    final Widget body = Container(
      constraints: const BoxConstraints(minHeight: M.touch),
      padding: const EdgeInsets.only(left: 18, right: 6),
      decoration: BoxDecoration(
        color: p.ink,
        borderRadius: BorderRadius.circular(R.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: Padding(
              padding: EdgeInsets.only(right: action == null ? 12 : 4),
              child: Text(
                widget.said.said,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: said,
              ),
            ),
          ),
          if (action != null && onAction != null)
            Pressable(
              onTap: () {
                onAction();
                _leave();
              },
              builder: (BuildContext context, bool down, Duration follow) =>
                  Pressed(
                    down: down,
                    follow: follow,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: M.touch),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            action,
                            style: PaperType.label.copyWith(
                              color: p.onInk,
                              decoration: TextDecoration.underline,
                              decorationColor: p.onInk.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
            ),
        ],
      ),
    );

    return Semantics(
      liveRegion: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: M.margin),
          child: AnimatedBuilder(
            animation: _c,
            child: body,
            builder: (BuildContext context, Widget? child) {
              final double t = ease.transform(_c.value);
              return Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, still ? 0 : 10 * (1 - t)),
                  child: child,
                ),
              );
            },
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
    this.onAsk,
    this.askKey,
  });

  /// How much of the window the rail takes.
  static const double width = 88;

  final Dest current;
  final ValueChanged<Dest> onChanged;
  final List<Dest> destinations;

  /// The + Ask key, at the top of the rail where the bar has it at the end.
  final void Function(BuildContext key)? onAsk;

  /// The key's identity, so [ShellScope.ask] can grow Ask out of it.
  final Key? askKey;

  @override
  Widget build(BuildContext context) {
    // Paper's ground and hairline (ADR-0205), as the bar has them.
    final Paper p = Paper.of(context);
    return Container(
      width: width,
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + M.margin,
        bottom: MediaQuery.paddingOf(context).bottom + M.margin,
      ),
      decoration: BoxDecoration(
        color: p.ground,
        border: Border(right: BorderSide(color: p.hairline)),
      ),
      child: Column(
        children: [
          if (onAsk != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Builder(
                builder: (BuildContext key) =>
                    AskKey(key: askKey, tight: true, onTap: () => onAsk!(key)),
              ),
            ),
          for (final Dest d in destinations)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
              child: _RailTab(
                glyph: d.glyph,
                label: d.label,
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
    required this.glyph,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final GlyphSpec glyph;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double k = drawScale(context);
    final Color tint = selected ? p.ink : p.inkSoft;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: travel(context, D.destination),
        curve: ease,
        decoration: BoxDecoration(
          color: selected ? p.sunk : const Color(0x00000000),
          borderRadius: BorderRadius.circular(PaperRadius.press),
        ),
        constraints: BoxConstraints(minHeight: M.touch * k),
        padding: EdgeInsets.symmetric(vertical: 8 * k),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Glyph(glyph, size: 22 * k, color: tint),
            SizedBox(height: 3 * k),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PaperType.control.copyWith(
                color: tint,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                fontVariations: <FontVariation>[
                  FontVariation('wght', selected ? 600 : 500),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The seam of a fold, when one runs top to bottom through the window.
///
/// A hinge or a fold reported by the platform, **vertical** - tall and thin -
/// and splitting the window into two usable sides. A horizontal fold (a
/// clamshell half open) is a different posture, and the design book leaves it
/// deliberately vacant.
Rect? _seamOf(MediaQueryData window) {
  for (final DisplayFeature f in window.displayFeatures) {
    if (f.type != DisplayFeatureType.hinge &&
        f.type != DisplayFeatureType.fold) {
      continue;
    }
    final Rect b = f.bounds;
    final bool vertical = b.height >= window.size.height * 0.9;
    if (vertical && b.left > 0 && b.right < window.size.width) return b;
  }
  return null;
}

/// The pane with nothing opened in it.
///
/// **Quiet, and never a second screen.** What goes here is chosen in the list
/// beside it; until then the pane says so once and draws nothing else - no
/// suggestion, no default page, nothing that would make the pane a place with
/// its own navigation.
class _PaneAtRest extends StatelessWidget {
  const _PaneAtRest();

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.sheet,
        border: Border(left: BorderSide(color: p.hairline)),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(M.margin),
          child: Text(
            'What you open appears here.',
            textAlign: TextAlign.center,
            style: PaperType.small.copyWith(color: p.inkFaint),
          ),
        ),
      ),
    );
  }
}

/// The band behind the clock on a screen in the new look (I-86): the page's
/// own ground, solid for the whole inset, then gone over 14pt.
class _PaperBand extends StatelessWidget {
  const _PaperBand({required this.inset});

  final double inset;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final double all = inset + 14;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: <double>[0, inset / all, 1],
          colors: <Color>[p.ground, p.ground, p.ground.withValues(alpha: 0)],
        ),
      ),
    );
  }
}
