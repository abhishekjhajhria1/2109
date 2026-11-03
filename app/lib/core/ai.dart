/// The reader's own key, and the calls it pays for (ADR-0070).
///
/// ## A socket and a keyring, and nothing else
///
/// Every decision about *what is said* and *what may be shown* is in the core.
/// `brain_ai_explain` and `brain_ai_capture_note` build a complete request
/// **except the key**; `brain_ai_answer` reads what comes back and refuses
/// anything that is not usable words. This file adds the one header the core
/// deliberately will not hold, opens the connection, and remembers the answer.
///
/// If you find yourself writing an `if` here about what to send, it belongs in
/// `crates/wire/src/ai.rs` instead.
///
/// ## Where the key lives
///
/// In the Android keystore, through [Secrets] — so the bytes that encrypt it
/// never enter this process. **Never in the op log**, which is exported and
/// merged onto other devices; a secret in it would be a secret in every backup.
///
/// On a platform with no such channel — a desktop, a test — it falls back to a
/// file beside the log, and [Assistant.storedSafely] is false so the screen can
/// say so plainly rather than implying a safety that is not there.
///
/// ## Answers are cached, never logged
///
/// An explanation is refetchable, so it is not state (ADR-0001's rule about
/// what may be an op). It lives in `ai-cache.json` and can be deleted without
/// losing anything. Nothing a model returns reaches the log — the only op any
/// of this writes is `AiCallMade`, which counts what was spent.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'brain.dart';
import 'horizon.dart';

/// One provider a reader can bring a key from, as the core lists them.
class AiProvider {
  const AiProvider({
    required this.id,
    required this.name,
    required this.dialect,
    required this.baseUrl,
    required this.model,
    required this.keyAt,
    required this.note,
  });

  /// Every provider the core offers, in the order it offers them.
  static List<AiProvider> parseAll(String json) => <AiProvider>[
    for (final Object? row in jsonDecode(json) as List<Object?>)
      if (row is Map<String, dynamic>)
        AiProvider(
          id: (row['id'] as String?) ?? '',
          name: (row['name'] as String?) ?? '',
          dialect: (row['dialect'] as String?) ?? 'openai',
          baseUrl: (row['base_url'] as String?) ?? '',
          model: (row['model'] as String?) ?? '',
          keyAt: (row['key_at'] as String?) ?? '',
          note: (row['note'] as String?) ?? '',
        ),
  ];

  final String id;
  final String name;

  /// `anthropic` or `openai`.
  final String dialect;

  /// Empty for "something else", where the reader types one.
  final String baseUrl;

  /// Empty where there is no default worth guessing.
  final String model;

  /// Where to get a key. Empty for "something else".
  final String keyAt;

  /// The one thing to know before choosing it.
  final String note;
}

/// What the reader chose. **Holds no key.**
class AiSetup {
  const AiSetup({
    required this.provider,
    required this.dialect,
    required this.baseUrl,
    required this.model,
  });

  factory AiSetup.of(AiProvider provider) => AiSetup(
    provider: provider.id,
    dialect: provider.dialect,
    baseUrl: provider.baseUrl,
    model: provider.model,
  );

  static AiSetup? read(Map<String, dynamic> m) {
    final String provider = (m['provider'] as String?) ?? '';
    if (provider.isEmpty) return null;
    return AiSetup(
      provider: provider,
      dialect: (m['dialect'] as String?) ?? 'openai',
      baseUrl: (m['base_url'] as String?) ?? '',
      model: (m['model'] as String?) ?? '',
    );
  }

  final String provider;
  final String dialect;
  final String baseUrl;
  final String model;

  AiSetup with_({String? baseUrl, String? model}) => AiSetup(
    provider: provider,
    dialect: dialect,
    baseUrl: baseUrl ?? this.baseUrl,
    model: model ?? this.model,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'provider': provider,
    'dialect': dialect,
    'base_url': baseUrl,
    'model': model,
  };

  /// What the core takes: a dialect, an address and a model.
  String get endpoint => jsonEncode(<String, dynamic>{
    'dialect': dialect,
    'base_url': baseUrl,
    'model': model,
  });
}

/// Words a provider said, and what they cost.
class AiAnswer {
  const AiAnswer({
    required this.purpose,
    required this.said,
    required this.tokensIn,
    required this.tokensOut,
  });

  factory AiAnswer.parse(String json) {
    final Map<String, dynamic> m = jsonDecode(json) as Map<String, dynamic>;
    return AiAnswer(
      purpose: (m['purpose'] as String?) ?? '',
      said: (m['said'] as String?) ?? '',
      tokensIn: (m['tokens_in'] as num?)?.toInt() ?? 0,
      tokensOut: (m['tokens_out'] as num?)?.toInt() ?? 0,
    );
  }

