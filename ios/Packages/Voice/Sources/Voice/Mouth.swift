/// What makes the sound. `VoiceDevice` is iPhone's.
@MainActor public protocol Mouth: AnyObject {
  /// Takes the speaker, to keep it with the screen locked. False when something else has it, such as
  /// a call.
  func open() -> Bool
  /// Returns when the word has been said, or cut off by `close`.
  func say(_ word: String, loudness: Float) async
  /// Quiet at once, and the speaker given up.
  func close()
}
