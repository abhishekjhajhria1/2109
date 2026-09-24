/// The connector sheet (ADR-0089): what it says before anything is on, what it
/// does when the host cannot be reached, and how the address leaves the phone.
library;

import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/connect.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

const String _address =
    'https://11x-connect.example.workers.dev/mcp/studied/'
    '3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c';

void main() {
  setUpAll(loadShippedFonts);

  Future<void> pump(WidgetTester tester, ConnectorSheet sheet) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Chrome(
          palette: Palette.light,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: sheet,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('before it is on, it says what it would lend and what never', (
    WidgetTester tester,
  ) async {
    await pump(tester, const ConnectorSheet(connector: 'studied', open: false));
    // Drawn in capitals, announced in words - found the way TalkBack hears it.
    expect(find.bySemanticsLabel('What you studied'), findsOneWidget);
    expect(find.textContaining('Never the course itself'), findsOneWidget);
    expect(find.text('Turn on'), findsOneWidget);
    expect(
      find.textContaining('/mcp/'),
      findsNothing,
      reason: 'no address yet',
    );
    expect(
      find.textContaining('sealed so the server cannot read it'),
      findsOneWidget,
      reason: 'a copy leaving the phone is said before the tap, not after',
    );
  });

  testWidgets('a host that cannot be reached turns nothing on, and says so', (
    WidgetTester tester,
  ) async {
    int asked = 0;
    await pump(
      tester,
      ConnectorSheet(
        connector: 'notes',
        open: false,
        onConnect: () async {
          asked++;
          return null;
        },
      ),
    );
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(find.textContaining('could not be reached'), findsOneWidget);
  });

  testWidgets('once on, the address can be copied, and nothing else leaves', (
    WidgetTester tester,
  ) async {
    final List<String> copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add(
            (call.arguments as Map<Object?, Object?>)['text']! as String,
          );
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await pump(
      tester,
      const ConnectorSheet(connector: 'studied', open: true, address: _address),
    );
    expect(find.text(_address), findsOneWidget);
    expect(find.textContaining('Add custom connector'), findsOneWidget);

    await tester.tap(find.text('Copy the address'));
    await tester.pumpAndSettle();
    expect(copied, <String>[_address]);
    expect(find.text('Copied'), findsOneWidget);
  });

  testWidgets('on in the log with no address here offers to make one', (
    WidgetTester tester,
  ) async {
    await pump(tester, const ConnectorSheet(connector: 'notes', open: true));
    expect(find.text('Make an address here'), findsOneWidget);
    expect(find.text('Turn off'), findsOneWidget);
  });

  testWidgets('turning off is one tap, and asks the host', (
    WidgetTester tester,
  ) async {
    bool off = false;
    await pump(
      tester,
      ConnectorSheet(
        connector: 'studied',
        open: true,
        address: _address,
        onDisconnect: () async => off = true,
      ),
    );
    await tester.tap(find.text('Turn off'));
    await tester.pumpAndSettle();
    expect(off, isTrue);
  });
}
