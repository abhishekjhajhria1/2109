import AVFoundation
import Flutter
import Speech

/// A sentence dictated rather than typed (`constellation/voice`), on iOS.
///
/// The twin of `Speech.kt`, and the near half of the perception boundary
/// (ADR-0027): this file produces **words and nothing else**. Every decision
/// about what the words mean — which concept they touch, whether they are a
/// note or a card, what to do next — belongs to the Rust core and happens
/// there. If you find yourself writing an `if` about the transcript in this
/// file, it belongs in `brain-core`.
///
/// ## On-device where the phone can
///
/// `supportsOnDeviceRecognition` is the honest version of Android's
/// `createOnDeviceSpeechRecognizer`: where it is true the audio never leaves
/// the phone, and `requiresOnDeviceRecognition` makes that a guarantee rather
/// than a preference. Where it is false the request goes to Apple's servers,
/// and the surface says so rather than implying otherwise — the same posture
/// the Android file takes about `EXTRA_PREFER_OFFLINE`.
///
/// ## Two permissions, one press
///
/// Dictation needs both speech recognition **and** the microphone, and they
/// are separate grants with separate dialogs. Both are asked for at the moment
/// the button is pressed and never at launch: a microphone permission
/// requested by an app you have not yet asked to listen is one most people
/// refuse, and rightly.
///
/// ## The audio is never kept
///
/// There is no file. The engine's buffers go straight into the request and are
/// discarded; the transcript is the capture (ADR-0051), so there is no
/// recording to leak, to sync, or to have to explain. The room-scale twin — a
/// lecture recorded with the phone face down — is `Ears.swift`, which has to
/// write one down briefly and deletes it the moment the words exist.
final class Voice {

  private let channel: FlutterMethodChannel

  private var recogniser: SFSpeechRecognizer?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private let engine = AVAudioEngine()

  /// The last thing the recogniser said, kept because a recogniser that times
  /// out on the tail of a real sentence sends an empty final result — and
  /// taking that would throw away words the reader watched arrive.
  private var heard = ""

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "available":
      // A locale with no recogniser is a real state, and the surface draws the
      // absence rather than a button that does nothing.
      let here = SFSpeechRecognizer(locale: Locale.current)
      result(here?.isAvailable == true)

    case "start":
      let bias = (call.arguments as? [String: Any])?["bias"] as? [String] ?? []
      begin(bias: bias, result: result)

    case "stop":
      // Ends the audio and lets the recogniser finish its sentence. The final
      // answer arrives on the channel, not here.
      if engine.isRunning {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
      }
      request?.endAudio()
      say("ended", nil)
      result(nil)

    case "cancel":
      tearDown()
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - starting

  private func begin(bias: [String], result: @escaping FlutterResult) {
    heard = ""

    // Both grants, in sequence, so the reader answers one run of dialogs
    // rather than being interrupted again a second later.
    SFSpeechRecognizer.requestAuthorization { [weak self] speech in
      guard let self else { return }
      guard speech == .authorized else {
        DispatchQueue.main.async {
          self.say("refused", nil)
          result("failed")
        }
        return
      }

      self.askForMicrophone { allowed in
        DispatchQueue.main.async {
          guard allowed else {
            self.say("refused", nil)
            result("failed")
            return
          }
          self.say("granted", nil)
          result(self.listen(bias: bias) ? "listening" : "failed")
        }
      }
    }
  }