  final String purpose;
  final String said;
  final int tokensIn;
  final int tokensOut;
}

/// One card a model drafted, before the reader has kept it.
class Draft {
  const Draft({required this.prompt, required this.answer});

  /// Every draft in the core's checked list. A row missing either side is
  /// skipped rather than drawn half empty.
  static List<Draft> parseAll(Object? rows) => <Draft>[
    for (final Object? row in (rows as List<Object?>?) ?? const <Object?>[])
      if (row is Map<String, dynamic> &&
          (row['prompt'] as String?)?.isNotEmpty == true &&
          (row['answer'] as String?)?.isNotEmpty == true)
        Draft(prompt: row['prompt'] as String, answer: row['answer'] as String),
  ];

  final String prompt;
  final String answer;
}

/// Something a reader can act on: a sentence, never a stack trace.
class AiTrouble implements Exception {
  const AiTrouble(this.said);

  final String said;

  @override
  String toString() => said;
}

/// The keyring. Android's keystore where there is one, a file where there is not.
class Secrets {
  const Secrets._(this._channel, this._fallback, this.encrypted);

  static const MethodChannel _platform = MethodChannel('constellation/secrets');

  /// Opens the keyring, learning on the way whether it can actually protect
  /// anything here.
  static Future<Secrets> open(Directory support) async {
    final File fallback = File(
      '${support.path}${Platform.pathSeparator}keyring.json',
    );
    try {
      final bool? encrypted = await _platform.invokeMethod<bool>('encrypted');
      return Secrets._(_platform, fallback, encrypted ?? false);
    } on MissingPluginException {
      // A desktop, or a test. Say so rather than failing: the feature still
      // works, and the screen tells the truth about where the key sits.
      return Secrets._(null, fallback, false);
    } on PlatformException {
      return Secrets._(null, fallback, false);
    }
  }

  final MethodChannel? _channel;
  final File _fallback;

  /// Whether the key is protected by the platform, or merely on the disk.
  final bool encrypted;

  Future<void> put(String name, String value) async {
    final MethodChannel? channel = _channel;
    if (channel != null) {
      await channel.invokeMethod<bool>('put', <String, String>{
        'name': name,
        'value': value,
      });
      return;
    }
    final Map<String, dynamic> held = await _held();
    held[name] = value;
    await _fallback.writeAsString(jsonEncode(held), flush: true);
  }

  Future<String?> get(String name) async {
    final MethodChannel? channel = _channel;
    if (channel != null) {
      try {
        return await channel.invokeMethod<String>('get', <String, String>{
          'name': name,
        });
      } on PlatformException {
        // A restored backup carries the ciphertext and not the keystore key.
        return null;
      }
    }
    return (await _held())[name] as String?;
  }

  Future<void> forget(String name) async {
    final MethodChannel? channel = _channel;
    if (channel != null) {
      await channel.invokeMethod<bool>('forget', <String, String>{
        'name': name,
      });
      return;
    }
    final Map<String, dynamic> held = await _held();
    held.remove(name);
    await _fallback.writeAsString(jsonEncode(held), flush: true);
  }

  Future<Map<String, dynamic>> _held() async {
    if (!_fallback.existsSync()) return <String, dynamic>{};
    try {
      return jsonDecode(await _fallback.readAsString()) as Map<String, dynamic>;
    } on FormatException {
      return <String, dynamic>{};
    }
  }
}

/// The reader's own assistant: their provider, their key, their bill.
class Assistant {
  Assistant._(
    this._settings,
    this._cacheFile,
    this._secrets,
    this._setup,
    this._cache,
  );

  /// The name the key is filed under. One key; changing provider replaces it.
  static const String _keyName = 'provider-key';

  /// How long a call may take before it is given up on.
  ///
  /// A model that has not answered in a minute is one the reader has stopped
  /// waiting for. The tokens are spent either way — see the note on spending.
  static const Duration _patience = Duration(seconds: 60);

  /// The most answers kept. Beyond this the oldest go, because a cache that
  /// grows forever is a file somebody eventually has to explain.
  static const int _keep = 200;

