import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// #313: each ended night is on time, late, missed, not due, or one the log can't explain. The
/// night is the 16th: lock at 10:30 pm, to 7 am.
struct LockRuleTests {
  let sleep = BlockID("sleep")
  let start = date(2026, 11, 16, 22, 30)

  func line(
    _ at: Date, _ cause: ReconcileCause, on: Bool = false, home: Bool? = true,
    screenTime: Bool? = true, entitled: Bool = true, elsewhere: Bool = false
  ) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: on, changed: false, home: home,
      inWindow: at >= start && at < date(2026, 11, 17, 7), entitled: entitled,
      active: on ? [sleep] : [], screenTime: screenTime,
      heldElsewhere: elsewhere ? [sleep] : nil)
  }

  func state(setup: Date = date(2026, 11, 10, 12)) -> DuskState {
    var s = setUp()
    s.setupFinishedAt = setup
    return s
  }

  var homeAt6: Transition { line(date(2026, 11, 16, 18), .arrived) }
  var awayAt6: Transition { line(date(2026, 11, 16, 18), .left, home: false) }
  func at(_ hour: Int, _ minute: Int = 0) -> Date {
    date(2026, 11, hour < 12 ? 17 : 16, hour, minute)
  }

  /// Tonight's card and the record can't disagree: both read this.
  @Test func tonightAndYourSleepAgree() {
    let logs = [
      [homeAt6], [awayAt6], [], [homeAt6, line(at(23, 40), .foreground, on: true)],
      [awayAt6, line(at(23, 40), .arrived)],
    ]
    for log in logs {
      let s = state(setup: date(2026, 11, 16, 12))
      let now = date(2026, 11, 17, 9)
      let sleep = YourSleep(state: s, log: log, history: [], now: now, calendar: london)
      #expect(
        MissedNight.check(s, log: log, now: now, calendar: london)
          == ((sleep.record?.missed ?? 0) == 1))
    }
  }
}
