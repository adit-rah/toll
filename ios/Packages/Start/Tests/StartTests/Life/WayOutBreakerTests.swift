import Foundation
import Promises
import Synchronization
import Testing

@testable import LockRules
@testable import Start

/// Apps were opened without the lock, which was stuck on something. What does it do when it can again?
@MainActor @Suite(.serialized) struct WayOutBreakerTests {
  /// Looks at the shields all the time, from a thread of its own.
  private final class Watch: Sendable {
    private let state = Mutex((isOver: false, shut: 0, looks: 0))
    var looks: Int { state.withLock { $0.looks } }
    var shut: Int { state.withLock { $0.shut } }
    init(_ iPhone: SimPhone) {
      Thread.detachNewThread { [self] in
        var was = false
        while !state.withLock({ $0.isOver }) {
          let isShut = iPhone.isShut
          if isShut, !was { state.withLock { $0.shut += 1 } }
          if isShut { state.withLock { $0.looks += 1 } }
          was = isShut
          Thread.sleep(forTimeInterval: 0.0002)
        }
      }
    }
    func over() { state.withLock { $0.isOver = true } }
  }

  /// Locked for the night, with the lock stuck in the middle of something else.
  private func stuck(on call: Pace.Call = .lockWait) async throws -> Someone {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    await someone.front()
    try #require(someone.iPhone.isShut)
    someone.iPhone.startCounting()
    someone.iPhone.stick(call)
    _ = await someone.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await Someone.until { someone.iPhone.pace.withLock { $0.count(call) } > 0 }
    return someone
  }

  /// Time goes by, and iPhone's calls have to wait for the lock too.
  private func later(_ someone: Someone, _ seconds: TimeInterval) {
    someone.iPhone.set { $0.ticks += seconds }
    someone.now += seconds
  }

  /// iPhone's timers call the lock in another program, which has its file by now. The app is still stuck.
  private func monitor(_ someone: Someone, until end: Date) {
    let monitor = SimLock(someone.iPhone)
    while let call = someone.iPhone.nextCall(after: someone.now), call.at < end {
      later(someone, call.at.timeIntervalSince(someone.now))
      monitor.wake(.timer(call.name, isStart: call.isStart), at: call.at)
    }
    later(someone, end.timeIntervalSince(someone.now))
  }

  private func wayBack(_ iPhone: SimPhone) -> [String] {
    iPhone.state.withLock { $0.timers.keys.filter { $0.hasPrefix(LockBook.wayOutName) } }
  }

  @Test(
    arguments: [LockCommand.unlock(.urgent), .unlockForHelp], [Pace.Call.lockWait, .screenTime])
  func theLateAnswerNeverShutsThem(_ command: LockCommand, _ call: Pace.Call) async throws {
    let someone = try await stuck(on: call)
    let host: AppHost = someone.host
    let out = Task { await host.carryOut(.send(.lock(command))) }
    await Someone.until { !someone.iPhone.isShut }
    try #require(!someone.iPhone.isShut)
    if call == .lockWait { _ = await out.value }
    let watch = Watch(someone.iPhone)
    // From here on each step takes what it takes, so there's time to see it.
    someone.iPhone.setPace(.asOnAnIPhone)
    later(someone, 40)
    someone.iPhone.stick()
    _ = await out.value
    await someone.host.settled()
    await Someone.until { !someone.host.isLockSilent }
    try await Task.sleep(for: .milliseconds(300))
    watch.over()
    someone.iPhone.setPace(.atOnce)
    // What the lock was in the middle of may still shut them, for the moment until they're opened again.
    #expect(watch.looks < 50)
    #expect(!someone.iPhone.isShut)
    guard case .unlocked = someone.status.state else {
      Issue.record("\(someone.status.state)")
      return
    }
    someone.wait(minutes: command == .unlockForHelp ? 61 : 6)
    #expect(someone.iPhone.isShut)
  }

