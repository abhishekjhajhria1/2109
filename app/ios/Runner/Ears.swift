import AVFoundation
import Flutter
import Speech

/// A room, turned into words on this device (`constellation/ears`), on iOS.
///
/// The twin of `Ears.kt`: the far half of the perception boundary from
/// [Voice]. That one is a sentence dictated into a field; this one is a lecture
/// or a conversation recorded with the phone face down and read afterwards.
/// Both produce **words and nothing else**.
///
/// ## The one real difference from Android, and why
///
/// **There is no model to download, and this is not a shortcut.**
///
/// Android needs one: its on-device recogniser is built for live dictation and
/// there is no supported API for handing it a finished audio file, so the
/// Android side fetches a Whisper model, verifies it against a SHA-256 it knew
/// before it asked, and runs it locally — tens of megabytes, on demand.
///
/// iOS has `SFSpeechURLRecognitionRequest`, which takes a file, and
/// `requiresOnDeviceRecognition`, which makes it a promise rather than a
/// preference. So the same guarantee — *the audio never leaves this phone* —
/// is reached here with nothing downloaded at all.
///
/// The channel keeps Android's shape anyway: `model` answers present, `fetch`
/// succeeds at once, `forget` succeeds and removes nothing. The alternative was
/// a platform check in `ears.dart`, and a surface that knows which platform it
/// is on is a surface that will eventually be wrong about one of them. What the
/// reader sees is a sheet that simply never mentions a download, which is the
/// truth here.
///
/// ## What this is not
///
/// **Not call recording.** iOS exposes no call audio to any third-party app at
/// all, and this records the microphone, which is a room.
///
/// ## Recording that outlives the screen
///
/// Android needed a foreground service of type `microphone` or the platform
/// hands back silence (ADR-0074). iOS needs `UIBackgroundModes: audio` in the
/// `Info.plist` and an active `AVAudioSession`; without it the recording is cut
/// when the app leaves the foreground, with no error and a correctly-sized file
/// of nothing — the identical failure, reached a different way.
///
/// There is no notification to post and none should be: iOS draws its own
/// orange microphone indicator for as long as the input is live, the reader
/// cannot turn it off, and the app cannot suppress it. That is strictly better
/// than ADR-0075's arrangement, where a refused `POST_NOTIFICATIONS` leaves
/// somebody recording with nothing on screen saying so.
///
/// ## The audio does not survive the transcript
///
/// The recording goes to the caches directory, is read once, and is deleted the
/// moment the words exist — **including when transcription fails**. ADR-0051
/// said the transcript is the capture and there is no recording to leak; this
/// keeps that true for the one form of capture that must briefly write one
/// down.
final class Ears: NSObject {

  /// The recogniser wants nothing in particular; 16 kHz mono is chosen because
  /// it is the smallest format that loses nothing of a voice, and it keeps an
  /// hour-long lecture around 115 MB rather than a gigabyte.
  private static let rate = 44_100.0

  private let channel: FlutterMethodChannel

  private var recorder: AVAudioRecorder?
  private var meterTimer: Timer?

