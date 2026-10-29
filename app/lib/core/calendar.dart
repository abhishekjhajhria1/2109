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
Future<bool> addToCalendar(FoundDate date) async {
  try {
    return await _channel.invokeMethod<bool>('insert', <String, Object?>{
          'title': date.title,
          'begins': date.begins.millisecondsSinceEpoch,
          'ends': date.ends.millisecondsSinceEpoch,
          'allDay': date.allDay,
          'place': date.place,
          'about': date.about,
        }) ??
        false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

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
