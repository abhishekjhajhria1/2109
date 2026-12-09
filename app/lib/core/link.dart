/// Another of the reader's devices on the same network (ADR-0069, link v2).
///
/// One device listens and shows a code; the other types the code and calls. A
/// browser only ever calls. A phone or tablet listens - for a browser, or for
/// another of the reader's own devices - and since link v2 it can call one too
/// ([LinkCaller]). This file is the socket, and what is kept beside it: this
/// device's key, and the devices it has pinned with two cursors each.
/// **Everything that has to be right is in the core** — the code, which
/// address it carries, the commitment, the six digits, what is sealed, which
/// ops cross and how far each cursor moves. Nothing here decides anything.
///
/// **Only while the app is open.** Android stops background servers and iOS
/// will not accept connections for an app in the background, so the listener
/// starts when the app comes to the front and stops when it leaves. That is
/// also when the reader can see the digits they are being asked to compare.
///
/// **Catching up is by tap** (the owner, 4 Oct 2026: "notify, then tap to
/// sync"), and once right after pairing. Nothing here runs on a timer between
/// two apps. The browser still reaches the phone on its own every fifteen
/// minutes; that predates the rule, and it is the browser's.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data' show BytesBuilder;
import 'dart:ui' show FlutterView, PlatformDispatcher;

import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'brain.dart';

/// The first port a listener tries. The core knows the same number.
const int portBase = 47310;

/// How many ports it may try, and the code can carry.
const int portSlots = 8;

/// How many ops one page carries, either way.
const int linkPage = 500;

/// The most pages one catch-up asks for before it stops and says so.
const int linkRounds = 25;

/// How long a caller waits for the other device to pick up. A device that
/// is not there is said quickly; nothing is lost by saying it.
const Duration linkConnect = Duration(seconds: 4);

/// How long it waits for an answer once connected: the other device may be
/// merging a full page before it answers.
const Duration linkPatience = Duration(seconds: 30);

/// The most a listener reads of one request, in bytes. A page of
/// [linkPage] ops sealed is far below it; the cap is there because anything
/// on the same Wi-Fi can dial the listener, and a body read without one is
/// memory a stranger chooses. The same number the server gives a blob.
const int linkBodyCap = 64 * 1024 * 1024;

/// The most bodies a listener reads at once. Past it a call is answered
/// "busy" before a byte of it is read, so what a crowd can make it hold is
/// this many times [linkBodyCap] and no more. Two of the reader's devices
/// and a browser calling at the same moment is three.
const int linkBodiesAtOnce = 4;

/// The most bodies a listener reads at once from one address: half of
/// [linkBodiesAtOnce], so one device on the Wi-Fi that sends slowly can never
/// hold every place. Two, not one, because two of the reader's own callers
/// can share an address - the browser and the app on one laptop, or the
/// browser pairing while its own catch-up runs.
const int linkBodiesPerAddress = 2;

/// The one role a pinned device has today: **one of the reader's own**, whose
/// record and this one's are the same record. Only an own device may trade
/// ops. A friend, one day, gets a role and a key label of its own (ADR-0190).
const String ownRole = 'own';

/// The kind a browser gives, and the only kind that is not one of Saekhi's
/// apps.
const String browserKind = 'browser';

/// Whether a device of [kind] is one of Saekhi's apps - a phone, a tablet, a
/// laptop - whose record joining makes one with this one's. A kind this build
/// has never heard of is treated as an app, because the warning that goes with
/// one is the safer thing to show.
bool isAppKind(String kind) => kind != browserKind;

/// A plain word for a kind: what a device calls itself when it pairs.
String kindName(String kind) => switch (kind) {
  'phone' => 'Phone',
  'tablet' => 'Tablet',
  'laptop' => 'Laptop',
  browserKind => 'Browser',
  _ => 'Device',
};

/// The kind as a sentence names it: `the phone`, `the browser`.
String theKind(String kind) => switch (kind) {
  'phone' => 'the phone',
  'tablet' => 'the tablet',
  'laptop' => 'the laptop',
  browserKind => 'the browser',
  _ => 'the other device',
};

/// The kind as a sentence opens with it: `A phone`, `A browser`.
String aKind(String kind) => switch (kind) {
  'phone' => 'A phone',
  'tablet' => 'A tablet',
  'laptop' => 'A laptop',
  browserKind => 'A browser',
  _ => 'Another device',
};

/// What this device is: a phone, or a tablet when its shortest side is 600 or
/// more - the same ruler the portrait lock in `main.dart` uses - and a laptop
/// anywhere that is not a phone's system.
String thisDeviceKind() {
  if (!(Platform.isAndroid || Platform.isIOS)) return 'laptop';
  final Iterable<FlutterView> views = PlatformDispatcher.instance.views;
  if (views.isEmpty) return 'phone';
  final FlutterView view = views.first;
  final double shortest =
      (view.physicalSize / view.devicePixelRatio).shortestSide;
  return shortest >= 600 ? 'tablet' : 'phone';
}

String? _text(Map<String, dynamic> row, String key) {
  final Object? value = row[key];
  return value is String ? value : null;
}

int _whole(Map<String, dynamic> row, String key) =>
    (row[key] is num ? (row[key] as num).toInt() : null) ?? 0;

DateTime? _when(Map<String, dynamic> row, String key) => row[key] is num
    ? DateTime.fromMillisecondsSinceEpoch((row[key] as num).toInt())
    : null;

/// A device this one has pinned, after a reader compared six digits on both.
///
/// Pins are mutual: the key both use is worked out from both public keys, so
/// whichever device showed the code, either may call the other. Only the
/// caller keeps cursors, so a pin made by listening holds zeros until this
/// device calls.
class Peer {
  const Peer({
    required this.public,
    required this.name,
    required this.kind,
    this.role = ownRole,
    required this.at,
    this.host,
    this.port,
    this.mineAfter = 0,
    this.theirsAfter = 0,
    this.reachedAt,
    this.why,
    this.waiting,
    this.unreachable = false,
  });

  /// A row as link v2 writes it. [waiting] and [unreachable] came later in v2
  /// and are read as absent from a row written before them.
  factory Peer.from(Map<String, dynamic> row) => Peer(
    public: _text(row, 'public') ?? '',
    name: _text(row, 'name') ?? kindName(_text(row, 'kind') ?? ''),
    kind: _text(row, 'kind') ?? '',
    role: _text(row, 'role') ?? '',
    at: _when(row, 'at') ?? DateTime.fromMillisecondsSinceEpoch(0),
    host: _text(row, 'host'),
    port: row['port'] is num ? (row['port'] as num).toInt() : null,
    mineAfter: _whole(row, 'mine_after'),
    theirsAfter: _whole(row, 'theirs_after'),
    reachedAt: _when(row, 'reached_at'),
    why: _text(row, 'why'),
    waiting: _text(row, 'waiting'),
    unreachable: row['unreachable'] == true,
  );

  /// A row from before link v2, when a browser was the only thing that could
  /// pair: `{public, name, at}`. It keeps its key, and stays one of the
  /// reader's own.
  factory Peer.fromV1(Map<String, dynamic> row) => Peer(
    public: _text(row, 'public') ?? '',
    name: _text(row, 'name') ?? 'A browser',
    kind: browserKind,
    at: _when(row, 'at') ?? DateTime.fromMillisecondsSinceEpoch(0),
  );

