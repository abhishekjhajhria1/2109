/// Noticing what the reader made somewhere else on the phone (ADR-0080) —
/// **which since ADR-0083 is the clipboard alone.**
///
/// ## Screenshots are shared, not noticed
///
/// Until 23 Sep 2026 the Android host watched `MediaStore` for new screenshots
/// behind `READ_MEDIA_IMAGES`. Google Play grants that permission only to apps
/// whose core function is photos, so a screenshot now arrives the way a message
/// does: the reader shares it, through *Keep in Nogging* in the share sheet's first
/// row, and it reaches `shot.dart` exactly as it always did. Both hosts now
/// answer `screenshot: false` to [Catching.look], and every screen below was
/// already written to draw only what the host can do — so the switch is simply
/// not there. [Catch.screenshot] stays because the core still names the source
/// (`CatchingAllowed` keeps the variant; old logs hold it) and this file parses
/// what the core says.
///
/// ## What this file is allowed to do, and what it is not
///
/// It **notices** and it **offers**. It does not read, hash, recognise or
/// record anything. No op is minted here, `brain_read_shot` is not called here,
/// and a screenshot the reader ignores leaves no trace anywhere — the offer
/// expires and the app has forgotten it.
///
/// That is the whole reason this is compatible with rule 4 of `AGENTS.md`
/// (*no ambient capture — nothing is recorded without an explicit user
/// action*). The explicit action is the tap on Keep. **If something here ever
/// starts reading a caught image before that tap — to show a smarter preview,
/// to pre-match concepts, to decide whether it is worth offering — that breaks
/// rule 4 and needs its own ADR saying so out loud.**
///
/// ## The two phones are not the same, and this says so
///
/// | | Android | iOS |
/// |---|---|---|
/// | A screenshot taken anywhere | **shared, not noticed** (ADR-0083) | **no API**; shared too |
/// | The clipboard | when we are in front | when we are in front |
///
/// iOS has no way for an app to learn that a screenshot was taken outside
/// itself. Not restricted — absent. So [Catching.can] asks the host what it is
/// capable of and the screen draws only that, rather than offering a switch
/// that would do nothing on an iPhone.
///
/// The clipboard is *foreground only* on both, and not by choice either:
/// Android 10 restricted it to the front app and the default keyboard, and iOS
/// 16 made an unprompted read raise a system dialog. So the grant is real and
/// the reach is the moment the reader opens us — which is still whatever they
/// copied anywhere on the phone.
///
/// ## A caught screenshot rejoins the path it always took
///
/// The host's offer hands a `content://` uri to the same `constellation/shot`
/// channel the share sheet uses, by launching the app the way a share does. No
/// second pipeline, no second review screen, and nothing in `shot.dart` or
/// `sheets/shot.dart` had to learn that this feature exists.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The two sources, as the core names them.
///
/// The strings are the core's vocabulary — what `brain_catching_allowed_op`
/// parses and what `brain_catching` answers with — so what a screen sends back
/// cannot drift from what it was told.
abstract final class Catch {
  static const String screenshot = 'screenshot';
  static const String clipboard = 'clipboard';

  /// The one folder the reader linked (ADR-0126). Not in [both]: it has its
  /// own row, with Android's folder picker behind it, not a switch.
  static const String folder = 'folder';

  /// Both, in the order the settings screen draws them.
  static const List<String> both = <String>[screenshot, clipboard];
}

/// What the phone under this app can actually do.
@immutable
class CatchAbility {
  const CatchAbility({required this.screenshot, required this.clipboard});

  /// Nothing, which is what a host with no channel answers — the camera, a
  /// widget test, a desktop build. **An app that cannot catch still runs**,
  /// and the screen simply has nothing to offer rather than an error.
  static const CatchAbility none = CatchAbility(
    screenshot: false,
    clipboard: false,
  );

  /// Whether a screenshot taken anywhere can be noticed. False on iOS forever,
  /// until Apple ships an API, which is the one thing that would close the gap.
  final bool screenshot;

  /// Whether the clipboard can be read when this app comes to the front.
  final bool clipboard;

  bool of(String source) => source == Catch.screenshot ? screenshot : clipboard;
}

