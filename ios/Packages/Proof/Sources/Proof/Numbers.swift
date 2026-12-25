/// Every adjustable number in the kit.
enum Numbers {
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
  static let nightsCompared = 30
}
