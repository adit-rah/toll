import Foundation
import Promises
import Testing

@testable import PlanEngine

/// The plan starts on the night of January 4, 2027.
@Suite struct LookingBackBreakerTests {
  private let calendar = World().calendar
  private let start = Night(year: 2027, month: 1, day: 4)

  private func stretch(_ night: Night, _ from: TimeOfDay, _ minutes: Int) -> SleepDay {
    let asleep = night.date(at: from, in: calendar) ?? .distantPast
    return SleepDay(
      asleep: asleep, wake: asleep.addingTimeInterval(Double(minutes * 60)),
      zone: calendar.timeZone.identifier)
  }

  /// Before the plan they slept 7 hours and then 3 more in the morning. Since, only the 7.
  @Test func sleepingAgainInTheMorningDoesNotReplaceTheNight() {
    var days: [SleepDay] = []
    for day in -84..<84 {
      let night = start.adding(day, in: calendar)
      days.append(stretch(night, .init(23), 420 + (day & 1) * 10))
      if day < 0 { days.append(stretch(night, .init(7), 180)) }
    }
    var long = LongLook()
    long.keep(
      Days.read(days), started: start, since: nil, tonight: start.adding(84, in: calendar),
      odd: { _ in false }, calendar: calendar)
    #expect(long.found != nil)
    #expect(long.found?.change != .longer, "they sleep 3 hours less, and were told more")
  }

  /// Nothing changes for them, but their good and bad weeks come in runs.
  @Test func weeksThatRunTogetherAreNotToldAsAChange() {
    var told = 0
    var judged = 0
    for seed in 1...2000 {
      var random = Dice27(seed: UInt64(seed))
      var long = LongLook()
      var week = random.normal() * 30
      for day in -84..<84 {
        // Each week keeps 0.7 of the one before, 30 minutes of spread in all.
        if day % 7 == 0 { week = 0.7 * week + 0.51.squareRoot() * 30 * random.normal() }
        let night = start.adding(day, in: calendar)
        let minutes = 420 + week + random.normal() * 45
        long.nights.append(.init(night: night, minutes: Int(minutes)))
      }
      guard let found = long.judge(started: start, calendar: calendar) else { continue }
      judged += 1
      if found.change != .same { told += 1 }
    }
    #expect(judged > 1500)
    #expect(told * 100 <= judged * 5, "\(told) of \(judged)")
  }

  private func record(_ day: Int, lock: TimeOfDay, start how: NightRecord.Start = .onTime)
    -> PastNight
  {
    let night = start.adding(day, in: calendar)
    return PastNight(
      night,
      NightRecord(
        night: night, planned: night.span(lock: lock, unlock: .init(7), in: calendar), start: how,
        end: .onTime, version: 1))
  }

  /// One "lock later" on the first night of the four weeks. The lock time never changed.
  @Test func oneLaterNightIsNotSaidAsTheLockMoving() {
    let past = (0..<28).map { record($0, lock: $0 == 0 ? .init(0, 30) : .init(23, 10)) }
    let month = Month(past, nights: past.map(\.night), ill: [], calendar: calendar)
    #expect(month.lockWas == month.lockIs, "\(String(describing: month.lockWas))")
  }

  /// Four weeks locked at 11:10 pm in Toronto, looked back at from Vancouver.
  @Test func aTripDoesNotChangeTheTimeTheLockStayedAt() {
    let past = (0..<28).map { record($0, lock: .init(23, 10)) }
    var west = Calendar(identifier: .gregorian)
    west.timeZone = TimeZone(identifier: "America/Vancouver") ?? .gmt
    let month = Month(
      past, nights: past.map(\.night), ill: [], zoneChanged: past.last?.night, calendar: west)
    #expect(month.lockIs == nil || month.lockIs == TimeOfDay(23, 10))
  }
}

private struct Dice27 {
  private var state: UInt64
  init(seed: UInt64) { state = seed }

  mutating func fraction() -> Double {
    state &+= 0x9E37_79B9_7F4A_7C15
    var value = state
    value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
    value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
    value ^= value >> 31
    return Double(value >> 11) / 9_007_199_254_740_992
  }

  mutating func normal() -> Double {
    (-2 * log(max(fraction(), 1e-12))).squareRoot() * cos(2 * .pi * fraction())
  }
}
