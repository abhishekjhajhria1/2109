/// Connectors: what an AI app the reader connected may read, published from
/// this phone (ADR-0089).
///
/// ## The one network call in this app that sends something about the reader
///
/// `updates.dart` fetches the syllabus and sends nothing but the name of what
/// it wants. This file is the other direction, and it exists only because the
/// reader asked for it twice over: once by turning a connector on (an op, so
/// the consent is in the log and auditable), and once by pasting the address
/// into their own AI app. Until both have happened nothing here sends anything,
/// and a build without `BRAIN_CONNECT_URL` has no connector host at all, so the
/// rows on You are absent rather than broken.
///
/// ## What is sent, and what is never sent
///
/// - **Sent:** the core's own answer for an open connector (`brain_studied`,
///   `brain_written` or `brain_day_copy`), sealed on this phone with a key only the address holds
///   (`crates/link/src/lend.rs`), filed under a slot derived from that key.
///   The host cannot open it. What the answer contains is decided in one place,
///   `crates/core/src/connect.rs`, and never includes the syllabus text.
/// - **Never sent:** the address's secret, except inside the address the
///   reader hands their own app; the log; anything for a connector that is
///   closed.
///
/// ## Two secrets per connector, kept in the keyring, never in the log
///
/// The **read** secret is the end of the address. The **write** secret proves
/// to the host that a publish comes from this phone, so an app holding the
/// address can read and never write. Both are minted here from the platform's
/// CSPRNG (ADR-0005: randomness arrives from the edge) and kept beside the AI
/// key in the keystore. They are not ops: a log is archived and synced, and a
/// bearer secret in it would be a secret in every backup.
///
/// ## Nothing here throws, and nothing here blocks a screen
///
/// Publishing runs after the first frame, beside the syllabus refresh, and
/// every failure is the same failure: the host keeps the last copy it had, the
/// copy says how old it is, and the next launch tries again.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'ai.dart';
import 'brain.dart';

/// Where this build's connector host is, with no trailing slash. Empty when
/// the build has none, which switches the whole feature off.
const String connectHostUrl = String.fromEnvironment('BRAIN_CONNECT_URL');

/// The three connectors, in the order You lists them (ADR-0089, ADR-0175).
const List<String> connectorNames = <String>['day', 'studied', 'notes'];

/// The calls a publish needs from the core. [Brain] provides them over FFI; a
/// test provides a literal.
abstract interface class LendingCore {
  /// `{studied, notes, day}`: which connectors are open.
  String connectors();

  /// The answer for [connector] at [now], or `null` while it is closed.
  String copyOf(String connector, DateTime now);

  /// `{slot, body}`: [copy] sealed for the connector whose secret this is.
  String seal(String secretHex, String nonceHex, String copy);

  /// `{slot}`: where the copy for this secret is filed.
  String slot(String secretHex);

  /// Records the grant or its withdrawal.
  void allow(String connector, bool granted, DateTime at);
}

/// [LendingCore] over the real core.
class BrainLending implements LendingCore {
  const BrainLending(this.brain, {this.phone = '{}'});

  final Brain brain;

  /// What the phone read today, for the day's copy (ADR-0175).
  final String phone;

  @override
  String connectors() => brain.connectors();

  @override
  String copyOf(String connector, DateTime now) => switch (connector) {
    'studied' => brain.studied(now),
    'day' => brain.dayCopy(now, phone),
    _ => brain.written(now),
  };

  @override
  String seal(String secretHex, String nonceHex, String copy) =>
      brain.lendSeal(secretHex, nonceHex, copy);

  @override
  String slot(String secretHex) => brain.lendSlot(secretHex);

  @override
  void allow(String connector, bool granted, DateTime at) =>
      brain.allowConnector(connector, granted, at);
}

/// One connector's two secrets.
typedef Lent = ({String read, String write});

/// What this phone holds for its connectors, and the calls that publish them.
class Lender {
  Lender._(this._secrets, this._held, this._host, this._random);

