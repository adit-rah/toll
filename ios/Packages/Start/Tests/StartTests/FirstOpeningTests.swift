import Foundation
import Promises
import StandIns
import Synchronization
import Testing

@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

/// A lock whose every look outlasts what a start waits for.
private final class SlowToLook: StartingLock {
  private let lock: PretendLock
  let looks = Mutex(0)
  init() { lock = PretendLock(PretendStart()) }
  var isFirstTime: Bool { false }
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {}
  func look(at now: Date) async {
    looks.withLock { $0 += 1 }
    try? await Task.sleep(for: StartWaits.app.lock + .seconds(1))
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

private struct Deaf: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// The first opening after a restart, when iPhone is slow to answer.
@Suite struct FirstOpeningTests {
  /// Something else is still being read, and that mustn't hold back the pages.
  @MainActor @Test func thePagesAreToldAsSoonAsThePlanIsRead() async {
    let (gate, friends) = (Gate(), Gate())
    var slow = Phone()
    (slow.planWaits, slow.friendsWaits) = (gate, friends)
    let host = AppHost(
      Starter(PretendStart(slow)), phone: Deaf(), keepers: [], sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    var toldBeforeAll = false
    host.changed = {
      guard host.isKnown, host.started.friends == nil else { return }
      toldBeforeAll = true
      friends.open()
    }
    // Friends come in the end, so that nothing hangs when the pages aren't told.
    let atLast = Task {
      try? await Task.sleep(for: .seconds(30))
      friends.open()
    }
    defer { atLast.cancel() }
    await host.fillIn { gate.open() }
    #expect(toldBeforeAll)
  }

  @Test func aLockThatsAlwaysSlowToLookIsHandedOutOnceItsReady() async {
    let lock = SlowToLook()
    let starter = Starter(PretendStart(real: lock))
    #expect(await starter.start(at: now, in: calendar).reading.contains(.lock))
    let more = await starter.rest(at: now, in: calendar)
    #expect(more?.lock != nil && more?.reading.isEmpty == true)
    // And it's looked at again, behind.
    for _ in 0..<500 where lock.looks.withLock({ $0 }) < 2 {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(lock.looks.withLock { $0 } == 2)
  }

  @Test func theEarlierAppIsClearedAwayWithoutBeingWaitedFor() async {
    let gate = Gate()
    var held = Phone()
    (held.clearWaits, held.oldReminders) = (gate, true)
    let phone = PretendStart(held)
    let app = await Starter(phone).start(at: now, in: calendar)
    #expect(app.lock != nil)
    #expect(phone.phone.oldReminders)
    gate.open()
    for _ in 0..<500 where phone.phone.oldReminders {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(!phone.phone.oldReminders)
  }

  /// A start at launch, and another as the app comes to the front.
  @Test func theEarlierAppIsClearedAwayOnceHoweverOftenTheLockIsReadied() async {
    let phone = PretendStart()
    let starter = Starter(phone)
    _ = await starter.start(at: now, in: calendar)
    _ = await starter.start(at: now, in: calendar)
    for _ in 0..<500 where !phone.asked.contains("clear") {
      try? await Task.sleep(for: .milliseconds(10))
    }
    try? await Task.sleep(for: .milliseconds(200))
    #expect(phone.asked.filter { $0 == "clear" }.count == 1)
    #expect(phone.asked.filter { $0.hasPrefix("look ") }.count == 2)
  }

  @Test func theDiaryHearsHowLongTheLocksStepsTook() async {
    let phone = PretendStart()
    _ = await Starter(phone).start(at: now, in: calendar)
    let all: Set = ["lock mark", "clearEarlier", "lock look"]
    for _ in 0..<500 where phone.timed.withLock({ $0 }) != all {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(phone.timed.withLock { $0 } == all)
  }
}
