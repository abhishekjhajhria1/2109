/// The grown sheet as the templates' sheet (ADR-0198), driven through the
/// real shell: stacked, it darkens the page once; with nothing tapped - or
/// handed a whole page as its origin - it rises from the window's foot;
/// its foot stays above the keyboard; and Ask
/// opens with its key not drawn. Its pane is in `panes_test.dart`.
library;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/tokens.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/sheet.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const Size _phone = Size(412, 915);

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

  testWidgets('an old sheet over a grown one darkens nothing more', (
    WidgetTester tester,
  ) async {
    // The M4 half is still the old sheet, and a converted list opens some
    // of them (Needs you, then the week).
    await _mount(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open old inside'));
    await tester.pumpAndSettle();
    expect(find.text('the old one'), findsOneWidget);
    expect(_shades(tester), 1);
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
  double keyboard = 0,
  List<Dest> destinations = const <Dest>[Dest.today, Dest.path],
  void Function(BuildContext origin, {bool rise})? onAsk,
  Widget Function(BuildContext)? page,
}) async {
  await tester.binding.setSurfaceSize(_phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: _phone,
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
                    'open old inside',
                    (BuildContext inside) =>
                        showSheet(inside, (_) => const Text('the old one')),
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
            'form',
            (BuildContext r) => showGrown(
              r,
              title: 'A form',
              body: (_) => const SizedBox(height: 900, child: Text('a field')),
              foot: (_) => const Text('Save'),
            ),
          ),
        ],
      ),
    );
  }
}
