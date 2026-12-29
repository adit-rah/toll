import Foundation

/// Every number the plan can be tuned by. All in minutes or nights unless it says otherwise.
enum Numbers {
  // Usual times.
  static let window = 28
  static let shortWindow = 14
  static let nightsNeeded = 7
  static let weekendNeeded = 3
  static let weeknightsNeeded = 3
  static let weekendSplit = 45
  static let weekendLaterMost = 60
  static let tooSpread = 150
  static let shortestNight = 180
  static let longestNight = 840
  static let keptNights = 90
  static let settledNights = 14
  static let settledMoved = 30

  // Lines, counted back from the lock or on from waking.
  static let lockBeforeSleep = 30
  static let easyLockBeforeSleep = 15
  static let dim = 30
  static let tasks = 20
  static let reminder = 10
  static let freeStarts = 100
  static let freeEnds = 40
  static let coffee = 500
  static let outsideAfterWaking = 30
  static let darkBefore = 7 * 60
  static let dayWakeFrom = 9 * 60
  static let dayWakeUntil = 20 * 60
  static let dayLockFrom = 6 * 60
  static let dayLockUntil = 18 * 60
  static let sayBeforeSleepWithin = 10
  static let setupRounding = 10

  // Moving the night.
  static let step = 15
  static let mostEarlier = 90
  static let shortSleep = 7 * 60
  /// Nights since the plan began, and how much later a weekend wake-up is before it's raised.
  static let secondWeek = 7..<14
  static let lateWeekend = 60
  static let enoughSleep = 7 * 60 + 30
  static let goodNights = 5
  static let checkEvery = 2
  static let followedShare = 0.25
  static let checkNights = 14
  static let secondCheckNights = 21
  static let checkNeeds = 5
  /// Most of 4 weeks, before anyone is said to have slept so much for so long.
  static let fourWeeksNeeds = 20
  static let holdNights = 14
  static let laterBy = 45
  static let laterNeeds = 10
  static let laterRounding = 10
  static let longestLock = 14 * 60
  // Lock to sleep: nights needed, the most error in their middle, and how far from the assumed gap
  // it must be, in minutes and in errors.
  static let gapNights = 28
  static let gapError = 9.0
  static let gapOff = 15
  static let gapErrors = 3.5
  static let gapRounding = 5
  static let patterns = 3
  /// An offer never shortens a night below this, or below what they sleep if that's more.
  static let enoughLocked = 7 * 60
  /// An offered lock is never further than this before the usual one.
  static let mostBeforeUsual = 6 * 60
  static let unlockedOften = 3

  // Waiting.
  static let settling = 7
  /// The longest a busy season can be, how much earlier the writing comes the night before, and how
  /// long after the alarm the second one rings.
  static let bigMostDays = 42
  static let bigTasksEarlier = 30
  static let secondAlarmAfter = 5
  /// A full week has this many days longer than this, from first start to last end.
  static let longDaysInAFullWeek = 3
  static let longDay: TimeInterval = 10 * 3600
  static let ramadanDays = 30
  static let quietAfterMove = 28
  static let keepWaits = 28
  static let wakeUpsShown = 14
  static let morningsAhead = 7
  static let handQuiet = 28
  static let afterSituation = 7
  static let weekendOfferAfter = 21
  static let firstReviewNights = 5
  static let steadyWeeks = 8
  static let skipsBeforeMonthly = 3
  static let steadyMorningsSpread = 60
  /// A wake-up this close to the usual one is near it.
  static let nearWake = 30
  static let veryShortNight = 5 * 60

  // Twelve weeks against the twelve before.
  static let longDays = 84
  static let longWeeks = 9
  static let longWeekdays = 2
  static let longAtLeast = 15
  static let longErrors = 3.1
  static let longMostAlike = 0.8
  /// The weeknights at each end of a month that say what its lock time was.
  static let monthEnds = 5
  static let longShown = 28

  // One night.
  static let earlyUpBefore = 60
  static let earlyAtLeast = 20
  static let earlyMost = 60
  static let lateAfter = 30
  static let lateMost = 180
  static let weekdayLast = 3
  static let weekdayLater = 30
  static let weekdayMost = 60
  static let clockStep = 15
  static let clockNights = 4
}
