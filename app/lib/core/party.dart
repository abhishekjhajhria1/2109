/// Studying with somebody: the party host, from this phone (ADR-0096).
///
/// ## What travels, and what never does
///
/// - **To the host, once:** the reader's email (to sign in, and never shown to
///   anybody), and the public half of this phone's party key.
/// - **To the host, whenever Nogging opens and the reader shares anything:** what
///   they let the party see (`brain_shared`, ADR-0077) **sealed on this phone
///   once for each partner**, and the date. The host cannot open a box.
/// - **Never:** the log, anything countable, a partner's email, where anybody
///   is.
///
/// ## Who is in the party is the log's, how they are doing is the host's
///
/// The roster is ops (`PartnerPinned`, `PartnerReleased`), so it draws with no
/// network and travels in the reader's backup with the names they chose. Who
/// the host links this reader to is kept in step with it: somebody the host
/// newly links - because the reader's code was entered, or they entered
/// somebody's - is pinned under the name they offered; somebody the host no
/// longer links - because either of them let the other go - is released.
/// Consent to both was the code: showing one or entering one.
///
/// What a partner shares, and the day they were last here, are **the host's
/// answers, cached in memory and never on disk** (`projection/party.rs` says
/// why liveness must never be an op).
///
/// ## Secrets, in the keyring beside the AI key
///
/// The party secret (32 bytes from the platform's CSPRNG, ADR-0005) and the
/// session token live in [Secrets], never in the log: a log is archived, and a
/// key in it would be a key in every backup.
///
/// ## Nothing here throws
///
/// Every call answers a sentence for the screen or null for *done*. A host that
/// cannot be reached changes nothing on this phone.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'ai.dart' show Secrets;
import 'brain.dart';

/// Where this build's party host is, with no trailing slash. Empty when the
/// build has none, which switches the feature off: the rows on You are absent
/// rather than broken.
const String partyHostUrl = String.fromEnvironment('BRAIN_PARTY_URL');

/// The calls the party needs from the core. [Brain] provides them over FFI; a
/// test provides a literal.
abstract interface class PartyCore {
  /// `{partners: [{id, name}], grain, shares, any}` - from the log.
  String party();

  /// What the party may see, or `null`.
  String shared(DateTime now);

  String key(String secretHex);
  String seal(String secretHex, String theirPublic, String nonce, String text);
  String open(String secretHex, String theirPublic, String sealed);

  /// `{code, shown}`; throws [BrainError] with a sentence on a typo.
  String code(String typed);

  void pin(String partner, String name, DateTime at);
  void release(String partner, DateTime at);
}

/// [PartyCore] over the real core.
class BrainParty implements PartyCore {
  const BrainParty(this.brain);

  final Brain brain;

  @override
  String party() => brain.party();

  @override
  String shared(DateTime now) => brain.shared(now);

  @override
  String key(String secretHex) => brain.partyKey(secretHex);

  @override
  String seal(
    String secretHex,
    String theirPublic,
    String nonce,
    String text,
  ) => brain.partySeal(secretHex, theirPublic, nonce, text);

  @override
  String open(String secretHex, String theirPublic, String sealed) =>
      brain.partyOpen(secretHex, theirPublic, sealed);

  @override
  String code(String typed) => brain.partyCode(typed);

  @override
  void pin(String partner, String name, DateTime at) =>
      brain.pinPartner(partner, name, at);

  @override
  void release(String partner, DateTime at) =>
      brain.releasePartner(partner, at);
}

/// One request to the host, and its answer. The app's goes over HTTPS; a test
/// hands in its own.
abstract interface class PartyWire {
  Future<({int status, Object? body})> call(
    String method,
    String path, {
    Object? body,
    String? token,
  });
}

/// [PartyWire] over `dart:io`.
class HttpPartyWire implements PartyWire {
  HttpPartyWire(this.host);

  final String host;

  /// Nobody waits long on a party: a slow host is a host to try later.
  static const Duration _patience = Duration(seconds: 15);

  @override
  Future<({int status, Object? body})> call(
    String method,
    String path, {
    Object? body,
    String? token,
  }) async {
    final HttpClient http = HttpClient()
      ..connectionTimeout = _patience
      ..userAgent = 'constellation';
    try {
      final HttpClientRequest request = await http
          .openUrl(method, Uri.parse('$host$path'))
          .timeout(_patience);
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final HttpClientResponse response = await request.close().timeout(
        _patience,
      );
      final String text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_patience);
      Object? decoded;
      try {
        decoded = jsonDecode(text);
      } on FormatException {
        decoded = null;
      }
      return (status: response.statusCode, body: decoded);
    } finally {
      http.close(force: true);
    }
  }
}