  /// The app ends right after apps opened, and the lock has counted nothing.
  @Test(arguments: [false, true]) func killedInBetweenTheyStayOpenAndThenLock(_ isOpened: Bool)
    async throws
  {
    let someone = try await stuck()
    _ = await someone.host.carryOut(.send(.lock(.unlock(.urgent))))
    #expect(wayBack(someone.iPhone).count == 1)
    let iPhone = someone.iPhone.asItIs()
    someone.iPhone.stick()
    iPhone.stick()
    let next = Someone(on: iPhone)
    next.now = someone.now
    later(next, 60)
    if isOpened {
      await next.launch()
      await next.host.settled()
      #expect(!iPhone.isShut)
      #expect(!next.status.isLocked)
    } else {
      // Only iPhone's timers.
      let lock = SimLock(iPhone)
      while let call = iPhone.nextCall(after: next.now), call.at < someone.now + 7 * 60 {
        iPhone.set { $0.ticks += call.at.timeIntervalSince(next.now) }
        next.now = call.at
        lock.wake(.timer(call.name, isStart: call.isStart), at: call.at)
        if call.at < someone.now + 4 * 60 { #expect(!iPhone.isShut) }
      }
      #expect(iPhone.isShut)
      return
    }
    next.wait(minutes: 7)
    #expect(iPhone.isShut)
  }

  /// Another program had the lock's file, and locked apps again when the five minutes were over. What the
  /// app's own lock still had to count opens nothing a quarter of an hour later.
  @Test func aLateAnswerOpensNothingAnew() async throws {
    let someone = try await stuck()
    _ = await someone.host.carryOut(.send(.lock(.unlock(.urgent))))
    try #require(!someone.iPhone.isShut)
    let end = someone.now + 20 * 60
    monitor(someone, until: end)
    try #require(someone.iPhone.isShut)
    someone.iPhone.stick()
    await someone.host.settled()
    await Someone.until { !someone.host.isLockSilent }
    #expect(someone.iPhone.isShut, "\(someone.status.state)")
  }

  /// A setting tapped before the night, that the lock gets to when another program has locked apps. It comes
  /// with the time it was tapped. Nobody has set the clock back, so nothing opens and the night is as long.
  @Test(arguments: [1, 2]) func aLateSettingLeavesTheNightAlone(_ taps: Int) async throws {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 22, 20)
    await someone.front()
    let planned = someone.status.span
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    _ = await someone.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    if taps > 1 {
      // The lock hasn't been asked for this one yet.
      let work = DaytimeLock(
        id: UUID(), name: "Work", weekdays: [2, 3, 4, 5, 6], from: TimeOfDay(10, 0),
        to: TimeOfDay(12, 0))
      _ = await someone.host.carryOut(.send(.lock(.saveDaytime(work))))
    }
    monitor(someone, until: someone.now + 50 * 60)
    try #require(someone.iPhone.isShut)
    someone.iPhone.stick()
    await someone.host.settled()
    #expect(someone.iPhone.isShut)
    #expect(someone.start.lockPart.status(at: someone.now).span == planned)
    // The app is closed, and the night goes on.
    someone.wait(hours: 3)
    #expect(someone.iPhone.isShut)
  }

  /// Twice, seven minutes apart, before the lock can: the second five minutes are theirs too.
  @Test func theFirstLateAnswerLeavesTheSecondFiveMinutes() async throws {
    let someone = try await stuck()
    _ = await someone.host.carryOut(.send(.lock(.unlock(.urgent))))
    later(someone, 7 * 60)
    _ = await someone.host.carryOut(.send(.lock(.unlock(.urgent))))
    let watch = Watch(someone.iPhone)
    someone.iPhone.setPace(.asOnAnIPhone)
    later(someone, 40)
    someone.iPhone.stick()
    await someone.host.settled()
    await Someone.until { !someone.host.isLockSilent }
    try await Task.sleep(for: .seconds(1))
    watch.over()
    someone.iPhone.setPace(.atOnce)
    #expect(watch.shut == 0 && !someone.iPhone.isShut)
  }

  /// "5 minutes" has a minute's wait. A lock that never answers mustn't make that for ever: either apps
  /// open after it, or the page is told that they won't.
  @Test func fiveMinutesWithASilentLockOpensOrSaysSo() async throws {
    let someone = try await stuck()
    let host: AppHost = someone.host
    let isBack = Mutex(false)
    let out = Task {
      _ = await host.carryOut(.send(.lock(.unlock(.fiveMinutes))))
      isBack.withLock { $0 = true }
    }
    // The lock is let go only further down, so whoever is back by then waited for no answer of its.
    // `HeldLookTests` says how soon.
    await Someone.until { isBack.withLock { $0 } }
    later(someone, 90)
    let now = host.snapshot()
    let isTold = isBack.withLock { $0 } || host.isLockSilent || now.refusalSaid != nil
    #expect(!someone.iPhone.isShut || isTold)
    // And the other way out still opens them.
    _ = await host.carryOut(.send(.lock(.unlock(.urgent))))
    #expect(!someone.iPhone.isShut)
    someone.iPhone.stick()
    await out.value
    await host.settled()
    await Someone.until { !host.isLockSilent }
    #expect(!someone.iPhone.isShut)
  }
}

extension Snapshot {
  var refusalSaid: LockAnswer.Refusal? {
    facts.value(FactKey<LockAnswer.Refusal>("lock.refused"), at: now)
  }
}
