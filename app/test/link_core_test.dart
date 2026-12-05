/// Two of the reader's apps over a real socket, through the real compiled
/// core (ADR-0069, link v2): pairing by code and six digits, catching up both
/// ways, and what a closed listener, a v1 caller and a switch that reads or
/// acts do. Skipped loudly without a host core - and a skip is not a pass:
/// `cargo build -p brain-ffi`, then run with `LD_LIBRARY_PATH` at
/// `target/debug`.
///
/// Two `Brain`s, two logs in two folders, one listener on loopback - which
/// the core rightly never picks for a code, so the listener is handed it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/brain.dart';
import 'package:constellation/core/link.dart';
import 'package:flutter_test/flutter_test.dart';

import 'walk.dart' show hostCore, noHostCore;

/// One of the two apps: its folder, its core, its key and pins.
class _App {
  _App(String name)
    : dir = Directory.systemTemp.createTempSync('saekhi-link-$name') {
    brain = Brain.open('${dir.path}/ops.jsonl');
    keeper = LinkKeeper(File('${dir.path}/link.json'), kind: 'phone')..load();
    caller = LinkCaller(keeper: keeper, brain: brain);
  }

  final Directory dir;
  late final Brain brain;
  late final LinkKeeper keeper;
  late final LinkCaller caller;
  LinkListener? listener;

  String get public =>
      (jsonDecode(brain.linkPublic(keeper.secret))
              as Map<String, dynamic>)['public']
          as String;

  /// Listens on loopback, ready to pair.
  Future<LinkListener> listen() async {
    final LinkListener l = LinkListener(
      keeper: keeper,
      brain: brain,
      address: () async => '127.0.0.1',
    );
    await l.start();
    listener = l;
    return l;
  }

  /// The ids in the log on disk - what the core wrote through, not what it
  /// holds in memory.
  Set<String> ids() => <String>{
    for (final String line in File('${dir.path}/ops.jsonl').readAsLinesSync())
      if (line.trim().isNotEmpty)
        if ((jsonDecode(line) as Map<String, dynamic>)['id']
            case final String id)
          id,
  };

  /// The kinds of op in the log on disk.
  List<String> kinds() => <String>[
    for (final String line in File('${dir.path}/ops.jsonl').readAsLinesSync())
      if (line.trim().isNotEmpty) _kindOf(jsonDecode(line)),
  ];

  Future<void> close() async {
    caller.stop();
    await listener?.stop();
    brain.close();
    dir.deleteSync(recursive: true);
  }
}

/// An op's kind as the log writes it: `{"kind": {"op": "signal_allowed", ..}}`.
String _kindOf(Object? op) {
  if (op is! Map<String, dynamic>) return '';
  final Object? kind = op['kind'];
  if (kind is! Map<String, dynamic>) return '';
  final Object? named = kind['op'];
  return named is String ? named : '';
}

