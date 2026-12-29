import Foundation
import Promises
import Synchronization
import Testing

@testable import LockRules
@testable import Start

/// Someone is let out while the lock is looking, in the app or in the monitor's own process. The timer that
/// says so comes after the look has listed iPhone's timers.
@MainActor @Suite(.serialized) struct SlowTimerBreakerTests {
  private func night() async throws -> Someone {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    await someone.front()
    await someone.host.settled()
    try #require(someone.iPhone.isShut)
    return someone
  }

  /// Only iPhone's timers from here, until just before apps lock again. Whether apps are open then.
  private func isOpen(_ iPhone: SimPhone, from start: Date, for time: TimeInterval) -> Bool {
    let monitor = SimLock(iPhone)
    var now = start
    while let call = iPhone.nextCall(after: now), call.at < start + time {
      iPhone.set { $0.ticks += call.at.timeIntervalSince(now) }
      now = call.at
      monitor.wake(.timer(call.name, isStart: call.isStart), at: now)
    }
    return !iPhone.isShut
  }

  private struct After {
    var iPhone: SimPhone
    /// Each call from the moment they were shut again until they were open.
    var whileShut: [Pace.Call]
    /// The iPhone as it was if the app ended that many calls after Screen Time answered again.
    var remains: SimPhone?
  }

  /// Screen Time is stuck and they're let out. Then it answers again, and takes their timer last of all.
  private func out(_ way: LockCommand, endsAfter left: Int? = nil) async throws -> After {
    let someone = try await night()
    let (iPhone, host): (SimPhone, AppHost) = (someone.iPhone, someone.host)
    let time = HeldLookTests.MadeUpTime()
    someone.countdown = time.countdown
    iPhone.startCounting()
    iPhone.stick(.screenTime)
    _ = await host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    // A page has Screen Time asked too. It's the lock's own look that has to be stuck.
    await Someone.until { iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    try await Task.sleep(for: .milliseconds(100))
    let out = Task { _ = await host.carryOut(.send(.lock(way))) }
    await Someone.until { !time.limits.isEmpty }
    time.goesBy(.seconds(1))
    await Someone.until { !iPhone.isShut }
    try #require(!iPhone.isShut)
    iPhone.pace.withLock {
      ($0.slowTimer, $0.whileShut, $0.left) = ("wayout.", [], left)
      $0.stuck = []
    }
    try await Task.sleep(for: .milliseconds(100))
    iPhone.pace.withLock { $0.slowTimer = nil }
    await out.value
    await host.settled()
    await Someone.until { !host.isLockSilent }
    let (whileShut, remains) = iPhone.pace.withLock { ($0.whileShut ?? [], $0.remains) }
    #expect(!iPhone.isShut)
    return After(iPhone: iPhone, whileShut: whileShut, remains: remains)
  }

  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func theyStayOpenWhileIPhoneTakesTheTimer(_ way: LockCommand) async throws {
    let calls = try await out(way).whileShut
    let sum = calls.reduce(0) { $0 + $1.milliseconds }
    #expect(calls.isEmpty, "shut for \(sum) ms, \(calls.count) calls: \(calls.map(\.rawValue))")
  }
}
