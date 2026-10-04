import UIKit
import UniformTypeIdentifiers

/// *Keep in Nogging*, in the share sheet (ADR-0083).
///
/// The way a messaging app takes a picture: a small sheet over the app the
/// reader was already in, one image, **Keep** or **Cancel**, and back to what
/// they were doing. They never leave the app the screenshot was taken in.
///
/// ## What this does, and what it deliberately does not
///
/// On Keep it copies the image into the App Group's `Inbox/` and closes. That
/// tap is the explicit user action rule 4 of `AGENTS.md` asks for - the same
/// press the share sheet has always been.
///
/// It does **not** read the text, match concepts or write an op. An extension
/// runs with a far smaller memory ceiling than the app, and replaying a log to
/// build a core does not belong in it. The app picks the file up the next time
/// it comes to the front (`Shot.deliverInbox`), reads it through the path every
/// shared screenshot takes, and deletes it once read.
///
/// ## Why the words say "when you next open Nogging"
///
/// Because that is when it happens, and an extension that said *Kept* while the
/// capture did not yet exist would be the first sentence in this product that
/// was not true when it was shown.
final class KeepViewController: UIViewController {

  /// Must match `Runner.entitlements`, `Keep.entitlements` and `Shot.inbox`
  /// character for character. A mismatch is silent: the write succeeds into a
  /// container the app never looks at.
  private static let group = "group.com.constellation.constellation"

  private var image: Data?
  private var suffix = "png"

  private let card = UIView()
  private let preview = UIImageView()
  private let keep = UIButton(type: .system)

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = UIColor.black.withAlphaComponent(0.32)
    build()
    load()
  }

  // MARK: - the sheet

  /// Graphite paper and one ink capsule: the app's own instrument pass
  /// (ADR-0054), drawn with system type because an extension ships none of the
  /// app's fonts. `ui-serif` resolves to New York, the same answer the browser
  /// extension relies on.
  private func build() {
    let ground = UIColor { $0.userInterfaceStyle == .dark
      ? UIColor(red: 0.078, green: 0.082, blue: 0.094, alpha: 1)
      : UIColor(red: 0.941, green: 0.945, blue: 0.949, alpha: 1) }
    let ink = UIColor { $0.userInterfaceStyle == .dark
      ? UIColor(red: 0.949, green: 0.953, blue: 0.957, alpha: 1)
      : UIColor(red: 0.067, green: 0.071, blue: 0.078, alpha: 1) }

    card.backgroundColor = ground
    card.layer.cornerRadius = 26
    card.layer.cornerCurve = .continuous
    card.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    card.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(card)

    let title = UILabel()
    let serif = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .title2)
      .withDesign(.serif) ?? UIFontDescriptor.preferredFontDescriptor(withTextStyle: .title2)
    title.font = UIFont(descriptor: serif, size: 0)
    title.adjustsFontForContentSizeCategory = true
    title.textColor = ink
    title.text = "Keep in Nogging"

    let line = UILabel()
    line.font = .preferredFont(forTextStyle: .subheadline)
    line.adjustsFontForContentSizeCategory = true
    line.textColor = ink.withAlphaComponent(0.62)
    line.numberOfLines = 0
    line.text = "It will be read on this phone when you next open Nogging. Nothing is sent anywhere."

    preview.contentMode = .scaleAspectFit
    preview.layer.cornerRadius = 12
    preview.layer.cornerCurve = .continuous
    preview.clipsToBounds = true
    preview.accessibilityLabel = "The screenshot to keep"

    var capsule = UIButton.Configuration.filled()
    capsule.baseBackgroundColor = ink
    capsule.baseForegroundColor = ground
    capsule.cornerStyle = .capsule
    capsule.title = "Keep"
    capsule.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 20, bottom: 14, trailing: 20)
    keep.configuration = capsule
    keep.isEnabled = false
    keep.addTarget(self, action: #selector(kept), for: .touchUpInside)

    let cancel = UIButton(type: .system)
    var plain = UIButton.Configuration.plain()
    plain.title = "Cancel"
    plain.baseForegroundColor = ink
    cancel.configuration = plain
    cancel.addTarget(self, action: #selector(cancelled), for: .touchUpInside)

    let buttons = UIStackView(arrangedSubviews: [cancel, keep])
    buttons.axis = .horizontal
    buttons.spacing = 12
    buttons.distribution = .fill
    keep.setContentHuggingPriority(.defaultLow, for: .horizontal)
    cancel.setContentHuggingPriority(.required, for: .horizontal)

    let column = UIStackView(arrangedSubviews: [title, line, preview, buttons])
    column.axis = .vertical
    column.spacing = 14
    column.setCustomSpacing(22, after: preview)
    column.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(column)

    NSLayoutConstraint.activate([
      card.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      card.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      card.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      column.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
      column.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
      column.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
      column.bottomAnchor.constraint(equalTo: card.safeAreaLayoutGuide.bottomAnchor, constant: -12),
      preview.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.42),
      preview.heightAnchor.constraint(greaterThanOrEqualToConstant: 120),
    ])
  }

  // MARK: - the image

  /// Whatever form the host app hands over - a file, a `UIImage`, raw bytes.
  /// The screenshot editor, Photos and Files each choose differently, and a
  /// sheet that only understood one of them would be a Keep button that
  /// sometimes does nothing.
  private func load() {
    let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
      .flatMap { $0.attachments ?? [] }
    guard let provider = providers.first(where: {
      $0.hasItemConformingToTypeIdentifier(UTType.image.identifier)
    }) else {
      cancelled()
      return
    }

    provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { [weak self] item, _ in
      var bytes: Data?
      var suffix = "png"
      if let url = item as? URL {
        bytes = try? Data(contentsOf: url)
        if !url.pathExtension.isEmpty { suffix = url.pathExtension.lowercased() }
      } else if let picture = item as? UIImage {
        bytes = picture.pngData()
      } else if let raw = item as? Data {
        bytes = raw
      }
      DispatchQueue.main.async {
        guard let self else { return }
        guard let bytes, let picture = UIImage(data: bytes) else {
          self.cancelled()
          return
        }
        self.image = bytes
        self.suffix = suffix
        self.preview.image = picture
        self.keep.isEnabled = true
      }
    }
  }

  // MARK: - the two answers

  @objc private func kept() {
    guard let bytes = image,
          let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: KeepViewController.group)
    else {
      cancelled()
      return
    }
    let inbox = container.appendingPathComponent("Inbox", isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
      // The millisecond first, so the app can take them oldest first by name
      // alone; the uuid after it, so two kept in the same millisecond cannot
      // overwrite each other.
      let stamp = Int64(Date().timeIntervalSince1970 * 1000)
      let name = "\(stamp)-\(UUID().uuidString).\(suffix)"
      try bytes.write(to: inbox.appendingPathComponent(name), options: .atomic)
      extensionContext?.completeRequest(returningItems: nil)
    } catch {
      // Could not write into the group: the reader is told by the share sheet
      // closing as a cancel, which is honest - nothing was kept.
      cancelled()
    }
  }

  @objc private func cancelled() {
    extensionContext?.cancelRequest(
      withError: NSError(domain: NSCocoaErrorDomain, code: NSUserCancelledError))
  }
}