void main() {
  final DateTime now = DateTime(2026, 12, 5, 10);
  late _App phone;
  late _App other;

  setUp(() {
    if (!hostCore) return;
    phone = _App('phone');
    other = _App('other');
  });

  tearDown(() async {
    if (!hostCore) return;
    await other.close();
    await phone.close();
  });

  /// Pairs [other] (typing the code) with [phone] (showing it), with both
  /// readers saying the digits match - the phone's first, so the first
  /// catch-up is let in.
  Future<Reach> pair() async {
    final LinkListener listening = await phone.listen();
    listening.pairing = true;
    final Joining joining = await other.caller.join(listening.state.code!);
    expect(listening.state.digits, joining.digits);
    listening.confirm();
    return other.caller.confirm(joining);
  }

  test(
    'the core picks the address: a hotspot before Wi-Fi, never the carrier',
    () async {
      Future<String?> from(List<LinkInterface> found) =>
          lanAddress(phone.brain, interfaces: () async => found);

      expect(
        await from(<LinkInterface>[
          (name: 'rmnet_data0', address: '10.42.17.9'),
          (name: 'wlan0', address: '192.168.1.20'),
          (name: 'wlan0', address: 'fe80::1c2e:aa'),
          (name: 'swlan0', address: '192.168.43.1'),
          (name: 'lo', address: '127.0.0.1'),
        ]),
        '192.168.43.1',
      );
      expect(
        await from(<LinkInterface>[
          (name: 'rmnet0', address: '10.0.0.5'),
          (name: 'tun0', address: '10.8.0.2'),
        ]),
        isNull,
        reason: 'a carrier or a VPN is not somewhere another device can reach',
      );
      expect(
        await lanAddress(
          phone.brain,
          interfaces: () async => throw const SocketException('refused'),
        ),
        isNull,
      );
    },
    skip: hostCore ? false : noHostCore,
  );

  test(
    'two apps pair by code and digits, and end up holding the same ops',
    () async {
      phone.brain.noteMood('good', at: now);
      phone.brain.setTask(title: 'Lab report', at: now);
      // A switch that reads or acts stays where it was turned on.
      phone.brain.allowSignal('messages', true, at: now);
      other.brain.setTask(title: 'Gym at six', at: now);
      other.brain.noteMood('low', at: now);

      final Set<String> phoneBefore = phone.ids();
      final Set<String> otherBefore = other.ids();
      expect(phoneBefore.intersection(otherBefore), isEmpty);

      final LinkListener listening = await phone.listen();
      expect(listening.listening, isTrue);
      // Nobody is looking at the code yet: nothing may ask.
      await expectLater(
        other.caller.join(listening.state.code!),
        throwsA(
          isA<LinkTrouble>().having(
            (LinkTrouble t) => t.said,
            'said',
            contains('not showing its code'),
          ),
        ),
      );

      listening.pairing = true;
      final Joining joining = await other.caller.join(listening.state.code!);
      expect(joining.kind, 'phone');
      expect(joining.isApp, isTrue);
      expect(joining.host, '127.0.0.1');
      expect(joining.digits, matches(RegExp(r'^\d{3} \d{3}$')));
      // Both screens show the same six digits, and both know it is an app.
      expect(listening.state.digits, joining.digits);
      expect(listening.state.askingKind, 'phone');
      expect(listening.state.askingIsApp, isTrue);
      expect(
        other.keeper.peers,
        isEmpty,
        reason: 'nothing pinned before They match',
      );
      expect(phone.keeper.peers, isEmpty);

      // This reader says They match first. The phone has not, so the first
      // catch-up is refused, says why, and moves no cursor.
      final Reach early = await other.caller.confirm(joining);
      expect(early.reached, isFalse);
      expect(early.said, contains('tap They match'));
      final Peer waiting = other.keeper.peer(phone.public)!;
      expect(waiting.mineAfter, 0);
      expect(waiting.theirsAfter, 0);
      expect(waiting.why, contains('tap They match'));
      expect(other.ids(), otherBefore, reason: 'nothing came across');

      listening.confirm();
      expect(phone.keeper.mayExchange(other.public), isTrue);
      expect(phone.keeper.peer(other.public)?.kind, 'phone');

      final Reach reach = await other.caller.catchUp(phone.public);
      expect(reach.reached, isTrue, reason: reach.said);
      expect(reach.said, isNull);
      expect(reach.sent, greaterThan(0));
      expect(reach.took, greaterThan(0));

      // The same ops on both, on disk - but for the switch, which stayed home.
      final Set<String> switchIds = phoneBefore.difference(other.ids());
      expect(switchIds.length, 1, reason: 'only the messages switch stays');
      expect(phone.kinds(), contains('signal_allowed'));
      expect(other.kinds(), isNot(contains('signal_allowed')));
      expect(phone.ids(), other.ids().union(switchIds));
      expect(phone.ids(), containsAll(otherBefore));
      expect(other.ids(), containsAll(phoneBefore.difference(switchIds)));

      // Both cursors are saved, and survive a restart.
      final Peer saved = (LinkKeeper(
        File('${other.dir.path}/link.json'),
      )..load()).peer(phone.public)!;
      expect(saved.mineAfter, greaterThan(0));
      expect(saved.theirsAfter, greaterThan(0));
      expect(saved.reachedAt, isNotNull);
      expect(saved.why, isNull);

      // And a second catch-up has nothing to carry either way.
      final Reach again = await other.caller.catchUp(phone.public);
      expect(again.reached, isTrue, reason: again.said);
      expect(again.sent, 0);
      expect(again.took, 0);

      // What is written on either side afterwards crosses the next time.
      final String later = phone.brain.setTask(title: 'Call home', at: now);
      final Reach third = await other.caller.catchUp(phone.public);
      expect(third.took, greaterThan(0), reason: third.said);
      expect(phone.ids(), other.ids().union(switchIds));
      expect(later, isNotEmpty);
    },
    skip: hostCore ? false : noHostCore,
  );

  test('a closed listener moves no cursor', () async {
    phone.brain.setTask(title: 'Lab report', at: now);
    other.brain.noteMood('good', at: now);
    final Reach first = await pair();
    expect(first.reached, isTrue, reason: first.said);
    Peer saved() => (LinkKeeper(
      File('${other.dir.path}/link.json'),
    )..load()).peer(phone.public)!;
    final Peer before = saved();
    expect(before.mineAfter, greaterThan(0));
    expect(before.theirsAfter, greaterThan(0));

    other.brain.noteMood('okay', at: now);
    await phone.listener!.stop();

    final Reach missed = await other.caller.catchUp(phone.public);
    expect(missed.reached, isFalse);
    expect(missed.said, startsWith('Could not reach the phone.'));

    final Peer after = saved();
    expect(after.mineAfter, before.mineAfter, reason: 'nothing was taken');
    expect(after.theirsAfter, before.theirsAfter);
    expect(after.reachedAt, before.reachedAt);
    expect(after.why, startsWith('Could not reach the phone.'));
    expect(after.host, before.host, reason: 'the address stays, for next time');
  }, skip: hostCore ? false : noHostCore);

  test(
    'a device that is not paired, and a v1 caller, are refused by name',
    () async {
      final Reach first = await pair();
      expect(first.reached, isTrue, reason: first.said);
      final int port = phone.listener!.port!;

      Future<(int, String)> post(String path, String from, String body) async {
        final HttpClient http = HttpClient();
        try {
          final HttpClientRequest request = await http.postUrl(
            Uri(scheme: 'http', host: '127.0.0.1', port: port, path: path),
          );
          request.headers.contentType = ContentType.text;
          request.headers.set('x-link-from', from);
          request.write(body);
          final HttpClientResponse response = await request.close();
          return (
            response.statusCode,
            await utf8.decoder.bind(response).join(),
          );
        } finally {
          http.close(force: true);
        }
      }

      // A third device with a key the phone never pinned.
      final _App stranger = _App('stranger');
      addTearDown(stranger.close);
      final Map<String, dynamic> call =
          jsonDecode(
                stranger.brain.linkCall(
                  stranger.keeper.secret,
                  phone.public,
                  stranger.keeper.fresh(24),
                  0,
                  0,
                  0,
                ),
              )
              as Map<String, dynamic>;
      final int countBefore = phone.brain.opCount;
      final (int refused, _) = await post(
        '/link/v2/exchange',
        stranger.public,
        call['body'] as String,
      );
      expect(refused, HttpStatus.forbidden);
      expect(phone.brain.opCount, countBefore, reason: 'nothing merged');

      // Link v1 is answered before anything is opened, and says what to do.
      final (int old, String said) = await post(
        '/link/v1/exchange',
        other.public,
        'anything',
      );
      expect(old, HttpStatus.upgradeRequired);
      expect(said, contains('update Saekhi'));
    },
    skip: hostCore ? false : noHostCore,
  );
}