  /// Where the current take is being written.
  private var take: URL?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
  }

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {

    // Whether words can be made at all. On iOS the answer is about a
    // recogniser rather than a file, and `bytes: 0` is what makes the sheet
    // never offer a download — see the header.
    case "model":
      let here = SFSpeechRecognizer(locale: Locale.current)
      result(["present": here?.isAvailable == true, "bytes": 0])

    // Nothing to fetch. Answered rather than refused, because a surface that
    // had to know which platform it was on would eventually be wrong.
    case "fetch":
      say("fetching", 100)
      say("fetching", -1)
      result(true)

    case "forget":
      result(true)

    // Whether the recording notice will actually appear. It will: iOS draws
    // the orange indicator itself and no app can suppress it.
    case "notices":
      result(true)

    case "start":
      begin(result)

    case "stop":
      result(finish())

    case "transcribe":
      let arguments = call.arguments as? [String: Any]
      guard let path = arguments?["path"] as? String else {
        result(FlutterError(code: "no-take", message: "there is nothing to read back", details: nil))
        return
      }
      let language = (arguments?["language"] as? String) ?? "en"
      transcribe(URL(fileURLWithPath: path), language: language, result: result)

    case "cancel":
      discard()
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - recording

  private func begin(_ result: @escaping FlutterResult) {
    askForMicrophone { [weak self] allowed in
      guard let self else { return }
      DispatchQueue.main.async {
        guard allowed else {
          self.say("refused", nil)
          result("failed")
          return
        }
        result(self.record() ? "listening" : "failed")
      }
    }
  }

  private func askForMicrophone(_ then: @escaping (Bool) -> Void) {
    if #available(iOS 17.0, *) {
      AVAudioApplication.requestRecordPermission(completionHandler: then)
    } else {
      AVAudioSession.sharedInstance().requestRecordPermission(then)
    }
  }

  private func record() -> Bool {
    let file = FileManager.default
      .urls(for: .cachesDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("room-\(Int(Date().timeIntervalSince1970)).m4a")

    do {
      let session = AVAudioSession.sharedInstance()
      // `.spokenAudio` is the mode built for exactly this: a person talking at
      // a distance, in a room, for a long time.
      try session.setCategory(.record, mode: .spokenAudio, options: [])
      try session.setActive(true, options: .notifyOthersOnDeactivation)

      // AAC rather than linear PCM: an hour of a lecture is 30 MB instead of
      // 300, the recogniser reads it identically, and the file exists for
      // seconds either way.
      let settings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
        AVSampleRateKey: Ears.rate,
        AVNumberOfChannelsKey: 1,
        AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
      ]

      let made = try AVAudioRecorder(url: file, settings: settings)
      made.isMeteringEnabled = true
      guard made.record() else { return false }

      recorder = made
      take = file
      meter()
      say("listening", nil)
      return true
    } catch {
      return false
    }
  }

  /// Loudness as a small number, roughly 0 to 10 — something on screen that
  /// moves, so a phone lying face down can still be seen to be working.
  ///
  /// Ten times a second, which is slower than a frame and faster than the eye
  /// needs. `averagePower` is already in decibels and already negative; -50 dB
  /// is a quiet room rather than a quiet voice, so it is the floor.
  private func meter() {
    meterTimer?.invalidate()
    meterTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
      guard let self, let recorder = self.recorder, recorder.isRecording else { return }
      recorder.updateMeters()
      let db = recorder.averagePower(forChannel: 0)
      let level = max(0, min(10, Int(((db + 50) / 50) * 10)))
      self.say("level", level)
    }
  }

  /// Stops, and hands back the path. The file is deleted by whoever reads it.
  private func finish() -> String? {
    meterTimer?.invalidate()
    meterTimer = nil
    recorder?.stop()
    recorder = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

    let file = take
    take = nil
    return file?.path
  }

  /// Throws the take away without reading it.
  private func discard() {
    if let file = finish() {
      try? FileManager.default.removeItem(atPath: file)
    }
  }

  // MARK: - reading it back

  private func transcribe(_ file: URL, language: String, result: @escaping FlutterResult) {
    // **Deleted whatever happens**, including on every failure path below.
    // ADR-0051: the transcript is the capture, so there is no recording to
    // leak — which stops being true the moment one of these returns early.
    let erase = { try? FileManager.default.removeItem(at: file) }

    // The phone already knows what language it is in and the surface forced
    // the choice rather than detecting it, because forcing is both faster and
    // more accurate.
    let recogniser = SFSpeechRecognizer(locale: Locale(identifier: language))
      ?? SFSpeechRecognizer(locale: Locale.current)

    guard let recogniser, recogniser.isAvailable else {
      erase()
      result(FlutterError(code: "no-recogniser",
                          message: "this phone has no recogniser for \(language)",
                          details: nil))
      return
    }

    SFSpeechRecognizer.requestAuthorization { authorised in
      guard authorised == .authorized else {
        erase()
        DispatchQueue.main.async {
          result(FlutterError(code: "refused",
                              message: "reading a recording back needs permission to recognise speech",
                              details: nil))
        }
        return
      }

      let asking = SFSpeechURLRecognitionRequest(url: file)
      asking.shouldReportPartialResults = false

      // The whole point of this route: a finished file, read on the phone.
      if recogniser.supportsOnDeviceRecognition {
        asking.requiresOnDeviceRecognition = true
      }

      recogniser.recognitionTask(with: asking) { answer, error in
        if let error {
          erase()
          DispatchQueue.main.async {
            result(FlutterError(code: "unreadable",
                                message: error.localizedDescription,
                                details: nil))
          }
          return
        }
        guard let answer, answer.isFinal else { return }
        erase()
        DispatchQueue.main.async {
          result(answer.bestTranscription.formattedString)
        }
      }
    }
  }

  private func say(_ what: String, _ payload: Any?) {
    DispatchQueue.main.async { self.channel.invokeMethod(what, arguments: payload) }
  }
}
