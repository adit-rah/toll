/// Every adjustable number of these pages.
enum Numbers {
  /// "Lock apps now" is offered from this long before the lock.
  static let earliestLockSeconds = 6.0 * 3600
  static let longestLockSeconds = 14.0 * 3600
  /// A lock that starts between these hours asks about sleeping in the day first.
  static let dayLockHours = 6..<18
  static let laterChoices = [10, 30]
  /// The lock's own limit on locking later. Read it from `Promises` once it's written there.
  static let latestLaterMinutes = 120
  static let timeStepMinutes = 5
  /// A second tap this soon after a lock was sent is the same tap.
  static let resendSeconds = 10.0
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
}
