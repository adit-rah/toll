import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Home's This week counts Sleep nights and "Never mind" taps only (#44, D24).
struct HomeWeekTests {
  let sleep = BlockID("sleep")
  let study = BlockID("study")

  func state(setup: Date = date(2026, 11, 1, 12)) -> DuskState {
    var s = setUp()
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    s.setupFinishedAt = setup
    return s
  }

  func line(
    _ at: Date, _ cause: ReconcileCause, active: [BlockID], home: Bool? = true,
    inWindow: Bool = true, entitled: Bool = true
  ) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: home,
      inWindow: inWindow, entitled: entitled, active: active)
  }

  /// Sleep on from 10:30 pm on each of these November days.
  func nights(_ days: [Int]) -> [Transition] {
    days.map { line(date(2026, 11, $0, 22, 30), .windowStart, active: [sleep]) }
  }

  @Test func theEngineLogsScreenTimeAccess() {
    var s = setUp()
    _ = apply(.screenTime(false), &s, date(2026, 11, 17, 20))
    #expect(s.screenTimeAllowed == false)
    let effects = run(&s, date(2026, 11, 17, 23))
    #expect(effects.log?.screenTime == false)
  }
}
