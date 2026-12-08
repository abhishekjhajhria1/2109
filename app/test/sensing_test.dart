/// How often the phone is asked again on coming back (ADR-0200): each source
/// when it is due, and every pass shared.
library;

import 'dart:async';

import 'package:constellation/core/sensing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Freshness', () {
    final DateTime t = DateTime(2026, 12, 8, 9);
    const Duration five = Duration(minutes: 5);

    test('a source never asked is due', () {
      expect(Freshness().due('health', five, t), isTrue);
    });

    test('a source asked a minute ago is not, and five minutes later is', () {
      final Freshness f = Freshness()..asked('health', t);
      expect(f.due('health', five, t.add(const Duration(minutes: 1))), isFalse);
      expect(f.due('health', five, t.add(five)), isTrue);
    });

    test('each source keeps its own time', () {
      final Freshness f = Freshness()..asked('screen', t);
      expect(f.due('screen', five, t), isFalse);
      expect(f.due('health', five, t), isTrue);
    });

    test('forgetting makes every source due at once', () {
      final Freshness f = Freshness()
        ..asked('screen', t)
        ..asked('health', t);
      f.forget();
      expect(f.due('screen', five, t), isTrue);
      expect(f.due('health', five, t), isTrue);
    });
  });

  group('OnePass', () {
    test('two callers at once share one pass, not two', () async {
      final List<bool> runs = <bool>[];
      final Completer<void> gate = Completer<void>();
      final OnePass pass = OnePass(({required bool fresh}) async {
        runs.add(fresh);
        await gate.future;
      });
      // What coming back does: the plan's pass and the connectors' refresh.
      final Future<void> a = pass(fresh: false);
      final Future<void> b = pass(fresh: false);
      expect(pass.running, isTrue);
      gate.complete();
      await Future.wait(<Future<void>>[a, b]);
      expect(runs, <bool>[false]);
      expect(pass.running, isFalse);
    });

    test(
      'a fresh ask during a quick pass gets one fresh pass after it',
      () async {
        final List<bool> runs = <bool>[];
        Completer<void> gate = Completer<void>();
        final OnePass pass = OnePass(({required bool fresh}) async {
          runs.add(fresh);
          await gate.future;
        });
        final Future<void> quick = pass(fresh: false);
        // A screen that just changed a grant, twice over.
        final Future<void> fresh1 = pass(fresh: true);
        final Future<void> fresh2 = pass(fresh: true);
        final Completer<void> first = gate;
        gate = Completer<void>();
        first.complete();
        await Future<void>.delayed(Duration.zero);
        gate.complete();
        await Future.wait(<Future<void>>[quick, fresh1, fresh2]);
        expect(runs, <bool>[false, true], reason: 'one fresh pass, not two');
      },
    );

    test('after a pass ends, the next ask starts a new one', () async {
      int runs = 0;
      final OnePass pass = OnePass(({required bool fresh}) async => runs++);
      await pass(fresh: false);
      await pass(fresh: false);
      expect(runs, 2);
    });

    test('a pass that throws leaves the next ask free to run', () async {
      int runs = 0;
      final OnePass pass = OnePass(({required bool fresh}) async {
        runs++;
        if (runs == 1) throw StateError('the phone said no');
      });
      await expectLater(pass(fresh: false), throwsStateError);
      expect(pass.running, isFalse);
      await pass(fresh: false);
      expect(runs, 2);
    });
  });
}
