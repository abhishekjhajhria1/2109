/// Messages while the reader is busy, and texts they ask Saekhi to send
/// (ADR-0182).
///
/// The core decides when the reader is busy and what a busy reply says
/// (`brain_busy_with`), and what they are told afterwards
/// (`brain_messages_with`). This hands the core's answer to the phone's
/// listener (`MessageWatch.kt`), which follows it while the app is closed,
/// and brings back what it caught. **It decides nothing.**
///
/// Who may get a busy reply, and the reader's own sentence, are kept on the
/// phone by `Messages.kt` and never in the log: the names are other people's,
/// and an append-only log would keep them forever.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Someone the reader picked to be told they are busy.
@immutable
class Picked {
  const Picked({required this.name, required this.number});

  final String name;
  final String number;

  static List<Picked> parseAll(String? json) {
    final Object? decoded = json == null ? null : jsonDecode(json);
    if (decoded is! List) return const <Picked>[];
    return <Picked>[
      for (final Object? row in decoded)
        if (row is Map<String, dynamic> &&
            (row['name'] as String? ?? '').isNotEmpty)
          Picked(
            name: row['name'] as String,
            number: row['number'] as String? ?? '',
          ),
    ];
  }
}

/// One message caught while the reader was busy, as the core worded it.
@immutable
class BusyRow {
  const BusyRow({
    required this.who,
    required this.app,
    required this.said,
    required this.at,
    required this.kind,
    required this.done,
    required this.replies,
    this.task,
  });

  final String who;
  final String app;
  final String said;
  final DateTime at;

  /// `meeting`, `request`, `question`, `thanks` or `note`.
  final String kind;

  /// `replied` when the busy reply went; `waiting` otherwise.
  final String done;

  /// Replies the reader can send in one tap; none for a group.
  final List<String> replies;

  /// A line for the list, when the message asks for something.
  final String? task;
}

/// What the reader is told after a busy stretch: the core's sentence and the
/// messages, newest first.
@immutable
class BusyDigest {
  const BusyDigest({required this.said, required this.rows});

  final String said;
  final List<BusyRow> rows;

  /// `null` for the core's `null`, or anything that is not a digest.
  static BusyDigest? parse(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) return null;
    final String said = decoded['said'] as String? ?? '';
    if (said.isEmpty) return null;
    return BusyDigest(
      said: said,
      rows: <BusyRow>[
        for (final Object? r in (decoded['rows'] as List?) ?? const <Object?>[])
          if (r is Map<String, dynamic>)
            BusyRow(
              who: r['who'] as String? ?? '',
              app: r['app'] as String? ?? '',
              said: r['said'] as String? ?? '',
              at: DateTime.fromMillisecondsSinceEpoch(
                (r['at_ms'] as num?)?.toInt() ?? 0,
              ),
              kind: r['kind'] as String? ?? 'note',
              done: r['done'] as String? ?? 'waiting',
              replies: <String>[
                for (final Object? x
                    in (r['replies'] as List?) ?? const <Object?>[])
                  if (x is String) x,
              ],
              task: r['task'] as String?,
            ),
      ],
    );
  }
}

/// The phone's side: access, the reader's list and words, what was caught,
/// and the ways a message leaves.
class Messaging extends ChangeNotifier {
  Messaging({MethodChannel? channel, @visibleForTesting bool? android})
    : _channel = channel ?? const MethodChannel('constellation/messages'),
      _onAndroid = android {
    _channel.setMethodCallHandler(_fromPlatform);
  }

  final MethodChannel _channel;

  /// Whether Saekhi's notification access is on in Android's settings.
  bool access = false;

  /// Whether this build has the notification listener at all. The test APK
  /// handed over by hand leaves it out, because Play Protect in India refuses
  /// to install an app that declares it (`src/sideload/AndroidManifest.xml`);
  /// then there is nothing for Android's switch to turn on.
  bool listener = true;

  /// Whether this build may send a text itself. The test APK leaves SEND_SMS
  /// out with the listener (8 Dec 2026): Play Protect refused the 7 Dec one,
  /// which had no listener and still declared it. A text the reader asks for
  /// then opens written in their own app, as it does for anyone who has not
  /// made Saekhi the assistant.
  bool texts = true;

  /// Whether Saekhi is the phone's assistant: the one case a text may be
  /// sent without the messaging app.
  bool assistant = false;

  /// Whether a text may be sent now: the assistant, with the permission.
  bool smsReady = false;

  /// The people a busy reply may go to.
  List<Picked> people = const <Picked>[];

  /// The reader's own busy sentence; empty is the core's default.
  String words = '';

