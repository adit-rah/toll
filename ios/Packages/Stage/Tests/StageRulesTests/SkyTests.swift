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
}