  /// Opens what was set up last time, if anything.
  static Future<Assistant> open(Directory support) async {
    final String sep = Platform.pathSeparator;
    final File settings = File('${support.path}${sep}ai.json');
    final File cache = File('${support.path}${sep}ai-cache.json');
    final Secrets secrets = await Secrets.open(support);

    AiSetup? setup;
    if (settings.existsSync()) {
      try {
        setup = AiSetup.read(
          jsonDecode(await settings.readAsString()) as Map<String, dynamic>,
        );
      } on FormatException {
        setup = null;
      }
    }

    Map<String, String> held = <String, String>{};
    if (cache.existsSync()) {
      try {
        held = (jsonDecode(await cache.readAsString()) as Map<String, dynamic>)
            .map((String k, Object? v) => MapEntry<String, String>(k, '$v'));
      } on FormatException {
        held = <String, String>{};
      }
    }

    return Assistant._(settings, cache, secrets, setup, held);
  }

  final File _settings;
  final File _cacheFile;
  final Secrets _secrets;
  final Map<String, String> _cache;

  AiSetup? _setup;

  /// What the reader chose, or null when they have not.
  AiSetup? get setup => _setup;

  /// Whether the key is protected by the platform rather than just stored.
  bool get storedSafely => _secrets.encrypted;

  /// Whether the reader chose Saekhi Horizon rather than a key of their own
  /// (ADR-0147).
  bool get onHorizon => _setup?.provider == horizonId;

  /// This phone's anonymous Horizon install id, minted the first time it is
  /// needed and kept in the keyring: what Horizon counts a day's answers
  /// against, and what a report is sent with. Never sent anywhere else.
  Future<String> install() async {
    final String? held = await _secrets.get(_installName);
    if (held != null && held.isNotEmpty) return held;
    final String fresh = mintInstall();
    await _secrets.put(_installName, fresh);
    return fresh;
  }

  static const String _installName = 'horizon-install';

  /// Whether there is a provider *and* a key.
  Future<bool> get ready async =>
      _setup != null && (await _secrets.get(_keyName))?.isNotEmpty == true;

  /// Keeps a choice and its key. The key goes to the keyring, never here.
  Future<void> use(AiSetup setup, String key) async {
    _setup = setup;
    await _settings.writeAsString(jsonEncode(setup.toJson()), flush: true);
    if (key.trim().isNotEmpty) {
      await _secrets.put(_keyName, key.trim());
    }
  }

  /// Forgets the key and the choice, and empties the cache with them.
  ///
  /// The cache goes too: it holds answers the reader paid for under a key they
  /// have just withdrawn, and leaving them would be keeping something after
  /// being told to stop.
  Future<void> forget() async {
    _setup = null;
    _cache.clear();
    await _secrets.forget(_keyName);
    if (_settings.existsSync()) await _settings.delete();
    if (_cacheFile.existsSync()) await _cacheFile.delete();
  }

  /// An answer already paid for, if there is one.
  String? remembered(String purpose, String subject) =>
      _cache[_where(purpose, subject)];

  /// An explanation of [concept], leaning only on what the reader holds.
  ///
  /// [spent] is called with what the provider charged, so the caller can write
  /// the `AiCallMade` op through the host. It is **not** called when the call
  /// never reached a provider.
  Future<AiAnswer> explain(
    Brain brain,
    String concept, {
    required void Function(String purpose, int tokensIn, int tokensOut) spent,
    bool fresh = false,
  }) => _ask(
    brain,
    subject: concept,
    building: (AiSetup setup) =>
        brain.aiExplain(concept, setup.endpoint, DateTime.now()),
    spent: spent,
    fresh: fresh,
  );

  /// An answer to [question], worded by the reader's own AI from only the
  /// passages the core cited for it (ADR-0143).
  Future<AiAnswer> answerFrom(
    Brain brain,
    String question, {
    required void Function(String purpose, int tokensIn, int tokensOut) spent,
    bool fresh = false,
  }) => _ask(
    brain,
    subject: question.trim().toLowerCase(),
    building: (AiSetup setup) =>
        brain.aiAsk(question, setup.endpoint, DateTime.now()),
    spent: spent,
    fresh: fresh,
  );

  /// A sentence or two about something saved, for when it comes up as a task.
  Future<AiAnswer> noteOn(
    Brain brain,
    String capture, {
    required void Function(String purpose, int tokensIn, int tokensOut) spent,
    bool fresh = false,
  }) => _ask(
    brain,
    subject: capture,
    building: (AiSetup setup) =>
        brain.aiCaptureNote(capture, setup.endpoint, DateTime.now()),
    spent: spent,
    fresh: fresh,
  );

