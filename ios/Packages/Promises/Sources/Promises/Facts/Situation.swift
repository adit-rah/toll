import Foundation

/// What about someone's life changes what may be said to them. The safety check reads it; a message
/// never does. More than one can hold.
public struct Situation: OptionSet, Codable, Sendable, Hashable {
  public let rawValue: Int
  public init(rawValue: Int) { self.rawValue = rawValue }

  /// The lock and nothing else. Nobody has to say why.
  public static let justTheLock = Situation(rawValue: 1 << 0)
  public static let troubleSleeping = Situation(rawValue: 1 << 1)
  /// One question covers four conditions, and only "yes, one of these" is kept.
  public static let healthCaution = Situation(rawValue: 1 << 2)
  public static let newBaby = Situation(rawValue: 1 << 3)
  public static let hardTime = Situation(rawValue: 1 << 4)
  public static let ill = Situation(rawValue: 1 << 5)
  public static let away = Situation(rawValue: 1 << 6)
  public static let shifts = Situation(rawValue: 1 << 7)
  /// Last night was under 5 hours. It ends that evening.
  public static let veryShortNight = Situation(rawValue: 1 << 8)
  /// A lasting offer waits while one of these holds.
  public static let somethingBig = Situation(rawValue: 1 << 9)
  public static let ramadan = Situation(rawValue: 1 << 10)
}

extension Situation {
  /// In these, no sentence has a sleep time in it.
  public static let noSleepTimes: Situation = [
    .justTheLock, .troubleSleeping, .healthCaution, .newBaby, .shifts,
  ]

  /// When it can't be known what was answered, every careful answer is taken as yes. Never "none".
  public static let notKnown: Situation = [.justTheLock, .healthCaution, .troubleSleeping]
}
