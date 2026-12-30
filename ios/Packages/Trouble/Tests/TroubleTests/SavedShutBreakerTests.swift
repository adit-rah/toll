import Foundation
import Pages
import Promises
import StageRules
import Synchronization
import Testing

@testable import PlainPages
@testable import Trouble

/// iPhone finds no shields, and the lock's file doesn't answer.
private final class SilentFile: BareDoor {
  let isRead = Mutex(false)
  func areAppsLocked() -> Bool { false }
  func isSavedShut() -> Bool? {
    Thread.sleep(forTimeInterval: UrgentAnyway.iPhoneHas + 1)
    isRead.withLock { $0 = true }
    return true
  }
  func askTheLock(at now: Date) async -> UrgentAnyway.Ended? { nil }
  func openAnyway(at now: Date) -> Date? { nil }
}

@MainActor private final class NoPhone: BarePhone {
  func open(_ link: URL) {}
  func share(_ lines: [String]) {}
}

private enum Says: Feature {
  struct State: Sendable, Equatable {}
  static let pages: [PageID] = [PageID("says")]
  static func start(_ page: PageID, _ now: Snapshot) -> State { State() }
  static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    Page(id, .list, title: Phrase(now.lock.state == .open ? "unlocked" : "nothing"))
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  { [] }
}

@MainActor @Suite struct SavedShutBreakerTests {
  /// The page is there because a file doesn't answer. Silence isn't "nothing is shut".
  @Test func aSavedLockThatDoesntAnswerIsntUnlocked() async {
    let door = SilentFile()
    let app = BareApp(
      FeatureList().adding(Says.self), at: PageID("says"), door: door, phone: NoPhone(),
      snag: .cantRead(at: now, app: "1", iOS: "26", phone: "iPhone1,1"), clock: { now },
      calendar: Calendar(identifier: .gregorian), again: {})
    await app.look()
    #expect(app.hasLooked && !door.isRead.withLock { $0 })
    #expect(app.page?.title?.text == "nothing")
  }
}