/// Somebody this reader studies with, as the host last answered.
class Person {
  const Person({
    required this.id,
    required this.name,
    required this.public,
    required this.sharesWithMe,
    required this.iShareWith,
    required this.seen,
    required this.circles,
  });

  factory Person.parse(Map<String, dynamic> m) => Person(
    id: m['id'] is String ? m['id'] as String : '',
    name: m['name'] is String ? m['name'] as String : '',
    public: m['public'] is String ? m['public'] as String : null,
    sharesWithMe: m['sharesWithMe'] == true,
    iShareWith: m['iShareWith'] == true,
    seen: m['seen'] is String ? m['seen'] as String : null,
    circles: <String>[
      for (final Object? c in (m['circles'] as List?) ?? const <Object?>[])
        if (c is String) c,
    ],
  );

  final String id;

  /// What they offered to be called.
  final String name;

  /// Their party key's public half, or null before their phone sent it.
  final String? public;

  /// Whether they share with this reader.
  final bool sharesWithMe;

  /// Whether this reader shares with them.
  final bool iShareWith;

  /// The last day they were here, `YYYY-MM-DD` on their own phone - or null
  /// when they share nothing with this reader, or have not been since.
  final String? seen;

  /// The groups this reader and they are both in.
  final List<String> circles;
}

/// A group this reader is in.
class Circle {
  const Circle({required this.id, required this.name});

  final String id;
  final String name;
}

/// A code this phone asked for.
class Invitation {
  const Invitation({
    required this.code,
    required this.shown,
    required this.link,
    required this.kind,
    required this.circle,
    required this.expires,
  });

  final String code;

  /// Four, a dash, four: how a person reads it.
  final String shown;

  /// What the QR holds: the host's page for this code, which opens Nogging.
  final String link;

  /// `pair`, `guardian` or `group`.
  final String kind;

  /// The group's name, for a group.
  final String? circle;
  final DateTime expires;
}

/// Who a code is from, before the reader says yes.
class Preview {
  const Preview({
    required this.code,
    required this.kind,
    required this.name,
    required this.circle,
    required this.members,
  });

  final String code;
  final String kind;

  /// What the one asking offered to be called.
  final String name;
  final String? circle;

  /// Who is already in the group, alphabetically.
  final List<String> members;
}

/// What a partner shared, opened on this phone.
class Opened {
  const Opened({required this.shared, required this.day});

  /// `brain_shared`'s answer from their phone, exactly.
  final String shared;

  /// The day they sealed it, `YYYY-MM-DD`.
  final String day;
}

/// This phone's side of the party.
class Party extends ChangeNotifier {
  Party._(this._secrets, this._wire, this.host, this._random);

  /// Opens the keyring and reads back this phone's sign-in, if any.
  static Future<Party> open(
    Directory support, {
    String host = partyHostUrl,
    PartyWire? wire,
    Random? random,
  }) async {
    final Secrets secrets = await Secrets.open(support);
    return load(secrets, host: host, wire: wire, random: random);
  }

  /// [open], over a keyring already open. Tests hand one in.
  static Future<Party> load(
    Secrets secrets, {
    String host = partyHostUrl,
    PartyWire? wire,
    Random? random,
  }) async {
    final Party party = Party._(
      secrets,
      wire ?? HttpPartyWire(host),
      host,
      random ?? Random.secure(),
    );
    party._token = await secrets.get(_tokenName);
    party._email = await secrets.get(_emailName);
    party._secret = await secrets.get(_secretName);
    party._lastName = await secrets.get(_nameName);
    return party;
  }

  final Secrets _secrets;
  final PartyWire _wire;
  final Random _random;

  /// The host, or empty for a build without one.
  final String host;

  String? _token;
  String? _email;
  String? _secret;
  String? _lastName;

  List<Person> _people = const <Person>[];
  List<Circle> _circles = const <Circle>[];
  final Map<String, Opened> _opened = <String, Opened>{};
  bool _reached = false;

  /// Whether this build has a party host at all.
  bool get configured => host.isNotEmpty;

  /// Whether this phone is signed in.
  bool get signedIn => _token != null;

  /// The address signed in with, for the reader's own eyes only.
  String? get email => _email;

  /// The name this reader last offered, to offer again.
  String? get lastName => _lastName;

