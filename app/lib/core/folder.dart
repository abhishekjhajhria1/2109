/// The one folder the reader linked - their Screenshots folder (ADR-0126).
///
/// Android's folder picker is the asking, and its *Allow* the system's half
/// of the consent; `CatchingAllowed { folder }` is the reader's half, and the
/// core's `may_catch` is asked before anything is listed. Listing returns
/// which pictures are new, by uri - **nothing in one is read until the reader
/// keeps it**, on the path a shared image takes.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('constellation/folder');

/// Whether a folder is linked, what it is called, and whether Android took
/// the grant back since.
@immutable
class FolderState {
  const FolderState({required this.linked, this.name, this.gone = false});

  /// No folder, which is what a host without the channel answers.
  static const FolderState none = FolderState(linked: false);

  static FolderState from(Object? raw) {
    if (raw is! Map) return none;
    final Object? name = raw['name'];
    return FolderState(
      linked: raw['linked'] == true,
      name: name is String && name.isNotEmpty ? name : null,
      gone: raw['gone'] == true,
    );
  }

  final bool linked;
  final String? name;

  /// Linked once, and Android no longer lets the app see it.
  final bool gone;
}

/// The phone's side of the folder. A seam, so a test can stand in for it.
class FolderHost {
  const FolderHost();

  Future<Object?> _call(String method) async {
    try {
      return await _channel.invokeMethod<Object?>(method);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<FolderState> state() async => FolderState.from(await _call('state'));

  /// Opens Android's folder picker. Null when the reader chose nothing.
  Future<FolderState?> link() async {
    final Object? raw = await _call('link');
    return raw == null ? null : FolderState.from(raw);
  }

  /// New pictures since the reader last looked, newest first, by uri.
  Future<List<String>> fresh() async {
    final Object? raw = await _call('fresh');
    if (raw is! List) return const <String>[];
    return <String>[
      for (final Object? uri in raw)
        if (uri is String && uri.isNotEmpty) uri,
    ];
  }

  /// The reader looked, or said not now.
  Future<void> seen() => _call('seen');

  /// Hands the grant back to Android.
  Future<void> stop() => _call('stop');
}
