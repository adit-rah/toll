import Foundation

/// Every adjustable number of these pages.
enum Numbers {
  /// The shortest lock iPhone can time.
  static let shortestLockSeconds: Double = 15 * 60
  /// A lock this close is worth naming: today or tonight.
  static let soonSeconds: Double = 16 * 3600
  /// "Lock apps now" is offered from this long before the lock.
  static let earliestLockSeconds = 6.0 * 3600
  static let longestLockSeconds = 14.0 * 3600
  /// A lock that starts between these hours asks about sleeping in the day first.
  static let dayLockHours = 6..<18
  static let laterChoices = [10, 30]
  static let timeStepMinutes = 5
  /// A second tap this soon after a lock was sent is the same tap.
  static let resendSeconds = 10.0
  static let monday = 2
  /// Apps drawn on the night's page. The rest are counted.
  static let appSquares = 6
  /// A clock set back puts the first tap ahead of now, and no button may stay grey until the clock has
  /// caught up.
  static func isSameTap(since sent: Date, at now: Date) -> Bool {
    (0..<resendSeconds).contains(now.timeIntervalSince(sent))
  }
  /// A refusal is about the tap just made, so it doesn't outstay it.
  static let refusalSeconds = 60.0
  /// How long after the unlock a late night is still news.
  static let lastNightNewsSeconds = 5.0 * 3600

  // The same as the widget's, which a test walks a day to prove.
  static let shortNightMinutes = 300
  static let morningUntilHour = 11
  static let coffeeFromHour = 11
  static let warningHours = 5.0
  static let warningWithoutTimesHour = 5
  static let goOutsideUntilMinutes = 10
  static let lightFromHour = 7

  /// The shortest time free time can be given more of.
  static let shortestAddMinutes = 10
  static let tasksShown = 3
  /// When yesterday's tasks show, for someone with no times set.
  static let tasksFromHour = 5
}
