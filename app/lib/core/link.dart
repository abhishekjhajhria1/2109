/// The browser on the same network (ADR-0069).
///
/// The phone listens and the browser calls it. This file is the socket, and the
/// two things kept beside it: this device's key, and the browsers it has
/// pinned. **Everything that has to be right is in the core** — the code, the
/// commitment, the six digits, what is sealed and which ops cross. Nothing here
/// decides anything.
///
/// **Only while the app is open.** Android stops background servers and iOS
/// will not accept connections for an app in the background, so the listener
/// starts when the app comes to the front and stops when it leaves. That is
/// also when the reader can see the digits they are being asked to compare.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'brain.dart';

/// The first port the phone tries. The core knows the same number.
const int portBase = 47310;

/// How many ports it may try, and the code can carry.
const int portSlots = 8;

/// How many ops the phone sends back in one answer.
const int linkPage = 200;

/// A browser this phone has pinned, after a reader compared six digits.
class PairedBrowser {
  const PairedBrowser({
    required this.public,
    required this.name,
    required this.at,
  });

  factory PairedBrowser.from(Map<String, dynamic> row) => PairedBrowser(
    public: (row['public'] as String?) ?? '',
    name: (row['name'] as String?) ?? 'A browser',
    at: DateTime.fromMillisecondsSinceEpoch((row['at'] as num?)?.toInt() ?? 0),
  );

  /// Its public key, which is its identity. Not a secret.
  final String public;

  /// What it called itself when it asked.
  final String name;

  /// When it was pinned.
  final DateTime at;

  Map<String, Object?> toJson() => <String, Object?>{
    'public': public,
    'name': name,
    'at': at.millisecondsSinceEpoch,
  };
}

/// This phone's key, and the browsers it trusts.
///
/// **Never in the op log.** The log is exported as a backup and merged onto
/// other devices; a secret in it would be a secret in every copy. It lives in a
/// file of its own beside the log, which is app-private storage on both
/// platforms.
class LinkKeeper {
  LinkKeeper(this.file, {Random? random}) : _random = random ?? Random.secure();

  /// Where the key and the pins are kept.
  final File file;

  final Random _random;

  String _secret = '';
  List<PairedBrowser> _paired = const <PairedBrowser>[];

  /// This device's 32-byte secret, made once and kept.
  String get secret => _secret;

  /// The browsers pinned, most recently paired first.
  List<PairedBrowser> get paired => _paired;

  /// Reads the file, or makes a key the first time.
  void load() {
    try {
      if (file.existsSync()) {
        final Map<String, dynamic> held =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        _secret = (held['secret'] as String?) ?? '';
        _paired = <PairedBrowser>[
          for (final Object? row
              in (held['paired'] as List?) ?? const <Object?>[])
            if (row is Map<String, dynamic>) PairedBrowser.from(row),
        ];
      }
    } on Object {
      // A file that will not read is a file with no key in it. Making a new one
      // un-pairs every browser, which is recoverable by pairing again; refusing
      // to start is not.
      _secret = '';
      _paired = const <PairedBrowser>[];
    }
    if (_secret.length != 64) {
      _secret = fresh(32);
      _save();
    }
  }

  /// Fresh bytes as hex, from the platform CSPRNG — the core has none (ADR-0005).
  String fresh(int bytes) {
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < bytes; i++) {
      out.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return out.toString();
  }

  /// Whether a public key is one this phone accepts ops from.
  bool knows(String public) =>
      _paired.any((PairedBrowser b) => b.public == public);

  /// Pins a browser. Only ever called after a reader said the digits match.
  void pin(PairedBrowser browser) {
    _paired = <PairedBrowser>[
      browser,
      for (final PairedBrowser b in _paired)
        if (b.public != browser.public) b,
    ];
    _save();
  }

  /// Forgets one. Its ops stay — only the key goes.
  void forget(String public) {
    _paired = <PairedBrowser>[
      for (final PairedBrowser b in _paired)
        if (b.public != public) b,
    ];
    _save();
  }

  void _save() {
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        jsonEncode(<String, Object?>{
          'secret': _secret,
          'paired': <Object?>[
            for (final PairedBrowser b in _paired) b.toJson(),
          ],
        }),
        flush: true,
      );
    } on Object {
      // Nothing to do and nothing to say: pairing still works for this run, and
      // the reader pairs again after a restart.
    }
  }
}