  /// Its public key, which is its identity. Not a secret.
  final String public;

  /// What it called itself when it paired.
  final String name;

  /// `phone`, `tablet`, `laptop` or `browser`, as it said.
  final String kind;

  /// [ownRole] for every device paired today.
  final String role;

  /// When it was pinned.
  final DateTime at;

  /// Where it was last found, for a device this one calls. Null for one that
  /// only ever called here, until its code is typed.
  final String? host;
  final int? port;

  /// How far into this device's own log the other has taken.
  final int mineAfter;

  /// How far into the other device's log this one has taken.
  final int theirsAfter;

  /// When the two last traded ops.
  final DateTime? reachedAt;

  /// Why the last catch-up did not finish. Null after one the other device
  /// answered.
  final String? why;

  /// What the core held back on the last catch-up that was answered, because
  /// one of the two has an older Saekhi. Kept apart from [why]: it comes with
  /// an address that just worked, so it never asks for a new code.
  final String? waiting;

  /// Whether the last catch-up may not have reached this device at all:
  /// nothing answered - no socket, no reply in time - or, for one reached at
  /// that address before, what answered there did not know this device or
  /// sent what did not open. A network that changed can hand the old address
  /// to something else. **Only this asks for a new code**: an older build, a
  /// full disk or a busy device answered from the address this one has.
  final bool unreachable;

  /// Whether it is one of Saekhi's apps rather than the browser extension.
  bool get isApp => isAppKind(kind);

  /// Whether this device knows where to call it.
  bool get addressed => host != null && port != null;

  Peer _with({
    String? host,
    int? port,
    int? mineAfter,
    int? theirsAfter,
    DateTime? reachedAt,
    required String? why,
    required String? waiting,
    required bool unreachable,
  }) => Peer(
    public: public,
    name: name,
    kind: kind,
    role: role,
    at: at,
    host: host ?? this.host,
    port: port ?? this.port,
    mineAfter: mineAfter ?? this.mineAfter,
    theirsAfter: theirsAfter ?? this.theirsAfter,
    reachedAt: reachedAt ?? this.reachedAt,
    why: why,
    waiting: waiting,
    unreachable: unreachable,
  );

  /// After a round the other device answered: both cursors where the core put
  /// them, and [waiting] - what is held back for an update - or nothing. An
  /// answer clears any earlier failure.
  Peer caughtUp({
    required int mineAfter,
    required int theirsAfter,
    required DateTime at,
    String? waiting,
  }) => _with(
    mineAfter: mineAfter,
    theirsAfter: theirsAfter,
    reachedAt: at,
    why: null,
    waiting: waiting,
    unreachable: false,
  );

  /// After a call this device answered: the cursors are the caller's, so only
  /// the time moves.
  Peer answered(DateTime at) => _with(
    reachedAt: at,
    why: why,
    waiting: waiting,
    unreachable: unreachable,
  );

  /// After a catch-up that did not finish. **The cursors stay**: nothing
  /// moved that the other device did not take. [unreachable] is true only
  /// when this device may not have been reached at all - see the field. What
  /// was [waiting] stays: a failed try says
  /// nothing new about which build the other runs.
  Peer missed(String why, {bool unreachable = false}) =>
      _with(why: why, waiting: waiting, unreachable: unreachable);

  /// At a new address, from a code the reader typed. The key, and so the pin,
  /// is unchanged: nobody is paired again.
  Peer addressedAt(String host, int port) => _with(
    host: host,
    port: port,
    why: why,
    waiting: waiting,
    unreachable: unreachable,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'public': public,
    'name': name,
    'kind': kind,
    'role': role,
    'at': at.millisecondsSinceEpoch,
    'host': ?host,
    'port': ?port,
    'mine_after': mineAfter,
    'theirs_after': theirsAfter,
    'reached_at': ?reachedAt?.millisecondsSinceEpoch,
    'why': ?why,
    'waiting': ?waiting,
    'unreachable': unreachable,
  };
}

/// This device's key, and the devices it trusts.
///
/// **Never in the op log.** The log is exported as a backup and merged onto
/// other devices; a secret in it would be a secret in every copy. It lives in a
/// file of its own beside the log, which is app-private storage on both
/// platforms.
///
/// **Written whole or not at all**: to a file beside it, then renamed over it.
/// A write cut off half way used to leave a file that would not read, and a
/// file that will not read starts a new key - which un-pairs every device at
/// once, with nothing to say why.
class LinkKeeper extends ChangeNotifier {
  LinkKeeper(this.file, {Random? random, this.kind = 'phone'})
    : _random = random ?? Random.secure();

  /// Where the key and the pins are kept.
  final File file;

  /// What this device is, as it tells another when they pair.
  final String kind;

  final Random _random;

  String _secret = '';
  List<Peer> _peers = const <Peer>[];

  /// What this device calls itself: a plain word for its kind.
  String get name => kindName(kind);

  /// This device's 32-byte secret, made once and kept.
  String get secret => _secret;

  /// The devices pinned, most recently paired first.
  List<Peer> get peers => _peers;

  /// Reads the file, or makes a key the first time.
  void load() {
    bool rewrite = false;
    try {
      if (file.existsSync()) {
        final Object? held = jsonDecode(file.readAsStringSync());
        if (held is! Map<String, dynamic>) {
          throw const FormatException('link.json is not an object');
        }
        final int version = held['version'] is num
            ? (held['version'] as num).toInt()
            : 1;
        // Before v2 the pins were `paired`, and every one was a browser.
        final bool old = version < 2;
        final Object? rows = old ? held['paired'] : held['peers'];
        _secret = _text(held, 'secret') ?? '';
        _peers = <Peer>[
          for (final Object? row in rows is List ? rows : const <Object?>[])
            if (row is Map<String, dynamic>)
              if ((old ? Peer.fromV1(row) : Peer.from(row)) case final Peer peer
                  when peer.public.isNotEmpty)
                peer,
        ];
        // Brought forward once, so the next build reads one shape. A file
        // from a newer build is read as far as it can be and left alone.
        rewrite = old;
      }
    } on Object {
      // Still possible - a disk fault, a file edited by hand. It is set aside
      // rather than written over, so nothing is destroyed, and a new key
      // starts: un-pairing is recoverable by pairing again; refusing to start
      // is not.
      _setAside();
      _secret = '';
      _peers = const <Peer>[];
    }
    if (_secret.length != 64) {
      _secret = fresh(32);
      rewrite = true;
    }
    if (rewrite) _save();
  }

  /// Fresh bytes as hex, from the platform CSPRNG — the core has none (ADR-0005).
  String fresh(int bytes) {
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < bytes; i++) {
      out.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return out.toString();
  }

  /// The pinned device with this public key, if there is one.
  Peer? peer(String public) {
    for (final Peer p in _peers) {
      if (p.public == public) return p;
    }
    return null;
  }

  /// Whether a device may trade ops with this one: pinned, and one of the
  /// reader's own. **The only gate on an exchange.**
  bool mayExchange(String public) =>
      public.isNotEmpty && peer(public)?.role == ownRole;

  /// Pins a device. Only ever called after a reader said the digits match. A
  /// device paired again starts its cursors over, which costs a longer first
  /// catch-up and nothing else: the core skips what it already holds.
  void pin(Peer peer) {
    _peers = <Peer>[
      peer,
      for (final Peer p in _peers)
        if (p.public != peer.public) p,
    ];
    _save();
  }

