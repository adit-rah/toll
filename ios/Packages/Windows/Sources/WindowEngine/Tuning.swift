import Promises

/// Every number someone might want to change, each named. Sizes are in points on a 390 wide screen.
enum Tuning {
  /// The moments, in seconds.
  static let setSeconds = 0.9
  static let riseSeconds = 1.2
  /// Tilting: the points the light and the far land slide, the lean of gravity that's a full tilt,
  /// and the seconds in which a new way of holding the phone becomes still.
  static let tiltLight = 6.0
  static let tiltFar = 3.0
  static let fullTilt = 0.3
  static let tiltSettle = 1.5
  static let tiltReadsPerSecond = 30.0

  // The light
  /// How long before the lock the light starts to sink.
  static let descentMinutes = 370.0
  /// Above 1, it hangs high for most of the evening and sinks faster at the end.
  static let descentCurve = 2.4
  static let lightHeightPerWidth = 2.05
  static let lightCorner = 0.17
  static let glowReach = 4.6

  /// How much of its height the light needs for its way down. With less, the land is drawn smaller.
  static let leastPath = 0.75
  /// The sizes the land is tried at, largest first, until the light has its way down.
  static let landSizes = [1, 0.8, 0.64, 0.5, 0.4, 0.3, 0.2]
  /// With no way down at all, the light stands still and dims to this at the lock.
  static let dimmest = 0.3

  /// Land pressed down to stay under words keeps at least this share of its height.
  static let leastFit = 0.1
  /// No lit thing this close to words or a button.
  static let clearMargin = 4.0
  /// The least between a light and the end of words it sits beside.
  static let besideWords = 8.0
  /// The ground behind buttons comes up over this many points, and is solid this far above them.
  static let groundRise = 14.0
  static let groundAbove = 4.0
  /// Runs this long of one color are drawn as one shape for each strength, this far apart.
  static let worthJoining = 8
  static let speck = 4.0
  /// The shade behind words ends softly over this many points.
  static let shadeFade = 30.0
  static let strengthStep = 0.03

  // Land: no slot of sky narrower than this, if it's deeper than that
  static let leastSlot = 4.0
  static let slotDepth = 3.0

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
  /// By the clock, whether or not a lock is coming.
  static let lateByClockFrom = 21.0 * 60
  static let lateByClockTo = 22.5 * 60
  /// The sky settles into the locked colors over this long after the lock, and comes out of them
  /// over this long after the unlock.
  static let settleMinutes = 6.0
  static let wakeMinutes = 30.0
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