  /// What the reader is told about messages caught while busy, or null.
  BusyDigest? digest;

  Completer<void>? _picking;

  /// Set only by a test, which runs on the host but stands in for a phone.
  final bool? _onAndroid;

  bool get _android => _onAndroid ?? Platform.isAndroid;

  /// Asks the phone where everything stands.
  Future<void> look() async {
    if (!_android) return;
    try {
      access = await _channel.invokeMethod<bool>('access') ?? false;
      assistant = await _channel.invokeMethod<bool>('assistant') ?? false;
      smsReady = await _channel.invokeMethod<bool>('smsReady') ?? false;
      people = Picked.parseAll(await _channel.invokeMethod<String>('people'));
      words = await _channel.invokeMethod<String>('words') ?? '';
    } on Object {
      // No channel (a test, another platform): nothing is on.
    }
    try {
      listener = await _channel.invokeMethod<bool>('listener') ?? true;
      texts = await _channel.invokeMethod<bool>('texts') ?? true;
    } on Object {
      // A phone side that cannot say: the whole app, as before.
    }
    notifyListeners();
  }

  Future<void> openAccess() async {
    try {
      await _channel.invokeMethod<bool>('openAccess');
    } on Object {
      // Settings would not open.
    }
  }

  /// Android's contact picker: one person, added to the list.
  Future<void> pick() async {
    final Completer<void> done = Completer<void>();
    _picking = done;
    try {
      if (await _channel.invokeMethod<bool>('pick') != true) return;
      await done.future;
    } on Object {
      // The picker would not open.
    } finally {
      _picking = null;
    }
  }

  Future<void> forget(String name) async {
    try {
      people = Picked.parseAll(
        await _channel.invokeMethod<String>('forget', <String, Object?>{
          'name': name,
        }),
      );
    } on Object {
      return;
    }
    notifyListeners();
  }

  Future<void> setWords(String next) async {
    words = next;
    try {
      await _channel.invokeMethod<bool>('setWords', <String, Object?>{
        'words': next,
      });
    } on Object {
      // Kept for this run at least.
    }
    notifyListeners();
  }

  /// Hands the core's answer to the listener. [read] off deletes everything
  /// it kept.
  Future<void> configure({
    required bool read,
    required bool reply,
    String windows = '[]',
    String? open,
  }) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<bool>('configure', <String, Object?>{
        'read': read,
        'reply': reply,
        'windows': windows,
        'open': open,
      });
    } on Object {
      // No listener to configure.
    }
  }

  /// What the listener caught while the reader was busy, as JSON.
  Future<String> caught() async {
    if (!_android) return '[]';
    try {
      return await _channel.invokeMethod<String>('caught') ?? '[]';
    } on Object {
      return '[]';
    }
  }

  /// The reader has seen it: everything caught is deleted.
  Future<void> clear() async {
    digest = null;
    notifyListeners();
    try {
      await _channel.invokeMethod<bool>('clear');
    } on Object {
      // Nothing was kept.
    }
  }

  /// A reply the reader picked, through the conversation's own Reply
  /// button. False when that button is gone; then [openChat].
  Future<bool> reply(String who, String words) async {
    try {
      return await _channel.invokeMethod<bool>('reply', <String, Object?>{
            'who': who,
            'words': words,
          }) ??
          false;
    } on Object {
      return false;
    }
  }

  /// Asks for the SMS permission, at a tap, as the phone's assistant only.
  Future<void> askSms() async {
    try {
      await _channel.invokeMethod<bool>('askSms');
    } on Object {
      // Not asked.
    }
    await look();
  }

  /// A text the reader asked for, sent by Saekhi itself.
  Future<bool> sms(String number, String words) async {
    try {
      return await _channel.invokeMethod<bool>('sms', <String, Object?>{
            'number': number,
            'words': words,
          }) ??
          false;
    } on Object {
      return false;
    }
  }

  /// The person on the list these words name, by name, or null.
  Picked? named(String who) {
    final String plain = who.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (plain.isEmpty) return null;
    for (final Picked p in people) {
      if (p.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '') == plain) {
        return p;
      }
    }
    return null;
  }

  /// Tells whoever is drawing the digest that it changed.
  void notify() => notifyListeners();

  Future<void> _fromPlatform(MethodCall call) async {
    switch (call.method) {
      case 'picked':
        if (call.arguments is String) {
          people = Picked.parseAll(call.arguments as String);
          notifyListeners();
        }
        final Completer<void>? picking = _picking;
        if (picking != null && !picking.isCompleted) picking.complete();
      case 'smsPermission':
        await look();
    }
  }
}
