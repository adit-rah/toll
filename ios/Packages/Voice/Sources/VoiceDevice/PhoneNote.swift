#if os(iOS)
  import AVFoundation

  /// One short sound, given as the bytes of a sound file. The silent switch stills it.
  @MainActor public final class PhoneNote {
    private var player: AVAudioPlayer?

    public init() {}

    public func play(_ sound: Data) {
      // Music goes on beside it. A session someone else set up is left as it is.
      let session = AVAudioSession.sharedInstance()
      if session.category == .soloAmbient { try? session.setCategory(.ambient) }
      player = try? AVAudioPlayer(data: sound)
      player?.play()
    }
  }
#endif
