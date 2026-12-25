import Foundation
import Promises
import StandIns
import Testing

@testable import LockSettingsPages

@Suite struct LockSettingsBreakerTests {
  private func lead(_ state: LockState, apps: Int = 6) -> String {
    var now = Snapshot.standIn(at: TimeOfDay(23, 30), state: state)
    now.lock = LockStatus(
      state, span: now.lock.span, apps: apps, unlocksLeft: 3, version: 0)
    let page = LockSettings.page(.nightLock, LockSettings.State(), now)
    return page.lead?.text.replacingOccurrences(of: "\u{a0}", with: " ") ?? ""
  }

  /// Nothing has locked, or the apps are open.
  @Test(arguments: [
    LockState.due, .unlocked(.urgent, locksAgain: Date(timeIntervalSince1970: 1_798_100_000)),
  ])
  func theNightLockNeverSaysLockedWhenItIsNot(_ state: LockState) {
    #expect(!lead(state).contains("Apps locked"), "\(lead(state))")
  }

  @Test(arguments: [
    LockState.paused(.chosen, until: nil), .broken(.accessOff), .broken(.appsGone),
    .notSetUp(.access),
  ])
  func theNightLockNeverPromisesALockThatWillNotCome(_ state: LockState) {
    #expect(!lead(state).contains("apps lock from"), "\(lead(state))")
  }

  @Test func noAppsChosenIsNotSaidToLock() {
    #expect(
      !lead(.notSetUp(.apps), apps: 0).contains("lock from"), "\(lead(.notSetUp(.apps), apps: 0))")
  }
}