  /// Keeps what changed about a device already pinned - its cursors, its
  /// address, when it was last reached - in its place. A device forgotten
  /// while a catch-up was out stays forgotten, and one forgotten and paired
  /// again keeps its new pin: a row from the old one, told apart by when it
  /// was pinned, is not written over it.
  void update(Peer peer) {
    if (this.peer(peer.public)?.at != peer.at) return;
    _peers = <Peer>[
      for (final Peer p in _peers) p.public == peer.public ? peer : p,
    ];
    _save();
  }

  /// Forgets one. Its ops stay — only the key goes.
  void forget(String public) {
    _peers = <Peer>[
      for (final Peer p in _peers)
        if (p.public != public) p,
    ];
    _save();
  }

  void _save() {
    try {
      file.parent.createSync(recursive: true);
      final File beside = File('${file.path}.tmp');
      beside.writeAsStringSync(
        jsonEncode(<String, Object?>{
          'version': 2,
          'secret': _secret,
          'peers': <Object?>[for (final Peer p in _peers) p.toJson()],
        }),
        flush: true,
      );
      // A rename within one folder is atomic: whoever reads next finds the
      // old file whole or the new one whole, never half of either.
      beside.renameSync(file.path);
    } on Object {
      // Nothing to do and nothing to say: pairing still works for this run,
      // and the old file, whole, is still there for the next.
    }
    notifyListeners();
  }

  void _setAside() {
    try {
      if (file.existsSync()) file.renameSync('${file.path}.unreadable');
    } on Object {
      // Then it is written over, which is what happened before.
    }
  }
}

/// One address on one interface, as the platform listed it.
typedef LinkInterface = ({String name, String address});

/// Every address on every interface this device has. The core decides which
/// one a code carries ([pickAddress]); this only lists.
Future<List<LinkInterface>> systemInterfaces() async {
  final List<NetworkInterface> faces = await NetworkInterface.list(
    includeLoopback: false,
  );
  return <LinkInterface>[
    for (final NetworkInterface face in faces)
      for (final InternetAddress a in face.addresses)
        (name: face.name, address: a.address),
  ];
}

/// The address the core picks from [found], or null when none can be reached
/// from another device: never a carrier, VPN or loopback address, and a
/// hotspot this device runs before a network it joined.
String? pickAddress(Brain brain, List<LinkInterface> found) {
  try {
    final Object? picked = jsonDecode(
      brain.linkPick(
        jsonEncode(<Object?>[
          for (final LinkInterface f in found)
            <String, Object?>{'name': f.name, 'address': f.address},
        ]),
      ),
    );
    if (picked is! Map<String, dynamic>) return null;
    return _text(picked, 'address');
  } on BrainError {
    return null;
  }
}

/// This device's address on the local network, or null when it has none.
///
/// A phone on mobile data with no Wi-Fi and no hotspot has none, and the sheet
/// then says so rather than showing a code that nothing can reach.
Future<String?> lanAddress(
  Brain brain, {
  Future<List<LinkInterface>> Function() interfaces = systemInterfaces,
}) async => pickAddress(brain, await _listed(interfaces));

Future<List<LinkInterface>> _listed(
  Future<List<LinkInterface>> Function() interfaces,
) async {
  try {
    return await interfaces();
  } on Object {
    // Some platforms refuse to enumerate. No address is an answer this handles.
    return const <LinkInterface>[];
  }
}

/// A device part-way through pairing with this one, as the listener sees it:
/// it has said hello, and may not have revealed its nonce yet.
class _Pending {
  _Pending({
    required this.public,
    required this.name,
    required this.kind,
    required this.nonce,
  });

  final String public;
  final String name;
  final String kind;

  /// This device's nonce, committed to before the caller revealed its own.
  final String nonce;

  String? theirNonce;
}

/// What the code half of the sheet is showing right now.
class LinkState {
  const LinkState({
    this.code,
    this.host,
    this.digits,
    this.asking,
    this.askingKind,
    this.askingPublic,
    this.fault,
  });

  /// The code to show, once the listener is up.
  final String? code;

  /// The address it points at, for the line under the code.
  final String? host;

  /// Six digits to compare, once a device has revealed its nonce.
  final String? digits;

  /// What that device calls itself.
  final String? asking;

  /// What kind of device it said it is.
  final String? askingKind;

  /// Its public key: what the sheet hands back with the digits when the
  /// reader says They match, so the pin is the device those digits were for.
  final String? askingPublic;

  /// Why there is no code: no network, or no free port.
  final String? fault;

  /// Whether the device asking is one of Saekhi's apps, so that saying They
  /// match makes one record of two.
  bool get askingIsApp => askingKind != null && isAppKind(askingKind ?? '');
}

/// This device's listening side of the link.
///
/// **Notifies** when what the sheet draws changes - the code is up, a device
/// is asking, digits arrived - so the sheet redraws without re-reading the
/// whole core. [onChanged] is for the core: it is called for the same, and
/// after an exchange that changed the log.
class LinkListener extends ChangeNotifier {
  LinkListener({
    required this.keeper,
    required this.brain,
    this.onChanged,
    this.interfaces = systemInterfaces,
    this.address,
    this.bodyCap = linkBodyCap,
    this.readPatience = linkPatience,
    this.bodiesAtOnce = linkBodiesAtOnce,
    this.bodiesPerAddress = linkBodiesPerAddress,
  });

  /// This device's key and pins.
  final LinkKeeper keeper;

  /// The open core. Every answer is the core's; this only carries bytes.
  final Brain brain;

  /// Called after an exchange changes the log, and when the state to show
  /// changes, so the screen re-reads.
  final void Function()? onChanged;

  /// Where the addresses come from. A test hands over its own list.
  final Future<List<LinkInterface>> Function() interfaces;

  /// An address to listen at instead of the one the core picks - for a test
  /// that pairs two cores over loopback, which the core rightly never picks.
  final Future<String?> Function()? address;

  /// The most it reads of one request: [linkBodyCap], or less in a test that
  /// cannot send 64 MiB.
  final int bodyCap;

  /// How long one body may take to arrive: [linkPatience], or less in a test.
  /// A body that stops short of the length it declared is let go after it,
  /// rather than held for as long as the sender keeps the socket open.
  final Duration readPatience;

  /// How many bodies it reads at once: [linkBodiesAtOnce], or fewer in a
  /// test.
  final int bodiesAtOnce;

  /// How many of those may come from one address: [linkBodiesPerAddress],
  /// or fewer in a test.
  final int bodiesPerAddress;

  /// Bodies being read or handled now, each counted until its answer is out.
  int _reading = 0;

  /// How many bodies are being read now from each address. **At most
  /// [bodiesPerAddress] from one**, so one device on the Wi-Fi cannot hold
  /// every place by sending slowly. Each of the reader's callers sends its
  /// next call only after the last answer - a hello before its reveal, one
  /// page after another, the browser's reaches one at a time - and two of
  /// them on one laptop still fit. Somebody with two addresses on the same
  /// network can still keep the link busy (ADR-0190 §8); so can anybody who
  /// jams the Wi-Fi itself.
  final Map<String, int> _senders = <String, int>{};

