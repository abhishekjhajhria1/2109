/// Your own AI on the form template (ADR-0198), opened in a real shell: a
/// provider is chosen in the sheet, its key is kept only once checked, a
/// refusal is said where it happened, and *Someone else* goes back.
library;

import 'package:constellation/core/ai.dart';
import 'package:constellation/core/brain.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/assistant.dart';
import 'package:constellation/shell/grow.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const Size _phone = Size(412, 915);

const List<AiProvider> _offered = <AiProvider>[
  AiProvider(
    id: 'anthropic',
    name: 'Anthropic',
    dialect: 'anthropic',
    baseUrl: 'https://api.anthropic.com/v1',
    model: 'a-model',
    keyAt: 'console.anthropic.com',
    note: 'Claude, on a key of your own.',
  ),
  AiProvider(
    id: 'local',
    name: 'Somewhere else',
    dialect: 'openai',
    baseUrl: '',
    model: 'any',
    keyAt: '',
    note: 'Any address that speaks the same way.',
  ),
];

void main() {
  setUpAll(loadShippedFonts);

  testWidgets('a provider is chosen, and its key is kept once checked', (
    WidgetTester tester,
  ) async {
    final List<(AiSetup, String)> kept = <(AiSetup, String)>[];
    await _open(
      tester,
      (_) => AssistantSheet(
        offered: _offered,
        use: (AiSetup wanted, String key) async => kept.add((wanted, key)),
      ),
    );
    expect(find.text('Anthropic'), findsOneWidget);
    await tester.tap(find.text('Anthropic'));
    await tester.pumpAndSettle();
    expect(find.text('Get a key at console.anthropic.com'), findsOneWidget);
    expect(find.text('Address'), findsNothing, reason: 'it has its own');

    // No key, and none held: said where it happened, nothing kept.
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(find.text('Paste a key first.'), findsOneWidget);
    expect(kept, isEmpty);

    await tester.enterText(find.byType(EditableText).first, 'sk-123');
    await tester.pump();
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(kept.single.$1.provider, 'anthropic');
    expect(kept.single.$1.model, 'a-model');
    expect(kept.single.$2, 'sk-123');
    expect(find.text('Your own AI'), findsNothing, reason: 'gone home');
  });

  testWidgets('a refused address is said in the sheet, which stays', (
    WidgetTester tester,
  ) async {
    await _open(
      tester,
      (_) => AssistantSheet(
        offered: _offered,
        use: (AiSetup wanted, String key) async => throw const BrainError(
          'ai_check',
          'That address would send your key over the open internet.',
        ),
      ),
    );
    await tester.tap(find.text('Somewhere else'));
    await tester.pumpAndSettle();
    expect(find.text('Address'), findsOneWidget, reason: 'none of its own');
    await tester.enterText(find.byType(EditableText).first, 'key');
    await tester.enterText(find.byType(EditableText).last, 'http://x/v1');
    await tester.pump();
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('over the open internet'), findsOneWidget);
    expect(find.text('Your own AI'), findsOneWidget, reason: 'still open');

    await tester.tap(find.text('Someone else'));
    await tester.pumpAndSettle();
    expect(find.text('Anthropic'), findsOneWidget, reason: 'back to the list');
  });
}

/// A real shell whose page is one row; a tap on it grows the sheet out of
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
                    onTap: () =>
                        showGrown(row, title: 'Your own AI', page: form),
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
