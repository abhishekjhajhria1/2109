// This phone's key, its pins, and the addresses a code may carry (ADR-0069).
//
// The sealing and the arithmetic are the core's and are tested there. These are
// the parts that live on this side because they are about a file and a network
// interface, and both of them fail quietly when they are wrong: a code pointing
// at an address nothing can reach, and a key that changes on every launch and
// silently un-pairs every browser.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:constellation/core/link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only an address a local network hands out can be in a code', () {
    for (final String near in <String>[
      '192.168.1.20',
      '10.0.0.2',
      '172.16.5.5',
      '172.31.255.254',
      '169.254.3.4',
    ]) {
      expect(isPrivateV4(near), isTrue, reason: near);
    }

    for (final String far in <String>[
      '8.8.8.8',
      '172.15.0.1',
      '172.32.0.1',
      '1.2.3',
      '256.1.1.1',
      'fe80::1',
      '',
    ]) {
      expect(isPrivateV4(far), isFalse, reason: far);
    }
  });

  test('the key is made once, and pins survive a restart', () async {
    final Directory dir = await Directory.systemTemp.createTemp('link');
    addTearDown(() => dir.delete(recursive: true));
    final File file = File('${dir.path}${Platform.pathSeparator}link.json');

    final LinkKeeper first = LinkKeeper(file, random: Random(3))..load();
    expect(first.secret.length, 64, reason: '32 bytes as hex');
    first.pin(
      PairedBrowser(
        public: 'aa',
        name: 'Chrome',
        at: DateTime.fromMillisecondsSinceEpoch(5),
      ),
    );

    final LinkKeeper again = LinkKeeper(file, random: Random(99))..load();
    expect(
      again.secret,
      first.secret,
      reason: 'a new key would un-pair everything',
    );
    expect(again.knows('aa'), isTrue);
    expect(again.knows('bb'), isFalse);

    again.forget('aa');
    final LinkKeeper third = LinkKeeper(file)..load();
    expect(
      third.knows('aa'),
      isFalse,
      reason: 'forgetting outlives the run too',
    );
    expect(third.secret, first.secret);
  });

  test('pinning the same browser twice leaves one of it', () async {
    final Directory dir = await Directory.systemTemp.createTemp('link');
    addTearDown(() => dir.delete(recursive: true));
    final LinkKeeper keeper = LinkKeeper(
      File('${dir.path}${Platform.pathSeparator}link.json'),
    )..load();

    final DateTime at = DateTime.fromMillisecondsSinceEpoch(5);
    keeper.pin(PairedBrowser(public: 'aa', name: 'Chrome', at: at));
    keeper.pin(PairedBrowser(public: 'aa', name: 'Chrome again', at: at));

    expect(keeper.paired.length, 1);
    expect(keeper.paired.first.name, 'Chrome again');
  });

  test(
    'a file that will not read starts a new key rather than refusing to open',
    () async {
      final Directory dir = await Directory.systemTemp.createTemp('link');
      addTearDown(() => dir.delete(recursive: true));
      final File file = File('${dir.path}${Platform.pathSeparator}link.json');
      file.writeAsStringSync('not json at all');

      final LinkKeeper keeper = LinkKeeper(file)..load();

      expect(keeper.secret.length, 64);
      expect(keeper.paired, isEmpty);
      // And it wrote the new key, so the next launch keeps this one.
      final Map<String, dynamic> held =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      expect(held['secret'], keeper.secret);
    },
  );
}