  HttpServer? _server;
  String? _host;
  int _slot = 0;
  _Pending? _pending;
  String? _digits;
  String? _fault;

  /// Bumped by every [stop], so a [start] still waiting on the network when
  /// the app left - or the core was replaced - does not carry on after it.
  int _generation = 0;

  /// True only while this device is showing its code. A device that says
  /// hello at any other time is refused: pairing needs a person looking at
  /// this screen. The sheet sets it and clears it; leaving the app stops the
  /// listener but does not clear it, so coming back to a code still on screen
  /// answers again.
  bool pairing = false;

  /// Whether the listener is up.
  bool get listening => _server != null;

  /// The port it is listening on, while it is.
  int? get port => _server == null ? null : portBase + _slot;

  /// What the sheet should draw.
  LinkState get state {
    final String? host = _host;
    if (_server == null || host == null) {
      return LinkState(
        fault:
            _fault ??
            'This ${keeper.kind} is not on a local network, so there is '
                'nothing for another device to reach. Join the same Wi-Fi as '
                'the other device, or turn on a hotspot on one and join it '
                'from the other.',
      );
    }
    Object? where;
    try {
      where = jsonDecode(brain.linkWhere(host, _slot));
    } on BrainError {
      // Read during a build. A core poisoned a moment ago (ADR-0084) answers
      // nothing until the view replaces it, and a throw here would grey the
      // sheet for that frame instead of leaving the code blank.
      where = null;
    }
    return LinkState(
      code: where is Map<String, dynamic> ? _text(where, 'code') : null,
      host: host,
      digits: _digits,
      asking: _pending?.name,
      askingKind: _pending?.kind,
      askingPublic: _pending?.public,
    );
  }

  void _changed() {
    notifyListeners();
    onChanged?.call();
  }

  /// Starts listening, if it can. Does nothing when it already is.
  Future<void> start() async {
    if (_server != null) return;
    final int generation = _generation;
    final String? host;
    final Future<String?> Function()? given = address;
    if (given != null) {
      host = await given();
    } else {
      final List<LinkInterface> found = await _listed(interfaces);
      if (generation != _generation) return;
      host = pickAddress(brain, found);
    }
    if (generation != _generation || _server != null) return;
    if (host == null) {
      _fault = null;
      _changed();
      return;
    }

    for (int slot = 0; slot < portSlots; slot++) {
      try {
        // Bound to every interface, because the address the other device
        // dials is this one's address on the network rather than one this
        // process chooses. The reader has to be looking at the code for
        // pairing to happen at all, and nothing is accepted from a device
        // that is not pinned.
        final HttpServer server = await HttpServer.bind(
          InternetAddress.anyIPv4,
          portBase + slot,
          shared: false,
        );
        if (generation != _generation || _server != null) {
          await server.close(force: true);
          return;
        }
        _server = server;
        _host = host;
        _slot = slot;
        _fault = null;
        server.listen(_handle, onError: (Object _) {});
        _changed();
        return;
      } on SocketException {
        continue; // That port is taken. Try the next of the eight.
      }
    }
    _fault =
        'Another app is holding the ports Saekhi listens on, so there is no '
        'code to show. Close it, or restart this ${keeper.kind}, and try again.';
    _changed();
  }

  /// Stops listening and forgets anything half-paired.
  Future<void> stop() async {
    _generation++;
    final HttpServer? server = _server;
    _server = null;
    _host = null;
    _pending = null;
    _digits = null;
    await server?.close(force: true);
  }

  /// The reader says the digits match. **The only thing on this side that
  /// pins a key**, and only the key those digits were worked out for.
  ///
  /// [digits] and [public] are what the sheet drew. A tap is handled against
  /// the last frame, so another device can say hello between the frame that
  /// showed the digits and the reader's finger; pinning whatever is pending
  /// then would pin a device whose digits nobody compared. Answers whether it
  /// pinned.
  bool confirm({required String digits, required String public}) {
    final _Pending? asking = _pending;
    final String? shown = _digits;
    if (asking == null ||
        shown == null ||
        shown != digits ||
        asking.public != public) {
      return false;
    }
    keeper.pin(
      Peer(
        public: asking.public,
        name: asking.name,
        kind: asking.kind,
        at: DateTime.now(),
      ),
    );
    _pending = null;
    _digits = null;
    _changed();
    return true;
  }

  /// The reader says they do not match, or changes their mind. Nothing is kept.
  void refuse() {
    _pending = null;
    _digits = null;
    _changed();
  }

  Future<void> _handle(HttpRequest request) async {
    bool counted = false;
    final String sender = request.connectionInfo?.remoteAddress.address ?? '';
    try {
      // A web page in the same browser could dial this address; an extension
      // service worker sends its own origin, a page sends the site's, and
      // another app sends none. Only the extension and apps are answered.
      // Every one of these is `await`ed rather than returned bare: a bare
      // `return future` inside `try` leaves the try before the future
      // completes, so a failure inside one of them would escape these catches
      // and the dialling device would get no reply at all instead of the
      // answer they exist to send.
      final String? origin = request.headers.value('origin');
      if (origin != null && !origin.startsWith('chrome-extension://')) {
        return await _say(request, HttpStatus.forbidden, 'not for web pages');
      }

      final String path = request.uri.path;
      // **Link v1 is refused by name**, before anything is read. Its body
      // would not open here anyway, and "did not open" would send somebody
      // looking for a stranger on their network when what they need is an
      // update.
      if (path.startsWith('/link/v1/')) {
        // Dropped, not drained: a drain waits for every byte the sender
        // declared, with no deadline.
        _drop(request);
        request.response.headers.set('upgrade', 'link/v2');
        return await _say(
          request,
          HttpStatus.upgradeRequired,
          'this device speaks link v2 - update Saekhi on the other device',
        );
      }

      // **Who may be heard is decided before a byte of the body is read**, so
      // a device this one would refuse cannot make it hold anything first.
      // Each step checks again once the body is in: the code can be hidden,
      // or a device forgotten, while it arrives.
      final bool pairingStep =
          path == '/link/v2/hello' || path == '/link/v2/reveal';
      if (!pairingStep && path != '/link/v2/exchange') {
        return await _refuse(request, HttpStatus.notFound, 'no such path');
      }
      if (pairingStep && !pairing) {
        return await _refuse(request, HttpStatus.locked, _notShowing);
      }
      if (!pairingStep &&
          !keeper.mayExchange(request.headers.value('x-link-from') ?? '')) {
        return await _refuse(request, HttpStatus.forbidden, _notPaired);
      }
      // Each body held is up to [bodyCap], and copied more than once on its
      // way into the core, so only so many are read at once - and only so
      // many from each address ([_senders]).
      final int fromHere = _senders[sender] ?? 0;
      if (_reading >= bodiesAtOnce || fromHere >= bodiesPerAddress) {
        return await _refuse(request, HttpStatus.serviceUnavailable, _busy);
      }
      _reading++;
      _senders[sender] = fromHere + 1;
      counted = true;

      final int generation = _generation;
      final List<int>? bytes = await _read(request);
      if (bytes == null) {
        return await _say(
          request,
          HttpStatus.requestEntityTooLarge,
          'that is more than one call may carry',
        );
      }
      final String body = utf8.decode(bytes);
      // Stopped while the body was arriving - the app left, or the core is
      // being replaced and may already be closed. Nothing more is touched.
      if (generation != _generation) {
        return await _say(request, HttpStatus.serviceUnavailable, 'stopped');
      }
      switch (path) {
        case '/link/v2/hello':
          return await _hello(request, body);
        case '/link/v2/reveal':
          return await _reveal(request, body);
        case '/link/v2/exchange':
          return await _exchange(request, body);
        default:
          return await _say(request, HttpStatus.notFound, 'no such path');
      }
    } on TimeoutException {
      return await _say(request, HttpStatus.requestTimeout, _slow);
    } on BrainPoisoned catch (stopped) {
      // A poisoned core (a write that failed, ADR-0084) refuses every call
      // until the view replaces it. Told as soon as this answer is out - the
      // view stops this listener to replace the core, which would cut the
      // answer off - and the view asks for a frame to do it on rather than
      // waiting for the reader's next tap, or every device calling here
      // meanwhile is refused too.
      await _say(
        request,
        HttpStatus.serviceUnavailable,
        stopped.outOfSpace
            ? _full
            : stopped.unwritten != null
            ? _unsaved
            : _restarting,
      );
      onChanged?.call();
    } on BrainError catch (refused) {
      // **Only the refusals a caller words go back, and in this side's fixed
      // words** - a call that did not open, ops this build cannot read. The
      // core's own message can carry a parser's text about the body, which
      // is this process's, and the caller may show what comes back.
      return await _say(
        request,
        HttpStatus.badRequest,
        refused.message.contains('did not open')
            ? _didNotOpen
            : refused.message.contains('could not be read here')
            ? _unreadable
            : _unread,
      );
    } on Object {
      // Not JSON, not UTF-8, not what a step expects. The error's own text
      // is this process's, and the caller may show what comes back.
      return await _say(request, HttpStatus.badRequest, _unread);
    } finally {
      if (counted) {
        _reading--;
        final int left = (_senders[sender] ?? 1) - 1;
        if (left > 0) {
          _senders[sender] = left;
        } else {
          _senders.remove(sender);
        }
      }
    }
  }

