import Promises

/// Every number someone might want to change, each named. Sizes are in points on a 390 wide screen.
enum Tuning {
  // The light
  /// How long before the lock the light starts to sink.
  static let descentMinutes = 370.0
  /// Above 1, it hangs high for most of the evening and sinks faster at the end.
  static let descentCurve = 2.4
  static let lightHeightPerWidth = 2.05
  static let lightCorner = 0.17
  static let glowReach = 4.6

  // Stand-in times, for a picture when nothing is set to lock
  static let usualLock = TimeOfDay(23, 0)
  static let usualUnlock = TimeOfDay(7, 0)

  // The sky by the hour
  static let lastMinutes = 10.0
  /// How far sky and land move from late to locked in the last minutes.
  static let lastShift = 0.55
  /// The evening colors turn into the late ones between these many minutes before the lock.
  static let lateFrom = 150.0
  static let lateTo = 90.0
  /// With no lock coming, by the clock.
  static let lateByClockFrom = 21.0 * 60
  static let lateByClockTo = 22.5 * 60
  /// A lock this close makes the hours after midnight still its evening.
  static let approachingMinutes = 8.0 * 60
  static let dawnFrom = 3.5 * 60
  static let dawnFull = 4.5 * 60
  static let dayFrom = 9.5 * 60
  static let dayFull = 10.5 * 60
  /// The sun's height, in degrees, between which day turns into evening.
  static let eveningSunHigh = 10.0
  static let eveningSunLow = 0.0

  // Lit windows: the share that's lit
  static let lightsInEvening = 0.42
  static let lightsLate = 0.2

  // The living thing
  static let smokePuffs = 16
  static let smokeSeconds = 12.0
  static let framesPerSecond = 15.0

  // The sky after the lock
  static let moonSize = 0.03
  static let highestStar = 78.0
  static let lowestStar = 3.0
  static let faintStarsPer = 4200.0
  /// The moon is drawn only if it gets this high between lock and unlock, in degrees.
  static let moonSeenAbove = 5.0

  // The land the words and buttons sit on
  static let groundBelowHorizon = 40.0
  static let groundFade = 90.0
  static let grain = 0.07

  /// The least contrast between words and what's behind them.
  static let contrast = 4.5
  static let wordsLight = "#f3f6ff"
  static let wordsDark = "#141a33"
  static let wordsLocked = "#d5dcf2"
}
