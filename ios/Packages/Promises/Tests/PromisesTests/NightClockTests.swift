import Foundation
import Promises
import Testing

/// The nights worked out from a zone's own offsets give what asking `Calendar` gave, over a whole year.
/// The earlier way is kept here as the thing to compare with.
private enum Earlier {
  static func counting(_ calendar: Calendar) -> Calendar {
    if calendar.identifier == .gregorian { return calendar }
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = calendar.timeZone
    return gregorian
  }

  static func containing(_ date: Date, in calendar: Calendar) -> Night {
    let calendar = counting(calendar)
    let parts = calendar.dateComponents([.year, .month, .day, .hour], from: date)
    let today = Night(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    return (parts.hour ?? 12) < 12 ? today.adding(-1, in: calendar) : today
  }

  static func moment(_ night: Night, _ time: TimeOfDay, in calendar: Calendar) -> Date? {
    let calendar = counting(calendar)
    let (year, month, day) = (night.year, night.month, night.day)
    let asked = calendar.date(
      from: DateComponents(year: year, month: month, day: day, hour: time.hour, minute: time.minute)
    )
    guard let asked else { return nil }
    let got = calendar.dateComponents([.hour, .minute], from: asked)
    if got.hour == time.hour, got.minute == time.minute { return asked }
    guard
      let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    else { return nil }
    return calendar.timeZone.nextDaylightSavingTimeTransition(
      after: calendar.startOfDay(for: noon).addingTimeInterval(-1))
  }

  static func date(_ night: Night, at time: TimeOfDay, in calendar: Calendar) -> Date? {
    moment(time.minutes < 720 ? night.adding(1, in: calendar) : night, time, in: calendar)
  }

  static func span(_ night: Night, lock: TimeOfDay, unlock: TimeOfDay, in calendar: Calendar)
    -> Span?
  {
    guard let start = date(night, at: lock, in: calendar) else { return nil }
    let first = [0, 1, 2].lazy.compactMap { day -> Date? in
      moment(containing(start, in: calendar).adding(day, in: calendar), unlock, in: calendar)
    }.first { $0 > start }
    guard let end = first else { return nil }
    let byTheClock = (unlock.minutes - lock.minutes + 1440) % 1440
    let zone = calendar.timeZone
    let added = max(0, zone.secondsFromGMT(for: start) - zone.secondsFromGMT(for: end))
    let longest = (byTheClock == 0 ? 1440 : byTheClock) * 60 + added
    return end.timeIntervalSince(start) > Double(longest) ? nil : Span(lock: start, unlock: end)
  }
}

/// Each zone, and whether its clocks change in 2026: Kolkata's never do.
private let zones: [(name: String, changes: Bool)] = [
  ("America/Toronto", true), ("Europe/London", true), ("Australia/Sydney", true),
  ("Australia/Lord_Howe", true),
  // Clocks that jump at midnight, or at an odd hour.
  ("America/Havana", true), ("Asia/Beirut", true), ("America/Santiago", true),
  ("Africa/Casablanca", true),
  ("Asia/Kolkata", false),
]
private let kinds: [Calendar.Identifier] = [.gregorian, .buddhist, .japanese, .hebrew]
/// Around every clock change: the hour that's skipped or repeated, half past, the hours either side,
/// a day sleeper, and equal times.
private let times = [
  (0, 0), (0, 30), (1, 0), (1, 30), (2, 0), (2, 15), (2, 30), (3, 0), (3, 30), (9, 0), (12, 0),
  (16, 0), (23, 10), (23, 30),
].map { TimeOfDay($0.0, $0.1) }

private func calendar(_ kind: Calendar.Identifier, _ zone: String) -> Calendar {
  var calendar = Calendar(identifier: kind)
  calendar.timeZone = TimeZone(identifier: zone)!
  return calendar
}

private func nights(of year: Int) -> [Night] {
  var all: [Night] = []
  let start = Night(year: year, month: 1, day: 1)
  for day in 0..<366 { all.append(start.adding(day, in: Calendar(identifier: .gregorian))) }
  return all.filter { $0.year == year || $0.day == 1 && $0.month == 1 }
}

@Suite struct NightClockTests {
  @Test(arguments: zones, kinds) func aClockTimeIsTheSameMomentAsBefore(
    zone: (name: String, changes: Bool), kind: Calendar.Identifier
  ) {
    let calendar = calendar(kind, zone.name)
    var checked = 0
    for night in nights(of: 2026) {
      for time in times {
        let now = night.date(at: time, in: calendar)
        let before = Earlier.date(night, at: time, in: calendar)
        #expect(now == before, "\(night) \(time) in \(zone.name)")
        checked += 1
      }
    }
    #expect(checked > 4000)
  }

