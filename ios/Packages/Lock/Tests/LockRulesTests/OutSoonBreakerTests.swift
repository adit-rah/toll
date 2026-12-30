import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// How long someone waits for their apps after the app has given up on the lock, on an iPhone that's slow in one
/// way or another.
@Suite(.serialized) struct OutSoonBreakerTests {
  enum Slow: CaseIterable, Sendable {
    case nothing, timerNeverAnswers, timersAreRefused, timerTakesALittle, everyCall, diskIsSlow,
      diskIsStuck
  }

  private final class Slowly: ScreenTime, LockDisk, Sendable {
    let phone: CountedPhone
    let slow: Slow
    let gate: Gate
    let opened = Mutex<ContinuousClock.Instant?>(nil)
    init(_ phone: CountedPhone, _ slow: Slow, _ gate: Gate) {
      (self.phone, self.slow, self.gate) = (phone, slow, gate)
    }
    private func call() { if slow == .everyCall { Thread.sleep(forTimeInterval: 0.02) } }
    private func file() {
      if slow == .diskIsSlow { Thread.sleep(forTimeInterval: 0.08) }
      if slow == .diskIsStuck { gate.pass() }
    }
    func timers() -> [String] {
      call()
      return phone.timers()
    }
    func start(_ name: String, _ hours: TimerHours) -> Bool {
      call()
      if slow == .timerNeverAnswers { gate.pass() }
      if slow == .timerTakesALittle { Thread.sleep(forTimeInterval: 0.4) }
      return slow != .timersAreRefused && phone.start(name, hours)
    }
    func stop(_ names: [String]) {
      call()
      phone.stop(names)
    }
    func shut(_ shield: String, _ apps: AppChoice) { phone.shut(shield, apps) }
    func open(_ shield: String) {
      call()
      phone.open(shield)
      if phone.within({ $0.shields.isEmpty }) {
        opened.withLock { $0 = $0 ?? .now }
      }
    }
    func isShut(_ shield: String) -> Bool { phone.isShut(shield) }
    func canRead(_ apps: AppChoice) -> Bool { phone.canRead(apps) }
    func look(at name: String) -> OnDisk {
      file()
      return phone.look(at: name)
    }
    func put(_ data: Data, at name: String) -> Bool {
      file()
      return phone.put(data, at: name)
    }
    func remove(_ name: String) { phone.remove(name) }
    func move(_ name: String, to other: String) -> Bool { phone.move(name, to: other) }
    func stamp(of name: String) -> Stamp {
      file()
      return phone.stamp(of: name)
    }
    func hasEarlierLock() -> Bool { false }
  }

  @Test(arguments: Slow.allCases) func theyreOutSoon(_ slow: Slow) async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let now = phone.goes(to: day + 9 * 3600 + 2400)
    await phone.program(OneAtATime(), isApp: true).ask(nil, at: now)
    let gate = Gate()
    let slowly = Slowly(phone, slow, gate)
    #expect(phone.within { !$0.shields.isEmpty })
    let start = ContinuousClock.now
    let out = Task {
      await onAThread {
        _ = BareWayOut(
          slowly, clock: { phone.within { $0.now } }, disk: { slowly }, look: {}, wait: { _ in }
        ).open(at: now, in: .current)
      }
    }
    #expect(try await phone.opens())
    let took = start.duration(to: slowly.opened.withLock { $0 } ?? .now)
    gate.open()
    await out.value
    #expect(took < .seconds(1), "\(took)")
  }

  /// Each call is one to another program. The lock before this one had ten shields, and on most phones they hold
  /// nothing: what holds the apps shut now is opened before those.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp, .imUp])
  func theirAppsAreTheFirstItOpens(_ way: LockCommand) async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let now = phone.goes(to: day + 9 * 3600 + 2400)
    await phone.program(OneAtATime(), isApp: true).ask(nil, at: now)
    #expect(phone.within { !$0.shields.isEmpty })
    let calls = Mutex(0)
    phone.hangs.now = { _ in
      if phone.within({ !$0.shields.isEmpty }) { calls.withLock { $0 += 1 } }
    }
    _ = BareWayOut(phone, clock: { now }, disk: { phone }, look: {}).open(
      at: now, in: .current, way)
    #expect(phone.within { $0.shields.isEmpty })
    // Two timers and one shield.
    #expect(calls.withLock { $0 } == 3)
  }
}