  /// Everybody the host links this reader with, alphabetically, as last
  /// answered. Empty before the host has answered this launch.
  List<Person> get people => _people;

  /// The groups this reader is in.
  List<Circle> get circles => _circles;

  /// Whether the host has answered since the app opened.
  bool get reached => _reached;

  /// What [partner] shared, opened, or null.
  Opened? openedFrom(String partner) => _opened[partner];

  /// The host's answer about [partner], or null.
  Person? person(String partner) {
    for (final Person p in _people) {
      if (p.id == partner) return p;
    }
    return null;
  }

  /// This phone's party fingerprint, for two people to compare by eye.
  String? fingerprint(PartyCore core) {
    final String? secret = _secret;
    if (secret == null) return null;
    try {
      return (_decode(core.key(secret))['fingerprint'] as String?);
    } on Object {
      return null;
    }
  }

  // ---- signing in ----------------------------------------------------------

  /// Asks for a code to be mailed to [email]. Null when it was sent.
  Future<String?> requestCode(String email) async {
    if (!configured) return _noHost;
    final ({int status, Object? body})? got = await _call(
      'POST',
      '/v1/sign-in',
      body: <String, String>{'email': email.trim()},
      signed: false,
    );
    if (got == null) return _unreached;
    return got.status == 200 ? null : _said(got.body);
  }

  /// Signs in with the code that was mailed. Null when signed in.
  Future<String?> signIn(
    PartyCore core,
    String email,
    String code,
    DateTime now,
  ) async {
    if (!configured) return _noHost;
    final ({int status, Object? body})? got = await _call(
      'POST',
      '/v1/sign-in/verify',
      body: <String, String>{'email': email.trim(), 'code': code.trim()},
      signed: false,
    );
    if (got == null) return _unreached;
    if (got.status != 200) return _said(got.body);
    final Map<String, dynamic> answer = _asMap(got.body);
    final String? token = answer['token'] as String?;
    if (token == null) return _unreached;
    _token = token;
    _email = email.trim().toLowerCase();
    await _secrets.put(_tokenName, token);
    await _secrets.put(_emailName, _email!);
    // One key pair per phone, made once and kept.
    String? secret = _secret;
    if (secret == null) {
      secret = _hex(32);
      await _secrets.put(_secretName, secret);
      _secret = secret;
    }
    final String public = _decode(core.key(secret))['public'] as String;
    await _call('PUT', '/v1/key', body: <String, String>{'public': public});
    await sync(core, now);
    notifyListeners();
    return null;
  }

  /// Signs this phone out. The roster stays in the log; the host stops
  /// hearing from this phone.
  Future<void> signOut() async {
    if (_token != null) await _call('POST', '/v1/sign-out');
    await _forgetSession();
  }

  /// Deletes the account on the host: every link, every box, every code.
  /// Null when it is gone.
  Future<String?> deleteAccount(PartyCore core, DateTime at) async {
    final ({int status, Object? body})? got = await _call('DELETE', '/v1/me');
    if (got == null) return _unreached;
    if (got.status != 200) return _said(got.body);
    for (final Object? p in _partners(core)) {
      if (p is Map<String, dynamic> && p['id'] is String) {
        core.release(p['id'] as String, at);
      }
    }
    await _forgetSession();
    return null;
  }

  Future<void> _forgetSession() async {
    _token = null;
    _email = null;
    _people = const <Person>[];
    _circles = const <Circle>[];
    _opened.clear();
    _reached = false;
    await _secrets.forget(_tokenName);
    await _secrets.forget(_emailName);
    notifyListeners();
  }

  // ---- codes -----------------------------------------------------------------

  /// A code for one person (`pair`), a guardian, or a group, under [name].
  Future<({Invitation? invitation, String? said})> invite(
    String kind,
    String name, {
    String? circleName,
    String? circleId,
  }) async {
    final ({int status, Object? body})? got = await _call(
      'POST',
      '/v1/invites',
      body: <String, Object?>{
        'kind': kind,
        'name': name,
        'circleName': ?circleName,
        'circle': ?circleId,
      },
    );
    if (got == null) return (invitation: null, said: _unreached);
    if (got.status != 200) return (invitation: null, said: _said(got.body));
    await _rememberName(name);
    final Map<String, dynamic> m = _asMap(got.body);
    final Object? circle = m['circle'];
    return (
      invitation: Invitation(
        code: m['code'] as String,
        shown: m['shown'] as String,
        link: m['link'] as String,
        kind: m['kind'] as String,
        circle: circle is Map<String, dynamic>
            ? circle['name'] as String?
            : null,
        expires: DateTime.fromMillisecondsSinceEpoch(
          (m['expires'] as num).toInt(),
        ),
      ),
      said: null,
    );
  }

