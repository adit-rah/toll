import Foundation
import Promises
import Testing

@testable import Start

/// What a page is shown, read with no host.
@MainActor struct LookTests {
  private let now = Date(timeIntervalSinceReferenceDate: 0)

  private func look(mayNotLock: Bool = false) -> Look {
    let status = Look.status(nil, mayNotLock: mayNotLock, at: now)
    return Look(
      now: now, calendar: .current, status: status, started: Started(), sky: .toronto)
  }

  @Test func withNoLockItReadsAsBroken() {
    let page = look(mayNotLock: true).snapshot()
    #expect(page.lock.state == .broken(.filesUnusable))
    #expect(page.lock.hasNoTimerToLock)
  }

  @Test func theLocksNoIsOnThePage() {
    var look = look()
    look.refusal = RefusalSaid(why: .notDone, state: look.status.state, asked: now, at: now)
    #expect(look.snapshot().facts[.lockRefused]?.value == .notDone)
  }
}
