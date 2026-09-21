/// A room turned into words, on this side of the channel (ADR-0072).
///
/// The engine is somebody else's and the microphone is the platform's, so what
/// is testable here is what this app promises about them: which model is
/// offered, that a download is pinned to a hash before it is asked for, which
/// language is forced, and that every way a recording can fail ends in a
/// sentence rather than an exception.
library;

import 'package:constellation/core/ears.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('constellation/ears');
  late List<MethodCall> asked;
  late Map<String, Object?> answers;

  void platform(Map<String, Object?> replies) {
    answers = replies;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          asked.add(call);
          final Object? answer = answers[call.method];
          if (answer is PlatformException) throw answer;
          return answer;
        });
  }

  setUp(() {
    asked = <MethodCall>[];
    platform(<String, Object?>{});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('the model', () {
    test('four sizes, smallest first, each pinned to a hash', () {
      expect(VoiceModel.offered.length, 4);
      expect(
        VoiceModel.offered.map((VoiceModel m) => m.bytes).toList(),
        <int>[32166155, 59721011, 190085487, 574041195],
        reason:
            'the cheapest phone is the one most likely to be asked to do this',
      );

      for (final VoiceModel m in VoiceModel.offered) {
        expect(m.url, startsWith('https://'), reason: 'never over plain http');
        expect(
          m.sha256,
          matches(RegExp(r'^[0-9a-f]{64}$')),
          reason: 'a model is verified before it is run, or it is not run',
        );
        expect(
          m.name,
          isNot(contains('.')),
          reason: 'a person chooses a size, not a filename',
        );
      }
    });

    test(
      'the default follows the phone, because switching language is the hard case',
      () {
        expect(VoiceModel.forLocale('en_IN').id, 'base.en');
        expect(VoiceModel.forLocale('en_GB').id, 'base.en');
        expect(
          VoiceModel.forLocale('hi_IN').multilingual,
          isTrue,
          reason:
              'a phone set to Hindi will hear sentences that change language',
        );
        expect(
          VoiceModel.forLocale('hi_IN').id,
          'small',
          reason:
              'the SMALLER multilingual one: nobody is defaulted into a 574 MB '
              'download they did not ask for, least of all on mobile data',
        );
      },
    );

    test(
      'a download says where it is going and what it must hash to',
      () async {
        final Ears ears = Ears(channel: channel);
        platform(<String, Object?>{'fetch': true});

        final VoiceModel wanted = VoiceModel.offered.first;
        expect(await ears.fetch(wanted), isTrue);

        final MethodCall call = asked.single;
        expect(call.method, 'fetch');
        expect((call.arguments as Map<Object?, Object?>)['url'], wanted.url);
        expect(
          (call.arguments as Map<Object?, Object?>)['sha256'],
          wanted.sha256,
        );
        ears.dispose();
      },
    );

    test('a refused download is a sentence, not an exception', () async {
      final Ears ears = Ears(channel: channel);
      platform(<String, Object?>{
        'fetch': PlatformException(
          code: 'wrong-model',
          message: 'that download does not match the model this app expects',
        ),
      });

      expect(await ears.fetch(VoiceModel.offered.first), isFalse);
      expect(ears.failure, contains('does not match'));
      expect(
        ears.fetching,
        isNull,
        reason: 'the bar goes away whatever happened',
      );
      ears.dispose();
    });

    test('whether there is one at all', () async {
      final Ears ears = Ears(channel: channel);
      platform(<String, Object?>{
        'model': <Object?, Object?>{'present': true, 'bytes': 59721011},
      });

      final ({bool present, int bytes}) held = await ears.model();
      expect(held.present, isTrue);
      expect(held.bytes, 59721011);
      ears.dispose();
    });
  });

  group('the language', () {
    test('is forced from the locale, never detected', () {
      expect(Ears.languageOf('en_IN'), 'en');
      expect(Ears.languageOf('hi-IN'), 'hi');
      expect(Ears.languageOf('bn'), 'bn');
      expect(
        Ears.languageOf(''),
        'en',
        reason: 'a phone with no locale still records',
      );
    });
  });

  group('a recording', () {
    test('runs from silence to a transcript', () async {
      final Ears ears = Ears(channel: channel);
      platform(<String, Object?>{
        'start': 'listening',
        'stop': '/tmp/take.wav',
        'transcribe': '  Conditional probability is the chance of one thing.  ',
      });

      expect(ears.state, Hearing.idle);
      await ears.start();
      expect(ears.state, Hearing.listening);

      await ears.stop(language: 'en');
      expect(ears.state, Hearing.heard);
      expect(ears.said, 'Conditional probability is the chance of one thing.');

      final MethodCall read = asked.last;
      expect(read.method, 'transcribe');
      expect(
        (read.arguments as Map<Object?, Object?>)['path'],
        '/tmp/take.wav',
      );
      expect((read.arguments as Map<Object?, Object?>)['language'], 'en');
      ears.dispose();
    });

    test(
      'that recorded nothing says so rather than saving an empty note',
      () async {
        final Ears ears = Ears(channel: channel);
        platform(<String, Object?>{'start': 'listening', 'stop': null});

        await ears.start();
        await ears.stop();

        expect(ears.state, Hearing.failed);
        expect(ears.failure, 'nothing was recorded');
        ears.dispose();
      },
    );

    test('that heard only silence says that instead', () async {
      final Ears ears = Ears(channel: channel);
      platform(<String, Object?>{
        'start': 'listening',
        'stop': '/tmp/take.wav',
        'transcribe': '   ',
      });

      await ears.start();
      await ears.stop();

      expect(ears.state, Hearing.failed);
      expect(ears.failure, 'nothing was said');
      ears.dispose();
    });

    test('a microphone that was not allowed is said in words', () async {
      final Ears ears = Ears(channel: channel);
      platform(<String, Object?>{
        'start': PlatformException(
          code: 'denied',
          message: 'the microphone was not allowed',
        ),
      });

      await ears.start();
      expect(ears.state, Hearing.failed);
      expect(ears.failure, 'the microphone was not allowed');
      ears.dispose();
    });

    test('stopping something that was never started does nothing', () async {
      final Ears ears = Ears(channel: channel);
      platform(<String, Object?>{'stop': '/tmp/take.wav'});

      await ears.stop();

      expect(ears.state, Hearing.idle);
      expect(
        asked,
        isEmpty,
        reason: 'no take, so nothing to ask the platform about',
      );
      ears.dispose();
    });
  });
}
