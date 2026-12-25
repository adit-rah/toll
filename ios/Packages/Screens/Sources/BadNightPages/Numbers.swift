enum Numbers {
  /// Under this, the driving warning is on every page.
  static let shortNightMinutes = 300

  // Today's times, in minutes after they usually wake up.
  static let outside = 120
  static let hardestTask = 180
  static let lastCoffee = 360
  static let nap = 380
  static let napMinutes = 20
  /// Nobody is taken to have slept within these minutes of saying "Badly", however far they've flown.
  static let awakeAtLeast = 16 * 60
  /// How long after the next usual wake-up they may still not have slept, or not have said.
  static let morningAfter = 5 * 60
  /// Someone who wakes up later than this has no afternoon to nap in.
  static let napIfAwakeBy = 12 * 60
}
