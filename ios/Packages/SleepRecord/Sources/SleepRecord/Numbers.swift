import Foundation

/// Every number the reading can be tuned by.
public enum Numbers {
  /// How far back Health is read, as far as the plan keeps nights.
  public static let keptDays = 90
  /// As long as "Go outside" asks for.
  static let outsideMinutes = 10.0

  /// Stretches this close are one sleep.
  static let joinAlways: TimeInterval = 60 * 60
  /// Further apart, a later stretch still belongs to a sleep that's `half` long or more when it
  /// begins before `evening`, however short or long it is. A doze in the evening doesn't.
  static let joinBroken: TimeInterval = 3 * 60 * 60
  static let half: TimeInterval = 90 * 60
  static let evening = 18
  /// A sleep begun in these hours is one by day: a shorter stretch after it is still part of it,
  /// at any hour. A longer one begun in the evening is the night, and what came before was a nap.
  static let byDay = 6..<18

  static let shortestNight: TimeInterval = 3 * 60 * 60
  static let longestNight: TimeInterval = 14 * 60 * 60
  /// Longer than this in one stretch is a fault in whatever wrote it.
  static let longestStretch: TimeInterval = 16 * 60 * 60

  /// A sleep begun in these hours is a nap unless it's long. Someone who sleeps by day begins in the
  /// morning, or sleeps long enough to count.
  static let afternoon = 12..<18
  static let afternoonNight: TimeInterval = 5 * 60 * 60

  /// A watch is believed over a longer record when it covers this much of it. Less is a watch that
  /// ran out of charge.
  static let watchCovers = 0.75

  /// From this many nights there's a usual to hold one against, and weekends have their own from
  /// `enoughAlike`.
  static let enoughToJudge = 7
  static let enoughAlike = 4
  /// An end is cut short when it's earlier than the middle one by at least `shortOfUsual` minutes,
  /// and by more than `reach` times as far as their latest ends go the other way: someone whose
  /// nights vary a lot isn't cut short by an early one. Beginnings the same, the other way round.
  static let shortOfUsual = 60
  static let reach = 1.5
  static let farthest = 0.95
  /// In bed this long after the last sleep, nobody knows when they woke.
  static let stillInBed: TimeInterval = 90 * 60
  /// Under this share of sure nights, the sure ones may not be like the rest, so nothing is said.
  static let sureShare = 0.7
  /// Two writers this close saw the same moment.
  static let agree: TimeInterval = 30 * 60

  /// How far back steps are read: the four weeks a usual time is worked out from, and a week more.
  package static let stepDays = 35
  /// Nights of sleep after which the plan no longer looks at steps.
  static let enoughSleep = 7
  /// Steps in a row with less than this between them are one walk.
  static let sameWalk: TimeInterval = 10 * 60
  /// Fewer in the day before, and the phone wasn't being carried, so its quiet says nothing.
  static let carried = 500.0
  /// Fewer than this within `gettingUpIn` of a walk's start isn't someone up for the day.
  static let gettingUp = 60.0
  static let gettingUpIn: TimeInterval = 30 * 60
  /// A walk no longer and no bigger than this, with `backDown` of quiet after it, is someone who
  /// went back to bed.
  static let tripLength: TimeInterval = 15 * 60
  static let tripSteps = 150.0
  static let backDown: TimeInterval = 60 * 60
  /// A few steps after this much quiet or less are the evening still going on. After
  /// `shortestNight` or more they're in the middle of the night. In between, nobody can say.
  static let stillEvening: TimeInterval = 60 * 60
  /// A quiet longer than this with a walk passed over in it may have begun at that walk.
  static let longestBroken: TimeInterval = 11 * 60 * 60
  /// One record of steps longer than this doesn't say when they were taken.
  static let longestWalkRecord: TimeInterval = 20 * 60
  /// Another quiet of the same night this much as long as the longest, and neither is believed.
  static let rival = 0.5
  /// A quiet that begins by day is sleep only for someone who had no long quiet this long before.
  static let upAllNight: TimeInterval = 12 * 60 * 60
}