  /// Who [typed] is from. The core reads the code first, so a typo is caught
  /// here before the host is asked.
  Future<({Preview? preview, String? said})> preview(
    PartyCore core,
    String typed,
  ) async {
    final String code;
    try {
      code = _decode(core.code(typed))['code'] as String;
    } on BrainError catch (e) {
      return (preview: null, said: _sentence(e.message));
    }
    final ({int status, Object? body})? got = await _call(
      'GET',
      '/v1/invites/$code',
    );
    if (got == null) return (preview: null, said: _unreached);
    if (got.status != 200) return (preview: null, said: _said(got.body));
    final Map<String, dynamic> m = _asMap(got.body);
    return (
      preview: Preview(
        code: code,
        kind: m['kind'] as String? ?? 'pair',
        name: m['name'] as String? ?? '',
        circle: m['circle'] as String?,
        members: <String>[
          for (final Object? n in (m['members'] as List?) ?? const <Object?>[])
            if (n is String) n,
        ],
      ),
      said: null,
    );
  }

  /// Says yes to a code, under [name]. Null when done.
  Future<String?> accept(
    PartyCore core,
    String code,
    String name,
    DateTime now,
  ) async {
    final ({int status, Object? body})? got = await _call(
      'POST',
      '/v1/invites/$code/accept',
      body: <String, String>{'name': name},
    );
    if (got == null) return _unreached;
    if (got.status != 200) return _said(got.body);
    await _rememberName(name);
    _take(core, _asMap(got.body), now);
    await _exchange(core, now);
    notifyListeners();
    return null;
  }

  // ---- letting go --------------------------------------------------------------

  /// Stops studying with [partner], both ways. Null when done.
  Future<String?> release(PartyCore core, String partner, DateTime at) async {
    final ({int status, Object? body})? got = await _call(
      'DELETE',
      '/v1/people/$partner',
    );
    if (got == null) return _unreached;
    if (got.status != 200) return _said(got.body);
    core.release(partner, at);
    _people = <Person>[
      for (final Person p in _people)
        if (p.id != partner) p,
    ];
    _opened.remove(partner);
    notifyListeners();
    return null;
  }

  /// Leaves a group, and everybody it brought. Null when done.
  Future<String?> leave(PartyCore core, Circle circle, DateTime now) async {
    final ({int status, Object? body})? got = await _call(
      'DELETE',
      '/v1/circles/${circle.id}/me',
    );
    if (got == null) return _unreached;
    if (got.status != 200) return _said(got.body);
    await sync(core, now);
    return null;
  }

  // ---- the everyday exchange -----------------------------------------------------

  /// Brings everything up to date: the roster in the log with the host's
  /// links, this reader's boxes on the host, and the partners' boxes opened
  /// here. Run when Nogging opens and when the party sheet does. Never throws.
  Future<void> sync(PartyCore core, DateTime now) async {
    if (!configured || !signedIn) return;
    final ({int status, Object? body})? got = await _call('GET', '/v1/party');
    if (got == null || got.status != 200) {
      if (got?.status == 401) await _forgetSession();
      return;
    }
    _take(core, _asMap(got.body), now);
    await _exchange(core, now);
    notifyListeners();
  }

  /// Reads the host's links into [_people] and keeps the log's roster in step.
  void _take(PartyCore core, Map<String, dynamic> answer, DateTime now) {
    _reached = true;
    _people = <Person>[
      for (final Object? p in (answer['people'] as List?) ?? const <Object?>[])
        if (p is Map<String, dynamic>) Person.parse(p),
    ];
    _circles = <Circle>[
      for (final Object? c in (answer['circles'] as List?) ?? const <Object?>[])
        if (c is Map<String, dynamic> &&
            c['id'] is String &&
            c['name'] is String)
          Circle(id: c['id'] as String, name: c['name'] as String),
    ];
    final Set<String> linked = <String>{for (final Person p in _people) p.id};
    final Set<String> pinned = <String>{};
    for (final Object? p in _partners(core)) {
      if (p is Map<String, dynamic> && p['id'] is String) {
        pinned.add(p['id'] as String);
      }
    }
    for (final Person p in _people) {
      if (!pinned.contains(p.id) && p.name.isNotEmpty) {
        core.pin(p.id, p.name, now);
      }
    }
    for (final String id in pinned) {
      if (!linked.contains(id)) core.release(id, now);
    }
  }

