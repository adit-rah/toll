import Foundation
import Promises
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

/// A lock whose file another program holds until it's let go.
private final class HeldLock: StartingLock {
  private let lock: PretendLock
  private let isFree = Mutex(false)

  init(_ phone: PretendStart) { lock = PretendLock(phone) }

  func letGo() { isFree.withLock { $0 = true } }
  private func wait() async {
    while !isFree.withLock({ $0 }) { try? await Task.sleep(for: .milliseconds(5)) }
  }

  var isFirstTime: Bool { lock.isFirstTime }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    lock.would(command, at: now)
  }
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    await wait()
    await lock.begin(with: start, nights: nights, at: now)
  }
  func look(at now: Date) async {
    await wait()
    await lock.look(at: now)
  }
  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await lock.send(command, at: now)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { lock.would(command, at: now) }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
}

/// The app opens whatever the lock is waiting for: the plan, the messages and the friends already
/// have a limit, and the lock comes before all of them.
@Suite struct SlowLockTests {
  @Test(arguments: [true, false]) func theAppOpensWhileTheLockWaits(isFirst: Bool) async {
    var phone = Phone()
    phone.isEarlier = false
    phone.earlier = .nothing
    if !isFirst { phone.began = .nothing }
    let held = HeldLock(PretendStart(phone))
    let starter = Starter(PretendStart(phone, real: held))

    let opened = Mutex(false)
    let start = Task {
      let app = await starter.start(at: now, in: calendar)
      opened.withLock { $0 = true }
      return app
    }
    let clock = ContinuousClock()
    let limit = clock.now + .seconds(5)
    while !opened.withLock({ $0 }), clock.now < limit {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(opened.withLock { $0 }, "Five seconds, and nothing to show yet")

    held.letGo()
    _ = await start.value
  }
}
