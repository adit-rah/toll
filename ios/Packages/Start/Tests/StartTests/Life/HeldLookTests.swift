import Foundation
import Promises
import Synchronization
import Testing

@testable import LockRules
@testable import Start

/// The lock is held at one step after another, for a moment or for minutes, and someone wants out. The way
/// out past it is the only one there is.
@MainActor @Suite(.serialized) struct HeldLookTests {
  /// Time that goes by when the test says so.
  final class MadeUpTime: Sendable {
    private let state = Mutex<[(limit: Duration, isOver: @Sendable () -> Void)]>([])
    var limits: [Duration] { state.withLock { $0.map(\.limit) } }
    var countdown: Countdown {
      Countdown { [self] limit, isOver in state.withLock { $0.append((limit, isOver)) } }
    }
    func goesBy(_ time: Duration) {
      let over = state.withLock { all in
        defer { all.removeAll { $0.limit <= time } }
        return all.filter { $0.limit <= time }
      }
      for one in over { one.isOver() }
    }
  }

  enum What: String, CaseIterable, Sendable {
    /// The app came to the front.
    case look
    /// A setting that was tapped before.
    case setting
    /// The lock was free, and is slow at the very tap.
    case itself
  }

  private func night() async throws -> Someone {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    await someone.front()
    await someone.host.settled()
    try #require(someone.iPhone.isShut)
    return someone
  }

  /// iPhone's timers up to then. Whoever holds the lock's file keeps them waiting, and then they call
  /// once it's free.
  private func timers(_ someone: Someone, to end: Date, isFileHeld: Bool = false) -> [LockWake] {
    let monitor = SimLock(someone.iPhone)
    var late: [LockWake] = []
    while let call = someone.iPhone.nextCall(after: someone.now), call.at <= end {
      someone.iPhone.set { $0.ticks += call.at.timeIntervalSince(someone.now) }
      someone.now = call.at
      let wake = LockWake.timer(call.name, isStart: call.isStart)
      if isFileHeld { late.append(wake) } else { monitor.wake(wake, at: call.at) }
    }
    someone.iPhone.set { $0.ticks += end.timeIntervalSince(someone.now) }
    someone.now = end
    return late
  }

  /// "5 minutes" opens nothing by itself, so it says soon that nothing came of it, and only then.
  @Test func fiveMinutesSaysSoInTwoSeconds() async throws {
    let before = try await night()
    let time = MadeUpTime()
    let someone = Someone(on: before.iPhone.asItIs())
    (someone.now, someone.countdown) = (before.now, time.countdown)
    await someone.launch()
    await someone.host.settled()
    let host: AppHost = someone.host
    someone.iPhone.stick(.lockWait)
    let out = Task { _ = await host.carryOut(.send(.lock(.unlock(.fiveMinutes)))) }
    await Someone.until { !time.limits.isEmpty }
    #expect(time.limits == [.seconds(2)] && host.snapshot().refusalSaid == nil)
    time.goesBy(.seconds(2))
    await out.value
    #expect(host.snapshot().refusalSaid == .notDone && someone.iPhone.isShut)
    // The lock did it after all, and nothing says that it didn't.
    someone.iPhone.stick()
    await Someone.until { host.snapshot().refusalSaid == nil }
    #expect(host.snapshot().refusalSaid == nil)
    guard case .waiting = someone.status.state else {
      Issue.record("\(someone.status.state)")
      return
    }
  }

  /// Held for some seconds, or past the end of it. Apps are open for the five minutes, are locked after them by iPhone's timer
  /// alone, and it's one use.
  @Test(arguments: What.allCases, [2.0, 10, 200, 400])
  func heldAnywhereItsOneUse(_ what: What, _ seconds: TimeInterval) async throws {
    let before = try await night()
    let uses = before.start.lockPart.book.note?.urgent ?? 0
    var steps = 0
    while steps < 200 {
      let iPhone = before.iPhone.asItIs()
      let time = MadeUpTime()
      let someone = Someone(on: iPhone)
      (someone.now, someone.countdown) = (before.now, time.countdown)
      await someone.launch()
      await someone.host.settled()
      let host: AppHost = someone.host
      let way = "\(what), \(Int(seconds)) s at step \(steps)"

      iPhone.pace.withLock { $0.goesOn = steps }
      let isBack = Mutex(false)
      let first = Task {
        switch what {
        case .look: await host.refresh()
        case .setting:
          _ = await host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
          await host.settled()
        case .itself: _ = await host.carryOut(.send(.lock(.unlock(.urgent))))
        }
        isBack.withLock { $0 = true }
      }
      await Someone.until { iPhone.pace.withLock { $0.isHeld } || isBack.withLock { $0 } }
      // It was over before this step came, so all of them have had their turn.
      guard iPhone.pace.withLock({ $0.isHeld }) else {
        iPhone.pace.withLock { $0.goesOn = nil }
        break
      }
      let out =
        what == .itself
        ? first : Task { _ = await host.carryOut(.send(.lock(.unlock(.urgent)))) }
      await Someone.until { !time.limits.isEmpty }
      #expect(time.limits.allSatisfy { $0 <= .seconds(1) }, "\(way)")
      time.goesBy(.seconds(1))
      await out.value
      #expect(!iPhone.isShut, "\(way): no way out")
      #expect(!someone.status.isLocked, "\(way): the page says locked")

      let tapped = someone.now
      let isFileHeld = iPhone.pace.withLock { $0.held != .lockWait }
      let late = timers(someone, to: tapped + seconds, isFileHeld: isFileHeld)
      iPhone.pace.withLock { $0.isHeld = false }
      await first.value
      await host.settled()
      await Someone.until { !host.isLockSilent }
      await host.settled()
      for wake in late { SimLock(iPhone).wake(wake, at: someone.now) }
      let isOpen = seconds < 300
      #expect(iPhone.isShut != isOpen, "\(way): not open for five minutes, and then shut")
      let note = someone.start.lockPart.book.note
      #expect((note?.urgent ?? 0) - uses == 1, "\(way): counted \((note?.urgent ?? 0) - uses)")

      // The app does nothing more.
      if isOpen {
        _ = timers(someone, to: tapped + 4 * 60 + 30)
        #expect(!iPhone.isShut, "\(way): shut at 4:30")
      }
      _ = timers(someone, to: tapped + 7 * 60)
      #expect(iPhone.isShut, "\(way): never locked again")
      let after = someone.start.lockPart.book.note
      #expect((after?.urgent ?? 0) - uses == 1, "\(way): counted again")
      steps += 1
    }
    #expect(steps > 3 && steps < 200, "\(what): \(steps) steps")
  }
}
