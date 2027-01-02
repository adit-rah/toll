import Promises

/// Every number someone might want to change, each named. Sizes are in points on a 390 wide screen.
enum Tuning {
  /// What played the light going down or coming up fades off the page's own picture, in seconds.
  static let playedFades = 0.25
  /// Tilting: the points each depth slides, more the nearer it is, the lean of gravity that's a full tilt, and the
  /// seconds in which a new way of holding the phone becomes still.
  static let tiltClouds = (far: 0.5, near: 2.0)
  static let tiltFar = 3.0
  static let tiltNear = 5.0
  static let fullTilt = 0.3
  static let tiltSettle = 1.5
  static let tiltReadsPerSecond = 30.0
  /// It gives way softly, over so many seconds, and steps smaller than this aren't drawn.
  static let tiltSoftens = 0.12
  static let tiltStep = 0.02

  // The light. Minutes, and how many heights of itself it has gone behind the skyline by then.
  static let sets = [(175.0, -0.62), (80, 0.12), (25, 0.55), (0, 1)]
  static let rises = [(0.0, 1.0), (8, 0.30), (30, -0.42)]
  static let riseMinutes = 30.0
  /// By day it starts to cross this long after the unlock, late enough that a different unlock time
  /// tomorrow doesn't move it.
  static let crossesFrom = 180.0
  /// In the last minutes its color warms. In the first it cools, as the air fills with it.
  static let lastColorMinutes = 25.0
  static let firstMinutes = 8.0
  static let lightWidth = 36.0
  static let lightHeightPerWidth = 2.05
  static let lightCorner = 0.17
  static let glowReach = 4.6
  /// How far down a friend's light hangs, whatever the hour is.
  static let friendsLight = 0.3
  /// The colors of its glow and its face: in the evening, in the free time after it, near the lock,
  /// and by daylight. Then the face as it goes, and as it comes.
  static let glows = [
    "eve": "#ffe3cb", "free": "#ffdcb4", "late": "#ffc48c", "dawn": "#ffdca8", "day": "#fff0d4",
  ]
  static let faces = [
    "eve": "#fffaf3", "free": "#fff3e2", "late": "#ffe0b6", "dawn": "#fff8ea", "day": "#fffdf8",
  ]
  static let lastFace = "#ffc892"
  static let firstFace = "#ffd6a0"
  /// How strongly it warms the air, and how far from evening to late the free time is.
  static let airs = ["eve": 0.30, "free": 0.40, "late": 0.62, "dawn": 0.46, "day": 0.2]
  static let free = 0.7
  static let lowAir = "#ff9d5c"
  /// What's left of the air through the night, and the color of the moon's.
  static let nightAir = 0.20
  static let nightGlow = "#ffe3cb"

  /// No lit thing this close to words or a button.
  static let clearMargin = 4.0
  /// The least between a light and the end of words it sits beside.
  static let besideWords = 8.0
  /// Nothing small falls or shines this near the words, and it goes over this many points.
  static let quietAbove = 20.0
  static let quietBelow = 12.0
  static let quietEdge = 24.0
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
  /// The small lights go out over these minutes before the lock.
  static let lastMinutes = 10.0
  /// Sky and land start for the locked colors this long before the lock, and get this far.
  static let shiftMinutes = 6.0
  static let lastShift = 6.0 / 14
  /// The evening colors turn into the late ones between these many minutes before the lock.
  static let lateFrom = 160.0
  static let lateTo = 45.0
  /// By the clock, whether or not a lock is coming.
  static let lateByClockFrom = 21.0 * 60
  static let lateByClockTo = 22.5 * 60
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
  /// By day the same windows are dark panes.
  static let panesByDay = 0.42
  // On a street, and which doors are lit: every third, then every fifth
  static let streetInEvening = 0.62
  static let streetInEveningSmall = 0.30
  static let streetLate = 0.10

  // The living thing
  static let smokePuffs = 20
  static let smokeSeconds = 11.0
  /// How far it's blown, how high it climbs and how large a puff gets, in points.
  static let smokeLean = 38.0
  static let smokeRise = 84.0
  static let smokePuff = 11.5
  static let smokeStrength = 0.62
  static let framesPerSecond = 15.0

  // What crosses the sky
  /// So many points over the land something is as near as it gets.
  static let nearHeight = 260.0
  /// The sky between two clouds of one lane.
  /// How much of the light is seen through a cloud, so it's dimmed a little and never cut.
  static let lightThrough = 0.6
  /// How much is left of a cloud that passes words: its edge mustn't be as clear as they are.
  static let cloudBehindWords = 0.5
  static let cloudGap = 290.0
  static let cloudHaze = 0.5
  static let cloudFar = 0.55
  static let cloudMiddle = 0.66
  /// The nearest pass behind words, so more of the sky shows through them.
  static let cloudNear = 0.55
  static let nearGoesLate = 0.7
  /// Minutes pass between two birds: in each of these turns one comes, at a second of its own.
  static let birdTurn = 220.0
  static let birdFrames = 30.0
  /// The least between the words and a bird's middle.
  static let birdClear = 12.0

  // The sky after the lock
  static let moonSize = 0.03
  /// How far the moon keeps from the words in the small widget.
  static let smallClear = 10.0
  static let highestStar = 78.0
  /// The fewest points a degree of the real sky takes on a page.
  static let starSpread = 1.5
  static let lowestStar = 3.0
  static let faintStarsPer = 4200.0
  /// The moon is drawn only if it gets this high between lock and unlock, in degrees.
  static let moonSeenAbove = 5.0

  // Where a view stands on a page, in points from where the land's first word begins
  /// With a near house, when there's this much room above it.
  static let landAbove = 144.0
  static let roomForHouse = 215.0
  static let landAboveNoHouse = 66.0
  /// On the home screen the line the light sets behind stands still. With no room for a house it's
  /// lower, and the horizon stays this far above the first word.
  static let homeRoomForHouse = 270.0
  static let homeLineNoHouse = 137.0
  static let homeLeastLand = 48.0
  /// How high a view may reach above its line there.
  static let homeReach = 110.0
  /// The land turns into the page's ground, from here and over this many points.
  static let homeFadeAbove = 47.0
  static let fadeBelowHouse = 84.0
  static let fade = 40.0
  static let fadeNoHouse = 44.0
  /// The top of a page with nothing in its sky.
  static let skyTop = 64.0

  // The ground under the words, dark enough for the quietest ones on the lightest thing there
  static let groundContrast = 4.62
  static let groundDark = "#0b0f22"
  static let quietWords = [
    "eve": "#b9b6d2", "late": "#aeb0cd", "lock": "#a9b0c8", "dawn": "#e1e5f3", "day": "#e1e5f3",
  ]
  static let barShare = 0.09
  static let blockShare = 0.10
  static let blockShareByDay = 0.15

  // The sky's four colors, and how far down the second may go so words can be read above it
  static let skySecond = 0.42
  static let skySecondLowest = 0.8
  static let skyThird = 0.62
  static let skyContrast = 5.1
  static let grain = 0.07

  /// The least contrast between words and what's behind them.
  static let contrast = 4.5
  static let wordsLight = "#f3f6ff"
  static let wordsDark = "#141a33"
  static let wordsLocked = "#d5dcf2"
}
