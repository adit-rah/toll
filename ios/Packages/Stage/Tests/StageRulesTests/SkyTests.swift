import Foundation
import Promises
import StandIns
import Testing

@testable import StageRules

struct SkyTests {
  private let unlock = Date(timeIntervalSince1970: 1_800_000_000)
  private var night: Span { Span(lock: unlock.addingTimeInterval(-8 * 3_600), unlock: unlock) }

  private func moment(minutesAfter: Double) -> Snapshot {
    var snapshot = Snapshot.standIn()
    snapshot.now = unlock.addingTimeInterval(minutesAfter * 60)
    snapshot.nights = [
      NightRecord(
        night: Night(year: 2027, month: 1, day: 14), planned: night, start: .onTime,
        end: .onTime, unlocks: 0, urgent: 0, version: 1)
    ]
    return snapshot
  }

  @Test func theWindowKeepsLastNightWhileItWakes() {
    #expect(SkySpan.of(moment(minutesAfter: 0)) == night)
    #expect(SkySpan.of(moment(minutesAfter: 29)) == night)
  }

  @Test func afterThatItHasTheNextNight() {
    let later = moment(minutesAfter: 30)
    #expect(SkySpan.of(later) == later.lock.span)
  }

  @Test func noLightHangsOverTonightWhenNothingWillLock() {
    for state in [LockState.broken(.accessOff), .notSetUp(.apps), .skipped, .away] {
      let off = Snapshot.standIn(state: state)
      #expect(SkySpan.of(off, home: true) == nil, "\(state)")
      #expect(SkySpan.of(off) == off.lock.span, "\(state)")
    }
    let on = Snapshot.standIn()
    #expect(SkySpan.of(on, home: true) == on.lock.span && on.lock.span != nil)
  }

  /// Its hours aren't a night, so the window keeps the sky of the hour.
  @Test func aDaytimeLockByItselfDrawsNoNight() {
    var now = StageRulesTests.moment(14, state: nightState)
    let until = now.now.addingTimeInterval(3 * 3600)
    now.lock = LockStatus(
      nightState, span: Span(lock: now.now.addingTimeInterval(-600), unlock: until), apps: 3,
      unlocksLeft: 3, version: now.lock.version,
      daytime: [DaytimeOn(id: UUID(), name: "Study", until: until)])
    #expect(SkySpan.of(now, home: true) == nil)
    #expect(SkySpan.of(now) == nil)
  }

  @Test func anHourOfTheNightIsThatNights() throws {
    let now = StageRulesTests.moment(21, state: nightState)
    let at = { (hour: Int, days: Int) in
      let day = try #require(now.calendar.date(byAdding: .day, value: days, to: now.now))
      return try #require(now.calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day))
    }
    let tonight = Span(lock: try at(23, 0), unlock: try at(7, 1))
    #expect(SkySpan.moment(TimeOfDay(3), in: tonight, now) == (try at(3, 1)))
    #expect(SkySpan.moment(TimeOfDay(23), in: tonight, now) == (try at(23, 0)))
    // By day, and with no night, it's today's.
    #expect(SkySpan.moment(TimeOfDay(10), in: tonight, now) == (try at(10, 0)))
    #expect(SkySpan.moment(TimeOfDay(3), in: nil, now) == (try at(3, 0)))
    // After midnight the evening before is still the same night.
    var late = now
    late.now = try at(1, 1)
    #expect(SkySpan.moment(TimeOfDay(23), in: tonight, late) == (try at(23, 0)))
  }
}
