/// The core's own isolate (ADR-0199): where the refresh is read, so the
/// screen keeps drawing while the core answers.
///
/// Since Flutter 3.29 the UI isolate runs on Android's main thread, and a
/// refresh was about fifty-five synchronous calls into the core on it - one
/// pause in which nothing drew and no touch was heard. Here those calls run on
/// a second isolate holding the same handle, borrowed by its address, and only
/// the raw answers come back. The UI isolate parses them - skipping every
/// answer whose words have not changed (ADR-0162) - and draws.
///
/// **Writes stay where they were**: on the UI isolate, synchronous, through
/// `CoreHost.act`. The library's gate (`crates/ffi/src/gate.rs`) lets one call
/// in at a time from either isolate, so a tap made mid-refresh waits for one
/// answer, not fifty-five. A refresh that a write landed in the middle of is
/// read again rather than shown: [Reading.whole] counts the log before and
/// after.
///
/// **Under `flutter test` there is no second isolate.** The host runs the
/// same [readAll] inline, so every widget test sees the refresh it always saw,
/// and `test/worker_test.dart` drives the real isolate on its own.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'answers.dart' show RoutineView;
import 'brain.dart';

/// What one refresh asks of the core.
class ReadAsk {
  const ReadAsk({
    required this.address,
    required this.now,
    required this.phone,
    required this.kept,
  });

  /// The handle to read, by address ([Brain.address]).
  final int address;

  /// The moment every answer is about - one for the whole refresh, so no two
  /// answers in it disagree about the time.
  final DateTime now;

  /// What the phone sensed, as the core reads it (`CoreHost._phone`).
  final String phone;

  /// Where the last refresh's *what moved* left off.
  final String kept;
}

/// The core's raw answers to one refresh, keyed by the name the host keeps
/// each under, and nothing parsed.
class Reading {
  const Reading({
    required this.answers,
    required this.opsBefore,
    required this.opsAfter,
    required this.watching,
  });

  /// Each answer's JSON, keyed as the host reads it.
  final Map<String, String> answers;

  /// How many ops the log held when the first answer was read, and when the
  /// last one was.
  final int opsBefore;
  final int opsAfter;

  /// The core's answer to whether screen time may be read (`may_watch`).
  final bool watching;

  /// Whether no write landed while this was read. A refresh with a write in
  /// its middle has answers from before and after it, which no screen may
  /// show together.
  bool get whole => opsBefore == opsAfter;
}

/// Every answer a refresh needs, read from [brain] in one go.
///
/// The same function on either isolate, so the two paths cannot read
/// different things. Throws what [Brain] throws.
Reading readAll(Brain brain, ReadAsk ask) {
  final DateTime now = ask.now;
  final String phone = ask.phone;
  final int before = brain.opCount;
  // Read once and used twice: the host keeps it, and the check-in is sized
  // by it. Two calls would be two reads of the same log for the same answer,
  // and a refresh whose two halves could disagree.
  final String routine = brain.routine();
  final Map<String, String> answers = <String, String>{
    'routine': routine,
    'today': brain.today(now),
    'exams': brain.exams(),
    'yours': brain.yours(now),
    'mapNodes': brain.mapNodes(now),
    'roadmap': brain.roadmap(now),
    'ladder': brain.ladder(now),
    'titles': brain.titles(),
    'kept': brain.kept(now),
    // Sized to the routine, which is the reader's own answer to how long they
    // have. `routine()` always answers - the default when none is set.
    'checkIn': brain.checkIn(now, RoutineView.parse(routine).minutes),
    'outlook': brain.outlook(now),
    'library': brain.library(),
    'toDo': brain.toDo(now),
    'diagnose': brain.diagnose(now),
    'notes': brain.notes(),
    'noteShelf': brain.noteShelf(limit: 4, lines: 3),
    'wantedNotes': brain.wantedNotes(),
    'usage': brain.usage(),
    'catching': brain.catching(),
    'connectors': brain.connectors(),
    'composition': brain.composition(),
    'fitProgress': brain.fitProgress(),
    'weightFitProgress': brain.weightFitProgress(),
    'sourceCounts': brain.sourceCounts(),
    'scene': brain.scene(now),
    'party': brain.party(),
    'dayWith': brain.dayWith(now, phone),
    'wardWith': brain.wardWith(now, phone),
    'lifeWith': brain.lifeWith(now, phone),
    'movedWith': brain.movedWith(now, phone, ask.kept),
    'calendarWith': brain.calendarWith(now, phone),
    'resurface': brain.resurface(now),
    'week': brain.week(now),
    'weekAhead': brain.weekAhead(now, phone),
    'things': brain.things(now),
    'ask': brain.ask('', now),
    'signals': brain.signals(),
    'tasks': brain.tasks(),
    'practice': brain.practice(now),
    'goals': brain.goals(now),
    'spending': brain.spending(now),
    'letter': brain.letter(now),
    'health': brain.health(now),
    'letterSoFar': brain.letter(now, thisMonth: true),
    'startWith': brain.startWith(now, phone),
    'readyWith': brain.readyWith(now, phone),
    'firstSteps': brain.firstSteps(now),
    'scrollWatch': brain.scrollWatch(now, phone),
    'keywords': brain.keywords(),
  };
  final bool watching = brain.mayWatch;
  return Reading(
    answers: answers,
    opsBefore: before,
    opsAfter: brain.opCount,
    watching: watching,
  );
}

/// The long-lived isolate that reads refreshes.
///
/// One refresh at a time: the host never asks again before an answer comes
/// back, and that is what lets it know no read is using a handle it is about
/// to free.
class CoreWorker {
  CoreWorker._(this._isolate, this._asks, this._replies);

