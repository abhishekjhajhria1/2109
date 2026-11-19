/// Messages while busy, through the real compiled core (ADR-0182): the three
/// C functions with their real signatures. Skipped loudly without a host core.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/brain.dart';
import 'package:constellation/core/messages.dart';
import 'package:flutter_test/flutter_test.dart';

import 'walk.dart' show hostCore, noHostCore;

void main() {
  late Directory dir;
  late Brain brain;
  final DateTime now = DateTime(2026, 11, 15, 10);

  setUp(() {
    if (!hostCore) return;
    dir = Directory.systemTemp.createTempSync('saekhi-busy');
    brain = Brain.open('${dir.path}/ops.jsonl');
  });

  tearDown(() {
    if (!hostCore) return;
    brain.close();
    dir.deleteSync(recursive: true);
  });

  test('replies need the messages read, and each yes is the log\'s', () {
    Map<String, Object?> signals() => jsonDecode(brain.signals()) as Map<String, Object?>;
    brain.allowActing('busy_replies', true, at: now);
    expect(signals()['busy_replies'], false, reason: 'not without reading');
    brain.allowSignal('messages', true, at: now);
    expect(signals()['busy_replies'], true);
    brain.allowActing('send_sms', true, at: now);
    expect(signals()['send_sms'], true);
  }, skip: hostCore ? false : noHostCore);

  test('busy stretches come back in the reader\'s words', () {
    final Map<String, Object?> busy =
        jsonDecode(brain.busyWith(now, '{}', 'Busy till {until}')) as Map<String, Object?>;
    expect(busy['windows'], isA<List<Object?>>());
    expect(busy['open'], "Can't reply right now. I'll get back to you soon.");
  }, skip: hostCore ? false : noHostCore);

  test('what was caught becomes the digest', () {
    final String caught = jsonEncode(<Object?>[
      <String, Object?>{
        'who': 'Riya',
        'app': 'WhatsApp',
        'text': 'Can you send me the lab report by Friday?',
        'at_ms': now.millisecondsSinceEpoch,
        'replied': false,
      },
    ]);
    final BusyDigest? d = BusyDigest.parse(brain.messagesWith(now, caught));
    expect(d?.said, '1 person wrote while you were busy.');
    expect(d?.rows.single.kind, 'request');
    expect(BusyDigest.parse(brain.messagesWith(now, '[]')), isNull);
  }, skip: hostCore ? false : noHostCore);
}
