/// The health store, on this side of the channel (ADR-0073).
///
/// The store itself is the platform's and the finding is the core's, so what is
/// testable here is the promise in between: that a phone without Health Connect
/// is a state rather than a failure, that nothing is read without permission,
/// and that what crosses to the core is nights and nothing else.
library;

import 'dart:convert';

import 'package:constellation/core/rest.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('constellation/rest');
  late List<String> asked;
  late Map<String, Object?> answers;

  void platform(Map<String, Object?> replies) {
    answers = replies;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          asked.add(call.method);
          final Object? answer = answers[call.method];
          if (answer is PlatformException) throw answer;
          return answer;
        });
  }

  setUp(() {
    asked = <String>[];
    platform(<String, Object?>{});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('a phone with no health store is a state, not a failure', () async {
    final Rest rest = Rest(channel: channel);
    platform(<String, Object?>{'available': 'absent'});

    await rest.look();

    expect(rest.store, HealthStore.absent);
    expect(rest.allowed, isFalse);
    expect(asked, <String>[
      'available',
    ], reason: 'nothing asks about permission on a phone that cannot answer');
    rest.dispose();
  });

  test(
    'a store that needs updating is told apart from one that is missing',
    () async {
      final Rest rest = Rest(channel: channel);
      platform(<String, Object?>{'available': 'needs-update'});

      await rest.look();

      expect(rest.store, HealthStore.needsUpdate);
      expect(rest.allowed, isFalse);
      rest.dispose();
    },
  );

  test('available is not the same as allowed', () async {
    final Rest rest = Rest(channel: channel);
    platform(<String, Object?>{'available': 'available', 'granted': false});

    await rest.look();

    expect(rest.store, HealthStore.available);
    expect(
      rest.allowed,
      isFalse,
      reason: 'installed says nothing about consent',
    );
    rest.dispose();
  });

  test('the answer to the permission arrives through the channel', () async {
    final Rest rest = Rest(channel: channel);
    platform(<String, Object?>{'available': 'available', 'granted': false});
    await rest.look();

    int told = 0;
    rest.addListener(() => told++);

    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('granted', true),
          ),
          (_) {},
        );

    expect(rest.allowed, isTrue);
    expect(told, 1, reason: 'the screen is told once, and redraws');
    rest.dispose();
  });

  test('nights come back as nights, and a broken row is dropped', () async {
    final Rest rest = Rest(channel: channel);
    platform(<String, Object?>{
      'nights': <Object?>[
        <Object?, Object?>{'woke_ms': 1758000000000, 'minutes': 431},
        'not a night',
        <Object?, Object?>{'woke_ms': 1758086400000, 'minutes': 300},
      ],
    });

    final List<Night> nights = await rest.nights();

    expect(nights.length, 2);
    expect(nights.first.minutes, 431);
    rest.dispose();
  });

  test('a platform that throws is no nights, not a crash', () async {
    final Rest rest = Rest(channel: channel);
    platform(<String, Object?>{
      'nights': PlatformException(code: 'revoked', message: 'gone'),
    });

    expect(await rest.nights(), isEmpty);
    rest.dispose();
  });

  test('what crosses to the core is nights and nothing else', () {
    final String json = Rest.encode(const <Night>[
      Night(wokeMs: 1758000000000, minutes: 431),
    ]);

    expect(
      jsonDecode(json),
      <Object?>[
        <String, Object?>{'woke_ms': 1758000000000, 'minutes': 431},
      ],
      reason: 'no identifiers, no stages, no heart rate — a length and a time',
    );
  });

  test('the core saying nothing is the ordinary answer', () {
    expect(
      RestFinding.parse('null'),
      isNull,
      reason: 'not enough of both kinds of night is a successful answer',
    );

    final RestFinding? found = RestFinding.parse(
      '{"nights":21,"short_nights":6,"after_short":30,"after_full":30,'
      '"short_recall":0.4,"full_recall":0.8,"said":"After the 6 nights…"}',
    );
    expect(found?.shortNights, 6);
    expect(found?.said, startsWith('After the 6 nights'));
  });
}