  final Isolate _isolate;
  final SendPort _asks;
  final ReceivePort _replies;

  /// Each ask in flight, answered with the isolate's raw reply - or null.
  final Map<int, Completer<List<Object?>?>> _waiting =
      <int, Completer<List<Object?>?>>{};
  int _next = 0;
  bool _stopped = false;

  /// Starts the isolate and waits until it can be asked.
  static Future<CoreWorker> start() async {
    final ReceivePort replies = ReceivePort('core replies');
    final Completer<SendPort> ready = Completer<SendPort>();
    CoreWorker? worker;
    replies.listen((Object? message) {
      if (message is SendPort) {
        ready.complete(message);
      } else if (message == null) {
        // The isolate ended (`onExit`): whatever was waiting will not come.
        worker?._ended();
        if (!ready.isCompleted) {
          ready.completeError(StateError('the core isolate ended'));
        }
      } else {
        worker?._answered(message as List<Object?>);
      }
    });
    final Isolate isolate;
    try {
      isolate = await Isolate.spawn<SendPort>(
        _serve,
        replies.sendPort,
        debugName: 'core',
        // An isolate that dies - an error nothing caught - says so with a
        // null, so the host stops waiting on it and reads for itself.
        onExit: replies.sendPort,
      );
    } on Object {
      replies.close();
      rethrow;
    }
    final SendPort asks = await ready.future;
    return worker = CoreWorker._(isolate, asks, replies);
  }

  /// Whether anything asked of the isolate has not come back yet. The host
  /// frees no handle while it has (ADR-0199 §6).
  bool get busy => _waiting.isNotEmpty;

  /// Sends [ask] - `[kind, address, ...]` - and waits for the raw reply.
  Future<List<Object?>?> _ask(List<Object?> ask) {
    if (_stopped) return Future<List<Object?>?>.value();
    final int id = _next++;
    final Completer<List<Object?>?> done = Completer<List<Object?>?>();
    _waiting[id] = done;
    _asks.send(<Object?>[id, ...ask]);
    return done.future;
  }

  /// Reads one refresh on the core's isolate. Null when it could not be read
  /// there - a handle that panicked, a failed call - so the host reads it
  /// itself and meets the same failure the way it always has.
  Future<Reading?> read(ReadAsk ask) async {
    final List<Object?>? m = await _ask(<Object?>[
      'read',
      ask.address,
      ask.now.microsecondsSinceEpoch,
      ask.phone,
      ask.kept,
    ]);
    final Object? answers = m?[1];
    return answers is Map
        ? Reading(
            answers: answers.cast<String, String>(),
            opsBefore: m![2]! as int,
            opsAfter: m[3]! as int,
            watching: m[4]! as bool,
          )
        : null;
  }

  /// Fits the reader's forgetting curve - or, with [all], every weight - on
  /// the core's isolate: a replay of the whole log, at least once, which
  /// must never hold the screen (ADR-0199). The core's answer, `null` when
  /// nothing was rebuilt; a Dart null when it could not be run there.
  Future<String?> fit(int address, {required bool all}) async {
    final List<Object?>? m = await _ask(<Object?>[
      all ? 'fitAll' : 'fit',
      address,
    ]);
    return m?[1] as String?;
  }

  void _answered(List<Object?> m) {
    _waiting.remove(m[0]! as int)?.complete(m);
  }

  /// Whether it has stopped or ended. A stopped worker answers every ask
  /// with null at once.
  bool get stopped => _stopped;

  void _ended() {
    _stopped = true;
    _replies.close();
    for (final Completer<List<Object?>?> done in _waiting.values) {
      done.complete();
    }
    _waiting.clear();
  }

  /// Ends the isolate. Only once nothing is in flight ([busy]) - the host's
  /// to see to - or a call could still be inside a handle being freed.
  void stop() {
    if (_stopped) return;
    _isolate.kill(priority: Isolate.immediate);
    _ended();
  }
}

/// The isolate's side: borrow the handle each ask names, do it, answer.
void _serve(SendPort replies) {
  final ReceivePort asks = ReceivePort('core asks');
  replies.send(asks.sendPort);
  Brain? brain;
  asks.listen((Object? message) {
    final List<Object?> m = message! as List<Object?>;
    final int id = m[0]! as int;
    try {
      final String kind = m[1]! as String;
      final int address = m[2]! as int;
      final Brain held = brain?.address == address
          ? brain!
          : brain = Brain.borrow(address);
      switch (kind) {
        case 'read':
          final Reading r = readAll(
            held,
            ReadAsk(
              address: address,
              now: DateTime.fromMicrosecondsSinceEpoch(m[3]! as int),
              phone: m[4]! as String,
              kept: m[5]! as String,
            ),
          );
          replies.send(<Object?>[
            id,
            r.answers,
            r.opsBefore,
            r.opsAfter,
            r.watching,
          ]);
        case 'fit':
          replies.send(<Object?>[id, held.refit()]);
        case 'fitAll':
          replies.send(<Object?>[id, held.refitAll()]);
        default:
          replies.send(<Object?>[id, null]);
      }
    } on Object {
      replies.send(<Object?>[id, null]);
    }
  });
}

/// Whether this process may read on a second isolate: never under
/// `flutter test`, whose fake clock would wait on it for ever.
bool offThreadAllowed(Map<String, String> environment) =>
    !environment.containsKey('FLUTTER_TEST');

/// Kept for the signals answer, which the host reads as a map.
Map<String, bool> parseSignals(String json) => <String, bool>{
  for (final MapEntry<String, Object?> e
      in (jsonDecode(json) as Map<String, Object?>).entries)
    e.key: e.value == true,
};
