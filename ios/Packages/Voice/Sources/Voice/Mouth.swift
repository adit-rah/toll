/// What makes the sound. `VoiceDevice` is iPhone's.
@MainActor public protocol Mouth: AnyObject {
  /// Takes the speaker, to keep it with the screen locked. False when something else has it, such as
  /// a call.
  func open() -> Bool
  /// Returns when the word has been said, or cut off by `pause` or `close`.
  func say(_ word: String, loudness: Float) async
  /// Whether everyone in the room can hear it, and not only someone with headphones.
  var isAloud: Bool { get }
  /// Quiet while something else has the speaker, and still to be told when it's free.
  func pause()
  /// Quiet at once, and the speaker given up.
  func close()
}
