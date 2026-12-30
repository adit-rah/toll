import Foundation
import Promises
import Testing

@testable import LockRules

/// The clock, or the place whose time it shows, is set and put right. From then on the phone locks and opens at the
/// same times as one that was never touched.
struct ClockAndBackBreakerTests {
  /// Set at `at` minutes past 3 pm for `long` minutes, by `by` minutes or to another place's time.
  struct Trip: Sendable {
    var at: Int
    var by = 0
    var zone: String?
    var long: Int
    var restarts = false
    var name: String {
      let time = Date(timeIntervalSince1970: Double(15 * 60 + at) * 60).formatted(.iso8601)
        .dropFirst(8).prefix(8)
      return "\(time) \(zone ?? "by \(by)") for \(long)\(restarts ? " restarted" : "")"
    }
  }

  /// When it's locked and shouldn't be, or the other way round, after it was put right.
  static func differ(_ trip: Trip, daytime: Bool) throws -> [String] {
    let lived = try OldPromisesTests.setUp()
    if daytime {
      lived.send(
        .saveDaytime(
          DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: .init(9), to: .init(17))))
    }
    func step(to end: Date) {
      while lived.now < end {
        let next = Date(
          timeIntervalSinceReferenceDate: ((lived.now.timeIntervalSinceReferenceDate / 600).rounded(
            .down) + 1) * 600)
        let by = min(next, end).timeIntervalSince(lived.now)
        lived.phone.ticks?.seconds += by
        lived.now += by
        lived.hear()
      }
    }
    let home = lived.calendar.timeZone
    step(to: try lived.date(17, 15, month: 11) + Double(trip.at) * 60)
    if let zone = trip.zone {
      lived.calendar.timeZone = try #require(TimeZone(identifier: zone))
      lived.hear()
      lived.ask(nil)
    } else {
      OldPromisesTests.set(lived, lived.now + Double(trip.by) * 60)
    }
    step(to: lived.now + Double(trip.long) * 60)
    if trip.restarts { lived.phone.ticks = Ticks(boot: "b", seconds: 30) }
    lived.calendar.timeZone = home
    OldPromisesTests.set(lived, lived.now - Double(trip.by) * 60)
    var all: [String] = []
    var last = 0
    let end = try lived.date(18, 23, 40, month: 11)
    while lived.now < end {
      let time = Int(lived.now.timeIntervalSince(lived.calendar.startOfDay(for: lived.now)) / 60)
      let isNight = time >= 22 * 60 + 30 || time < 7 * 60
      let isDay = daytime && time >= 9 * 60 && time < 17 * 60
      let now = lived.isShut == (isNight || isDay) ? 0 : lived.isShut ? 1 : -1
      if now != last {
        let when = lived.now.formatted(.iso8601).dropFirst(8).prefix(8)
        all.append("\(when) \(now == 0 ? "right" : now == 1 ? "LOCKED" : "OPEN")")
        last = now
      }
      if let what = lived.broken() { all.append("BROKEN \(what)") }
      step(to: lived.now + 1)
      step(to: min(end, lived.now + 600))
    }
    return all
  }

  /// Every hour of the day it can be done at, by hand. Left out is what's meant to be so: the wrong clock says the
  /// night is over while the real one has begun.
  @Test(arguments: [5, 420, 449, 455, 535, 600, 950, 965]) func byHand(at: Int) throws {
    for long in [1, 70] {
      for by in [-300, -120, 65, 300, 450, 600, 960, 1100] where !(at == 449 && by == 450) {
        let trip = Trip(at: at, by: by, long: long)
        let wrong = try Self.differ(trip, daytime: false)
        #expect(wrong.isEmpty, "\(trip.name): \(wrong.joined(separator: ", "))")
      }
    }
  }

  /// In the afternoon the iPhone shows another place's time for a minute, where it's night.
  @Test func anotherPlacesTimeForAMinute() throws {
    let trip = Trip(at: 5, zone: "Asia/Tokyo", long: 1)
    let wrong = try Self.differ(trip, daytime: false)
    #expect(wrong.isEmpty, "\(trip.name): \(wrong.joined(separator: ", "))")
  }
}
