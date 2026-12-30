import Foundation
import Promises
import Testing

@testable import Start

private struct Nobody: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

// Timed: it waits real seconds for the lock's second look, and nothing tells when that has ended.

/// The lock was slow at the first opening, and is handed out later with the look it took then. What's
/// said and done until its new look is in ends as if nothing had been slow.
@MainActor @Suite(.serialized) struct LateLockBreakerTests {
  enum Between: String, CaseIterable, Sendable { case lockTime, unlockTime, relock }

  struct End: Equatable {
    var atFirst: LockState
    var after: LockState
    var isShut: Bool
    var rules: NightRules
    var usual: UsualHours?
  }

  private func before(_ between: Between) async -> Someone {
    let someone = await Someone.ready("tonight")
    if between != .lockTime { someone.wait(till: 23, 45) }
    if between == .relock {
      _ = await someone.host.carryOut(.send(.lock(.unlock(.urgent))))
      someone.wait(minutes: 1)
    }
    await someone.host.settled()
    return someone
  }

  private func pass(_ between: Between, _ someone: Someone) {
    switch between {
    case .lockTime: someone.wait(till: 23, 45)
    case .unlockTime: someone.wait(till: 10)
    case .relock: someone.wait(minutes: 10)
    }
  }

  private func end(
    _ before: Someone, _ between: Between, _ tap: LockCommand, isLate: Bool
  ) async throws -> End {
    let someone = Someone(on: before.iPhone.asItIs())
    someone.now = before.now
    // Only so that iPhone's timers have a lock to wake.
    await someone.launch()
    await someone.host.settled()
    var made = Phone()
    (made.isEarlier, made.earlier) = (false, .nothing)
    let iPhone = someone.iPhone
    let host = AppHost(
      Starter(SimStart(iPhone, rest: PretendStart(made))), phone: Nobody(), keepers: [],
      sky: .toronto, clock: { someone.now }, calendar: { iPhone.calendar })
    if isLate { iPhone.stick(.lockWait) }
    await host.refresh()
    #expect(host.isStuck == isLate)
    iPhone.stick()
    try await Task.sleep(for: .milliseconds(200))
    pass(between, someone)
    if isLate { iPhone.stick(.lockWait) }
    await host.refresh()
    try #require(host.isKnown && host.started.lock != nil)
    let atFirst = host.snapshot().lock.state
    let tapped = Task { _ = await host.carryOut(.send(.lock(tap))) }
    // The way out goes past a lock that's silent for a second.
    if isLate { try await Task.sleep(for: .milliseconds(tap == .unlock(.urgent) ? 1500 : 200)) }
    iPhone.stick()
    await tapped.value
    await host.settled()
    try await Task.sleep(for: .milliseconds(300))
    await Someone.until { !host.isLockSilent }
    let now = host.snapshot()
    return End(
      atFirst: atFirst, after: now.lock.state, isShut: iPhone.isShut, rules: now.rules,
      usual: now.usual)
  }

  @Test(arguments: Between.allCases) func itEndsAsIfNothingWasSlow(_ between: Between) async throws
  {
    let before = await before(between)
    let taps: [LockCommand] = [
      .lockNow(from: .app), .setRules(NightRules(unlocksAWeek: 5)),
      between == .unlockTime ? .imUp : .unlock(.urgent),
    ]
    for tap in taps {
      let quick = try await end(before, between, tap, isLate: false)
      let late = try await end(before, between, tap, isLate: true)
      #expect(late == quick, "\(between.rawValue) \(tap)")
    }
  }
}
