import Foundation
import Promises
import StandIns
import Testing

@testable import HomePages

@Suite struct NightAppsTests {
  @Test func theNightShowsTheIconsOfWhatItLocks() {
    var now = at(1, 30, People.cantStopThinking)
    now.lock = LockStatus(
      .locked(Locked(since: now.now)), span: now.lock.span, apps: 50, unlocksLeft: 3, version: 1)
    let shown = home(now).parts.compactMap { part -> Int? in
      if case .appNames(let shown, _, _) = part { shown } else { nil }
    }
    #expect(shown == [6])
  }
}
