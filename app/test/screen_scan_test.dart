/// A screen a long press read, on its way in (ADR-0114).
///
/// The assistant session leaves the lines in memory and `MainActivity` hands
/// them over once - `pendingScan` - or as `sharedScan` while the app is open.
/// Both are channel calls, so both are asserted against a fake channel: a
/// scan that was never asked for, or a channel that is not there, is nothing,
/// never a thrown cast.
library;

import 'package:constellation/core/shot.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _shot = MethodChannel('constellation/shot');

/// Two lines as the session writes them: the shape OCR produces.
const String _lines =
    '[{"text":"GMAT info session","left":40,"top":300,"right":680,'
    '"bottom":340},{"text":"Fri 23 Oct, 6 pm","left":40,"top":350,'
    '"right":420,"bottom":390}]';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_shot, null);
  });

  test(
    'a pending scan is the lines the session read, asked for by name',
    () async {
      final List<String> asked = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_shot, (MethodCall call) async {
            asked.add(call.method);
            return call.method == 'pendingScan' ? _lines : null;
          });
      expect(await pendingScan(), _lines);
      expect(asked, <String>['pendingScan']);
    },
  );

  test('no channel is no scan, never a crash', () async {
    expect(await pendingScan(), isNull);
  });

  test(
    'a scan arriving while the app is open reaches its own handler',
    () async {
      String? scanned;
      String? image;
      onSharedShot(
        (SharedShots shots) => image = shots.uris.first,
        onScan: (String scan) => scanned = scan,
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            'constellation/shot',
            const StandardMethodCodec().encodeMethodCall(
              const MethodCall('sharedScan', _lines),
            ),
            (ByteData? _) {},
          );
      expect(scanned, _lines);
      expect(
        image,
        isNull,
        reason: 'a screen read is not an image to recognise',
      );
    },
  );
}
