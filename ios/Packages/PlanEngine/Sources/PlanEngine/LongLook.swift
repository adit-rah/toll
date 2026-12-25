import Foundation
import Promises

/// Twelve weeks before the plan against its first twelve. Both are fixed stretches and they're
/// compared once, so looking again can't turn up something new by chance.
struct LongLook: Codable, Sendable, Equatable {
  struct Slept: Codable, Sendable, Equatable {
    var night: Night
    var minutes: Int
  }

  var nights: [Slept] = []
  var found: TwelveWeeks?
  /// The night the plan was first in use. Starting over doesn't move it, or nights with a plan would
  /// count as the ones before it.
  var began: Night?
  /// Never compares: for when what was kept is lost, and can't be rebuilt truthfully.
  var closed = false

  /// Keeps every tracked night of the 24 weeks as it's read, since the plan's own store of nights
  /// is shorter than that. Once something was found, nothing changes.
  mutating func keep(
    _ read: [CleanNight], started: Night, since: Night?, tonight: Night, odd: (Night) -> Bool,
    calendar: Calendar
  ) {
    guard found == nil, !closed else { return }
    let started = began ?? started
    began = started
    let gone = Clock.nights(from: started, to: tonight)
    var held = Dictionary(nights.map { ($0.night, $0.minutes) }) { _, new in new }
    for night in read
    where night.from == .sleep && !odd(night.night) && night.night < tonight
      // What they asked to forget is not read back.
      && since.map({ night.night >= $0 }) != false
    {
      let ago = Clock.nights(from: started, to: night.night)
      guard ago >= -Numbers.longDays, ago < Numbers.longDays else { continue }
      held[night.night] = night.minutes
    }
    nights = held.map { Slept(night: $0.key, minutes: $0.value) }.sorted { $0.night < $1.night }
    if gone >= Numbers.longDays { found = judge(started: started, calendar: calendar) }
    if found != nil { nights = [] }
  }

  /// A change is one of 15 minutes or more that is also well outside its own margin of error. Nil
  /// when either stretch has too few weeks to say anything.
  func judge(started: Night, calendar: Calendar) -> TwelveWeeks? {
    var weeks: [Int: (week: [Int], end: [Int])] = [:]
    for slept in nights {
      let ago = Clock.nights(from: started, to: slept.night)
      let index = ago >= 0 ? ago / 7 : (ago - 6) / 7
      if slept.night.isWeekend(in: calendar) {
        weeks[index, default: ([], [])].end.append(slept.minutes)
      } else {
        weeks[index, default: ([], [])].week.append(slept.minutes)
      }
    }
    // Weekends are weighed as two nights in seven, however many of them were tracked.
    func values(_ indexes: Range<Int>) -> [Double] {
      indexes.compactMap { index in
        guard let found = weeks[index], found.week.count >= Numbers.longWeekdays,
          !found.end.isEmpty
        else { return nil }
        return (5 * mean(found.week) + 2 * mean(found.end)) / 7
      }
    }
    let count = Numbers.longDays / 7
    let before = values(-count..<0)
    let after = values(0..<count)
    guard before.count >= Numbers.longWeeks, after.count >= Numbers.longWeeks else { return nil }
    let difference = mean(after) - mean(before)
    let error = (variance(before) / Double(before.count) + variance(after) / Double(after.count))
      .squareRoot()
    let was = fives(mean(before))
    let now = fives(mean(after))
    // The two times are said to the nearest 5 minutes, and have to show the change they're said to.
    let real =
      abs(difference) >= Numbers.longErrors * error && abs(now - was) >= Numbers.longAtLeast
      && abs(difference) >= Double(Numbers.longAtLeast)
    let change: TwelveWeeks.Change = !real ? .same : difference > 0 ? .longer : .shorter
    return TwelveWeeks(change, before: was, after: now)
  }

  private func fives(_ minutes: Double) -> Int { Int((minutes / 5).rounded()) * 5 }
  private func mean(_ values: [Int]) -> Double {
    Double(values.reduce(0, +)) / Double(values.count)
  }
  private func mean(_ values: [Double]) -> Double {
    values.reduce(0, +) / Double(values.count)
  }
  private func variance(_ values: [Double]) -> Double {
    let middle = mean(values)
    return values.reduce(0) { $0 + ($1 - middle) * ($1 - middle) } / Double(values.count - 1)
  }
}
