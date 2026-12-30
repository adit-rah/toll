#if os(iOS)
  import AVFoundation
  import Foundation
  import Speech

  /// Listens until it's told to stop, or for two minutes at most. The sound goes to iPhone's own
  /// recognizer on the phone and nowhere else, and none of it is written down.
  @MainActor
  public final class PhoneEars {
    private static let longest = Duration.seconds(120)

    /// Made when someone first speaks: it takes a while, and the app is made at every opening.
    private lazy var engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var limit: Task<Void, Never>?
    private var words = ""
    private var finished: CheckedContinuation<Void, Never>?
    private var isDone = false
    private let once = OneStop()

    public init() {}

    /// Nil until they've been asked.
    public nonisolated static var microphoneAllowed: Bool? {
      switch AVAudioApplication.shared.recordPermission {
      case .granted: true
      case .denied: false
      default: nil
      }
    }

    public nonisolated static var speechAllowed: Bool? {
      switch SFSpeechRecognizer.authorizationStatus() {
      case .authorized: true
      case .denied, .restricted: false
      default: nil
      }
    }

    public static func askForMicrophone() async -> Bool {
      await AVAudioApplication.requestRecordPermission()
    }

    /// iPhone answers on a thread of its own, so this must not be tied to the main one.
    public nonisolated static func askForSpeech() async -> Bool {
      await withCheckedContinuation { done in
        SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0 == .authorized) }
      }
    }

    /// False if this iPhone can't do it on its own, or the microphone won't start.
    public func start() -> Bool {
      stopHearing()
      guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable,
        recognizer.supportsOnDeviceRecognition
      else { return false }
      let request = SFSpeechAudioBufferRecognitionRequest()
      request.requiresOnDeviceRecognition = true
      request.addsPunctuation = true
      request.shouldReportPartialResults = true
      words = ""
      isDone = false
      let audio = AVAudioSession.sharedInstance()
      do {
        try audio.setCategory(.record, mode: .measurement, options: .duckOthers)
        try audio.setActive(true)
        let input = engine.inputNode
        Self.feed(request, from: input)
        engine.prepare()
        try engine.start()
      } catch {
        stopHearing()
        return false
      }
      self.request = request
      task = recognizer.recognitionTask(with: request) { [weak self] result, error in
        let heard = result?.bestTranscription.formattedString
        let ended = result?.isFinal == true || error != nil
        Task { @MainActor in self?.take(heard, ended: ended) }
      }
      limit = Task { [weak self] in
        try? await Task.sleep(for: Self.longest)
        if !Task.isCancelled { self?.stopMicrophone() }
      }
      return true
    }

    /// Everything heard since `start`.
    public func stop() async -> String {
      await once.stop { await self.finish() }
    }

    private func finish() async -> String {
      stopMicrophone()
      if request != nil, !isDone {
        await withCheckedContinuation { finished = $0 }
      }
      let heard = words
      stopHearing()
      return heard
    }

    /// The sound arrives on its own thread.
    private nonisolated static func feed(
      _ request: SFSpeechAudioBufferRecognitionRequest, from input: AVAudioInputNode
    ) {
      input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) {
        buffer, _ in request.append(buffer)
      }
    }

    private func take(_ heard: String?, ended: Bool) {
      if let heard, !heard.isEmpty { words = heard }
      if ended { done() }
    }

    private func done() {
      isDone = true
      finished?.resume()
      finished = nil
    }

    private func stopMicrophone() {
      guard engine.isRunning else { return }
      engine.inputNode.removeTap(onBus: 0)
      engine.stop()
      request?.endAudio()
      // A recognizer that never says it has finished mustn't leave them waiting.
      Task { [weak self] in
        try? await Task.sleep(for: .seconds(3))
        self?.done()
      }
    }

    private func stopHearing() {
      stopMicrophone()
      limit?.cancel()
      task?.cancel()
      done()
      request = nil
      task = nil
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
  }
#endif
