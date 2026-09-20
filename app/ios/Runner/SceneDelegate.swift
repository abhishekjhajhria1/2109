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

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    for context in connectionOptions.urlContexts {
      Channels.shared.shot.arrived(context.url)
    }
    if let item = connectionOptions.shortcutItem {
      Channels.shared.opening.arrived(type: item.type)
    }
  }

  /// A screenshot sent here from the share sheet, or an image opened in place.
  func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    for context in contexts {
      Channels.shared.shot.arrived(context.url)
    }
  }

  /// A long press on the Home Screen icon.
  func windowScene(
    _ windowScene: UIWindowScene,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    completionHandler(Channels.shared.opening.arrived(type: shortcutItem.type))
  }
}
