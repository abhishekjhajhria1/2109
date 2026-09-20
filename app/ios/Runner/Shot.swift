import Flutter
import UIKit
import Vision

/// The edge of the perception boundary (`constellation/shot`), on iOS.
///
/// The twin of `MainActivity.kt`'s `recognise`. This file turns pixels into
/// lines of text with geometry, and stops there. It decides nothing about what
/// the text *means* — no concept matching, no classification, no sorting. All
/// of that is `brain_read_shot` in the Rust core, which is where it belongs and
/// where it is already tested.
///
/// ## Two jobs
///
/// 1. **Be somewhere a screenshot can be sent.** A screenshot shared into this
///    app arrives as a file url through `application(_:open:options:)`. That
///    press is the explicit user action rule 4 in `AGENTS.md` requires —
///    nothing is read from the screen, nothing runs in the background, and no
///    permission is held. The system asked, and the person chose us.
/// 2. **Recognise text on the device.** Vision runs entirely offline, so a
///    screenshot never leaves the phone to become text. That matters more here
///    than in most apps: a screenshot is whatever was on somebody's screen.
///
/// ## The geometry travels and is not thrown away
///
/// The core uses it to rebuild paragraphs from lines and to recognise the
/// status bar and the navigation as furniture rather than content — neither of
/// which is possible from a flat string.
///
/// **Vision measures from the bottom-left in fractions; the core expects the
/// top-left in pixels**, because that is what ML Kit hands the Android side and
/// there must be one answer to the same question (I-9). The flip happens here,
/// once, rather than in a core that would then have to know which phone it was
/// on.
final class Shot {

  /// What the app was opened with, until somebody asks.
  ///
  /// **Asking clears it**, so a rebuild does not reopen the same screenshot
  /// twice — the same contract `pendingShot()` in `shot.dart` describes.
  private var pending: String?

  private weak var channel: FlutterMethodChannel?

  func attach(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  /// A screenshot arrived. Held if nothing has asked yet, handed over at once
  /// if the app is already open and listening.
  func arrived(_ url: URL) {
    if channel != nil {
      channel?.invokeMethod("shared", arguments: url.absoluteString)
    }
    pending = url.absoluteString
  }

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "pending":
      let held = pending
      pending = nil
      result(held)

    case "read":
      guard let uri = call.arguments as? String, let url = URL(string: uri) else {
        result(FlutterError(code: "no-uri", message: "there is no image to read", details: nil))
        return
      }
      recognise(url, result)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - pixels to lines

  private func recognise(_ url: URL, _ result: @escaping FlutterResult) {
    // A url handed over by the share sheet is outside this app's container and
    // has to be claimed before it can be opened. Forgetting this is a file
    // that reads as missing on a device and never in the simulator.
    let claimed = url.startAccessingSecurityScopedResource()
    defer { if claimed { url.stopAccessingSecurityScopedResource() } }

    guard let data = try? Data(contentsOf: url), let image = UIImage(data: data),
          let pixels = image.cgImage
    else {
      result(FlutterError(code: "unreadable", message: "that image could not be opened", details: nil))
      return
    }

    let width = CGFloat(pixels.width)
    let height = CGFloat(pixels.height)

    let request = VNRecognizeTextRequest { request, error in
      if let error {
        DispatchQueue.main.async {
          result(FlutterError(code: "ocr-failed",
                              message: "text could not be read",
                              details: error.localizedDescription))
        }
        return
      }

      var lines: [[String: Any]] = []
      for observation in request.results as? [VNRecognizedTextObservation] ?? [] {
        guard let best = observation.topCandidates(1).first else { continue }
        let box = observation.boundingBox

        // Fractions, bottom-left origin -> pixels, top-left origin. See header.
        lines.append([
          "text": best.string,
          "left": Int((box.minX * width).rounded()),
          "top": Int(((1 - box.maxY) * height).rounded()),
          "right": Int((box.maxX * width).rounded()),
          "bottom": Int(((1 - box.minY) * height).rounded()),
        ])
      }

      // Reading order, not Vision's order: top to bottom, then left to right.
      // The core rebuilds paragraphs from adjacency and a list that arrives
      // scrambled makes that harder for no reason.
      lines.sort { a, b in
        let at = a["top"] as? Int ?? 0
        let bt = b["top"] as? Int ?? 0
        if at != bt { return at < bt }
        return (a["left"] as? Int ?? 0) < (b["left"] as? Int ?? 0)
      }

      let json = (try? JSONSerialization.data(withJSONObject: lines))
        .flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
      DispatchQueue.main.async { result(json) }
    }

    // Accuracy over speed: this runs once, on a press, on an image the reader
    // chose. A fast wrong reading of somebody's lecture slide is worse than a
    // slow right one.
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.recognitionLanguages = languages()

    // Off the main thread: a full-resolution screenshot takes long enough that
    // recognising it on the UI thread drops frames the reader can see.
    DispatchQueue.global(qos: .userInitiated).async {
      try? VNImageRequestHandler(cgImage: pixels, options: [:]).perform([request])
    }
  }

  /// The reader's own language first, then English, and only ones this OS can
  /// actually read.
  ///
  /// Asking for a language Vision does not support throws, and the failure
  /// reads as an unreadable image rather than as an unsupported language —
  /// which matters because Japanese and Korean arrived in Vision later than
  /// the Latin scripts did.
  private func languages() -> [String] {
    // Revision 3 is iOS 16. The target floor is 15.0 and raising it is an
    // audience decision nobody has made yet (ADR-0075, "revisit when"), so ask
    // the older revision what it can read rather than decide that here.
    let revision: Int
    if #available(iOS 16.0, *) {
      revision = VNRecognizeTextRequestRevision3
    } else {
      revision = VNRecognizeTextRequestRevision2
    }

    let supported = Set(
      (try? VNRecognizeTextRequest.supportedRecognitionLanguages(
        for: .accurate, revision: revision)) ?? []
    )

    // `Locale.language` is iOS 16 as well; `languageCode` is the same answer
    // from the older API.
    let mine: String?
    if #available(iOS 16.0, *) {
      mine = Locale.current.language.languageCode?.identifier
    } else {
      mine = Locale.current.languageCode
    }

    let wanted = [mine, "en"].compactMap { $0 }
    let usable = wanted.filter { supported.contains($0) }
    return usable.isEmpty ? ["en-US"] : Array(NSOrderedSet(array: usable)) as? [String] ?? ["en-US"]
  }
}
