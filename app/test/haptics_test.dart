/// The six haptics and the switch over them (ADR-0197): each moment is the
/// platform kind the ADR names, nothing plays while Vibration is off, the
/// two Android-only kinds fall back to the selection click where nothing
/// answers, and nothing else in the app calls `HapticFeedback`.
library;

import 'dart:io';

import 'package:constellation/design/feel.dart';
import 'package:constellation/shell/prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _feel = MethodChannel('constellation/feel');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// What reached the platform: `vibrate:<kind>` for Flutter's own
  /// haptics, `play:<kind>` for `Feel.kt`.
  late List<String> heard;

  void listen({required bool android}) {
    messenger.setMockMethodCallHandler(SystemChannels.platform, (
      MethodCall call,
    ) async {
      if (call.method == 'HapticFeedback.vibrate') {
        heard.add('vibrate:${call.arguments}');
      }
      return null;
    });
    messenger.setMockMethodCallHandler(
      _feel,
      android
          ? (MethodCall call) async {
              heard.add('${call.method}:${call.arguments}');
              return true;
            }
          : null,
    );
  }

  /// Lets the channel's futures land, a refused call's fallback included.
  Future<void> settle() => pumpEventQueue();

  setUp(() {
    heard = <String>[];
    Feel.on = true;
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    messenger.setMockMethodCallHandler(_feel, null);
    Feel.on = true;
  });

  test('each moment is the kind the ADR names', () async {
    listen(android: true);
    Feel.done();
    Feel.refused();
    Feel.toggle(true);
    Feel.toggle(false);
    Feel.step();
    Feel.graded();
    Feel.finished();
    await settle();
    expect(heard, <String>[
      'vibrate:HapticFeedbackType.successNotification',
      'vibrate:HapticFeedbackType.errorNotification',
      'play:toggle_on',
      'play:toggle_off',
      'play:step',
      'vibrate:HapticFeedbackType.selectionClick',
      'vibrate:HapticFeedbackType.mediumImpact',
    ]);
  });

  test('with Vibration off, nothing plays at all', () async {
    listen(android: true);
    Feel.on = false;
    Feel.done();
    Feel.refused();
    Feel.toggle(true);
    Feel.step();
    Feel.graded();
    Feel.finished();
    await settle();
    expect(heard, isEmpty);
  });

  test(
    'where nothing answers the channel, a switch and a step still click',
    () async {
      listen(android: false);
      Feel.toggle(true);
      Feel.step();
      await settle();
      expect(heard, <String>[
        'vibrate:HapticFeedbackType.selectionClick',
        'vibrate:HapticFeedbackType.selectionClick',
      ]);
    },
  );

  test('Vibration is kept in settings.json, on unless it was turned off', () {
    expect(const Settings().feel, isTrue);
    final Settings off = const Settings().copyWith(feel: false);
    expect(Settings.fromJson(off.toJson()), off);
    expect(Settings.fromJson(off.toJson()).feel, isFalse);
    // A file written before ADR-0197 has no `feel`: on.
    expect(Settings.fromJson('{"theme":"dark"}').feel, isTrue);
    expect(off, isNot(const Settings()));
  });

  test('nothing but Feel calls HapticFeedback', () {
    final List<String> strays = <String>[
      for (final FileSystemEntity f in Directory(
        'lib',
      ).listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.endsWith('design/feel.dart') &&
            f.readAsStringSync().contains('HapticFeedback'))
          f.path,
    ];
    expect(
      strays,
      isEmpty,
      reason: 'a haptic belongs to one of the six moments on Feel',
    );
  });
}
