/// The reader's own rules through the real compiled core (ADR-0183): offered
/// for a tap, kept only on it, listed, searched for and taken away. Skipped
/// loudly without a host core.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/answers.dart';
import 'package:constellation/core/brain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'walk.dart' show hostCore, noHostCore;

void main() {
  late Directory dir;
  late Brain brain;
  final DateTime now = DateTime(2026, 11, 15, 10);

  setUp(() {
    if (!hostCore) return;
    dir = Directory.systemTemp.createTempSync('saekhi-rules');
    brain = Brain.open('${dir.path}/ops.jsonl');
  });

  tearDown(() {
    if (!hostCore) return;
    brain.close();
    dir.deleteSync(recursive: true);
  });

  test(
    'a rule is offered, kept on the tap, and taken away',
    () {
      final int before = brain.opCount;
      final Deed? offer = Deed.parse(brain.ruleWith('never study after 11', now));
      expect(offer?.said, 'Make it a rule? No study after 11:00 pm.');
      expect(brain.opCount, before, reason: 'offering writes nothing');

      brain.append(offer!.op);
      final List<RuleSaid> kept = RuleSaid.parseAll(brain.rules());
      expect(kept.single.plain, 'No study after 11:00 pm.');
      expect(kept.single.said, 'never study after 11');

      brain.dropRule(kept.single.id, at: now.add(const Duration(minutes: 1)));
      expect(RuleSaid.parseAll(brain.rules()), isEmpty);
      expect(brain.ruleWith('gym done', now), 'null');
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'a watch rule finds what was kept about it',
    () {
      brain.append(
        Deed.parse(
          brain.ruleWith('bring anything about the Infosys drive to Today', now),
        )!.op,
      );
      final Map<String, Object?> shared =
          jsonDecode(
                brain.keepShared(
                  'Infosys drive registration closes Friday https://campus.example/infosys-drive',
                  'Infosys drive',
                  now,
                ),
              )
              as Map<String, Object?>;
      brain.append(jsonEncode(shared['op']));
      final RuleSaid watch = RuleSaid.parseAll(brain.rules()).single;
      expect(watch.kind, 'watch');
      expect(watch.words, 'Infosys drive');
      final Found found = Found.parse(brain.search(watch.words!, limit: 3));
      expect(found.hits, isNotEmpty);
    },
    skip: hostCore ? false : noHostCore,
  );
}