  /// Publishes this reader's boxes and collects the partners'.
  Future<void> _exchange(PartyCore core, DateTime now) async {
    final String? secret = _secret;
    if (secret == null) return;

    final String grain = _decode(core.party())['grain'] as String? ?? 'nothing';
    if (grain == 'nothing') {
      // Sharing is off: whatever was on the host goes.
      await _call('DELETE', '/v1/boxes');
    } else {
      final String shared = core.shared(now);
      if (shared.trim() != 'null') {
        final List<Map<String, String>> boxes = <Map<String, String>>[];
        for (final Person p in _people) {
          final String? theirs = p.public;
          if (!p.iShareWith || theirs == null) continue;
          try {
            final String sealed =
                _decode(core.seal(secret, theirs, _hex(24), shared))['sealed']
                    as String;
            boxes.add(<String, String>{'partner': p.id, 'sealed': sealed});
          } on Object {
            // A key that will not seal is a partner to skip, not a stop.
          }
        }
        await _call(
          'PUT',
          '/v1/boxes',
          body: <String, Object>{'day': _day(now), 'boxes': boxes},
        );
      }
    }

    final ({int status, Object? body})? got = await _call('GET', '/v1/boxes');
    if (got == null || got.status != 200) return;
    _opened.clear();
    for (final Object? b in (_asMap(got.body)['boxes'] as List?) ?? const []) {
      if (b is! Map<String, dynamic>) continue;
      final Person? from = person(b['from'] as String? ?? '');
      final String? theirs = from?.public;
      if (from == null || theirs == null) continue;
      try {
        _opened[from.id] = Opened(
          shared: core.open(secret, theirs, b['sealed'] as String),
          day: b['day'] as String? ?? '',
        );
      } on Object {
        // A box that will not open says nothing, rather than something false.
      }
    }
  }

  // ---- plumbing ------------------------------------------------------------------

  Future<({int status, Object? body})?> _call(
    String method,
    String path, {
    Object? body,
    bool signed = true,
  }) async {
    if (!configured) return null;
    try {
      return await _wire.call(
        method,
        path,
        body: body,
        token: signed ? _token : null,
      );
    } on Object {
      return null;
    }
  }

  Future<void> _rememberName(String name) async {
    _lastName = name;
    await _secrets.put(_nameName, name);
  }

  List<Object?> _partners(PartyCore core) {
    try {
      return (_decode(core.party())['partners'] as List?) ?? const <Object?>[];
    } on Object {
      return const <Object?>[];
    }
  }

  String _hex(int bytes) {
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < bytes; i++) {
      out.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return out.toString();
  }

  /// The reader's own date: a box carries the day and nothing finer.
  static String _day(DateTime now) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }

  static Map<String, dynamic> _decode(String json) => _asMap(jsonDecode(json));

  static Map<String, dynamic> _asMap(Object? v) =>
      v is Map<String, dynamic> ? v : <String, dynamic>{};

  static String _said(Object? body) {
    final Object? error = _asMap(body)['error'];
    return error is String ? error : _unreached;
  }

  /// The core's sentence, with its first letter raised.
  static String _sentence(String message) {
    if (message.isEmpty) return 'That is not a code.';
    final String first = message[0].toUpperCase();
    final String rest = message.substring(1);
    return rest.endsWith('.') ? '$first$rest' : '$first$rest.';
  }

  static const String _unreached =
      'The server could not be reached, so nothing changed. Try again with a '
      'connection.';
  static const String _noHost = 'This build of Nogging has no party server.';

  static const String _tokenName = 'party-token';
  static const String _emailName = 'party-email';
  static const String _secretName = 'party-secret';
  static const String _nameName = 'party-name';
}

/// How a partner's last day reads, against this reader's own today: *here
/// today*, *here yesterday*, *last here Tuesday*, or *not here this week* -
/// a day and nothing finer (ADR-0033's liveness).
String presence(String? seen, DateTime now) {
  if (seen == null) return '';
  final DateTime? day = DateTime.tryParse(seen);
  if (day == null) return '';
  final DateTime today = DateTime(now.year, now.month, now.day);
  final int ago = today
      .difference(DateTime(day.year, day.month, day.day))
      .inDays;
  if (ago <= 0) return 'Here today';
  if (ago == 1) return 'Here yesterday';
  if (ago < 7) {
    const List<String> days = <String>[
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return 'Last here ${days[day.weekday - 1]}';
  }
  return 'Not here this week';
}
