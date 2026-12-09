// Ring a test reminder (plan gap f): the test rides beside the core's own
// reminders on the same channel - kind `test`, exact, a minute out - and is
// handed over again with every later list until its minute has passed. The
// core's list is never dropped to make room for it.

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/nudges.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel('constellation/nudges');
  late List<List<Object?>> sent;
  int rang = 0;

  setUp(() {
    sent = <List<Object?>>[];
    rang = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'set') sent.add(call.arguments as List<Object?>);
          if (call.method == 'rang') return rang;
          return null;
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  final DateTime later = DateTime.now().add(const Duration(hours: 3));
  final Nudge essay = Nudge(
    at: later,
    title: 'Essay',
    said: 'At the time you set',
    task: 't1',
    exact: true,
  );

  String kinds(List<Object?> list) => <String>[
    for (final Object? n in list)
      (n! as Map<Object?, Object?>)['kind']! as String,
  ].join(',');

  test('before the core\'s list is handed over, no test is set', () async {
    // Android replaces every alarm with each list: a test sent first, on a
    // safe start, would take the reader's own reminders away.
    final Nudges nudges = Nudges(channel: channel);
    expect(await nudges.ringTest(DateTime.now()), isNull);
    expect(sent, isEmpty);
  });

  test(
    'the test is set beside the core\'s list, a minute out, exact',
    () async {
      final Nudges nudges = Nudges(channel: channel);
      await nudges.set(<Nudge>[essay]);
      final DateTime now = DateTime.now();
      final DateTime? at = await nudges.ringTest(now);
      expect(at, now.add(const Duration(minutes: 1)));
      expect(kinds(sent.last), 'task,test');
      final Map<Object?, Object?> test = sent.last[1]! as Map<Object?, Object?>;
      expect(test['at_ms'], at!.millisecondsSinceEpoch);
      expect(test['exact'], isTrue);
      expect(test['task'], isNull, reason: 'no Done or Later on a test');
    },
  );

  test('a new list from the core keeps the test until its minute', () async {
    final Nudges nudges = Nudges(channel: channel);
    await nudges.set(const <Nudge>[]);
    await nudges.ringTest(DateTime.now());
    await nudges.set(<Nudge>[essay]);
    expect(kinds(sent.last), 'task,test');
  });

  test('once its minute has passed the core\'s list goes alone', () async {
    final Nudges nudges = Nudges(channel: channel);
    await nudges.set(const <Nudge>[]);
    await nudges.ringTest(DateTime.now().subtract(const Duration(minutes: 5)));
    await nudges.set(<Nudge>[essay]);
    expect(kinds(sent.last), 'task');
  });

  test('when it rang is read from the phone, and none reads as null', () async {
    final Nudges nudges = Nudges(channel: channel);
    expect(await nudges.testRang(), isNull);
    rang = DateTime(2026, 12, 8, 10, 41).millisecondsSinceEpoch;
    expect(await nudges.testRang(), DateTime(2026, 12, 8, 10, 41));
  });
}