  /// The body, kept up to [bodyCap] bytes; null past it. A length declared
  /// past the cap is not kept at all, and a body sent in chunks is counted as
  /// it arrives and let go the moment it passes. Throws a [TimeoutException]
  /// when the whole body has not come within [readPatience], and lets go of
  /// what came.
  ///
  /// **Listened to, never cancelled.** Cancelling a request's body in dart:io
  /// closes the connection before any answer goes out, so past the cap or
  /// the deadline the rest is dropped as it arrives, and the server closes
  /// the connection once the answer is sent, because the body was never read
  /// to its end.
  Future<List<int>?> _read(HttpRequest request) {
    if (request.contentLength > bodyCap) {
      _drop(request);
      return Future<List<int>?>.value();
    }
    final Completer<List<int>?> done = Completer<List<int>?>();
    final BytesBuilder held = BytesBuilder(copy: false);
    final Timer deadline = Timer(readPatience, () {
      if (done.isCompleted) return;
      held.clear();
      done.completeError(
        TimeoutException('the body did not arrive in time', readPatience),
      );
    });
    request.listen(
      (List<int> chunk) {
        if (done.isCompleted) return;
        if (held.length + chunk.length > bodyCap) {
          deadline.cancel();
          held.clear();
          done.complete(null);
          return;
        }
        held.add(chunk);
      },
      onError: (Object error, StackTrace stack) {
        deadline.cancel();
        if (!done.isCompleted) done.completeError(error, stack);
      },
      onDone: () {
        deadline.cancel();
        if (!done.isCompleted) done.complete(held.takeBytes());
      },
    );
    return done.future;
  }

  /// Lets whatever a request body still carries go as it arrives.
  void _drop(HttpRequest request) =>
      request.listen(null, onError: (Object _) {});

  /// Answers before reading a byte of the body. dart:io drains a body nobody
  /// listened to before it writes the answer - which waits on whatever length
  /// the sender declared - so the body is listened to and dropped, and the
  /// answer goes out at once.
  Future<void> _refuse(HttpRequest request, int status, String body) {
    _drop(request);
    return _say(request, status, body);
  }

  /// Step one: the caller's key, name and kind, and this device's commitment
  /// to its nonce, name and kind.
  Future<void> _hello(HttpRequest request, String body) async {
    if (!pairing) return _say(request, HttpStatus.locked, _notShowing);
    final Object? said = jsonDecode(body);
    if (said is! Map<String, dynamic>) {
      return _say(request, HttpStatus.badRequest, 'hello is not an object');
    }
    final String public = _text(said, 'public') ?? '';
    // The browser was the only caller before v2, and said no kind.
    final String kind = _text(said, 'kind') ?? browserKind;
    final String name = _text(said, 'name') ?? kindName(kind);

    final _Pending asking = _Pending(
      public: public,
      name: name,
      kind: kind,
      nonce: keeper.fresh(32),
    );
    // Committed before the caller has revealed anything, which is what makes
    // the digits worth comparing.
    final Object? committed = jsonDecode(
      brain.linkCommit(keeper.secret, public, asking.nonce),
    );
    _pending = asking;
    _digits = null;
    _changed();

    return _say(
      request,
      HttpStatus.ok,
      jsonEncode(<String, Object?>{
        if (committed is Map<String, dynamic>) ...committed,
        'name': keeper.name,
        'kind': keeper.kind,
      }),
    );
  }

  /// Step two: the caller's nonce, and then this device's. Both screens can
  /// now work out the same six digits.
  Future<void> _reveal(HttpRequest request, String body) async {
    final _Pending? asking = _pending;
    final Object? said = jsonDecode(body);
    if (!pairing ||
        asking == null ||
        said is! Map<String, dynamic> ||
        asking.public != _text(said, 'public')) {
      return _say(request, HttpStatus.forbidden, 'say hello first');
    }

    asking.theirNonce = _text(said, 'nonce') ?? '';
    final Object? mine = jsonDecode(brain.linkPublic(keeper.secret));
    final Object? shown = jsonDecode(
      brain.linkDigits(
        asking.public,
        mine is Map<String, dynamic> ? _text(mine, 'public') ?? '' : '',
        asking.theirNonce ?? '',
        asking.nonce,
      ),
    );
    _digits = shown is Map<String, dynamic> ? _text(shown, 'digits') : null;
    _changed();

    return _say(
      request,
      HttpStatus.ok,
      jsonEncode(<String, Object?>{'nonce': asking.nonce}),
    );
  }

  /// The exchange itself, from one of the reader's own devices.
  Future<void> _exchange(HttpRequest request, String body) async {
    final String from = request.headers.value('x-link-from') ?? '';
    if (!keeper.mayExchange(from)) {
      return _say(request, HttpStatus.forbidden, _notPaired);
    }

    // Merged, written through and answered by the core. A call that does not
    // open — a changed byte, another device's key, a v1 body — throws here and
    // is refused whole, which is the only safe answer to an op log.
    final Object? answered = jsonDecode(
      brain.linkAnswer(keeper.secret, from, keeper.fresh(24), body, linkPage),
    );
    final Map<String, dynamic> reply = answered is Map<String, dynamic>
        ? answered
        : const <String, dynamic>{};

    final Peer? peer = keeper.peer(from);
    if (peer != null) keeper.update(peer.answered(DateTime.now()));
    if (_whole(reply, 'merged') > 0) _changed();
    return _say(request, HttpStatus.ok, _text(reply, 'body') ?? '');
  }

