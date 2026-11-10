/// Noticing what the reader made elsewhere on the phone (ADR-0080).
///
/// Everything asserted here is a promise that a bug would make **silently**
/// false. Nothing in this feature crashes when it goes wrong; it either reads
/// something it was not allowed to read, or quietly stops reading something it
/// was, and neither shows up on a screen.
///
/// 1. **Nothing is read without a grant.** `copied` is the one call that
///    touches the clipboard, and it must refuse before it reaches the channel
///    when the platform cannot do it at all.
/// 2. **The two sources are separate grants.** Saying yes to screenshots must
///    never say yes to the clipboard — they are different intrusions and one of
///    them sees what people paste.
/// 3. **The same paste is not offered twice**, because a feature that asks
///    about the same paragraph every time the app opens is a feature people
///    turn off.
/// 4. **What a phone cannot do is not drawn**, rather than drawn and disabled.
///    iOS has no screenshot API at all, so an iPhone must not show that switch.
/// 5. **A permission the reader revoked in settings is said out loud**, because
///    the alternative is a switch that reads On over a feature doing nothing.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/catching.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('constellation/catching');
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

  /// An Android-shaped host: both sources possible, both permissions held.
  Catching android() {
    platform(<String, Object?>{
      'able': <String, Object?>{'screenshot': true, 'clipboard': true},
      'permitted': true,
    });
    return Catching(channel: channel);
  }

  group('what the phone can do', () {
    test(
      'a host with no channel leaves everything off and does not throw',
      () async {
        platform(<String, Object?>{'able': PlatformException(code: 'no-host')});
        final Catching c = Catching(channel: channel);
        await c.look();

        expect(c.can.screenshot, isFalse);
        expect(c.can.clipboard, isFalse);
        expect(
          c.permitted[Catch.screenshot],
          isFalse,
          reason: 'a phone that cannot be asked has not granted anything',
        );
      },
    );

    test('iOS can read the clipboard and can never see a screenshot', () async {
      // Not a restriction and not a permission that could be granted: Apple
      // ships no API by which an app learns a screenshot was taken outside
      // itself. The settings screen draws what this says and nothing else.
      platform(<String, Object?>{
        'able': <String, Object?>{'screenshot': false, 'clipboard': true},
        'permitted': true,
      });
      final Catching c = Catching(channel: channel);
      await c.look();

      expect(c.can.screenshot, isFalse);
      expect(c.can.clipboard, isTrue);
    });

    test(
      'a permission revoked in settings is reported, not remembered',
      () async {
        platform(<String, Object?>{
          'able': <String, Object?>{'screenshot': true, 'clipboard': true},
          'permitted': false,
        });
        final Catching c = Catching(channel: channel);
        await c.look();

        expect(
          c.permitted[Catch.screenshot],
          isFalse,
          reason: 'the phone is asked every look, so a revoke shows up',
        );
        expect(
          c.can.screenshot,
          isTrue,
          reason: 'capable and permitted are different questions',
        );
      },
    );
  });

  group('the clipboard', () {
    test('is not read at all on a phone that cannot', () async {
      platform(<String, Object?>{
        'able': <String, Object?>{'screenshot': false, 'clipboard': false},
      });
      final Catching c = Catching(channel: channel);
      await c.look();
      asked.clear();

      expect(await c.copied(), isNull);
      expect(
        asked,
        isEmpty,
        reason: 'the channel is not even reached — nothing is read',
      );
    });

    test('offers text once, and never the same text twice', () async {
      final Catching c = android();
      await c.look();
      answers['copied'] = '  Bayes theorem is about updating.  ';

      expect(await c.copied(), 'Bayes theorem is about updating.');
      expect(
        await c.copied(),
        isNull,
        reason: 'asking again on the next resume must not re-offer it',
      );
    });

    test('a new copy after an old one is offered', () async {
      final Catching c = android();
      await c.look();

      answers['copied'] = 'first';
      expect(await c.copied(), 'first');
      answers['copied'] = 'second';
      expect(await c.copied(), 'second');
    });

    test('blank and empty are nothing, not an offer', () async {
      final Catching c = android();
      await c.look();

      answers['copied'] = '   \n  ';
      expect(await c.copied(), isNull);
      answers['copied'] = null;
      expect(await c.copied(), isNull);
    });

    test('turning it off and on again offers the same text afresh', () async {
      // Deliberate: switching a source off and back on is a reader asking to
      // be shown things again, not a reader who wants silence about what is
      // already on their clipboard.
      final Catching c = android();
      await c.look();
      answers['copied'] = 'the same paragraph';

      expect(await c.copied(), 'the same paragraph');
      expect(await c.copied(), isNull);
      c.forgetLastOffered();
      expect(await c.copied(), 'the same paragraph');
    });
  });

  group('the watcher', () {
    test('is not started for a source this phone cannot do', () async {
      platform(<String, Object?>{
        'able': <String, Object?>{'screenshot': false, 'clipboard': true},
        'permitted': true,
      });
      final Catching c = Catching(channel: channel);
      await c.look();
      asked.clear();

      await c.watch(Catch.screenshot, on: true);
      expect(asked, isEmpty, reason: 'there is nothing on iOS to start');

      await c.watch(Catch.clipboard, on: true);
      expect(asked.single.method, 'watch');
    });

    test(
      'carries the source and the answer, so one grant cannot widen',
      () async {
        final Catching c = android();
        await c.look();
        asked.clear();

        await c.watch(Catch.screenshot, on: true);
        expect(asked.single.arguments, <String, Object?>{
          'source': 'screenshot',
          'on': true,
        });
      },
    );
  });

  group('asking the phone', () {
    test(
      'a refused dialog leaves the source unpermitted, not unasked',
      () async {
        final Catching c = android();
        await c.look();
        answers['ask'] = false;

        expect(await c.ask(Catch.screenshot), isFalse);
        expect(c.permitted[Catch.screenshot], isFalse);
      },
    );

    test('a source this phone cannot do is never asked about', () async {
      platform(<String, Object?>{
        'able': <String, Object?>{'screenshot': false, 'clipboard': true},
        'permitted': true,
      });
      final Catching c = Catching(channel: channel);
      await c.look();
      asked.clear();

      expect(await c.ask(Catch.screenshot), isFalse);
      expect(asked, isEmpty, reason: 'no dialog for a thing that cannot exist');
    });
  });

  group('the grant, as the core answers it', () {
    test('absent is no for both, and answered is a separate fact', () {
      // The shape a fresh log produces. **Never `!= false`** on the way in:
      // these are consents, so a key an older core did not send has to read as
      // not granted.
      final CatchingView none = CatchingView.parse('{}');

      expect(none.screenshot, isFalse);
      expect(none.clipboard, isFalse);
      expect(
        none.screenshotAnswered,
        isFalse,
        reason: 'never asked and said no are different screens',
      );
      expect(none.any, isFalse);
    });

    test('one source granted does not grant the other', () {
      final CatchingView one = CatchingView.parse(
        '{"screenshot":true,"screenshot_answered":true,'
        '"clipboard":false,"clipboard_answered":true}',
      );

      expect(one.granted(Catch.screenshot), isTrue);
      expect(
        one.granted(Catch.clipboard),
        isFalse,
        reason: 'the photo library and what people paste are not one decision',
      );
      expect(one.any, isTrue);
    });
  });
}
