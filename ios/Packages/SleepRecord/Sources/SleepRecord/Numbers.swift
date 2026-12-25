import Foundation

/// Every number the reading can be tuned by.
public enum Numbers {
  /// How far back Health is read, as far as the plan keeps nights.
  public static let keptDays = 90

  /// Stretches this close are one sleep.
  static let joinAlways: TimeInterval = 60 * 60
  /// Further apart, a later stretch still belongs to a night that's `half` long or more when it
  /// begins before noon, however short it is. A doze in the evening doesn't.
  static let joinBroken: TimeInterval = 3 * 60 * 60
  static let half: TimeInterval = 90 * 60
  /// A sleep begun in these hours is one by day, and its later half may begin at any hour.
  static let byDay = 6..<12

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
  /// Usual ends are taken from the later ones, and beginnings from the earlier, so that nights cut
  /// short don't become the usual.
  static let usualEnd = 0.75
  /// An end this far inside the usual, seen by one writer, may only be where its record stops.
  static let shortOfUsual = 60
  /// In bed this long after the last sleep, nobody knows when they woke.
  static let stillInBed: TimeInterval = 90 * 60
  /// Under this share of sure nights, the sure ones may not be like the rest, so nothing is said.
  static let sureShare = 0.7
  /// Two writers this close saw the same moment.
  static let agree: TimeInterval = 30 * 60
}