  /// The refusal for a hello or a reveal while the code is hidden, worded as
  /// what to do next for any caller that shows the body.
  static const String _notShowing =
      'this device is not showing its code - open Your devices on it and '
      'tap Show my code';

  /// The refusal for an exchange from a key not pinned here as an own device.
  static const String _notPaired = 'this device is not paired with that one';

  /// The answer while [bodiesAtOnce] bodies are already being read. Matched
  /// by the caller, as are the three below.
  static const String _busy =
      'this device is taking other calls - try again in a moment';

  /// The answer when the core could not write because the disk is full
  /// (`os error 28`): the handle is stopped, and nothing it merged is on disk
  /// (ADR-0084). The browser matches it to tell its reader, since the phone's
  /// own screen says nothing about a call it was not looking at.
  static const String _full =
      'this device is out of space - free some space on it, then try again';

  /// The answer when the core could not write for any other reason - a disk
  /// that failed, storage that went read-only.
  static const String _unsaved =
      'this device could not save what came - try again';

  /// The answer when the core stopped on a panic and is being replaced.
  static const String _restarting =
      'Saekhi is starting again on this device - try again once it is open';

  /// The answer to a body that did not arrive within [readPatience].
  static const String _slow = 'that call took too long to arrive - try again';

  /// The answer to a body that is not what the step expects. Plain words
  /// rather than the error's own text, which is this process's.
  static const String _unread = 'that call could not be read';

  /// The answer to a call that did not open here. Carries the core's words
  /// "did not open", which the caller matches on.
  static const String _didNotOpen =
      'that call did not open here: it was changed on the way, or it is from '
      'a device this one is not paired with';

  /// The answer to ops from an older Saekhi that this build could not bring
  /// forward. Carries the core's words "could not be read here", which the
  /// caller matches on.
  static const String _unreadable =
      "the other device's ops could not be read here, so none were taken";

  /// Sends one answer. A device that hung up before it gets none, and there
  /// is nobody to tell: the failure is let go rather than left unhandled.
  ///
  /// **Waited for only as long as a body may take to arrive.** A device that
  /// left the Wi-Fi mid-answer acknowledges nothing, and the close would wait
  /// on the network giving up, minutes later, holding its place in
  /// [_senders] all that time. Past [readPatience] the place is given back;
  /// the socket is left for the system to close.
  Future<void> _say(HttpRequest request, int status, String body) async {
    try {
      request.response.statusCode = status;
      request.response.headers.contentType = ContentType.text;
      request.response.write(body);
      await request.response.close().timeout(readPatience);
    } on Object {
      // The connection is gone, or too slow to wait for.
    }
  }
}

/// A device part-way through joining, as the caller sees it: found by its
/// code, greeted, its nonce checked against its promise, and showing digits
/// this reader has not compared yet. **Nothing is pinned.**
class Joining {
  const Joining({
    required this.host,
    required this.port,
    required this.public,
    required this.name,
    required this.kind,
    required this.digits,
  });

  final String host;
  final int port;
  final String public;
  final String name;
  final String kind;

  /// The six digits to compare with the other screen.
  final String digits;

  /// Whether it is one of Saekhi's apps, so that They match makes one record
  /// of two. Always so today: a browser cannot listen.
  bool get isApp => isAppKind(kind);
}

/// How one catch-up went.
class Reach {
  const Reach({required this.reached, this.sent = 0, this.took = 0, this.said});

  /// Whether the other device answered at least once.
  final bool reached;

  /// How many ops went across, and how many came back and were kept.
  final int sent;
  final int took;

  /// The sentence to show, when there is one: why it did not reach, what is
  /// waiting for an update, or that there is more to bring across.
  final String? said;
}

/// A refusal already worded for the reader.
class LinkTrouble implements Exception {
  const LinkTrouble(this.said);

  final String said;

  @override
  String toString() => said;
}

/// The other device answered, and not with a yes.
class _Refused implements Exception {
  const _Refused(this.status, this.body);

  final int status;
  final String body;

  @override
  String toString() => 'the other device answered $status: $body';
}

/// [said] with a capital, as the first words of a sentence.
String _opened(String said) =>
    said.isEmpty ? said : said[0].toUpperCase() + said.substring(1);

/// [said] as a whole sentence: a capital, and a full stop.
String _sentence(String said) {
  final String trimmed = said.trim();
  if (trimmed.isEmpty) return trimmed;
  final String opened = trimmed[0].toUpperCase() + trimmed.substring(1);
  return opened.endsWith('.') ? opened : '$opened.';
}

/// What went wrong, as a sentence the reader can act on, about [other] (`the
/// phone`). [fresh] is true for a device never reached yet, where a refusal
/// means the other screen has not said They match. [self] is what this device
/// is (`phone`), for a sentence about it. [catchingUp] is true once a
/// catch-up has an answer to take, where something came and the next step is
/// Catch up; pairing, typing a code, and a catch-up stopped before anything
/// came are told in words that fit them.
///
/// What is kept is the same every time and the sheet says it once: no cursor
/// moves unless an answer was taken, so trying again costs nothing.
String linkSaid(
  Object error, {
  String other = 'the other device',
  String self = 'device',
  bool fresh = false,
  bool catchingUp = false,
}) {
  final String named = _opened(other);
  if (error is LinkTrouble) return error.said;
  if (error is _Refused) {
    switch (error.status) {
      case HttpStatus.forbidden:
        // Pinned there and reached before, yet refused: it forgot this
        // device, or a network that changed gave its address to another.
        // Both are said, because nothing here can tell the two apart.
        return fresh
            ? 'Waiting for $other to tap They match. Then tap Catch up here.'
            : "Something at $other's address does not know this device. If "
                  'its code has changed, type the new one. If it forgot this '
                  'device, forget it here and pair the two again.';
      case HttpStatus.locked:
        return '$named is not showing its code. Open Your devices there, tap '
            'Show my code, and try again.';
      case HttpStatus.notFound:
      case HttpStatus.upgradeRequired:
        return '$named has an older Saekhi. Update Saekhi there, then try '
            'again.';
      case HttpStatus.requestTimeout:
        return 'The network was too slow, so $other stopped part way. Try '
            'again.';
      case HttpStatus.serviceUnavailable:
        return switch (error.body) {
          LinkListener._full =>
            '$named is out of space. Free some space on it, then try again.',
          LinkListener._unsaved =>
            '$named could not save what came. Try again.',
          LinkListener._restarting =>
            '$named is starting Saekhi again. Try again once it is open.',
          LinkListener._busy =>
            '$named is busy with other calls. Try again in a moment.',
          _ =>
            '$named closed Saekhi while this was being sent. Open it there, '
                'then try again.',
        };
    }
    // The listener's own fixed words for a call it could not use, told from
    // this side: it was what this device sent that did not open or could not
    // be read there.
    switch (error.body) {
      case LinkListener._didNotOpen:
        return '$named could not open what this $self sent: it was changed on '
            'the way, or it is not the device this one paired with. Nothing '
            'was taken.';
      case LinkListener._unreadable:
        return "$named could not read this $self's changes, so it took none. "
            'Update Saekhi on both.';
      case LinkListener._unread:
        return '$named could not take what this $self sent. Try again.';
    }
    return _fromCore(error.body, other) ??
        '$named could not take this: ${_sentence(error.body)}';
  }
  // This device's own core stopped part way (ADR-0084). Its words are about a
  // handle and a log file, and the reader needs what to do.
  if (error is BrainPoisoned) {
    if (error.unwritten == null) {
      return catchingUp
          ? 'Saekhi stopped part way and is starting again. Tap Catch up '
                'once it is open.'
          : 'Saekhi stopped part way and is starting again. Try again once '
                'it is open.';
    }
    // Only a full disk is told to free space: a write can fail for other
    // reasons too, and freeing space would not help those.
    if (catchingUp) {
      return error.outOfSpace
          ? 'This $self could not save what came. Free some space, then tap '
                'Catch up again.'
          : 'This $self could not save what came. Tap Catch up again.';
    }
    return error.outOfSpace
        ? 'This $self is out of space. Free some space, then try again.'
        : 'Saekhi could not save on this $self just now. Try again.';
  }
  if (error is BrainError) {
    return _fromCore(error.message, other) ?? _sentence(error.message);
  }
  if (_unanswered(error)) {
    return 'Could not reach $other. Open Saekhi on it, on the same Wi-Fi as '
        'this one, and try again. If its code has changed, type the new one.';
  }
  // What is left is a reply that would not parse - this process's own words
  // for it are a type name and a character position, not something to show.
  return 'What came back from $other could not be read, so nothing was '
      'taken. Try again.';
}

