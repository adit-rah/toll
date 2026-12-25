/// Every adjustable number in the kit.
enum Numbers {
  static let stepsPrinted = 20
  static let longestLockMinutes = 14 * 60
  /// A lock may be this late to unlock: the time it takes iPhone to run it.
  static let unlockMayTake = 120.0
  /// Nothing goes to a friend before this hour, by the sender's clock, from midnight.
  static let quietUntilHour = 5

  // Limits on reaching someone.
  static let fromTheAppByDay = 1
  static let fromTheAppByNight = 1
  static let fromFriendsAnEvening = 3
  /// How long before the lock a reminder already counts as the night's.
  static let nightBeginsBeforeLock = 3600.0

  // The made-up world, as chances out of 1,000 on any one day.
  static let restart = 50
  static let deadBattery = 30
  static let travel = 20
  static let accessOff = 20
  static let lateWake = 150
  static let twoTaps = 80

  // The page walk.
  static let statesKeptPerPage = 60
  static let nightsCompared = 14
  static let mostChoicesAtNight = 3
  static let mostButtonsAtNight = 4
}
