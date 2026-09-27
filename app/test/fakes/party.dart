/// A pretend core and a pretend party host, for the party's tests and the
/// camera (ADR-0096). The real pair is driven end to end in
/// `party/test/host.cjs`; these answer in exactly their shapes.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/ai.dart' show Secrets;
import 'package:constellation/core/brain.dart' show BrainError;
import 'package:constellation/core/party.dart';

/// A core with a roster, a grain and a pretend seal: `box(<secret>→<public>):`
/// and the text, so a test can see who sealed what for whom.
class FakeCore implements PartyCore {
  final Map<String, String> pinned = <String, String>{};
  final List<String> released = <String>[];
  String grain = 'nothing';
  String sharedJson = '{"grain":"shape","concepts":[{"id":"a"}],"edges":[]}';

  @override
  String party() => jsonEncode(<String, Object>{
    'partners': <Map<String, String>>[
      for (final MapEntry<String, String> e in pinned.entries)
        <String, String>{'id': e.key, 'name': e.value},
    ],
    'grain': grain,
  });

  @override
  String shared(DateTime now) => grain == 'nothing' ? 'null' : sharedJson;

  @override
  String key(String secretHex) => jsonEncode(<String, String>{
    'public': 'pub-${secretHex.substring(0, 6)}',
    'fingerprint': '1234 5678 9012',
  });

  @override
  String seal(
    String secretHex,
    String theirPublic,
    String nonce,
    String text,
  ) => jsonEncode(<String, String>{'sealed': 'box($theirPublic):$text'});

  @override
  String open(String secretHex, String theirPublic, String sealed) {
    if (!sealed.startsWith('box(')) throw const BrainError('open', 'no');
    return sealed.substring(sealed.indexOf('):') + 2);
  }

  @override
  String code(String typed) {
    final String clean = typed.replaceAll('-', '').toUpperCase();
    if (clean.length != 8) {
      throw BrainError('party_code', 'that is not a code: "$typed"');
    }
    if (clean.endsWith('X')) {
      throw const BrainError(
        'party_code',
        'that code has a typo in it - check it against the phone',
      );
    }
    return jsonEncode(<String, String>{
      'code': clean,
      'shown': '${clean.substring(0, 4)}-${clean.substring(4)}',
    });
  }

  @override
  void pin(String partner, String name, DateTime at) => pinned[partner] = name;

  @override
  void release(String partner, DateTime at) {
    pinned.remove(partner);
    released.add(partner);
  }
}

/// A host that answers like `party/src/handler.mjs`, for one reader, and
/// records what it was asked.
class FakeWire implements PartyWire {
  final List<String> asked = <String>[];
  final List<Object?> bodies = <Object?>[];
  List<Map<String, Object?>> people = <Map<String, Object?>>[];
  List<Map<String, Object?>> boxes = <Map<String, Object?>>[];
  bool down = false;

  @override
  Future<({int status, Object? body})> call(
    String method,
    String path, {
    Object? body,
    String? token,
  }) async {
    if (down) throw const SocketException('no network');
    asked.add('$method $path');
    bodies.add(body);
    switch ('$method $path') {
      case 'POST /v1/sign-in':
        return (status: 200, body: <String, Object>{'sent': true});
      case 'POST /v1/sign-in/verify':
        final Map<String, dynamic> b = body! as Map<String, dynamic>;
        return b['code'] == '123456'
            ? (
                status: 200,
                body: <String, Object>{'token': 'a' * 64, 'reader': 'me'},
              )
            : (
                status: 401,
                body: <String, Object>{
                  'error':
                      'That is not the code. Check the email and try again.',
                },
              );
      case 'PUT /v1/key':
      case 'DELETE /v1/boxes':
      case 'DELETE /v1/me':
        return (status: 200, body: <String, Object>{'ok': true});
      case 'GET /v1/party':
        return (
          status: 200,
          body: <String, Object>{'people': people, 'circles': <Object>[]},
        );
      case 'PUT /v1/boxes':
        return (status: 200, body: <String, Object>{'kept': 1});
      case 'GET /v1/boxes':
        return (status: 200, body: <String, Object>{'boxes': boxes});
      case 'POST /v1/invites':
        return (
          status: 200,
          body: <String, Object?>{
            'code': '7K2M9QXD',
            'shown': '7K2M-9QXD',
            'link': 'https://party.example/j/7K2M9QXD',
            'kind': (body! as Map<String, dynamic>)['kind'],
            'circle': null,
            'expires': 1790467200000,
          },
        );
    }
    if (path.startsWith('/v1/invites/') && method == 'GET') {
      return (
        status: 200,
        body: <String, Object>{
          'kind': 'pair',
          'name': 'Asha',
          'members': <Object>[],
          'public': 'pub-asha',
        },
      );
    }
    if (path.startsWith('/v1/invites/') && path.endsWith('/accept')) {
      people = <Map<String, Object?>>[ashaAnswer(), ...people];
      return (
        status: 200,
        body: <String, Object>{'people': people, 'circles': <Object>[]},
      );
    }
    if (path.startsWith('/v1/people/')) {
      return (status: 200, body: <String, Object>{'ok': true});
    }
    return (status: 404, body: <String, Object>{'error': 'Nothing here.'});
  }
}

Map<String, Object?> ashaAnswer({bool shares = true, String? seen}) =>
    <String, Object?>{
      'id': 'asha',
      'name': 'Asha',
      'public': 'pub-asha',
      'sharesWithMe': shares,
      'iShareWith': true,
      'seen': seen,
      'circles': <Object>[],
    };

/// A party signed in against a [FakeWire], its keyring in a temporary
/// directory. Run it inside `tester.runAsync`: the keyring is a real file.
Future<(Party, FakeWire)> signedInParty(FakeCore core, DateTime now) async {
  final Directory dir = Directory.systemTemp.createTempSync('party-');
  final FakeWire wire = FakeWire();
  final Party party = await Party.load(
    await Secrets.open(dir),
    host: 'https://party.example',
    wire: wire,
  );
  await party.requestCode('me@example.test');
  await party.signIn(core, 'me@example.test', '123456', now);
  return (party, wire);
}
