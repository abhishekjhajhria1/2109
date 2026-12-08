/// The grown sheet as the templates' sheet (ADR-0198), driven through the
/// real shell: stacked, it darkens the page once - and still darkens a
/// room, lays its own shade as the one under it leaves, and lays no second
/// over a pane that became a sheet; a closing sheet takes no second tap,
/// and lets go of a field inside it as it starts to go; a hand-off two
/// panes wide still opens the next sheet; with nothing tapped -
/// or handed a whole page as its origin - it rises from the window's foot;
/// its foot stays above the keyboard; Ask opens with its key not drawn; its
/// title can follow a page that changes (the concept trail); and its paper
/// follows a panel that grows. Its pane is in `panes_test.dart`.
library;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/room.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const Size _phone = Size(412, 915);
const Size _tablet = Size(1194, 834);

/// How many times the counting form's *Save* ran.
int _saves = 0;

/// A field inside the typing sheet.
FocusNode? _inside;

/// How many taps the growing sheet's top line took.
int _topTaps = 0;

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('a grown sheet on a grown sheet darkens the page once', (
    WidgetTester tester,
  ) async {
    await _mount(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(_shades(tester), 1, reason: 'the first sheet lays its shade');

    // Money, then a spend over it: the second grows out of a row inside the
    // first and adds no second shade.
    await tester.tap(find.text('open inside'));
    await tester.pumpAndSettle();
    expect(find.text('the second'), findsOneWidget);
    expect(_shades(tester), 1, reason: 'once, however deep');

    // Its scrim is still a way out (I-48): a tap closes the top one only.
    await tester.tap(find.text('Close').last);
    await tester.pumpAndSettle();
    expect(find.text('the second'), findsNothing);
    expect(find.text('open inside'), findsOneWidget, reason: 'still there');
    expect(_shades(tester), 1, reason: 'the first keeps its shade');
  });

  testWidgets('a sheet whose page changes says which page it is on', (
    WidgetTester tester,
  ) async {
    // The concept trail steps from one concept to the next in one panel;
    // the bar names the page shown, not the one the sheet opened on.
    await _mount(tester);
    await tester.tap(find.text('retitle'));
    await tester.pumpAndSettle();
    expect(find.text('The first page'), findsOneWidget);
    await tester.tap(find.text('next page'));
    await tester.pump();
    expect(find.text('The second page'), findsOneWidget);
    expect(find.text('The first page'), findsNothing);
  });

  testWidgets('the paper follows a panel that grows', (
    WidgetTester tester,
  ) async {
    // The clip is the paper's edge and fills the window, so it was not laid
    // out again when the panel grew: what grew above the old edge was cut
    // off, and a tap there fell through to the scrim and closed the sheet.
    _topTaps = 0;
    await _mount(tester);
    await tester.tap(find.text('growing'));
    await tester.pumpAndSettle();
    final double before = tester.getTopLeft(find.text('at the top')).dy;
    await tester.tap(find.text('grow'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('at the top')).dy,
      lessThan(before - 300),
      reason: 'the panel grew upward, past where its edge was',
    );
    await tester.tap(find.text('at the top'));
    await tester.pumpAndSettle();
    expect(_topTaps, 1, reason: 'the tap landed on the sheet');
    expect(find.text('Growing'), findsOneWidget, reason: 'not on the scrim');
  });

  testWidgets('a sheet opened over a room still darkens it', (
    WidgetTester tester,
  ) async {
    // Needs you, then Settings from one of its rows, then a sheet from
    // Settings: the room covers the first sheet's shade, so the third lays
    // its own rather than sitting on the bright room with none.
    await _mount(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open room inside'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open over the room'));
    await tester.pumpAndSettle();
    expect(find.text('over the room'), findsOneWidget);
    expect(
      UnderSheet.dimmedOf(tester.element(find.text('over the room'))),
      isFalse,
    );
    expect(_shades(tester), 2, reason: 'one under the room, one over it');
  });

  testWidgets('opened as the one under it leaves, it lays its own shade', (
    WidgetTester tester,
  ) async {
    // A sheet closed and the next opened in the same tap (the kept page's
    // *Remind me later*): the old shade is fading, so the new sheet lays its
    // own. Counted as dimming, the page brightened and then the shade
    // snapped back in one frame once the old sheet was gone.
    await _mount(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('swap'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('swapped'), findsOneWidget);
    expect(UnderSheet.dimmedOf(tester.element(find.text('swapped'))), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('The first'), findsNothing);
    expect(_shades(tester), 1);
  });

  testWidgets('a closing sheet takes no second tap', (
    WidgetTester tester,
  ) async {
    // *Log it* tapped twice: the first writes and closes, and the second
    // landed on the foot still on screen and logged the spend again.
    _saves = 0;
    await _mount(tester);
    await tester.tap(find.text('count'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save it'));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tap(find.text('Save it'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(_saves, 1);
  });

  testWidgets('a closing sheet lets go of the keyboard as it starts to go', (
    WidgetTester tester,
  ) async {
    // Until its node was disposed, a field inside kept the keyboard up over
    // a sheet already on its way home, and blinked its cursor (the 8 Dec
    // plan, step 6).
    final FocusNode inside = _inside = FocusNode(debugLabel: 'inside');
    await _mount(tester);
    await tester.tap(find.text('type'));
    await tester.pumpAndSettle();
    expect(inside.hasPrimaryFocus, isTrue, reason: 'it took the focus');
    await tester.tap(find.text('shut'));
    await tester.pump();
    expect(find.text('typing'), findsOneWidget, reason: 'still going home');
    expect(inside.hasFocus, isFalse, reason: 'the keyboard leaves with it');
    await tester.pumpAndSettle();
    _inside = null;
    inside.dispose();
  });

  testWidgets('two panes wide, a hand-off opens the next sheet', (
    WidgetTester tester,
  ) async {
    // To do in the pane, a task replaces it (ADR-0101), and the task's row
    // goes with To do: *Open the note* had nothing left to open from and
    // did nothing. It now opens from the window.
    await _mount(tester, size: _tablet);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open handing'));
    await tester.pumpAndSettle();
    expect(find.text('The first'), findsNothing, reason: 'replaced');
    await tester.tap(find.text('hand off'));
    await tester.pumpAndSettle();
    expect(find.text('handed'), findsOneWidget);
  });

  testWidgets('a pane that becomes a sheet when the fold closes darkens once', (
    WidgetTester tester,
  ) async {
    // Two panes wide the first sheet is the pane, with no shade. Folded to
    // a phone it is a sheet with one, and the sheet opened over it adds
    // none: the pane flag stays set, so it alone had let the second lay a
    // second shade.
    await _mount(tester, size: _tablet);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(_shades(tester), 0, reason: 'a pane lays no shade');
    await _mount(tester);
    expect(_shades(tester), 1, reason: 'a sheet now');
    await tester.tap(find.text('open inside'));
    await tester.pumpAndSettle();
    expect(find.text('the second'), findsOneWidget);
    expect(_shades(tester), 1, reason: 'once');
  });

  testWidgets('with nothing tapped it rises from the foot', (
    WidgetTester tester,
  ) async {
    await _mount(tester);
    await tester.tap(find.text('rise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final Rect early = _clip(tester);
    expect(early.width, _phone.width, reason: 'the whole width, at once');
    expect(
      early.top,
      greaterThan(_phone.height * 0.6),
      reason: 'out of the bottom edge, not out of a row',
    );
    await tester.pumpAndSettle();
    expect(find.text('risen'), findsOneWidget);
  });

  testWidgets('handed a whole page as its origin, it rises rather than '
      'growing out of the page', (WidgetTester tester) async {
    await _mount(tester);
    await tester.tap(find.text('from the page'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      _clip(tester).top,
      greaterThan(_phone.height * 0.6),
      reason: 'out of the bottom edge, not shrunk from the page',
    );
    await tester.pumpAndSettle();
    expect(find.text('rose from the page'), findsOneWidget);
  });

  testWidgets('the foot stays above the keyboard', (WidgetTester tester) async {
    await _mount(tester, keyboard: 320);
    await tester.tap(find.text('form'));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('Save')).dy,
      lessThanOrEqualTo(_phone.height - 320),
      reason: 'Save never goes under the keyboard',
    );
    // And the body scrolls above it, not under it.
    expect(
      tester
          .getBottomLeft(
            find
                .descendant(
                  of: find.byType(Grown),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .dy,
      lessThan(tester.getTopLeft(find.text('Save')).dy),
    );
  });

  testWidgets('Ask opens with its key not drawn', (WidgetTester tester) async {
    // One destination draws no bar, so no key. The shell's own context is
    // above the scope it builds; Ask must be given one under it, and rise.
    bool? rose;
    late BuildContext inner;
    await _mount(
      tester,
      destinations: const <Dest>[Dest.today],
      onAsk: (BuildContext origin, {bool rise = false}) {
        rose = rise;
        showGrown(
          origin,
          title: 'Ask',
          rise: rise,
          body: (_) => const Text('asking'),
        );
      },
      page: (BuildContext c) {
        inner = c;
        return const SizedBox.expand();
      },
    );
    ShellScope.of(inner).ask!();
    await tester.pumpAndSettle();
    expect(find.text('asking'), findsOneWidget);
    expect(rose, isTrue);
  });
}

/// Scrims laying a shade: boxes the scrim's colour with any alpha, or the
/// old sheet's black.
int _shades(WidgetTester tester) {
  final Color scrim = Paper.light.scrim;
  return tester.widgetList<ColoredBox>(find.byType(ColoredBox)).where((
    ColoredBox b,
  ) {
    final Color c = b.color;
    if (c.a == 0) return false;
    final bool paper =
        c.r == scrim.r && c.g == scrim.g && c.b == scrim.b && c.a < 1;
    final bool old = c.r == 0 && c.g == 0 && c.b == 0 && c.a < 0.5;
    return paper || old;
  }).length;
}

/// The grown sheet's clip, as laid out this frame.
Rect _clip(WidgetTester tester) {
  final RenderClipPath clip = tester.renderObject<RenderClipPath>(
    find
        .descendant(of: find.byType(Grown), matching: find.byType(ClipPath))
        .first,
  );
  return clip.clipper!.getClip(clip.size).getBounds();
}

Future<void> _mount(
  WidgetTester tester, {
  Size size = _phone,
  double keyboard = 0,
  List<Dest> destinations = const <Dest>[Dest.today, Dest.path],
  void Function(BuildContext origin, {bool rise})? onAsk,
  Widget Function(BuildContext)? page,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        devicePixelRatio: 1,
        padding: const EdgeInsets.only(top: 24, bottom: 16),
        viewPadding: const EdgeInsets.only(top: 24, bottom: 16),
        viewInsets: EdgeInsets.only(bottom: keyboard),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: Shell(
            destinations: destinations,
            onAsk: onAsk,
            build: (BuildContext context, Dest dest) =>
                page?.call(context) ?? const _Page(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) {
    Widget row(String label, void Function(BuildContext row) onTap) => Builder(
      builder: (BuildContext row) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(row),
        child: SizedBox(height: 56, child: Text(label)),
      ),
    );
    return SizedBox.expand(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 60),
          row(
            'open',
            (BuildContext r) => showGrown(
              r,
              title: 'The first',
              body: (_) => Column(
                children: <Widget>[
                  row(
                    'open inside',
                    (BuildContext inside) => showGrown(
                      inside,
                      title: 'The second',
                      body: (_) => const Text('the second'),
                    ),
                  ),
                  row(
                    'open room inside',
                    (BuildContext inside) => showRoom(
                      inside,
                      title: 'A room',
                      body: (_) => row(
                        'open over the room',
                        (BuildContext over) => showGrown(
                          over,
                          title: 'Over the room',
                          body: (_) => const Text('over the room'),
                        ),
                      ),
                    ),
                  ),
                  row('swap', (BuildContext inside) {
                    ShellScope.of(inside).dismissTop();
                    showGrown(
                      inside,
                      title: 'Swapped',
                      body: (_) => const Text('swapped'),
                    );
                  }),
                  row(
                    'open handing',
                    (BuildContext inside) => showGrown(
                      inside,
                      title: 'Hands off',
                      body: (_) => row(
                        'hand off',
                        (BuildContext h) => Grown.handOff(
                          h,
                          (BuildContext from) => showGrown(
                            from,
                            title: 'Handed',
                            body: (_) => const Text('handed'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          row(
            'rise',
            (BuildContext r) => showGrown(
              r,
              title: 'Risen',
              rise: true,
              body: (_) => const Text('risen'),
            ),
          ),
          // An old screen's row hands its whole page as the origin.
          row(
            'from the page',
            (BuildContext _) => showGrown(
              context,
              title: 'From the page',
              body: (_) => const Text('rose from the page'),
            ),
          ),
          row(
            'count',
            (BuildContext r) => showGrown(
              r,
              title: 'Counting',
              body: (_) => const Text('counting'),
              foot: (BuildContext foot) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _saves++;
                  Grown.close(foot);
                },
                child: const SizedBox(height: 48, child: Text('Save it')),
              ),
            ),
          ),
          row(
            'type',
            (BuildContext r) => showGrown(
              r,
              title: 'Typing',
              body: (_) => Column(
                children: <Widget>[
                  Focus(
                    focusNode: _inside,
                    autofocus: true,
                    child: const Text('typing'),
                  ),
                  row('shut', Grown.close),
                ],
              ),
            ),
          ),
          row(
            'form',
            (BuildContext r) => showGrown(
              r,
              title: 'A form',
              body: (_) => const SizedBox(height: 900, child: Text('a field')),
              foot: (_) => const Text('Save'),
            ),
          ),
          row(
            'retitle',
            (BuildContext r) => showGrown(
              r,
              title: 'The first page',
              body: (_) => row(
                'next page',
                (BuildContext inside) =>
                    Grown.retitle(inside, 'The second page'),
              ),
            ),
          ),
          row(
            'growing',
            (BuildContext r) =>
                showGrown(r, title: 'Growing', body: (_) => const _Growing()),
          ),
        ],
      ),
    );
  }
}

/// A body that grows by 400 points when told to.
class _Growing extends StatefulWidget {
  const _Growing();

  @override
  State<_Growing> createState() => _GrowingState();
}

class _GrowingState extends State<_Growing> {
  bool _tall = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _topTaps++,
        child: const SizedBox(height: 44, child: Text('at the top')),
      ),
      SizedBox(height: _tall ? 400 : 0),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _tall = true),
        child: const SizedBox(height: 44, child: Text('grow')),
      ),
    ],
  );
}