  /// Opens the keyring and reads back any connectors this phone set up.
  static Future<Lender> open(
    Directory support, {
    String host = connectHostUrl,
    Random? random,
  }) async {
    final Secrets secrets = await Secrets.open(support);
    return load(secrets, host: host, random: random);
  }

  /// [open], over a keyring already open. Tests hand one in.
  static Future<Lender> load(
    Secrets secrets, {
    String host = connectHostUrl,
    Random? random,
  }) async {
    final Map<String, Lent> held = <String, Lent>{};
    for (final String which in connectorNames) {
      final String? read = await secrets.get(_readName(which));
      final String? write = await secrets.get(_writeName(which));
      if (read != null && write != null) {
        held[which] = (read: read, write: write);
      }
    }
    return Lender._(secrets, held, host, random ?? Random.secure());
  }

  final Secrets _secrets;
  final Map<String, Lent> _held;
  final String _host;
  final Random _random;

  /// How long a publish may take. Nobody is waiting on it.
  static const Duration _patience = Duration(seconds: 20);

  /// Whether this build has a connector host at all.
  bool get configured => _host.isNotEmpty;

  /// The address an AI app is given for [connector], or null when this phone
  /// has not made one.
  String? address(String connector) {
    final Lent? lent = _held[connector];
    if (lent == null || !configured) return null;
    return '$_host/mcp/$connector/${lent.read}';
  }

  /// Turns [connector] on: records the grant, mints its secrets, and publishes
  /// the first copy so the address works the moment it is pasted. Answers the
  /// address.
  Future<String?> turnOn(
    LendingCore core,
    String connector,
    DateTime at, {
    HttpClient? client,
  }) async {
    // **A fresh address every time a connector is turned on**, and any address
    // this phone still holds for it is retired first. Whoever held the last
    // one was cut off when it was turned off and must stay cut off; a copy left
    // behind under the old slot would still open for them.
    //
    // If that cannot be done, nothing changes and the answer is null: turning a
    // connector on needs the host anyway, since an address is worth nothing
    // until its first copy is there.
    final Lent? old = _held[connector];
    if (old != null) {
      bool retired;
      try {
        retired = await _using(
          client,
          (HttpClient http) => _retire(http, core, connector, old),
        );
      } on Object {
        retired = false;
      }
      if (!retired) return null;
    }
    // **Nothing is written until the host answers.** A grant recorded and an
    // address handed out while the host is unreachable would be an address
    // that opens nothing, shown to somebody about to paste it into their app.
    bool reachable;
    try {
      reachable = await _using(client, _answers);
    } on Object {
      reachable = false;
    }
    if (!reachable) return null;
    core.allow(connector, true, at);
    final Lent lent = (read: _hex(32), write: _hex(32));
    await _secrets.put(_readName(connector), lent.read);
    await _secrets.put(_writeName(connector), lent.write);
    _held[connector] = lent;
    await publish(core, at, client: client);
    return address(connector);
  }

  /// Turns [connector] off: records the withdrawal, deletes the copy from the
  /// host, and forgets the secrets, so the address stops working.
  Future<void> turnOff(
    LendingCore core,
    String connector,
    DateTime at, {
    HttpClient? client,
  }) async {
    core.allow(connector, false, at);
    await publish(core, at, client: client);
  }

  /// When this run last published, for [publishIfStale]. In memory only: a
  /// fresh launch publishes anyway.
  DateTime? _publishedAt;

  /// The least time between two refreshes on coming back to the app. The
  /// host's free store takes about a thousand writes a day for everybody
  /// (ADR-0162), and a copy says how old it is, so once an hour is enough
  /// for *Your day* (ADR-0175) to read today rather than this morning.
  static const Duration refreshEvery = Duration(hours: 1);

  /// [publish], unless this run published within [refreshEvery]. Called when
  /// the reader comes back to the app; nothing at all for a reader who set
  /// up no connector.
  Future<int> publishIfStale(
    LendingCore core,
    DateTime now, {
    HttpClient? client,
  }) async {
    final DateTime? last = _publishedAt;
    if (last != null && now.difference(last) < refreshEvery) return 0;
    return publish(core, now, client: client);
  }