/// Whether [error] means nothing answered: no socket, no reply in time, or a
/// connection that broke before a whole reply came. **A reason to ask for a
/// new code**, as is [_strange] for a device reached before. Every other
/// answer, a no included, arrives as a [_Refused] instead, from the address
/// this device already has.
bool _unanswered(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is HttpException;

/// Whether what answered may not be the device this one paired with: it did
/// not know this device's key, or what it sent did not open. For a device
/// reached at that address before, a new code may be the answer.
bool _strange(Object error) => switch (error) {
  _Refused(:final int status, :final String body) =>
    status == HttpStatus.forbidden || body.contains('did not open'),
  BrainPoisoned() => false,
  BrainError(:final String message) => message.contains('did not open'),
  _ => false,
};

/// The core's refusals that a reader needs worded differently - with the
/// device named and what to do. The rest of the core's sentences are already
/// written for a person and pass through.
String? _fromCore(String said, String other) {
  final String named = _opened(other);
  if (said.contains('did not open')) {
    return 'What came back did not open: it was changed on the way, or it is '
        'not from $other. Nothing was taken.';
  }
  if (said.contains('newer Saekhi')) {
    return '$named has a newer Saekhi. Update Saekhi on this device to get '
        'its changes. Nothing was taken.';
  }
  if (said.contains('could not be read here')) {
    return "$named's changes could not be read here, so none were taken. "
        'Update Saekhi on both.';
  }
  // The core's own words, without the boundary's name in front of them.
  final int colon = said.indexOf('): ');
  if (said.startsWith('BrainError(') && colon > 0) {
    return _sentence(said.substring(colon + 3));
  }
  return null;
}

/// This device calling another of the reader's (link v2): joining one by its
/// code, and catching up with one already pinned.
///
/// **By tap only**, and once right after pairing. A catch-up asks for pages
/// of [linkPage] until neither side has more, at most [linkRounds] of them,
/// and **saves both cursors after every page** - the ops behind them are
/// already on disk, because the core writes what it took through before it
/// hands the cursors back. A catch-up cut off half way costs only the page it
/// was on.
class LinkCaller {
  LinkCaller({required this.keeper, required this.brain, this.onChanged});

  /// This device's key and pins, shared with the listener.
  final LinkKeeper keeper;

  /// The open core.
  final Brain brain;

  /// Called after a page changed the log, so the screen re-reads.
  final void Function()? onChanged;

  final Set<HttpClient> _open = <HttpClient>{};
  final Set<String> _reaching = <String>{};
  bool _stopped = false;

  /// Whether a catch-up with this device is running now.
  bool reaching(String public) => _reaching.contains(public);

  /// Stops for good: whatever is in flight is cut off and touches nothing
  /// after. Called where the listener stops, before the core is closed.
  void stop() {
    _stopped = true;
    for (final HttpClient http in _open.toList()) {
      http.close(force: true);
    }
    _open.clear();
  }

  /// Refuses to start anything once stopped: the core behind it may be gone.
  void _check() {
    if (_stopped) {
      throw const LinkTrouble('Saekhi is starting again. Try once it is open.');
    }
  }

  String get _mine {
    final Object? said = jsonDecode(brain.linkPublic(keeper.secret));
    return said is Map<String, dynamic> ? _text(said, 'public') ?? '' : '';
  }

  /// Finds the device behind a typed code, greets it, checks the nonce it
  /// reveals against the one it promised, and comes back with the six digits
  /// to compare. Throws a [LinkTrouble] with a sentence to show.
  Future<Joining> join(String code) async {
    _check();
    try {
      final Map<String, dynamic> found = _object(brain.linkFind(code));
      final String host = _text(found, 'host') ?? '';
      final int port = _whole(found, 'port');
      final String mine = _mine;
      final String myNonce = keeper.fresh(32);

      final Map<String, dynamic> hello = _object(
        await _post(
          host,
          port,
          'hello',
          jsonEncode(<String, Object?>{
            'public': mine,
            'name': keeper.name,
            'kind': keeper.kind,
          }),
          mine,
        ),
      );
      _check();
      final Map<String, dynamic> revealed = _object(
        await _post(
          host,
          port,
          'reveal',
          jsonEncode(<String, Object?>{'public': mine, 'nonce': myNonce}),
          mine,
        ),
      );
      _check();

      final String public = _text(hello, 'public') ?? '';
      // Refused outright when the other device revealed a nonce other than
      // the one it committed to. That is not a typo; it is somebody in the
      // middle.
      final Map<String, dynamic> shown = _object(
        brain.linkCheckedDigits(
          _text(hello, 'commit') ?? '',
          mine,
          public,
          myNonce,
          _text(revealed, 'nonce') ?? '',
        ),
      );
      final String kind = _text(hello, 'kind') ?? 'phone';
      return Joining(
        host: host,
        port: port,
        public: public,
        name: _text(hello, 'name') ?? kindName(kind),
        kind: kind,
        digits: _text(shown, 'digits') ?? '',
      );
    } on LinkTrouble {
      rethrow;
    } on Object catch (error) {
      // A core already stopped (ADR-0084) refuses every call: the view is
      // asked to replace it now, as a catch-up asks, rather than on the
      // reader's next tap.
      if (error is BrainPoisoned) onChanged?.call();
      // Only a reveal is refused this way while joining: another device said
      // hello in between, or the code was hidden. Nothing was pinned.
      if (error is _Refused && error.status == HttpStatus.forbidden) {
        throw const LinkTrouble(
          'The other device stopped answering this one part way, or another '
          'device asked at the same moment. Nothing was paired. Try again.',
        );
      }
      throw LinkTrouble(linkSaid(error, self: keeper.kind));
    }
  }

  /// The reader says the digits match. **The only thing on this side that
  /// pins a key**, and then the one catch-up that is not a tap.
  Future<Reach> confirm(Joining joining) {
    keeper.pin(
      Peer(
        public: joining.public,
        name: joining.name,
        kind: joining.kind,
        at: DateTime.now(),
        host: joining.host,
        port: joining.port,
      ),
    );
    onChanged?.call();
    return catchUp(joining.public);
  }

  /// What a catch-up says about a device forgotten before or during it.
  static const Reach _forgotten = Reach(
    reached: false,
    said: 'That device is not paired any more.',
  );

  /// What a catch-up says about a device forgotten and paired again while it
  /// ran. The new pin starts its cursors over, so this run's are not its.
  static const Reach _repaired = Reach(
    reached: false,
    said:
        'That device was paired again part way through. Tap Catch up to '
        'start over.',
  );

  /// Points a pinned device at the address in a code the reader typed - its
  /// network changed, or it only ever called here - and catches up. **Nothing
  /// is paired again**: the key decides who it is, not the address.
  Future<Reach> reachAt(String public, String code) async {
    final Peer? peer = keeper.peer(public);
    if (peer == null) return _forgotten;
    try {
      _check();
      final Map<String, dynamic> found = _object(brain.linkFind(code));
      keeper.update(
        peer.addressedAt(_text(found, 'host') ?? '', _whole(found, 'port')),
      );
    } on Object catch (error) {
      if (error is BrainPoisoned) onChanged?.call();
      return Reach(
        reached: false,
        said: linkSaid(error, other: theKind(peer.kind), self: keeper.kind),
      );
    }
    return catchUp(public);
  }

  /// Trades ops with a pinned device until neither has more.
  ///
  /// **Forgetting it stops the next page** (ADR-0190 §6): the pin is asked
  /// for before every round and again before an answer is taken, because
  /// Forget it can be tapped while a page is out. So does pairing it again:
  /// the key alone would say it is the same device, but the pin is a new one,
  /// told apart by when it was made, and this run's cursors are not its.
  Future<Reach> catchUp(String public) async {
    final Peer? pinned = keeper.peer(public);
    if (pinned == null) return _forgotten;
    // Why this run may not write another word: the pin it started from is
    // gone, or gone and made again.
    Reach? unpinned() {
      final Peer? held = keeper.peer(public);
      if (held == null) return _forgotten;
      return held.at == pinned.at ? null : _repaired;
    }

    Peer peer = pinned;
    final String other = theKind(peer.kind);
    final String? host = peer.host;
    final int? port = peer.port;
    if (host == null || port == null) {
      return Reach(
        reached: false,
        said:
            'This ${keeper.kind} does not know where $other is yet. Tap Show '
            'my code on $other, then type its code here.',
      );
    }
    if (_stopped || !_reaching.add(public)) {
      return const Reach(reached: false);
    }

    final bool fresh = peer.reachedAt == null;
    int sent = 0;
    int took = 0;
    bool more = true;
    bool reached = false;
    // Whether an answer came to take: a core stopped before then says so in
    // words for a stop, not for what came.
    bool taking = false;
    String? waiting;
    try {
      final String mine = _mine;
      for (int round = 0; round < linkRounds && more; round++) {
        if (unpinned() case final Reach stop) return stop;
        final Peer now = peer;
        final Map<String, dynamic> call = _object(
          brain.linkCall(
            keeper.secret,
            public,
            keeper.fresh(24),
            now.mineAfter,
            now.theirsAfter,
            linkPage,
          ),
        );
        final String body = await _post(
          host,
          port,
          'exchange',
          _text(call, 'body') ?? '',
          mine,
        );
        // The core may already be closed behind a stop: touch nothing.
        if (_stopped) return const Reach(reached: false);
        // Forgotten, or paired again, while this page was out. Its answer is
        // left untaken, which moves no cursor: nothing of the other device's
        // comes in, and nothing of this run's lands on a new pin.
        if (unpinned() case final Reach stop) return stop;

        // Written through by the core before it answers, so the cursors
        // below never run ahead of what is on disk.
        taking = true;
        final Map<String, dynamic> taken = _object(
          brain.linkTake(
            keeper.secret,
            public,
            jsonEncode(call['ticket']),
            body,
          ),
        );
        reached = true;
        // An older device takes none of this page (held "mine"): it was
        // offered, not sent.
        if (taken['held'] != 'mine') sent += _whole(call, 'sending');
        final int merged = _whole(taken, 'merged');
        took += merged;
        more = taken['more'] == true;
        final String say = _text(taken, 'say') ?? '';
        waiting = say.isEmpty ? null : say;

        peer = now.caughtUp(
          mineAfter: _whole(taken, 'mine_after'),
          theirsAfter: _whole(taken, 'theirs_after'),
          at: DateTime.now(),
          waiting: waiting,
        );
        keeper.update(peer);
        if (merged > 0) onChanged?.call();
      }
    } on Object catch (error) {
      if (_stopped) return const Reach(reached: false);
      // A take whose write failed poisons the core (ADR-0084), and the ops it
      // merged are then in memory and not on disk. Told now, and the view
      // asks for a frame to replace the core from the file on, rather than
      // waiting for the reader's next tap; the cursors below stay where they
      // were, so the next catch-up asks for the same page again.
      if (error is BrainPoisoned) onChanged?.call();
      final bool firstTime = fresh && !reached;
      final String why = linkSaid(
        error,
        other: other,
        self: keeper.kind,
        fresh: firstTime,
        catchingUp: taking,
      );
      // The latest saved row, so a forget in the meantime stands - and only
      // the pin this run started from, never one made since.
      final Peer? still = keeper.peer(public);
      if (still != null && still.at == pinned.at) {
        keeper.update(
          still.missed(
            why,
            unreachable: _unanswered(error) || (!firstTime && _strange(error)),
          ),
        );
      }
      return Reach(reached: reached, sent: sent, took: took, said: why);
    } finally {
      _reaching.remove(public);
    }

    return Reach(
      reached: true,
      sent: sent,
      took: took,
      said:
          waiting ??
          (more ? 'There is more to bring across. Tap Catch up again.' : null),
    );
  }

  Map<String, dynamic> _object(String json) {
    final Object? said = jsonDecode(json);
    if (said is Map<String, dynamic>) return said;
    throw const FormatException(
      'the core answered with something other than an object',
    );
  }

  /// One request to the other device. Throws a [_Refused] for any answer but
  /// a yes, and the socket's own error when nothing answered.
  Future<String> _post(
    String host,
    int port,
    String step,
    String body,
    String from,
  ) async {
    _check();
    final HttpClient http = HttpClient()..connectionTimeout = linkConnect;
    _open.add(http);
    try {
      final HttpClientRequest request = await http
          .postUrl(
            Uri(scheme: 'http', host: host, port: port, path: '/link/v2/$step'),
          )
          .timeout(linkPatience);
      request.headers.contentType = ContentType.text;
      request.headers.set('x-link-from', from);
      request.write(body);
      final HttpClientResponse response = await request.close().timeout(
        linkPatience,
      );
      final String text = await utf8.decoder
          .bind(response)
          .join()
          .timeout(linkPatience);
      if (response.statusCode != HttpStatus.ok) {
        throw _Refused(response.statusCode, text);
      }
      return text;
    } finally {
      _open.remove(http);
      http.close(force: true);
    }
  }
}
