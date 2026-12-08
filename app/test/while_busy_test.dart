/// *While you were busy* (ADR-0182): the core's digest drawn on Today, a
/// reply sent only on a tap, and Done deleting what was caught. Built from
/// the shape `brain_messages_with` sends.
library;

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/messages.dart';
import 'package:constellation/design/skin.dart';
import 'package:constellation/design/tokens.dart';
import 'package:constellation/screens/while_busy.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const String _digest =
    '{"said":"2 people wrote while you were busy. Mom was told you\'d reply later.",'
    '"rows":[{"who":"Riya","app":"WhatsApp","said":"Can you send me the lab report by Friday?",'
    '"at_ms":1793775600000,"kind":"request","done":"waiting",'
    '"replies":["Sure, I\'ll send it."],"task":"Send the lab report"},'
    '{"who":"Mom","app":"WhatsApp","said":"Call me when free","at_ms":1793775000000,'
    '"kind":"note","done":"replied","replies":["Will call soon."],"task":null}]}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel('constellation/messages');
  late List<MethodCall> calls;

  setUp(() {
    calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          return switch (call.method) {
            'reply' => true,
            'clear' => true,
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'a build without the listener or SMS says so, and nothing else changes',
    () async {
      // **The test APK handed over by hand** has no notification listener:
      // Play Protect in India will not install a sideloaded app that declares
      // one (src/sideload/AndroidManifest.xml). Settings then offers nothing
      // to switch on, which it can only know from the phone's answer here.
      // Since 8 Dec 2026 it leaves SEND_SMS out too, so *Send texts for me*
      // offers no switch either.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            calls.add(call);
            return switch (call.method) {
              'listener' => false,
              'texts' => false,
              'access' => false,
              'people' => '[]',
              _ => null,
            };
          });
      final Messaging bare = Messaging(android: true);
      await bare.look();
      expect(bare.listener, isFalse);
      expect(bare.texts, isFalse);
      expect(bare.smsReady, isFalse);
      expect(bare.access, isFalse);
      expect(
        calls.map((MethodCall c) => c.method),
        isNot(contains('openAccess')),
      );

      // A phone side that cannot answer the question is the whole app, as
      // every build before this one was.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async => null);
      final Messaging older = Messaging(android: true);
      await older.look();
      expect(older.listener, isTrue);
      expect(older.texts, isTrue);
    },
  );

  test("the core's digest parses, and anything else is none", () {
    final BusyDigest d = BusyDigest.parse(_digest)!;
    expect(d.rows.first.kind, 'request');
    expect(d.rows.first.task, 'Send the lab report');
    expect(d.rows.last.done, 'replied');
    expect(BusyDigest.parse('null'), isNull);
    expect(BusyDigest.parse('{"said":"","rows":[]}'), isNull);
  });

  test(
    'a person on the list is found by their name as written, not a part of it',
    () {
      final Messaging m = Messaging(channel: channel)
        ..people = Picked.parseAll(
          '[{"name":"Riya Sharma","number":"98765 43210"}]',
        );
      expect(m.named('riya sharma')?.number, '98765 43210');
      expect(m.named('Riya'), isNull);
      expect(m.named(''), isNull);
      expect(Picked.parseAll('[]'), isEmpty);
    },
  );

  testWidgets(
    'the digest shows who wrote and what was done; a reply goes only on a tap',
    (WidgetTester tester) async {
      final Messaging m = Messaging(channel: channel)
        ..digest = BusyDigest.parse(_digest);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Skin(
            palette: Palette.light,
            child: SingleChildScrollView(child: WhileBusy(messaging: m)),
          ),
        ),
      );
      // The section's name is the sheet's (*Needs you*); the rows start with
      // the core's sentence.
      const String said =
          "2 people wrote while you were busy. Mom was told you'd reply later.";
      expect(find.text(said), findsOneWidget);
      expect(find.text("Told you'd reply later."), findsOneWidget);
      expect(
        calls.where((MethodCall c) => c.method == 'reply'),
        isEmpty,
        reason: 'nothing without a tap',
      );

      await tester.tap(find.text("Sure, I'll send it."));
      await tester.pump();
      final MethodCall reply = calls.firstWhere(
        (MethodCall c) => c.method == 'reply',
      );
      expect(reply.arguments, <String, Object?>{
        'who': 'Riya',
        'words': "Sure, I'll send it.",
      });

      await tester.tap(find.text('Done'));
      await tester.pump();
      expect(calls.any((MethodCall c) => c.method == 'clear'), isTrue);
      expect(find.text(said), findsNothing);
    },
  );

  testWidgets(
    'Reply later is gone for someone already on Today, whatever was rebuilt',
    (WidgetTester tester) async {
      // ADR-0194: the core's open tasks say who is waiting. A flag in the
      // card's own state was lost on the way back to Needs you, and a second
      // tap put the same person on Today twice.
      final Messaging m = Messaging(channel: channel)
        ..digest = BusyDigest.parse(_digest);
      final TasksView waiting = TasksView.parse(
        '{"open":[{"task":"t1","title":"Get back to Riya","done":false,'
        '"reply":{"person":"Riya","app":"WhatsApp","via":"busy"}}],"done":[]}',
      );
      Future<void> show(List<TaskRow> open) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Skin(
            palette: Palette.light,
            child: SingleChildScrollView(
              child: WhileBusy(messaging: m, open: open),
            ),
          ),
        ),
      );
      await show(const <TaskRow>[]);
      expect(find.text('Reply later'), findsNWidgets(2), reason: 'Riya, Mom');
      await show(waiting.open);
      expect(
        find.text('Reply later'),
        findsOneWidget,
        reason: 'Mom only: Riya is already on Today',
      );
    },
  );
}
