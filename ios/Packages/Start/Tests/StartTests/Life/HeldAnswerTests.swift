import Foundation
import Promises
import Synchronization
import Testing

@testable import LockRules
@testable import Start

/// The lock as it was read is held on its way to being said, someone is let out meanwhile, and then it
/// arrives. It's older than what's known by then.
@MainActor @Suite(.serialized) struct HeldAnswerTests {
  private nonisolated static let five = LockCommand.setRules(NightRules(unlocksAWeek: 5))

  /// Locked for the night, with a lock of the app's own over the made-up one.
  private func night() async throws -> (Someone, HeldReading, LockAhead) {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    await someone.front()
    await someone.host.settled()
    try #require(someone.iPhone.isShut)
    var made = Phone()
    (made.isEarlier, made.earlier) = (false, .nothing)
    let lock = HeldReading(someone.start.lockPart)
    let ahead = LockAhead(
      lock: lock, phone: SimStart(someone.iPhone, rest: PretendStart(made)), door: Door(),
      hears: LockHears(), threads: LockThreads())
    return (someone, lock, ahead)
  }

  /// A setting is being answered, from the lock as it was while apps were still locked.
  @Test func anAnswerFromBeforeTheyWereLetOutDoesntSayLocked() async throws {
    let (someone, lock, ahead) = try await night()
    let now = someone.now
    lock.holdNext()
    let isTaken = Mutex(false)
    Thread.detachNewThread {
      _ = ahead.take(Self.five, at: now)
      isTaken.withLock { $0 = true }
    }
    await Someone.until { lock.isHolding }
    try #require(lock.isHolding)
    _ = await ahead.send(.unlock(.urgent), at: now)
    try #require(!someone.iPhone.isShut)
    // The lock is busy with the setting from here, so nothing puts the page right afterwards.
    someone.iPhone.stick(.lockWait)
    lock.letGo()
    await Someone.until { isTaken.withLock { $0 } }
    #expect(!ahead.status(at: now).isLocked, "the page says locked")
    someone.iPhone.stick()
    await ahead.settled()
  }

  /// The lock has done an older setting and is putting the newer one on top of how it was then.
  @Test func anOlderLookDoesntGoOverANewerOne() async throws {
    let (someone, lock, ahead) = try await night()
    let now = someone.now
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    _ = ahead.take(Self.five, at: now)
    _ = ahead.take(
      .setUsual(UsualHours(every: .init(lock: TimeOfDay(21, 30), unlock: TimeOfDay(6, 15)))),
      at: now)
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    lock.holdNext()
    someone.iPhone.stick()
    await Someone.until { lock.isHolding }
    try #require(lock.isHolding)
    _ = await ahead.send(.unlock(.urgent), at: now)
    try #require(!someone.iPhone.isShut)
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    lock.letGo()
    // It asks the lock for the newer setting once the older look is done with.
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    #expect(!ahead.status(at: now).isLocked, "the page says locked")
    someone.iPhone.stick()
    await ahead.settled()
  }

  /// The lock is stuck with a setting still to do, and they get out from outside the open app, which
  /// goes round it. Nobody has told the app's own host that the lock is silent.
  @Test func theOpenAppDoesntSayLockedAfterTheyGotOutFromOutside() async throws {
    let before = await Someone.ready("tonight")
    before.wait(till: 23, 45)
    await before.front()
    await before.host.settled()
    let time = HeldLookTests.MadeUpTime()
    let someone = Someone(on: before.iPhone.asItIs())
    (someone.now, someone.countdown) = (before.now, time.countdown)
    await someone.launch()
    await someone.host.settled()
    let host: AppHost = someone.host
    try #require(someone.iPhone.isShut)
    someone.iPhone.stick(.lockWait)
    _ = await host.carryOut(.send(.lock(Self.five)))
    try #require(someone.status.isLocked)
    let (now, calendar) = (someone.now, someone.iPhone.calendar)
    let outside = AppHost(
      host.starter, phone: Silent(), keepers: [], clock: { now }, calendar: { calendar })
    let out = Task { _ = await outside.carryOut(fromOutside: .lock(.unlock(.urgent))) }
    await Someone.until { !time.limits.isEmpty }
    time.goesBy(.seconds(1))
    await out.value
    try #require(!someone.iPhone.isShut)
    #expect(!someone.status.isLocked, "the open app says locked")
    someone.iPhone.stick()
    await host.settled()
    #expect(!someone.status.isLocked)
  }
}

private struct Silent: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// Holds one reading of how the lock is, after it has been made.
private final class HeldReading: StartingLock {
  let lock: any StartingLock
  private let state = Mutex((isArmed: false, isHolding: false))
  init(_ lock: any StartingLock) { self.lock = lock }
  func holdNext() { state.withLock { $0.isArmed = true } }
  var isHolding: Bool { state.withLock { $0.isHolding } }
  func letGo() { state.withLock { $0.isHolding = false } }

  func status(at now: Date) -> LockStatus {
    let status = lock.status(at: now)
    let isHeld = state.withLock {
      guard $0.isArmed else { return false }
      $0 = (false, true)
      return true
    }
    while isHeld, isHolding { Thread.sleep(forTimeInterval: 0.002) }
    return status
  }

  var isFirstTime: Bool { lock.isFirstTime }
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    await lock.begin(with: start, nights: nights, at: now)
  }
  func look(at now: Date) async { await lock.look(at: now) }
  func whenChanged(_ hears: @escaping @Sendable () -> Void) { lock.whenChanged(hears) }
  func inMind() -> (any LockInMind)? { lock.inMind() }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await lock.send(command, at: now)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { lock.would(command, at: now) }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
  func notes() -> LockNotes { lock.notes() }
}
