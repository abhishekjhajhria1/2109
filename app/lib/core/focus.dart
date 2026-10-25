/// Study mode, from Dart's side (ADR-0128).
///
/// Whether a block may offer it is the core's (`DayBlock.focus`); starting it
/// is the reader's tap; Android's Do Not Disturb access is the phone's half of
/// the consent, granted in Android's own screen. This only asks the phone.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('constellation/focus');

/// Whether Android lets the app quiet the phone, and whether it is quiet now.
@immutable
class FocusState {
  const FocusState({required this.access, required this.running, this.until});

  /// What a host without the channel answers: nothing possible, nothing on.
  static const FocusState none = FocusState(access: false, running: false);

  static FocusState from(Object? raw) {
    if (raw is! Map) return none;
    final Object? until = raw['until_ms'];
    return FocusState(
      access: raw['access'] == true,
      running: raw['running'] == true,
      until: until is num && until > 0
          ? DateTime.fromMillisecondsSinceEpoch(until.toInt())
          : null,
    );
  }

  final bool access;
  final bool running;
  final DateTime? until;
}

/// The phone's side of Study mode. A seam, so a test can stand in for it.
class FocusHost {
  const FocusHost();

  Future<Object?> _call(String method, [Object? argument]) async {
    try {
      return await _channel.invokeMethod<Object?>(method, argument);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<FocusState> state() async => FocusState.from(await _call('state'));

  /// Android's Do Not Disturb access screen.
  Future<void> openAccess() => _call('access');

  /// Quiet until [until]. False when Android's access is missing.
  Future<bool> start(DateTime until) async =>
      await _call('start', until.millisecondsSinceEpoch) == true;

  Future<void> end() => _call('end');

  /// Withdrawn: ended, and the rule taken out of Settings.
  Future<void> remove() => _call('remove');
}
