// This device's key, its pins and their cursors (ADR-0069, link v2).
//
// The sealing, the arithmetic and which address a code carries are the core's
// and are tested there (and in `link_core_test.dart`, through the real
// library). These are the parts that live on this side because they are about
// a file, and a file fails quietly when it is wrong: a key that changes on
// every launch silently un-pairs every device, and cursors that do not survive
// a restart send the whole log again - or, worse, skip what was never taken.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:constellation/core/brain.dart';
import 'package:constellation/core/link.dart';
import 'package:flutter_test/flutter_test.dart';

File _file(Directory dir) =>
    File('${dir.path}${Platform.pathSeparator}link.json');

Future<Directory> _dir() async {
  final Directory dir = await Directory.systemTemp.createTemp('link');
  addTearDown(() => dir.delete(recursive: true));
  return dir;
}

Peer _phone(String public, {String name = 'Phone'}) => Peer(
  public: public,
  name: name,
  kind: 'phone',
  at: DateTime.fromMillisecondsSinceEpoch(5),
  host: '192.168.43.1',
  port: 47311,
);

void main() {
  test('the key is made once, and pins survive a restart', () async {
    final File file = _file(await _dir());

    final LinkKeeper first = LinkKeeper(file, random: Random(3))..load();
    expect(first.secret.length, 64, reason: '32 bytes as hex');
    first.pin(_phone('aa'));

    final LinkKeeper again = LinkKeeper(file, random: Random(99))..load();
    expect(
      again.secret,
      first.secret,
      reason: 'a new key would un-pair everything',
    );
    expect(again.mayExchange('aa'), isTrue);
    expect(again.mayExchange('bb'), isFalse);
    expect(again.peer('aa')?.host, '192.168.43.1');
    expect(again.peer('aa')?.port, 47311);
    expect(again.peer('aa')?.kind, 'phone');

    again.forget('aa');
    final LinkKeeper third = LinkKeeper(file)..load();
    expect(
      third.mayExchange('aa'),
      isFalse,
      reason: 'forgetting outlives the run too',
    );
    expect(third.secret, first.secret);
  });

  test('an old link.json keeps its key and its browser', () async {
    final File file = _file(await _dir());
    final String secret = 'ab' * 32;
    file.writeAsStringSync(
      jsonEncode(<String, Object?>{
        'secret': secret,
        'paired': <Object?>[
          <String, Object?>{'public': 'cd' * 32, 'name': 'Chrome', 'at': 5},
        ],
      }),
    );

    final LinkKeeper keeper = LinkKeeper(file)..load();

    expect(
      keeper.secret,
      secret,
      reason: 'a new key would un-pair the browser',
    );
    final Peer browser = keeper.peers.single;
    expect(browser.public, 'cd' * 32);
    expect(browser.name, 'Chrome');
    expect(
      browser.kind,
      browserKind,
      reason: 'a browser was all v1 could pair',
    );
    expect(browser.role, ownRole);
    expect(browser.isApp, isFalse);
    expect(browser.at, DateTime.fromMillisecondsSinceEpoch(5));
    expect(
      keeper.mayExchange('cd' * 32),
      isTrue,
      reason: 'still one of the own',
    );

    // Brought forward once, so the next launch reads one shape.
    final Map<String, dynamic> held =
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(held['version'], 2);
    expect(held['secret'], secret);
    expect(held.containsKey('paired'), isFalse);
    expect((held['peers'] as List<Object?>).length, 1);
  });

  test('cursors survive a restart', () async {
    final File file = _file(await _dir());
    final LinkKeeper keeper = LinkKeeper(file)..load();
    keeper.pin(_phone('aa'));
    final DateTime at = DateTime.fromMillisecondsSinceEpoch(1765000000000);
    keeper.update(
      keeper.peer('aa')!.caughtUp(mineAfter: 1200, theirsAfter: 870, at: at),
    );

    final Peer back = (LinkKeeper(file)..load()).peer('aa')!;
    expect(back.mineAfter, 1200);
    expect(back.theirsAfter, 870);
    expect(back.reachedAt, at);
    expect(back.why, isNull);

    // A reach that failed keeps them, and says why.
    final LinkKeeper again = LinkKeeper(file)..load();
    again.update(again.peer('aa')!.missed('Could not reach the phone.'));
    final Peer missed = (LinkKeeper(file)..load()).peer('aa')!;
    expect(missed.mineAfter, 1200, reason: 'nothing moved that was not taken');
    expect(missed.theirsAfter, 870);
    expect(missed.why, 'Could not reach the phone.');
  });

  test('what is held for an update is kept apart from why a catch-up failed, '
      'and only a try that may not have reached the device asks for a new '
      'code', () async {
    final File file = _file(await _dir());
    final LinkKeeper keeper = LinkKeeper(file)..load();
    keeper.pin(_phone('aa'));
    const String held =
        'The other device has an older Saekhi. Update Saekhi there to give '
        "it this device's changes.";

    // Answered, with something held back: waiting, and no failure.
    keeper.update(
      keeper
          .peer('aa')!
          .caughtUp(
            mineAfter: 4,
            theirsAfter: 2,
            at: DateTime(2026),
            waiting: held,
          ),
    );
    Peer back = (LinkKeeper(file)..load()).peer('aa')!;
    expect(back.waiting, held);
    expect(back.why, isNull);
    expect(back.unreachable, isFalse);

    // An older build answering from the address it has: a reason, not a
    // lost device.
    const String older =
        'The phone has an older Saekhi. Update Saekhi there, then try again.';
    keeper.update(keeper.peer('aa')!.missed(older));
    back = (LinkKeeper(file)..load()).peer('aa')!;
    expect(back.why, older);
    expect(back.unreachable, isFalse);
    expect(back.waiting, held, reason: 'a failed try says nothing new');

    // Nothing answered at all.
    keeper.update(
      keeper
          .peer('aa')!
          .missed('Could not reach the phone.', unreachable: true),
    );
    back = (LinkKeeper(file)..load()).peer('aa')!;
    expect(back.unreachable, isTrue);

    // The next answer clears both failures, and what was held with them.
    keeper.update(
      keeper
          .peer('aa')!
          .caughtUp(mineAfter: 5, theirsAfter: 3, at: DateTime(2026)),
    );
    back = (LinkKeeper(file)..load()).peer('aa')!;
    expect(back.why, isNull);
    expect(back.unreachable, isFalse);
    expect(back.waiting, isNull);
  });

  test('a v2 row written before waiting and unreachable still loads', () async {
    final File file = _file(await _dir());
    file.writeAsStringSync(
      jsonEncode(<String, Object?>{
        'version': 2,
        'secret': 'ab' * 32,
        'peers': <Object?>[
          <String, Object?>{
            'public': 'aa',
            'name': 'Phone',
            'kind': 'phone',
            'role': 'own',
            'at': 5,
            'host': '192.168.43.1',
            'port': 47311,
            'mine_after': 12,
            'theirs_after': 7,
            'reached_at': 1765000000000,
            'why': 'Could not reach the phone.',
          },
        ],
      }),
    );

    final Peer peer = (LinkKeeper(file)..load()).peer('aa')!;

    expect(peer.mineAfter, 12);
    expect(peer.theirsAfter, 7);
    expect(peer.why, 'Could not reach the phone.');
    expect(peer.waiting, isNull);
    expect(
      peer.unreachable,
      isFalse,
      reason: 'unknown, so no new code is asked for until a try fails',
    );
    expect(peer.addressed, isTrue);
    final Map<String, dynamic> held =
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(held['version'], 2, reason: 'still version 2: nothing to bring');
  });

  test(
    'a new code re-addresses a device and keeps its key and cursors',
    () async {
      final File file = _file(await _dir());
      final LinkKeeper keeper = LinkKeeper(file)..load();
      keeper.pin(_phone('aa'));
      keeper.update(
        keeper
            .peer('aa')!
            .caughtUp(mineAfter: 9, theirsAfter: 4, at: DateTime(2026)),
      );
      keeper.update(keeper.peer('aa')!.addressedAt('10.0.0.7', 47313));

      final Peer moved = (LinkKeeper(file)..load()).peer('aa')!;
      expect(moved.host, '10.0.0.7');
      expect(moved.port, 47313);
      expect(moved.mineAfter, 9);
      expect(moved.theirsAfter, 4);
      expect(moved.public, 'aa');
    },
  );

  test('only an own device may exchange', () async {
    final File file = _file(await _dir());
    file.writeAsStringSync(
      jsonEncode(<String, Object?>{
        'version': 2,
        'secret': 'ab' * 32,
        'peers': <Object?>[
          <String, Object?>{
            'public': 'own',
            'name': 'Phone',
            'kind': 'phone',
            'role': 'own',
            'at': 5,
          },
          // A role this build does not give - a friend, one day. Kept, and
          // never let through.
          <String, Object?>{
            'public': 'friend',
            'name': 'Phone',
            'kind': 'phone',
            'role': 'friend',
            'at': 5,
          },
          <String, Object?>{
            'public': 'nobody',
            'name': 'Phone',
            'kind': 'phone',
            'at': 5,
          },
        ],
      }),
    );

    final LinkKeeper keeper = LinkKeeper(file)..load();
    expect(keeper.peers.length, 3);
    expect(keeper.mayExchange('own'), isTrue);
    expect(keeper.mayExchange('friend'), isFalse);
    expect(keeper.mayExchange('nobody'), isFalse, reason: 'no role is no role');
    expect(keeper.mayExchange('stranger'), isFalse);
    expect(keeper.mayExchange(''), isFalse);
  });

  test('pinning the same device twice leaves one of it', () async {
    final LinkKeeper keeper = LinkKeeper(_file(await _dir()))..load();

    keeper.pin(_phone('aa', name: 'Phone'));
    keeper.pin(_phone('aa', name: 'Tablet'));

    expect(keeper.peers.length, 1);
    expect(keeper.peers.first.name, 'Tablet');
  });

  test('a device forgotten while a catch-up was out stays forgotten', () async {
    final LinkKeeper keeper = LinkKeeper(_file(await _dir()))..load();
    keeper.pin(_phone('aa'));
    final Peer out = keeper.peer('aa')!;
    keeper.forget('aa');

    keeper.update(
      out.caughtUp(mineAfter: 3, theirsAfter: 3, at: DateTime(2026)),
    );

    expect(keeper.peer('aa'), isNull);
  });

  test('a row from a pin forgotten and made again is not written over the new '
      'one', () async {
    final LinkKeeper keeper = LinkKeeper(_file(await _dir()))..load();
    keeper.pin(_phone('aa'));
    final Peer out = keeper.peer('aa')!;
    keeper.forget('aa');
    final Peer again = Peer(
      public: 'aa',
      name: 'Tablet',
      kind: 'tablet',
      at: DateTime.fromMillisecondsSinceEpoch(9),
    );
    keeper.pin(again);

    keeper.update(
      out.caughtUp(mineAfter: 3, theirsAfter: 3, at: DateTime(2026)),
    );
    keeper.update(out.missed('Could not reach the phone.', unreachable: true));

    final Peer kept = keeper.peer('aa')!;
    expect(kept.at, again.at);
    expect(kept.name, 'Tablet');
    expect(kept.mineAfter, 0, reason: 'a new pin starts its cursors over');
    expect(kept.why, isNull);
    expect(kept.unreachable, isFalse);
    expect(kept.addressed, isFalse, reason: 'the old address is not its');
  });

  test('the atomic write leaves a readable file', () async {
    final Directory dir = await _dir();
    final File file = _file(dir);
    final File beside = File('${file.path}.tmp');

    final LinkKeeper keeper = LinkKeeper(file)..load();
    keeper.pin(_phone('aa'));
    expect(
      beside.existsSync(),
      isFalse,
      reason: 'renamed over, not left beside',
    );
    final Map<String, dynamic> held =
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(held['version'], 2);
    expect(held['secret'], keeper.secret);

    // A write cut off half way leaves only the file beside it torn; the one
    // that is read is whole, and keeps the key and the pin.
    beside.writeAsStringSync('{"version": 2, "secret": "ab');
    final LinkKeeper after = LinkKeeper(file)..load();
    expect(after.secret, keeper.secret);
    expect(after.mayExchange('aa'), isTrue);

    // And the next write goes over the torn one.
    after.forget('aa');
    expect(beside.existsSync(), isFalse);
    expect(
      (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>)['peers'],
      isEmpty,
    );
  });

  test('a file that will not read is set aside and a new key starts', () async {
    final Directory dir = await _dir();
    final File file = _file(dir);
    file.writeAsStringSync('not json at all');

    final LinkKeeper keeper = LinkKeeper(file)..load();

    expect(keeper.secret.length, 64);
    expect(keeper.peers, isEmpty);
    // It wrote the new key, so the next launch keeps this one.
    final Map<String, dynamic> held =
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(held['secret'], keeper.secret);
    // And the old file is kept rather than written over.
    expect(
      File('${file.path}.unreadable').readAsStringSync(),
      'not json at all',
    );
  });

  test('a peer says what it is in plain words', () {
    expect(kindName('phone'), 'Phone');
    expect(kindName('tablet'), 'Tablet');
    expect(theKind('browser'), 'the browser');
    expect(aKind('laptop'), 'A laptop');
    expect(isAppKind('phone'), isTrue);
    expect(isAppKind('tablet'), isTrue);
    expect(isAppKind('browser'), isFalse);
    expect(isAppKind('watch'), isTrue, reason: 'unknown shows the warning');
  });

  test('a refusal reads as what to do', () {
    expect(
      linkSaid(const SocketException('refused'), other: 'the phone'),
      startsWith('Could not reach the phone.'),
    );
    expect(
      linkSaid(
        const LinkTrouble('That code has a typo in it.'),
        other: 'the phone',
      ),
      'That code has a typo in it.',
    );
  });

  test("a core stopped part way is worded for the reader, never in the core's "
      'own words', () {
    // The words of the call that stopped the handle: a write the disk
    // refused for want of space, one it refused for another reason, and a
    // panic.
    const String full =
        'the log file could not be used: No space left on device (os error '
        '28); nothing more will be done on this handle - open a new one, '
        'which replays what reached the file';
    const String readOnly =
        'the log file could not be used: Read-only file system (os error '
        '30); nothing more will be done on this handle - open a new one, '
        'which replays what reached the file';
    const String panic =
        'brain_link_take panicked; this is a bug in the core, not in the '
        'caller';
    String said(BrainPoisoned error, {required bool catchingUp}) => linkSaid(
      error,
      other: 'the phone',
      self: 'tablet',
      catchingUp: catchingUp,
    );
    const BrainPoisoned noSpace = BrainPoisoned(
      'brain_link_take',
      full,
      unwritten: full,
    );
    const BrainPoisoned notWritable = BrainPoisoned(
      'brain_link_take',
      readOnly,
      unwritten: readOnly,
    );
    const BrainPoisoned panicked = BrainPoisoned('brain_link_take', panic);

    final Map<String, String> told = <String, String>{
      for (final bool catchingUp in <bool>[true, false])
        for (final BrainPoisoned error in <BrainPoisoned>[
          noSpace,
          notWritable,
          panicked,
        ])
          '${error.message} / catchingUp: $catchingUp': said(
            error,
            catchingUp: catchingUp,
          ),
    };
    expect(
      told.values.toSet(),
      hasLength(6),
      reason: 'six troubles, six sentences',
    );
    told.forEach((String what, String sentence) {
      for (final String core in <String>[
        'os error',
        'log file',
        'handle',
        'panicked',
        'bug',
        'Read-only',
        'No space left',
      ]) {
        expect(sentence, isNot(contains(core)), reason: what);
      }
    });

    expect(
      said(noSpace, catchingUp: true),
      'This tablet could not save what came. Free some space, then tap Catch '
      'up again.',
    );
    expect(
      said(notWritable, catchingUp: true),
      'This tablet could not save what came. Tap Catch up again.',
    );
    expect(
      said(panicked, catchingUp: true),
      'Saekhi stopped part way and is starting again. Tap Catch up once it is '
      'open.',
    );
    expect(
      said(noSpace, catchingUp: false),
      'This tablet is out of space. Free some space, then try again.',
    );
    expect(
      said(notWritable, catchingUp: false),
      'Saekhi could not save on this tablet just now. Try again.',
    );
    expect(
      said(panicked, catchingUp: false),
      'Saekhi stopped part way and is starting again. Try again once it is '
      'open.',
    );
  });

  test('a stopped core is told in words for what the reader was doing', () {
    const String full =
        'the log file could not be used: No space left on device (os error '
        '28); nothing more will be done on this handle - open a new one, '
        'which replays what reached the file';
    const String readOnly =
        'the log file could not be used: Read-only file system (os error '
        '30); nothing more will be done on this handle - open a new one, '
        'which replays what reached the file';
    // Every call after the one that stopped the handle says this; the Brain
    // keeps the write's own words beside it.
    const String stopped =
        'an earlier call on this handle panicked, or failed after taking ops '
        'into memory (a write to the log file that failed, say), so what it '
        'holds can no longer be trusted; open a new handle, which replays the '
        'log';
    const BrainPoisoned noSpace = BrainPoisoned(
      'brain_link_find',
      stopped,
      unwritten: full,
    );
    const BrainPoisoned notWritable = BrainPoisoned(
      'brain_link_find',
      stopped,
      unwritten: readOnly,
    );
    const BrainPoisoned panicked = BrainPoisoned('brain_link_find', stopped);
    expect(noSpace.outOfSpace, isTrue);
    expect(notWritable.outOfSpace, isFalse);
    expect(notWritable.unwritten, isNotNull);
    String said(BrainPoisoned error, {required bool catchingUp}) => linkSaid(
      error,
      other: 'the phone',
      self: 'tablet',
      catchingUp: catchingUp,
    );

    // Pairing, typing a device's new code, or a catch-up stopped before
    // anything came: nothing came, and the next step is not Catch up. Only a
    // full disk is told to free space - freeing it would not help the rest.
    expect(
      said(noSpace, catchingUp: false),
      'This tablet is out of space. Free some space, then try again.',
    );
    expect(
      said(notWritable, catchingUp: false),
      'Saekhi could not save on this tablet just now. Try again.',
    );
    expect(
      said(panicked, catchingUp: false),
      'Saekhi stopped part way and is starting again. Try again once it is '
      'open.',
    );
    // A catch-up with an answer to take: something came, and Catch up is the
    // next step.
    expect(
      said(noSpace, catchingUp: true),
      'This tablet could not save what came. Free some space, then tap Catch '
      'up again.',
    );
    expect(
      said(notWritable, catchingUp: true),
      'This tablet could not save what came. Tap Catch up again.',
    );
    expect(
      said(panicked, catchingUp: true),
      'Saekhi stopped part way and is starting again. Tap Catch up once it is '
      'open.',
    );
    // Told as for pairing unless the caller says it is a catch-up.
    for (final BrainPoisoned error in <BrainPoisoned>[
      noSpace,
      notWritable,
      panicked,
    ]) {
      expect(
        linkSaid(error, other: 'the phone', self: 'tablet'),
        said(error, catchingUp: false),
      );
    }
  });

  test('a stopped core says whether a write stopped it, and whether for want '
      'of space', () {
    const String full =
        'the log file could not be used: No space left on device (os error '
        '28); nothing more will be done on this handle - open a new one, '
        'which replays what reached the file';
    const String denied =
        'the log file could not be used: Input/output error (os error 5); '
        'nothing more will be done on this handle - open a new one, which '
        'replays what reached the file';
    expect(const BrainPoisoned('c', full, unwritten: full).outOfSpace, isTrue);
    expect(
      const BrainPoisoned('c', denied, unwritten: denied).outOfSpace,
      isFalse,
    );
    expect(const BrainPoisoned('c', 'panicked').unwritten, isNull);
    expect(const BrainPoisoned('c', 'panicked').outOfSpace, isFalse);
  });
}
