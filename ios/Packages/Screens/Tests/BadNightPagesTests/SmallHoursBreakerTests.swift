import Alarm
import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import BadNightPages

/// Still up in the small hours, with the lock skipped. Each test states a promise, and fails while it
/// doesn't hold.
struct SmallHoursBreakerTests {
  /// They get up at 7:00 am. A 20-minute alarm at 3:30 am would end the night, not add a nap to a day.
  @Test(arguments: [2, 3, 4, 5])
  func noNapIsOfferedInTheMiddleOfTheNight(_ hour: Int) {
    let now = at(hour, 30, state: .skipped, allowed: [.alarms: true])
    let naps = EveryPage(BadNight.self, at: now).steps.contains {
      $0 == .send(.evening(.nap(minutes: 20)))
    }
    #expect(!naps, "at \(hour):30 am")
  }

  /// "Badly" at 8:00 am, and at 3:30 am they still haven't slept since.
  @Test func theDrivingLineStaysForSomeoneWhoHasNotSleptSince() {
    var now = at(8)
    var state = BadNight.State()
    for case .send(.own(let command)) in BadNight.tap(.tap("badly"), on: .howSlept, &state, now) {
      _ = now.own.keepRoughDay(command)
    }
    let own = now.own
    now = at(3, 30, state: .skipped)
    now.now += 86_400
    now.own = own
    #expect(BadNight.page(.howSlept, .init(), now).warnings == [warning])
  }
}
