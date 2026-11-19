/// Connectors, from the phone's side (ADR-0089): what is sent, what never is,
/// and what happens when the host says no or is not there.
///
/// A real HTTP server on the loopback address stands in for the host, and a
/// literal stands in for the core - sealing is proved in Rust
/// (`crates/link/src/lend.rs`) and end to end in `connect/test/host.cjs`. What
/// only this file can prove is the phone's half: which requests go, carrying
/// what, and what is kept or forgotten afterwards.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:constellation/core/ai.dart';
import 'package:constellation/core/lending.dart';
import 'package:flutter_test/flutter_test.dart';

/// The core, as a literal: which connectors the log says are open, and a
/// "seal" that is plainly not a seal but keeps the slot honest.
class _Core implements LendingCore {
  final Map<String, bool> open = <String, bool>{
    'studied': false,
    'notes': false,
  };
  final List<String> allowed = <String>[];

  @override
  String connectors() => jsonEncode(open);

  @override
  String copyOf(String connector, DateTime now) =>
      open[connector] == true ? '{"connector":"$connector","due":3}' : 'null';

  @override
  String seal(String secretHex, String nonceHex, String copy) =>
      jsonEncode(<String, String>{
        'slot': 'slot-${secretHex.substring(0, 8)}',
        'body': base64.encode(utf8.encode('sealed:$copy')),
      });

  @override
  String slot(String secretHex) =>
      jsonEncode(<String, String>{'slot': 'slot-${secretHex.substring(0, 8)}'});

  @override
  void allow(String connector, bool granted, DateTime at) {
    allowed.add('$connector=$granted');
    open[connector] = granted;
  }
}

/// One request the host received.
typedef _Seen = ({String method, String path, String auth, String body});

class _Host {
  _Host._(this._server);

  static Future<_Host> start() async =>
      _Host._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0))
        .._listen();

  final HttpServer _server;
  final List<_Seen> seen = <_Seen>[];

  /// What the next responses say.
  int status = 204;

  String get origin => 'http://127.0.0.1:${_server.port}';

  void _listen() {
    _server.listen((HttpRequest request) async {
      final String body = await utf8.decoder.bind(request).join();
      seen.add((
        method: request.method,
        path: request.uri.path,
        auth: request.headers.value(HttpHeaders.authorizationHeader) ?? '',
        body: body,
      ));
      request.response.statusCode = status;
      await request.response.close();
    });
  }

  Future<void> stop() => _server.close(force: true);
}

