// Taps outside the app (ADR-0123) and reminders that ring when the reader
// said (ADR-0122, ADR-0124): what Android keeps is read back exactly or not at
// all, and every nudge carries to the phone whether it is exact, its task and
// where Later moves it.

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/inbox.dart';
import 'package:constellation/core/nudges.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a tap is read back whole, with the moment it was tapped', () {
    final InboxTap? done = InboxTap.parse(
      '{"kind":"task_done","task":"t-1","at_ms":1000,"later_ms":0}',
    );
    expect(done?.kind, 'task_done');
    expect(done?.task, 't-1');
    expect(done?.at.millisecondsSinceEpoch, 1000);
    expect(done?.later, isNull);

    final InboxTap? later = InboxTap.parse(
      '{"kind":"task_later","task":"t-1","at_ms":1000,"later_ms":3601000}',
    );
    expect(later?.later?.millisecondsSinceEpoch, 3601000);

    // A torn or foreign line is nothing, never a guess.
    expect(InboxTap.parse('{"kind":"task_done","task":'), isNull);
    expect(InboxTap.parse('{"kind":"task_done"}'), isNull);
    expect(InboxTap.parse('not json'), isNull);
  });

  test(
    'every nudge tells the phone if it is exact, its task and Later',
    () async {
      const MethodChannel channel = MethodChannel('constellation/nudges');
      final List<Object?> sent = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            if (call.method == 'set') sent.add(call.arguments);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final Nudges nudges = Nudges(channel: channel);
      final DayView day = DayView.parse(
        '{"said":null,"quiet":false,"minutes":30,"blocks":[],"nudges":['
        '{"kind":"task","at_ms":5000,"title":"Call Mum","said":"At the time you '
        'chose","task":"t-1","exact":true,"later_ms":3605000},'
        '{"kind":"study","at_ms":6000,"title":"Review","said":"Due today",'
        '"task":null,"exact":false,"later_ms":null}]}',
      );
      await nudges.set(day.nudges);

      final List<Object?> list = sent.single! as List<Object?>;
      final Map<Object?, Object?> task = list.first! as Map<Object?, Object?>;
      expect(task['kind'], 'task');
      expect(task['exact'], true);
      expect(task['task'], 't-1');
      expect(task['later_ms'], 3605000);
      final Map<Object?, Object?> study = list.last! as Map<Object?, Object?>;
      expect(study['exact'], false);
      expect(
        study['later_ms'],
        isNull,
        reason: 'the app\'s own nudges get no actions',
      );
    },
  );
}
