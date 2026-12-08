/// The receipt for a link shared from another app (ADR-0102).
///
/// The keeping itself is the core's and is proved in
/// `crates/wire/tests/a_share_is_kept.rs`; this holds the receipt to saying
/// what happened, in the reader's units, and to offering the one thing that
/// comes after keeping.
library;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/shell.dart';
import 'package:constellation/sheets/kept.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

Future<void> _mount(WidgetTester tester, KeptSheet sheet) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Chrome(
        palette: Palette.light,
        child: ShellScope(
          go: (Dest _) {},
          pushSheet: (WidgetBuilder _) {},
          dismissTop: () => false,
          claimBack: (bool Function() _) {},
          releaseBack: (bool Function() _) {},
          child: Padding(padding: const EdgeInsets.all(16), child: sheet),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('a kept link says where it was filed, in the reader units', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      const KeptSheet(
        capture: 'cap-1',
        title: 'Compound interest',
        as: KeptAs.saved,
        filed: 2,
      ),
    );
    expect(keptTitle(KeptAs.saved), 'Kept', reason: 'the sheet\'s title');
    expect(find.text('Compound interest'), findsOneWidget);
    expect(
      find.text('Kept to read, and filed under 2 concepts it names.'),
      findsOneWidget,
    );
    expect(find.text('Remind me later'), findsOneWidget);
  });

  testWidgets('a video is kept to watch, and nothing filed is said plainly', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      const KeptSheet(
        capture: 'cap-2',
        title: 'A lecture',
        as: KeptAs.saved,
        video: true,
      ),
    );
    expect(
      find.text('Kept to watch. Nothing on your paths names it yet.'),
      findsOneWidget,
    );
  });

  testWidgets('a second share of the same link keeps nothing and says so', (
    WidgetTester tester,
  ) async {
    await _mount(
      tester,
      const KeptSheet(
        capture: 'cap-1',
        title: 'Compound interest',
        as: KeptAs.already,
      ),
    );
    expect(keptTitle(KeptAs.already), 'Already kept');
    expect(
      find.text('Already in your library. Nothing new was kept.'),
      findsOneWidget,
    );
  });
}