void main() {
  // The keyring asks the platform first; in a test there is none, and it falls
  // back to a file exactly as it does on a desktop.
  TestWidgetsFlutterBinding.ensureInitialized();

  // And the binding swaps in an HttpClient that answers 400 to everything.
  // This file is about real requests to a real server, so it takes that back
  // (`updates_test.dart` does the same).
  setUpAll(() => HttpOverrides.global = null);

  late Directory dir;
  late _Host host;
  late _Core core;
  final DateTime now = DateTime.utc(2026, 9, 25, 9);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('lending');
    host = await _Host.start();
    core = _Core();
  });

  tearDown(() async {
    await host.stop();
    await dir.delete(recursive: true);
  });

  Future<Lender> lender({String? origin}) async => Lender.load(
    await Secrets.open(dir),
    host: origin ?? host.origin,
    random: Random(7),
  );

  test('a build with no host sends nothing, whatever the log says', () async {
    final Lender quiet = await lender(origin: '');
    core.open['studied'] = true;
    expect(quiet.configured, isFalse);
    expect(await quiet.publish(core, now), 0);
    expect(host.seen, isEmpty);
  });

  test(
    'turning on records the grant and publishes a sealed copy at once',
    () async {
      final Lender lending = await lender();
      final String? address = await lending.turnOn(core, 'studied', now);

      expect(core.allowed, <String>['studied=true']);
      expect(address, startsWith('${host.origin}/mcp/studied/'));
      final String read = address!.split('/').last;
      expect(read, matches(RegExp(r'^[0-9a-f]{64}$')));

      // A knock at the front door first, then the copy.
      expect(host.seen.first.method, 'GET');
      final List<_Seen> writes = host.seen
          .where((_Seen s) => s.method != 'GET')
          .toList();
      expect(
        writes,
        hasLength(1),
        reason: 'the address has to work when pasted',
      );
      final _Seen put = writes.single;
      expect(put.method, 'PUT');
      expect(put.path, '/copy/slot-${read.substring(0, 8)}');
      final Map<String, dynamic> sent =
          jsonDecode(put.body) as Map<String, dynamic>;
      expect(sent['kind'], 'studied');
      expect(
        utf8.decode(base64.decode(sent['body'] as String)),
        contains('"due":3'),
      );

      final String write = put.auth.replaceFirst('Bearer ', '');
      expect(write, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(
        write,
        isNot(read),
        reason: 'an app holding the address must not be able to write',
      );
    },
  );

  test('the address itself never goes to the host', () async {
    final Lender lending = await lender();
    final String read = (await lending.turnOn(
      core,
      'studied',
      now,
    ))!.split('/').last;
    await lending.publish(core, now);
    for (final _Seen s in host.seen) {
      expect('${s.path} ${s.auth} ${s.body}', isNot(contains(read)));
    }
  });

  test('only the connector that is open is published', () async {
    final Lender lending = await lender();
    await lending.turnOn(core, 'notes', now);
    host.seen.clear();
    await lending.publish(core, now);
    expect(host.seen.map((s) => jsonDecode(s.body)['kind']), <String>['notes']);
  });

  test('coming back refreshes at most once an hour (ADR-0175)', () async {
    final Lender lending = await lender();
    await lending.turnOn(core, 'notes', now);
    host.seen.clear();
    await lending.publish(core, now);
    expect(host.seen, hasLength(1));
    // Back within the hour: nothing goes.
    expect(
      await lending.publishIfStale(core, now.add(const Duration(minutes: 40))),
      0,
    );
    expect(host.seen, hasLength(1));
    // Back after it: a fresh copy.
    await lending.publishIfStale(core, now.add(const Duration(minutes: 61)));
    expect(host.seen, hasLength(2));
  });

  test('the secrets outlive the app, in the keyring and not the log', () async {
    final String? before = await (await lender()).turnOn(core, 'studied', now);
    final Lender reopened = await lender();
    expect(reopened.address('studied'), before);
    expect(
      File(
        '${dir.path}${Platform.pathSeparator}keyring.json',
      ).readAsStringSync(),
      contains('connector-studied-write'),
    );
  });

  test(
    'turning off deletes the copy, and forgets the address once the host agrees',
    () async {
      final Lender lending = await lender();
      await lending.turnOn(core, 'studied', now);
      host.seen.clear();

      host.status = 500;
      await lending.turnOff(core, 'studied', now);
      expect(
        core.allowed.last,
        'studied=false',
        reason: 'the withdrawal is recorded at once',
      );
      expect(host.seen.single.method, 'DELETE');
      expect(
        lending.address('studied'),
        isNotNull,
        reason:
            'a delete that failed keeps the secrets, so the next launch tries again',
      );

      host.status = 204;
      await lending.publish(core, now);
      expect(lending.address('studied'), isNull);
      expect(
        (await lender()).address('studied'),
        isNull,
        reason: 'and forgets them for good',
      );
    },
  );

  test(
    'turning on again retires the old address first, or changes nothing',
    () async {
      final Lender lending = await lender();
      final String? first = await lending.turnOn(core, 'studied', now);

      host.status = 500;
      expect(await lending.turnOn(core, 'studied', now), isNull);
      expect(lending.address('studied'), first, reason: 'nothing changed');
      expect(core.allowed, <String>[
        'studied=true',
      ], reason: 'and no second grant was written');

      host.status = 204;
      host.seen.clear();
      final String? second = await lending.turnOn(core, 'studied', now);
      expect(second, isNot(first));
      expect(
        host.seen.first.method,
        'DELETE',
        reason: 'the old copy goes before the new one',
      );
      expect(host.seen.last.method, 'PUT');
    },
  );

  test(
    'nothing is written, and no address made, while the host is not there',
    () async {
      final Lender lending = await lender();
      host.status = 404;
      expect(await lending.turnOn(core, 'studied', now), isNull);
      expect(
        core.allowed,
        isEmpty,
        reason: 'no grant for an address that would open nothing',
      );
      expect(lending.address('studied'), isNull);
      expect(host.seen.map((s) => s.method), <String>['GET']);
    },
  );

  test('an unreachable host is not an error anybody sees', () async {
    final Lender lending = await lender();
    await lending.turnOn(core, 'studied', now);
    await host.stop();
    expect(await lending.publish(core, now), 0);
    expect(await lending.turnOn(core, 'studied', now), isNull);
  });
}
