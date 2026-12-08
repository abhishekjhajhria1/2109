/// The shell, driven the way a thumb drives it.
///
/// **Everything else in this suite tests a screen standing on its own.** The
/// camera shoots each destination alone; `review_test.dart` mounts `Review`
/// directly. Nothing went *through* the shell, and both of the shell's bugs
/// lived exactly there:
///
/// - Every destination's taps were dead, because the peers were built with a
///   context above the `ShellScope`.
/// - Every destination you had ever opened stayed painted on top of the others,
///   because `TickerMode` muted the very ticker `AnimatedOpacity` needed to fade
///   it out.
///
/// Neither failed a test, neither failed a golden, and the second one turned the
/// app into a garbled stack of three screens after two taps. So this file does
/// the one thing the rest does not: it taps the bar and checks what happened.
library;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/main.dart' show barFor;
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart'
    show PredictiveBackEvent, SystemUiOverlayStyle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// A phone with a bar on it.
const Size phone = Size(412, 915);

void main() {
  setUpAll(loadShippedFonts);

  // The one gate this app had, and no longer has (ADR-0071). It is here rather
  // than in a widget test because it is a rule, not a rendering: the list is
  // what the bar is handed, and the shell's own behaviour is tested below.
  test('the bar hides nothing once there is somewhere to go', () {
    expect(
      barFor(chosen: false, arriving: false),
      <Dest>[Dest.today],
      reason: 'day one is one decision, and a bar of one draws no bar at all',
    );
    expect(
      barFor(chosen: true, arriving: true),
      <Dest>[Dest.today],
      reason: 'not while the arrival screen is still up',
    );
    expect(
      barFor(chosen: true, arriving: false),
      <Dest>[Dest.today, Dest.path, Dest.you],
      reason:
          'the Map arrives with the syllabus it draws, never by being '
          'earned: it used to wait for twenty lit concepts',
    );
  });

  testWidgets('only the current destination is visible after a switch', (
    WidgetTester tester,
  ) async {
    await _shell(tester);

    // Every peer starts unvisited except the first, so there is one to see.
    expect(_visible(tester), 1, reason: 'one destination on arrival');

    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    expect(
      _visible(tester),
      1,
      reason: 'Today must have faded out, not frozen at full opacity',
    );
    expect(find.text('screen:path'), findsOneWidget);

    await tester.tap(find.text('You'));
    await tester.pumpAndSettle();
    expect(_visible(tester), 1, reason: 'two switches, still one screen');

    // And back to a peer already visited, which is the case that keeps state.
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(_visible(tester), 1);
  });

  testWidgets('a destination fades rather than cutting', (
    WidgetTester tester,
  ) async {
    await _shell(tester);
    await tester.tap(find.text('Path'));
    // **Two pumps, and the second is the point.** `tap` does not build a frame,
    // so the first pump is what applies the `setState` and starts the
    // controller — at which moment its value is still exactly 1. Sampling here
    // would call a working fade frozen. The second pump is what advances it.
    await tester.pump();
    // Mid-flight: the outgoing peer is on its way out, not gone and not stuck.
    await tester.pump(const Duration(milliseconds: 60));
    final List<double> opacities = _opacities(tester)..sort();
    expect(opacities.length, 2, reason: 'both peers are in the tree');
    expect(
      opacities.first,
      greaterThan(0),
      reason: 'the outgoing peer has not cut to nothing',
    );
    expect(
      opacities.first,
      lessThan(1),
      reason: 'the outgoing peer is actually animating, not frozen',
    );
    await tester.pumpAndSettle();
  });

  testWidgets('a screen can reach the shell it is inside', (
    WidgetTester tester,
  ) async {
    // The dead-taps bug: `ShellScope.of` from a destination's own context.
    // It threw for every destination while every harness was green.
    late BuildContext inner;
    await _shell(
      tester,
      build: (BuildContext context, Dest dest) {
        inner = context;
        return _Marker(dest: dest);
      },
    );
    expect(() => ShellScope.of(inner), returnsNormally);
  });

  testWidgets('one destination draws no bar', (WidgetTester tester) async {
    // Day one: one decision and nowhere else to go, so navigation would be
    // three tabs pointing at empty screens.
    await _shell(tester, destinations: const [Dest.today]);
    expect(find.text('Path'), findsNothing);
    expect(find.text('You'), findsNothing);
  });

  testWidgets('back closes the sheet, then comes home, then lets go', (
    WidgetTester tester,
  ) async {
    // **Pressed the way the platform presses it.** The shell has no Navigator,
    // so a `PopScope` cannot hear back — it hangs off a route and there is
    // none. Review is a sheet, and back from the middle of one quit the app on
    // the emulator while every test in this suite was green.
    late BuildContext inner;
    final List<Dest> went = <Dest>[];
    await _shell(
      tester,
      onGo: went.add,
      build: (BuildContext context, Dest dest) {
        inner = context;
        return _Marker(dest: dest);
      },
    );
    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    ShellScope.of(inner).pushSheet(
      (BuildContext _) =>
          const Text('a sheet', textDirection: TextDirection.ltr),
    );
    await tester.pumpAndSettle();
    expect(find.text('a sheet'), findsOneWidget);

    final WidgetsBindingObserver shell =
        tester.state(find.byType(Shell)) as WidgetsBindingObserver;
    expect(await shell.didPopRoute(), isTrue, reason: 'the sheet takes back');
    await tester.pumpAndSettle();
    expect(find.text('a sheet'), findsNothing);

    expect(await shell.didPopRoute(), isTrue, reason: 'a peer comes home');
    await tester.pumpAndSettle();
    expect(went.last, Dest.today);

    expect(
      await shell.didPopRoute(),
      isFalse,
      reason: 'from home, back belongs to the system and leaves the app',
    );
  });

  testWidgets('back lets a sheet leave the way its handle does, not cut', (
    WidgetTester tester,
  ) async {
    // R0, 5 Dec 2026: back and every close from inside a sheet removed it in
    // one frame, while the handle and the scrim lowered it. Now all of them
    // lower it.
    late BuildContext inner;
    await _shell(
      tester,
      build: (BuildContext context, Dest dest) {
        inner = context;
        return _Marker(dest: dest);
      },
    );
    showGrown(
      inner,
      title: 'A sheet',
      body: (BuildContext _) => const Text('in the sheet'),
    );
    await tester.pumpAndSettle();

    final WidgetsBindingObserver shell =
        tester.state(find.byType(Shell)) as WidgetsBindingObserver;
    expect(await shell.didPopRoute(), isTrue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(
      find.text('in the sheet'),
      findsOneWidget,
      reason: 'still on screen, on its way down',
    );
    await tester.pumpAndSettle();
    expect(find.text('in the sheet'), findsNothing, reason: 'then gone');
  });

  testWidgets('closing one sheet and opening the next keeps the next', (
    WidgetTester tester,
  ) async {
    // The pattern in a dozen sheets: dismissTop, then showNote. The first
    // sheet is still leaving when the second arrives, and must remove itself
    // - not "the top one", which is by then the second.
    late BuildContext inner;
    await _shell(
      tester,
      build: (BuildContext context, Dest dest) {
        inner = context;
        return _Marker(dest: dest);
      },
    );
    showGrown(
      inner,
      title: 'A sheet',
      body: (BuildContext _) => const Text('first'),
    );
    await tester.pumpAndSettle();
    expect(ShellScope.of(inner).dismissTop(), isTrue);
    showGrown(
      inner,
      title: 'A sheet',
      body: (BuildContext _) => const Text('second'),
    );
    await tester.pumpAndSettle();
    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsOneWidget);
  });

  testWidgets('a predictive back swipe lowers the sheet, and short of '
      'leaving it comes home', (WidgetTester tester) async {
    late BuildContext inner;
    await _shell(
      tester,
      build: (BuildContext context, Dest dest) {
        inner = context;
        return _Marker(dest: dest);
      },
    );
    // A sheet of an ordinary height: it gives way by a share of itself.
    showGrown(
      inner,
      title: 'A sheet',
      body: (BuildContext _) =>
          const SizedBox(height: 300, child: Text('in the sheet')),
    );
    await tester.pumpAndSettle();
    final double rest = tester.getTopLeft(find.text('in the sheet')).dy;

    final WidgetsBindingObserver shell =
        tester.state(find.byType(Shell)) as WidgetsBindingObserver;
    PredictiveBackEvent at(double progress) =>
        PredictiveBackEvent.fromMap(<String?, Object?>{
          'touchOffset': <double>[0, 400],
          'progress': progress,
          'swipeEdge': 0,
        });
    expect(shell.handleStartBackGesture(at(0)), isTrue);
    shell.handleUpdateBackGestureProgress(at(1));
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('in the sheet')).dy,
      greaterThan(rest + 20),
      reason: 'it gives way under the finger',
    );
    shell.handleCancelBackGesture();
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('in the sheet')).dy,
      closeTo(rest, 0.5),
      reason: 'home, to within a fraction of a point',
    );

    expect(shell.handleStartBackGesture(at(0)), isTrue);
    shell.handleUpdateBackGestureProgress(at(0.6));
    shell.handleCommitBackGesture();
    await tester.pumpAndSettle();
    expect(
      find.text('in the sheet'),
      findsNothing,
      reason: 'past it, it leaves',
    );
  });

  testWidgets('a mode that claims back is not moved by the swipe', (
    WidgetTester tester,
  ) async {
    late BuildContext inner;
    final List<String> heard = <String>[];
    await _shell(
      tester,
      build: (BuildContext context, Dest dest) {
        inner = context;
        return _Marker(dest: dest);
      },
    );
    ShellScope.of(inner).pushSheet((BuildContext _) => _Claimer(heard: heard));
    await tester.pumpAndSettle();
    final WidgetsBindingObserver shell =
        tester.state(find.byType(Shell)) as WidgetsBindingObserver;
    expect(
      shell.handleStartBackGesture(
        PredictiveBackEvent.fromMap(<String?, Object?>{
          'touchOffset': <double>[0, 400],
          'progress': 0.0,
          'swipeEdge': 0,
        }),
      ),
      isFalse,
      reason: 'its own ✕ decides, on the committed back',
    );
  });

  testWidgets('a hidden peer is not rebuilt when the shell is', (
    WidgetTester tester,
  ) async {
    // R0: every write re-reads the core and rebuilds the shell with a new
    // `build`. Only the peer on screen is built again; the others keep what
    // they last showed, and catch up the frame they are shown.
    final Map<Dest, int> built = <Dest, int>{};
    final ValueNotifier<int> writes = ValueNotifier<int>(0);
    addTearDown(writes.dispose);
    await tester.binding.setSurfaceSize(phone);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: phone, devicePixelRatio: 1),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Chrome(
            palette: Palette.light,
            child: ValueListenableBuilder<int>(
              valueListenable: writes,
              builder: (BuildContext _, int n, Widget? _) => Shell(
                destinations: const <Dest>[Dest.today, Dest.path, Dest.you],
                build: (BuildContext context, Dest dest) {
                  built[dest] = (built[dest] ?? 0) + 1;
                  return _Marker(dest: dest);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    final int today = built[Dest.today]!;
    final int path = built[Dest.path]!;

    writes.value += 1;
    await tester.pump();
    expect(built[Dest.today], today, reason: 'hidden: not rebuilt');
    expect(built[Dest.path], path + 1, reason: 'showing: rebuilt');

    await tester.tap(find.text('Today'));
    await tester.pump();
    expect(built[Dest.today], today + 1, reason: 'caught up when shown');
  });

  testWidgets('a mode hears back first, but only while it is on top', (
    WidgetTester tester,
  ) async {
    late BuildContext inner;
    final List<String> heard = <String>[];
    await _shell(
      tester,
      build: (BuildContext context, Dest dest) {
        inner = context;
        return _Marker(dest: dest);
      },
    );
    ShellScope.of(inner).pushSheet((BuildContext _) => _Claimer(heard: heard));
    await tester.pumpAndSettle();
    ShellScope.of(inner).pushSheet(
      (BuildContext _) =>
          const Text('over it', textDirection: TextDirection.ltr),
    );
    await tester.pumpAndSettle();

    final WidgetsBindingObserver shell =
        tester.state(find.byType(Shell)) as WidgetsBindingObserver;
    expect(await shell.didPopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(heard, isEmpty, reason: 'a sheet over the mode closes first');
    expect(find.text('over it'), findsNothing);

    expect(await shell.didPopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(heard, <String>['back'], reason: 'then the mode takes it as its ✕');
    expect(
      find.text('a mode'),
      findsOneWidget,
      reason: 'and whether to close is the mode\'s decision, not the shell\'s',
    );
  });
  testWidgets('a sheet takes the screen behind it out of reach', (
    WidgetTester tester,
  ) async {
    // **Nothing about this shows on screen, which is why it lasted.** The shell
    // has no Navigator, so a sheet is a widget in a stack: it draws over the
    // destination and leaves it exactly where it was in the semantics tree. A
    // reader on TalkBack swipes off the end of the sheet and lands on a row
    // they cannot see, behind a scrim that will not let them tap it.
    final SemanticsHandle handle = tester.ensureSemantics();

    late BuildContext inner;
    await _shell(
      tester,
      build: (BuildContext context, Dest dest) {
        inner = context;
        return _Marker(dest: dest);
      },
    );
    expect(_labels(tester), contains('screen:today'));
    expect(_labels(tester), contains('Path'), reason: 'the bar');

    showGrown(
      inner,
      title: 'A sheet',
      body: (BuildContext _) => const Text('in the sheet'),
    );
    await tester.pumpAndSettle();

    expect(_labels(tester), contains('in the sheet'));
    expect(
      _labels(tester),
      isNot(contains('screen:today')),
      reason: 'the destination is still drawn, but it is not there to be read',
    );
    expect(
      _labels(tester),
      isNot(contains('Path')),
      reason: 'nor is the bar, under a scrim that already refuses the tap',
    );

    // And it all comes back, or a sheet would cost the reader the app.
    ShellScope.of(inner).dismissTop();
    await tester.pumpAndSettle();
    expect(_labels(tester), contains('screen:today'));
    expect(_labels(tester), contains('Path'));
    handle.dispose();
  });

  testWidgets('a sheet says how to leave it without a drag', (
    WidgetTester tester,
  ) async {
    // The only grip on the panel is a 4pt bar moved by a vertical fling. Both
    // halves of that are unavailable to somebody navigating by swipe, and
    // without a spoken way out the panel is a room with no door.
    final SemanticsHandle handle = tester.ensureSemantics();

    late BuildContext inner;
    await _shell(
      tester,
      build: (BuildContext context, Dest dest) {
        inner = context;
        return _Marker(dest: dest);
      },
    );
    showGrown(
      inner,
      title: 'A sheet',
      body: (BuildContext _) => const Text('in the sheet'),
    );
    await tester.pumpAndSettle();

    expect(_labels(tester), contains('Close'), reason: 'the grip');
    expect(_labels(tester), contains('Dismiss'), reason: 'the scrim');

    // **A word is not a door.** Performed as the platform performs it: the
    // handle takes a vertical drag and no tap at all, so a synthesised pointer
    // would prove nothing about what a screen reader can actually do.
    // The grip comes first; the sheet's *Close* word follows it.
    final SemanticsNode grip = tester.semantics.find(
      find.bySemanticsLabel('Close').first,
    );
    grip.owner!.performAction(grip.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(_labels(tester), isNot(contains('in the sheet')));
    expect(_labels(tester), contains('screen:today'));
    handle.dispose();
  });

  testWidgets(
    'on Today nothing sits under the clock: solid ground, scrolled or not (I-86)',
    (WidgetTester tester) async {
      // ADR-0191 supersedes I-67: the new Today has no painting behind the
      // clock, so the inset is the page's own ground, solid, with a short
      // fade under it - at the top and while rows scroll under. Path and
      // You keep their own band until they convert.
      Widget build(BuildContext context, Dest dest) => dest == Dest.today
          ? ListView(
              children: <Widget>[
                for (int i = 0; i < 40; i++)
                  SizedBox(height: 60, child: Text('row $i')),
              ],
            )
          : _Marker(dest: dest);
      // Day one runs under Today too, in the old look: no paper band over
      // it, or the first screen wears a warm stripe.
      await _shell(tester, build: build);
      expect(_paperBand(), findsNothing, reason: 'not drawn in the new look');
      expect(_statusGround(), findsOneWidget);

      await _shell(tester, build: build, paper: const <Dest>{Dest.today});
      expect(_paperBand(), findsOneWidget, reason: 'at the top');
      expect(_statusGround(), findsNothing);

      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(_paperBand(), findsOneWidget, reason: 'rows pass under it');

      await tester.tap(find.text('Path'));
      await tester.pumpAndSettle();
      expect(_statusGround(), findsOneWidget, reason: 'Path keeps its band');
      expect(_paperBand(), findsNothing);
    },
  );
  testWidgets(
    "the status bar is light over Today's painting and the theme's own everywhere else",
    (WidgetTester tester) async {
      // Found on the emulator, 26 Sep 2026: Android keeps the last style it is
      // told, so the light icons Today's sky asks for stayed white over the
      // light page of every other screen until the shell stated its own.
      await _shell(
        tester,
        build: (BuildContext context, Dest dest) => dest == Dest.today
            ? const AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle.light,
                child: SizedBox.expand(),
              )
            : _Marker(dest: dest),
      );
      Brightness? icons() => tester.binding.renderViews.first.debugLayer
          ?.find<SystemUiOverlayStyle>(const Offset(20, 10))
          ?.statusBarIconBrightness;
      expect(icons(), Brightness.light, reason: 'over the painted sky');
      await tester.tap(find.text('Path'));
      await tester.pumpAndSettle();
      expect(icons(), Brightness.dark, reason: 'a light page, dark icons');
    },
  );

  testWidgets('at 200% on a 360-point phone the bar keeps every word', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(2),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Chrome(
            palette: Palette.light,
            child: Shell(
              destinations: barFor(chosen: true, arriving: false),
              onAsk: (BuildContext _, {bool rise = false}) {},
              build: (BuildContext context, Dest dest) =>
                  const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final String word in <String>['Today', 'Path', 'You']) {
      final Rect r = tester.getRect(find.text(word));
      expect(r.right, lessThanOrEqualTo(360), reason: '$word on screen');
      expect(find.text(word).hitTestable(), findsOneWidget, reason: word);
    }
    // And none of them under the key.
    final Rect key = tester.getRect(
      find.bySemanticsLabel('Ask, or add anything'),
    );
    expect(tester.getRect(find.text('You')).right, lessThan(key.left));
  });
}

/// The ground the shell lays under the status bar.
Finder _statusGround() => find.byWidgetPredicate((Widget w) {
  if (w is! DecoratedBox) return false;
  final Decoration d = w.decoration;
  if (d is! BoxDecoration) return false;
  final Gradient? g = d.gradient;
  // One smooth fall since ADR-0164: two stops, no flat stretch.
  return g is LinearGradient &&
      g.colors.length == 2 &&
      g.colors.first == Palette.light.ground.withValues(alpha: 0.72);
});

/// Today's ground under the status bar since ADR-0191: the page's own
/// ground, solid for the whole inset, then gone.
Finder _paperBand() => find.byWidgetPredicate((Widget w) {
  if (w is! DecoratedBox) return false;
  final Decoration d = w.decoration;
  if (d is! BoxDecoration) return false;
  final Gradient? g = d.gradient;
  return g is LinearGradient &&
      g.colors.length == 3 &&
      g.colors[0] == Paper.light.ground &&
      g.colors[1] == Paper.light.ground &&
      g.colors[2].a == 0;
});

/// Every label in the semantics tree, in the order a screen reader walks them.
///
/// This is the framework's own simulated traversal, never
/// `find.bySemanticsLabel` - that reads each render object's *cached* node,
/// which outlives the node's removal from the tree and cheerfully reported the
/// destination as still readable from under a sheet that had already excluded
/// it. A test that reads the cache cannot see the bug it was written for.
List<String> _labels(WidgetTester tester) => tester.semantics
    .simulatedAccessibilityTraversal()
    .map((SemanticsNode node) => node.label)
    .where((String label) => label.isNotEmpty)
    .toList();

/// A mode that claims back, as Review does.
class _Claimer extends StatefulWidget {
  const _Claimer({required this.heard});

  final List<String> heard;

  @override
  State<_Claimer> createState() => _ClaimerState();
}

class _ClaimerState extends State<_Claimer> {
  ShellScope? _shell;

  bool _back() {
    widget.heard.add('back');
    return true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shell != null) return;
    _shell = context.getInheritedWidgetOfExactType<ShellScope>();
    _shell?.claimBack(_back);
  }

  @override
  void dispose() {
    _shell?.releaseBack(_back);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      const Text('a mode', textDirection: TextDirection.ltr);
}

/// How many peers are actually being painted.
int _visible(WidgetTester tester) =>
    _opacities(tester).where((double o) => o > 0.01).length;

/// The opacity of every peer in the stack.
///
/// `AnimatedOpacity` builds a `FadeTransition`, so this reads what is really on
/// screen rather than what the widget was asked for.
List<double> _opacities(WidgetTester tester) => tester
    .widgetList<FadeTransition>(find.byType(FadeTransition))
    .map((FadeTransition f) => f.opacity.value)
    .toList();

Future<void> _shell(
  WidgetTester tester, {
  List<Dest> destinations = const [Dest.today, Dest.path, Dest.you],
  Widget Function(BuildContext, Dest)? build,
  ValueChanged<Dest>? onGo,
  Set<Dest> paper = const <Dest>{},
}) async {
  await tester.binding.setSurfaceSize(phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: phone,
        devicePixelRatio: 1,
        padding: EdgeInsets.only(top: 48, bottom: 24),
        viewPadding: EdgeInsets.only(top: 48, bottom: 24),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: KeyedSubtree(
            key: UniqueKey(),
            child: Shell(
              destinations: destinations,
              onGo: onGo,
              paper: paper,
              build:
                  build ??
                  (BuildContext context, Dest dest) => _Marker(dest: dest),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A stand-in destination. Deliberately not a real screen: this file is about
/// the shell, and a real screen would drag the core in with it.
class _Marker extends StatelessWidget {
  const _Marker({required this.dest});

  final Dest dest;

  @override
  Widget build(BuildContext context) => Center(
    child: Text('screen:${dest.name}', textDirection: TextDirection.ltr),
  );
}