  @Test(arguments: zones, kinds) func theNightOfAMomentIsTheSameAsBefore(
    zone: (name: String, changes: Bool), kind: Calendar.Identifier
  ) {
    let calendar = calendar(kind, zone.name)
    var moment = Date(timeIntervalSince1970: 1_767_225_600 - 86_400 * 2)  // late December 2025
    let end = moment.addingTimeInterval(86_400 * 372)
    while moment < end {
      #expect(Night(containing: moment, in: calendar) == Earlier.containing(moment, in: calendar))
      moment.addTimeInterval(900 + 7)
    }
  }

  @Test(arguments: zones, kinds) func aLockIsTheSameSpanAsBefore(
    zone: (name: String, changes: Bool), kind: Calendar.Identifier
  ) {
    let calendar = calendar(kind, zone.name)
    let year = nights(of: 2026)
    // Every night near a clock change, and one in seven besides.
    let changes = year.filter { night in
      guard let at = night.date(at: TimeOfDay(12, 0), in: calendar) else { return false }
      let tz = calendar.timeZone
      return tz.nextDaylightSavingTimeTransition(after: at.addingTimeInterval(-3 * 86_400))
        .map { abs($0.timeIntervalSince(at)) < 4 * 86_400 } ?? false
    }
    // Two changes a year, each seen from about eight nights; none where the clocks never change.
    if zone.changes { #expect(changes.count >= 6) } else { #expect(changes.isEmpty) }
    let some = year.enumerated().filter { $0.offset % 7 == 0 }.map(\.element)
    for night in changes + some {
      for lock in times {
        for unlock in times {
          let now = night.span(lock: lock, unlock: unlock, in: calendar)
          let before = Earlier.span(night, lock: lock, unlock: unlock, in: calendar)
          #expect(now == before, "\(night) \(lock)-\(unlock) in \(zone.name)")
        }
      }
    }
  }

  @Test func theTestSeesTheClockChanges() {
    // Without these the comparisons above would pass for any answer.
    let toronto = calendar(.gregorian, "America/Toronto")
    let skipped = Night(year: 2026, month: 3, day: 7).date(at: TimeOfDay(2, 30), in: toronto)
    #expect(skipped == Date(timeIntervalSince1970: 1_772_953_200))  // 3:00 am, March 8
    let repeated = Night(year: 2026, month: 10, day: 31).date(at: TimeOfDay(1, 30), in: toronto)
    // the first 1:30 am, November 1
    #expect(repeated == Date(timeIntervalSince1970: 1_793_511_000))
    let sleeper = Night(year: 2026, month: 6, day: 1).span(
      lock: TimeOfDay(9, 0), unlock: TimeOfDay(16, 0), in: toronto)
    #expect(sleeper?.minutes == 420)
    let lordHowe = calendar(.gregorian, "Australia/Lord_Howe")
    let half = Night(year: 2026, month: 10, day: 3).date(at: TimeOfDay(2, 15), in: lordHowe)
    #expect(half == Date(timeIntervalSince1970: 1_791_041_400))  // 2:30 am, when the clocks jump
  }
}
