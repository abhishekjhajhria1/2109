/// The core's own isolate (ADR-0199), driven for real: a second isolate
/// borrowing the handle by address, through the real compiled core, while
/// this one writes. Widget tests never see it - the host reads inline under
/// `flutter test` - so this is where it is proven. Skipped loudly without a
/// host core.
library;

import 'dart:io';

import 'package:constellation/core/brain.dart';
import 'package:constellation/core/worker.dart';
import 'package:flutter_test/flutter_test.dart';

import 'walk.dart' show hostCore, noHostCore;

void main() {
  late Directory dir;
  late Brain brain;
  final DateTime now = DateTime(2026, 12, 8, 10);

  setUp(() {
    if (!hostCore) return;
    dir = Directory.systemTemp.createTempSync('saekhi-worker');
    brain = Brain.open('${dir.path}/ops.jsonl');
    for (int i = 0; i < 5; i++) {
      brain.setTask(title: 'Before $i', at: now);
    }
  });

  tearDown(() {
    if (!hostCore) return;
    brain.close();
    dir.deleteSync(recursive: true);
  });

  ReadAsk asking() =>
      ReadAsk(address: brain.address, now: now, phone: '{}', kept: '');

  test(
    'the core\'s isolate reads exactly what this one would',
    () async {
      final CoreWorker worker = await CoreWorker.start();
      addTearDown(worker.stop);
      final Reading here = readAll(brain, asking());
      final Reading? there = await worker.read(asking());
      expect(there, isNotNull, reason: 'the read failed on the other isolate');
      expect(there!.whole, isTrue);
      expect(there.opsAfter, 5);
      expect(there.watching, here.watching);
      expect(there.answers.keys, here.answers.keys);
      for (final String call in here.answers.keys) {
        expect(there.answers[call], here.answers[call], reason: call);
      }
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'writes made mid-read land whole, and the read says it was torn',
    () async {
      final CoreWorker worker = await CoreWorker.start();
      addTearDown(worker.stop);
      int torn = 0;
      for (int round = 0; round < 6; round++) {
        final Future<Reading?> reading = worker.read(asking());
        // Synchronous writes on this isolate, each through the gate, while
        // the other reads through it too.
        for (int i = 0; i < 20; i++) {
          brain.setTask(title: 'During $round.$i', at: now);
        }
        final Reading? r = await reading;
        expect(
          r,
          isNotNull,
          reason: 'round $round failed on the other isolate',
        );
        if (!r!.whole) torn++;
        // Whatever it read, it read the log at a size that existed.
        expect(
          r.opsBefore,
          inInclusiveRange(5 + round * 20, 5 + round * 20 + 20),
        );
        expect(r.opsAfter, greaterThanOrEqualTo(r.opsBefore));
      }
      expect(brain.opCount, 5 + 6 * 20, reason: 'a write was lost');
      // A quiet read after the writes is whole and sees all of them.
      final Reading? after = await worker.read(asking());
      expect(after!.whole, isTrue);
      expect(after.opsAfter, 125);
      // Not asserted, since scheduling decides it: how often a read met a write.
      // ignore: avoid_print
      print('$torn of 6 reads met a write and would be read again');
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'a refit runs on the core\'s isolate and answers as it would here',
    () async {
      final CoreWorker worker = await CoreWorker.start();
      addTearDown(worker.stop);
      // Five tasks and no reviews: nothing to fit, so both answer the JSON
      // null - the ordinary answer, not a failure.
      final String here = brain.refit();
      final Future<String?> there = worker.fit(brain.address, all: false);
      expect(worker.busy, isTrue, reason: 'a refit in flight holds the handle');
      expect(await there, here);
      expect(worker.busy, isFalse);
      expect(await worker.fit(brain.address, all: true), brain.refitAll());
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'a borrowed handle is never freed by its borrower',
    () {
      Brain.borrow(brain.address).close();
      expect(brain.opCount, 5, reason: 'the handle was freed by a borrower');
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'a stopped isolate answers nothing rather than hanging',
    () async {
      final CoreWorker worker = await CoreWorker.start();
      worker.stop();
      expect(await worker.read(asking()), isNull);
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'the host reads inline under flutter test, and off-thread otherwise',
    () {
      expect(
        offThreadAllowed(const <String, String>{'FLUTTER_TEST': 'true'}),
        isFalse,
      );
      expect(offThreadAllowed(const <String, String>{}), isTrue);
    },
  );
}