/// The host side of catching.
///
/// Held by the app for its lifetime, like [Rest], because the watcher outlives
/// any one screen: it is started from You and keeps running while the reader is
/// somewhere else entirely — which is, after all, the point.
class Catching extends ChangeNotifier {
  Catching({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('constellation/catching');

  final MethodChannel _channel;

  /// What this phone can do. [CatchAbility.none] until [look] has answered, so
  /// a screen drawn in the first frame offers nothing rather than offering
  /// something it may have to take away.
  CatchAbility can = CatchAbility.none;

  /// Whether the system permission behind each source is held **right now**.
  ///
  /// Separate from the grant in the log, and deliberately: the reader can
  /// revoke a permission in Android's settings at any time, and an app that
  /// showed its own switch still on would be lying. Re-read on every [look].
  final Map<String, bool> permitted = <String, bool>{
    Catch.screenshot: false,
    Catch.clipboard: false,
  };

  /// The last thing offered from the clipboard, so the same paragraph is not
  /// offered twice.
  ///
  /// **In memory only, and never written anywhere.** Persisting it would be
  /// recording something about a clipboard the reader never accepted, which is
  /// the one thing ADR-0080 promises does not happen. The cost is that a
  /// restart may offer the same text once more, which is a far better failure
  /// than a file of everything they ever copied.
  String? _lastOffered;

  /// Asks the host what it can do and what the system currently allows.
  Future<void> look() async {
    try {
      final Map<Object?, Object?>? said = await _channel
          .invokeMapMethod<Object?, Object?>('able');
      can = CatchAbility(
        screenshot: said?[Catch.screenshot] == true,
        clipboard: said?[Catch.clipboard] == true,
      );
      for (final String source in Catch.both) {
        permitted[source] = can.of(source) && await _permitted(source);
      }
    } on Object {
      // No channel, or a host that does not answer. Nothing catchable, which
      // is a state to draw rather than a failure to report.
      can = CatchAbility.none;
      for (final String source in Catch.both) {
        permitted[source] = false;
      }
    }
    notifyListeners();
  }

  Future<bool> _permitted(String source) async {
    try {
      return await _channel.invokeMethod<bool>('permitted', source) ?? false;
    } on Object {
      return false;
    }
  }

  /// Asks the phone for the permission this source needs.
  ///
  /// **Second, never first.** The grant goes in the log from a screen that says
  /// in words what will happen, and only then is the system asked — so a reader
  /// who allows it here and refuses the phone gets a row saying the phone is
  /// not allowing it, rather than a feature that is silently dead, which is
  /// what every one of these looks like when it is wired the other way round.
  Future<bool> ask(String source) async {
    if (!can.of(source)) return false;
    bool yes = false;
    try {
      yes = await _channel.invokeMethod<bool>('ask', source) ?? false;
    } on Object {
      yes = false;
    }
    permitted[source] = yes;
    notifyListeners();
    return yes;
  }

  /// Starts or stops the watcher for one source.
  ///
  /// Stopping takes effect immediately — it is one tap and the watching ends,
  /// including the notice that says it is happening. **The system permission is
  /// deliberately not revoked with it**: this app cannot revoke a permission,
  /// and pretending otherwise would be a lie. The screen says where to do it.
  Future<void> watch(String source, {required bool on}) async {
    if (!can.of(source)) return;
    try {
      await _channel.invokeMethod<void>('watch', <String, Object?>{
        'source': source,
        'on': on,
      });
    } on Object {
      // A host that will not start it. The next `look` will report the truth.
    }
  }

  /// Whatever was last copied, if it is text and has not been offered before.
  ///
  /// Null is the ordinary answer: the clipboard is empty, holds an image, holds
  /// the same thing as last time, or the reader has not allowed this. **Reading
  /// it is not keeping it** — the string is handed to a sheet that offers it,
  /// and is dropped unless the reader says yes.
  Future<String?> copied() async {
    if (!can.clipboard) return null;
    String? text;
    try {
      text = await _channel.invokeMethod<String>('copied');
    } on Object {
      return null;
    }

    final String? seen = text?.trim();
    if (seen == null || seen.isEmpty) return null;
    if (seen == _lastOffered) return null;

    // Marked as offered *before* the reader answers, on purpose. Declining is
    // an answer, and re-asking about the same paragraph on every app open is
    // the behaviour that makes people turn a feature off.
    _lastOffered = seen;
    return seen;
  }

  /// Forgets what was last offered, so the next [copied] will offer it again.
  ///
  /// For the one case where re-offering is right: the reader turned the source
  /// off and on again, which is them asking to be shown things afresh.
  void forgetLastOffered() {
    _lastOffered = null;
  }
}
