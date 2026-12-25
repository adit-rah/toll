import Foundation

/// Every number the reading can be tuned by.
public enum Numbers {
  /// How far back Health is read, as far as the plan keeps nights.
  public static let keptDays = 90

  /// Stretches this close are one sleep.
  static let joinAlways: TimeInterval = 60 * 60
  /// Further apart, two stretches are one broken night only when both are long themselves, so a
  /// doze in the evening doesn't become the time someone fell asleep.
  static let joinHalves: TimeInterval = 3 * 60 * 60
  static let half: TimeInterval = 90 * 60

  static let shortestNight: TimeInterval = 3 * 60 * 60
  static let longestNight: TimeInterval = 14 * 60 * 60
  /// Longer than this in one stretch is a fault in whatever wrote it.
  static let longestStretch: TimeInterval = 16 * 60 * 60

  /// A sleep begun in these hours is a nap unless it's long. Someone who sleeps by day begins in the
  /// morning, or sleeps long enough to count.
  static let afternoon = 12..<18
  static let afternoonNight: TimeInterval = 5 * 60 * 60

  /// A watch is believed over a longer record when it covers this much of it. Less is a watch that
  /// ran out of charge.
  static let watchCovers = 0.75
}
