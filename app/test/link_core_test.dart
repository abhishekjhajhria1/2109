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

import 'full_disk.dart';
import 'walk.dart' show hostCore, noHostCore;

/// One of the two apps: its folder, its core, its key and pins. [secret] is a
/// key fixed beforehand, for a test that sends what was sealed to it.
class _App {
  _App(String name, {String? secret})
    : dir = Directory.systemTemp.createTempSync('saekhi-link-$name') {
    if (secret != null) {
      File('${dir.path}/link.json').writeAsStringSync(
        jsonEncode(<String, Object?>{
          'version': 2,
          'secret': secret,
          'peers': <Object?>[],
        }),
      );
    }
    brain = Brain.open('${dir.path}/ops.jsonl');
    keeper = LinkKeeper(File('${dir.path}/link.json'), kind: 'phone')..load();
    caller = LinkCaller(keeper: keeper, brain: brain);
  }

  final Directory dir;
  late final Brain brain;
  late final LinkKeeper keeper;
  late final LinkCaller caller;
  LinkListener? listener;

  /// Called whenever the listener tells the screen something changed - set
  /// by a test that acts at that moment, as a reader's tap could.
  void Function()? heard;

  String get public =>
      (jsonDecode(brain.linkPublic(keeper.secret))
              as Map<String, dynamic>)['public']
          as String;

  /// Listens on loopback, ready to pair.
  Future<LinkListener> listen({
    int bodyCap = linkBodyCap,
    Duration readPatience = linkPatience,
    int bodiesAtOnce = linkBodiesAtOnce,
  }) async {
    final LinkListener l = LinkListener(
      keeper: keeper,
      brain: brain,
      address: () async => '127.0.0.1',
      onChanged: () => heard?.call(),
      bodyCap: bodyCap,
      readPatience: readPatience,
      bodiesAtOnce: bodiesAtOnce,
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

  /// The log on disk.
  String get log => '${dir.path}/ops.jsonl';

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

/// One POST to a listener on loopback: its status and what it said.
Future<(int, String)> _post(
  int port,
  String path,
  String from,
  String body,
) async {
  final HttpClient http = HttpClient();
  try {
    final HttpClientRequest request = await http.postUrl(
      Uri(scheme: 'http', host: '127.0.0.1', port: port, path: path),
    );
    request.headers.contentType = ContentType.text;
    request.headers.set('x-link-from', from);
    request.write(body);
    final HttpClientResponse response = await request.close();
    return (response.statusCode, await utf8.decoder.bind(response).join());
  } finally {
    http.close(force: true);
  }
}

/// Sends [head] and then only [sent] of the body, over a bare socket, and
/// answers the status line that comes back. The body [head] declares can be
/// far longer than what is sent: a listener that waited to read it before
/// answering would never answer, and this would time out.
///
/// From [from], when given: another address on loopback, which on Linux is
/// all of 127/8, so the listener sees a second device calling.
Future<String> _answeredUnread(
  int port,
  String head,
  String sent, {
  InternetAddress? from,
}) async {
  final Socket socket = await Socket.connect(
    '127.0.0.1',
    port,
    sourceAddress: from,
  );
  try {
    socket.write('$head\r\n\r\n$sent');
    await socket.flush();
    final String first = await utf8.decoder
        .bind(socket)
        .first
        .timeout(const Duration(seconds: 5));
    return first.split('\r\n').first;
  } finally {
    socket.destroy();
  }
}

/// A hello whose body stops part way, over a bare socket from [from] when
/// given, so it holds one of the listener's places until its read deadline.
/// [answer] is the status line that comes back then, and [letGo] says whether
/// it has come yet.
Future<({Future<String> answer, bool Function() letGo})> _hold(
  int port, {
  InternetAddress? from,
}) async {
  final Socket socket = await Socket.connect(
    '127.0.0.1',
    port,
    sourceAddress: from,
  );
  addTearDown(socket.destroy);
  socket.write(
    'POST /link/v2/hello HTTP/1.1\r\nHost: 127.0.0.1\r\n'
    'Content-Length: 1000\r\n\r\n{"pub',
  );
  await socket.flush();
  bool answered = false;
  final Future<String> answer = utf8.decoder
      .bind(socket)
      .first
      .timeout(const Duration(seconds: 5))
      .then((String first) => first.split('\r\n').first)
      .whenComplete(() => answered = true);
  return (answer: answer, letGo: () => answered);
}

/// A second device on the same network, as far as the listener can tell.
final InternetAddress _elsewhere = InternetAddress('127.0.0.2');

/// Why a test that calls from [_elsewhere] is skipped: all of 127/8 is
/// loopback on Linux, and only 127.0.0.1 is on macOS unless it is added.
final Object _twoAddresses = !hostCore
    ? noHostCore
    : !Platform.isLinux
    ? 'needs Linux, where 127.0.0.2 is loopback too'
    : false;

/// A listener's key and a caller's, fixed so a call can be sealed for them
/// beforehand.
final String _sealedListener = '11' * 32;
final String _sealedCaller = '22' * 32;

/// The listener's public key for [_sealedListener]: the one [_notAPage] was
/// sealed to.
const String _sealedListenerPublic =
    '7b4e909bbe7ffe44c465a220037d608ee35897d31ef972f07f74892cb0f73f13';

/// A call from [_sealedCaller] that **opens** on [_sealedListener] and is not
/// a page of ops: `{"schema":"next","after":0,"ops":[]}`, whose schema is not
/// a number. Nothing the app exports seals anything but a page of ops, which
/// is the point, so this was sealed outside it, the way `Channel::seal_call`
/// in `crates/link` seals: X25519, HKDF-SHA256 with the salt
/// `constellation/link/v1` and the label `to-listener` and both public keys,
/// then XChaCha20-Poly1305 under the nonce `33` × 24, bound to
/// `constellation/link/v2/exchange/call`. If the channel's labels change this
/// stops opening, the listener answers "did not open", and the test fails:
/// seal it again.
const String _notAPage =
    'MzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzchy/aS61t85YyV5aHogfOODvPXHWMMqrAWc83w/o'
    'Ouyex8oponRfGl2ZdXE8JWOW+Oxx6A==';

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
    expect(
      listening.confirm(digits: joining.digits, public: other.public),
      isTrue,
    );
    listening.pairing = false;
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
      expect(
        waiting.unreachable,
        isFalse,
        reason: 'the phone answered; a new code is not the remedy',
      );
      expect(other.ids(), otherBefore, reason: 'nothing came across');

      // The digits are still up on the phone, and are the ones compared.
      expect(
        listening.confirm(
          digits: listening.state.digits!,
          public: listening.state.askingPublic!,
        ),
        isTrue,
      );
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
    expect(after.unreachable, isTrue, reason: 'nothing answered at all');
    expect(after.host, before.host, reason: 'the address stays, for next time');
  }, skip: hostCore ? false : noHostCore);

