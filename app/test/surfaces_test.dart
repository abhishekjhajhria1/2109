// The Tiles setting - Sharp or Frosted (ADR-0206).
//
// The owner, 9 Dec 2026, asked between the two drawn looks: "Both in
// customisation options". So the reader chooses, on this phone. These tests
// hold the three promises the ADR makes: a phone that had the app before the
// setting existed opens as it was (Sharp); Frosted survives a restart; and
// with high contrast on, Frosted draws as Sharp - no blur behind a word the
// reader asked to see plainly.

import 'package:constellation/design/paper/glass.dart';
import 'package:constellation/design/paper/tile.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _tiles(Surfaces surfaces, {bool highContrast = false}) => MediaQuery(
  data: MediaQueryData(size: const Size(390, 800), highContrast: highContrast),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: SettingsHost(
      initial: Settings(surfaces: surfaces),
      child: const Align(
        alignment: Alignment.topCenter,
        child: PaperTiles(
          tiles: <Widget>[
            PaperTile(name: 'Money', figure: '₹250'),
            PaperTile(name: 'Food and water', figure: '2 glasses'),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  test('Tiles survive a restart, and a phone without the word is Sharp', () {
    const Settings chosen = Settings(surfaces: Surfaces.frosted);
    expect(Settings.fromJson(chosen.toJson()).surfaces, Surfaces.frosted);
    expect(Settings.fromJson('{}').surfaces, Surfaces.sharp);
    expect(Settings.fromJson('{"surfaces":"neon"}').surfaces, Surfaces.sharp);
    // Orthogonal to row colour: choosing one leaves the other where it was.
    expect(chosen.copyWith(rows: RowColour.pastel).surfaces, Surfaces.frosted);
  });

  testWidgets('Sharp tiles are plain paper: nothing is blurred', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_tiles(Surfaces.sharp));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(BackdropGroup), findsNothing);
    expect(find.text('₹250'), findsOneWidget);
  });

  testWidgets('Frosted tiles are glass over one band, one backdrop group', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_tiles(Surfaces.frosted));
    // One frosted face per tile, sharing one group so the backdrop is
    // sampled once for the pair rather than once per tile.
    expect(find.byType(BackdropFilter), findsNWidgets(2));
    expect(find.byType(BackdropGroup), findsOneWidget);
    expect(paperFrosted(tester.element(find.text('₹250'))), isTrue);
  });

  testWidgets('with high contrast on, Frosted draws as Sharp', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_tiles(Surfaces.frosted, highContrast: true));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(BackdropGroup), findsNothing);
    expect(paperFrosted(tester.element(find.text('₹250'))), isFalse);
  });
}
