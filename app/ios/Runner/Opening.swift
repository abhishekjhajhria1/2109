import Flutter
import UIKit

/// What the app was opened *to do*, when something outside it said
/// (`constellation/opening`), on iOS.
///
/// The twin of the opening half of `MainActivity.kt` and of `shortcuts.xml`.
/// The capture key put one door at thumb height inside the app (ADR-0074);
/// this is the same door from outside it.
///
/// ## The three doors, and which of them iOS has
///
/// | Android | iOS | Here |
/// |---|---|---|
/// | Long press on the launcher icon | Home Screen quick actions | Yes, below |
/// | A Quick Settings tile over the lock screen | A Control Center control | In the widget extension, not here |
/// | `requestAddTileService` — *ask* to add the tile | **Nothing** | `tileOfferable` answers false |
///
/// The third row is the one worth writing down. iOS 18 can carry a Control
/// Center control and a Lock Screen control, and both are declared by a widget
/// extension rather than created at runtime — **there is no API by which an app
/// can ask to have one added.** The reader adds it from Control Center's own
/// edit screen or not at all.
///
/// So `tileOfferable` answers false here, and `you.dart` draws nothing rather
/// than a button that cannot work. The test that pins this — *a phone that
/// cannot hold a tile is offered none* — was written against Android's own
/// negative answer and covers this one unchanged.
///
/// ## Asking clears it
///
/// Exactly as a pending share does. An opening is a thing that happened once,
/// and a rebuild that re-read it would reopen the recorder every time the theme
/// changed.
final class Opening {

  /// The wire words, which are `Opening` in `opening.dart` and the action
  /// suffixes in `shortcuts.xml`. One vocabulary across three platforms.
  static let say = "say"
  static let room = "room"
  static let write = "write"
  static let capture = "capture"
  /// The Sky widget, tapped: the Atlas (ADR-0078).
  static let map = "map"

  /// Every word this build understands, in one place so the three checks
  /// below cannot disagree about it.
  static let known = [say, room, write, capture, map]

  /// The quick action types, as they appear in `Info.plist`. Prefixed because
  /// iOS puts every app's types in one namespace.
  private static let prefix = "com.constellation.constellation."

  private var pending: String?
  private weak var channel: FlutterMethodChannel?

  func attach(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  /// A quick action was used. Held if nothing has asked yet, handed over at
  /// once if the app is already open and listening.
  ///
  /// Returns whether it was one of ours, which is what
  /// `application(_:performActionFor:)` has to answer.
  @discardableResult
  func arrived(type: String) -> Bool {
    guard type.hasPrefix(Opening.prefix) else { return false }
    let what = String(type.dropFirst(Opening.prefix.count))
    guard Opening.known.contains(what) else {
      // A newer shortcut reaching an older build. Ignored rather than guessed
      // at: opening the wrong kind of capture is worse than opening none.
      return false
    }

    if let channel {
      channel.invokeMethod("opened", arguments: what)
      return true
    }
    pending = what
    return true
  }

  /// An intention left by the widget or a Control Center control.
  ///
  /// A `ControlWidgetButton` runs an `AppIntent` in the *widget's* process and
  /// then opens the app; there is no shortcut item and no url, so nothing
  /// reaches `SceneDelegate` at all. What it leaves behind is a word in the
  /// shared `UserDefaults` suite, and this is where it is read back.
  ///
  /// **Read and cleared in one step**, like everything else here: an intention
  /// happened once, and one left lying around would reopen the recorder every
  /// time the app came back to the foreground.
  private func fromTheWidget() -> String? {
    guard let store = UserDefaults(suiteName: "group.com.constellation.constellation"),
          let what = store.string(forKey: "glance.opening")
    else { return nil }
    store.removeObject(forKey: "glance.opening")
    return Opening.known.contains(what) ? what : nil
  }

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "pending":
      // A quick action first: it is the more specific of the two, and if both
      // somehow happened the last press is the one in `pending`.
      let held = pending ?? fromTheWidget()
      pending = nil
      result(held)

    // See the header: iOS has no way to ask for a control to be added, so the
    // row that would offer it is never drawn.
    case "tileOfferable":
      result(false)

    case "offerTile":
      result(false)

    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
