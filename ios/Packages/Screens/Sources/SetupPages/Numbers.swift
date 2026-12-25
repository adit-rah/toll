import Promises

enum Numbers {
  static let steps = 8

  /// The plan counts the lock back from sleep, or from getting into bed, by this much. A page says so
  /// before the plan has the times, and a test holds the two together.
  static let lockBefore = 30
  static let easyLockBefore = 15
  /// The plan locks a weekend at most this much later. The same test holds this one too.
  static let weekendLaterMost = 60
  /// Into bed longer than this before sleep, and they may lie awake.
  static let lyingAwake = 30
  /// A lock that starts in these is asked about first. The plan takes none without an answer.
  static let dayLock = TimeOfDay(6)..<TimeOfDay(18)

  static let step = 5
  /// What the lock can hold, with room for a later Friday: it stops at 14 hours.
  static let sleepMinutes = 180...750

  /// So many nights can each have their own lock time. iPhone keeps no more, and a test holds this to
  /// the lock's own number.
  static let lockPatterns = 3

  static let asleep = TimeOfDay(23, 30)
  static let awake = TimeOfDay(7)
  static let weekendAsleepLater = 60
  static let weekendAwakeLater = 120

  /// With less than this until the morning, only the next night is offered.
  static let lockNowNeeds = 180
}
