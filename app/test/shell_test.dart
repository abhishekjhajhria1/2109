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
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

/// A phone with a bar on it.
const Size phone = Size(412, 915);

void main() {
  setUpAll(loadShippedFonts);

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
