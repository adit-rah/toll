#if os(iOS)
  import AVFoundation
  import Foundation
  import Voice

  /// Apple's speech, from voices already on the phone. It plays with the mute switch on and never
  /// sets the volume.
  @MainActor final class PhoneMouth: NSObject, Mouth, AVSpeechSynthesizerDelegate {
    /// The headphones went, so it would come out loud, or iPhone's sound was reset.
    var cut: () -> Void = {}
    /// Something else wants the speaker: a call, a timer, Siri.
    var taken: () -> Void = {}
    /// It's done with it, and whether iPhone says the voice may go on.
    var free: (Bool) -> Void = { _ in }

    private var session: AVAudioSession { .sharedInstance() }
    /// Made with the first word: it takes a while, and the app is made at every opening.
    private lazy var speech: AVSpeechSynthesizer = {
      let speech = AVSpeechSynthesizer()
      speech.delegate = self
      return speech
    }()
    /// iPhone stops an app that goes silent with the screen locked, and the words are far apart.
    private var silence: AVAudioPlayer?
    private var saying: (id: ObjectIdentifier, done: CheckedContinuation<Void, Never>)?

    override init() {
      super.init()
      let centre = NotificationCenter.default
      centre.addObserver(
        self, selector: #selector(interrupted), name: AVAudioSession.interruptionNotification,
        object: nil)
      centre.addObserver(
        self, selector: #selector(routeChanged), name: AVAudioSession.routeChangeNotification,
        object: nil)
      centre.addObserver(
        self, selector: #selector(reset), name: AVAudioSession.mediaServicesWereResetNotification,
        object: nil)
    }

    func open() -> Bool {
      do {
        try session.setCategory(.playback, mode: .spokenAudio)
        try session.setActive(true)
        let player = try AVAudioPlayer(data: Self.oneSilentSecond)
        player.numberOfLoops = -1
        silence = player
        return player.play()
      } catch {
        close()
        return false
      }
    }

    func say(_ word: String, loudness: Float) async {
      let utterance = AVSpeechUtterance(string: word)
      utterance.voice = Self.voice()
      utterance.volume = loudness
      utterance.rate = AVSpeechUtteranceDefaultSpeechRate * Sound.pace
      await withCheckedContinuation { done in
        saying = (ObjectIdentifier(utterance), done)
        speech.speak(utterance)
      }
    }

    var isAloud: Bool {
      session.currentRoute.outputs.contains { $0.portType == .builtInSpeaker }
    }

    func pause() {
      speech.stopSpeaking(at: .immediate)
      silence?.stop()
      silence = nil
      if let id = saying?.id { finished(id) }
    }

    func close() {
      pause()
      // What was playing before isn't told to carry on: it would wake someone who had dozed off.
      try? session.setActive(false)
    }

    private func finished(_ id: ObjectIdentifier) {
      guard saying?.id == id else { return }
      let done = saying?.done
      saying = nil
      done?.resume()
    }

    nonisolated func speechSynthesizer(
      _ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance
    ) {
      let id = ObjectIdentifier(utterance)
      Task { @MainActor in self.finished(id) }
    }

    nonisolated func speechSynthesizer(
      _ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance
    ) {
      let id = ObjectIdentifier(utterance)
      Task { @MainActor in self.finished(id) }
    }

    // iPhone posts these from other threads.
    @objc nonisolated private func interrupted(_ note: Notification) {
      func value(_ key: String) -> UInt? { note.userInfo?[key] as? UInt }
      guard
        let type = value(AVAudioSessionInterruptionTypeKey)
          .flatMap(AVAudioSession.InterruptionType.init(rawValue:))
      else { return }
      if type == .ended {
        let options = AVAudioSession.InterruptionOptions(
          rawValue: value(AVAudioSessionInterruptionOptionKey) ?? 0)
        let mayGoOn = options.contains(.shouldResume)
        Task { @MainActor in self.free(mayGoOn) }
      } else if value(AVAudioSessionInterruptionReasonKey)
        == AVAudioSession.InterruptionReason.routeDisconnected.rawValue
      {
        Task { @MainActor in self.cut() }
      } else {
        Task { @MainActor in self.taken() }
      }
    }

    @objc nonisolated private func routeChanged(_ note: Notification) {
      let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
      guard reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
      Task { @MainActor in self.cut() }
    }

    @objc nonisolated private func reset() {
      Task { @MainActor in self.cut() }
    }

    private static func voice() -> AVSpeechSynthesisVoice? {
      let listed = AVSpeechSynthesisVoice.speechVoices().map { voice in
        VoiceOnPhone(
          id: voice.identifier, language: voice.language,
          quality: voice.quality == .premium
            ? .premium : voice.quality == .enhanced ? .enhanced : .plain,
          isOdd: !voice.voiceTraits.isDisjoint(with: [.isNoveltyVoice, .isPersonalVoice]))
      }
      let theirs = AVSpeechSynthesisVoice.currentLanguageCode()
      return VoiceOnPhone.best(of: listed, theirs: theirs)
        .flatMap(AVSpeechSynthesisVoice.init(identifier:))
        ?? AVSpeechSynthesisVoice(language: theirs.hasPrefix("en") ? theirs : "en-US")
    }

    /// A sound file of nothing: 8,000 samples a second, 16 bits, one channel.
    private static let oneSilentSecond: Data = {
      let samples = 8000
      func number<N: FixedWidthInteger>(_ n: N) -> Data {
        withUnsafeBytes(of: n.littleEndian) { Data($0) }
      }
      var file = Data("RIFF".utf8) + number(UInt32(36 + samples * 2)) + Data("WAVEfmt ".utf8)
      file += number(UInt32(16)) + number(UInt16(1)) + number(UInt16(1))
      file += number(UInt32(samples)) + number(UInt32(samples * 2))
      file += number(UInt16(2)) + number(UInt16(16))
      file += Data("data".utf8) + number(UInt32(samples * 2)) + Data(count: samples * 2)
      return file
    }()
  }
#endif
