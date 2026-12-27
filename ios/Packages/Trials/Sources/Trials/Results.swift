import Foundation
import Promises

/// The nights of a test, side by side. It holds no difference and no winner, so no page can name one.
public struct Results: Sendable, Equatable {
  public struct Side: Sendable, Equatable {
    /// Nil for ordinary days.
    public let change: Change?
    /// Oldest first.
    public let nights: [SleepStart]
    public let middle: TimeOfDay
  }

  public let first: Side
  public let second: Side

  /// Nil until there are enough nights of each.
  public init?(_ trial: Trial, in calendar: Calendar) {
    func side(_ which: Trial.Side, _ change: Change?) -> Side? {
      let nights = trial.sleeps.filter { trial.side(on: $0.night, in: calendar) == which }
      guard nights.count >= Numbers.nightsOfEach, let middle = Self.middle(nights.map(\.time))
      else { return nil }
      return Side(change: change, nights: nights, middle: middle)
    }
    guard let first = side(.first, trial.pair.first), let second = side(.second, trial.pair.second)
    else { return nil }
    self.first = first
    self.second = second
  }

  public var nights: Int { first.nights.count + second.nights.count }

  /// Half the nights are earlier and half are later. Counted from noon, so 12:30 am is after 11:30 pm.
  static func middle(_ times: [TimeOfDay]) -> TimeOfDay? {
    let sorted = times.map(\.minutesAfterNoon).sorted()
    guard !sorted.isEmpty else { return nil }
    let half = sorted.count / 2
    let middle =
      sorted.count % 2 == 1 ? sorted[half] : (sorted[half - 1] + sorted[half] + 1) / 2
    return TimeOfDay(minutes: middle + 720)
  }
}
