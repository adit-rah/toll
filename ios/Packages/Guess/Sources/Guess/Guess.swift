import Foundation
import Promises

/// A clock time's middle, and the range that should hold 8 of 10 nights. Minutes after noon.
public struct Likely: Codable, Sendable, Equatable {
  public var low: Int
  public var middle: Int
  public var high: Int

  public init(low: Int, middle: Int, high: Int) {
    self.low = low
    self.middle = middle
    self.high = high
  }

  public func holds(_ minute: Int) -> Bool { low <= minute && minute <= high }
}

/// When this person will likely fall asleep and wake.
public struct Guess: Codable, Sendable, Equatable {
  public var asleep: Likely
  public var wake: Likely
  public var from: SleepDay.From

  public init(asleep: Likely, wake: Likely, from: SleepDay.From) {
    self.asleep = asleep
    self.wake = wake
    self.from = from
  }

  /// The pretend days a guess starts from: an early, a usual and a late person. Real days crowd them
  /// out.
  static let pretend = [
    Clock(asleep: 630, wake: 1080), Clock(asleep: 690, wake: 1140), Clock(asleep: 765, wake: 1230),
  ]
  static let halfLife = 30.0
  static let otherKindOfDay = 0.25
  /// Past misses it takes before the range comes from them.
  static let missesNeeded = 10
  static let inRange = 0.8

  /// Only nights before `tonight` count. Nil with none. `past` holds how far off earlier guesses
  /// from the same kind of record were, in minutes.
  public init?(
    for tonight: Night, from days: [SleepDay], calendar: Calendar, past: [Clock] = []
  ) {
    let nights = Slept.before(tonight, in: days, calendar: calendar)
    guard let from = nights.first?.from else { return nil }
    let isWeekend = tonight.isWeekend(in: calendar)
    let today = Self.number(tonight)
    let weights =
      Self.pretend.map { _ in 1.0 }
      + nights.map {
        pow(0.5, Double(today - Self.number($0.night)) / Self.halfLife)
          * ($0.night.isWeekend(in: calendar) == isWeekend ? 1 : Self.otherKindOfDay)
      }
    let times = Self.pretend + nights.map(\.times)
    func likely(_ end: (Clock) -> Int) -> Likely {
      let values = zip(times.map(end), weights).map { (value: $0, weight: $1) }
      let middle = Weighted.middle(values)
      let distance: Int
      if past.count >= Self.missesNeeded {
        // The next miss is as likely to fall anywhere among these, so the rank counts it too.
        let misses = past.map { abs(end($0)) }.sorted()
        let rank = Int((Self.inRange * Double(misses.count + 1)).rounded(.up))
        distance = misses[min(rank, misses.count) - 1]
      } else {
        distance = Weighted.quantile(
          values.map { (value: abs($0.value - middle), weight: $0.weight) }, Self.inRange)
      }
      return Likely(low: middle - distance, middle: middle, high: middle + distance)
    }
    self.init(asleep: likely(\.asleep), wake: likely(\.wake), from: from)
  }

  private static func number(_ night: Night) -> Int {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let noon = DateComponents(year: night.year, month: night.month, day: night.day, hour: 12)
    let date = calendar.date(from: noon) ?? .distantPast
    return Int((date.timeIntervalSinceReferenceDate / 86_400).rounded(.down))
  }
}

/// The plain guess the real one has to beat: the middle of the last 14 nights.
public enum Rival {
  static let nights = 14

  public static func middle(
    for tonight: Night, from days: [SleepDay], calendar: Calendar
  ) -> Clock? {
    let last = Slept.before(tonight, in: days, calendar: calendar).suffix(nights)
    guard !last.isEmpty else { return nil }
    func middle(_ end: (Clock) -> Int) -> Int {
      Weighted.middle(last.map { (value: end($0.times), weight: 1) })
    }
    return Clock(asleep: middle(\.asleep), wake: middle(\.wake))
  }
}

enum Weighted {
  typealias Value = (value: Int, weight: Double)

  /// Half the weight on each side. Between two when it splits evenly.
  static func middle(_ values: [Value]) -> Int {
    let sorted = values.sorted { $0.value < $1.value }
    let half = sorted.reduce(0) { $0 + $1.weight } / 2
    var below = 0.0
    for (index, one) in sorted.enumerated() {
      below += one.weight
      if abs(below - half) < 1e-9, index + 1 < sorted.count {
        return (one.value + sorted[index + 1].value) / 2
      }
      if below > half { return one.value }
    }
    return sorted.last?.value ?? 0
  }

  /// The smallest value with at least this share of the weight at or under it.
  static func quantile(_ values: [Value], _ share: Double) -> Int {
    let sorted = values.sorted { $0.value < $1.value }
    let wanted = sorted.reduce(0) { $0 + $1.weight } * share - 1e-9
    var below = 0.0
    for one in sorted {
      below += one.weight
      if below >= wanted { return one.value }
    }
    return sorted.last?.value ?? 0
  }
}
