import Flutter
import Foundation
import WidgetKit

/// The home screen, the Lock Screen and Control Center (`constellation/glance`).
///
/// The twin of `Glance.kt`, and the app's half of it. The widget's own half is
/// the `Glance` extension target — see `app/ios/Glance/`, and the steps in
/// `docs/runbooks/run-on-ios.md` for adding it, because a widget extension is
/// a separate target and cannot be conjured from this side.
///
/// The smallest surface this product has, and the only one a person sees
/// **without deciding to**. What may appear on it is settled in `glance.dart`
/// and the table there is the specification.
///
/// ## The app group is the whole mechanism
///
/// An extension is a different process with a different container, so the app
/// and the widget share exactly one thing: a `UserDefaults` suite named by an
/// App Group both targets are entitled to. **If the group is missing from
/// either entitlement file the suite silently becomes `nil`**, every write
/// goes nowhere, and the widget shows its empty state forever with nothing
/// failing anywhere. That is the single most likely way this breaks, so
/// [defaults] is the only place the name appears.
///
/// ## Reloads are budgeted
///
/// `reloadAllTimelines` is a request, not a command: WidgetKit gives an app a
/// daily budget and quietly stops honouring them past it. `glance.dart` already
/// refuses to send an unchanged payload, which is what keeps this inside the
/// budget — see the note on `_last` there.
enum GlanceStore {

  /// The App Group. **This exact string must appear in both entitlement
  /// files**, or the suite below is nil and nothing works.
  static let group = "group.com.constellation.constellation"

  static var defaults: UserDefaults? { UserDefaults(suiteName: group) }

  static let headline = "glance.headline"
  static let due = "glance.due"
  static let minutes = "glance.minutes"
  static let waiting = "glance.waiting"
  static let at = "glance.at"

  /// How old a copy may be before the widget stops repeating it.
  ///
  /// A day. Reviews come due overnight and captures are triaged in the
  /// morning, so yesterday's numbers are not merely stale, they are **wrong**
  /// — and nobody re-checks a widget.
  static let staleAfter: TimeInterval = 24 * 60 * 60

  /// The Sky widget (ADR-0078): its kind, where its pictures live, and when they
  /// were painted. All three must match `GlanceWidget.swift` exactly.
  static let skyKind = "constellation.sky"
  static let skyAt = "glance.sky.at"
  static var skyFolder: URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: group)?
      .appendingPathComponent("glance", isDirectory: true)
  }
}

/// The app side: takes what Dart hands over, keeps it, asks for a redraw.
final class GlanceBridge {

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "show":
      show(call, result)
    case "sky":
      sky(call, result)
    case "wantsSky":
      // Whether anybody has placed a Sky widget, asked before the app paints
      // two pictures for it. WidgetKit answers on its own queue.
      WidgetCenter.shared.getCurrentConfigurations { configurations in
        let placed = (try? configurations.get())?.contains { $0.kind == GlanceStore.skyKind } ?? false
        DispatchQueue.main.async { result(placed) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// The Sky widget's two pictures, one per theme (ADR-0078), written where the
  /// widget's process can read them: the App Group's container, because
  /// `UserDefaults` is for small values and these are pictures.
  private func sky(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard let args = call.arguments as? [String: Any],
          let light = (args["light"] as? FlutterStandardTypedData)?.data,
          let dark = (args["dark"] as? FlutterStandardTypedData)?.data,
          let folder = GlanceStore.skyFolder,
          let store = GlanceStore.defaults
    else {
      result(false)
      return
    }
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try light.write(to: folder.appendingPathComponent("sky-light.png"), options: .atomic)
      try dark.write(to: folder.appendingPathComponent("sky-dark.png"), options: .atomic)
    } catch {
      result(false)
      return
    }
    store.set(args["at"] as? Double ?? Double(args["at"] as? Int ?? 0), forKey: GlanceStore.skyAt)
    // Only the sky: the Today widget's copy did not change, and every reload
    // spends the same daily budget.
    WidgetCenter.shared.reloadTimelines(ofKind: GlanceStore.skyKind)
    result(true)
  }

  private func show(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {

    guard let glance = call.arguments as? [String: Any],
          let store = GlanceStore.defaults
    else {
      // No app group provisioned yet. Not an error worth a screen: the reader
      // simply has no widget, and `glance.dart` swallows the refusal.
      result(false)
      return
    }

    store.set(glance["headline"] as? String ?? "", forKey: GlanceStore.headline)
    store.set(glance["due"] as? Int ?? 0, forKey: GlanceStore.due)
    store.set(glance["minutes"] as? Int ?? 0, forKey: GlanceStore.minutes)
    store.set(glance["waiting"] as? Int ?? 0, forKey: GlanceStore.waiting)
    store.set(glance["at"] as? Double ?? Double(glance["at"] as? Int ?? 0),
              forKey: GlanceStore.at)

    WidgetCenter.shared.reloadAllTimelines()
    result(true)
  }
}