/// Whether an IPv4 address is one a home or office network hands out.
///
/// A public address on a phone is a carrier-grade NAT address or a tethering
/// oddity, and a code pointing at one would send the browser somewhere that is
/// not this phone.
bool isPrivateV4(String address) {
  final List<String> parts = address.split('.');
  if (parts.length != 4) return false;
  final List<int?> octets = <int?>[
    for (final String p in parts) int.tryParse(p),
  ];
  if (octets.any((int? o) => o == null || o < 0 || o > 255)) return false;
  final int a = octets[0] ?? 0;
  final int b = octets[1] ?? 0;
  if (a == 10) return true;
  if (a == 192 && b == 168) return true;
  if (a == 172 && b >= 16 && b <= 31) return true;
  // Link-local, which is what two devices fall back to with no router between
  // them. Rare, and it works.
  if (a == 169 && b == 254) return true;
  return false;
}

/// This phone's address on the local network, or null when it has none.
///
/// A phone on mobile data with no Wi-Fi has none, and the sheet then says so
/// rather than showing a code that nothing can reach.
Future<String?> lanAddress() async {
  try {
    final List<NetworkInterface> interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    for (final NetworkInterface face in interfaces) {
      for (final InternetAddress address in face.addresses) {
        if (isPrivateV4(address.address)) return address.address;
      }
    }
  } on Object {
    // Some platforms refuse to enumerate. No address is an answer this handles.
  }
  return null;
}

/// A browser part-way through pairing: it has said hello, and may not have
/// revealed its nonce yet.
class _Pending {
  _Pending({required this.public, required this.name, required this.nonce});

  final String public;
  final String name;

  /// This phone's nonce, committed to before the browser revealed its own.
  final String nonce;

  String? theirNonce;
}

/// What the pairing sheet is showing right now.
class LinkState {
  const LinkState({this.code, this.host, this.digits, this.asking, this.fault});

  /// The code to show, once the listener is up.
  final String? code;

  /// The address it points at, for the line under the code.
  final String? host;

  /// Six digits to compare, once a browser has revealed its nonce.
  final String? digits;

  /// What that browser calls itself.
  final String? asking;

  /// Why there is no code: no network, or no free port.
  final String? fault;
}

/// The phone's side of the link.
class LinkListener {
  LinkListener({required this.keeper, required this.brain, this.onChanged});

  /// This phone's key and pins.
  final LinkKeeper keeper;

  /// The open core. Every answer is the core's; this only carries bytes.
  final Brain brain;

  /// Called after an exchange changes the log, and when the state to show
  /// changes, so the screen re-reads.
  final void Function()? onChanged;

  HttpServer? _server;
  String? _host;
  int _slot = 0;
  _Pending? _pending;
  String? _digits;

  /// True only while the pairing sheet is open. A browser that says hello at
  /// any other time is refused: pairing needs a person looking at the phone.
  bool pairing = false;

  /// Whether the listener is up.
  bool get listening => _server != null;

  /// What the sheet should draw.
  LinkState get state {
    if (_server == null || _host == null) {
      return const LinkState(
        fault:
            'This phone is not on a local network, so there is nothing for a '
            'browser to reach. Join the Wi-Fi the computer is on.',
      );
    }
    final String code =
        (jsonDecode(brain.linkWhere(_host ?? '', _slot))
                as Map<String, dynamic>)['code']
            as String;
    return LinkState(
      code: code,
      host: _host,
      digits: _digits,
      asking: _pending?.name,
    );
  }

  /// Starts listening, if it can. Does nothing when it already is.
  Future<void> start() async {
    if (_server != null) return;
    final String? host = await lanAddress();
    if (host == null) {
      onChanged?.call();
      return;
    }

    for (int slot = 0; slot < portSlots; slot++) {
      try {
        // Bound to every interface, because the address the browser dials is
        // this phone's address on the network rather than one this process
        // chooses. The reader has to be looking at the code for anything to
        // happen at all, and nothing is accepted from a browser that is not
        // pinned.
        final HttpServer server = await HttpServer.bind(
          InternetAddress.anyIPv4,
          portBase + slot,
          shared: false,
        );
        _server = server;
        _host = host;
        _slot = slot;
        server.listen(_handle, onError: (Object _) {});
        onChanged?.call();
        return;
      } on SocketException {
        continue; // That port is taken. Try the next of the eight.
      }
    }
    onChanged?.call();
  }

  /// Stops listening and forgets anything half-paired.
  Future<void> stop() async {
    final HttpServer? server = _server;
    _server = null;
    _host = null;
    _pending = null;
    _digits = null;
    pairing = false;
    await server?.close(force: true);
  }