  Future<AiAnswer> _ask(
    Brain brain, {
    required String subject,
    required String Function(AiSetup) building,
    required void Function(String purpose, int tokensIn, int tokensOut) spent,
    required bool fresh,
  }) async {
    final AiSetup? setup = _setup;
    if (setup == null) {
      throw const AiTrouble('Choose a provider and paste a key first.');
    }

    final String call;
    try {
      call = building(setup);
    } on BrainError catch (e) {
      // The core refuses an address a key should not go to, and a model that
      // was never named. Both are sentences written for a person.
      throw AiTrouble(e.message);
    }

    final Map<String, dynamic> made = jsonDecode(call) as Map<String, dynamic>;
    final String purpose = (made['purpose'] as String?) ?? '';
    final String? already = fresh ? null : remembered(purpose, subject);
    if (already != null) {
      return AiAnswer(
        purpose: purpose,
        said: already,
        tokensIn: 0,
        tokensOut: 0,
      );
    }

    final String key = (await _secrets.get(_keyName)) ?? '';
    if (key.isEmpty) {
      throw const AiTrouble('There is no key saved. Add one to ask.');
    }

    final Map<String, dynamic> request =
        made['request'] as Map<String, dynamic>;
    final AiAnswer answer = await _post(
      request,
      key,
      (int status, String body) =>
          AiAnswer.parse(brain.aiAnswer(purpose, setup.dialect, status, body)),
    );

    spent(purpose, answer.tokensIn, answer.tokensOut);
    await _remember(purpose, subject, answer.said);
    return answer;
  }

  /// Up to four cards about [concept], drafted by the reader's own AI from
  /// [note] — or, with no note, from the syllabus's own explanation.
  ///
  /// **Drafts, never cards** (ADR-0090). Nothing is written here; the screen
  /// shows each one and writes only what the reader keeps. Not cached: a
  /// second ask is somebody wanting different questions, and handing back the
  /// same four would be the app not listening.
  Future<List<Draft>> draft(
    Brain brain,
    String concept, {
    String? note,
    required void Function(String purpose, int tokensIn, int tokensOut) spent,
  }) async {
    final AiSetup? setup = _setup;
    if (setup == null) {
      throw const AiTrouble('Choose a provider and paste a key first.');
    }

    final String call;
    try {
      call = brain.aiDraftCards(concept, note, setup.endpoint, DateTime.now());
    } on BrainError catch (e) {
      throw AiTrouble(e.message);
    }
    final Map<String, dynamic> made = jsonDecode(call) as Map<String, dynamic>;
    final String purpose = (made['purpose'] as String?) ?? 'generate_cards';

    final String key = (await _secrets.get(_keyName)) ?? '';
    if (key.isEmpty) {
      throw const AiTrouble('There is no key saved. Add one to ask.');
    }

    final Map<String, dynamic> read = await _post(
      made['request'] as Map<String, dynamic>,
      key,
      (int status, String body) =>
          jsonDecode(brain.aiDrafts(concept, setup.dialect, status, body))
              as Map<String, dynamic>,
    );
    spent(
      purpose,
      (read['tokens_in'] as num?)?.toInt() ?? 0,
      (read['tokens_out'] as num?)?.toInt() ?? 0,
    );
    return Draft.parseAll(read['cards']);
  }

  /// The one place this app opens a connection to a model.
  ///
  /// [reading] is the core's reader for this kind of call, handed the status
  /// and body exactly as they came back.
  Future<T> _post<T>(
    Map<String, dynamic> request,
    String key,
    T Function(int status, String body) reading,
  ) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);

    try {
      final HttpClientRequest sending = await client.postUrl(
        Uri.parse(request['url'] as String),
      );

      for (final Object? pair in request['headers'] as List<Object?>) {
        if (pair is List<Object?> && pair.length == 2) {
          sending.headers.set('${pair[0]}', '${pair[1]}');
        }
      }

      // The one header the core will not hold. Everything above came from it.
      final Map<String, dynamic> where = request['key'] as Map<String, dynamic>;
      sending.headers.set('${where['header']}', '${where['prefix'] ?? ''}$key');

      sending.add(utf8.encode(request['body'] as String));
      final HttpClientResponse got = await sending.close().timeout(_patience);
      final String body = await got.transform(utf8.decoder).join();

      try {
        return reading(got.statusCode, body);
      } on BrainError catch (e) {
        throw AiTrouble(e.message);
      }
    } on SocketException {
      throw const AiTrouble('No network. This is the one part that needs one.');
    } on TimeoutException {
      throw const AiTrouble('The provider did not answer in time.');
    } on HandshakeException {
      throw const AiTrouble('That address could not be trusted.');
    } finally {
      client.close();
    }
  }

  String _where(String purpose, String subject) =>
      '$purpose|$subject|${_setup?.model ?? ""}';

  Future<void> _remember(String purpose, String subject, String said) async {
    _cache[_where(purpose, subject)] = said;
    while (_cache.length > _keep) {
      _cache.remove(_cache.keys.first);
    }
    await _cacheFile.writeAsString(jsonEncode(_cache), flush: true);
  }
}
