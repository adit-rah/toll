import Foundation
import Promises
import SleepRecord
import Testing

struct ClockTests {
  /// Toronto's clocks go forward on 8 March 2026 and back on 1 November.
  @Test func theNightTheClocksGoForwardIsAnHourShort() throws {
    let night = read(
      [asleep(at(7, 23, month: 3), at(8, 7, month: 3))], now: at(9, 12, month: 3))
    let only = try #require(night.first)
    #expect(night.count == 1)
    #expect(only.wake.timeIntervalSince(only.asleep) == 7 * 3600)
  }

  @Test func theHourThatHappensTwiceSplitsNothing() throws {
    let midnight = at(1, 0, month: 11)
    let stages = [
      asleep(at(31, 23, month: 10), midnight.addingTimeInterval(5400)),
      asleep(midnight.addingTimeInterval(5400), at(1, 7, month: 11)),
    ]
    let only = try #require(read(stages, now: at(2, 12, month: 11)).first)
    #expect(only.wake.timeIntervalSince(only.asleep) == 9 * 3600)
  }

  @Test func eachNightKeepsTheClockItWasSleptOn() {
    let tokyo = "Asia/Tokyo"
    let away = asleep(at(10, 23, zone: tokyo), at(11, 7, zone: tokyo), zone: tokyo)
    let home = asleep(at(13, 23), at(14, 7))
    #expect(
      read([away, home]) == [
        day(away.start, away.end, zone: tokyo), day(home.start, home.end),
      ])
  }

  @Test func aZoneNobodyKnowsIsReadAsThePhones() {
    let odd = asleep(at(10, 23), at(11, 7), zone: "Nowhere/Else")
    #expect(read([odd]) == [day(odd.start, odd.end)])
  }
}
