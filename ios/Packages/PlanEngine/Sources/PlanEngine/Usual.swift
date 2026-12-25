import Foundation
import Promises

/// Someone's usual times, or why there are none.
public struct Usual: Sendable, Equatable {
  public struct Times: Codable, Sendable, Equatable {
    public var asleep: TimeOfDay
    public var awake: TimeOfDay

    public init(asleep: TimeOfDay, awake: TimeOfDay) {
      self.asleep = asleep
      self.awake = awake
    }
  }

  public var week: Times?
  /// Only when Friday and Saturday run later, by enough and often enough.
  public var weekend: Times?
  public var missing: Missing?
  public var nights: Int
  public var from: SleepDay.From

  public enum Missing: String, Sendable { case tooFewNights, tooSpread }
}

extension Usual {
  /// From the nights of the last 28. The middle value, so one late night changes nothing.
  static func of(_ nights: [CleanNight]) -> Usual {
    let measured = nights.filter { $0.from == .sleep }
    let from: SleepDay.From = measured.count >= Numbers.nightsNeeded ? .sleep : .steps
    let used = from == .sleep ? measured : nights
    var out = Usual(week: nil, weekend: nil, missing: nil, nights: used.count, from: from)
    guard used.count >= Numbers.nightsNeeded else {
      out.missing = .tooFewNights
      return out
    }
    let week = used.filter { !$0.weekend }
    let weekend = used.filter(\.weekend)
    guard Clock.halfSpread((week.isEmpty ? weekend : week).map(\.asleep)) <= Numbers.tooSpread
    else {
      out.missing = .tooSpread
      return out
    }
    if week.count >= Numbers.weeknightsNeeded, weekend.count >= Numbers.weekendNeeded {
      let a = middle(week)
      let b = middle(weekend)
      if a.asleep.minutes(to: b.asleep) >= Numbers.weekendSplit
        || a.awake.minutes(to: b.awake) >= Numbers.weekendSplit
      {
        out.week = a
        out.weekend = b
        return out
      }
    }
    out.week = middle(used)
    return out
  }

  private static func middle(_ nights: [CleanNight]) -> Times {
    Times(
      asleep: .setup(Clock.middle(nights.map(\.asleep))),
      awake: .setup(Clock.middle(nights.map(\.wake))))
  }

  /// Nights in the days before `tonight`.
  static func last(_ days: Int, of nights: [CleanNight], before tonight: Night) -> [CleanNight] {
    nights.filter {
      let ago = Clock.nights(from: $0.night, to: tonight)
      return ago > 0 && ago <= days
    }
  }

  /// Weeknights alone when there are enough of them, since weekends run on other hours.
  static func forChecks(_ nights: [CleanNight]) -> [CleanNight] {
    let week = nights.filter { !$0.weekend }
    return week.count >= Numbers.checkNeeds ? week : nights
  }

  /// How far a weekend runs later: the wake-up by an hour at most, and the lock by no more than that.
  static func weekendLater(week: Times, weekend: Times) -> (wake: Int, lock: Int) {
    let wake = min(max(0, week.awake.minutes(to: weekend.awake)), Numbers.weekendLaterMost)
    return (wake, min(wake, max(0, week.asleep.minutes(to: weekend.asleep))))
  }

  /// Whether that rule moves either of the weekend times someone gave.
  static func holds(week: Times, weekend: Times) -> Bool {
    let later = weekendLater(week: week, weekend: weekend)
    return later.wake != week.awake.minutes(to: weekend.awake)
      || later.lock != week.asleep.minutes(to: weekend.asleep)
  }
}
