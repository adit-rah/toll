import Foundation
import Promises

/// A night that passed the checks.
struct CleanNight: Equatable {
  let night: Night
  let asleep: TimeOfDay
  let wake: TimeOfDay
  let minutes: Int
  let zone: String
  let offset: Int
  let from: SleepDay.From
  let weekend: Bool
  let day: SleepDay
}

enum Days {
  /// The checks every number passes before anything uses it: a night that can't be right is left out.
  /// Nothing here depends on the time it's asked, so it's worked out once for each set of nights.
  static func read(_ days: [SleepDay]) -> [CleanNight] {
    let ordered = days.sorted { ($0.asleep, $0.wake, $0.zone) < ($1.asleep, $1.wake, $1.zone) }
    // Making a calendar costs more than everything else here, so each zone has one.
    var calendars: [String: Calendar] = [:]
    return ordered.compactMap { day in
      let minutes = day.wake.timeIntervalSince(day.asleep) / 60
      guard minutes >= Double(Numbers.shortestNight), minutes <= Double(Numbers.longestNight),
        let calendar = calendars[day.zone] ?? counting(in: day.zone)
      else { return nil }
      calendars[day.zone] = calendar
      let zone = calendar.timeZone
      let night = Night(containing: day.asleep, in: calendar)
      return CleanNight(
        night: night, asleep: TimeOfDay(of: day.asleep, in: calendar),
        wake: TimeOfDay(of: day.wake, in: calendar), minutes: Int(minutes.rounded()),
        zone: day.zone, offset: zone.secondsFromGMT(for: day.asleep), from: day.from,
        weekend: night.isWeekend(in: calendar), day: day)
    }
  }

  /// Two readings of one night count once: sleep beats steps, then the longer one. Only nights that
  /// have ended by `now`.
  static func once(_ read: [CleanNight], before now: Date) -> [CleanNight] {
    var out: [CleanNight] = []
    out.reserveCapacity(read.count)
    // Read in the order they began, so two of one night are nearly always next to each other.
    for night in read where night.day.wake <= now {
      var at = out.count
      while at > 0, out[at - 1].night > night.night { at -= 1 }
      if at > 0, out[at - 1].night == night.night {
        if beats(night, out[at - 1]) { out[at - 1] = night }
      } else {
        out.insert(night, at: at)
      }
    }
    return out
  }

  static func clean(_ days: [SleepDay], before now: Date) -> [CleanNight] {
    once(read(days), before: now)
  }

  private static func counting(in zone: String) -> Calendar? {
    TimeZone(identifier: zone).map {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = $0
      return calendar
    }
  }

  private static func beats(_ a: CleanNight, _ b: CleanNight) -> Bool {
    if a.from != b.from { return a.from == .sleep }
    return a.minutes > b.minutes
  }

  /// A trip changes nothing until 7 nights have been slept there. Nights on another clock than the
  /// usual one are left out.
  static func oneClock(_ nights: [CleanNight]) -> [CleanNight] {
    guard let latest = nights.last else { return [] }
    var count: [Int: Int] = [:]
    for night in nights { count[night.offset, default: 0] += 1 }
    let common = count.max { ($0.value, $0.key) < ($1.value, $1.key) }?.key ?? latest.offset
    let home = count[latest.offset, default: 0] >= Numbers.nightsNeeded ? latest.offset : common
    // An hour either way is the clocks changing, not a trip.
    return nights.filter { abs($0.offset - home) <= 3600 }
  }
}
