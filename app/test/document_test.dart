/// A PDF the reader handed over (ADR-0127): what the phone sends is read
/// checked, the sheet names the file and how much it holds, and says out loud
/// when the words were read from pictures or cut.
library;

import 'package:constellation/core/shot.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/document.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What `brain_document_note` answers, literally.
const String _core =
    '{"note":"> Ratios compare two quantities.\\n\\n> They are written a:b.",'
    '"words":9,"cut":true}';

void main() {
  test('the phone\'s answer is read checked, never cast', () {
    final PdfWords? pdf = pdfOf(<String, Object?>{
      'name': 'Quant notes.pdf',
      'pages': 40,
      'text': 'x',
      'pictures': true,
      'read': 20,
    });
    expect(pdf?.pages, 40);
    expect(pdf?.pictures, isTrue);
    expect(pdfOf('nope'), isNull);
    expect(pdfOf(<String, Object?>{})?.name, 'A PDF');
  });

  test('the note is named after the file, and the caveats are said', () {
    final DocumentReading r = DocumentReading.of((
      name: 'Quant notes.PDF',
      pages: 40,
      text: '',
      pictures: true,
      read: 20,
    ), _core);
    expect(r.title, 'Quant notes');
    expect(r.opening, 'Ratios compare two quantities.');
    expect(r.caveats, <String>[
      'Read from pictures of the pages: the first 20 of 40.',
      'Only the beginning is kept: it is longer than a note holds.',
    ]);
  });

  testWidgets('the sheet shows how much there is before anything is kept', (
    WidgetTester tester,
  ) async {
    final DocumentReading r = DocumentReading.of((
      name: 'Guide.pdf',
      pages: 3,
      text: '',
      pictures: false,
      read: 3,
    ), _core.replaceFirst('"cut":true', '"cut":false'));
    await _pump(tester, DocumentSheet(uri: 'content://g', reading: r));
    expect(find.text('Guide'), findsOneWidget);
    expect(find.text('3 pages · about 9 words'), findsOneWidget);
    expect(find.text('Keep the words as a note'), findsOneWidget);
    expect(find.textContaining('pictures'), findsNothing);
  });
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 1200)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 1200)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SettingsHost(
          child: Chrome(
            palette: Palette.dark,
            child: ShellScope(
              go: (Dest _) {},
              pushSheet: (WidgetBuilder _) {},
              dismissTop: () => false,
              claimBack: (bool Function() _) {},
              releaseBack: (bool Function() _) {},
              child: SingleChildScrollView(child: child),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
