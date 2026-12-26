import Foundation
import Promises
import Testing

@testable import Trouble

@Suite struct BreakerOldCrashTests {
  /// iPhone goes on keeping the note of a crash. Nothing new has happened since they read the card.
  @Test func aCrashThatWasReadIsntToldAgainTheNextDay() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let crashed = Date(timeIntervalSince1970: 1_798_000_000)
    let noon = Date(timeIntervalSince1970: 1_798_200_000)
    let crash = Fault(.crashed, since: crashed, last: crashed, times: 2)
    var told = Told()
    #expect(told.next(of: [crash], at: noon, in: calendar, isNight: false) == crash)
    told.heard([crash], at: noon)
    let tomorrow = noon.addingTimeInterval(86_400)
    #expect(told.next(of: [crash], at: tomorrow, in: calendar, isNight: false) == nil)
  }
}
