/// What the app was opened *to do*, when something outside it said (ADR-0076).
///
/// The capture key put one door at thumb height inside the app (ADR-0074). This
/// is the same door from outside it: a long press on the launcher icon, and a
/// tile in Quick Settings that reaches over the lock screen.
///
/// ## Why this is a separate channel from `shot`
///
/// A share and an opening look alike — both are an intent the app was started
/// with — and they are different things with different lifetimes. A share
/// carries a payload that has to be read, recognised and kept; an opening
/// carries nothing but an intention, and the right response is to put a sheet
/// on screen. Folding the second into `constellation/shot` would have made that
/// file's one sentence about itself false.
///
/// ## Asking clears it
///
/// Exactly as a pending share does. An opening is a thing that happened once,
/// and a rebuild that re-read it would reopen the recorder every time the
/// theme changed.
library;

import 'package:flutter/services.dart';

/// Talks to `MainActivity`.
const MethodChannel _channel = MethodChannel('constellation/opening');

/// What the app was asked to do on the way in.
enum Opening {
  /// Say a sentence, and read it back.
  say,

  /// Record a room.
  room,

  /// A blank page.
  write,

  /// The three ways in, offered — what the Quick Settings tile does.
  ///
  /// **A tile does not start the microphone.** A control that began recording
  /// from the lock screen, with no chance to see what it was about to do, is
  /// the kind of surprise this product refuses to be capable of.
  capture,

  /// The Atlas — what the *Sky* widget opens (ADR-0078). A picture of the map
  /// on the home screen, tapped, should land on the map.
  map,

  /// Somebody's party code - the link in a QR another phone showed, opened by
  /// this phone's camera (ADR-0096). The wire word is `join:` and the code.
  join,

  /// The evening look-back - what Ward's evening notification opens
  /// (ADR-0138).
  lookBack,

  /// The week, looked back on - what the week's notification opens
  /// (ADR-0131).
  week;

  /// From the wire word, or null for anything unrecognised. A newer launcher
  /// shortcut arriving at an older build lands here rather than crashing.
  static Opening? named(String? wire) => switch (wire) {
    'say' => Opening.say,
    'room' => Opening.room,
    'write' => Opening.write,
    'capture' => Opening.capture,
    'map' => Opening.map,
    'look_back' => Opening.lookBack,
    'week' => Opening.week,
    final String w when w.startsWith('join:') && w.length > 5 => Opening.join,
    _ => null,
  };

  /// The code a `join:` opening carries, as it arrived - the core reads it.
  static String? codeOf(String? wire) =>
      wire != null && wire.startsWith('join:') ? wire.substring(5) : null;
}

/// What the app was opened to do, and the code when it was a party code.
typedef Opened = ({Opening what, String? code});

/// What the app was opened to do, if anything. **Asking clears it.**
Future<Opened?> pendingOpening() async {
  try {
    final String? wire = await _channel.invokeMethod<String>('pending');
    final Opening? what = Opening.named(wire);
    return what == null ? null : (what: what, code: Opening.codeOf(wire));
  } on MissingPluginException {
    // No host channel — a test, the camera, or a platform without any of this.
    // An app nobody can shortcut into still runs.
    return null;
  } on PlatformException {
    return null;
  }
}

/// Called when a shortcut or the tile is used while the app is already open.
void onOpening(void Function(Opened what) handler) {
  _channel.setMethodCallHandler((MethodCall call) async {
    if (call.method != 'opened') return null;
    final String? wire = call.arguments as String?;
    final Opening? what = Opening.named(wire);
    if (what != null) handler((what: what, code: Opening.codeOf(wire)));
    return null;
  });
}

/// Whether this phone can be asked to add the Quick Settings tile.
///
/// False on anything that is not Android. **It cannot tell you whether the tile
/// is already there** — Android exposes no way to ask — so the row that offers
/// it is drawn either way, and offering a tile that exists is harmless: the
/// system answers "already added" without troubling anybody with a dialog.
Future<bool> canOfferTile() async {
  try {
    return await _channel.invokeMethod<bool>('tileOfferable') ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// Whether the reader made Nogging the phone's assistant (ADR-0114), or null
/// where the platform cannot say - iOS, a test, an older build.
Future<bool?> assistantHeld() async {
  try {
    return await _channel.invokeMethod<bool>('assistantHeld');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// Opens Android's own *Digital assistant app* setting. The role is the
/// reader's to give there; the app cannot take it or ask for it in a dialog.
Future<bool> chooseAssistant() async {
  try {
    return await _channel.invokeMethod<bool>('chooseAssistant') ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// The two Quick Settings tiles.
enum TileKind {
  /// The three ways in, offered (ADR-0076).
  capture,

  /// What is on screen, kept from over any app (ADR-0112).
  keep,
}

/// Asks the system to offer [tile]. The dialog is the platform's, and the
/// answer is the reader's — this returns what they said.
Future<bool> offerTile([TileKind tile = TileKind.capture]) async {
  try {
    return await _channel.invokeMethod<bool>('offerTile', tile.name) ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
