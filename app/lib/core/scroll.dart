/// Stop the scroll, handed to the phone (ADR-0157).
///
/// **Whether, which apps and how long are the reader's**, written as
/// `ScrollWatchSet` and answered by the core with the quiet hours beside
/// them. This passes that answer to `ScrollWatch.kt`, which sets or clears
/// its quarter-hour check. Off in the log is off on the phone: the answer is
/// handed over on every reread, so a reader who turns it off - here or on
/// another device - is never spoken to again.
library;

import 'package:flutter/services.dart';

import 'answers.dart';

/// The phone's scroll watch, as this app talks to it.
class ScrollWatcher {
  ScrollWatcher({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('constellation/scroll');

  final MethodChannel _channel;

  /// What was last handed over, so an unchanged answer is not sent again.
  String _last = '';

  /// Sets the watch to [watch], or clears it when it is off.
  Future<void> set(ScrollWatch watch) async {
    final int minutes = watch.on ? watch.minutes : 0;
    final String key =
        '$minutes|${watch.apps.join(',')}|${watch.quietFrom}|${watch.quietTo}';
    if (key == _last) return;
    _last = key;
    try {
      await _channel.invokeMethod<void>('set', <String, Object?>{
        'minutes': minutes,
        'apps': watch.apps,
        'quietFrom': watch.quietFrom,
        'quietTo': watch.quietTo,
      });
    } on PlatformException {
      _last = '';
    } on MissingPluginException {
      // A desktop test, or iOS, where nothing watches.
    }
  }
}