  /// The microphone grant, under whichever name this OS calls it.
  ///
  /// `AVAudioApplication` is iOS 17's home for this; `AVAudioSession`'s own
  /// `requestRecordPermission` is deprecated there and is still the only route
  /// below it. Both are kept because this app's floor is not iOS 17.
  private func askForMicrophone(_ then: @escaping (Bool) -> Void) {
    if #available(iOS 17.0, *) {
      AVAudioApplication.requestRecordPermission(completionHandler: then)
    } else {
      AVAudioSession.sharedInstance().requestRecordPermission(then)
    }
  }

  private func listen(bias: [String]) -> Bool {
    let here = SFSpeechRecognizer(locale: Locale.current)
    guard let here, here.isAvailable else {
      say("failed", "this phone has no recogniser for your language")
      return false
    }
    recogniser = here

    let asking = SFSpeechAudioBufferRecognitionRequest()
    asking.shouldReportPartialResults = true

    // **On device, where the phone can.** Where it cannot, the request goes to
    // Apple and the surface says so; it is never silently either one.
    if here.supportsOnDeviceRecognition {
      asking.requiresOnDeviceRecognition = true
    }

    // A hint, not a vocabulary. This is the one cheap thing that makes
    // *Thevenin* and *conditional probability* come back as themselves rather
    // than as something ordinary. Capped, because a long list slows the
    // recogniser down and the tail of a syllabus is not what is being said.
    if !bias.isEmpty {
      asking.contextualStrings = Array(bias.prefix(100))
    }
    request = asking

    do {
      let session = AVAudioSession.sharedInstance()
      // `.measurement` turns off the processing meant for voice calls, which
      // is the wrong shape for a person speaking a technical term close to the
      // phone. `.duckOthers` quiets a podcast instead of stopping it.
      try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
      try session.setActive(true, options: .notifyOthersOnDeactivation)
    } catch {
      say("failed", "the microphone could not be opened")
      return false
    }

    task = here.recognitionTask(with: asking) { [weak self] answer, error in
      guard let self else { return }

      if let answer {
        let text = answer.bestTranscription.formattedString
        if !text.isEmpty { self.heard = text }
        if answer.isFinal {
          self.say("said", self.heard)
          self.tearDown()
          return
        }
        self.say("partial", text)
      }

      if error != nil {
        // An empty result after words have arrived is a timeout on the tail of
        // a real sentence. Hand back what was heard; `speech.dart` knows the
        // difference and keeps it.
        self.say(self.heard.isEmpty ? "failed" : "said",
                 self.heard.isEmpty ? "the recogniser stopped" : self.heard)
        self.tearDown()
      }
    }

    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    input.installTap(onBus: 0, bufferSize: 1_024, format: format) { [weak self] buffer, _ in
      self?.request?.append(buffer)
      self?.meter(buffer)
    }

    engine.prepare()
    do {
      try engine.start()
    } catch {
      say("failed", "the microphone could not be opened")
      tearDown()
      return false
    }

    say("listening", nil)
    return true
  }

  // MARK: - something on screen that moves

  /// Loudness as a small number, roughly 0 to 10.
  ///
  /// Root-mean-square in decibels, floored at -50 dB — below that is a quiet
  /// room rather than a quiet voice, and a meter that twitched at room noise
  /// would be telling the reader something untrue about whether they are being
  /// heard.
  private func meter(_ buffer: AVAudioPCMBuffer) {
    guard let samples = buffer.floatChannelData?[0] else { return }
    let count = Int(buffer.frameLength)
    guard count > 0 else { return }

    var sum: Float = 0
    for i in 0..<count { sum += samples[i] * samples[i] }
    let rms = sqrt(sum / Float(count))
    let db = 20 * log10(max(rms, 0.000_001))

    let level = max(0, min(10, Int(((db + 50) / 50) * 10)))
    DispatchQueue.main.async { self.channel.invokeMethod("level", arguments: level) }
  }

  // MARK: - stopping

  private func tearDown() {
    if engine.isRunning {
      engine.stop()
      engine.inputNode.removeTap(onBus: 0)
    }
    request?.endAudio()
    task?.cancel()
    task = nil
    request = nil
    recogniser = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  /// Every message to Dart goes through here, on the main thread, because a
  /// `FlutterMethodChannel` touched from a recogniser's callback queue is a
  /// crash that reproduces once a week and never in a debugger.
  private func say(_ what: String, _ payload: Any?) {
    DispatchQueue.main.async { self.channel.invokeMethod(what, arguments: payload) }
  }
}
