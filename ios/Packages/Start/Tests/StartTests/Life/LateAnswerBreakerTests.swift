import Foundation
import Promises
import Synchronization
import Testing

@testable import LockRules
@testable import Start

/// They're let out while Screen Time is stuck, and leave for another app. iPhone puts this one to sleep before
/// it has answered about their timer. Later they open the app again, and only then the answer is read.
@MainActor @Suite(.serialized) struct LateAnswerBreakerTests {
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp], [false, true])
  func theyAreLockedAgainAllTheSame(_ way: LockCommand, isTaken: Bool) async throws {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    await someone.front()
    await someone.host.settled()
    let (iPhone, host): (SimPhone, AppHost) = (someone.iPhone, someone.host)
    try #require(iPhone.isShut)
    let start = someone.now
    let time = HeldLookTests.MadeUpTime()
    someone.countdown = time.countdown
    iPhone.startCounting()
    iPhone.stick(.screenTime)
    _ = await host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await Someone.until { iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    try await Task.sleep(for: .milliseconds(100))
    let out = Task { _ = await host.carryOut(.send(.lock(way))) }
    await Someone.until { !time.limits.isEmpty }
    time.goesBy(.seconds(1))
    await Someone.until { !iPhone.isShut }
    try #require(!iPhone.isShut)
    iPhone.pace.withLock {
      $0.slowTimer = "wayout."
      $0.stuck = []
    }
    // The app has given up on the answer by now, and the lock was asked after all.
    time.goesBy(.seconds(10))
    await out.value
    await Someone.until { !host.isLockSilent }
    await host.settled()
    #expect(!iPhone.isShut)
    // Only the monitor from here.
    let end = start + (way == .unlockForHelp ? 3600 : 300) + 600
    someone.wait(until: end)
    #expect(iPhone.isShut)
    if !isTaken { iPhone.set { $0.takesTimer = { !$0.hasPrefix("wayout.") } } }
    iPhone.pace.withLock { $0.slowTimer = nil }
    await someone.front()
    await host.settled()
    try await Task.sleep(for: .seconds(4))
    await host.settled()
    #expect(iPhone.isShut, "open once iPhone has answered")
    someone.wait(till: 6, 30)
    #expect(iPhone.isShut, "open until 6:30")
  }
}
