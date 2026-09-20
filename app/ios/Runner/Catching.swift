import Flutter
import Foundation
import UIKit

/// What the reader makes elsewhere on the phone (`constellation/catching`), on iOS.
///
/// The twin of `Catching.kt`, and **the one channel where the two phones do not
/// do the same thing.** That is not an omission here and it is not a thing a
/// later version of this file will fix.
///
/// ## iOS has no screenshot API, and the distinction matters
///
/// `UIApplication.userDidTakeScreenshotNotification` fires for a screenshot
/// taken **while this app is on screen**, and for no other. There is no
/// equivalent of Android's `MediaStore` observer: an iOS app cannot learn that
/// a screenshot was taken in a PDF reader or a question bank, which is where
/// almost every screenshot worth keeping happens.
///
/// It is not restricted, gated behind an entitlement or available with
/// permission. It is **absent**. So `able` answers false for screenshots, the
/// settings screen draws no switch for it rather than a switch that would do
/// nothing, and iPhone readers keep the share sheet — which still works, is
/// still built, and is the whole capture story on this platform.
///
/// If Apple ever ships one, this is the file that changes and ADR-0080's
/// *revisit when* says so.
///
/// ## The clipboard is the same on both, for the same reason
///
/// From iOS 16 a read the reader did not initiate raises a system paste prompt,
/// so reading on a timer or in the background is not something this app could
/// do quietly even if it wanted to. It reads when Dart asks, which is when the
/// app comes to the front — a moment the reader chose by opening us.
///
/// **Nothing here records anything.** The string is handed over, offered, and
/// dropped unless the reader says yes (ADR-0080 section 1).
final class Catching {

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "able":
      // The honest answer, and the reason the two settings screens differ.
      result(["screenshot": false, "clipboard": true])

    case "permitted":
      // No permission exists for the clipboard on either platform; what is
      // restricted is *when* it can be read, not whether. Screenshots are not
      // permitted here because they are not possible here.
      result((call.arguments as? String) == "clipboard")

    case "ask":
      result((call.arguments as? String) == "clipboard")

    case "watch":
      // Nothing to start. The clipboard has no watcher on either phone, and
      // the screenshot half does not exist on this one.
      result(nil)

    case "copied":
      result(copied())

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Whatever is on the pasteboard, if it is text.
  ///
  /// `hasStrings` first, deliberately: from iOS 16 touching `string` puts the
  /// system's paste banner on screen, and asking whether there is text at all
  /// does not. An app that raised that banner every time it was opened would
  /// have taught its readers to say no before the feature ever offered them
  /// anything.
  private func copied() -> String? {
    guard UIPasteboard.general.hasStrings else { return nil }
    let said = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let said, !said.isEmpty else { return nil }
    return said
  }
}
