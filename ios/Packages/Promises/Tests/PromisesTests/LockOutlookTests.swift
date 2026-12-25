import Foundation
import Promises
import Testing

@Suite struct LockOutlookTests {
  private let span = Span(
    lock: Date(timeIntervalSince1970: 1_000), unlock: Date(timeIntervalSince1970: 30_000))

  private func outlook(
    _ state: LockState, apps: Int = 6, span: Span?, noTimer: Bool = false
  ) -> LockOutlook {
    LockStatus(
      state, span: span, apps: apps, unlocksLeft: 3, version: 0, hasNoTimerToLock: noTimer
    ).outlook
  }

  @Test(arguments: [
    (LockState.paused(.chosen, until: nil), LockOutlook.Why.paused(until: nil)),
    (.away, .away),
    (.broken(.accessOff), .accessOff),
    (.broken(.appsGone), .appsGone),
    (.broken(.timersRefused), .timersRefused),
    (.broken(.filesUnusable), .cantTell),
    (.notSetUp(.access), .accessOff),
    (.notSetUp(.apps), .noApps),
    (.notSetUp(.times), .noTimes),
  ])
  func nothingThatWontLockSaysItWill(_ state: LockState, _ why: LockOutlook.Why) {
    #expect(outlook(state, span: span) == .wontLock(why))
    #expect(!outlook(state, span: span).willLock)
  }

  @Test func anOpenEveningNeedsAppsAndATime() {
    #expect(outlook(.open, span: span) == .locks(span))
    #expect(outlook(.open, apps: 0, span: span) == .wontLock(.noApps))
    #expect(outlook(.open, span: nil) == .wontLock(.noTimes))
    #expect(outlook(.skipped, span: span) == .wontLock(.skipped(next: span)))
  }

  @Test func onlyALockThatIsOnIsSaidToBe() {
    let locked = LockState.locked(.init(since: span.lock))
    #expect(outlook(locked, span: span) == .locked(span))
    #expect(outlook(.waiting(opens: span.lock), span: span) == .locked(span))
    #expect(outlook(.due, span: span) == .due(span))
    #expect(outlook(.overdue(since: span.unlock), span: span) == .overdue(since: span.unlock))
  }

  @Test func nothingIsPromisedWithoutATimer() {
    let again = span.unlock.addingTimeInterval(-60)
    let open = LockState.unlocked(.urgent, locksAgain: again)
    #expect(outlook(open, span: span) == .unlocked(locksAgain: again, span))
    #expect(outlook(open, span: span, noTimer: true) == .unlocked(locksAgain: nil, span))
  }

  @Test func appsOpenedInALocksLastMinutesStayOpen() {
    let open = LockState.unlocked(.fiveMinutes, locksAgain: span.unlock)
    #expect(outlook(open, span: span) == .unlocked(locksAgain: nil, span))
  }
}
