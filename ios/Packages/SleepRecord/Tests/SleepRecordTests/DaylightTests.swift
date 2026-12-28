import Foundation
import SleepRecord
import Testing

struct DaylightTests {
  private func spell(_ at: Double, _ minutes: Double) -> DaylightSpell {
    DaylightSpell(end: Date(timeIntervalSince1970: at), minutes: minutes)
  }

  /// "Go outside for 10 minutes": they add up, and it's done as the tenth passes.
  @Test func tenMinutesAddUp() {
    #expect(Daylight.reached([spell(900, 7), spell(300, 4)]) == Date(timeIntervalSince1970: 900))
  }

  @Test func lessIsNotEnough() {
    #expect(Daylight.reached([spell(300, 4), spell(900, 5)]) == nil)
    #expect(Daylight.reached([]) == nil)
  }
}
