import Flutter
import Foundation

/// The one place the native side of this app is assembled.
///
/// The twin of `configureFlutterEngine` in `MainActivity.kt`, and split out of
/// the delegates for a reason that is specific to iOS: **a scene-based app
/// receives its openings in two different places.** A url or a quick action
/// that *launched* the app arrives at `SceneDelegate` in its connect options;
/// one that arrives while the app is running goes to `SceneDelegate` too — but
/// the channels themselves are built when the engine starts, which is
/// `AppDelegate`. Two owners, one set of handlers, so they live here.
///
/// ## What each channel is
///
/// | Channel | File | Android twin |
/// |---|---|---|
/// | `constellation/shot` | `Shot.swift` | `MainActivity.kt` |
/// | `constellation/voice` | `Voice.swift` | `Speech.kt` |
/// | `constellation/ears` | `Ears.swift` | `Ears.kt` |
/// | `constellation/secrets` | `Secrets.swift` | `Secrets.kt` |
/// | `constellation/rest` | `Rest.swift` | `Rest.kt` |
/// | `constellation/opening` | `Opening.swift` | `MainActivity.kt`, `Capturing.kt` |
/// | `constellation/glance` | `Glance.swift` | `Glance.kt` |
/// | `constellation/catching` | `Catching.swift` | `Catching.kt`, `Noticing.kt` |
///
/// `catching` is the one whose two sides do **different things**: iOS has no
/// API by which an app can learn a screenshot was taken outside itself, so it
/// answers false to that half and the settings screen draws no switch for it.
///
/// Every one of them decides nothing. They turn a platform capability into
/// bytes and hand them to Dart, which hands them to the Rust core, which is
/// where every judgement in this product is made (ADR-0002).
///
/// ## Held for the life of the process
///
/// `Voice` and `Ears` own an audio engine and a recorder; a handler released
/// while a recognition task is live is a crash in a callback with no stack
/// worth reading. `Shot` and `Opening` hold a pending item that has to survive
/// from launch until Dart asks for it, which can be a second or two later.
final class Channels {

  static let shared = Channels()

  /// Public because the delegates hand openings to them from outside.
  let shot = Shot()
  let opening = Opening()

  private var voice: Voice?
  private var ears: Ears?
  private let secrets = Secrets()
  private var rest: Rest?
  private let glance = GlanceBridge()
  private let catching = Catching()

  /// Kept so nothing is collected while a call is in flight.
  private var channels: [FlutterMethodChannel] = []

  private init() {}

  func register(with messenger: FlutterBinaryMessenger) {
    // Idempotent: the implicit engine can be configured more than once across
    // a scene reconnect, and registering twice would leave two handlers
    // fighting over one microphone.
    guard channels.isEmpty else { return }

    let shotChannel = channel("constellation/shot", messenger) { [weak self] call, result in
      self?.shot.handle(call, result)
    }
    shot.attach(channel: shotChannel)

    let openingChannel = channel("constellation/opening", messenger) { [weak self] call, result in
      self?.opening.handle(call, result)
    }
    opening.attach(channel: openingChannel)

    let voiceChannel = channel("constellation/voice", messenger) { [weak self] call, result in
      self?.voice?.handle(call, result)
    }
    voice = Voice(channel: voiceChannel)

    let earsChannel = channel("constellation/ears", messenger) { [weak self] call, result in
      self?.ears?.handle(call, result)
    }
    ears = Ears(channel: earsChannel)

    _ = channel("constellation/secrets", messenger) { [weak self] call, result in
      self?.secrets.handle(call, result)
    }

    let restChannel = channel("constellation/rest", messenger) { [weak self] call, result in
      self?.rest?.handle(call, result)
    }
    rest = Rest(channel: restChannel)

    // The home screen. One way only: the app hands over what is true and asks
    // for a redraw. Nothing is ever asked back, because the widget runs in a
    // different process long after this one has died.
    _ = channel("constellation/glance", messenger) { [weak self] call, result in
      self?.glance.handle(call, result)
    }

    // What the reader makes elsewhere on the phone (ADR-0080). Half of it does
    // not exist on this platform and this channel says so rather than failing
    // quietly - see `Catching.swift`.
    _ = channel("constellation/catching", messenger) { [weak self] call, result in
      self?.catching.handle(call, result)
    }
  }

  @discardableResult
  private func channel(
    _ name: String,
    _ messenger: FlutterBinaryMessenger,
    _ handler: @escaping FlutterMethodCallHandler
  ) -> FlutterMethodChannel {
    let made = FlutterMethodChannel(name: name, binaryMessenger: messenger)
    made.setMethodCallHandler(handler)
    channels.append(made)
    return made
  }
}
