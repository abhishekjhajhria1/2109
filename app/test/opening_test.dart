/// Capture from outside the app (ADR-0076).
///
/// Three launcher shortcuts and a Quick Settings tile, all arriving the same
/// way: an intent with an action, turned into one word, turned into a sheet.
///
/// The half worth guarding is the **absences**. A phone that cannot offer a
/// tile must get no row rather than a button that does nothing; a wire word
/// this build does not know must be ignored rather than crash; and a platform
/// with none of this at all — a test, a desktop — must behave like an app that
/// simply has no shortcuts, because that is what it is.
library;

import 'package:constellation/core/opening.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('constellation/opening');
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<String> asked;

  /// Answers as the platform would, and records what was asked.
  void platform(Map<String, Object?> replies) {
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      asked.add(call.method);
      return replies[call.method];
    });
  }

  setUp(() => asked = <String>[]);

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  group('what the app was opened to do', () {
    test('every way in has a word, and an unknown one is ignored', () {
      expect(Opening.named('say'), Opening.say);
      expect(Opening.named('room'), Opening.room);
      expect(Opening.named('write'), Opening.write);
      expect(Opening.named('capture'), Opening.capture);
      // The Sky widget, tapped (ADR-0078).
      expect(Opening.named('map'), Opening.map);

      // A shortcut added in a later build, landing on this one. It must be
      // nothing rather than a crash on the press somebody made deliberately.
      expect(Opening.named('telepathy'), isNull);
      expect(Opening.named(null), isNull);
      expect(Opening.named(''), isNull);
    });

    test('the ordinary launch asks once and opens nothing', () async {
      platform(<String, Object?>{'pending': null});

      expect(await pendingOpening(), isNull);
      expect(asked, <String>['pending']);
    });

    test('a shortcut that started the app is read on the way in', () async {
      platform(<String, Object?>{'pending': 'room'});
      expect((await pendingOpening())?.what, Opening.room);
    });

    test('a party code opened from its link carries the code', () async {
      // ADR-0096: elevenx://join/7K2M9QXD, reported as `join:` and the code.
      platform(<String, Object?>{'pending': 'join:7K2M-9QXD'});
      final Opened? got = await pendingOpening();
      expect(got?.what, Opening.join);
      expect(got?.code, '7K2M-9QXD');
      expect(Opening.named('join:'), isNull, reason: 'a join with no code');
    });

    test('one arriving while the app is open is delivered', () async {
      final List<Opening> opened = <Opening>[];
      onOpening((Opened o) => opened.add(o.what));
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('opened', 'say'),
        ),
        (_) {},
      );

      expect(opened, <Opening>[Opening.say]);
    });

    test('and one this build does not know is dropped, not thrown', () async {
      final List<Opening> opened = <Opening>[];
      onOpening((Opened o) => opened.add(o.what));
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('opened', 'telepathy'),
        ),
        (_) {},
      );

      expect(opened, isEmpty);
    });
  });

  group('the Quick Settings tile', () {
    test('a platform with no tiles offers none', () async {
      // No mock handler at all — which is what a desktop, a test and the
      // camera all look like. The row that asks must not be drawn.
      expect(await canOfferTile(), isFalse);
      expect(await offerTile(), isFalse);
    });

    test('a platform that refuses is answered, not retried', () async {
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        asked.add(call.method);
        throw PlatformException(code: 'no-status-bar');
      });

      expect(await canOfferTile(), isFalse);
      expect(await offerTile(), isFalse);
      expect(asked, <String>['tileOfferable', 'offerTile']);
    });

    test('the reader saying no is a no', () async {
      // **The app cannot add a tile.** It asks the system to ask, and this is
      // the answer coming back — which must be believed rather than treated as
      // a failure to retry.
      platform(<String, Object?>{'tileOfferable': true, 'offerTile': false});

      expect(await canOfferTile(), isTrue);
      expect(await offerTile(), isFalse);
    });

    test('and saying yes is a yes', () async {
      platform(<String, Object?>{'tileOfferable': true, 'offerTile': true});
      expect(await offerTile(), isTrue);
    });
  });
}
