/// Several images in one share (ADR-0142): what `MainActivity` sends is read
/// checked, never cast; one share is one review per image, each with where it
/// stands; and what was past ten is said, never dropped silently.
library;

import 'package:constellation/core/shot.dart';
import 'package:constellation/design/chrome.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/sheets/shot.dart';
import 'package:constellation/shell/navbar.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:constellation/shell/shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _shot = MethodChannel('constellation/shot');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_shot, null);
  });

  test('a share of many is its images and what was left out', () {
    final SharedShots? shots = shotsOf(<String, Object?>{
      'uris': <Object?>['content://a', 7, '', 'content://b'],
      'left': 3,
    });
    expect(shots?.uris, <String>['content://a', 'content://b']);
    expect(shots?.left, 3);
    expect(shotsOf('content://one')?.uris, <String>['content://one']);
    expect(shotsOf(<String, Object?>{'uris': <Object?>[]}), isNull);
    expect(shotsOf(42), isNull);
  });

  test('a pending share of many arrives whole, asked for by name', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_shot, (MethodCall call) async {
          return call.method == 'pending'
              ? <String, Object?>{
                  'uris': <String>['content://a', 'content://b'],
                  'left': 0,
                }
              : null;
        });
    final SharedShots? shots = await pendingShots();
    expect(shots?.uris.length, 2);
  });

  test('no channel is no share, never a crash', () async {
    expect(await pendingShots(), isNull);
  });

  test('the queue says where it stands', () {
    final ShotQueue queue = ShotQueue(uris: <String>['a', 'b', 'c'], left: 0);
    expect(queue.position, 'Image 1 of 3');
    expect(queue.more, isTrue);
    queue.at = 2;
    expect(queue.position, 'Image 3 of 3');
    expect(queue.more, isFalse);
  });

  testWidgets('an image with nothing to read still lets the reader on', (
    WidgetTester tester,
  ) async {
    // The host reads nothing from it: the blank case.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_shot, (MethodCall call) async => null);
    final ShotQueue queue = ShotQueue(
      uris: <String>['content://a', 'content://b'],
      left: 4,
    );
    await _pump(tester, ShotSheet(uri: queue.uris.first, queue: queue));
    await tester.pump();
    expect(find.text('Reading…'), findsNothing);
    expect(find.text('Image 1 of 2'), findsOneWidget);
    expect(
      find.text('4 more were in the share. Ten at a time - share them again.'),
      findsOneWidget,
    );
    expect(find.text('Next image'), findsOneWidget);
  });
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..physicalSize = const Size(412, 1400)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 1400)),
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
