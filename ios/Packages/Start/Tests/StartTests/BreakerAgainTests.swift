import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

/// A phone where a file can't be erased, and the note that says so can't be written.
private struct Unnoted: StartingPhone {
  let phone = PretendStart()

  func deleteEverything(at now: Date) async -> EraseResult? {
    EraseResult(left: [.files], isNoteSafe: false)
  }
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

@Suite struct BreakerAgainTests {
  /// A reply to a message, or a page that was still open, reaches the lock it was given before
  /// everything was deleted. That writes the settings again, and the next start gives them back.
  @Test func theOldLockWritesNothingAfterADeletion() async throws {
    let pretend = PretendStart()
    let starter = Starter(pretend)
    let old = try #require(await starter.start(at: now, in: calendar).lock)
    _ = await starter.deleteEverything(at: now, in: calendar)
    let before = pretend.asked.filter { $0 == "keep" }.count
    let hours = UsualHours(every: .init(lock: TimeOfDay(23, 0), unlock: TimeOfDay(7, 0)))
    _ = await old.send(.setUsual(hours), at: now + 1)
    #expect(pretend.asked.filter { $0 == "keep" }.count == before)
  }

  /// Something is left and only the deletion's own answer says so.
  @Test func whatADeletionLeftIsSaidEvenWithoutItsNote() async {
    let app = await Starter(Unnoted()).deleteEverything(at: now, in: calendar)
    #expect(app.off.contains(.deletion) && !app.maySetUp)
  }

  /// Deleting and coming back, many at once: never two at work together, and it ends whole.
  @Test func deletingAmongManyReturns() async {
    let pretend = PretendStart()
    let starter = Starter(pretend)
    await withTaskGroup(of: Void.self) { group in
      for turn in 0..<60 {
        group.addTask {
          if turn % 10 == 5 {
            _ = await starter.deleteEverything(at: now, in: calendar)
          } else {
            _ = await starter.start(at: now, in: calendar)
          }
        }
      }
    }
    let asked = pretend.asked
    for (index, what) in asked.enumerated() where what == "folders" && index > 0 {
      #expect(
        asked[index - 1].hasPrefix("friends") || asked[index - 1] == "deletion"
          || asked[index - 1] == "keep" || asked[index - 1] == "messages")
    }
    for (index, what) in asked.enumerated() where what == "delete" {
      #expect(asked[index - 1] == "let go" && asked[index + 1] == "deletion")
    }
    #expect(await starter.start(at: now, in: calendar).off.isEmpty)
  }
}
