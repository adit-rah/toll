import Foundation
import Promises
import Synchronization
import Testing

@testable import LockRules
@testable import Start

/// The lock was in the middle of something, and someone was let out past it. It's let go, and goes on with
/// what it knew before that.
@MainActor @Suite(.serialized) struct ShutAgainBreakerTests {
  enum What: String, CaseIterable, Sendable { case look, setting }

  private struct Out {
    let someone: Someone
    let first: Task<Void, Never>
    var iPhone: SimPhone { someone.iPhone }
  }

  private func night() async throws -> Someone {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    await someone.front()
    await someone.host.settled()
    try #require(someone.iPhone.isShut)
    return someone
  }

  /// The lock held at that step, and apps open. Nil once there's no such step.
  private func out(
    _ before: Someone, _ what: What, at step: Int, _ way: LockCommand = .unlock(.urgent)
  ) async throws -> Out? {
    let iPhone = before.iPhone.asItIs()
    let time = HeldLookTests.MadeUpTime()
    let someone = Someone(on: iPhone)
    (someone.now, someone.countdown) = (before.now, time.countdown)
    await someone.launch()
    await someone.host.settled()
    let host: AppHost = someone.host
    iPhone.pace.withLock { $0.goesOn = step }
    let isBack = Mutex(false)
    let first = Task {
      switch what {
      case .look: await host.refresh()
      case .setting:
        _ = await host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
        await host.settled()
      }
      isBack.withLock { $0 = true }
    }
    await Someone.until { iPhone.pace.withLock { $0.isHeld } || isBack.withLock { $0 } }
    guard iPhone.pace.withLock({ $0.isHeld }) else {
      iPhone.pace.withLock { $0.goesOn = nil }
      await first.value
      return nil
    }
    let out = Task { _ = await host.carryOut(.send(.lock(way))) }
    await Someone.until { !time.limits.isEmpty }
    time.goesBy(.seconds(1))
    await out.value
    try #require(!iPhone.isShut)
    return Out(someone: someone, first: first)
  }

  private func letGo(_ out: Out) async {
    out.iPhone.pace.withLock { $0.isHeld = false }
    await out.first.value
    await out.someone.host.settled()
    await Someone.until { !out.someone.host.isLockSilent }
    await out.someone.host.settled()
  }

  /// Only a call that was on its way to iPhone when they were let out can still shut anything. It's one
  /// shield, and the very next call opens it: 5 milliseconds on an iPhone, at worst.
  @Test(arguments: What.allCases) func theyAreNeverShutAgain(_ what: What) async throws {
    let before = try await night()
    var shut: [String] = []
    for step in 0..<200 {
      guard let out = try await out(before, what, at: step) else { break }
      await letGo(out)
      let (since, held) = out.iPhone.pace.withLock { ($0.since, $0.held) }
      let time = since.filter(\.wasShut).reduce(0) { $0 + $1.call.milliseconds }
      let isOnItsWay =
        held == .screenTime && since.filter(\.wasShut).map(\.call) == [.shield]
        && since.first?.wasShut == true
      if time > 0, !isOnItsWay {
        let calls = since.filter(\.wasShut).map(\.call.rawValue)
        shut.append("step \(step) (\(held?.rawValue ?? "")): \(time) ms, \(calls.count) calls")
      }
      #expect(!out.iPhone.isShut)
    }
    #expect(shut.isEmpty, "\(shut.joined(separator: "\n"))")
  }

  /// The app ends at any moment after that. Nothing of it runs any more, only iPhone's timers, and nobody
  /// who was let out finds their apps shut for the rest of the five minutes.
  ///
  /// One moment is allowed, for a look and a setting alike: the call that was held was itself the one that shuts
  /// an app, it reached iPhone after they were let out, and the app ends before that thread's very next call,
  /// which opens it. Nothing that runs could take that back. iPhone's timer for a look a minute after the way
  /// out opens it, and so does opening the app. Shut at any other moment is a fault.
  @Test(arguments: What.allCases) func anAppThatEndsThenLeavesThemOpen(_ what: What) async throws {
    let before = try await night()
    var shut: [String] = []
    for step in 0..<200 {
      guard let probe = try await out(before, what, at: step) else { break }
      await letGo(probe)
      // Only where they're shut at all, to save time.
      guard probe.iPhone.pace.withLock({ $0.since.contains(where: \.wasShut) }) else { continue }
      // After so many calls of the thread that was held, and after so many of all of them.
      for (isItsOwn, count) in (0..<12).map({ (true, $0) }) + (0..<12).map({ (false, $0) }) {
        guard let out = try await out(before, what, at: step) else { break }
        out.iPhone.pace.withLock { ($0.left, $0.isLeftForHolder) = (count, isItsOwn) }
        await letGo(out)
        let (left, hadJustShut) = out.iPhone.pace.withLock { ($0.remains, $0.hadJustShut) }
        guard let remains = left else { if isItsOwn { continue } else { break } }
        guard remains.isShut else { continue }
        let again = Someone(on: remains.asItIs())
        again.now = out.someone.now + 30
        await again.launch()
        let isOpened = !again.iPhone.isShut
        // iPhone's timers until just before apps lock again.
        let lock = SimLock(remains)
        var now = out.someone.now
        var open: Date?
        while open == nil, let call = remains.nextCall(after: now),
          call.at < out.someone.now + 270
        {
          remains.set { $0.ticks += call.at.timeIntervalSince(now) }
          now = call.at
          lock.wake(.timer(call.name, isStart: call.isStart), at: now)
          if !remains.isShut { open = now }
        }
        if hadJustShut, isOpened, let open, open <= out.someone.now + 60 {
          continue
        }
        let after = open.map { "open after \(Int($0.timeIntervalSince(out.someone.now))) s" }
        shut.append(
          "step \(step), \(count) more: \(after ?? "shut to the end"), or \(isOpened ? "open" : "shut") once the app is"
        )
      }
    }
    #expect(shut.isEmpty, "\(shut.count): \(shut.joined(separator: "\n"))")
  }
}
