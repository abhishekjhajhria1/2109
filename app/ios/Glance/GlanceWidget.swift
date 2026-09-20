import AppIntents
import SwiftUI
import WidgetKit

/// The home screen, the Lock Screen and Control Center (ADR-0078).
///
/// **This file belongs to a separate target and is not in `Runner.xcodeproj`
/// yet.** A widget extension cannot be conjured from the app side — it is its
/// own process, its own bundle and its own signing identity. The four steps to
/// add it are in `docs/runbooks/run-on-ios.md`; they take about two minutes and
/// they are the only part of the iOS work a Mac is strictly required for.
///
/// ## This target's floor is iOS 17, and Runner's is 15
///
/// An extension may have a higher minimum than the app that hosts it, and this
/// one must: `AppIntents` and the accessory families are iOS 16, and
/// `Button(intent:)` in a widget and `.containerBackground(for: .widget)` are
/// iOS 17. Nothing here is behind an `@available` on purpose - guarding them
/// would mean maintaining a second drawing of the same widget for phones this
/// product does not target, and Android's floor is already Android 13.
///
/// So: **set this target's Minimum Deployment to 17.0 when you create it.**
/// At Runner's 15.0 the first line of this file is a compile error, and the
/// error names `AppIntents` rather than the setting that caused it.
///
/// ## What may appear here
///
/// Settled in `glance.dart`, and the table there is the specification. The
/// short version: the sentence the core already wrote for today, and the size
/// of the work. **No streak, no countdown, no percentage, no bar that fills,
/// and nothing about anybody else.** A home screen is looked at forty times a
/// day, and a number on it that can be fallen behind on is forty chances a day
/// to feel bad about something.
///
/// ## It draws a copy and never the core
///
/// The core is a Rust archive linked into the *app*, and replaying an op log is
/// not a thing to do in a widget's 30 ms of runtime. What this reads is what
/// the app last left in the shared `UserDefaults` suite, and a copy older than
/// a day stops being repeated — yesterday's numbers are not stale, they are
/// wrong, and nobody re-checks a widget.

// MARK: - what the app left

/// The App Group, which **must** match `GlanceStore.group` in the app and
/// appear in both entitlement files. If it does not, the suite below is nil,
/// every read gives an empty state, and nothing fails anywhere.
private let group = "group.com.constellation.constellation"

private let staleAfter: TimeInterval = 24 * 60 * 60

struct Glance: TimelineEntry {
  let date: Date
  let headline: String
  let due: Int
  let minutes: Int
  let waiting: Int

  /// Whether there is anything true to say. False before the app has ever run,
  /// and false again once the copy has gone stale.
  var fresh: Bool { !headline.isEmpty }

  static let nothing = Glance(date: .now, headline: "", due: 0, minutes: 0, waiting: 0)

  /// What the widget picker shows before any real data exists.
  ///
  /// A plausible day rather than an empty box: a preview that showed nothing
  /// would make the widget look broken in the one place every reader sees it
  /// before deciding whether to keep it.
  static let preview = Glance(
    date: .now,
    headline: "Four things are slipping.",
    due: 12,
    minutes: 9,
    waiting: 3
  )

  static func read() -> Glance {
    guard let store = UserDefaults(suiteName: group) else { return .nothing }
    let at = store.double(forKey: "glance.at") / 1_000
    guard at > 0, Date().timeIntervalSince1970 - at < staleAfter else { return .nothing }

    return Glance(
      date: .now,
      headline: store.string(forKey: "glance.headline") ?? "",
      due: store.integer(forKey: "glance.due"),
      minutes: store.integer(forKey: "glance.minutes"),
      waiting: store.integer(forKey: "glance.waiting")
    )
  }

  /// The second line: two sizes of work at most, joined by a middle dot.
  ///
  /// Both go **down** as the work is done, which is the opposite of everything
  /// a habit app puts on a home screen.
  var detail: String {
    var parts: [String] = []
    if due > 0 { parts.append(due == 1 ? "1 card" : "\(due) cards") }
    if minutes > 0 { parts.append("\(minutes) min") }
    if due == 0 && waiting > 0 {
      parts.append(waiting == 1 ? "1 waiting" : "\(waiting) waiting")
    }
    return parts.joined(separator: "  ·  ")
  }
}

struct GlanceProvider: TimelineProvider {
  func placeholder(in context: Context) -> Glance { .preview }

  func getSnapshot(in context: Context, completion: @escaping (Glance) -> Void) {
    completion(context.isPreview ? .preview : Glance.read())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Glance>) -> Void) {
    // **One entry, and the policy is `.never`.** The app pushes; this does not
    // poll. A timeline with future entries would be the widget predicting what
    // the core will say, which it cannot do and must not appear to.
    //
    // The one exception is the staleness edge: ask to be woken when the copy
    // would expire, so the widget empties itself rather than repeating
    // yesterday.
    let now = Glance.read()
    let expires = Date().addingTimeInterval(staleAfter)
    completion(Timeline(entries: [now], policy: now.fresh ? .after(expires) : .never))
  }
}

