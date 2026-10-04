import AppIntents
import SwiftUI
import UIKit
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
        Text("Nogging").font(.headline)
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
        Text("Nogging")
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

// MARK: - the sky (ADR-0078)

/// How old the Sky widget's pictures may be before it stops showing them.
///
/// A week, not a day: a sky carries no number to be wrong, and stars cool over
/// days. But a reader who has not opened the app in a week has stars that have
/// faded since, and a picture still showing them lit would be describing
/// somebody who is not there. Matches `Glance.SKY_STALE_MS` on Android.
private let skyStaleAfter: TimeInterval = 7 * 24 * 60 * 60

/// Two pictures the app painted with the same painter Today uses, one per
/// theme — so the widget is the app seen from far away, and switches with the
/// phone's appearance without the app running to repaint it.
struct SkyEntry: TimelineEntry {
  let date: Date
  let light: UIImage?
  let dark: UIImage?

  var fresh: Bool { light != nil && dark != nil }

  static let nothing = SkyEntry(date: .now, light: nil, dark: nil)

  static func read() -> SkyEntry {
    guard let store = UserDefaults(suiteName: group),
          let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: group)
    else { return .nothing }
    let at = store.double(forKey: "glance.sky.at") / 1_000
    guard at > 0, Date().timeIntervalSince1970 - at < skyStaleAfter else { return .nothing }
    let folder = container.appendingPathComponent("glance", isDirectory: true)
    return SkyEntry(
      date: .now,
      light: UIImage(contentsOfFile: folder.appendingPathComponent("sky-light.png").path),
      dark: UIImage(contentsOfFile: folder.appendingPathComponent("sky-dark.png").path)
    )
  }
}

struct SkyProvider: TimelineProvider {
  func placeholder(in context: Context) -> SkyEntry { .nothing }

  func getSnapshot(in context: Context, completion: @escaping (SkyEntry) -> Void) {
    completion(SkyEntry.read())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<SkyEntry>) -> Void) {
    // The app pushes a new picture when the sky changes; this never polls. The
    // one wake-up asked for is the week's edge, so a picture that has gone
    // stale empties itself rather than going on describing last week.
    let now = SkyEntry.read()
    let expires = Date().addingTimeInterval(skyStaleAfter)
    completion(Timeline(entries: [now], policy: now.fresh ? .after(expires) : .never))
  }
}

/// The reader's own sky, and nothing else: no number, no name, no count. It
/// claims what the map claims - a star lit at the temperature the core
/// answered, a ring for everything on the path not yet learned.
struct SkyView: View {
  @Environment(\.colorScheme) private var scheme
  let entry: SkyEntry

  var body: some View {
    // A picture of the map, tapped, lands on the map.
    Button(intent: Capture("map")) {
      Group {
        if let picture = scheme == .dark ? entry.dark : entry.light {
          Image(uiImage: picture)
            .resizable()
            .scaledToFill()
        } else {
          Text("Open Nogging to draw your sky here.")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding()
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Your sky. Lit stars are what you have learned; rings are what is still ahead.")
    .containerBackground(for: .widget) {
      // The app's own ground, under a picture painted on the same colour, so
      // the picture's edges never show.
      scheme == .dark
        ? Color(red: 0.020, green: 0.020, blue: 0.024)
        : Color(red: 0.941, green: 0.945, blue: 0.949)
    }
  }
}

struct SkyWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "constellation.sky", provider: SkyProvider()) { entry in
      SkyView(entry: entry)
    }
    .configurationDisplayName("Sky")
    .description("Your own sky: what you have learned on your paths, lit.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    // Edge to edge: the picture is the whole widget, and iOS 17's default
    // margins would frame it in a border of its own background.
    .contentMarginsDisabled()
  }
}

// MARK: - one key (the Say widget)

/// Nothing to read and nothing to go stale: the Say widget is a door.
struct Still: TimelineEntry {
  let date: Date
}

struct StillProvider: TimelineProvider {
  func placeholder(in context: Context) -> Still { Still(date: .now) }
  func getSnapshot(in context: Context, completion: @escaping (Still) -> Void) {
    completion(Still(date: .now))
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Still>) -> Void) {
    completion(Timeline(entries: [Still(date: .now)], policy: .never))
  }
}

/// One key, and the fastest capture this product has: the home screen or the
/// Lock Screen straight into speaking. **It never starts the microphone** - it
/// opens the sheet, and the first press there is what listens, the same rule
/// as Control Center's control (ADR-0076).
struct SayView: View {
  @Environment(\.widgetFamily) private var family

  var body: some View {
    Button(intent: Capture("say")) {
      if family == .accessoryCircular {
        // The Lock Screen: the system tints it, and anything else fights that.
        ZStack {
          AccessoryWidgetBackground()
          Image(systemName: "mic")
            .font(.system(size: 20, weight: .medium))
        }
      } else {
        VStack(spacing: 6) {
          // A ring, never a fill: colour here means a learning temperature and
          // nothing else (ADR-0053).
          Image(systemName: "mic")
            .font(.system(size: 18))
            .frame(width: 44, height: 44)
            .overlay(Circle().stroke(Color.white.opacity(0.20), lineWidth: 1))
          Text("Say it")
            .font(.system(size: 12))
        }
        .foregroundStyle(Color(red: 0.925, green: 0.929, blue: 0.937))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Say something")
    .containerBackground(for: .widget) {
      Color(red: 0.086, green: 0.090, blue: 0.102)
    }
  }
}

struct SayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "constellation.say", provider: StillProvider()) { _ in
      SayView()
    }
    .configurationDisplayName("Say it")
    .description("One key: say a thought, keep the words.")
    .supportedFamilies([.systemSmall, .accessoryCircular])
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
    SkyWidget()
    SayWidget()
    if #available(iOS 18.0, *) {
      CaptureControl()
    }
  }
}