  /// Brings the host up to date with the log: a fresh copy for every open
  /// connector this phone holds secrets for, and a delete for every one that
  /// was closed. Answers how many requests the host accepted. Never throws.
  Future<int> publish(
    LendingCore core,
    DateTime now, {
    HttpClient? client,
  }) async {
    if (!configured || _held.isEmpty) return 0;
    _publishedAt = now;
    try {
      final Map<String, dynamic> open = _decode(core.connectors());
      return await _using(client, (HttpClient http) async {
        int accepted = 0;
        for (final String which in connectorNames) {
          final Lent? lent = _held[which];
          if (lent == null) continue;
          try {
            final bool ok = open[which] == true
                ? await _refresh(http, core, which, lent, now)
                // Closed in the log - here or on another device - so the copy
                // goes and so do the secrets.
                : await _retire(http, core, which, lent);
            if (ok) accepted++;
          } on Object {
            // One connector failing is no reason to skip the other.
          }
        }
        return accepted;
      });
    } on Object {
      return 0;
    }
  }

  /// Seals the current answer for [which] and puts it in its slot.
  Future<bool> _refresh(
    HttpClient http,
    LendingCore core,
    String which,
    Lent lent,
    DateTime now,
  ) async {
    final String copy = core.copyOf(which, now);
    if (copy.trim() == 'null') return false;
    final Map<String, dynamic> sealed = _decode(
      core.seal(lent.read, _hex(24), copy),
    );
    final int status = await _send(
      http,
      'PUT',
      '/copy/${sealed['slot']}',
      lent.write,
      jsonEncode(<String, String>{
        'kind': which,
        'body': sealed['body'] as String,
      }),
    );
    return status == 204;
  }

  /// Deletes [which]'s copy and forgets its secrets - **only once the host has
  /// said yes.** A delete that fails keeps them, so the next launch tries again
  /// rather than leaving a copy this phone can no longer prove it owns.
  Future<bool> _retire(
    HttpClient http,
    LendingCore core,
    String which,
    Lent lent,
  ) async {
    final String slot = _decode(core.slot(lent.read))['slot'] as String;
    final int status = await _send(
      http,
      'DELETE',
      '/copy/$slot',
      lent.write,
      null,
    );
    if (status != 204) return false;
    if (identical(_held[which], lent)) _held.remove(which);
    await _secrets.forget(_readName(which));
    await _secrets.forget(_writeName(which));
    return true;
  }

  /// Runs [work] over [client], or over one made and closed for the purpose.
  Future<T> _using<T>(
    HttpClient? client,
    Future<T> Function(HttpClient) work,
  ) async {
    final HttpClient http =
        client ??
        (HttpClient()
          ..connectionTimeout = _patience
          ..userAgent = 'constellation');
    try {
      return await work(http);
    } finally {
      if (client == null) http.close(force: true);
    }
  }

  /// Whether the host is there at all: its front door answers.
  Future<bool> _answers(HttpClient http) async {
    final HttpClientRequest request = await http
        .getUrl(Uri.parse('$_host/'))
        .timeout(_patience);
    final HttpClientResponse response = await request.close().timeout(
      _patience,
    );
    await response.drain<void>();
    return response.statusCode >= 200 && response.statusCode < 300;
  }

  Future<int> _send(
    HttpClient http,
    String method,
    String path,
    String write,
    String? body,
  ) async {
    final HttpClientRequest request = await http
        .openUrl(method, Uri.parse('$_host$path'))
        .timeout(_patience);
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $write');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(body);
    }
    final HttpClientResponse response = await request.close().timeout(
      _patience,
    );
    await response.drain<void>();
    return response.statusCode;
  }

  String _hex(int bytes) {
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < bytes; i++) {
      out.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return out.toString();
  }

  static Map<String, dynamic> _decode(String json) {
    final Object? decoded = jsonDecode(json);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  static String _readName(String connector) => 'connector-$connector-read';
  static String _writeName(String connector) => 'connector-$connector-write';
}
