import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Where the native side of this app is built.
  ///
  /// The channels are registered from the engine rather than from a view
  /// controller because they outlive any one screen: `Voice` and `Ears` hold an
  /// audio engine, and `Shot` and `Opening` hold something the app was started
  /// with that Dart has not asked for yet.
  ///
  /// **A scene-based app receives its openings in `SceneDelegate`**, not here —
  /// a url or a quick action never reaches this file. See `Channels.swift`.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "Constellation") {
      Channels.shared.register(with: registrar.messenger())
    }
  }
}
