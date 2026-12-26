import Foundation
import Promises
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

/// Holds whoever waits until it's opened.
private final class Latch: Sendable {
  private let state = Mutex((isOpen: false, waiting: 0))
  var waiting: Int { state.withLock { $0.waiting } }
  func open() { state.withLock { $0.isOpen = true } }
  func wait() async {
    state.withLock { $0.waiting += 1 }
    while !state.withLock({ $0.isOpen }) { try? await Task.sleep(for: .milliseconds(5)) }
  }
}

private struct Stuck: StartingPhone {
  let phone = PretendStart()
  var delete: Latch?
  var friendsLatch: Latch?
  var left: EraseResult?

  func deleteEverything(at now: Date) async -> EraseResult? {
    await delete?.wait()
    return await phone.deleteEverything(at: now)
  }
  func finishDeletion(at now: Date) async -> EraseResult? { left }
  func friends() async -> FriendParts? {
    await friendsLatch?.wait()
    return await phone.friends()
  }

  func prepareFolders() async -> Bool { await phone.prepareFolders() }
  func lock() async -> LockSeat? { await phone.lock() }
  func letGo() async { await phone.letGo() }
  func settings() async -> SettingsCopy? { await phone.settings() }
  func keepSettings(of lock: any LockPart) async { await phone.keepSettings(of: lock) }
  func isLost() async -> Bool { await phone.isLost() }
  func setLost(_ isLost: Bool) async { await phone.setLost(isLost) }
  func readEarlierNights(in calendar: Calendar) async -> [NightRecord]? {
    await phone.readEarlierNights(in: calendar)
  }
  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
    await phone.readEarlier(in: calendar)
  }
  func stopEarlierPlaces() async { await phone.stopEarlierPlaces() }
  func clearEarlier() async { await phone.clearEarlier() }
  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
    await phone.plan(lock: lock, keeps: keeps)
  }
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    await phone.messages(plan: plan, keeps: keeps)
  }
}

/// Whether the lock was reached at all. The stand-in answers "not locked" when it isn't on.
private func reachedTheLock(_ lock: any LockPart) async -> Bool {
  for command in [LockCommand.unlock(.urgent), .unlockForHelp] {
    if case .refused(.notSetUp, _) = await lock.send(command, at: now) { return false }
  }
  return true
}

@Suite struct UrgentTests {
  @Test func urgentGetsThroughWhileADeletionIsAtWork() async throws {
    let latch = Latch()
    let starter = Starter(Stuck(delete: latch))
    let lock = try #require(await starter.start(at: now, in: calendar).lock)
    async let deleted = starter.deleteEverything(at: now, in: calendar)
    while latch.waiting == 0 { await Task.yield() }
    #expect(await reachedTheLock(lock))
    latch.open()
    _ = await deleted
  }

  @Test func aStartThatNeverFinishesStillHandsOutTheLock() async {
    let latch = Latch()
    let starter = Starter(Stuck(friendsLatch: latch))
    let got = Mutex(false)
    let task = Task {
      let app = await starter.start(at: now, in: calendar)
      got.withLock { $0 = app.lock != nil }
    }
    // However long the machine takes. A start that waits for friends never gets here, and the
    // limit ends the wait.
    let limit = ContinuousClock.now + .seconds(60)
    while !got.withLock({ $0 }), ContinuousClock.now < limit { await Task.yield() }
    #expect(got.withLock { $0 })
    latch.open()
    await task.value
  }

  /// Apps couldn't be opened by the deletion, so someone still has to get out.
  @Test func aDeletionThatLeavesAppsLockedStillHasAWayOut() async {
    let phone = Stuck(left: EraseResult(left: [.locks], isNoteSafe: true))
    let app = await Starter(phone).start(at: now, in: calendar)
    #expect(app.lock != nil)
  }
}
