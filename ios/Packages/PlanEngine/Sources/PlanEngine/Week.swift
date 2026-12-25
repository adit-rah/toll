import Foundation
import Promises

/// One week as it went, ending on the Saturday night before a Sunday. It counts only what was
/// written down: a night nobody knows about is left out, never taken for a night without a lock.
public struct Week: Sendable, Equatable {
  /// The Sunday night the week is looked back at from.
  public let review: Night
  /// Nights of the week that are known, and how many of them apps locked on.
  public let known: Int
  public let locked: Int
  /// When they got up, from a sleep tracker, and on how many of those mornings it was near their
  /// usual weekday time.
  public let wakes: [WakeUp]
  public let near: Int
  public let usualWake: TimeOfDay?

  public init(
    _ past: [PastNight], wakes: [WakeUp], usualWake: TimeOfDay?, review: Night, calendar: Calendar
  ) {
    func inWeek(_ night: Night) -> Bool {
      let ago = Clock.nights(from: night, to: review)
      return ago >= 1 && ago <= 7
    }
    self.review = review
    let records = past.filter { inWeek($0.night) }.compactMap(\.record).filter {
      $0.start != .cantTell
    }
    known = records.count
    locked = records.count(where: \.locked)
    let inside = wakes.filter { inWeek($0.night) }
    self.wakes = inside
    self.usualWake = usualWake
    near =
      usualWake.map { usual in
        inside.count { abs($0.time.minutes(to: usual)) <= Numbers.nearWake }
      } ?? 0
  }

  /// Only a week that went well is counted out loud.
  public var lockWentWell: Bool { locked >= Numbers.goodNights }
  public var wakeWentWell: Bool { near >= Numbers.goodNights }

  /// The Sunday a review opened at this moment is for. It stays the same until the next Sunday, so
  /// nobody who missed the day is behind.
  public static func review(at now: Date, in calendar: Calendar) -> Night? {
    Review.sunday(at: now, in: calendar)
  }

  /// Whether enough nights had been written down by that Sunday to say anything.
  public static func isReady(_ past: [PastNight], review: Night) -> Bool {
    past.count { night in
      night.night < review && night.record.map { $0.start != .cantTell } == true
    } >= Numbers.firstReviewNights
  }

  /// Whether the plan itself moved something in the week.
  public static func planChanged(
    _ history: [PlanEvent], before review: Night, calendar: Calendar
  ) -> Bool {
    history.contains { event in
      guard case .changed = event.what else { return false }
      let ago = Clock.nights(from: Night(containing: event.at, in: calendar), to: review)
      return ago >= 0 && ago < 7
    }
  }
}