  test(
    'a device that is not paired, and a v1 caller, are refused by name',
    () async {
      final Reach first = await pair();
      expect(first.reached, isTrue, reason: first.said);
      final int port = phone.listener!.port!;
      Future<(int, String)> post(String path, String from, String body) =>
          _post(port, path, from, body);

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

  test('They match pins only the device whose digits the reader saw, never one '
      'that said hello after', () async {
    final LinkListener listening = await phone.listen();
    listening.pairing = true;
    final String code = listening.state.code!;
    final Joining joining = await other.caller.join(code);
    // What the sheet drew, and what its They match row hands back.
    final LinkState drawn = listening.state;
    expect(drawn.digits, joining.digits);
    expect(drawn.askingPublic, other.public);

    // A third key says hello after that frame and before the reader's tap.
    final _App stranger = _App('stranger');
    addTearDown(stranger.close);
    final (int hello, _) = await _post(
      listening.port!,
      '/link/v2/hello',
      stranger.public,
      jsonEncode(<String, Object?>{
        'public': stranger.public,
        'name': 'Phone',
        'kind': 'phone',
      }),
    );
    expect(hello, HttpStatus.ok);
    expect(listening.state.digits, isNull);
    expect(
      listening.confirm(digits: drawn.digits!, public: drawn.askingPublic!),
      isFalse,
    );
    expect(phone.keeper.peers, isEmpty, reason: 'nothing was pinned');
    expect(phone.keeper.mayExchange(stranger.public), isFalse);
    expect(phone.keeper.mayExchange(other.public), isFalse);

    // Nor once the stranger has revealed and has digits of its own.
    final Joining strangers = await stranger.caller.join(code);
    expect(listening.state.digits, strangers.digits);
    expect(
      listening.confirm(digits: drawn.digits!, public: drawn.askingPublic!),
      isFalse,
    );
    expect(phone.keeper.peers, isEmpty);
    expect(phone.keeper.mayExchange(stranger.public), isFalse);
  }, skip: hostCore ? false : noHostCore);

  test('forgetting a device after one page of a catch-up stops the next page, '
      'and nothing written here since goes to it', () async {
    final Reach first = await pair();
    expect(first.reached, isTrue, reason: first.said);
    // More than one page waiting on the phone.
    for (int i = 0; i < linkPage + 100; i++) {
      phone.brain.noteMood('good', at: now.add(Duration(seconds: i)));
    }
    final Set<String> before = other.ids();

    int pages = 0;
    Set<String> since = <String>{};
    final LinkCaller caller = LinkCaller(
      keeper: other.keeper,
      brain: other.brain,
      onChanged: () {
        pages++;
        if (pages != 1) return;
        // Written here after the first page, which the next page would
        // carry to the phone...
        final Set<String> held = other.ids();
        other.brain.setTask(title: 'Gym at six', at: now);
        other.brain.noteMood('low', at: now);
        since = other.ids().difference(held);
        // ...and then Forget it, tapped while the catch-up is running.
        other.keeper.forget(phone.public);
      },
    );
    addTearDown(caller.stop);
    final Reach reach = await caller.catchUp(phone.public);

    expect(pages, 1, reason: 'no page was taken after the forget');
    expect(reach.reached, isFalse);
    expect(reach.said, 'That device is not paired any more.');
    expect(since, hasLength(2));
    expect(
      phone.ids().intersection(since),
      isEmpty,
      reason: 'no page went to a device forgotten here',
    );
    expect(
      other.ids().difference(before).difference(since).length,
      linkPage,
      reason: 'only the first page is on disk here',
    );
    expect(other.keeper.peer(phone.public), isNull);
  }, skip: hostCore ? false : noHostCore);

  test(
    'pairing a device again while a page is out leaves the new pin as it was '
    'made, and takes nothing',
    () async {
      other.brain.noteMood('good', at: now);
      phone.brain.noteMood('low', at: now);
      final Reach first = await pair();
      expect(first.reached, isTrue, reason: first.said);
      final Peer old = other.keeper.peer(phone.public)!;
      expect(old.mineAfter, greaterThan(0));
      expect(old.theirsAfter, greaterThan(0));
      final Set<String> phoneBefore = phone.ids();
      phone.brain.setTask(title: 'Call home', at: now);
      final Set<String> theirs = phone.ids().difference(phoneBefore);
      other.brain.setTask(title: 'Gym at six', at: now);

      // The phone merges what came and, before it answers, the reader here
      // forgets it and pairs it again: the same key, a new pin.
      final Peer again = Peer(
        public: phone.public,
        name: 'Phone',
        kind: 'phone',
        at: old.at.add(const Duration(minutes: 1)),
        host: old.host,
        port: old.port,
      );
      phone.heard = () {
        other.keeper.forget(phone.public);
        other.keeper.pin(again);
      };
      final Reach reach = await other.caller.catchUp(phone.public);

      expect(reach.reached, isFalse);
      expect(
        reach.said,
        'That device was paired again part way through. Tap Catch up to '
        'start over.',
      );
      expect(
        other.ids().intersection(theirs),
        isEmpty,
        reason: 'the answer came back and was not taken',
      );
      final Peer kept = other.keeper.peer(phone.public)!;
      expect(kept.at, again.at, reason: 'the new pin is the one kept');
      expect(kept.mineAfter, 0, reason: 'its cursors start over');
      expect(kept.theirsAfter, 0);
      expect(kept.reachedAt, isNull);
      expect(kept.why, isNull);
    },
    skip: hostCore ? false : noHostCore,
  );

  test("forgetting a device while a page is out leaves that page's answer "
      'untaken', () async {
    final Reach first = await pair();
    expect(first.reached, isTrue, reason: first.said);
    // The ops each side writes now, by their ids in the log on disk.
    final Set<String> otherBefore = other.ids();
    final Set<String> phoneBefore = phone.ids();
    other.brain.setTask(title: 'Gym at six', at: now);
    phone.brain.setTask(title: 'Call home', at: now);
    final Set<String> mine = other.ids().difference(otherBefore);
    final Set<String> theirs = phone.ids().difference(phoneBefore);
    expect(mine, isNotEmpty);
    expect(theirs, isNotEmpty);

    // The phone merges what this device sent, and before it answers, the
    // reader here taps Forget it.
    phone.heard = () => other.keeper.forget(phone.public);
    final Reach reach = await other.caller.catchUp(phone.public);

    expect(reach.reached, isFalse);
    expect(reach.said, 'That device is not paired any more.');
    expect(
      other.ids().intersection(theirs),
      isEmpty,
      reason: 'the answer came back and was not taken',
    );
    expect(
      phone.ids(),
      containsAll(mine),
      reason: 'what crossed before the forget stays',
    );
    expect(other.keeper.peer(phone.public), isNull);
  }, skip: hostCore ? false : noHostCore);

  test(
    'the listener refuses before reading: a path it does not have, a hello '
    'while the code is hidden, and an exchange from a key it never pinned',
    () async {
      final LinkListener listening = await phone.listen();
      final int port = listening.port!;
      // Each declares a body far longer than what is sent.
      const String long = 'Content-Length: 1000000';

      expect(
        await _answeredUnread(
          port,
          'POST /link/v2/nothing HTTP/1.1\r\nHost: 127.0.0.1\r\n$long',
          '{"pub',
        ),
        contains('404'),
      );
      expect(listening.pairing, isFalse);
      expect(
        await _answeredUnread(
          port,
          'POST /link/v2/hello HTTP/1.1\r\nHost: 127.0.0.1\r\n$long',
          '{"pub',
        ),
        contains('423'),
      );
      expect(
        await _answeredUnread(
          port,
          'POST /link/v2/reveal HTTP/1.1\r\nHost: 127.0.0.1\r\n$long',
          '{"pub',
        ),
        contains('423'),
      );
      expect(
        await _answeredUnread(
          port,
          'POST /link/v2/exchange HTTP/1.1\r\nHost: 127.0.0.1\r\n'
              'x-link-from: ${other.public}\r\n$long',
          'sealed',
        ),
        contains('403'),
      );
      expect(phone.keeper.peers, isEmpty);
    },
    skip: hostCore ? false : noHostCore,
  );

  test('a body past the cap is refused, whether its length is declared or it '
      'arrives in chunks', () async {
    const int cap = 1024;
    final LinkListener listening = await phone.listen(bodyCap: cap);
    listening.pairing = true;
    final int port = listening.port!;

    // Declared past the cap: answered at once, nothing read.
    expect(
      await _answeredUnread(
        port,
        'POST /link/v2/hello HTTP/1.1\r\nHost: 127.0.0.1\r\n'
            'Content-Length: ${cap + 1}',
        '',
      ),
      contains('413'),
    );

    // In chunks, with no length: counted as it arrives, and refused once it
    // passes the cap, while the sender would go on sending.
    final String chunk = 'x' * (cap + 10);
    expect(
      await _answeredUnread(
        port,
        'POST /link/v2/hello HTTP/1.1\r\nHost: 127.0.0.1\r\n'
            'Transfer-Encoding: chunked',
        '${chunk.length.toRadixString(16)}\r\n$chunk\r\n',
      ),
      contains('413'),
    );
    expect(listening.state.digits, isNull);
    expect(listening.state.askingPublic, isNull, reason: 'nobody is asking');

    // And a hello under the cap is still answered.
    final _App caller = _App('caller');
    addTearDown(caller.close);
    final Joining joining = await caller.caller.join(listening.state.code!);
    expect(listening.state.digits, joining.digits);
  }, skip: hostCore ? false : noHostCore);

  test(
    'a body that stops short of the length it declared is let go at the read '
    'deadline',
    () async {
      final LinkListener listening = await phone.listen(
        readPatience: const Duration(milliseconds: 300),
      );
      listening.pairing = true;
      final Stopwatch waited = Stopwatch()..start();
      expect(
        await _answeredUnread(
          listening.port!,
          'POST /link/v2/hello HTTP/1.1\r\nHost: 127.0.0.1\r\n'
              'Content-Length: 1000',
          '{"pub',
        ),
        contains('408'),
      );
      expect(waited.elapsed, lessThan(const Duration(seconds: 3)));
      expect(listening.state.askingPublic, isNull, reason: 'nobody is asking');
    },
    skip: hostCore ? false : noHostCore,
  );

  test('no more bodies are read at once than the cap: the next is refused '
      'unread, and a place comes back once a body is let go', () async {
    final LinkListener listening = await phone.listen(
      bodiesAtOnce: 1,
      readPatience: const Duration(seconds: 1),
    );
    listening.pairing = true;
    final int port = listening.port!;

    // A body that stops part way holds the only place.
    final ({Future<String> answer, bool Function() letGo}) held = await _hold(
      port,
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));

    // The next, from the same address - which may send more than one body at
    // once, so it is the cap alone that turns it away - is answered busy
    // before a byte of its body is read.
    expect(
      linkBodiesPerAddress,
      greaterThan(1),
      reason: 'the rule for one address would let a second in',
    );
    expect(
      await _answeredUnread(
        port,
        'POST /link/v2/hello HTTP/1.1\r\nHost: 127.0.0.1\r\n'
            'Content-Length: 1000000',
        '{"pub',
      ),
      contains('503'),
    );
    expect(held.letGo(), isFalse, reason: 'the first still holds its place');

    // The first is let go at its deadline, and its place with it.
    expect(await held.answer, contains('408'));
    final _App caller = _App('caller');
    addTearDown(caller.close);
    final Joining joining = await caller.caller.join(listening.state.code!);
    expect(listening.state.digits, joining.digits);
  }, skip: hostCore ? false : noHostCore);

  test('one address is read at most two bodies at a time, so a slow sender '
      'cannot hold every place', () async {
    final LinkListener listening = await phone.listen(
      readPatience: const Duration(seconds: 1),
    );
    listening.pairing = true;
    final int port = listening.port!;
    expect(linkBodiesPerAddress, 2);
    expect(
      linkBodiesAtOnce,
      greaterThan(linkBodiesPerAddress),
      reason: 'a place to spare, so only the rule for one address is met',
    );

    // Two bodies that stop part way, from one address, each hold a place:
    // the browser and the app on one laptop share an address.
    final ({Future<String> answer, bool Function() letGo}) first = await _hold(
      port,
    );
    final ({Future<String> answer, bool Function() letGo}) second = await _hold(
      port,
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(first.letGo(), isFalse, reason: 'the first is being read');
    expect(second.letGo(), isFalse, reason: 'and so is the second');

    // A third at once from the same address is answered busy before a byte
    // of its body is read, with places still free.
    expect(
      await _answeredUnread(
        port,
        'POST /link/v2/hello HTTP/1.1\r\nHost: 127.0.0.1\r\n'
            'Content-Length: 1000000',
        '{"pub',
      ),
      contains('503'),
    );

    // Another address is still read and answered meanwhile.
    final String hello = jsonEncode(<String, Object?>{
      'public': other.public,
      'name': 'Tablet',
      'kind': 'tablet',
    });
    expect(
      await _answeredUnread(
        port,
        'POST /link/v2/hello HTTP/1.1\r\nHost: 127.0.0.1\r\n'
        'Content-Length: ${utf8.encode(hello).length}',
        hello,
        from: _elsewhere,
      ),
      contains('200'),
    );
    expect(listening.state.askingPublic, other.public);
    expect(first.letGo(), isFalse, reason: 'the two still hold their places');
    expect(second.letGo(), isFalse);

    // Both are let go at their deadline, and their address is read again.
    expect(await first.answer, contains('408'));
    expect(await second.answer, contains('408'));
    final _App caller = _App('caller');
    addTearDown(caller.close);
    final Joining joining = await caller.caller.join(listening.state.code!);
    expect(listening.state.digits, joining.digits);
    expect(listening.state.askingPublic, caller.public);
  }, skip: _twoAddresses);

  test("a call that opens but is not a page of ops is refused in plain words, "
      "without the parser's", () async {
    final _App sealed = _App('sealed', secret: _sealedListener);
    addTearDown(sealed.close);
    expect(
      sealed.public,
      _sealedListenerPublic,
      reason: 'the key the call was sealed to',
    );
    final LinkListener listening = await sealed.listen();
    final String caller =
        (jsonDecode(sealed.brain.linkPublic(_sealedCaller))
                as Map<String, dynamic>)['public']
            as String;
    // One of the reader's own devices, paired.
    sealed.keeper.pin(
      Peer(public: caller, name: 'Laptop', kind: 'laptop', at: now),
    );
    final int countBefore = sealed.brain.opCount;

    final (int status, String body) = await _post(
      listening.port!,
      '/link/v2/exchange',
      caller,
      _notAPage,
    );

    expect(status, HttpStatus.badRequest);
    // Not "did not open": it opened, and is still not read.
    expect(body, 'that call could not be read');
    for (final String parser in <String>[
      'invalid type',
      'line 1',
      'column',
      'expected u32',
    ]) {
      expect(body, isNot(contains(parser)));
    }
    expect(sealed.brain.opCount, countBefore, reason: 'nothing merged');
    expect(sealed.brain.poisoned, isFalse);
  }, skip: hostCore ? false : noHostCore);

  test('a device reached before that no longer knows this one is offered a new '
      'code, and both remedies are said', () async {
    final Reach first = await pair();
    expect(first.reached, isTrue, reason: first.said);
    // Whatever answers at the address now does not know this key.
    phone.keeper.forget(other.public);

    final Reach reach = await other.caller.catchUp(phone.public);

    expect(reach.reached, isFalse);
    expect(
      reach.said,
      "Something at the phone's address does not know this device. If its "
      'code has changed, type the new one. If it forgot this device, '
      'forget it here and pair the two again.',
    );
    final Peer after = other.keeper.peer(phone.public)!;
    expect(
      after.unreachable,
      isTrue,
      reason: 'another device may hold the address now: a new code helps',
    );
  }, skip: hostCore ? false : noHostCore);

  test('a call the other device could not use is told from this side, in '
      'plain words', () async {
    // What answers at the pinned address: a listener's three fixed words for
    // a call it could not use, each a 400. `LinkListener`'s own, copied - they
    // are private to it.
    const String didNotOpen =
        'that call did not open here: it was changed on the way, or it is '
        'from a device this one is not paired with';
    const String unreadable =
        "the other device's ops could not be read here, so none were taken";
    const String unread = 'that call could not be read';
    String answer = '';
    final HttpServer refusing = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => refusing.close(force: true));
    refusing.listen((HttpRequest request) async {
      await request.drain<void>();
      request.response
        ..statusCode = HttpStatus.badRequest
        ..headers.contentType = ContentType.text
        ..write(answer);
      await request.response.close();
    });
    other.brain.setTask(title: 'Gym at six', at: now);
    final Set<String> otherBefore = other.ids();
    final String public = phone.public;

    /// Pins the laptop at the refusing address - [reached] before, or never -
    /// and catches up with it once, answered [said].
    Future<(Reach, Peer)> catchUp(String said, {required bool reached}) async {
      answer = said;
      other.keeper.forget(public);
      other.keeper.pin(
        Peer(
          public: public,
          name: 'Laptop',
          kind: 'laptop',
          at: now,
          host: '127.0.0.1',
          port: refusing.port,
        ),
      );
      if (reached) {
        other.keeper.update(
          other.keeper
              .peer(public)!
              .caughtUp(mineAfter: 0, theirsAfter: 0, at: now),
        );
      }
      final Reach reach = await other.caller.catchUp(public);
      return (reach, other.keeper.peer(public)!);
    }

    const String changed =
        'The laptop could not open what this phone sent: it was changed on '
        'the way, or it is not the device this one paired with. Nothing was '
        'taken.';
    final (Reach strange, Peer strangePeer) = await catchUp(
      didNotOpen,
      reached: true,
    );
    expect(strange.reached, isFalse);
    expect(strange.said, changed);
    expect(strangePeer.why, changed);
    expect(
      strangePeer.unreachable,
      isTrue,
      reason: 'reached before, so another device may hold the address now',
    );
    final (Reach early, Peer earlyPeer) = await catchUp(
      didNotOpen,
      reached: false,
    );
    expect(early.said, changed);
    expect(
      earlyPeer.unreachable,
      isFalse,
      reason: 'never reached: a new code is not the remedy',
    );

    final (Reach older, Peer olderPeer) = await catchUp(
      unreadable,
      reached: true,
    );
    expect(older.reached, isFalse);
    expect(
      older.said,
      "The laptop could not read this phone's changes, so it took none. "
      'Update Saekhi on both.',
    );
    expect(olderPeer.unreachable, isFalse, reason: 'the laptop answered');

    final (Reach unused, Peer unusedPeer) = await catchUp(
      unread,
      reached: true,
    );
    expect(unused.reached, isFalse);
    expect(
      unused.said,
      'The laptop could not take what this phone sent. Try again.',
    );
    expect(unusedPeer.unreachable, isFalse, reason: 'the laptop answered');

    for (final Peer after in <Peer>[
      strangePeer,
      earlyPeer,
      olderPeer,
      unusedPeer,
    ]) {
      expect(after.mineAfter, 0, reason: 'nothing was taken');
      expect(after.theirsAfter, 0);
    }
    expect(other.ids(), otherBefore, reason: 'nothing came back');
    expect(other.brain.poisoned, isFalse);
  }, skip: hostCore ? false : noHostCore);

  test(
    'a listener that cannot write what came answers 503 in plain words, asks '
    'to be replaced, and moves no cursor',
    () async {
      final Reach first = await pair();
      expect(first.reached, isTrue, reason: first.said);
      final Peer before = other.keeper.peer(phone.public)!;
      final Set<String> phoneBefore = phone.ids();
      other.brain.setTask(title: 'Gym at six', at: now);
      final String phoneKey = phone.public;
      int told = 0;
      phone.heard = () => told++;
      fillTheDiskUnder(phone.log);

      final Reach reach = await other.caller.catchUp(phoneKey);

      expect(reach.reached, isFalse);
      // The phone's disk is full (`os error 28`), and only its reader can
      // free space on it: said as that, not as a save that failed.
      expect(
        reach.said,
        'The phone is out of space. Free some space on it, then try again.',
      );
      expect(phone.brain.poisoned, isTrue);
      expect(phone.ids(), phoneBefore, reason: 'nothing reached the file');
      final Peer after = other.keeper.peer(phoneKey)!;
      expect(after.mineAfter, before.mineAfter, reason: 'nothing was taken');
      expect(after.theirsAfter, before.theirsAfter);
      expect(after.why, reach.said);
      expect(after.unreachable, isFalse, reason: 'the phone answered');

      // What the listener sends is plain words, never its error's own text.
      final Map<String, dynamic> call =
          jsonDecode(
                other.brain.linkCall(
                  other.keeper.secret,
                  phoneKey,
                  other.keeper.fresh(24),
                  before.mineAfter,
                  before.theirsAfter,
                  linkPage,
                ),
              )
              as Map<String, dynamic>;
      final (int status, String body) = await _post(
        phone.listener!.port!,
        '/link/v2/exchange',
        other.public,
        call['body'] as String,
      );
      expect(status, HttpStatus.serviceUnavailable);
      expect(
        body,
        'this device is out of space - free some space on it, then try again',
      );
      // Told once each answer is out, so by the second the first was told.
      expect(
        told,
        greaterThanOrEqualTo(1),
        reason: 'the view is asked to replace the core',
      );
    },
    skip: !hostCore
        ? noHostCore
        : !fullDisk
        ? noFullDisk
        : false,
  );

  test(
    'a catch-up whose take cannot be written here says so plainly, moves no '
    'cursor, and the stopped core still knows it was a write',
    () async {
      final Reach first = await pair();
      expect(first.reached, isTrue, reason: first.said);
      final Peer before = other.keeper.peer(phone.public)!;
      phone.brain.setTask(title: 'Call home', at: now);
      final Set<String> otherBefore = other.ids();
      int told = 0;
      final LinkCaller caller = LinkCaller(
        keeper: other.keeper,
        brain: other.brain,
        onChanged: () => told++,
      );
      addTearDown(caller.stop);
      fillTheDiskUnder(other.log);

      final Reach reach = await caller.catchUp(phone.public);

      expect(reach.reached, isFalse);
      expect(
        reach.said,
        'This phone could not save what came. Free some space, then tap Catch '
        'up again.',
      );
      expect(told, 1, reason: 'the view is asked to replace the core');
      expect(other.ids(), otherBefore, reason: 'nothing reached the file');
      final Peer after = other.keeper.peer(phone.public)!;
      expect(after.mineAfter, before.mineAfter);
      expect(after.theirsAfter, before.theirsAfter);
      expect(after.why, reach.said);
      expect(after.unreachable, isFalse);
      expect(
        File('${other.dir.path}/link.json').readAsStringSync(),
        isNot(contains('os error')),
        reason: "the core's own words are not kept to show",
      );

      // Every later call says only that the handle is stopped; the Brain
      // still knows a write stopped it, not a panic.
      expect(
        () => other.brain.tasks(),
        throwsA(
          isA<BrainPoisoned>()
              .having((BrainPoisoned p) => p.unwritten, 'unwritten', isNotNull)
              .having((BrainPoisoned p) => p.outOfSpace, 'outOfSpace', isTrue),
        ),
      );
    },
    skip: !hostCore
        ? noHostCore
        : !fullDisk
        ? noFullDisk
        : false,
  );

  test(
    'pairing, or typing a new code, on a core already stopped asks for it to '
    'be replaced, in words for that step',
    () async {
      final Reach first = await pair();
      expect(first.reached, isTrue, reason: first.said);
      final Peer before = other.keeper.peer(phone.public)!;
      final LinkListener listening = phone.listener!;
      listening.pairing = true;
      final String code = listening.state.code!;
      int told = 0;
      final LinkCaller caller = LinkCaller(
        keeper: other.keeper,
        brain: other.brain,
        onChanged: () => told++,
      );
      addTearDown(caller.stop);
      // Stopped by a write the disk refused, before either tap.
      fillTheDiskUnder(other.log);
      expect(
        () => other.brain.noteMood('good', at: now),
        throwsA(isA<BrainPoisoned>()),
      );

      await expectLater(
        caller.join(code),
        throwsA(
          isA<LinkTrouble>().having(
            (LinkTrouble t) => t.said,
            'said',
            'This phone is out of space. Free some space, then try again.',
          ),
        ),
      );
      expect(told, 1, reason: 'the view is asked to replace the core');
      expect(listening.state.askingPublic, isNull, reason: 'nothing was sent');

      final Reach reach = await caller.reachAt(phone.public, code);
      expect(reach.reached, isFalse);
      expect(
        reach.said,
        'This phone is out of space. Free some space, then try again.',
      );
      expect(told, 2, reason: 'asked again, for this tap');
      final Peer after = other.keeper.peer(phone.public)!;
      expect(after.mineAfter, before.mineAfter);
      expect(after.theirsAfter, before.theirsAfter);
    },
    skip: !hostCore
        ? noHostCore
        : !fullDisk
        ? noFullDisk
        : false,
  );

  test(
    'a catch-up on a core already stopped says so in words for a stop, not '
    'for what came',
    () async {
      final Reach first = await pair();
      expect(first.reached, isTrue, reason: first.said);
      final Peer before = other.keeper.peer(phone.public)!;
      final Set<String> phoneBefore = phone.ids();
      int told = 0;
      final LinkCaller caller = LinkCaller(
        keeper: other.keeper,
        brain: other.brain,
        onChanged: () => told++,
      );
      addTearDown(caller.stop);
      // Stopped by a write the disk refused, before the tap.
      fillTheDiskUnder(other.log);
      expect(
        () => other.brain.noteMood('good', at: now),
        throwsA(isA<BrainPoisoned>()),
      );

      final Reach reach = await caller.catchUp(phone.public);

      expect(reach.reached, isFalse);
      // Nothing came: the core refused before anything was sent.
      expect(
        reach.said,
        'This phone is out of space. Free some space, then try again.',
      );
      expect(reach.said, isNot(contains('what came')));
      expect(told, 1, reason: 'the view is asked to replace the core');
      expect(phone.ids(), phoneBefore, reason: 'nothing was sent');
      final Peer after = other.keeper.peer(phone.public)!;
      expect(after.mineAfter, before.mineAfter);
      expect(after.theirsAfter, before.theirsAfter);
      expect(after.why, reach.said);
      expect(after.unreachable, isFalse, reason: 'nothing was asked of it');
    },
    skip: !hostCore
        ? noHostCore
        : !fullDisk
        ? noFullDisk
        : false,
  );
}
