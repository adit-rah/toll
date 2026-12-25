import Foundation
import Promises
import StandIns
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)
private let hours = UsualHours(every: .init(lock: TimeOfDay(23, 0), unlock: TimeOfDay(7, 0)))

@Suite struct DoorTests {
  @Test func whoeverShutsItWaitsForWhatIsInside() async {
    _ = await everyTap.value
    let door = Door()
    #expect(door.enter())
    let isOut = Mutex(false)
    async let shut: Bool = {
      await door.shut(waiting: .seconds(30))
      return isOut.withLock { $0 }
    }()
    while !door.isShut { await Task.yield() }
    #expect(!door.enter())
    isOut.withLock { $0 = true }
    door.leave()
    #expect(await shut)
  }

  @Test func somethingThatHangsDoesNotHoldItUpForGood() async {
    _ = await everyTap.value
    let door = Door()
    #expect(door.enter())
    await door.shut(waiting: .milliseconds(30))
    #expect(door.isShut)
  }

  @Test func nothingHandedOutBeforeADeletionTakesACommandAfterIt() async throws {
    _ = await everyTap.value
    let starter = Starter(PretendStart())
    let old = await starter.start(at: now, in: calendar)
    let new = await starter.deleteEverything(at: now, in: calendar)
    let lock = try #require(old.lock)
    let plan = try #require(old.plan)
    let messages = try #require(old.messages)
    let friends = try #require(old.friends)

    guard case .refused = await lock.send(.setUsual(hours), at: now) else {
      Issue.record("the old lock took a command")
      return
    }
    #expect(await plan.send(.startOver, at: now) == .expired)
    #expect(plan.history().isEmpty && plan.plan(at: now) == nil)
    let said = Message(
      id: "x", rank: .locked, title: Phrase("T"), shows: DateInterval(start: now, duration: 60))
    let approved = try #require(StandInSafety().check(said, for: [], at: now))
    #expect(await messages.outbox.send(approved, at: now, sound: false) == .notAllowed)
    #expect(await friends.friends.send(.turnOff, at: now) == false)
    await #expect(throws: PostError.notSaved) { try await friends.letters.flush() }
    await #expect(throws: PostError.notSaved) { try await friends.post.closeBox() }
    #expect(await new.lock?.send(.setUsual(hours), at: now) != nil)
  }

  @Test func whatCouldNotBeWrittenDownIsSaidAndEverythingStays() async {
    _ = await everyTap.value
    let starter = Starter(PretendStart())
    let app = await starter.deleteEverything(at: now, in: calendar)
    #expect(!app.couldNotDelete)
    let full = await Starter(Refusing()).deleteEverything(at: now, in: calendar)
    #expect(full.couldNotDelete && full.maySetUp && full.lock != nil && full.stays.isEmpty)
    #expect(!full.off.contains(.deletion))
  }
}

/// A phone with no room for the note.
private struct Refusing: StartingPhone {
  let phone = PretendStart()

  func deleteEverything(at now: Date) async -> EraseResult? { .notBegun }
  func finishDeletion(at now: Date) async -> EraseResult? { nil }

  func prepareFolders() async -> Bool { await phone.prepareFolders() }
  func lock() async -> LockSeat? { await phone.lock() }
  func letGo() async { await phone.letGo() }
  func settings() async -> SettingsCopy? { await phone.settings() }
  func keepSettings(of lock: any LockPart) async { await phone.keepSettings(of: lock) }
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {
    await phone.keepNights(of: lock, at: now, in: calendar)
  }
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
  func friends() async -> FriendParts? { await phone.friends() }
}
