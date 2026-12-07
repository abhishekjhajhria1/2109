/// Words to listen for, on the form template (ADR-0198), opened in a real
/// shell: *Keep* is ready only when the words changed and keeps the sheet
/// open, and a line found grows the come-back picker over it.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/paper/kit.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/words.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const Size _phone = Size(412, 915);

const List<NoteHits> _found = <NoteHits>[
  NoteHits(
    note: 'n-1',
    title: 'Physics',
    hits: <KeywordHit>[
      KeywordHit(
        line: 0,
        text: 'The exam is on Friday',
        words: <String>['exam'],
      ),
    ],
  ),
];

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('keep is ready only for a change, and the sheet stays', (
    WidgetTester tester,
  ) async {
    final List<List<String>> wrote = <List<String>>[];
    await _open(
      tester,
      (_) => WordsSheet(
        keywords: const <String>['exam'],
        found: _found,
        write: wrote.add,
      ),
    );
    expect(find.text('exam'), findsOneWidget, reason: 'filled from the log');
    expect(_ready(tester), isFalse, reason: 'nothing changed');

    await tester.enterText(find.byType(EditableText), 'exam, due date');
    await tester.pump();
    expect(_ready(tester), isTrue);
    await tester.tap(find.text('Keep these words'));
    await tester.pumpAndSettle();
    expect(wrote, <List<String>>[
      <String>['exam', 'due date'],
    ], reason: 'a phrase keeps its space');
    expect(find.text('Words to listen for'), findsOneWidget, reason: 'stays');
  });

  testWidgets('a line found grows the come-back picker over the words', (
    WidgetTester tester,
  ) async {
    await _open(
      tester,
      (_) => WordsSheet(
        keywords: const <String>['exam'],
        found: _found,
        write: (_) {},
      ),
    );
    expect(find.text('Physics · exam'), findsOneWidget);
    await tester.tap(find.text('The exam is on Friday'));
    await tester.pumpAndSettle();
    expect(find.text('Come back to this'), findsOneWidget);
    expect(
      find.text('Words to listen for'),
      findsOneWidget,
      reason: 'stacked: the words are still under it',
    );
  });

  testWidgets('emptied, it offers to stop listening', (
    WidgetTester tester,
  ) async {
    final List<List<String>> wrote = <List<String>>[];
    await _open(
      tester,
      (_) => WordsSheet(
        keywords: const <String>['exam'],
        found: const <NoteHits>[],
        write: wrote.add,
      ),
    );
    await tester.enterText(find.byType(EditableText), '');
    await tester.pump();
    await tester.tap(find.text('Stop listening'));
    await tester.pump();
    expect(wrote, <List<String>>[<String>[]]);
  });
}

bool _ready(WidgetTester tester) =>
    tester.widget<InkButton>(find.byType(InkButton)).onTap != null;

/// A real shell whose page is one row; a tap on it grows the words out of
/// it, as Settings does.
Future<void> _open(WidgetTester tester, WidgetBuilder form) async {
  await tester.binding.setSurfaceSize(_phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: _phone,
        devicePixelRatio: 1,
        padding: EdgeInsets.only(top: 24, bottom: 16),
        viewPadding: EdgeInsets.only(top: 24, bottom: 16),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: Shell(
            destinations: const <Dest>[Dest.today, Dest.path],
            build: (BuildContext context, Dest dest) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SizedBox(height: 80),
                Builder(
                  builder: (BuildContext row) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => showGrown(
                      row,
                      title: 'Words to listen for',
                      page: form,
                    ),
                    child: const SizedBox(height: 56, child: Text('open')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}
