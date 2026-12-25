import Foundation

/// How it sounds. Loudness is a share of the volume the phone is already at, never more.
public enum Sound {
  static let firstLoudness: Float = 0.4
  static let louderEachWord: Float = 0.1
  static let fullLoudness: Float = 0.8
  /// A share of iPhone's usual speed of speech.
  public static let pace: Float = 0.85
  static let quietBeforeAlarm: TimeInterval = 30
  static let alarmRings: TimeInterval = 600

  static func loudness(of word: Int) -> Float {
    min(fullLoudness, firstLoudness + louderEachWord * Float(word))
  }
}

/// A voice as the phone lists it.
public struct VoiceOnPhone: Sendable, Equatable {
  public enum Quality: Int, Sendable, Comparable {
    case plain, enhanced, premium
    public static func < (one: Quality, other: Quality) -> Bool { one.rawValue < other.rawValue }
  }

  let id: String
  /// Such as "en-GB".
  let language: String
  let quality: Quality
  /// A joke voice, or a copy of the person's own.
  let isOdd: Bool

  public init(id: String, language: String, quality: Quality, isOdd: Bool) {
    self.id = id
    self.language = language
    self.quality = quality
    self.isOdd = isOdd
  }

  /// The words are English, so the best English voice the phone holds, in their own accent if it's
  /// as good. Nil when none is better than the plain one.
  public static func best(of voices: [VoiceOnPhone], theirs: String) -> String? {
    voices
      .filter { $0.language.hasPrefix("en") && $0.quality > .plain && !$0.isOdd }
      .max { one, other in
        (one.quality.rawValue, one.language == theirs ? 1 : 0, other.id)
          < (other.quality.rawValue, other.language == theirs ? 1 : 0, one.id)
      }?.id
  }
}