  /// The reader says the digits match. **The only thing that pins a key.**
  void confirm() {
    final _Pending? asking = _pending;
    if (asking == null) return;
    keeper.pin(
      PairedBrowser(
        public: asking.public,
        name: asking.name,
        at: DateTime.now(),
      ),
    );
    _pending = null;
    _digits = null;
    onChanged?.call();
  }

  /// The reader says they do not match, or changes their mind. Nothing is kept.
  void refuse() {
    _pending = null;
    _digits = null;
    onChanged?.call();
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      // A web page in the same browser could dial this address; an extension
      // service worker sends its own origin, and a page sends the site's. Only
      // the extension is answered.
      // Every one of these is `await`ed rather than returned bare: a bare
      // `return future` inside `try` leaves the try before the future
      // completes, so a failure inside one of them would escape this catch and
      // the dialling browser would get no reply at all instead of the 400 the
      // catch exists to send.
      final String? origin = request.headers.value('origin');
      if (origin != null && !origin.startsWith('chrome-extension://')) {
        return await _say(request, HttpStatus.forbidden, 'not for web pages');
      }

      final String body = await utf8.decoder.bind(request).join();
      switch (request.uri.path) {
        case '/link/v1/hello':
          return await _hello(request, body);
        case '/link/v1/reveal':
          return await _reveal(request, body);
        case '/link/v1/exchange':
          return await _exchange(request, body);
        default:
          return await _say(request, HttpStatus.notFound, 'no such path');
      }
    } on Object catch (error) {
      return _say(request, HttpStatus.badRequest, '$error');
    }
  }

  /// Step one: the browser's key, and this phone's commitment to its nonce.
  Future<void> _hello(HttpRequest request, String body) async {
    if (!pairing) {
      return _say(
        request,
        HttpStatus.locked,
        'open Your browser on the phone to pair',
      );
    }
    final Map<String, dynamic> said = jsonDecode(body) as Map<String, dynamic>;
    final String public = (said['public'] as String?) ?? '';
    final String name = (said['name'] as String?) ?? 'A browser';

    final _Pending asking = _Pending(
      public: public,
      name: name,
      nonce: keeper.fresh(32),
    );
    // Committed before the browser has revealed anything, which is what makes
    // the digits worth comparing.
    final String committed = brain.linkCommit(
      keeper.secret,
      public,
      asking.nonce,
    );
    _pending = asking;
    _digits = null;
    onChanged?.call();

    final Map<String, dynamic> reply =
        jsonDecode(committed) as Map<String, dynamic>;
    return _say(
      request,
      HttpStatus.ok,
      jsonEncode(<String, Object?>{...reply, 'name': 'Your phone'}),
    );
  }

  /// Step two: the browser's nonce, and then this phone's. Both screens can now
  /// work out the same six digits.
  Future<void> _reveal(HttpRequest request, String body) async {
    final _Pending? asking = _pending;
    final Map<String, dynamic> said = jsonDecode(body) as Map<String, dynamic>;
    if (!pairing ||
        asking == null ||
        asking.public != (said['public'] as String?)) {
      return _say(request, HttpStatus.forbidden, 'say hello first');
    }

    asking.theirNonce = (said['nonce'] as String?) ?? '';
    final Map<String, dynamic> shown =
        jsonDecode(
              brain.linkDigits(
                asking.public,
                jsonDecode(brain.linkPublic(keeper.secret))['public'] as String,
                asking.theirNonce ?? '',
                asking.nonce,
              ),
            )
            as Map<String, dynamic>;
    _digits = shown['digits'] as String?;
    onChanged?.call();

    return _say(
      request,
      HttpStatus.ok,
      jsonEncode(<String, Object?>{'nonce': asking.nonce}),
    );
  }

  /// The exchange itself, from a browser this phone pinned.
  Future<void> _exchange(HttpRequest request, String body) async {
    final String from = request.headers.value('x-link-from') ?? '';
    if (!keeper.knows(from)) {
      return _say(request, HttpStatus.forbidden, 'this browser is not paired');
    }

    // Merged, written through and answered by the core. A call that does not
    // open — a changed byte, another browser's key — throws here and is refused
    // whole, which is the only safe answer to an op log.
    final Map<String, dynamic> answered =
        jsonDecode(
              brain.linkAnswer(
                keeper.secret,
                from,
                keeper.fresh(24),
                body,
                linkPage,
              ),
            )
            as Map<String, dynamic>;

    if (((answered['merged'] as num?)?.toInt() ?? 0) > 0) onChanged?.call();
    return _say(request, HttpStatus.ok, (answered['body'] as String?) ?? '');
  }

  Future<void> _say(HttpRequest request, int status, String body) async {
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.text;
    request.response.write(body);
    await request.response.close();
  }
}
