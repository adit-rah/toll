import EarlierFiles
import Foundation
import Promises
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

/// A lock whose first look and those after it are each held until the test says so.
private final class HeldLooks: StartingLock {
  private let lock = PretendLock(PretendStart())
  let (first, others) = (Gate(), Gate())
  private let count = Mutex((begun: 0, ended: 0))
  var begun: Int { count.withLock { $0.begun } }
  var isLooking: Bool { count.withLock { $0.begun > $0.ended } }

  var isFirstTime: Bool { false }
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {}
  func look(at now: Date) async {
    let turn = count.withLock {
      $0.begun += 1
      return $0.begun
    }
    await (turn == 1 ? first : others).wait()
    count.withLock { $0.ended += 1 }
  }
  func inMind() -> (any LockInMind)? { nil }
  func whenChanged(_ hears: @escaping @Sendable () -> Void) {}
  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { lock.would(command, at: now) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await lock.send(command, at: now)
  }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
}

/// The pretend phone, with a time that each step takes, and the menu's line held until it's let go.
private final class SlowEverywhere: StartingPhone {
  let pretend: PretendStart
  let menu: Gate
  private let (short, long): (Duration, Duration)
  init(_ phone: Phone = Phone(), menu: Gate, short: Duration = .zero, long: Duration = .zero) {
    pretend = PretendStart(phone)
    (self.menu, self.short, self.long) = (menu, short, long)
  }
  private func part() async { try? await Task.sleep(for: short) }
  private func before() async { try? await Task.sleep(for: long) }

  func isFromLockedMenu(at now: Date) async -> Bool {
    await menu.wait()
    return false
  }
  func prepareFolders() async -> Bool {
    await before()
    return await pretend.prepareFolders()
  }
  func finishDeletion(at now: Date) async -> EraseResult? { await pretend.finishDeletion(at: now) }
  func lock() async -> LockSeat? {
    await before()
    return await pretend.lock()
  }
  func openEverything() async { await pretend.openEverything() }
  func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async -> Date? {
    await pretend.openAnyway(way, at: now, in: calendar)
  }
  func deleteEverything(at now: Date) async -> EraseResult? {
    await pretend.deleteEverything(at: now)
  }
  func readAgain() async { await pretend.readAgain() }
  func letGo() async { await pretend.letGo() }
  func settings() async -> SettingsCopy? { await pretend.settings() }
  func keepSettings(of lock: any LockPart) async { await part() }
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async { await part() }
  func isLost() async -> Bool {
    await part()
    return false
  }
  func saveWhatWaits() async { await part() }
  func setLost(_ isLost: Bool) async {}
  func readEarlierNights(in calendar: Calendar) async -> [NightRecord]? { nil }
  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
    await pretend.readEarlier(in: calendar)
  }
  func stopEarlierPlaces() async {}
  func clearEarlier() async { await before() }
  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
    await part()
    return await pretend.plan(lock: lock, keeps: keeps)
  }
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    await part()
    return await pretend.messages(plan: plan, keeps: keeps)
  }
  func friends() async -> FriendParts? {
    await part()
    return await pretend.friends()
  }
}

private struct Deaf: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// The first opening after a restart, where one thing comes late or not at all.
@Suite struct OpeningBreakerTests {
  /// "Delete everything" while the lock is still looking. Whatever writes is waited for first.
  @Test(arguments: [false, true]) func deletingWaitsForTheLooksUnderWay(isTheLateOne: Bool) async {
    let lock = HeldLooks()
    let wasLooking = Mutex<Bool?>(nil)
    let phone = PretendStart(
      real: lock,
      onDelete: { _ in wasLooking.withLock { if $0 == nil { $0 = lock.isLooking } } })
    let starter = Starter(phone)
    if !isTheLateOne { lock.first.open() }
    var app = await starter.start(at: now, in: calendar)
    if isTheLateOne {
      #expect(app.reading.contains(.lock))
      lock.first.open()
      app = await starter.rest(at: now, in: calendar) ?? app
    }
    #expect(app.lock != nil)
    // The page's own look, for comparison. The late one is begun by the start.
    let part = app.lock
    let page = Task { if !isTheLateOne { await part?.look(at: now) } }
    for _ in 0..<500 where lock.begun < 2 { try? await Task.sleep(for: .milliseconds(5)) }
    #expect(lock.begun == 2 && lock.isLooking)
    let deleting = Task { await starter.deleteEverything(at: now, in: calendar) }
    try? await Task.sleep(for: .seconds(1))
    lock.others.open()
    _ = await deleting.value
    await page.value
    #expect(wasLooking.withLock { $0 } == false, "it was erased beside a look that writes")
  }

  /// Which line of the menu was tapped is read from a file too, and that one doesn't answer.
  @MainActor @Test func thePageComesThoughTheMenusLineDoesnt() async {
    let menu = Gate()
    let host = AppHost(
      Starter(SlowEverywhere(menu: menu)), phone: Deaf(), keepers: [], sky: .toronto,
      clock: { now }, calendar: { calendar })
    var isDrawn = false
    host.changed = { if host.isKnown { isDrawn = true } }
    let opening = Task {
      await host.refresh()
      isDrawn = isDrawn || host.isKnown
      await host.fillIn()
    }
    for _ in 0..<1000 where !isDrawn { try? await Task.sleep(for: .milliseconds(10)) }
    #expect(host.isKnown, "the plan is in")
    #expect(isDrawn, "and nobody has told the page")
    menu.open()
    await opening.value
  }

  /// Everything is slower than it's waited for, one after the other. The page comes, and until then
  /// there's a way out.
  @MainActor @Test func thePageComesWhenEverythingIsSlow() async {
    let menu = Gate()
    menu.open()
    let phone = SlowEverywhere(menu: menu, short: .milliseconds(600), long: .milliseconds(3200))
    let starter = Starter(phone)
    let host = AppHost(
      starter, phone: Deaf(), keepers: [], sky: .toronto, clock: { now }, calendar: { calendar })
    let began = ContinuousClock.now
    let opening = Task {
      await host.refresh()
      await host.fillIn()
    }
    while !host.isKnown, ContinuousClock.now - began < .seconds(40) {
      let asked = ContinuousClock.now
      #expect(await starter.openAnyway(.unlock(.urgent), at: now, in: calendar) != nil)
      #expect(ContinuousClock.now - asked < .seconds(3))
      try? await Task.sleep(for: .milliseconds(500))
    }
    #expect(host.isKnown)
    await opening.value
    #expect(host.started.reading.isEmpty && host.started.messages != nil)
    #expect(host.started.friends != nil)
  }

  /// A part that always says no, and always late, is off in the end and isn't asked for ever.
  @Test func aNoThatsAlwaysLateIsANo() async {
    var phone = Phone()
    (phone.hasFriends, phone.friendsTakes) = (false, .milliseconds(700))
    let pretend = PretendStart(phone)
    let starter = Starter(pretend)
    for opening in 1...2 {
      var app = await starter.start(at: now, in: calendar)
      while let more = await starter.rest(at: now, in: calendar) { app = more }
      #expect(app.friends == nil && app.off.contains(.friends) && app.reading.isEmpty)
      #expect(pretend.asked.filter { $0 == "friends" }.count == opening * 2)
    }
  }
}
