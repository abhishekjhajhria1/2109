import Flutter
import Foundation
import HealthKit

/// Sleep, and only sleep (`constellation/rest`), on iOS.
///
/// The twin of `Rest.kt`. Read, never written, and **never stored by us**:
/// nights are handed to the core as an argument the way the clock is, used to
/// answer one question — did short nights cost this reader recall — and
/// dropped. The op log is permanent, exported and merged onto other devices,
/// so a copy of somebody's sleep history must never reach it (ADR-0073).
///
/// ## Three answers, not two
///
/// A phone with no health data is a real state, and so is one where the reader
/// has never been asked. A screen that drew "not allowed" for a device that
/// simply has no store would send somebody to a settings page that does not
/// exist. iOS has no equivalent of Health Connect needing an update, so
/// `needs-update` never appears here — the channel keeps the word because the
/// Android side has it and the Dart side already handles all three.
///
/// ## The one thing HealthKit will not tell you
///
/// **There is no way to ask whether a read permission was granted.** This is
/// deliberate on Apple's part: `authorizationStatus(for:)` answers only about
/// *writing*, and for reads it always returns `.notDetermined` — because
/// telling an app "you may not read sleep" is itself telling it that the
/// person has sleep data. So `granted` cannot be answered directly, and this
/// file answers it the only honest way available: **it asks for the nights and
/// says yes if any came back**. A reader who granted the permission and has no
/// sleep recorded reads as not granted, which is the same outcome as being
/// refused — no findings — and is the cost of Apple's design rather than of
/// this one.
final class Rest {

  /// How far back to look. Matches `Rest.kt`, and the core's own window.
  private static let days = 60

  private let channel: FlutterMethodChannel
  private let store = HKHealthStore()

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  private var sleep: HKCategoryType? {
    HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
  }

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "available":
      result(HKHealthStore.isHealthDataAvailable() ? "available" : "absent")

    case "granted":
      // See the header: the only honest answer is whether anything comes back.
      read { nights in result(!nights.isEmpty) }

    case "ask":
      request(result)

    case "nights":
      read { nights in result(nights) }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - asking

  private func request(_ result: @escaping FlutterResult) {
    guard HKHealthStore.isHealthDataAvailable(), let sleep else {
      result(FlutterError(code: "no-store", message: "this device has no health data", details: nil))
      return
    }

    // **Read only, and one type.** `toShare` is empty and must stay empty:
    // this app has no business writing anything into somebody's health record,
    // and asking for the ability would put a write toggle on the permission
    // sheet that nothing would ever use.
    store.requestAuthorization(toShare: [], read: [sleep]) { [weak self] _, _ in
      guard let self else { return }
      // The sheet closes whatever the answer was, and iOS will not say what it
      // was. Find out the same way everything else here does.
      self.read { nights in
        DispatchQueue.main.async {
          self.channel.invokeMethod("granted", arguments: !nights.isEmpty)
          result(nil)
        }
      }
    }
  }

  // MARK: - reading

  /// Every night in the window, as `{woke_ms, minutes}`.
  ///
  /// HealthKit stores sleep as a run of adjacent samples rather than as one
  /// session — a watch writes a sample per stage, and an iPhone alone writes
  /// `inBed` blocks. So samples are **merged into nights** here: anything
  /// within an hour of the last one is the same night, which is what turns
  /// forty stage samples into the one number the core asked for.
  ///
  /// `inBed` is deliberately excluded where real asleep samples exist. Time in
  /// bed reading is not sleep, and counting it would inflate every night on
  /// every phone that has no watch beside it.
  private func read(_ then: @escaping ([[String: Any]]) -> Void) {
    guard HKHealthStore.isHealthDataAvailable(), let sleep else {
      DispatchQueue.main.async { then([]) }
      return
    }

    let from = Calendar.current.date(byAdding: .day, value: -Rest.days, to: Date()) ?? Date()
    let window = HKQuery.predicateForSamples(withStart: from, end: Date(), options: [])
    let order = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

    let query = HKSampleQuery(
      sampleType: sleep, predicate: window, limit: HKObjectQueryNoLimit, sortDescriptors: [order]
    ) { _, samples, _ in
      // A reader who refused, or revoked, or has nothing recorded. None of the
      // three is worth an error on a screen: there are simply no nights.
      let all = (samples as? [HKCategorySample]) ?? []
      DispatchQueue.main.async { then(Rest.nights(from: all)) }
    }

    store.execute(query)
  }

  /// Samples to nights. Pure, and a static, so it can be reasoned about
  /// without a health store — the same posture the Rust core takes about time.
  static func nights(from samples: [HKCategorySample]) -> [[String: Any]] {
    let asleep = samples.filter { isAsleep($0.value) }
    // Nothing recorded as asleep: fall back to in-bed, which is what a phone
    // with no watch beside it produces, and is better than saying nothing.
    let usable = asleep.isEmpty ? samples : asleep
    guard !usable.isEmpty else { return [] }

    /// An hour. Two samples closer together than this are one night; further
    /// apart and one of them is a nap or the next evening.
    let gap: TimeInterval = 3_600

    var nights: [[String: Any]] = []
    var start = usable[0].startDate
    var end = usable[0].endDate

    for sample in usable.dropFirst() {
      if sample.startDate.timeIntervalSince(end) > gap {
        nights.append(night(start, end))
        start = sample.startDate
        end = sample.endDate
      } else {
        end = max(end, sample.endDate)
      }
    }
    nights.append(night(start, end))

    return nights
  }

  private static func night(_ start: Date, _ end: Date) -> [String: Any] {
    [
      "woke_ms": Int(end.timeIntervalSince1970 * 1_000),
      "minutes": Int(end.timeIntervalSince(start) / 60),
    ]
  }

  /// Whether a sample value means asleep rather than merely in bed.
  ///
  /// The stage-level values arrived in iOS 16; the flat `asleep` value is what
  /// everything before it wrote and what plenty of third-party trackers still
  /// write. Both are counted, and `inBed` and `awake` are not.
  private static func isAsleep(_ value: Int) -> Bool {
    if #available(iOS 16.0, *) {
      return [
        HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
        HKCategoryValueSleepAnalysis.asleepCore.rawValue,
        HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
        HKCategoryValueSleepAnalysis.asleepREM.rawValue,
      ].contains(value)
    }
    return value == HKCategoryValueSleepAnalysis.asleep.rawValue
  }
}
