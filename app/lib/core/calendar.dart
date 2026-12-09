/// A found date handed to the reader's own calendar, and its place to their
/// own map (ADR-0111); a kept page to their own browser (ADR-0115).
///
/// **Nothing is read and nothing is written here.** The core found the date
/// in a note and worked out everything the entry says; this hands it to the
/// calendar app's *new event* screen, where the reader saves it or does not.
/// No permission is asked, because none is needed: Android's insert intent
/// lets the calendar app write the event at the reader's tap.
///
/// Android only. iOS's twin is EventKitUI's editor, and it is not built, so
/// there the offer is simply absent rather than a button that does nothing.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'answers.dart';

/// Talks to `Appointments.kt`.
const MethodChannel _channel = MethodChannel('constellation/calendar');

/// Whether this build can hand a date to a calendar at all.
bool get canAddToCalendar => defaultTargetPlatform == TargetPlatform.android;

/// Opens the calendar app's new event, filled in with [date]. True when an
/// app took it; false when none would, or there is no channel.
Future<bool> addToCalendar(FoundDate date) => _insert(<String, Object?>{
  'title': date.title,
  'begins': date.begins.millisecondsSinceEpoch,
  'ends': date.ends.millisecondsSinceEpoch,
  'allDay': date.allDay,
  'place': date.place,
  'about': date.about,
});

/// Opens the calendar app's new event for a job (ADR-0157): [title] from
/// [begins], [minutes] long. True when an app took it.
Future<bool> addEvent(String title, DateTime begins, int minutes) =>
    _insert(<String, Object?>{
      'title': title,
      'begins': begins.millisecondsSinceEpoch,
      'ends': begins.add(Duration(minutes: minutes)).millisecondsSinceEpoch,
      'allDay': false,
    });

Future<bool> _insert(Map<String, Object?> event) => _ask('insert', event);

/// One call on the channel, false on any failure: a hand-off that did not
/// happen is a button that says so, never a crash.
Future<bool> _ask(String method, Map<String, Object?> args) async {
  try {
    return await _channel.invokeMethod<bool>(method, args) ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// Opens the reader's email app on a new message with [subject] and [body]
/// filled in (ADR-0157). Nothing is sent until they press send there.
Future<bool> openDraft(String subject, String body, {String? address}) => _ask(
  'draft',
  <String, Object?>{'subject': subject, 'body': body, 'address': ?address},
);

/// Hands [text] to the share sheet (ADR-0157): a message's draft, a reply.
/// The reader picks the app and sends it there.
Future<bool> shareText(String text) =>
    _ask('send', <String, Object?>{'text': text});

/// Opens the map app on [place], by name. No location is read.
Future<bool> openPlace(String place) async {
  try {
    return await _channel.invokeMethod<bool>('map', <String, Object?>{
          'place': place,
        }) ??
        false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// Whether this build can hand a page to a browser. Android only, as the
/// calendar is: iOS's twin is not built.
bool get canOpenPage => defaultTargetPlatform == TargetPlatform.android;

/// Opens a kept page at [url] in the reader's own browser (ADR-0115). True
/// when a browser took it.
Future<bool> openPage(String url) async {
  try {
    return await _channel.invokeMethod<bool>('page', <String, Object?>{
          'url': url,
        }) ??
        false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// Sets an alarm on the phone's own clock app at [hour]:[minute] (ADR-0186),
/// with [label] when there is one. The clock app does the setting; Saekhi
/// keeps nothing. True when a clock took it.
Future<bool> setAlarm(int hour, int minute, String label) => _ask(
  'alarm',
  <String, Object?>{'hour': hour, 'minute': minute, 'label': label},
);

/// Starts a timer of [seconds] on the phone's own clock app (ADR-0186).
Future<bool> startTimer(int seconds, String label) =>
    _ask('timer', <String, Object?>{'seconds': seconds, 'label': label});

/// Opens the dialler on [dial], ready to call; nothing is dialled until the
/// reader presses call there, and no permission is needed (ADR-0151).
Future<bool> openDial(String dial) async {
  try {
    return await _channel.invokeMethod<bool>('dial', <String, Object?>{
          'number': dial,
        }) ??
        false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// Opens the reader's email app on a new message to [address] (ADR-0151).
Future<bool> openWrite(String address) async {
  try {
    return await _channel.invokeMethod<bool>('write', <String, Object?>{
          'address': address,
        }) ??
        false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

// ---- The calendar's busy times (ADR-0146) ----

/// Whether the phone lets the calendar be read. Asked only to draw the
/// switch truthfully; reading needs the reader's op too.
Future<bool> calendarReadable() async {
  try {
    return await _channel.invokeMethod<bool>('mayRead') ?? false;
  } on Object {
    return false;
  }
}

/// Asks Android for the calendar permission, after the reader turned the
/// switch on. True when granted.
Future<bool> askToReadCalendar() async {
  try {
    return await _channel.invokeMethod<bool>('askRead') ?? false;
  } on Object {
    return false;
  }
}

/// When the reader is busy from a day ago to a week ahead: `[{from_ms,
/// to_ms, title?}]`, as the core takes them. A title is asked for only when
/// [titles] is true - the core's `meeting_titles`, which needs the calendar
/// and meeting names both (ADR-0192) - and is handed over as read: the core
/// cleans it, and decides again whether to keep it. Empty without the
/// permission, or on a phone with no calendar. Read, handed to the core,
/// never kept.
Future<List<Map<String, Object?>>> calendarBusy(
  DateTime now, {
  bool titles = false,
}) async {
  try {
    final List<Object?> raw =
        await _channel.invokeMethod<List<Object?>>('busy', <String, Object?>{
          'from': now.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
          'to': now.add(const Duration(days: 8)).millisecondsSinceEpoch,
          'titles': titles,
        }) ??
        const <Object?>[];
    return busyFromChannel(raw, titles: titles);
  } on Object {
    return const <Map<String, Object?>>[];
  }
}

/// What `Appointments.kt` answered, as the core takes it: start and end, and
/// the title only when one was asked for. A title the phone sent unasked is
/// dropped here, so names reach the core only on the reader's yes.
@visibleForTesting
List<Map<String, Object?>> busyFromChannel(
  List<Object?> raw, {
  required bool titles,
}) => <Map<String, Object?>>[
  for (final Object? item in raw)
    if (item is Map)
      <String, Object?>{
        'from_ms': item['from_ms'],
        'to_ms': item['to_ms'],
        if (titles && item['title'] is String) 'title': item['title'],
      },
];