// MARK: - the three ways in

/// Opening the app to do one thing.
///
/// The same four words the capture sheet, the launcher shortcuts and the
/// Android widget use — `say`, `room`, `write`, `capture`. One vocabulary
/// across every surface, because a control that said something different from
/// the sheet would be a second name for one feature.
///
/// It writes the intention and opens the app; `Opening.swift` reads it back.
/// **It never starts the microphone.** A control that began recording from
/// Control Center, with no chance to see what it was about to do, is the kind
/// of surprise this product refuses to be capable of (ADR-0076).
struct Capture: AppIntent {
  static var title: LocalizedStringResource = "Capture something"
  static var openAppWhenRun = true

  @Parameter(title: "What")
  var what: String

  init() { self.what = "capture" }
  init(_ what: String) { self.what = what }

  func perform() async throws -> some IntentResult {
    UserDefaults(suiteName: group)?.set(what, forKey: "glance.opening")
    return .result()
  }
}

// MARK: - drawing

struct GlanceView: View {
  @Environment(\.widgetFamily) private var family
  let entry: Glance

  var body: some View {
    switch family {
    case .accessoryRectangular, .accessoryInline:
      // The Lock Screen. One line, no chrome, no colour — the system tints it
      // and anything else fights that.
      lockScreen
    default:
      home
    }
  }

  private var lockScreen: some View {
    VStack(alignment: .leading, spacing: 2) {
      if entry.fresh {
        Text(entry.headline).font(.headline).lineLimit(2)
        if !entry.detail.isEmpty {
          Text(entry.detail).font(.caption2).foregroundStyle(.secondary)
        }
      } else {
        Text("Constellation").font(.headline)
      }
    }
  }

  private var home: some View {
    VStack(alignment: .leading, spacing: 0) {
      if entry.fresh {
        Text(entry.headline)
          .font(.system(size: 15, weight: .regular))
          .foregroundStyle(Color(red: 0.925, green: 0.929, blue: 0.937))
          .lineLimit(3)
          .fixedSize(horizontal: false, vertical: true)

        if !entry.detail.isEmpty {
          Text(entry.detail)
            .font(.system(size: 12))
            .foregroundStyle(Color(red: 0.608, green: 0.616, blue: 0.643))
            .padding(.top, 5)
        }
      } else {
        Text("Constellation")
          .font(.system(size: 15, weight: .regular))
          .foregroundStyle(Color(red: 0.925, green: 0.929, blue: 0.937))
      }

      Spacer(minLength: 10)

      // Three keys, in the order the capture sheet offers them. Rings, never
      // fills: colour in this product means a learning temperature and nothing
      // else, so a control filled with the accent would be claiming to be warm
      // about something (ADR-0074).
      HStack(spacing: 6) {
        key("Say", "say")
        key("Room", "room")
        key("Write", "write")
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .containerBackground(for: .widget) {
      Color(red: 0.086, green: 0.090, blue: 0.102)
    }
  }

  private func key(_ label: String, _ what: String) -> some View {
    Button(intent: Capture(what)) {
      Text(label)
        .font(.system(size: 12))
        .frame(maxWidth: .infinity, minHeight: 30)
        .foregroundStyle(Color(red: 0.925, green: 0.929, blue: 0.937))
        .overlay(
          RoundedRectangle(cornerRadius: 10)
            .stroke(Color.white.opacity(0.20), lineWidth: 1)
        )
    }
    .buttonStyle(.plain)
  }
}

struct GlanceWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "constellation.glance", provider: GlanceProvider()) { entry in
      GlanceView(entry: entry)
    }
    .configurationDisplayName("Today")
    .description("What is waiting today, and the three ways to keep something.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
  }
}

// MARK: - Control Center (iOS 18)

/// The iOS answer to Android's Quick Settings tile (ADR-0076).
///
/// A control is one swipe from anywhere on the phone, including over the lock
/// screen, which is exactly the moment this product's capture story is about.
/// It opens the same three-way sheet the key inside the app opens and **never
/// starts the microphone**.
///
/// The one thing iOS will not do is offer it: there is no API by which an app
/// can ask to have a control added, so the reader adds it from Control Center's
/// own edit screen or not at all. That is why `Opening.tileOfferable` answers
/// false on iOS and the row that would offer it is never drawn.
@available(iOS 18.0, *)
struct CaptureControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "constellation.capture") {
      ControlWidgetButton(action: Capture("capture")) {
        Label("Capture", systemImage: "mic")
      }
    }
    .displayName("Capture")
    .description("Keep a thought, without unlocking anything first.")
  }
}

@main
struct GlanceBundle: WidgetBundle {
  var body: some Widget {
    GlanceWidget()
    if #available(iOS 18.0, *) {
      CaptureControl()
    }
  }
}
