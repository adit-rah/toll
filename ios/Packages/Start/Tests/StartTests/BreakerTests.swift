import EarlierFiles
import Foundation
import Promises
import StandIns
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

/// A phone that changes while the app stays open: unlocked for the first time, or erased.
private final class Changing: StartingPhone {
  let before: PretendStart
  let after: PretendStart
  private let turned = Mutex(false)
  init(_ before: Phone, _ after: Phone) {
    self.before = PretendStart(before)
    self.after = PretendStart(after)
  }
  func turn() { turned.withLock { $0 = true } }
  /// As patient as the phone it is just now, so that nothing turns on how busy the computer is.
  var startWaits: StartWaits { phone.startWaits }
  private var phone: PretendStart { turned.withLock { $0 } ? after : before }

  func prepareFolders() async -> Bool { await phone.prepareFolders() }
  func finishDeletion(at now: Date) async -> EraseResult? { await phone.finishDeletion(at: now) }
  func lock() async -> LockSeat? { await phone.lock() }
  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
    await phone.readEarlier(in: calendar)
  }
  func stopEarlierPlaces() async { await phone.stopEarlierPlaces() }
  func clearEarlier() async { await phone.clearEarlier() }
  func deleteEverything(at now: Date) async -> EraseResult? {
    await phone.deleteEverything(at: now)
  }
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
  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
    await phone.plan(lock: lock, keeps: keeps)
  }
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    await phone.messages(plan: plan, keeps: keeps)
  }
  func friends() async -> FriendParts? { await phone.friends() }
}

@Suite struct BreakerTests {
  /// A place started the app before the phone was first unlocked, so a file was shut. Now it's in
  /// someone's hand.
  @Test(arguments: [AppPart.lock, .plan, .messages, .friends])
  func whatWasShutInTheBackgroundIsOnInTheFront(_ part: AppPart) async {
    var shut = Phone()
    if part == .lock { shut.seat = .none }
    shut.hasPlan = part != .plan
    shut.hasMessages = part != .messages
    shut.hasFriends = part != .friends
    let phone = Changing(shut, Phone())
    let starter = Starter(phone)
    #expect(await starter.start(at: now, in: calendar).off.contains(part))
    phone.turn()
    let app = await starter.start(at: now + 60, in: calendar)
    #expect(app.off.isEmpty)
  }

  /// The first start asked while the phone was shut and gave up waiting. The "no" came later, and
  /// isn't what stands now.
  @Test func aLateNoIsAskedAgain() async {
    var shut = Phone()
    shut.hasFriends = false
    shut.friendsTakes = .milliseconds(700)
    let phone = Changing(shut, Phone())
    let starter = Starter(phone)
    #expect(await starter.start(at: now, in: calendar).reading.contains(.friends))
    phone.turn()
    try? await Task.sleep(for: .seconds(1))
    let app = await starter.start(at: now + 60, in: calendar)
    #expect(app.off.isEmpty && app.friends != nil)
  }

  /// "Delete everything" was asked while the app was open, and one step failed. They leave the app and
  /// come back: what's set up now is erased at the next launch.
  @Test func aDeletionBegunSinceTheStartIsSeen() async {
    let phone = Changing(Phone(), Phone(erasing: Erased.allCases, filesGo: false))
    let starter = Starter(phone)
    #expect(await starter.start(at: now, in: calendar).maySetUp)
    phone.turn()
    let app = await starter.start(at: now + 60, in: calendar)
    #expect(!app.maySetUp)
    #expect(app.plan == nil && app.messages == nil)
  }

  /// The old parts still hold what was erased, and write it back.
  @Test func afterADeletionThePartsAreNew() async throws {
    let phone = Changing(Phone(), Phone(isEarlier: false))
    let starter = Starter(phone)
    let old = try #require(await starter.start(at: now, in: calendar).messages?.messages)
    phone.turn()
    let new = try #require(
      await starter.deleteEverything(at: now + 60, in: calendar).messages?.messages)
    #expect(old as AnyObject !== new as AnyObject)
  }

  /// The box is still there, offline. Two plans and two histories for the same two files, one of them
  /// in the screens' hands, would write over each other.
  @Test func comingBackGivesTheSameParts() async throws {
    var offline = Phone(isEarlier: false)
    offline.erasing = [.box]
    offline.boxGoes = false
    let starter = Starter(PretendStart(offline))
    let first = await starter.start(at: now, in: calendar)
    let second = await starter.start(at: now + 60, in: calendar)
    let one = try #require(first.messages?.messages)
    let two = try #require(second.messages?.messages)
    #expect(one as AnyObject === two as AnyObject)
  }

  /// The app starts, and coming to the front asks again. Only the first answer said that the times and
  /// apps are lost, and nobody saw it.
  @Test(arguments: [true, false]) func whatWasLostIsStillSaidAfterwards(sameLaunch: Bool) async {
    let phone = PretendStart(Phone(earlier: .lost))
    let starter = Starter(phone)
    #expect(await starter.start(at: now, in: calendar).off.contains(.handOver))
    let next = sameLaunch ? starter : Starter(PretendStart(phone.phone))
    #expect(await next.start(at: now + 60, in: calendar).off.contains(.handOver))
  }

  /// Wherever it's cut off, or whatever fails first, coming back finishes it without a new launch.
  @Test func everyFailureIsMendedByComingBack() async {
    let failures: [@Sendable (inout Phone) -> Void] = [
      { $0.covers = false }, { $0.earlier = .shut }, { $0.saves = false }, { $0.filesGo = false },
    ]
    for (index, fail) in failures.enumerated() {
      let good = Phone(erasing: index == 3 ? Erased.allCases : [])
      var bad = good
      fail(&bad)
      let phone = Changing(bad, good)
      let starter = Starter(phone)
      _ = await starter.start(at: now, in: calendar)
      phone.turn()
      let app = await starter.start(at: now + 60, in: calendar)
      #expect(app.off.isEmpty && app.maySetUp, "\(index)")
    }
  }

  /// Many at once, while a step keeps failing: never two at work together.
  @Test func askedByManyWhileItFails() async {
    let pretend = PretendStart(Phone(earlier: .shut))
    let starter = Starter(pretend)
    await withTaskGroup(of: Void.self) { group in
      for _ in 0..<50 {
        group.addTask { _ = await starter.start(at: now, in: calendar) }
      }
    }
    // Friends started the first time, so it's asked once: no return makes a second set.
    #expect(pretend.asked.filter { $0 == "friends" }.count == 1)
    let asked = pretend.asked.filter { $0 != "friends" }
    let one = ["folders", "deletion", "lock", "read"]
    #expect(asked.count % one.count == 0)
    for start in stride(from: 0, to: asked.count, by: one.count) {
      #expect(Array(asked[start..<min(start + one.count, asked.count)]) == one)
    }
  }
}
