import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D130: after the free nights, without the purchase, nothing runs: no schedule wakes the monitor, no
/// place is watched, and the purchase brings them all back.
struct NothingWhileOffTests {
  /// Set up on the 17th; the seventh night ends on the 24th at 7 am.
  func trial() -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 17, 15)
    s.trial.start = date(2026, 11, 17, 15)
    return s
  }

  @Test func duringTheFreeNightsEverythingRuns() {
    var s = trial()
    let effects = run(&s, date(2026, 11, 20, 15), .edit)
    #expect(effects.windows == [usual])
    #expect(effects.places == [homePlace])
    #expect(effects.turn == WeekTurn.window())
  }

  @Test func afterThemNothingRuns() {
    var s = trial()
    run(&s, date(2026, 11, 20, 15), .edit)
    let effects = run(&s, date(2026, 11, 24, 7), .windowEnd)
    #expect(!s.trial.entitled)
    #expect(effects.shield.isOff)
    #expect(effects.windows == [])
    #expect(effects.places == [])
    #expect(effects.turn == nil)
    // Home's last word is kept: CLMonitor reports afresh when the place is watched again after
    // the purchase (device row 330), and until then the heads-up and the night go by it.
    #expect(s.presence[homePlace.id] != nil)
    // Stopped once; later wakes don't ask again.
    #expect(run(&s, date(2026, 11, 24, 7, 1), .sweepStart).windows == nil)
  }

  @Test func thePurchaseBringsThemBack() {
    var s = trial()
    run(&s, date(2026, 11, 24, 9), .launch)
    #expect(apply(boughtLegacy, &s, date(2026, 11, 24, 10)) == nil)
    let effects = run(&s, date(2026, 11, 24, 10), .entitlement)
    #expect(effects.windows == [usual])
    #expect(effects.places == [homePlace])
    #expect(effects.turn == WeekTurn.window())
  }
}
