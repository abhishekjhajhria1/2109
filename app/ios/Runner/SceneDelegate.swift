import Flutter
import UIKit

/// Where every opening actually lands.
///
/// In a scene-based app — which this is, because `Info.plist` carries a
/// `UIApplicationSceneManifest` — **a url or a quick action never reaches
/// `AppDelegate`.** `application(_:open:options:)` and
/// `application(_:performActionFor:)` are simply not called, and an
/// implementation put there looks correct, compiles, and never runs. That is
/// the whole reason this file has a body.
///
/// Two moments, and both have to be handled or half the doors are dead:
///
/// 1. **The app was launched by it.** The url or the shortcut is in
///    `connectionOptions`, and there is no separate callback.
/// 2. **The app was already running.** It arrives at the two methods below.
///
/// Neither does anything itself. Both hand what came in to `Channels.shared`,
/// which holds it until Dart asks — see `Shot` and `Opening`.
class SceneDelegate: FlutterSceneDelegate {

  /// `super` first, in all three: `FlutterSceneDelegate` forwards each of these
  /// to the plugin registrants, and a plugin that never hears about a url is
  /// the same silent half-failure this file exists to avoid.
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    for context in connectionOptions.urlContexts {
      Channels.shared.shot.arrived(context.url)
    }
    if let item = connectionOptions.shortcutItem {
      Channels.shared.opening.arrived(type: item.type)
    }
  }

  /// A screenshot sent here from the share sheet, or an image opened in place.
  override func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: contexts)
    for context in contexts {
      Channels.shared.shot.arrived(context.url)
    }
  }

  /// A long press on the Home Screen icon.
  ///
  /// The one place `super` is conditional, because `completionHandler` must be
  /// called exactly once and the superclass calls it too. Ours if it was one of
  /// ours; otherwise hand the whole thing on untouched.
  override func windowScene(
    _ windowScene: UIWindowScene,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    if Channels.shared.opening.arrived(type: shortcutItem.type) {
      completionHandler(true)
    } else {
      super.windowScene(
        windowScene,
        performActionFor: shortcutItem,
        completionHandler: completionHandler
      )
    }
  }
}
